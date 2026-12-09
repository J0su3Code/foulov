import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foulov/features/intro/launch_splash.dart';

class _Probe extends StatefulWidget {
  const _Probe();

  static int created = 0;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    _Probe.created++;
  }

  @override
  Widget build(BuildContext context) => const MaterialApp(home: Text('app'));
}

void main() {
  testWidgets("Après le splash, l'app n'est construite qu'une fois (pas de double démarrage)", (tester) async {
    _Probe.created = 0;
    await tester.pumpWidget(LaunchSplash(prepare: () async {}, app: () => const _Probe()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('app'), findsOneWidget);
    expect(_Probe.created, 1);
  });

  testWidgets('Une erreur au démarrage affiche un message au lieu du logo figé', (tester) async {
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    await tester.pumpWidget(LaunchSplash(prepare: () async => throw StateError('test'), app: () => const _Probe()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    FlutterError.onError = previous;
    expect(reported.single.exception, isA<StateError>());
    expect(find.text("FouLove n'a pas pu démarrer"), findsOneWidget);
  });
}
