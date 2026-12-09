import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foulov/features/intro/intro_screen.dart';
import 'package:foulov/theme/foulov_theme.dart';

void main() {
  testWidgets("Avec animations réduites, l'accueil s'affiche directement", (tester) async {
    // Taille d'un vrai téléphone (Pixel 8), pas la surface de test par défaut.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    var started = 0;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: true),
        child: MaterialApp(
          theme: FouLovTheme.jour,
          home: IntroScreen(onStart: () => started++, onJoin: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Commencer'), findsOneWidget);
    expect(find.text("J'ai un code d'invitation"), findsOneWidget);
    await tester.ensureVisible(find.text('Commencer'));
    await tester.tap(find.text('Commencer'));
    expect(started, 1);
  });

  test('Le fond de l\'app est celui du splash natif (flutter_native_splash.yaml)', () {
    expect(FouLovTheme.jour.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(FouLovTheme.nuit.colorScheme.surface, const Color(0xFF0B0B0C));
  });
}
