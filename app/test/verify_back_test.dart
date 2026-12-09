import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foulov/features/couple/couple_screens.dart';
import 'package:foulov/features/couple/couple_service.dart';
import 'package:foulov/theme/foulov_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final couple = CoupleService(SupabaseClient('http://localhost:9', 'x'));

  Future<void> show(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: FouLovTheme.jour, home: home));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Après l\'appairage, le retour du téléphone fait « Plus tard » au lieu de fermer l\'app', (tester) async {
    var later = 0;
    await show(
      tester,
      VerifyScreen(
        couple: couple,
        partnerId: 'p',
        partnerIdentity: Uint8List(33),
        onVerified: () {},
        onLater: () => later++,
      ),
    );
    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue, reason: 'le retour ne doit pas remonter à Android (qui fermerait l\'app)');
    expect(later, 1);
  });

  testWidgets('Ouvert depuis les réglages, l\'écran a une flèche retour', (tester) async {
    await show(tester, Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const SizedBox())));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).last);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VerifyScreen(
          couple: couple,
          partnerId: 'p',
          partnerIdentity: Uint8List(33),
          onVerified: () {},
          alreadyVerified: true,
          page: true,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BackButton), findsOneWidget);
  });
}
