import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../src/rust/api/space.dart';
import '../../theme/foulov_theme.dart';
import '../chat/chat_service.dart';
import '../letter/atelier.dart';
import '../letter/ink_text.dart';
import '../letter/letter_painters.dart';
import '../letter/letter_sheet.dart';
import '../letter/letter_style.dart';
import '../letter/paper_assets.dart';
import '../letter/paper_look.dart';
import 'widgets.dart';

/// « Lettres » : des mots longs, à lire au calme, et des capsules qui ne s'ouvrent qu'au jour choisi.
class LettersScreen extends StatelessWidget {
  const LettersScreen({super.key, required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    return ListenableBuilder(
      listenable: space,
      builder: (context, _) {
        final letters = space.letters;
        return Scaffold(
          // Comme Gmail ou WhatsApp : le bouton pour écrire flotte en bas à droite.
          floatingActionButton: letters.isEmpty
              ? null
              : FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => _write(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Écrire'),
                ),
          body: CustomScrollView(
            slivers: [
              const SliverAppBar(pinned: true, title: Text('Lettres')),
              if (letters.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _Empty(onWrite: () => _write(context)))
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 96),
                  sliver: SliverList.builder(
                    itemCount: letters.length,
                    itemBuilder: (context, i) => _LetterTile(chat: chat, l: letters[i]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _write(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => WriteLetter(chat: chat)));
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onWrite});

  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: context.love.surface2, shape: BoxShape.circle),
          child: Icon(Icons.mail_outline_rounded, size: 32, color: context.cs.onSurface),
        ),
        const SizedBox(height: 20),
        Text('Les mots qui comptent', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Une lettre, c\'est plus qu\'un message : on la prend, on la garde. '
          'Et une capsule ne s\'ouvre qu\'au jour que tu choisis.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.cs.onSurfaceVariant, height: 1.45),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onWrite,
          icon: const Icon(Icons.edit_outlined, size: 20),
          label: const Text('Écrire ma première lettre'),
        ),
      ],
    ),
  );
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({required this.chat, required this.l});

  final ChatService chat;
  final Letter l;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final fresh = !l.fromMe && !l.sealed && l.readAt == null;
    final sent = DateTime.fromMillisecondsSinceEpoch(l.sentAt);
    final who = l.fromMe ? 'de toi' : 'de ${chat.partnerLabel}';
    String sub;
    if (l.sealed) {
      sub = '$who · s\'ouvrira le ${frDate(DateTime.fromMillisecondsSinceEpoch(l.openAt!))}';
    } else if (l.fromMe) {
      sub =
          '$who · ${l.readAt != null ? 'lue par ${chat.partnerLabel}' : 'pas encore lue'} · ${frDate(sent, year: sent.year != DateTime.now().year)}';
    } else {
      sub = '$who · ${frDate(sent, year: sent.year != DateTime.now().year)}';
    }
    Widget body = Row(
      children: [
        l.sealed
            ? const GlowIcon(Icons.hourglass_top_rounded, size: 44)
            : GlowIcon(l.fromMe ? Icons.outbox_outlined : Icons.mail_outline_rounded, size: 44, accent: fresh),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.sealed && !l.fromMe ? 'Capsule de ${chat.partnerLabel}' : l.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: fresh ? FontWeight.w700 : FontWeight.w500, fontSize: 16),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: fresh ? cs.onSurface : cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (l.starred)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Icon(Icons.star_rounded, color: context.love.gold),
          ),
        if (fresh)
          Container(
            margin: const EdgeInsets.only(left: 10),
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
          ),
      ],
    );
    if (l.sealed) {
      final open = DateTime.fromMillisecondsSinceEpoch(l.openAt!);
      final total = open.difference(sent).inMinutes;
      final done = DateTime.now().difference(sent).inMinutes;
      final left = daysUntil(open);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          body,
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total <= 0 ? 1 : (done / total).clamp(0, 1),
              minHeight: 5,
              backgroundColor: context.love.surface2,
              valueColor: AlwaysStoppedAnimation(context.love.gold),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            left <= 0
                ? 'S\'ouvre aujourd\'hui, dans quelques heures.'
                : 'Encore $left ${left == 1 ? 'jour' : 'jours'}. Scellée jusque-là, chez vous deux.',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        ],
      );
    }
    return InkWell(
      onTap: () {
        if (l.sealed) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  'Patience ♡ Elle s\'ouvrira le ${frDate(DateTime.fromMillisecondsSinceEpoch(l.openAt!), weekday: true)}.',
                ),
              ),
            );
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReadLetter(chat: chat, id: l.id),
          ),
        );
      },
      child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), child: body),
    );
  }
}

// ===================================================================== écrire

/// Écrire une lettre sur une vraie feuille (moteur de l'app Lettre Ouverte) : papier, écriture, encre, stylo,
/// lignes, bords et pli se choisissent dans l'atelier en bas ; gras, italique et souligné au-dessus du clavier.
class WriteLetter extends StatefulWidget {
  const WriteLetter({super.key, required this.chat});

  final ChatService chat;

  @override
  State<WriteLetter> createState() => _WriteLetterState();
}

/// Brouillon gardé le temps de la session : fermer puis rouvrir l'écriture ne perd rien.
({String title, String body})? _draft;

class _WriteLetterState extends State<WriteLetter> {
  static const _seed = 20261016;
  static const _store = FlutterSecureStorage();
  static const _styleKey = 'foulov.letter_style';

  /// Dernière mise en forme choisie : la prochaine lettre la reprend.
  static LetterStyle? _lastStyle;

  LetterStyle _style = _lastStyle ?? const LetterStyle();
  late final _title = InkTextController(text: _draft?.title ?? '', style: _style, seed: _seed + 1, underline: true);
  late final _body = InkTextController(text: _draft?.body ?? '', style: _style, seed: _seed);
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  DateTime? _openAt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(PaperAssets.load());
    if (_lastStyle == null) {
      _store.read(key: _styleKey).then((v) {
        if (v == null || !mounted) return;
        _setStyle(LetterStyle.decode(v), save: false);
      });
    }
  }

  @override
  void dispose() {
    final t = _title.text, b = _body.text;
    _draft = t.trim().isEmpty && b.trim().isEmpty ? null : (title: t, body: b);
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  void _setStyle(LetterStyle s, {bool save = true}) {
    setState(() {
      _style = _lastStyle = s;
      _title.style = s;
      _body.style = s;
    });
    if (save) unawaited(_store.write(key: _styleKey, value: s.encode()));
  }

  /// Champ sans cadre ni fond : on écrit directement sur la feuille (le thème de l'app en met un aux champs).
  static InputDecoration _bare(String hint, TextStyle style) => InputDecoration(
    isCollapsed: true,
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: EdgeInsets.zero,
    counterText: '',
    hintText: hint,
    hintStyle: style,
  );

  bool get _ready => _title.text.trim().isNotEmpty && _body.text.trim().isNotEmpty && !_busy;

  /// Entoure la sélection (ou place le curseur entre) de `**`, `*` ou `__`, comme dans Lettre Ouverte.
  void _format(String marker) {
    HapticFeedback.selectionClick();
    final c = _titleFocus.hasFocus ? _title : _body;
    final v = c.value;
    final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final inner = sel.textInside(v.text);
    final text = v.text.replaceRange(sel.start, sel.end, '$marker$inner$marker');
    final caret = inner.isEmpty ? sel.start + marker.length : sel.start + inner.length + marker.length * 2;
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret),
    );
    setState(() {});
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _openAt ?? now.add(const Duration(days: 30)),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: DateTime(now.year + 30),
      helpText: 'À ouvrir le…',
    );
    if (d == null || !mounted) return;
    // Ouverture le matin du jour choisi, à 8 h.
    setState(() => _openAt = DateTime(d.year, d.month, d.day, 8));
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await widget.chat.space.sendLetter(_title.text, _body.text, openAt: _openAt, style: _style.encode());
      HapticFeedback.lightImpact();
      if (!mounted) return;
      _title.clear();
      _body.clear();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _openAt == null
                ? 'Lettre envoyée à ${widget.chat.partnerLabel} ♡'
                : 'Capsule scellée jusqu\'au ${frDate(_openAt!)} ♡',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('La lettre n\'a pas pu être préparée.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 80;
    final base = LetterMetrics.baseStyle(_style);
    final ink = _style.ink.forPen(_style.pen);
    final hint = base.copyWith(color: _style.ink.ink.withValues(alpha: 0.3));
    final strut = LetterMetrics.strut(_style);
    final me = widget.chat.profile.myName;

    final titleEditor = TextField(
      controller: _title,
      focusNode: _titleFocus,
      maxLines: 1,
      maxLength: 80,
      textCapitalization: TextCapitalization.sentences,
      style: base.copyWith(decoration: TextDecoration.underline, decorationColor: ink.withValues(alpha: 0.5)),
      strutStyle: strut,
      cursorColor: ink,
      cursorWidth: 1.6,
      decoration: _bare('Un titre', hint),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _bodyFocus.requestFocus(),
    );
    final editor = TextField(
      controller: _body,
      focusNode: _bodyFocus,
      maxLines: null,
      minLines: 10,
      maxLength: 30000,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      style: base,
      strutStyle: strut,
      cursorColor: ink,
      cursorWidth: 1.6,
      decoration: _bare('Mon cœur,\nÉcris ici, comme sur une vraie feuille.', hint),
      onChanged: (_) => setState(() {}),
    );

    return Scaffold(
      backgroundColor: context.love.surface2,
      appBar: AppBar(
        backgroundColor: context.love.surface2,
        leading: IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(_openAt == null ? 'Une lettre' : 'Une capsule'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
              onPressed: _ready ? _send : null,
              child: Text(_busy ? 'Envoi…' : (_openAt == null ? 'Envoyer' : 'Sceller')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                GestureDetector(
                  onTap: () => _bodyFocus.requestFocus(),
                  child: _Paper(
                    child: LetterSheet(
                      style: _style,
                      seed: _seed,
                      light: _light(context),
                      date: DateTime.now(),
                      titleEditor: titleEditor,
                      editor: editor,
                      signature: _signature(me, _body.text),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                LoveCard(
                  onTap: _openAt == null ? _pickDate : null,
                  child: Row(
                    children: [
                      const GlowIcon(Icons.hourglass_bottom_rounded, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _openAt == null
                                  ? 'En faire une capsule'
                                  : 'S\'ouvrira le ${frDate(_openAt!, weekday: true)}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              _openAt == null
                                  ? 'Elle arrive tout de suite, mais reste scellée jusqu\'au jour choisi.'
                                  : 'Ni ${widget.chat.partnerLabel} ni toi ne pourrez la relire avant.',
                              style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      if (_openAt != null)
                        IconButton(
                          tooltip: 'Envoyer tout de suite',
                          onPressed: () => setState(() => _openAt = null),
                          icon: const Icon(Icons.close_rounded),
                        )
                      else
                        Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
                if (_openAt != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: _pickDate, child: const Text('Changer la date')),
                  ),
              ],
            ),
          ),
          if (keyboard)
            FormatBar(
              onBold: () => _format('**'),
              onItalic: () => _format('*'),
              onUnderline: () => _format('__'),
              onDone: () => FocusScope.of(context).unfocus(),
            )
          else
            Atelier(style: _style, onChanged: _setStyle),
        ],
      ),
    );
  }
}

/// Signature au bas de la feuille : le prénom, sauf si la lettre se termine déjà par lui (anciennes lettres signées
/// à la main).
String? _signature(String? name, String body) {
  final n = name?.trim() ?? '';
  if (n.isEmpty) return null;
  final last = body.trimRight().split('\n').last.trim().toLowerCase();
  return last == n.toLowerCase() ? null : n;
}

/// Lumière sur la feuille : le jour, la lumière du jour ; la nuit, une lampe au-dessus (comme Lettre Ouverte).
SheetLight _light(BuildContext context) =>
    context.night ? const SheetLight.lamp(pos: Offset(0.5, 0.1)) : const SheetLight.day();

/// La feuille posée sur la table : une ombre douce, comme un vrai papier.
class _Paper extends StatelessWidget {
  const _Paper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: context.night ? 0.5 : 0.10),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(color: Colors.black.withValues(alpha: context.night ? 0.3 : 0.06), blurRadius: 2),
      ],
    ),
    child: child,
  );
}

// ===================================================================== lire

class ReadLetter extends StatefulWidget {
  const ReadLetter({super.key, required this.chat, required this.id});

  final ChatService chat;
  final String id;

  @override
  State<ReadLetter> createState() => _ReadLetterState();
}

class _ReadLetterState extends State<ReadLetter> {
  @override
  void initState() {
    super.initState();
    unawaited(PaperAssets.load());
    final l = widget.chat.space.letters.where((x) => x.id == widget.id).firstOrNull;
    if (l != null) widget.chat.space.readLetter(l);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.chat.space,
    builder: (context, _) {
      final l = widget.chat.space.letters.where((x) => x.id == widget.id).firstOrNull;
      final cs = context.cs;
      if (l == null) return const Scaffold();
      final p = widget.chat.profile;
      final signature = l.fromMe ? p.myName : (p.partnerName ?? widget.chat.partnerLabel);
      return Scaffold(
        backgroundColor: context.love.surface2,
        appBar: AppBar(
          backgroundColor: context.love.surface2,
          title: Text(l.fromMe ? 'De toi' : 'De ${widget.chat.partnerLabel}'),
          actions: [
            IconButton(
              tooltip: l.starred ? 'Retirer des préférées' : 'Lettre préférée',
              onPressed: () => widget.chat.space.starLetter(l, !l.starred),
              icon: Icon(l.starred ? Icons.star_rounded : Icons.star_outline_rounded, color: context.love.gold),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _Paper(
              child: LetterSheet(
                style: LetterStyle.decode(l.style),
                seed: seedOf(l.id),
                light: _light(context),
                date: DateTime.fromMillisecondsSinceEpoch(l.sentAt),
                title: l.title,
                body: l.body,
                signature: _signature(signature, l.body),
              ),
            ),
            if (l.fromMe)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  l.readAt != null
                      ? 'Lue par ${widget.chat.partnerLabel} le ${frDate(DateTime.fromMillisecondsSinceEpoch(l.readAt!))}'
                      : 'Pas encore lue',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
                ),
              ),
          ],
        ),
      );
    },
  );
}
