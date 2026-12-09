import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/perf_log.dart';

/// Démarrage : le cœur du logo se dessine le long de son ruban (forme exacte du logo, révélée par un shader),
/// pendant que l'app se prépare. Puis l'app apparaît en fondu. Rien de plus long que nécessaire : si l'app est prête
/// avant la fin du tracé, on attend seulement la fin du tracé ; sinon le logo reste affiché jusqu'à ce qu'elle le soit.
class LaunchSplash extends StatefulWidget {
  const LaunchSplash({super.key, required this.prepare, required this.app});

  /// Préparation de l'app (cœur Rust, session, verrou…), lancée dès que le logo est chargé : elle se fait pendant
  /// le tracé. (Lancée avant, elle occupe le fil d'Android et retarde le chargement du logo de plusieurs dixièmes.)
  final Future<void> Function() prepare;
  final Widget Function() app;

  /// Taille du cœur à l'écran.
  static const size = 120.0;

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash> with TickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  ui.FragmentProgram? _program;
  ui.Image? _logo, _map;
  Widget? _app;
  bool _done = false;
  Object? _failed;

  static final _reduceMotion = ui.PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    Future<(Object, StackTrace)?>? ready;
    if (!_reduceMotion) {
      try {
        final ratio = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
        final px = (LaunchSplash.size * ratio).round();
        final results = await Future.wait([
          ui.FragmentProgram.fromAsset('shaders/heart_draw.frag'),
          _image('assets/splash/heart_draw.png', px),
          _image('assets/splash/heart_map.png', null),
        ]);
        _program = results[0] as ui.FragmentProgram;
        _logo = results[1] as ui.Image;
        _map = results[2] as ui.Image;
        PerfLog.mark('logo chargé');
        // Le shader est compilé par le GPU à son premier dessin (plusieurs centaines de ms sur certains
        // téléphones) : on le fait hors écran avant de lancer le tracé, sinon l'animation sauterait d'un coup.
        final rec = ui.PictureRecorder();
        _HeartPainter(program: _program!, logo: _logo!, map: _map!, t: 0).paint(Canvas(rec), const Size(8, 8));
        final warm = await rec.endRecording().toImage(8, 8);
        warm.dispose();
        PerfLog.mark('logo prêt à dessiner');
        ready = _prepare();
        if (mounted) setState(() {});
        await _draw.animateTo(1, curve: Curves.easeInOutCubic);
        await Future<void>.delayed(const Duration(milliseconds: 120));
      } catch (e) {
        debugPrint('LaunchSplash: $e'); // le cœur s'affiche alors d'un bloc
        _draw.value = 1;
      }
    } else {
      _draw.value = 1;
    }
    PerfLog.mark('logo dessiné');
    final failure = await (ready ?? _prepare());
    if (failure != null) {
      // Sans cela, une erreur au démarrage laisserait le logo à l'écran pour toujours.
      FlutterError.reportError(FlutterErrorDetails(exception: failure.$1, stack: failure.$2, library: 'démarrage'));
      if (mounted) setState(() => _failed = failure.$1);
      return;
    }
    if (!mounted) return;
    setState(() => _app = widget.app());
    // Une image de l'app sous le logo, puis le fondu.
    await WidgetsBinding.instance.endOfFrame;
    await _fade.forward();
    if (mounted) setState(() => _done = true);
  }

  /// La préparation, avec son erreur éventuelle gardée : elle tourne pendant le tracé, avant qu'on l'attende.
  Future<(Object, StackTrace)?> _prepare() async {
    try {
      await widget.prepare();
      return null;
    } catch (e, st) {
      return (e, st);
    }
  }

  static Future<ui.Image> _image(String asset, int? width) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: width);
    return (await codec.getNextFrame()).image;
  }

  @override
  void dispose() {
    _draw.dispose();
    _fade.dispose();
    _logo?.dispose();
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final night = ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark;
    final splash = ColoredBox(
      // Mêmes couleurs que l'écran de démarrage d'Android (flutter_native_splash.yaml).
      color: night ? const Color(0xFF0B0B0C) : Colors.white,
      child: Center(
        child: SizedBox.square(
          dimension: LaunchSplash.size,
          child: _failed != null
              ? null
              : _program == null && _draw.value < 1
              ? null
              : _program == null
              ? Image.asset('assets/splash/heart_draw.png', filterQuality: FilterQuality.medium)
              : AnimatedBuilder(
                  animation: _draw,
                  builder: (context, _) => CustomPaint(
                    painter: _HeartPainter(program: _program!, logo: _logo!, map: _map!, t: _draw.value),
                  ),
                ),
        ),
      ),
    );
    // L'app garde toujours la même place dans l'arbre : si elle en changeait à la fin du fondu, Flutter la
    // reconstruirait de zéro (tout ce qui se lance à l'ouverture le serait deux fois).
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ?_app,
          if (!_done)
            IgnorePointer(
              child: FadeTransition(opacity: ReverseAnimation(_fade), child: splash),
            ),
          if (_failed != null) const _StartFailed(),
        ],
      ),
    );
  }
}

class _HeartPainter extends CustomPainter {
  _HeartPainter({required this.program, required this.logo, required this.map, required this.t});

  final ui.FragmentProgram program;
  final ui.Image logo, map;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      // Un peu avant 0 et après 1 : le bord doux du trait commence et finit hors du ruban.
      ..setFloat(2, -0.03 + t * 1.06)
      ..setImageSampler(0, logo, filterQuality: FilterQuality.low)
      ..setImageSampler(1, map, filterQuality: FilterQuality.low);
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  @override
  bool shouldRepaint(_HeartPainter old) => old.t != t || old.logo != logo;
}

/// Démarrage impossible (rare : stockage du téléphone illisible, mémoire…). Mieux qu'un logo figé pour toujours.
class _StartFailed extends StatelessWidget {
  const _StartFailed();

  @override
  Widget build(BuildContext context) {
    final night = ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark;
    final ink = night ? Colors.white : const Color(0xFF0B0B0C);
    return ColoredBox(
      color: night ? const Color(0xFF0B0B0C) : Colors.white,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'FouLove n\'a pas pu démarrer',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'InterDisplay', fontSize: 22, fontWeight: FontWeight.w700, color: ink),
              ),
              const SizedBox(height: 10),
              Text(
                'Ferme complètement l\'app puis rouvre-la. Si cela continue, redémarre le téléphone.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Inter', fontSize: 15, height: 1.4, color: ink.withValues(alpha: .65)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
