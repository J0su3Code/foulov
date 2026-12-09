import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Shader papier + carte de relief, chargés une fois, à la première lettre ouverte.
class PaperAssets {
  PaperAssets._();

  static ui.FragmentProgram? program;
  static ui.Image? map;

  /// Prévient les peintres quand le shader et la carte sont prêts (chargés après le premier écran).
  static final ValueNotifier<bool> loaded = ValueNotifier(false);

  static bool get ready => program != null && map != null;

  static Future<void>? _loading;

  /// Charge une seule fois (les appels suivants attendent le même chargement).
  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      program = await ui.FragmentProgram.fromAsset('shaders/paper.frag');
      final data = await rootBundle.load('assets/papers/paper_map.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      map = (await codec.getNextFrame()).image;
      loaded.value = true;
    } catch (e) {
      // Fallback : aplat de teinte (rendu dégradé mais lisible).
      debugPrint('PaperAssets.load: $e');
    }
  }
}
