import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Mesure de fluidité, seulement si l'app est compilée avec `--dart-define=FOULOV_PERF=true` (jamais sur Play).
/// Toutes les 2 s d'activité, écrit dans le journal : images dessinées, temps moyen et pire temps de construction
/// (Dart) et de rendu (GPU), et images trop lentes pour un écran à 60 Hz (> 16,7 ms).
abstract final class PerfLog {
  static const enabled = bool.fromEnvironment('FOULOV_PERF');
  static final _start = Stopwatch()..start();

  static void mark(String what) {
    if (enabled) debugPrint('[PERF] $what à ${_start.elapsedMilliseconds} ms');
  }

  static void install() {
    if (!enabled) return;
    _start.reset();
    final frames = <FrameTiming>[];
    var since = DateTime.now();
    SchedulerBinding.instance.addTimingsCallback((timings) {
      frames.addAll(timings);
      if (DateTime.now().difference(since).inMilliseconds < 2000) return;
      since = DateTime.now();
      if (frames.isEmpty) return;
      double ms(Duration d) => d.inMicroseconds / 1000;
      final build = frames.map((f) => ms(f.buildDuration)).toList();
      final raster = frames.map((f) => ms(f.rasterDuration)).toList();
      final slow = frames.where((f) => ms(f.totalSpan) > 16.7).length;
      String avg(List<double> l) => (l.reduce((a, b) => a + b) / l.length).toStringAsFixed(1);
      String worst(List<double> l) => l.reduce((a, b) => a > b ? a : b).toStringAsFixed(1);
      debugPrint(
        '[PERF] ${frames.length} images · construction ${avg(build)} ms (pire ${worst(build)}) · '
        'rendu ${avg(raster)} ms (pire ${worst(raster)}) · lentes $slow',
      );
      frames.clear();
    });
  }
}
