import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Shader du dégradé libre (`shaders/gradient.frag`), chargé une fois au démarrage.
class WallpaperAssets {
  WallpaperAssets._();

  static ui.FragmentProgram? program;

  /// Prévient les peintres quand le shader est prêt.
  static final ValueNotifier<bool> loaded = ValueNotifier(false);

  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      program = await ui.FragmentProgram.fromAsset('shaders/gradient.frag');
      loaded.value = true;
    } catch (e) {
      debugPrint('WallpaperAssets.load: $e'); // repli : dégradé linéaire
    }
  }
}

/// Les 8 positions de Telegram ; une « phase » prend une position sur deux, et glisse d'un cran à chaque message.
const _spots = [
  Offset(.80, .10),
  Offset(.60, .20),
  Offset(.35, .25),
  Offset(.25, .60),
  Offset(.20, .90),
  Offset(.40, .80),
  Offset(.65, .75),
  Offset(.75, .40),
];

List<Offset> _positions(double phase) {
  final base = phase.floor();
  final t = phase - base;
  return [for (var i = 0; i < 4; i++) Offset.lerp(_spots[(base + 2 * i) % 8], _spots[(base + 2 * i + 1) % 8], t)!];
}

/// Pinceau du dégradé libre pour un rectangle donné.
Paint gradientPaint(List<Color> colors, Rect rect, double phase) {
  final program = WallpaperAssets.program;
  if (program == null || colors.length < 4) {
    return Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
  }
  final s = program.fragmentShader();
  final p = _positions(phase);
  var i = 0;
  s
    ..setFloat(i++, rect.width)
    ..setFloat(i++, rect.height);
  for (final c in colors.take(4)) {
    s
      ..setFloat(i++, c.r)
      ..setFloat(i++, c.g)
      ..setFloat(i++, c.b);
  }
  for (final o in p) {
    s
      ..setFloat(i++, o.dx)
      ..setFloat(i++, o.dy);
  }
  return Paint()..shader = s;
}

/// Motifs « gribouillis » à la WhatsApp / Telegram : de vraies icônes au trait (Material), semées sans alignement
/// (échantillonnage de Poisson sur une tuile qui se raccorde), tournées et de tailles légèrement différentes.
abstract final class Doodles {
  static const tile = 360.0;

  static const sets = <int, List<IconData>>{
    // 1 Amour
    1: [
      Icons.favorite_border,
      Icons.mail_outline,
      Icons.local_florist_outlined,
      Icons.diamond_outlined,
      Icons.cake_outlined,
      Icons.wine_bar_outlined,
      Icons.card_giftcard_outlined,
      Icons.auto_awesome_outlined,
      Icons.local_cafe_outlined,
      Icons.photo_camera_outlined,
      Icons.volunteer_activism_outlined,
      Icons.music_note_outlined,
      Icons.favorite_border,
    ],
    // 2 Nuit
    2: [
      Icons.nightlight_outlined,
      Icons.star_border,
      Icons.bedtime_outlined,
      Icons.cloud_outlined,
      Icons.rocket_outlined,
      Icons.dark_mode_outlined,
      Icons.auto_awesome_outlined,
      Icons.brightness_3_outlined,
      Icons.flare,
      Icons.star_border,
    ],
    // 3 Quotidien
    3: [
      Icons.local_cafe_outlined,
      Icons.home_outlined,
      Icons.chat_bubble_outline,
      Icons.phone_iphone,
      Icons.local_pizza_outlined,
      Icons.movie_outlined,
      Icons.menu_book_outlined,
      Icons.pets,
      Icons.headphones_outlined,
      Icons.icecream_outlined,
      Icons.directions_bike,
      Icons.sports_esports_outlined,
      Icons.ramen_dining_outlined,
      Icons.bakery_dining_outlined,
      Icons.shopping_bag_outlined,
      Icons.photo_camera_outlined,
    ],
    // 4 Musique
    4: [
      Icons.music_note_outlined,
      Icons.headphones_outlined,
      Icons.piano_outlined,
      Icons.mic_none_outlined,
      Icons.album_outlined,
      Icons.radio_outlined,
      Icons.speaker_outlined,
      Icons.nightlife_outlined,
      Icons.graphic_eq,
      Icons.audiotrack_outlined,
      Icons.library_music_outlined,
    ],
    // 5 Fête
    5: [
      Icons.celebration_outlined,
      Icons.cake_outlined,
      Icons.card_giftcard_outlined,
      Icons.local_bar_outlined,
      Icons.wine_bar_outlined,
      Icons.emoji_events_outlined,
      Icons.auto_awesome_outlined,
      Icons.star_border,
      Icons.nightlife_outlined,
      Icons.redeem,
      Icons.music_note_outlined,
      Icons.local_activity_outlined,
    ],
    // 7 Pour toujours
    7: [
      Icons.all_inclusive,
      Icons.diamond_outlined,
      Icons.favorite_border,
      Icons.cottage_outlined,
      Icons.vpn_key_outlined,
      Icons.lock_outline,
      Icons.mail_outline,
      Icons.auto_awesome_outlined,
      Icons.local_florist_outlined,
      Icons.favorite_border,
    ],
    // 8 Voyage
    8: [
      Icons.flight_outlined,
      Icons.beach_access_outlined,
      Icons.luggage_outlined,
      Icons.map_outlined,
      Icons.landscape_outlined,
      Icons.sailing_outlined,
      Icons.train_outlined,
      Icons.hiking_outlined,
      Icons.photo_camera_outlined,
      Icons.explore_outlined,
      Icons.castle_outlined,
      Icons.anchor_outlined,
      Icons.wb_sunny_outlined,
    ],
    // 9 Nature
    9: [
      Icons.eco_outlined,
      Icons.local_florist_outlined,
      Icons.park_outlined,
      Icons.water_drop_outlined,
      Icons.wb_sunny_outlined,
      Icons.filter_vintage_outlined,
      Icons.spa_outlined,
      Icons.grass_outlined,
      Icons.forest_outlined,
      Icons.cloud_outlined,
      Icons.pets,
      Icons.umbrella_outlined,
    ],
  };

  static final _cache = <int, ui.Picture>{};

  /// Une tuile du motif, dessinée une fois en noir opaque (la couleur est posée au dessin).
  static ui.Picture? picture(int kind) {
    if (kind <= 0) return null;
    return _cache[kind] ??= _record(kind);
  }

  static ui.Picture _record(int kind) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final ink = Paint()..color = Colors.black;
    if (kind == 6) {
      // Pois : une trame régulière en quinconce, comme un vrai tissu.
      const step = 20.0;
      for (var y = 0.0; y < tile; y += step) {
        final shift = ((y / step).round().isOdd ? step / 2 : 0.0);
        for (var x = 0.0; x < tile; x += step) {
          c.drawCircle(Offset(x + shift, y), 2.3, ink);
        }
      }
      return rec.endRecording();
    }
    final icons = sets[kind] ?? sets[1]!;
    final r = Random(kind * 7919 + 3);
    IconData? last;
    for (final p in _poisson(tile, 40, kind)) {
      var icon = icons[r.nextInt(icons.length)];
      if (icon == last) icon = icons[(icons.indexOf(icon) + 1) % icons.length];
      last = icon;
      final size = 23 * (.82 + r.nextDouble() * .4);
      final rot = (r.nextDouble() - .5) * 1.2;
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            height: 1,
            color: Colors.black,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      c
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(rot);
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      c.restore();
      tp.dispose();
    }
    return rec.endRecording();
  }

  /// Points espacés d'au moins `min`, sur une tuile qui se raccorde à ses voisines (distance « torique »).
  static List<Offset> _poisson(double size, double min, int seed) {
    final r = Random(seed);
    final pts = <Offset>[];
    for (var i = 0; i < 5000; i++) {
      final p = Offset(r.nextDouble() * size, r.nextDouble() * size);
      var ok = true;
      for (final q in pts) {
        var dx = (p.dx - q.dx).abs(), dy = (p.dy - q.dy).abs();
        dx = min2(dx, size - dx);
        dy = min2(dy, size - dy);
        if (dx * dx + dy * dy < min * min) {
          ok = false;
          break;
        }
      }
      if (ok) pts.add(p);
    }
    return pts;
  }

  static double min2(double a, double b) => a < b ? a : b;

  /// Pose le motif en tuiles sur tout le rectangle (en noir : à colorer par un calque).
  static void tiles(Canvas canvas, Size size, int kind, double scale) {
    final pic = picture(kind);
    if (pic == null) return;
    final t = tile * scale;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = -t; y < size.height + t; y += t) {
      for (var x = -t; x < size.width + t; x += t) {
        canvas
          ..save()
          ..translate(x, y)
          ..scale(scale);
        canvas.drawPicture(pic);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  /// Couleur du motif le jour, comme Telegram : la teinte moyenne du fond, plus saturée et plus sombre.
  static Color tint(List<Color> colors) {
    var r = 0.0, g = 0.0, b = 0.0;
    for (final c in colors) {
      r += c.r;
      g += c.g;
      b += c.b;
    }
    final n = colors.length;
    final hsv = HSVColor.fromColor(Color.from(alpha: 1, red: r / n, green: g / n, blue: b / n));
    final s = hsv.saturation > 0 ? (hsv.saturation + .05 + .1 * (1 - hsv.saturation)).clamp(0.0, 1.0) : 0.0;
    final v = hsv.value > .5 ? hsv.value * .65 : 1 - hsv.value * .65;
    return hsv.withSaturation(s).withValue(v).toColor();
  }
}

/// Peint un fond : dégradé libre (ou aplat), puis le motif.
///
/// - Le jour : le motif prend une teinte plus sombre du fond.
/// - La nuit, sur un dégradé à motif (comme Telegram) : fond noir, le motif laisse voir le dégradé.
class WallpaperPainter extends CustomPainter {
  WallpaperPainter({
    required this.day,
    required this.night,
    required this.isNight,
    required this.reveal,
    required this.pattern,
    required this.intensity,
    this.phase = 0,
    this.scale = 1,
  }) : super(repaint: WallpaperAssets.loaded);

  final List<Color> day, night;
  final bool isNight;

  /// La nuit, fond noir et motif qui laisse voir le dégradé du jour.
  final bool reveal;
  final int pattern;

  /// Intensité du motif (réglage du couple, 3 à 30).
  final int intensity;
  final double phase, scale;

  bool get _flat => (isNight ? night : day).toSet().length == 1;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final showReveal = isNight && reveal && pattern > 0;
    if (showReveal) {
      canvas.drawRect(rect, Paint()..color = const Color(0xFF0B0B0C));
    } else {
      final colors = isNight ? night : day;
      if (_flat) {
        canvas.drawRect(rect, Paint()..color = colors.first);
      } else {
        canvas.drawRect(rect, gradientPaint(colors, rect, phase));
      }
    }
    if (pattern <= 0) return;
    final a = isNight ? (intensity * 4 / 100).clamp(.12, 1.0) : (intensity * 3.5 / 100).clamp(.06, 1.0);
    if (showReveal) {
      canvas.saveLayer(rect, Paint()..color = Color.fromRGBO(0, 0, 0, a));
      Doodles.tiles(canvas, size, pattern, scale);
      final paint = day.toSet().length == 1 ? (Paint()..color = day.first) : gradientPaint(day, rect, phase);
      canvas.drawRect(rect, paint..blendMode = BlendMode.srcIn);
      canvas.restore();
      return;
    }
    final color = isNight ? Color.lerp(night.first, Colors.white, .55)! : Doodles.tint(day);
    canvas.saveLayer(rect, Paint()..colorFilter = ColorFilter.mode(color.withValues(alpha: a), BlendMode.srcIn));
    Doodles.tiles(canvas, size, pattern, scale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WallpaperPainter old) =>
      !listEquals(old.day, day) ||
      !listEquals(old.night, night) ||
      old.isNight != isNight ||
      old.reveal != reveal ||
      old.pattern != pattern ||
      old.intensity != intensity ||
      old.phase != phase ||
      old.scale != scale;
}
