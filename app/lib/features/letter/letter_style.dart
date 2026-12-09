import 'package:flutter/material.dart';

/// Modèle central du "support d'écriture" d'une lettre :
/// papier (texture + teinte) + réglages sur-mesure (réglure, bordure, pliage)
/// + écriture (police manuscrite ou plume) + encre (couleur et densité).
///
/// Repris de l'app Lettre Ouverte. Les valeurs `db` voyagent avec la lettre (`LetterStyle.encode`) :
/// ne jamais les renommer (une lettre déjà envoyée retomberait sur la valeur par défaut).

// ---------------------------------------------------------------------------
// 1. Papiers (teinte, grain, fibres, chaleur)
// ---------------------------------------------------------------------------
enum PaperType {
  porcelaine(
    db: 'porcelaine',
    label: 'Porcelaine',
    subtitle: 'Vélin d\'Arches 300g',
    tone: Color(0xFFFFFCF5),
    grain: 0.032,
    fiber: 0.35,
    warmth: 0.05,
  ),
  ivoire(
    db: 'ivoire',
    label: 'Ivoire',
    subtitle: 'Vergé de Hollande',
    tone: Color(0xFFF1E8D5),
    grain: 0.042,
    fiber: 0.50,
    warmth: 0.38,
  ),
  parchemin(
    db: 'parchemin',
    label: 'Parchemin',
    subtitle: 'Manuscrit ancien',
    tone: Color(0xFFE3CFA8),
    grain: 0.062,
    fiber: 0.72,
    warmth: 0.68,
  ),
  kraft(
    db: 'kraft',
    label: 'Kraft',
    subtitle: 'Fibre brute d\'atelier',
    tone: Color(0xFFCBB084),
    grain: 0.058,
    fiber: 0.88,
    warmth: 0.58,
  ),
  avion(
    db: 'avion',
    label: 'Par Avion',
    subtitle: 'Pelure outre-mer 45g',
    tone: Color(0xFFDCE5EC),
    grain: 0.028,
    fiber: 0.58,
    warmth: -0.32,
  ),
  journal(
    db: 'journal',
    label: 'Carnet Rosé',
    subtitle: 'Buvard poudré',
    tone: Color(0xFFF4E6DF),
    grain: 0.038,
    fiber: 0.45,
    warmth: 0.25,
  );

  const PaperType({
    required this.db,
    required this.label,
    required this.subtitle,
    required this.tone,
    required this.grain,
    required this.fiber,
    required this.warmth,
  });

  final String db;
  final String label;
  final String subtitle;

  /// Teinte de base du papier (mode clair). Sert au shader et au fallback.
  final Color tone;

  /// Force du grain (bruit fractal).
  final double grain;

  /// Force des fibres.
  final double fiber;

  /// Bascule chaud (+) / froid (−) de la teinte.
  final double warmth;

  static PaperType fromDb(String? v) => values.firstWhere((p) => p.db == v, orElse: () => PaperType.porcelaine);

  /// Couleur de fond (fallback sans shader). En mode sombre, on conserve
  /// la teinte chaude du papier légèrement tamisée pour ne pas perdre l'identité.
  Color color({bool dark = false}) {
    if (dark) {
      return Color.lerp(tone, const Color(0xFF28221D), 0.72)!;
    }
    return tone;
  }

  Color get shaderBase => tone;
  double get shaderGrain => grain;
  double get shaderFiber => fiber;
  double get shaderWarmth => warmth;
}

// ---------------------------------------------------------------------------
// 2. Réglures (lignes du papier)
// ---------------------------------------------------------------------------
enum PaperRuling {
  none(db: 'none', label: 'Vierge', description: 'Feuille libre sans lignes'),
  lined(db: 'lined', label: 'Ligné', description: 'Fines lignes d\'écriture'),
  seyes(db: 'seyes', label: 'Grands carreaux', description: 'Cahier d\'écolier Seyès avec marge rouge'),
  grid(db: 'grid', label: 'Petits carreaux', description: 'Quadrillage 5×5 d\'architecte'),
  dotted(db: 'dotted', label: 'Pointillé', description: 'Repères discrets de carnet');

  const PaperRuling({required this.db, required this.label, required this.description});

  final String db;
  final String label;
  final String description;

  static PaperRuling fromDb(String? v) => values.firstWhere((r) => r.db == v, orElse: () => PaperRuling.none);
}

// ---------------------------------------------------------------------------
// 3. Bordures & Finitions du papier
// ---------------------------------------------------------------------------
enum PaperBorder {
  clean(db: 'clean', label: 'Franche', description: 'Coupe nette de papeterie'),
  deckled(db: 'deckled', label: 'Frangée', description: 'Bords déchirés à la cuve'),
  airmail(db: 'airmail', label: 'Par Avion', description: 'Liseré tricolore postal rouge & bleu'),
  gilded(db: 'gilded', label: 'Filet d\'or', description: 'Double encadrement doré classique'),
  aged(db: 'aged', label: 'Patinée', description: 'Coins brunis par le temps'),
  mourning(db: 'mourning', label: 'Filet d\'encre', description: 'Cadre fin solennel à l\'encre');

  const PaperBorder({required this.db, required this.label, required this.description});

  final String db;
  final String label;
  final String description;

  static PaperBorder fromDb(String? v) => values.firstWhere((b) => b.db == v, orElse: () => PaperBorder.clean);
}

// ---------------------------------------------------------------------------
// 4. Pliage postal
// ---------------------------------------------------------------------------
enum PaperFold {
  none(db: 'none', label: 'À plat', description: 'Sans trace de pli'),
  trifold(db: 'trifold', label: 'En trois', description: 'Deux plis horizontaux d\'enveloppe'),
  bifold(db: 'bifold', label: 'En deux', description: 'Un pli central horizontal'),
  cross(db: 'cross', label: 'En quatre', description: 'Pliage croisé ancien');

  const PaperFold({required this.db, required this.label, required this.description});

  final String db;
  final String label;
  final String description;

  static PaperFold fromDb(String? v) => values.firstWhere((f) => f.db == v, orElse: () => PaperFold.none);
}

// ---------------------------------------------------------------------------
// 5. Écritures (hand)
// ---------------------------------------------------------------------------
enum HandType {
  literata(
    db: 'literata',
    label: 'Imprimée',
    subtitle: 'Caractère de livre, sobre',
    family: 'Literata',
    sizeScale: 1.0,
    height: 1.82,
  ),
  caveat(
    db: 'caveat',
    label: 'Spontanée',
    subtitle: 'Main vive et ronde',
    family: 'Caveat',
    sizeScale: 1.22,
    height: 1.52,
  ),
  homemadeApple(
    db: 'homemade-apple',
    label: 'Cursive d\'antan',
    subtitle: 'Liée, à l\'ancienne',
    family: 'HomemadeApple',
    sizeScale: 0.92,
    height: 2.0,
  ),
  shadowsIntoLight(
    db: 'shadows-into-light',
    label: 'Fine',
    subtitle: 'Élancée, carnet intime',
    family: 'ShadowsIntoLight',
    sizeScale: 1.12,
    height: 1.68,
  ),
  courierPrime(
    db: 'courier-prime',
    label: 'Machine à écrire',
    subtitle: 'Olivetti, ruban encré',
    family: 'CourierPrime',
    sizeScale: 0.98,
    height: 1.72,
  );

  const HandType({
    required this.db,
    required this.label,
    required this.subtitle,
    required this.family,
    required this.sizeScale,
    required this.height,
  });

  final String db;
  final String label;
  final String subtitle;
  final String family;
  final double sizeScale;
  final double height;

  static HandType fromDb(String? v) => values.firstWhere((h) => h.db == v, orElse: () => HandType.literata);

  /// Écriture manuscrite (rendu via trait synthétique `ManuscriptText`).
  bool get isManuscript =>
      this == HandType.caveat || this == HandType.homemadeApple || this == HandType.shadowsIntoLight;

  TextStyle style({required double size, required Color color}) =>
      TextStyle(fontFamily: family, fontSize: size * sizeScale, height: height, color: color);
}

// ---------------------------------------------------------------------------
// 6. Encres (couleur du stylo / de la plume)
// ---------------------------------------------------------------------------
enum InkColor {
  noir(
    db: 'noir',
    label: 'Noir',
    subtitle: 'Encre de Chine profonde',
    value: Color(0xFF1B1E24),
    deep: Color(0xFF0C0E12),
    darkValue: Color(0xFFE8E2D6),
    darkDeep: Color(0xFFF6F1E8),
  ),
  bleu(
    db: 'bleu',
    label: 'Bleu',
    subtitle: 'Bleu d\'écolier & stylo bille',
    value: Color(0xFF163070),
    deep: Color(0xFF0A1942),
    darkValue: Color(0xFF9AB2E8),
    darkDeep: Color(0xFFBDD0F7),
  ),
  sepia(
    db: 'sepia',
    label: 'Sépia',
    subtitle: 'Brou de noix vieilli',
    value: Color(0xFF4E331E),
    deep: Color(0xFF301D0E),
    darkValue: Color(0xFFD5B590),
    darkDeep: Color(0xFFEAD2B5),
  ),
  rouge(
    db: 'rouge',
    label: 'Carmin',
    subtitle: 'Bordeaux d\'annotation',
    value: Color(0xFF7C1E26),
    deep: Color(0xFF4F0E15),
    darkValue: Color(0xFFE09199),
    darkDeep: Color(0xFFF2B6BC),
  ),
  vert(
    db: 'vert',
    label: 'Vert',
    subtitle: 'Encre d\'apothicaire',
    value: Color(0xFF1B4332),
    deep: Color(0xFF0E261C),
    darkValue: Color(0xFF95C5AE),
    darkDeep: Color(0xFFB7DEC9),
  ),
  violet(
    db: 'violet',
    label: 'Violette',
    subtitle: 'Encre d\'école communale',
    value: Color(0xFF432359),
    deep: Color(0xFF281238),
    darkValue: Color(0xFFC2A3D9),
    darkDeep: Color(0xFFDCC3EE),
  );

  const InkColor({
    required this.db,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.deep,
    required this.darkValue,
    required this.darkDeep,
  });

  final String db;
  final String label;
  final String subtitle;
  final Color value;
  final Color deep;
  final Color darkValue;
  final Color darkDeep;

  static InkColor fromDb(String? v) => values.firstWhere((i) => i.db == v, orElse: () => InkColor.noir);

  Color color({bool dark = false}) => dark ? darkValue : value;

  Gradient gradient({bool dark = false}) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      (dark ? darkValue : value).withValues(alpha: 0.84),
      (dark ? darkDeep : deep),
      (dark ? darkValue : value).withValues(alpha: 0.90),
    ],
    stops: const [0.0, 0.55, 1.0],
  );
}

// ---------------------------------------------------------------------------
// 6bis. Outil d'écriture (colonne `pen`, V8)
// ---------------------------------------------------------------------------
enum PenType {
  plume(db: 'plume', label: 'Plume', subtitle: 'Pleins, déliés, encre qui s\'épuise'),
  bic(db: 'bic', label: 'Bic', subtitle: 'Trait régulier, légèrement brillant');

  const PenType({required this.db, required this.label, required this.subtitle});

  final String db;
  final String label;
  final String subtitle;

  static PenType fromDb(String? v) => values.firstWhere((p) => p.db == v, orElse: () => PenType.plume);
}

// ---------------------------------------------------------------------------
// 7. Conteneur complet du style d'une lettre
// ---------------------------------------------------------------------------
class LetterStyle {
  const LetterStyle({
    this.paper = PaperType.porcelaine,
    this.hand = HandType.literata,
    this.ink = InkColor.noir,
    this.ruling = PaperRuling.none,
    this.border = PaperBorder.clean,
    this.fold = PaperFold.none,
    this.pen = PenType.plume,
  });

  final PaperType paper;
  final HandType hand;
  final InkColor ink;
  final PaperRuling ruling;
  final PaperBorder border;
  final PaperFold fold;
  final PenType pen;

  LetterStyle copyWith({
    PaperType? paper,
    HandType? hand,
    InkColor? ink,
    PaperRuling? ruling,
    PaperBorder? border,
    PaperFold? fold,
    PenType? pen,
  }) => LetterStyle(
    paper: paper ?? this.paper,
    hand: hand ?? this.hand,
    ink: ink ?? this.ink,
    ruling: ruling ?? this.ruling,
    border: border ?? this.border,
    fold: fold ?? this.fold,
    pen: pen ?? this.pen,
  );

  @override
  bool operator ==(Object other) =>
      other is LetterStyle &&
      other.paper == paper &&
      other.hand == hand &&
      other.ink == ink &&
      other.ruling == ruling &&
      other.border == border &&
      other.fold == fold &&
      other.pen == pen;

  @override
  int get hashCode => Object.hash(paper, hand, ink, ruling, border, fold, pen);

  /// Clés courtes du format envoyé avec la lettre (« p=ivoire;h=caveat;… »). Valeurs = `db` de Lettre Ouverte.
  String encode() => 'p=${paper.db};h=${hand.db};i=${ink.db};r=${ruling.db};b=${border.db};f=${fold.db};n=${pen.db}';

  /// Lit une mise en forme reçue. Vide ou inconnue : feuille simple (porcelaine, écriture imprimée, encre noire).
  factory LetterStyle.decode(String s) {
    final m = <String, String>{
      for (final kv in s.split(';'))
        if (kv.contains('=')) kv.substring(0, kv.indexOf('=')): kv.substring(kv.indexOf('=') + 1),
    };
    return LetterStyle(
      paper: PaperType.fromDb(m['p']),
      hand: HandType.fromDb(m['h']),
      ink: InkColor.fromDb(m['i']),
      ruling: PaperRuling.fromDb(m['r']),
      border: PaperBorder.fromDb(m['b']),
      fold: PaperFold.fromDb(m['f']),
      pen: PenType.fromDb(m['n']),
    );
  }
}
