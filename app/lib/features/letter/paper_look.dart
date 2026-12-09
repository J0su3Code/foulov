import 'package:flutter/material.dart';

import 'letter_style.dart';

/// Matière physique de chaque papier (indépendante du thème de l'app).
class PaperLook {
  const PaperLook({
    required this.tone,
    required this.relief,
    required this.fibers,
    required this.cloud,
    required this.inclusions,
    required this.patina,
    required this.rule,
    required this.margin,
  });

  final Color tone;
  final double relief;
  final double fibers;
  final double cloud;
  final double inclusions;
  final double patina;

  /// Couleur des lignes de réglure adaptée au papier.
  final Color rule;

  /// Marge rouge (Seyès / ligné).
  final Color margin;
}

extension PaperTypeLook on PaperType {
  PaperLook get look => switch (this) {
    PaperType.porcelaine => const PaperLook(
      tone: Color(0xFFFCF9F0),
      relief: 0.55,
      fibers: 0.5,
      cloud: 0.35,
      inclusions: 0.0,
      patina: 0.05,
      rule: Color(0xFF8E9BC4),
      margin: Color(0xFFD9575E),
    ),
    PaperType.ivoire => const PaperLook(
      tone: Color(0xFFF5EDD8),
      relief: 0.7,
      fibers: 0.75,
      cloud: 0.55,
      inclusions: 0.05,
      patina: 0.14,
      rule: Color(0xFF9C9FBF),
      margin: Color(0xFFCF5A5A),
    ),
    PaperType.parchemin => const PaperLook(
      tone: Color(0xFFECDBB4),
      relief: 0.95,
      fibers: 0.9,
      cloud: 1.0,
      inclusions: 0.18,
      patina: 0.38,
      rule: Color(0xFF9F8E6E),
      margin: Color(0xFFB4564A),
    ),
    PaperType.kraft => const PaperLook(
      tone: Color(0xFFC9A676),
      relief: 1.0,
      fibers: 1.0,
      cloud: 0.8,
      inclusions: 0.9,
      patina: 0.2,
      rule: Color(0xFF7F6440),
      margin: Color(0xFF9E3A2F),
    ),
    PaperType.avion => const PaperLook(
      tone: Color(0xFFE3EBF2),
      relief: 0.4,
      fibers: 0.65,
      cloud: 0.5,
      inclusions: 0.0,
      patina: 0.04,
      rule: Color(0xFF8DA0BE),
      margin: Color(0xFFD4545B),
    ),
    PaperType.journal => const PaperLook(
      tone: Color(0xFFF4E6DF),
      relief: 0.6,
      fibers: 0.6,
      cloud: 0.45,
      inclusions: 0.04,
      patina: 0.1,
      rule: Color(0xFFB59AA6),
      margin: Color(0xFFCB5C67),
    ),
  };
}

/// Couleur d'encre réelle (identique dans les deux thèmes : c'est l'objet de l'auteur).
extension InkLook on InkColor {
  Color get ink => switch (this) {
    InkColor.noir => const Color(0xFF1F2027),
    InkColor.bleu => const Color(0xFF1D3A8C),
    InkColor.sepia => const Color(0xFF5A381E),
    InkColor.rouge => const Color(0xFF9C1A22),
    InkColor.vert => const Color(0xFF1D5939),
    InkColor.violet => const Color(0xFF4A2A7D),
  };

  /// Le bic bleu est plus vif que l'encre de plume bleue.
  Color forPen(PenType pen) => pen == PenType.bic && this == InkColor.bleu ? const Color(0xFF2846B4) : ink;
}
