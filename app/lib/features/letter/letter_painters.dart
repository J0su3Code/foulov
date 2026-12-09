import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'letter_style.dart';
import 'paper_assets.dart';
import 'paper_look.dart';

/// Lumière appliquée à une feuille. [pos] en fraction de la feuille (peut sortir de 0..1).
@immutable
class SheetLight {
  const SheetLight.day() : lamp = false, pos = const Offset(0.2, 0.0), intensity = 1;
  const SheetLight.lamp({required this.pos, this.intensity = 1}) : lamp = true;

  final bool lamp;
  final Offset pos;
  final double intensity;

  @override
  bool operator ==(Object other) =>
      other is SheetLight && other.lamp == lamp && other.pos == pos && other.intensity == intensity;

  @override
  int get hashCode => Object.hash(lamp, pos, intensity);
}

/// Lumière de lampe qui bouge (inclinaison, défilement) : seul le peintre l'écoute et se redessine,
/// la feuille (mise en page du texte comprise) n'est jamais reconstruite pour autant.
class LiveSheetLight extends SheetLight {
  const LiveSheetLight(this.live) : super.lamp(pos: Offset.zero);
  final ValueListenable<SheetLight> live;

  @override
  bool operator ==(Object other) => other is LiveSheetLight && identical(other.live, live);

  @override
  int get hashCode => identityHashCode(live);
}

SheetLight resolveLight(SheetLight l) => l is LiveSheetLight ? l.live.value : l;

/// Rectangle local [Offset.zero & size] exprimé dans le repère de FlutterFragCoord (pixels physiques).
Rect deviceRect(Canvas canvas, Size size) {
  final m = canvas.getTransform();
  Offset t(Offset p) => Offset(m[0] * p.dx + m[4] * p.dy + m[12], m[1] * p.dx + m[5] * p.dy + m[13]);
  final a = t(Offset.zero);
  final b = t(Offset(size.width, size.height));
  return Rect.fromPoints(a, b);
}

/// Images de papier déjà rendues (LRU, mémoire bornée).
abstract final class PaperCache {
  static final _map = <String, ui.Image>{};
  static final _pending = <String>{};

  /// Incrémenté quand une image est prête : les peintres se redessinent.
  static final ValueNotifier<int> version = ValueNotifier(0);

  /// Lance le rendu en tâche de fond (au plus 2 à la fois pour ménager le GPU).
  static void request(String key, Future<ui.Image> Function() render) {
    if (_map.containsKey(key) || _pending.contains(key) || _pending.length >= 2) return;
    _pending.add(key);
    render()
        .then((img) {
          put(key, img);
          version.value++;
        })
        .catchError((_) {})
        .whenComplete(() => _pending.remove(key));
  }

  static const _maxPixels = 5 * 1000 * 1000;
  static int _pixels = 0;

  static ui.Image? get(String key) {
    final img = _map.remove(key);
    if (img != null) _map[key] = img;
    return img;
  }

  static ui.Image put(String key, ui.Image img) {
    _map[key] = img;
    _pixels += img.width * img.height;
    while (_pixels > _maxPixels && _map.length > 1) {
      final oldest = _map.keys.first;
      final old = _map.remove(oldest)!;
      _pixels -= old.width * old.height;
      old.dispose();
    }
    return img;
  }
}

int seedOf(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h = (h ^ c) * 16777619 & 0x7fffffff;
  }
  return h;
}

/// Passe 0 (fond) ou 1 (lumière, à poser en foregroundPainter avec multiply).
class PaperPainter extends CustomPainter {
  PaperPainter({
    required this.look,
    required this.seed,
    required this.light,
    required this.lightPass,
    this.aged = false,
  }) : super(
         repaint: Listenable.merge([PaperAssets.loaded, PaperCache.version, if (light is LiveSheetLight) light.live]),
       );

  final PaperLook look;
  final int seed;
  final SheetLight light;
  final bool lightPass;
  final bool aged;

  static const texelsPerUnit = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final light = resolveLight(this.light);
    final rect = Offset.zero & size;
    final program = PaperAssets.program;
    final map = PaperAssets.map;
    if (program == null || map == null) {
      if (!lightPass) canvas.drawRect(rect, Paint()..color = look.tone);
      if (lightPass && light.lamp) {
        final center = Offset(light.pos.dx * size.width, light.pos.dy * size.height);
        canvas.drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.multiply
            ..shader = ui.Gradient.radial(
              center,
              size.longestSide * 0.9,
              [const Color(0xFFFFE6B8), const Color(0xFF151210)],
              [0.0, 1.0],
            ),
        );
      }
      return;
    }
    final m = canvas.getTransform();
    final scale = math.sqrt(m[0] * m[0] + m[1] * m[1]).clamp(0.25, 6.0);
    // Feuilles très longues : rendu direct (une image plafonnée serait étirée et le grain déformé).
    final cacheable =
        (!lightPass || !light.lamp) && size.height * scale * 0.75 <= 2600 && size.width * scale * 0.75 <= 1800;
    if (cacheable) {
      // Image rendue en tâche de fond puis réutilisée (Impeller n'a pas de cache de rastérisation) ;
      // en attendant, rendu direct par le shader : jamais de blocage du fil d'interface.
      // 3/4 de la résolution écran : le grain reste fin une fois lissé, -44 % de pixels en mémoire.
      final w = (size.width * scale * 0.75).round().clamp(1, 1800);
      final h = (size.height * scale * 0.75).round().clamp(1, 2600);
      final key = '${look.hashCode}|$seed|${w}x$h|$lightPass|$aged';
      final img = PaperCache.get(key);
      if (img != null) {
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          rect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..blendMode = lightPass ? BlendMode.multiply : BlendMode.srcOver,
        );
        return;
      }
      PaperCache.request(key, () => _render(program, map, w.toDouble(), h.toDouble(), light));
      final dev = deviceRect(canvas, size);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = _shader(program, map, dev.width, dev.height, dev.left, dev.top, light)
          ..blendMode = lightPass ? BlendMode.multiply : BlendMode.srcOver,
      );
      return;
    }
    final dev = deviceRect(canvas, size);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = _shader(program, map, dev.width, dev.height, dev.left, dev.top, light)
        ..blendMode = lightPass ? BlendMode.multiply : BlendMode.srcOver,
    );
  }

  ui.FragmentShader _shader(
    ui.FragmentProgram program,
    ui.Image map,
    double w,
    double h,
    double x,
    double y,
    SheetLight light, {
    double texelScale = 1,
  }) {
    final shader = program.fragmentShader();
    var i = 0;
    void f(double v) => shader.setFloat(i++, v);
    f(w);
    f(h);
    f(x);
    f(y);
    f(look.tone.r);
    f(look.tone.g);
    f(look.tone.b);
    f(look.relief);
    f(look.fibers);
    f(look.cloud);
    f(look.inclusions);
    // Garde la même taille de grain quand l'image est rendue en résolution réduite.
    f(texelsPerUnit / texelScale);
    f(light.pos.dx);
    f(light.pos.dy);
    f(light.intensity);
    f(light.lamp ? 1 : 0);
    f((seed % 997) / 997.0);
    f(aged ? 1.0 : look.patina);
    f(lightPass ? 0.0 : 0.12);
    f(lightPass ? 1 : 0);
    shader.setImageSampler(0, map, filterQuality: FilterQuality.low);
    return shader;
  }

  Future<ui.Image> _render(ui.FragmentProgram program, ui.Image map, double w, double h, SheetLight light) async {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = _shader(program, map, w, h, 0, 0, light, texelScale: 0.75));
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(w.round(), h.round());
    } finally {
      picture.dispose();
    }
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.look != look || old.seed != seed || old.light != light || old.lightPass != lightPass || old.aged != aged;
}

/// Réglures. [pitch] = interligne d'écriture ; [firstBaseline] = première ligne de base (y).
class RulingPainter extends CustomPainter {
  RulingPainter({
    required this.ruling,
    required this.look,
    required this.pitch,
    required this.firstBaseline,
    required this.marginX,
  });

  final PaperRuling ruling;
  final PaperLook look;
  final double pitch;
  final double firstBaseline;
  final double marginX;

  @override
  void paint(Canvas canvas, Size size) {
    if (ruling == PaperRuling.none) return;
    final thin = Paint()
      ..color = look.rule.withValues(alpha: 0.42)
      ..strokeWidth = 0.45;
    final main = Paint()
      ..color = look.rule.withValues(alpha: 0.72)
      ..strokeWidth = 0.7;
    final margin = Paint()
      ..color = look.margin.withValues(alpha: 0.75)
      ..strokeWidth = 0.9;

    double startY = firstBaseline;
    while (startY - pitch > 0) {
      startY -= pitch;
    }

    switch (ruling) {
      case PaperRuling.seyes:
        // Grands carreaux : 3 lignes fines entre deux lignes fortes, verticales tous les pas.
        for (var y = startY - pitch; y < size.height; y += pitch) {
          for (var k = 1; k < 4; k++) {
            final yy = y + pitch * k / 4;
            if (yy > 0) canvas.drawLine(Offset(0, yy), Offset(size.width, yy), thin);
          }
          if (y > 0) canvas.drawLine(Offset(0, y), Offset(size.width, y), main);
        }
        for (var x = marginX + pitch; x < size.width; x += pitch) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), thin);
        }
        canvas.drawLine(Offset(marginX, 0), Offset(marginX, size.height), margin);
      case PaperRuling.lined:
        for (var y = startY; y < size.height; y += pitch) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), main..color = look.rule.withValues(alpha: 0.55));
        }
        canvas.drawLine(
          Offset(marginX, 0),
          Offset(marginX, size.height),
          margin..color = look.margin.withValues(alpha: 0.5),
        );
      case PaperRuling.grid:
        final step = pitch / 2;
        for (var y = startY % step; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
        }
        for (var x = 0.0; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), thin);
        }
      case PaperRuling.dotted:
        final dot = Paint()..color = look.rule.withValues(alpha: 0.6);
        final step = pitch / 2;
        for (var y = startY; y < size.height; y += pitch) {
          for (var x = step; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), 0.65, dot);
          }
        }
      case PaperRuling.none:
        break;
    }
  }

  @override
  bool shouldRepaint(RulingPainter old) =>
      old.ruling != ruling || old.pitch != pitch || old.firstBaseline != firstBaseline || old.look != look;
}

/// Bordures et finitions.
class BorderPainter extends CustomPainter {
  BorderPainter({required this.border, required this.seed});

  final PaperBorder border;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    switch (border) {
      case PaperBorder.airmail:
        _airmail(canvas, size);
      case PaperBorder.gilded:
        final gold = Paint()
          ..style = PaintingStyle.stroke
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(size.width, size.height),
            const [Color(0xFFB8913A), Color(0xFFE9CF7E), Color(0xFF9C7526), Color(0xFFDDBE6A)],
            const [0, 0.35, 0.7, 1],
          );
        canvas.drawRect(Rect.fromLTWH(10, 10, size.width - 20, size.height - 20), gold..strokeWidth = 1.4);
        canvas.drawRect(Rect.fromLTWH(14, 14, size.width - 28, size.height - 28), gold..strokeWidth = 0.6);
      case PaperBorder.mourning:
        canvas.drawRect(
          Rect.fromLTWH(12, 12, size.width - 24, size.height - 24),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xFF16151A).withValues(alpha: 0.85),
        );
      case PaperBorder.aged:
        _foxing(canvas, size);
      case PaperBorder.deckled:
        _deckleEdge(canvas, size);
      case PaperBorder.clean:
        break;
    }
  }

  void _airmail(Canvas canvas, Size size) {
    const band = 7.0;
    const stripe = 9.0;
    final red = Paint()..color = const Color(0xFFD3262E).withValues(alpha: 0.9);
    final blue = Paint()..color = const Color(0xFF1F3A93).withValues(alpha: 0.9);
    canvas.save();
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRect(Rect.fromLTWH(band, band, size.width - band * 2, size.height - band * 2));
    canvas.clipPath(Path.combine(PathOperation.difference, outer, inner));
    var k = 0;
    for (var t = -size.height; t < size.width + size.height; t += stripe) {
      final p = Path()
        ..moveTo(t, 0)
        ..lineTo(t + stripe * 0.62, 0)
        ..lineTo(t + stripe * 0.62 - size.height, size.height)
        ..lineTo(t - size.height, size.height)
        ..close();
      canvas.drawPath(p, k % 2 == 0 ? red : blue);
      k++;
    }
    canvas.restore();
  }

  void _foxing(Canvas canvas, Size size) {
    final r = math.Random(seed);
    for (var i = 0; i < 14; i++) {
      final edge = r.nextBool();
      final x = edge
          ? (r.nextBool() ? r.nextDouble() * 40 : size.width - r.nextDouble() * 40)
          : r.nextDouble() * size.width;
      final y = edge
          ? r.nextDouble() * size.height
          : (r.nextBool() ? r.nextDouble() * 40 : size.height - r.nextDouble() * 40);
      canvas.drawCircle(
        Offset(x, y),
        1.5 + r.nextDouble() * 5,
        Paint()
          ..color = const Color(0xFF8A5A2B).withValues(alpha: 0.10 + r.nextDouble() * 0.12)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.5 + r.nextDouble() * 2),
      );
    }
  }

  void _deckleEdge(Canvas canvas, Size size) {
    // Lisière fibreuse plus claire et translucide le long du bord frangé.
    final path = deckledPath(size, seed, inset: 3.2);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
    );
  }

  @override
  bool shouldRepaint(BorderPainter old) => old.border != border || old.seed != seed;
}

/// Contour irrégulier de papier à la cuve (bords frangés).
Path deckledPath(Size size, int seed, {double inset = 0}) {
  final r = math.Random(seed);
  final path = Path();
  const step = 3.0;
  double jitter() => (r.nextDouble() * 2.2 + (r.nextDouble() < 0.08 ? 2.4 : 0));
  path.moveTo(inset + jitter(), inset + jitter());
  for (var x = inset; x <= size.width - inset; x += step) {
    path.lineTo(x, inset + jitter());
  }
  for (var y = inset; y <= size.height - inset; y += step) {
    path.lineTo(size.width - inset - jitter(), y);
  }
  for (var x = size.width - inset; x >= inset; x -= step) {
    path.lineTo(x, size.height - inset - jitter());
  }
  for (var y = size.height - inset; y >= inset; y -= step) {
    path.lineTo(inset + jitter(), y);
  }
  return path..close();
}

class DeckleClipper extends CustomClipper<Path> {
  DeckleClipper(this.seed);
  final int seed;
  @override
  Path getClip(Size size) => deckledPath(size, seed);
  @override
  bool shouldReclip(DeckleClipper old) => old.seed != seed;
}

/// Traces de pliage postal : arête sombre + reflet, panneaux légèrement inclinés.
class FoldPainter extends CustomPainter {
  FoldPainter({required this.fold, this.strength = 1});

  final PaperFold fold;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final ys = switch (fold) {
      PaperFold.trifold => [size.height / 3, size.height * 2 / 3],
      PaperFold.bifold || PaperFold.cross => [size.height / 2],
      PaperFold.none => <double>[],
    };
    for (var k = 0; k < ys.length; k++) {
      final y = ys[k];
      // Panneau sous le pli légèrement ombré (incliné à l'opposé de la lumière).
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 26),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + 26), [
            Colors.black.withValues(alpha: 0.05 * strength),
            Colors.black.withValues(alpha: 0),
          ]),
      );
      canvas.drawRect(
        Rect.fromLTWH(0, y - 18, size.width, 18),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, y - 18), Offset(0, y), [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.18 * strength),
          ]),
      );
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.09 * strength)
          ..strokeWidth = 0.7,
      );
      canvas.drawLine(
        Offset(0, y + 0.9),
        Offset(size.width, y + 0.9),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35 * strength)
          ..strokeWidth = 0.6,
      );
    }
    if (fold == PaperFold.cross) {
      final x = size.width / 2;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.08 * strength)
          ..strokeWidth = 0.7,
      );
      canvas.drawLine(
        Offset(x + 0.9, 0),
        Offset(x + 0.9, size.height),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.32 * strength)
          ..strokeWidth = 0.6,
      );
    }
  }

  @override
  bool shouldRepaint(FoldPainter old) => old.fold != fold || old.strength != strength;
}
