import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/widgets/new_game_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  const setup = GameSetup(levels: ['easy']);

  Future<void> open(WidgetTester tester, {int? runningRound, Size size = const Size(1280, 800)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => NewGameDialog.show(context, setup, runningRound: runningRound),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the first start has no warning and says Start', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('new-game-warning')), findsNothing);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('during a game it warns that the game ends', (tester) async {
    await open(tester, runningRound: 8);
    expect(find.text('Your current game (round 8) will end.'), findsOneWidget);
    expect(find.text('Start new game'), findsOneWidget);
  });

  testWidgets('on a phone every control is a finger high', (tester) async {
    await open(tester, size: const Size(390, 844));
    // The test font is much wider than the app's: the segments run wide here.
    tester.takeException();
    for (final key in ['fewer-opponents', 'more-opponents']) {
      final s = tester.getSize(find.byKey(ValueKey(key)));
      expect(s.width, greaterThanOrEqualTo(44), reason: key);
      expect(s.height, greaterThanOrEqualTo(44), reason: key);
    }
    // The segments themselves are that high, not only the area that takes taps.
    expect(tester.getSize(find.byKey(const ValueKey('map-size'))).height, greaterThanOrEqualTo(44));
  });

  testWidgets('diplomacy is classic until Deep is picked', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    GameSetup? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await NewGameDialog.show(context, setup),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('diplomacy-help'))).data, startsWith('Classic'));
    await tester.ensureVisible(find.text('Deep'));
    await tester.tap(find.text('Deep'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('diplomacy-help'))).data, contains('remembered'));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(result!.diplomacy, DiplomacyMode.deep);
  });
}
