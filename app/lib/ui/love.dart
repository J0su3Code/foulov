import 'dart:math';

import 'package:flutter/material.dart';

/// Éléments de FouLove autour du cœur : le fond des écrans d'accueil, le cœur du logo, la pluie de cœurs.
///
/// Refonte « Clarté » : plus de décor qui bouge en permanence (cœurs qui montent, cœur qui bat). Le cœur du logo
/// apparaît une fois, doucement ; seule la pluie de cœurs, au moment où votre bulle se forme, reste une fête.
/// Tout respecte « réduire les animations » du système.

bool _reduce(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

// ===================================================================== fond

/// Fond des écrans d'accueil et d'invitation : le fond uni de l'app (le nom est resté).
class LoveBackground extends StatelessWidget {
  const LoveBackground({super.key, required this.child, this.count = 16});

  final Widget child;

  /// Ancien nombre de cœurs flottants : ignoré.
  final int count;

  @override
  Widget build(BuildContext context) => ColoredBox(color: Theme.of(context).colorScheme.surface, child: child);
}

/// Petit cœur centré sur l'origine, de hauteur ~18.
Path heartPath([double s = 1]) => Path()
  ..moveTo(0, 7 * s)
  ..cubicTo(-10 * s, 0, -9 * s, -10 * s, 0, -5 * s)
  ..cubicTo(9 * s, -10 * s, 10 * s, 0, 0, 7 * s)
  ..close();

// ===================================================================== cœur du logo

/// Le cœur FouLove, immobile. [size] : hauteur du cœur.
class BeatingHeart extends StatelessWidget {
  const BeatingHeart({super.key, this.size = 72, this.color});

  final double size;

  /// Ignoré : le cœur garde les couleurs du logo.
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/heart.png', width: size * 1.3, height: size * 1.3, filterQuality: FilterQuality.medium);
}

/// Le cœur FouLove en grand, qui apparaît une fois en douceur (fondu et léger agrandissement).
class EntwinedHeart extends StatefulWidget {
  const EntwinedHeart({super.key, this.size = 220});

  final double size;

  @override
  State<EntwinedHeart> createState() => _EntwinedHeartState();
}

class _EntwinedHeartState extends State<EntwinedHeart> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduce(context)) _in.value = 1;
    final heart = widget.size * .56;
    return SizedBox.square(
      dimension: widget.size * .8,
      child: Center(
        child: AnimatedBuilder(
          animation: _in,
          builder: (context, child) {
            final v = Curves.easeOutCubic.transform(_in.value);
            return Opacity(
              opacity: v,
              child: Transform.scale(scale: .92 + .08 * v, child: child),
            );
          },
          child: Image.asset('assets/brand/heart.png', width: heart, filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}

// ===================================================================== pluie de cœurs

/// Pluie de cœurs jouée une fois (célébration).
class HeartBurst extends StatefulWidget {
  const HeartBurst({super.key});

  @override
  State<HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<HeartBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduce(context)) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        // Les rouges du logo (le gris et l'ambre du thème donnaient des cœurs ternes, comme des taches).
        painter: _BurstPainter(_c, [
          cs.primary,
          Color.lerp(cs.primary, Colors.white, .45)!,
          Color.lerp(cs.primary, Colors.black, .22)!,
        ]),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.colors) : super(repaint: anim);

  final Animation<double> anim;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(3);
    final t = anim.value;
    final origin = Offset(size.width / 2, size.height * .38);
    for (var i = 0; i < 90; i++) {
      final ang = -pi / 2 + (r.nextDouble() - .5) * pi * 1.6;
      final v = 380 + r.nextDouble() * 520;
      final spin = (r.nextDouble() - .5) * 14;
      final drift = (r.nextDouble() - .5) * 60;
      final tt = t * 3.2;
      // Projection puis chute ralentie, comme des confettis légers.
      final p =
          origin +
          Offset(
            cos(ang) * v * (1 - exp(-tt * 1.6)) / 1.6 + sin(tt * 2 + i) * drift,
            sin(ang) * v * (1 - exp(-tt * 1.6)) / 1.6 + 70 * tt * tt,
          );
      final a = (1 - t).clamp(0.0, 1.0);
      if (a <= 0) continue;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(spin * t);
      final s = .7 + r.nextDouble() * .9;
      canvas.scale(s);
      canvas.drawPath(heartPath(.8), Paint()..color = colors[i % colors.length].withValues(alpha: a));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => false;
}
