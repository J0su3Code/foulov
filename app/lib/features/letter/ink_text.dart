import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'letter_style.dart';
import 'paper_look.dart';

/// Métrique d'écriture commune : interligne fixe, identique sur tous les écrans
/// (la feuille est mise en page à largeur de référence puis mise à l'échelle).
abstract final class LetterMetrics {
  static const refWidth = 360.0;
  static const pitch = 30.0;
  static const baseSize = 17.5;

  static double sizeFor(HandType hand) => baseSize * hand.sizeScale;

  static TextStyle baseStyle(LetterStyle style) {
    final size = sizeFor(style.hand);
    return TextStyle(
      fontFamily: style.hand.family,
      fontSize: size,
      height: pitch / size,
      leadingDistribution: TextLeadingDistribution.even,
      color: style.ink.forPen(style.pen),
      letterSpacing: style.hand == HandType.courierPrime ? 0.2 : 0,
    );
  }

  static StrutStyle strut(LetterStyle style) {
    final size = sizeFor(style.hand);
    return StrutStyle(
      fontFamily: style.hand.family,
      fontSize: size,
      height: pitch / size,
      leadingDistribution: TextLeadingDistribution.even,
      forceStrutHeight: true,
    );
  }

  static final Map<HandType, double> _baselines = {};

  /// Distance du haut d'une ligne à sa ligne de base, pour caler la réglure sous l'écriture.
  static double baselineInLine(LetterStyle style) => _baselines.putIfAbsent(style.hand, () {
    final tp = TextPainter(
      text: TextSpan(text: 'Hg', style: baseStyle(style)),
      strutStyle: strut(style),
      textDirection: TextDirection.ltr,
    )..layout();
    final b = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    tp.dispose();
    return b;
  });
}

/// Construit le texte encré : la plume s'épuise puis est retrempée ; le bic reste régulier.
/// Typographie française : espace fine insécable avant ? ! ; : et dans les guillemets.
String frenchSpacing(String text) =>
    text.replaceAllMapped(RegExp(r' ([?!;:»])'), (m) => '\u202F${m[1]}').replaceAll('« ', '«\u202F');

/// Segment de texte encré : texte + mise en forme légère.
class InkSegment {
  const InkSegment(this.text, {this.bold = false, this.italic = false, this.underline = false, this.marker = false});
  final String text;
  final bool bold;
  final bool italic;
  final bool underline;

  /// Balise de mise en forme (`**`, `*`, `__`) : visible pâle à l'écriture, retirée à la lecture.
  final bool marker;
}

final _markup = RegExp(r'\*\*(.+?)\*\*|__(.+?)__|\*([^*\n]+?)\*');

/// Découpe `**gras**`, `*italique*` et `__souligné__`.
List<InkSegment> parseInk(String text) {
  final out = <InkSegment>[];
  var i = 0;
  for (final m in _markup.allMatches(text)) {
    if (m.start > i) out.add(InkSegment(text.substring(i, m.start)));
    if (m.group(1) != null) {
      out
        ..add(const InkSegment('**', marker: true))
        ..add(InkSegment(m.group(1)!, bold: true))
        ..add(const InkSegment('**', marker: true));
    } else if (m.group(2) != null) {
      out
        ..add(const InkSegment('__', marker: true))
        ..add(InkSegment(m.group(2)!, underline: true))
        ..add(const InkSegment('__', marker: true));
    } else {
      out
        ..add(const InkSegment('*', marker: true))
        ..add(InkSegment(m.group(3)!, italic: true))
        ..add(const InkSegment('*', marker: true));
    }
    i = m.end;
  }
  if (i < text.length) out.add(InkSegment(text.substring(i)));
  return out;
}

/// Texte sans balises (aperçus, notifications, partage).
String plainInk(String text) => parseInk(text).where((s) => !s.marker).map((s) => s.text).join();

/// Construit le texte encré : la plume s'épuise puis est retrempée ; le bic reste régulier.
/// [editing] : garde les balises (même longueur que le texte saisi, indispensable au curseur).
TextSpan inkSpan(
  String text,
  LetterStyle style, {
  required int seed,
  TextStyle? base,
  bool typeset = true,
  bool editing = false,
}) {
  if (typeset && !editing) text = frenchSpacing(text);
  final b = base ?? LetterMetrics.baseStyle(style);
  final ink = style.ink.forPen(style.pen);
  final r = math.Random(seed);
  final plume = style.pen == PenType.plume;
  // Pas d'ombre de texte (« bavure ») : sous Impeller, l'ombre des glyphes composés (à, À…) est
  // dessinée décalée et laisse des lettres fantômes sur la feuille. La plume se lit à sa charge d'encre.
  const List<Shadow>? bleed = null;

  final spans = <InlineSpan>[];
  final words = RegExp(r'\S+|\s+');
  var wordInDip = 0;
  var dipLength = 6 + r.nextInt(6);

  for (final seg in parseInk(text)) {
    if (seg.marker) {
      if (editing) {
        spans.add(
          TextSpan(
            text: seg.text,
            style: TextStyle(color: ink.withValues(alpha: 0.22), fontWeight: FontWeight.w400),
          ),
        );
      }
      continue;
    }
    final fmt = TextStyle(
      fontWeight: seg.bold ? FontWeight.w700 : null,
      fontVariations: seg.bold ? const [FontVariation('wght', 700)] : null,
      fontStyle: seg.italic ? FontStyle.italic : null,
      decoration: seg.underline ? TextDecoration.underline : null,
      decorationColor: ink.withValues(alpha: 0.8),
      decorationThickness: 1.5,
    );
    final children = <TextSpan>[];
    for (final m in words.allMatches(seg.text)) {
      final token = m.group(0)!;
      if (token.trim().isEmpty) {
        children.add(TextSpan(text: token));
        continue;
      }
      double alpha;
      Color color = ink;
      if (plume) {
        final t = wordInDip / dipLength;
        alpha = 1.0 - 0.36 * math.pow(t, 0.85) + (r.nextDouble() - 0.5) * 0.05;
        if (wordInDip == 0) color = Color.lerp(ink, Colors.black, 0.18)!;
        wordInDip++;
        if (wordInDip >= dipLength) {
          wordInDip = 0;
          dipLength = 6 + r.nextInt(6);
        }
      } else {
        alpha = 0.90 + r.nextDouble() * 0.08;
      }
      if (seg.bold) alpha = math.min(1.0, alpha + 0.12);
      children.add(
        TextSpan(
          text: token,
          style: TextStyle(
            color: color.withValues(alpha: alpha.clamp(0.55, 1.0)),
            shadows: bleed,
          ),
        ),
      );
    }
    spans.add(TextSpan(style: fmt, children: children));
  }
  return TextSpan(style: b, children: spans);
}

/// Contrôleur d'édition qui affiche l'encre pendant qu'on écrit.
class InkTextController extends TextEditingController {
  InkTextController({super.text, required this.style, required this.seed, this.underline = false});

  LetterStyle style;
  final int seed;

  /// Titre : souligné à l'encre, comme à la lecture.
  final bool underline;

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    var base = LetterMetrics.baseStyle(this.style);
    if (underline) {
      base = base.copyWith(
        decoration: TextDecoration.underline,
        decorationColor: this.style.ink.forPen(this.style.pen).withValues(alpha: 0.6),
      );
    }
    if (!value.isComposingRangeValid || !withComposing) {
      return inkSpan(text, this.style, seed: seed, base: base, typeset: false, editing: true);
    }
    // Pendant la composition clavier (IME), on garde le soulignement natif.
    return super.buildTextSpan(context: context, style: base, withComposing: withComposing);
  }
}

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String letterDate(DateTime d) => 'le ${d.day == 1 ? '1er' : d.day} ${_months[d.month - 1]} ${d.year}';

String postalDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${(d.year % 100).toString().padLeft(2, '0')}';
