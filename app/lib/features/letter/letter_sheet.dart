import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';

import 'letter_style.dart';
import 'ink_text.dart';
import 'letter_painters.dart';
import 'paper_look.dart';

/// L'objet lettre (repris de Lettre Ouverte) : rendu identique quel que soit le thème de l'app et l'écran.
/// Mise en page à [LetterMetrics.refWidth] puis mise à l'échelle de la largeur disponible.
class LetterSheet extends StatelessWidget {
  const LetterSheet({
    super.key,
    required this.style,
    required this.seed,
    this.title,
    this.body = '',
    this.date,
    this.signature,
    this.maxBodyLines,
    this.editor,
    this.titleEditor,
    this.photo,
    this.light = const SheetLight.day(),
    this.fullPage = true,
    this.headerLines = 0,
  });

  final LetterStyle style;
  final int seed;
  final String? title;
  final String body;
  final DateTime? date;
  final String? signature;

  /// Aperçu (La Table) : corps tronqué.
  final int? maxBodyLines;

  /// Écriture : remplace le corps par un champ d'édition aligné sur la réglure.
  final Widget? editor;
  final Widget? titleEditor;
  final Widget? photo;
  final SheetLight light;

  /// Feuille au format A5 minimum (lecture, écriture). Faux pour les aperçus.
  final bool fullPage;

  /// Lignes laissées libres en haut (place du timbre sur La Table), en multiples de l'interligne.
  final int headerLines;

  static const _aspect = 1.414;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.fitWidth,
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: LetterMetrics.refWidth,
        child: _Sheet(sheet: this),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.sheet});
  final LetterSheet sheet;

  @override
  Widget build(BuildContext context) {
    final s = sheet.style;
    final look = s.paper.look;
    const pitch = LetterMetrics.pitch;
    final ruled = s.ruling == PaperRuling.seyes || s.ruling == PaperRuling.lined;
    final marginX = s.ruling == PaperRuling.seyes ? 62.0 : 46.0;
    final left = ruled ? marginX + 10 : 36.0;
    const right = 30.0;
    final top = pitch * (1.4 + sheet.headerLines);
    final firstBaseline = top + LetterMetrics.baselineInLine(s) - 0.5;
    final ink = s.ink.forPen(s.pen);
    final base = LetterMetrics.baseStyle(s);
    final strut = LetterMetrics.strut(s);

    Widget line(String text, {TextAlign align = TextAlign.left, bool underline = false}) => Text.rich(
      inkSpan(text, s, seed: sheet.seed + text.length),
      textAlign: align,
      strutStyle: strut,
      style: underline
          ? base.copyWith(decoration: TextDecoration.underline, decorationColor: ink.withValues(alpha: 0.6))
          : base,
    );

    final paragraphs = sheet.body.split(RegExp(r'\n')).map((p) => p.isEmpty ? p : '  $p').join('\n');

    final content = Padding(
      padding: EdgeInsets.fromLTRB(left, top, right, pitch * 1.6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sheet.date != null) line(letterDate(sheet.date!), align: TextAlign.right),
          const SizedBox(height: pitch),
          if (sheet.titleEditor != null)
            sheet.titleEditor!
          else if (sheet.title != null && sheet.title!.trim().isNotEmpty) ...[
            line(sheet.title!.trim(), underline: true),
          ],
          if (sheet.editor != null)
            sheet.editor!
          else
            Text.rich(
              inkSpan(paragraphs, s, seed: sheet.seed),
              strutStyle: strut,
              style: base,
              maxLines: sheet.maxBodyLines,
              overflow: sheet.maxBodyLines != null ? TextOverflow.ellipsis : null,
            ),
          if (sheet.photo != null) ...[
            const SizedBox(height: pitch),
            Align(
              alignment: Alignment.center,
              child: _PitchSnap(child: sheet.photo!),
            ),
          ],
          const SizedBox(height: pitch),
          if (sheet.signature != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: line(sheet.signature!, align: TextAlign.right),
            ),
        ],
      ),
    );

    Widget stack = Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: PaperPainter(
              look: look,
              seed: sheet.seed,
              light: sheet.light,
              lightPass: false,
              aged: s.border == PaperBorder.aged,
            ),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: RulingPainter(
              ruling: s.ruling,
              look: look,
              pitch: pitch,
              firstBaseline: firstBaseline,
              marginX: marginX,
            ),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: BorderPainter(border: s.border, seed: sheet.seed),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: sheet.fullPage ? LetterMetrics.refWidth * LetterSheet._aspect : 0),
          child: content,
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: FoldPainter(fold: s.fold, strength: sheet.light.lamp ? 1.6 : 1),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: PaperPainter(look: look, seed: sheet.seed, light: sheet.light, lightPass: true),
            ),
          ),
        ),
      ],
    );

    if (s.border == PaperBorder.deckled) {
      stack = ClipPath(clipper: DeckleClipper(sheet.seed), child: stack);
    }
    return stack;
  }
}

/// Cale la hauteur d'un élément (photo) sur un multiple de l'interligne pour garder l'écriture sur la réglure.
class _PitchSnap extends StatelessWidget {
  const _PitchSnap({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _SnapLayout(child: child);
  }
}

class _SnapLayout extends SingleChildRenderObjectWidget {
  const _SnapLayout({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSnap();
}

class _RenderSnap extends RenderProxyBox {
  @override
  void performLayout() {
    child!.layout(constraints.loosen(), parentUsesSize: true);
    const p = LetterMetrics.pitch;
    final h = (child!.size.height / p).ceil() * p;
    size = constraints.constrain(Size(child!.size.width, h));
  }
}
