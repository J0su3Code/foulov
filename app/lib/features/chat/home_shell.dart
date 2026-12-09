import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../space/letters_screen.dart';
import '../space/nous_screen.dart';
import '../space/souvenirs_screen.dart';
import 'chat_screen.dart';
import 'chat_service.dart';
import 'push_service.dart';

/// L'espace du couple, organisé comme WhatsApp : une barre du bas Nous · Messages · Souvenirs · Lettres.
/// « Messages » (ou une notification) ouvre la conversation par-dessus, qui glisse de la droite et cache la barre,
/// comme une discussion ouverte dans WhatsApp ; le retour ramène à l'onglet d'où l'on vient.
///
/// La conversation reste construite quand elle est fermée : brouillon, défilement et photos déjà déchiffrées
/// sont là quand on y revient.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.service,
    required this.since,
    required this.onShowSymbols,
    required this.onSignOut,
  });

  final ChatService service;
  final DateTime? since;
  final VoidCallback onShowSymbols;
  final VoidCallback onSignOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with SingleTickerProviderStateMixin {
  /// Page affichée sous la conversation : 0 Nous, 1 Souvenirs, 2 Lettres (dans la barre : 0, 2, 3 ; 1 = Messages).
  int _tab = 0;

  /// Conversation ouverte (ou en train de s'ouvrir).
  bool _chat = false;

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 260),
  )..addStatusListener((_) => setState(() {}));

  StreamSubscription<void>? _opened;

  /// La conversation traite le retour d'abord (fermer les stickers, annuler une modification).
  final _chatBack = ChatBack();

  @override
  void initState() {
    super.initState();
    // Toucher une notification « Nouveau message » ouvre la conversation, comme dans toute messagerie.
    unawaited(
      PushService.openedFromNotification().then((yes) {
        if (yes && mounted) _openChat(animate: false);
      }),
    );
    _opened = PushService.onOpened.listen((_) {
      if (mounted) _openChat();
    });
  }

  @override
  void dispose() {
    _opened?.cancel();
    _slide.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i == _tab || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = i);
  }

  void _openChat({bool animate = true}) {
    if (_chat) return;
    setState(() => _chat = true);
    animate ? _slide.forward() : _slide.value = 1;
  }

  void _closeChat() {
    if (!_chat) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _chat = false);
    _slide.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final shown = _chat || _slide.isAnimating || _slide.value > 0;
    return PopScope(
      // Retour : d'abord la conversation (et ce qu'elle a d'ouvert), puis « Nous » ; depuis « Nous », on quitte.
      canPop: !_chat && _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_chat) {
          if (!_chatBack.consume()) _closeChat();
          return;
        }
        if (_tab != 0) _go(0);
      },
      child: Stack(
        children: [
          // Sous la conversation, les onglets reculent un peu (comme un écran qui en recouvre un autre).
          AnimatedBuilder(
            animation: _slide,
            builder: (context, child) => FractionalTranslation(
              translation: Offset(-.18 * Curves.easeOutCubic.transform(_slide.value), 0),
              child: child,
            ),
            child: ExcludeFocus(
              excluding: _chat,
              child: Scaffold(
                // Les écrans gardent leur état (défilement, saisie en cours) d'un onglet à l'autre.
                body: IndexedStack(
                  index: _tab,
                  children: [
                    NousScreen(chat: s, onShowSymbols: widget.onShowSymbols, onSignOut: widget.onSignOut),
                    SouvenirsScreen(chat: s),
                    LettersScreen(chat: s),
                  ],
                ),
                bottomNavigationBar: ListenableBuilder(
                  listenable: Listenable.merge([s, s.space]),
                  builder: (context, _) {
                    final unread = s.messages.where((m) => !m.fromMe && m.status == 0 && !m.deleted).length;
                    final letters = s.space.unreadLetters;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outline, width: .6)),
                      ),
                      child: NavigationBar(
                        selectedIndex: const [0, 2, 3][_tab],
                        onDestinationSelected: (i) => i == 1 ? _openChat() : _go(const [0, 0, 1, 2][i]),
                        destinations: [
                          const NavigationDestination(
                            icon: Icon(Icons.favorite_border_rounded),
                            selectedIcon: Icon(Icons.favorite_rounded),
                            label: 'Nous',
                          ),
                          NavigationDestination(
                            icon: _badge(unread, const Icon(Icons.chat_bubble_outline_rounded)),
                            selectedIcon: _badge(unread, const Icon(Icons.chat_bubble_rounded)),
                            label: 'Messages',
                            tooltip: unread > 0 ? 'Messages, $unread non lu${unread > 1 ? 's' : ''}' : 'Messages',
                          ),
                          const NavigationDestination(
                            icon: Icon(Icons.photo_library_outlined),
                            selectedIcon: Icon(Icons.photo_library_rounded),
                            label: 'Souvenirs',
                          ),
                          NavigationDestination(
                            icon: _badge(letters, const Icon(Icons.mail_outline_rounded)),
                            selectedIcon: _badge(letters, const Icon(Icons.mail_rounded)),
                            label: 'Lettres',
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          // Voile très léger sur les onglets pendant que la conversation arrive.
          if (shown)
            IgnorePointer(
              child: FadeTransition(
                opacity: _slide,
                child: ColoredBox(color: Colors.black.withValues(alpha: .08), child: const SizedBox.expand()),
              ),
            ),
          // La conversation : construite une fois, cachée (mais gardée) quand elle est fermée.
          Offstage(
            offstage: !shown,
            child: TickerMode(
              enabled: shown,
              child: SlideTransition(
                position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
                  CurvedAnimation(parent: _slide, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic),
                ),
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16)]),
                  child: ChatScreen(
                    service: s,
                    since: widget.since,
                    onShowSymbols: widget.onShowSymbols,
                    onSignOut: widget.onSignOut,
                    // « Lu » seulement quand la conversation est vraiment sous les yeux.
                    active: _chat,
                    onBack: _closeChat,
                    // Le profil du couple, c'est « Nous » ; les médias, « Souvenirs ».
                    onProfile: () {
                      _go(0);
                      _closeChat();
                    },
                    onMedia: () {
                      _go(1);
                      _closeChat();
                    },
                    back: _chatBack,
                    bottomInset: MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _badge(int n, Widget icon) => n > 0 ? Badge(label: Text(n > 99 ? '99+' : '$n'), child: icon) : icon;
}
