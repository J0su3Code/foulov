import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foulov/features/chat/bubble_look.dart';
import 'package:foulov/features/chat/chat_screen.dart';
import 'package:foulov/features/chat/voice.dart';

void main() {
  test('« vu à » comme WhatsApp : aujourd\'hui, hier, une date', () {
    final now = DateTime(2026, 12, 10, 18, 0);
    expect(lastSeen(DateTime(2026, 12, 10, 14, 5), now: now), 'vu aujourd\'hui à 14:05');
    expect(lastSeen(DateTime(2026, 12, 9, 23, 59), now: now), 'vu hier à 23:59');
    expect(lastSeen(DateTime(2026, 12, 3, 9, 15), now: now), 'vu le 3 déc. à 09:15');
    expect(lastSeen(DateTime(2025, 6, 1, 8, 0), now: now), 'vu le 1 juin 2025 à 08:00');
  });

  test('les coches « lu » ne prennent ni le blanc du texte ni la teinte de la bulle', () {
    for (final (_, c) in BubbleColors.all) {
      final tick = BubbleLook.readTickOn(c);
      expect(tick, isNot(Colors.white));
      // Assez de contraste sur la bulle pour se lire au premier coup d'œil.
      final l1 = tick.computeLuminance(), l2 = c.computeLuminance();
      expect((l1 + .05) / (l2 + .05), greaterThan(2.3), reason: '$c');
    }
  });

  test('onde d\'un vocal : 64 barres, les pics gardés', () {
    final w = VoiceRecorder.waveform([0, .5, 1, 0]);
    expect(w.length, 64);
    expect(w.reduce((a, b) => a > b ? a : b), 255);
    expect(VoiceRecorder.waveform([]), List.filled(64, 0));
  });
}
