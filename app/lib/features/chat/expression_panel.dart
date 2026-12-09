import 'dart:async';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../src/rust/api/chat.dart';
import '../../theme/foulov_theme.dart';
import 'stickers.dart';

/// Le panneau du bouton smiley, copié sur WhatsApp :
/// - en haut, les catégories ; au milieu, la grille ;
/// - en bas : la recherche à gauche, les onglets Émojis / Stickers au centre, **effacer** à droite
///   (un appui long efface en continu), sans avoir à rouvrir le clavier ;
/// - il se rouvre là où on l'a laissé (onglet et catégorie), et sur les récents la première fois s'il y en a.
class ExpressionPanel extends StatefulWidget {
  const ExpressionPanel({
    super.key,
    required this.height,
    required this.input,
    required this.onSticker,
    this.onSearching,
    this.bottomInset = 0,
  });

  final double height;

  /// Barre de gestes du système, sous le panneau.
  final double bottomInset;

  /// Champ de saisie de la conversation : les émojis s'y insèrent à l'endroit du curseur.
  final TextEditingController input;
  final void Function(Sticker sticker, Uint8List bytes) onSticker;

  /// Recherche ouverte ou fermée : la conversation rend le focus à son champ en sortant de la recherche.
  final ValueChanged<bool>? onSearching;

  @override
  State<ExpressionPanel> createState() => _ExpressionPanelState();
}

class _ExpressionPanelState extends State<ExpressionPanel> {
  /// Dernier onglet utilisé, gardé le temps que l'app est ouverte (0 émojis, 1 stickers).
  static int _last = 0;

  /// Dernière catégorie vue : le panneau s'y rouvre (comme WhatsApp).
  static EmojiPickerController? _categories;

  static const _bar = 48.0;

  final _picker = GlobalKey<EmojiPickerState>();
  bool _searching = false;
  Timer? _repeat;

  @override
  void initState() {
    super.initState();
    if (_categories == null) {
      // Première ouverture : les récents s'il y en a, sinon les smileys.
      EmojiPickerUtils().getRecentEmojis().then((recent) {
        _categories ??= EmojiPickerController(initialCategory: recent.isEmpty ? Category.SMILEYS : Category.RECENT);
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _go(int i) {
    if (i == _last) return;
    HapticFeedback.selectionClick();
    setState(() => _last = i);
  }

  void _search(bool on) {
    setState(() => _searching = on);
    widget.onSearching?.call(on);
  }

  /// Efface le caractère (ou l'émoji entier) avant le curseur.
  void _backspace() {
    final c = widget.input;
    final text = c.text;
    var at = c.selection.isValid ? c.selection : TextSelection.collapsed(offset: text.length);
    if (!at.isCollapsed) {
      c.value = TextEditingValue(
        text: at.textBefore(text) + at.textAfter(text),
        selection: TextSelection.collapsed(offset: at.start),
      );
      return;
    }
    final before = at.textBefore(text);
    if (before.isEmpty) return;
    final kept = before.characters.skipLast(1).toString();
    c.value = TextEditingValue(
      text: kept + at.textAfter(text),
      selection: TextSelection.collapsed(offset: kept.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = context.love.surface2;
    if (_searching) {
      return _EmojiSearch(background: bg, input: widget.input, picker: _picker, onClose: () => _search(false));
    }
    final body = widget.height - _bar - widget.bottomInset;
    final categories = _categories;
    return Container(
      height: widget.height,
      color: bg,
      child: Column(
        children: [
          SizedBox(
            height: body,
            child: IndexedStack(
              index: _last,
              children: [
                if (categories == null)
                  const SizedBox()
                else
                  EmojiPicker(
                    key: _picker,
                    controller: categories,
                    textEditingController: widget.input,
                    config: Config(
                      height: body,
                      locale: const Locale('fr'),
                      checkPlatformCompatibility: true,
                      emojiViewConfig: EmojiViewConfig(
                        columns: 8,
                        emojiSizeMax: 30,
                        backgroundColor: bg,
                        noRecents: Text(
                          'Tes émojis récents apparaîtront ici',
                          style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                        ),
                      ),
                      categoryViewConfig: CategoryViewConfig(
                        backgroundColor: bg,
                        indicatorColor: cs.onSurface,
                        iconColor: cs.onSurfaceVariant,
                        iconColorSelected: cs.onSurface,
                        dividerColor: Colors.transparent,
                      ),
                      bottomActionBarConfig: const BottomActionBarConfig(enabled: false),
                      skinToneConfig: SkinToneConfig(dialogBackgroundColor: cs.surface, indicatorColor: cs.outline),
                    ),
                  ),
                StickerPanel(height: body, onSend: widget.onSticker),
              ],
            ),
          ),
          SizedBox(
            height: _bar,
            child: Row(
              children: [
                const SizedBox(width: 4),
                // Recherche (émojis seulement, comme WhatsApp).
                SizedBox(
                  width: 48,
                  child: _last == 0
                      ? IconButton(
                          icon: const Icon(Icons.search_rounded),
                          tooltip: 'Rechercher un émoji',
                          color: cs.onSurfaceVariant,
                          onPressed: () => _search(true),
                        )
                      : null,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Tab(icon: Icons.emoji_emotions_outlined, label: 'Émojis', on: _last == 0, onTap: () => _go(0)),
                      const SizedBox(width: 8),
                      _Tab(icon: Icons.sticky_note_2_outlined, label: 'Stickers', on: _last == 1, onTap: () => _go(1)),
                    ],
                  ),
                ),
                // Effacer, sans rouvrir le clavier ; appui long = effacer en continu.
                SizedBox(
                  width: 48,
                  child: _last == 0
                      ? GestureDetector(
                          onLongPressStart: (_) {
                            HapticFeedback.selectionClick();
                            _repeat = Timer.periodic(const Duration(milliseconds: 70), (_) => _backspace());
                          },
                          onLongPressEnd: (_) => _repeat?.cancel(),
                          onLongPressCancel: () => _repeat?.cancel(),
                          child: IconButton(
                            icon: const Icon(Icons.backspace_outlined, size: 22),
                            tooltip: 'Effacer',
                            color: cs.onSurfaceVariant,
                            onPressed: _backspace,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
          SizedBox(height: widget.bottomInset),
        ],
      ),
    );
  }
}

/// Recherche d'émoji, comme WhatsApp : une ligne de résultats au-dessus d'un champ, le clavier dessous.
class _EmojiSearch extends StatefulWidget {
  const _EmojiSearch({required this.background, required this.input, required this.picker, required this.onClose});

  final Color background;
  final TextEditingController input;
  final GlobalKey<EmojiPickerState> picker;
  final VoidCallback onClose;

  @override
  State<_EmojiSearch> createState() => _EmojiSearchState();
}

class _EmojiSearchState extends State<_EmojiSearch> {
  final _query = TextEditingController();
  final _field = FocusNode();
  List<Emoji> _results = const [];

  @override
  void initState() {
    super.initState();
    // Le champ de message garde le focus pendant que le panneau est ouvert : `autofocus` ne le prendrait pas.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _field.requestFocus();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _find(String q) async {
    // « coeur » tapé sans œ doit trouver « cœur » ; on cherche aussi sans accents saisis à moitié.
    final query = q.trim().toLowerCase();
    final variants = {query, query.replaceAll('oe', 'œ'), query.replaceAll('ae', 'æ')};
    final found = <String, Emoji>{};
    for (final v in variants) {
      for (final e in await EmojiPickerUtils().searchEmoji(v, emojiSetFrance)) {
        found.putIfAbsent(e.emoji, () => e);
      }
    }
    if (mounted && _query.text == q) setState(() => _results = found.values.take(80).toList());
  }

  void _insert(Emoji e) {
    HapticFeedback.selectionClick();
    final c = widget.input;
    final s = c.selection.isValid ? c.selection : TextSelection.collapsed(offset: c.text.length);
    final text = s.textBefore(c.text) + e.emoji + s.textAfter(c.text);
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: s.start + e.emoji.length),
    );
    EmojiPickerUtils().addEmojiToRecentlyUsed(key: widget.picker, emoji: e);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      color: widget.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 52,
            child: _results.isEmpty
                ? Center(
                    child: Text(
                      _query.text.trim().isEmpty ? 'Cherche un émoji : cœur, rire, fleur…' : 'Aucun émoji trouvé',
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemCount: _results.length,
                    itemBuilder: (context, i) => InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _insert(_results[i]),
                      child: SizedBox(
                        width: 46,
                        child: Center(child: Text(_results[i].emoji, style: const TextStyle(fontSize: 28))),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 12, 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Retour aux émojis',
                  onPressed: widget.onClose,
                ),
                Expanded(
                  child: TextField(
                    controller: _query,
                    focusNode: _field,
                    textInputAction: TextInputAction.search,
                    onChanged: _find,
                    decoration: InputDecoration(
                      hintText: 'Rechercher un émoji',
                      isDense: true,
                      fillColor: cs.surface,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Onglet du bas : une icône dans une pastille quand il est choisi (comme WhatsApp), le nom pour les lecteurs d'écran.
class _Tab extends StatelessWidget {
  const _Tab({required this.icon, required this.label, required this.on, required this.onTap});

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      selected: on,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            decoration: BoxDecoration(
              color: on ? context.love.pressed : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, size: 23, color: on ? cs.onSurface : cs.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}
