import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/foulov_theme.dart';
import 'ink_text.dart';
import 'letter_painters.dart';
import 'letter_style.dart';
import 'paper_look.dart';

enum _Tab {
  papier('Papier'),
  ecriture('Écriture'),
  encre('Encre'),
  outil('Stylo'),
  reglure('Lignes'),
  bords('Bords'),
  pli('Pli');

  const _Tab(this.label);
  final String label;
}

/// Atelier de la lettre (repris de Lettre Ouverte) : chaque échantillon est dessiné avec le vrai moteur papier.
class Atelier extends StatefulWidget {
  const Atelier({super.key, required this.style, required this.onChanged});

  final LetterStyle style;
  final ValueChanged<LetterStyle> onChanged;

  @override
  State<Atelier> createState() => _AtelierState();
}

class _AtelierState extends State<Atelier> {
  static _Tab _last = _Tab.papier; // on revient sur le dernier onglet utilisé
  _Tab _tab = _last;

  void _set(LetterStyle s) {
    HapticFeedback.selectionClick();
    widget.onChanged(s);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.style;
    final tone = st.paper.look.tone;
    Widget onPaper(Widget child) => ColoredBox(
      color: tone,
      child: Center(child: child),
    );

    final items = switch (_tab) {
      _Tab.papier => [
        for (final p in PaperType.values)
          _Swatch(
            label: p.label,
            selected: st.paper == p,
            onTap: () => _set(st.copyWith(paper: p)),
            child: CustomPaint(
              painter: PaperPainter(look: p.look, seed: 11, light: const SheetLight.day(), lightPass: false),
            ),
          ),
      ],
      _Tab.ecriture => [
        for (final h in HandType.values)
          _Swatch(
            label: h.label,
            selected: st.hand == h,
            onTap: () => _set(st.copyWith(hand: h)),
            child: onPaper(
              Text(
                'Abc',
                style: LetterMetrics.baseStyle(
                  st.copyWith(hand: h),
                ).copyWith(height: 1, fontSize: LetterMetrics.sizeFor(h) * 1.15),
              ),
            ),
          ),
      ],
      _Tab.encre => [
        for (final i in InkColor.values)
          _Swatch(
            label: i.label,
            selected: st.ink == i,
            onTap: () => _set(st.copyWith(ink: i)),
            child: onPaper(
              Text.rich(
                inkSpan('Encre', st.copyWith(ink: i, hand: HandType.caveat), seed: 4),
                style: TextStyle(fontFamily: 'Caveat', fontSize: 22, color: i.forPen(st.pen)),
              ),
            ),
          ),
      ],
      _Tab.outil => [
        for (final p in PenType.values)
          _Swatch(
            wide: true,
            label: '${p.label} · ${p.subtitle}',
            selected: st.pen == p,
            onTap: () => _set(st.copyWith(pen: p)),
            child: onPaper(
              Text.rich(
                inkSpan('Je t\'écris ce soir…', st.copyWith(pen: p), seed: 9),
                style: LetterMetrics.baseStyle(st.copyWith(pen: p)).copyWith(height: 1),
              ),
            ),
          ),
      ],
      _Tab.reglure => [
        for (final r in PaperRuling.values)
          _Swatch(
            label: r.label,
            selected: st.ruling == r,
            onTap: () => _set(st.copyWith(ruling: r)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tone),
                CustomPaint(
                  painter: RulingPainter(ruling: r, look: st.paper.look, pitch: 16, firstBaseline: 20, marginX: 16),
                ),
              ],
            ),
          ),
      ],
      _Tab.bords => [
        for (final b in PaperBorder.values)
          _Swatch(
            label: b.label,
            selected: st.border == b,
            onTap: () => _set(st.copyWith(border: b)),
            child: ClipPath(
              clipper: b == PaperBorder.deckled ? DeckleClipper(5) : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: PaperPainter(
                      look: st.paper.look,
                      seed: 5,
                      light: const SheetLight.day(),
                      lightPass: false,
                      aged: b == PaperBorder.aged,
                    ),
                  ),
                  CustomPaint(painter: BorderPainter(border: b, seed: 5)),
                ],
              ),
            ),
          ),
      ],
      _Tab.pli => [
        for (final f in PaperFold.values)
          _Swatch(
            label: f.label,
            selected: st.fold == f,
            onTap: () => _set(st.copyWith(fold: f)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tone),
                CustomPaint(painter: FoldPainter(fold: f, strength: 2.2)),
              ],
            ),
          ),
      ],
    };

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1),
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                children: [
                  for (final t in _Tab.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(t.label),
                        selected: _tab == t,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _tab = _last = t),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 108,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => items[i],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.wide = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final w = wide ? 168.0 : 70.0;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: w,
          child: Column(
            children: [
              Container(
                width: w,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selected ? cs.onSurface : cs.outlineVariant, width: selected ? 2 : 1),
                ),
                child: ClipRRect(borderRadius: BorderRadius.circular(selected ? 10 : 11), child: child),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Au-dessus du clavier, comme Gmail ou Google Docs : gras, italique, souligné, puis « Terminé ».
class FormatBar extends StatelessWidget {
  const FormatBar({
    super.key,
    required this.onBold,
    required this.onItalic,
    required this.onUnderline,
    required this.onDone,
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onUnderline;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 6),
              IconButton(tooltip: 'Gras', icon: const Icon(Icons.format_bold_rounded), onPressed: onBold),
              IconButton(tooltip: 'Italique', icon: const Icon(Icons.format_italic_rounded), onPressed: onItalic),
              IconButton(
                tooltip: 'Souligné',
                icon: const Icon(Icons.format_underlined_rounded),
                onPressed: onUnderline,
              ),
              const Spacer(),
              TextButton(onPressed: onDone, child: const Text('Terminé')),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ],
    ),
  );
}
