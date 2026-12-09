import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../src/rust/api/device.dart';
import '../../src/rust/api/space.dart';
import '../../theme/foulov_theme.dart';
import '../chat/chat_screen.dart' show messageSnippet;
import '../chat/chat_service.dart';
import '../chat/space_screen.dart';
import '../dates/reminders.dart';
import 'edit_profile_screen.dart';
import 'letters_screen.dart' show WriteLetter;
import 'moments.dart';
import 'story_screen.dart';
import 'widgets.dart';

/// « Nous » : l'accueil, copié sur les profils que tout le monde connaît.
/// - Haut (profil X / Facebook) : couverture bord à bord sous la barre d'état, bouton rond sombre posé dessus,
///   photo de profil qui chevauche la couverture à gauche, « Modifier » en bouton contour à droite.
/// - Dessous (X) : prénoms, bio, lignes d'infos à petite icône (depuis quand, prochaine date), ligne de chiffres.
/// - Boutons (profil Instagram) : Message (plein), Instant, Lettre ; instants en ronds comme les « à la une ».
/// - Liste (WhatsApp) : la conversation, les lettres qui attendent, la flamme, votre histoire.
/// En faisant défiler, la barre du haut devient pleine avec vos prénoms (comme X).
class NousScreen extends StatefulWidget {
  const NousScreen({
    super.key,
    required this.chat,
    required this.onOpenChat,
    required this.onOpenLetters,
    required this.onShowSymbols,
    required this.onSignOut,
  });

  final ChatService chat;
  final VoidCallback onOpenChat, onOpenLetters, onShowSymbols, onSignOut;

  @override
  State<NousScreen> createState() => _NousScreenState();
}

class _NousScreenState extends State<NousScreen> {
  static const _coverHeight = 172.0;
  final _scroll = ScrollController();
  final _collapsed = ValueNotifier(false);

  ChatService get chat => widget.chat;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _collapsed.value = _scroll.offset > _coverHeight - 24);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  void _settings() =>
      _push(context, SpaceScreen(service: chat, onShowSymbols: widget.onShowSymbols, onSignOut: widget.onSignOut));

  void _editProfile() => _push(context, EditProfileScreen(chat: chat));

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    return ListenableBuilder(
      listenable: Listenable.merge([chat, space]),
      builder: (context, _) {
        final cs = context.cs;
        final top = MediaQuery.paddingOf(context).top;
        final since = parseIso(chat.profile.togetherSince);
        final flame = space.stats?.flameDays ?? 0;
        final unread = chat.messages.where((m) => !m.fromMe && m.status == 0 && !m.deleted).length;
        final hasCover = space.cover != null;
        return Scaffold(
          body: Stack(
            children: [
              CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(
                    child: _ProfileHeader(
                      chat: chat,
                      since: since,
                      coverHeight: top + _coverHeight,
                      onEdit: _editProfile,
                      onStory: () => openMoments(context, space, mine: false),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _ProfileButtons(
                      unread: unread,
                      onMessage: widget.onOpenChat,
                      onMoment: () => composeMoment(context, space),
                      onLetter: () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => WriteLetter(chat: chat))),
                    ),
                  ),
                  SliverToBoxAdapter(child: _MomentsRow(chat: chat)),
                  SliverList.list(
                    children: [
                      const Divider(height: 1),
                      const SizedBox(height: 6),
                      _HistoryCard(chat: chat),
                      _Conversation(chat: chat, onTap: widget.onOpenChat),
                      if (space.unreadLetters > 0)
                        _Row(
                          leading: const GlowIcon(Icons.mail_outline_rounded, accent: true),
                          title: space.unreadLetters == 1
                              ? 'Une lettre de ${chat.partnerLabel} t\'attend'
                              : '${space.unreadLetters} lettres de ${chat.partnerLabel} t\'attendent',
                          onTap: widget.onOpenLetters,
                          trailing: _Count(space.unreadLetters),
                        ),
                      if (flame > 0)
                        _Row(
                          leading: GlowIcon(
                            Icons.local_fire_department_rounded,
                            accent: space.stats?.flameToday ?? false,
                          ),
                          title: '$flame ${flame == 1 ? 'jour' : 'jours'} de flamme',
                          subtitle: (space.stats?.flameToday ?? false)
                              ? 'Vous vous êtes écrit tous les deux aujourd\'hui'
                              : 'Écrivez-vous tous les deux avant minuit',
                          onTap: () => _flameInfo(context),
                        ),
                      _Row(
                        leading: const GlowIcon(Icons.auto_stories_outlined),
                        title: 'Notre histoire',
                        subtitle: 'Votre rencontre, vos dates, vous en chiffres',
                        onTap: () => _push(context, StoryScreen(chat: chat)),
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 13, color: cs.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Text(
                                'Chiffré de bout en bout, rien que vous deux',
                                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Barre du haut : transparente sur la couverture (bouton rond sombre), pleine une fois la couverture
              // passée, avec vos prénoms (comme X).
              ValueListenableBuilder<bool>(
                valueListenable: _collapsed,
                builder: (context, collapsed, _) => _TopBar(
                  collapsed: collapsed,
                  lightIcons: !collapsed && (hasCover || context.night),
                  title: '${chat.profile.myName ?? 'Toi'} & ${chat.partnerLabel}',
                  onSettings: _settings,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _flameInfo(BuildContext context) {
    final s = chat.space.stats!;
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_fire_department_rounded, size: 54, color: context.love.gold),
              const SizedBox(height: 8),
              Text(
                '${s.flameDays} ${s.flameDays == 1 ? 'jour' : 'jours'} de flamme',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                s.flameToday
                    ? 'Vous vous êtes écrit tous les deux aujourd\'hui. La flamme brille !'
                    : 'Écrivez-vous tous les deux avant minuit pour garder votre flamme allumée.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.cs.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 10),
              Text('Votre record : ${s.bestFlame} jours', style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Vos instants, comme les statuts de WhatsApp : ronds de photo, anneau rouge pour ce qui n'est pas encore vu.
class _MomentsRow extends StatelessWidget {
  const _MomentsRow({required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    final cs = context.cs;
    Widget item({required Widget child, required String label, String? sub, required VoidCallback onTap}) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 78,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              child,
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
              if (sub != null) Text(sub, maxLines: 1, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
    Widget preview(Moment m, {required bool ring}) => Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring ? cs.primary : cs.outline, width: ring ? 2.5 : 1.5),
      ),
      child: ClipOval(
        child: SizedBox.square(
          dimension: 56,
          child: m.kind == 4
              ? DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: MomentStyles.of(m.style))),
                  child: const Icon(Icons.format_quote_rounded, color: Colors.white),
                )
              : Image.memory(m.media!.thumb, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
    final mine = space.mine, theirs = space.theirs;
    String since(Moment m) => ago(m.createdAt).replaceFirst('il y a ', '');
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          item(
            label: 'Toi',
            sub: mine.isEmpty ? 'Ajouter' : since(mine.last),
            onTap: () => mine.isEmpty ? composeMoment(context, space) : openMoments(context, space, mine: true),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (mine.isEmpty)
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: context.love.surface2),
                    child: Icon(Icons.add_rounded, color: cs.onSurface, size: 28),
                  )
                else
                  preview(mine.last, ring: false),
                if (mine.isNotEmpty)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: GestureDetector(
                      onTap: () => composeMoment(context, space),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.primary,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                        child: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (theirs.isNotEmpty)
            item(
              label: chat.partnerLabel,
              sub: since(theirs.last),
              onTap: () => openMoments(context, space, mine: false),
              child: preview(theirs.last, ring: space.theirsUnseen),
            ),
          if (theirs.isEmpty && mine.isEmpty)
            SizedBox(
              width: 220,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 22, 0, 0),
                child: Text(
                  'Un instant de ta journée, visible 24 h, rien que par vous deux.',
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.38),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Historique entre vos téléphones : sa demande (accepter / refuser), notre demande en attente, l'arrivée, le résultat.
/// Proposé aussi tant que ce téléphone n'a presque rien (nouveau téléphone sans phrase de récupération).
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    final h = space.history;
    final name = chat.partnerLabel;
    final cs = context.cs;
    // Bandeau d'information en haut de l'accueil, sur un gris léger (comme les annonces de WhatsApp).
    Widget card(IconData icon, String title, String body, {List<Widget> actions = const [], bool busy = false}) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: LoveCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                          : Icon(icon, color: cs.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(body, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant, height: 1.38)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
                ] else
                  const SizedBox(height: 4),
              ],
            ),
          ),
        );
    Future<void> guard(Future<void> Function() f) async {
      try {
        await f();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Ça n\'a pas marché. Vérifie ta connexion et réessaie.')));
        }
      }
    }

    if (space.historyImported != null) {
      return card(
        Icons.check_circle_rounded,
        'Votre historique est de retour ♡',
        '${space.historyImported} messages retrouvés. Les photos et vidéos se retéléchargent peu à peu.',
        actions: [TextButton(onPressed: space.dismissHistoryImported, child: const Text('Super'))],
      );
    }
    if (h.asked) {
      return FutureBuilder<bool>(
        future: deviceIsVerified(partner: chat.partnerId),
        builder: (context, snap) {
          final verified = snap.data ?? false;
          return card(
            Icons.devices_rounded,
            '$name demande votre historique',
            verified
                ? 'Son nouveau téléphone n\'a pas vos échanges. Si tu acceptes, ils lui sont envoyés chiffrés '
                      '(messages, photos, vidéos, lettres).'
                : 'Vérifiez d\'abord vos clés (vos liens, dans les réglages) : l\'historique ne part que vers '
                      'un téléphone vérifié.',
            actions: [
              TextButton(onPressed: () => guard(space.declineHistory), child: const Text('Refuser')),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                onPressed: verified ? () => guard(space.acceptHistory) : null,
                child: const Text('Envoyer'),
              ),
            ],
          );
        },
      );
    }
    if (h.incoming) {
      return card(
        Icons.download_rounded,
        'Votre historique arrive…',
        'Envoyé chiffré par le téléphone de $name. Garde l\'app ouverte quelques instants.',
        busy: true,
      );
    }
    if (h.waiting) {
      return card(
        Icons.hourglass_top_rounded,
        'Demande envoyée',
        '$name doit l\'accepter sur son téléphone. Votre historique arrivera ensuite tout seul.',
        busy: true,
      );
    }
    final since = chat.coupleSince;
    final oldBubble = since == null || DateTime.now().difference(since) > const Duration(days: 1);
    if (chat.messages.length < 3 && oldBubble) {
      return card(
        Icons.restore_rounded,
        'Nouveau téléphone ?',
        'Récupère votre historique depuis le téléphone de $name : il lui suffira d\'accepter.',
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
            onPressed: () => guard(space.requestHistory),
            child: const Text('Le demander'),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

/// La conversation, comme une ligne de la liste WhatsApp : photo, prénom, heure du dernier message ;
/// en dessous l'aperçu (avec les coches si c'est toi), « écrit… », et le nombre de messages non lus.
class _Conversation extends StatelessWidget {
  const _Conversation({required this.chat, required this.onTap});

  final ChatService chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final last = chat.messages.firstOrNull;
    final unread = chat.messages.where((m) => !m.fromMe && m.status == 0 && !m.deleted).length;
    final muted = cs.onSurfaceVariant;
    Widget preview;
    if (chat.partnerTyping) {
      preview = Text(
        'écrit…',
        style: TextStyle(fontSize: 15, color: cs.primary, fontWeight: FontWeight.w500),
      );
    } else if (last == null) {
      preview = Text('Écris votre premier message', style: TextStyle(fontSize: 15, color: muted));
    } else {
      final (icon, text) = messageSnippet(last);
      final strong = unread > 0;
      final color = strong ? cs.onSurface : muted;
      preview = Row(
        children: [
          if (last.fromMe && !last.deleted) ...[
            Icon(
              switch (last.status) {
                0 => Icons.schedule_rounded,
                1 => Icons.check_rounded,
                _ => Icons.done_all_rounded,
              },
              size: 17,
              color: last.status >= 3 ? cs.primary : muted,
            ),
            const SizedBox(width: 3),
          ],
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 4)],
          Expanded(
            child: Text(
              text.replaceAll('\n', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                color: color,
                fontWeight: strong ? FontWeight.w500 : FontWeight.w400,
                fontStyle: last.deleted ? FontStyle.italic : null,
              ),
            ),
          ),
        ],
      );
    }
    return Semantics(
      button: true,
      label: unread > 0
          ? 'Conversation avec ${chat.partnerLabel}, $unread message${unread > 1 ? 's' : ''} non lu${unread > 1 ? 's' : ''}'
          : 'Conversation avec ${chat.partnerLabel}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              CoupleAvatar(space: chat.space, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat.partnerLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -.2),
                          ),
                        ),
                        if (last != null)
                          Text(
                            listTime(last.sentAt),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: unread > 0 ? cs.primary : muted,
                              fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(child: preview),
                        if (unread > 0) ...[const SizedBox(width: 8), _Count(unread)],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Heure d'une ligne de liste, comme WhatsApp : « 20:21 », « Hier », « mardi », « 12/03/25 ».
String listTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  String two(int n) => n.toString().padLeft(2, '0');
  if (days <= 0) return '${two(d.hour)}:${two(d.minute)}';
  if (days == 1) return 'Hier';
  if (days < 7) return weekdays[d.weekday - 1];
  return '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';
}

/// Pastille ronde du nombre de non-lus.
class _Count extends StatelessWidget {
  const _Count(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 22),
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.cs.primary, borderRadius: BorderRadius.circular(11)),
    child: Text(
      n > 99 ? '99+' : '$n',
      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// Ligne de l'accueil : icône, titre, sous-titre, et à droite une valeur ou un chevron.
class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, this.subtitle, this.onTap, this.trailing});

  final Widget leading;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
        child: Row(
          children: [
            SizedBox(width: 44, child: Center(child: leading)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: -.15),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8), child: trailing),
            if (trailing == null && onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant.withValues(alpha: .7)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Barre posée sur la couverture. Sur la photo : bouton rond sombre translucide (comme X / Facebook).
/// Couverture passée : barre pleine de l'app avec vos prénoms.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.collapsed, required this.lightIcons, required this.title, required this.onSettings});

  final bool collapsed, lightIcons;
  final String title;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final overlay =
        (lightIcons
                ? SystemUiOverlayStyle.light
                : (context.night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark))
            .copyWith(statusBarColor: Colors.transparent);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: collapsed ? cs.surface : Colors.transparent,
          border: Border(bottom: BorderSide(color: collapsed ? cs.outline : Colors.transparent, width: .6)),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: AnimatedOpacity(
                    opacity: collapsed ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -.2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: collapsed
                      ? IconButton(
                          icon: const Icon(Icons.settings_outlined),
                          tooltip: 'Réglages',
                          onPressed: onSettings,
                        )
                      : IconButton(
                          tooltip: 'Réglages',
                          onPressed: onSettings,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: .45),
                            foregroundColor: Colors.white,
                            fixedSize: const Size(38, 38),
                            minimumSize: const Size(38, 38),
                          ),
                          icon: const Icon(Icons.settings_outlined, size: 21),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// En-tête de profil, comme X et Facebook : couverture bord à bord, photo de profil qui la chevauche à gauche
/// (anneau rouge s'il y a un instant à voir, comme une story Instagram), « Modifier » à droite, puis prénoms,
/// bio, lignes d'infos et chiffres.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.chat,
    required this.since,
    required this.coverHeight,
    required this.onEdit,
    required this.onStory,
  });

  final ChatService chat;
  final DateTime? since;
  final double coverHeight;
  final VoidCallback onEdit, onStory;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final t = Theme.of(context);
    final space = chat.space;
    final me = chat.profile.myName ?? 'Toi';
    const avatar = 92.0;
    final muted = TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant);
    final now = DateTime.now();
    final next = upcoming(chat.dates, chat.profile.togetherSince, now, birthdays: chat.birthdays).firstOrNull;
    final stats = space.stats;
    final days = since == null ? null : now.difference(DateTime(since!.year, since!.month, since!.day)).inDays + 1;
    final storyToSee = space.theirs.isNotEmpty && space.theirsUnseen;

    Widget info(IconData icon, String text, {Color? color, VoidCallback? onTap}) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color ?? cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(
              child: Text(text, style: muted.copyWith(color: color)),
            ),
          ],
        ),
      ),
    );
    Widget figure(int n, String label) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: frNumber(n),
            style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface),
          ),
          TextSpan(text: ' $label'),
        ],
      ),
      style: muted,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: coverHeight + avatar / 2,
          child: Stack(
            children: [
              // Couverture bord à bord ; un léger voile en haut garde l'heure et les icônes lisibles.
              GestureDetector(
                onTap: onEdit,
                child: SizedBox(
                  height: coverHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PictureView(
                        space: space,
                        picture: space.cover,
                        fallback: ColoredBox(
                          color: context.love.surface2,
                          child: Align(
                            alignment: const Alignment(.92, .75),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(99)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.photo_camera_outlined, size: 16, color: cs.onSurface),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Ajouter une couverture',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (space.cover != null)
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.center,
                              colors: [Color(0x59000000), Color(0x00000000)],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 16,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.all(storyToSee ? 3 : 4),
                  decoration: BoxDecoration(color: storyToSee ? cs.primary : cs.surface, shape: BoxShape.circle),
                  child: Container(
                    padding: EdgeInsets.all(storyToSee ? 3 : 0),
                    decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
                    child: CoupleAvatar(
                      space: space,
                      size: storyToSee ? avatar - 6 : avatar,
                      onTap: storyToSee ? onStory : onEdit,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 2,
                child: OutlinedButton(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    foregroundColor: cs.onSurface,
                    side: BorderSide(color: cs.outline),
                    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Modifier'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$me & ${chat.partnerLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (space.bio != null && space.bio!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(space.bio!.trim(), style: const TextStyle(fontSize: 15.5, height: 1.4)),
              ],
              const SizedBox(height: 8),
              if (since != null)
                info(Icons.favorite_border_rounded, 'Ensemble depuis le ${frDate(since!)}')
              else
                info(
                  Icons.add_circle_outline_rounded,
                  'Ajouter la date où tout a commencé',
                  color: cs.primary,
                  onTap: onEdit,
                ),
              if (next != null)
                info(
                  next.birthday ? Icons.cake_outlined : Icons.event_outlined,
                  '${next.title} · ${switch (next.daysLeft(now)) {
                    0 => 'aujourd\'hui',
                    1 => 'demain',
                    final n => 'dans $n jours',
                  }}',
                  onTap: () => _push(context, StoryScreen(chat: chat)),
                ),
              if (days != null || (stats?.messages ?? 0) > 0) ...[
                const SizedBox(height: 6),
                InkWell(
                  onTap: () => _push(context, StoryScreen(chat: chat)),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      if (days != null) figure(days, days == 1 ? 'jour' : 'jours'),
                      if ((stats?.messages ?? 0) > 0)
                        figure(stats!.messages, stats.messages == 1 ? 'message' : 'messages'),
                      if ((stats?.photos ?? 0) + (stats?.videos ?? 0) > 0)
                        figure(stats!.photos + stats.videos, 'photos et vidéos'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Boutons sous le profil, comme sur le profil de quelqu'un dans Instagram : même largeur, gris, texte court ;
/// le premier (Message) plein, avec les non-lus.
class _ProfileButtons extends StatelessWidget {
  const _ProfileButtons({
    required this.unread,
    required this.onMessage,
    required this.onMoment,
    required this.onLetter,
  });

  final int unread;
  final VoidCallback onMessage, onMoment, onLetter;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    Widget button(String label, VoidCallback onTap, {bool primary = false, int count = 0}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Semantics(
          button: true,
          label: count > 0 ? '$label, $count non lu${count > 1 ? 's' : ''}' : label,
          excludeSemantics: true,
          child: Material(
            color: primary ? cs.primary : context.love.surface2,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 38,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: primary ? Colors.white : cs.onSurface,
                      ),
                    ),
                    if (count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        height: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.primary),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 16, 13, 4),
      child: Row(
        children: [
          button('Message', onMessage, primary: true, count: unread),
          button('Instant', onMoment),
          button('Lettre', onLetter),
        ],
      ),
    );
  }
}
