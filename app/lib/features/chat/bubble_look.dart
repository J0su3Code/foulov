import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../theme/foulov_theme.dart';
import '../space/space_service.dart';
import 'wallpaper_painter.dart';

// =====================================================================================================================
// Palettes. Les index voyagent entre les deux téléphones : ne jamais réordonner, seulement ajouter à la fin
// (on peut retoucher une teinte ou un nom ; l'ordre d'affichage se règle avec `order`).
// =====================================================================================================================

/// Couleurs des bulles (« ta couleur ») : des teintes franches et sobres, lisibles en blanc, comme les couleurs de
/// discussion de WhatsApp ou de Messenger. Le style « Dégradé » part d'un ton un peu plus clair de la même couleur.
abstract final class BubbleColors {
  static const List<(String, Color)> all = [
    ('Framboise', Color(0xFFC2185B)),
    ('Rose', Color(0xFFD6336C)),
    ('Orange', Color(0xFFE8590C)),
    ('Ambre', Color(0xFFB06F0E)),
    ('Lilas', Color(0xFF9C36B5)),
    ('Prune', Color(0xFF6E2C6E)),
    ('Bleu nuit', Color(0xFF364FC7)),
    ('Sarcelle', Color(0xFF0C8599)),
    ('Vert', Color(0xFF2B8A3E)),
    ('Graphite', Color(0xFF495057)),
    ('Olive', Color(0xFF5F7A1F)),
    ('Bordeaux', Color(0xFF9F1239)),
    ('Moka', Color(0xFF7F5539)),
    ('Violet', Color(0xFF6741D9)),
    ('Bleu', Color(0xFF1C7ED6)),
    ('Vieux rose', Color(0xFFB76E79)),
    ('FouLove', Color(0xFFE0123A)),
  ];

  /// Couleur par défaut : le rouge FouLove.
  static const fouLove = 16;

  /// Ordre d'affichage : par famille de teintes, le rouge FouLove d'abord.
  static const order = [16, 11, 0, 1, 15, 2, 3, 12, 10, 8, 7, 14, 6, 13, 4, 5, 9];

  /// (ton clair du dégradé, couleur).
  static (Color, Color) of(int? i) {
    final c = all[(i ?? fouLove).clamp(0, all.length - 1)].$2;
    final h = HSLColor.fromColor(c);
    final light = h.withHue((h.hue - 8) % 360).withLightness((h.lightness + .08).clamp(0.0, 1.0)).toColor();
    return (light, c);
  }
}

/// Un fond : dégradé libre à 4 couleurs (palettes de Telegram), couleur unie (comme WhatsApp) ou le fond de l'app.
class Wallpaper {
  const Wallpaper(this.name, this.colors, {this.solid = false});

  final String name;
  final List<Color> colors;
  final bool solid;
}

abstract final class Wallpapers {
  static const all = [
    Wallpaper('Douceur', [Color(0xFFFFE7B2), Color(0xFFE2C0FF), Color(0xFFFFC3B2), Color(0xFFF3C9DF)]),
    Wallpaper('Pêche', [Color(0xFFE8C06E), Color(0xFFF29EBF), Color(0xFFF0E486), Color(0xFFEAA36E)]),
    Wallpaper('Améthyste', [Color(0xFF4F5BD5), Color(0xFF962FBF), Color(0xFFDD6CB9), Color(0xFFFEC496)]),
    Wallpaper('Glycine', [Color(0xFFB493E6), Color(0xFFEAB9D9), Color(0xFF8376C2), Color(0xFFE4B2EA)]),
    Wallpaper('Glacier', [Color(0xFFB2E3DD), Color(0xFFBBEAD5), Color(0xFF9FB0EA), Color(0xFFB0CDEB)]),
    Wallpaper('Miel', [Color(0xFFBAA161), Color(0xFFDDB56D), Color(0xFFCEA668), Color(0xFFFAF4D2)]),
    Wallpaper('Parfum', [Color(0xFFB9E2FF), Color(0xFFECCBFF), Color(0xFFA2B4FF), Color(0xFFDAEACB)]),
    Wallpaper('Pervenche', [Color(0xFFEFB7DC), Color(0xFFC6B1EF), Color(0xFFB1E9EA), Color(0xFF97BEEB)]),
    Wallpaper('Aurore', [Color(0xFFECD893), Color(0xFFE5A1D0), Color(0xFFEDD594), Color(0xFFD1A3E2)]),
    Wallpaper('Cerisier', [Color(0xFFFBD9E6), Color(0xFFFB9AE5), Color(0xFFD5F7FF), Color(0xFF73CAFF)]),
    Wallpaper('Prairie', [Color(0xFFDBDDBB), Color(0xFF6BA587), Color(0xFFD5D88D), Color(0xFF88B884)]),
    Wallpaper('Ciel du soir', [Color(0xFF679CED), Color(0xFFE39FEA), Color(0xFF888DEC), Color(0xFF8ADBF2)]),
    // Le fond de l'app, uni (par défaut) : blanc le jour, presque noir la nuit, comme Messenger ou iMessage.
    Wallpaper('Clarté', [Color(0xFFFFFFFF)], solid: true),
    Wallpaper('Riviera', [Color(0xFF85D685), Color(0xFF67A3F2), Color(0xFF8FE1D6), Color(0xFFDCEB92)]),
    Wallpaper('Sous-bois', [Color(0xFFFBE37D), Color(0xFF336F55), Color(0xFFFFF5C5), Color(0xFF7FA381)]),
    Wallpaper('Carnaval', [Color(0xFFEFD359), Color(0xFFE984D8), Color(0xFFAC86ED), Color(0xFF40CDDE)]),
    Wallpaper('Viola', [Color(0xFFF7DD6D), Color(0xFFE96CAF), Color(0xFFEDAC4C), Color(0xFFA464F4)]),
    Wallpaper('Verger', [Color(0xFFF0C07A), Color(0xFFAFD677), Color(0xFFE4D573), Color(0xFF7FC289)]),
    Wallpaper('Givre', [Color(0xFF6C8CD4), Color(0xFFD4A7C9), Color(0xFFB2B1EE), Color(0xFF9FB5E8)]),
    Wallpaper('Océan', [Color(0xFF527BDD), Color(0xFF009FDD), Color(0xFFA4DBFF), Color(0xFF6FB8F0)]),
    // Couleurs unies, douces comme celles de WhatsApp.
    Wallpaper('Sable', [Color(0xFFEFEAE2)], solid: true),
    Wallpaper('Lin', [Color(0xFFE4DACB)], solid: true),
    Wallpaper('Sauge', [Color(0xFFD3DECB)], solid: true),
    Wallpaper('Brume', [Color(0xFFD3DEE8)], solid: true),
    Wallpaper('Lavis', [Color(0xFFDDD8EA)], solid: true),
    Wallpaper('Rose thé', [Color(0xFFF0DCDC)], solid: true),
    Wallpaper('Pierre', [Color(0xFFDEDEDB)], solid: true),
    Wallpaper('Argile', [Color(0xFFE5CDBE)], solid: true),
    Wallpaper('Menthe', [Color(0xFFCFE6DE)], solid: true),
    Wallpaper('Ciel', [Color(0xFFCFE3F5)], solid: true),
  ];

  /// Fond par défaut : uni, celui de l'app.
  static const clarte = 12;

  static Wallpaper of(int i) => all[i.clamp(0, all.length - 1)];

  /// Dégradés, puis couleurs unies (dans « Fond d'écran »).
  static List<int> get gradients => [
    for (var i = 0; i < all.length; i++)
      if (!all[i].solid) i,
  ];
  static List<int> get solids => [
    for (var i = 0; i < all.length; i++)
      if (all[i].solid && i != clarte) i,
  ];

  /// Les couleurs du fond (4 pour un dégradé, 1 pour un aplat), le jour ou la nuit.
  static List<Color> colors(int i, bool night) {
    final w = of(i);
    if (!night) return w.colors;
    if (i == clarte) return const [Color(0xFF0B0B0C)];
    return [for (final c in w.colors) _dark(c, w.solid)];
  }

  /// Version nuit d'une teinte : très sombre, peu saturée (comme les fonds sombres de Telegram et WhatsApp).
  static Color _dark(Color c, bool solid) {
    final h = HSLColor.fromColor(c);
    return solid
        ? h.withLightness(.07 + h.lightness * .07).withSaturation(h.saturation.clamp(0.0, .25)).toColor()
        : h.withLightness(.06 + h.lightness * .14).withSaturation(h.saturation.clamp(0.0, .45)).toColor();
  }
}

/// Motifs dessinés par-dessus le fond (`Doodles`, de vraies icônes au trait).
abstract final class Patterns {
  static const List<String> all = [
    'Aucun',
    'Amour',
    'Nuit',
    'Quotidien',
    'Musique',
    'Fête',
    'Pois',
    'Pour toujours',
    'Voyage',
    'Nature',
  ];

  /// Ordre d'affichage.
  static const order = [0, 3, 1, 7, 8, 9, 2, 4, 5, 6];
}

/// Thèmes complets : fond, motif, intensité, couleur et style des bulles, forme. Un toucher, et tout s'accorde.
class ChatTheme {
  const ChatTheme(
    this.name, {
    required this.wallpaper,
    required this.pattern,
    this.opacity = 9,
    required this.color,
    this.style = 1,
    this.shape = 1,
  });

  final String name;
  final int wallpaper, pattern, opacity, color, style, shape;

  static const all = [
    ChatTheme('Douce romance', wallpaper: 0, pattern: 1, color: 0, style: 0, shape: 2),
    ChatTheme('Coucher de soleil', wallpaper: 1, pattern: 8, color: 2, style: 0),
    ChatTheme('Nuit étoilée', wallpaper: 11, pattern: 2, color: 13, style: 0),
    ChatTheme('Pervenche', wallpaper: 7, pattern: 6, color: 4, opacity: 7),
    ChatTheme('Glycine', wallpaper: 3, pattern: 7, color: 11),
    ChatTheme('Glacier', wallpaper: 4, pattern: 4, color: 7),
    ChatTheme('Cerisier', wallpaper: 9, pattern: 9, color: 1, shape: 2),
    // Comme WhatsApp : fond sable, gribouillis du quotidien, bulles vertes.
    ChatTheme('Classique', wallpaper: 20, pattern: 3, color: 8, opacity: 8),
    // Le thème de l'app (par défaut) : fond uni, bulles rouges unies. Ajouté à la fin (l'index voyage), montré en premier.
    ChatTheme('FouLove', wallpaper: Wallpapers.clarte, pattern: 0, color: BubbleColors.fouLove),
    ChatTheme('Prairie', wallpaper: 10, pattern: 9, color: 10),
    ChatTheme('Améthyste', wallpaper: 2, pattern: 5, color: 6, style: 0),
    ChatTheme('Océan', wallpaper: 19, pattern: 8, color: 14),
    ChatTheme('Miel', wallpaper: 5, pattern: 3, color: 12),
    ChatTheme('Pierre', wallpaper: 26, pattern: 0, color: 9),
  ];

  /// Index du thème par défaut.
  static const fouLove = 8;

  /// Ordre d'affichage : le thème FouLove d'abord, puis les autres.
  static const order = [8, 7, 0, 1, 9, 5, 11, 2, 3, 4, 6, 10, 12, 13];
}

// =====================================================================================================================
// Bulles
// =====================================================================================================================

/// Apparence des bulles, choisie à deux (« Personnaliser ») et partagée chiffrée.
///
/// - Tes bulles : ta couleur, selon le style (dégradé, uni, verre dépoli, contour).
/// - Ses bulles : neutres, teintées de sa couleur à lui (s'il en a choisi une).
/// - Forme : 0 carrées, 1 arrondies, 2 très douces. Taille du texte : propre à chaque téléphone.
class BubbleLook extends InheritedWidget {
  const BubbleLook({
    super.key,
    required this.shape,
    required this.mine,
    required this.theirs,
    this.style = 0,
    this.textScale = 1,
    this.plain = false,
    required super.child,
  });

  factory BubbleLook.from(SpaceService s, {Key? key, required Widget child}) => BubbleLook(
    key: key,
    shape: s.bubbleShape,
    mine: BubbleColors.of(s.myColor),
    theirs: s.partnerColor == null ? null : BubbleColors.of(s.partnerColor).$1,
    style: s.bubbleStyle,
    textScale: const [.9, 1.0, 1.15][s.textSize],
    plain: s.wallpaper == '${Wallpapers.clarte}',
    child: child,
  );

  final int shape, style;
  final (Color, Color) mine;
  final Color? theirs;
  final double textScale;

  /// Fond uni de l'app : ses bulles sont grises, sans contour ni ombre.
  final bool plain;

  static BubbleLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BubbleLook>() ??
      const BubbleLook(
        shape: 1,
        style: 1,
        mine: (Color(0xFFF0334F), Color(0xFFE0123A)),
        theirs: null,
        plain: true,
        child: SizedBox(),
      );

  Radius get radius => Radius.circular(switch (shape) {
    0 => 8,
    1 => 18,
    _ => 22,
  });

  Radius get tail => Radius.circular(shape == 0 ? 3 : 6);

  /// Taille du texte des messages.
  double get fontSize => 15.5 * textScale;

  /// Dégradé (0) ou uni. Les anciens styles « verre » et « contour » (2, 3) s'affichent unis.
  bool get gradient => style == 0;

  Color fg(BuildContext context, bool fromMe) => fromMe ? Colors.white : context.love.onTheirBubble;

  /// Couleur des coches « lu » sur mes bulles : ni blanc (le texte), ni la teinte de la bulle, comme le bleu de
  /// WhatsApp sur ses bulles vertes. Un ton clair choisi à l'opposé de la couleur de la bulle : ciel sur les rouges,
  /// roses, oranges, bruns et le gris ; menthe sur les bleus et violets ; citron sur les verts.
  Color get readTick => readTickOn(mine.$2);

  static Color readTickOn(Color bubble) {
    final h = HSLColor.fromColor(bubble);
    if (h.saturation < .15) return _sky;
    final hue = h.hue;
    if (hue >= 330 || hue < 70) return _sky;
    if (hue < 200) return _lemon;
    return _mint;
  }

  static const _sky = Color(0xFF9BE7FF), _mint = Color(0xFF8FF0C0), _lemon = Color(0xFFFFE680);

  BoxDecoration box(BuildContext context, {required bool fromMe, required BorderRadius radius}) {
    final night = context.night;
    if (fromMe) {
      return gradient
          ? BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [mine.$1, mine.$2],
              ),
            )
          : BoxDecoration(borderRadius: radius, color: mine.$2);
    }
    // Sur le fond uni : gris, à plat. Sur un fond coloré ou une photo : blanc (gris foncé la nuit), une ombre à peine.
    final base = plain ? context.love.theirBubble : (night ? const Color(0xFF232326) : Colors.white);
    return BoxDecoration(
      borderRadius: radius,
      color: theirs == null ? base : Color.lerp(base, theirs, night ? .22 : .12),
      boxShadow: plain || night
          ? null
          : [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 2, offset: const Offset(0, 1))],
    );
  }

  @override
  bool updateShouldNotify(BubbleLook old) =>
      old.shape != shape ||
      old.mine != mine ||
      old.theirs != theirs ||
      old.style != style ||
      old.textScale != textScale ||
      old.plain != plain;
}

// =====================================================================================================================
// Fond
// =====================================================================================================================

/// Fond de la conversation : dégradé libre à 4 couleurs (calcul de Telegram) qui glisse d'un cran à chaque message
/// envoyé (`bump`), motif par-dessus, ou votre photo floutée et assombrie à votre goût.
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({
    super.key,
    required this.space,
    required this.child,
    this.thumbnail = false,
    this.wallpaper,
    this.pattern,
    this.patternOpacity,
    this.photoBlur,
    this.photoDim,
  });

  final SpaceService space;
  final Widget child;

  /// Aperçu d'un fond pas encore choisi (« Fond d'écran ») : remplace le réglage du couple.
  final String? wallpaper;
  final int? pattern, patternOpacity, photoBlur, photoDim;

  /// Petite vignette (choix d'un thème) : pas de photo, motif plus serré.
  final bool thumbnail;

  /// Incrémenté à chaque message envoyé : les couleurs du dégradé changent de place.
  static final step = ValueNotifier<int>(0);
  static void bump() => step.value++;

  @override
  Widget build(BuildContext context) {
    final wall = wallpaper ?? space.wallpaper;
    final pattern = this.pattern ?? space.pattern;
    final photo = !thumbnail && wall == 'photo' ? space.wallpaperPhoto : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo == null)
          ValueListenableBuilder(
            valueListenable: step,
            builder: (context, s, _) => TweenAnimationBuilder<double>(
              tween: Tween(end: thumbnail ? 0 : s.toDouble()),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOutCubic,
              builder: (context, phase, _) => WallpaperView(
                index: int.tryParse(wall) ?? Wallpapers.clarte,
                pattern: pattern,
                intensity: patternOpacity ?? space.patternOpacity,
                phase: phase,
                scale: thumbnail ? .5 : 1,
              ),
            ),
          )
        else
          FutureBuilder(
            future: space.open(photo.mediaId),
            builder: (context, snap) {
              final bytes = snap.data ?? (photo.media.thumb.isEmpty ? null : photo.media.thumb);
              if (bytes == null) return ColoredBox(color: context.cs.surface);
              final blur = (photoBlur ?? space.photoBlur).toDouble();
              return Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    enabled: blur > 0,
                    imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal),
                    child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
                  ),
                  ColoredBox(color: Colors.black.withValues(alpha: (photoDim ?? space.photoDim) / 100)),
                ],
              );
            },
          ),
        child,
      ],
    );
  }
}

/// Un fond de la liste, peint (vignettes, aperçus, conversation).
class WallpaperView extends StatelessWidget {
  const WallpaperView({
    super.key,
    required this.index,
    this.pattern = 0,
    this.intensity = 9,
    this.phase = 0,
    this.scale = 1,
  });

  final int index, pattern, intensity;
  final double phase, scale;

  @override
  Widget build(BuildContext context) {
    final night = context.night;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: WallpaperPainter(
          day: Wallpapers.colors(index, false),
          night: Wallpapers.colors(index, true),
          isNight: night,
          reveal: !Wallpapers.of(index).solid,
          pattern: pattern,
          intensity: intensity,
          phase: phase,
          scale: scale,
        ),
      ),
    );
  }
}
