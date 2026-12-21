import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The set-up screen as the game asks for it from the menu (a game runs: it warns) and as the first start asks (no game
/// yet: it must be answered), on a desktop and on a phone.
void main() {
  const setup = GameSetup(levels: ['easy']);

  Future<void> open(WidgetTester tester,
      {int? runningRound, bool cancellable = true, Size size = const Size(1280, 800), void Function(SetupChoice?)? onResult}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            final choice = await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(
                builder: (_) => GameSetupScreen(initial: setup, runningRound: runningRound, cancellable: cancellable)));
            onResult?.call(choice);
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('only free games expose the research victory switch and retain an opt-out', (tester) async {
    const scenario = Scenario(id: 'fixture', title: 'Fixture', start: CircleStart());
    final off = setup.copyWith(researchVictory: false);
    expect(GameSetupScreen.normalize(Scenario.free, off).researchVictory, isFalse);
    expect(GameSetupScreen.normalize(scenario, off).researchVictory, isTrue);
    for (final mode in [Scenario.free, scenario]) {
      await tester.pumpWidget(MaterialApp(home: GameSetupScreen(key: ValueKey(mode.id), initial: off, scenario: mode)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('researchVictory-On')), mode == Scenario.free ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('the first start has no warning and says Start game', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('new-game-warning')), findsNothing);
    expect(find.text('Start game'), findsOneWidget);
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
    for (final key in ['fewer', 'more']) {
      final s = tester.getSize(find.byKey(ValueKey(key)));
      expect(s.width, greaterThanOrEqualTo(44), reason: key);
      expect(s.height, greaterThanOrEqualTo(44), reason: key);
    }
    // The segments themselves are that high, not only the area that takes taps.
    await tester.ensureVisible(find.byKey(const ValueKey('zoom-Close')));
    expect(tester.getSize(find.byKey(const ValueKey('zoom-Close'))).height, greaterThanOrEqualTo(44));
  });

  testWidgets('a screen that must be answered has no Back and does not go back', (tester) async {
    var popped = false;
    var told = false;
    await open(tester, cancellable: false, onResult: (r) {
      told = true;
      popped = r == null;
    });
    expect(find.byKey(const ValueKey('back')), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GameSetupScreen), findsOneWidget, reason: 'the system back does nothing');
    expect(told, isFalse);
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await tester.pumpAndSettle();
    expect(told, isTrue);
    expect(popped, isFalse);
  });

  testWidgets('a screen that can be left has Back, which returns without a choice', (tester) async {
    SetupChoice? result = const SetupChoice(setup);
    await open(tester, onResult: (r) => result = r);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('diplomacy is classic until Deep is picked', (tester) async {
    GameSetup? result;
    await open(tester, onResult: (r) => result = r?.setup);
    expect(tester.widget<Text>(find.byKey(const ValueKey('diplomacy-help'))).data, startsWith('Classic'));
    await tester.ensureVisible(find.byKey(const ValueKey('diplomacy-Deep')));
    await tester.tap(find.byKey(const ValueKey('diplomacy-Deep')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('diplomacy-help'))).data, contains('remembered'));
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await tester.pumpAndSettle();
    expect(result!.diplomacy, DiplomacyMode.deep);
  });
}
