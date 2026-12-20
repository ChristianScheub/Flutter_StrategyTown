// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/game_options_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The rows of the options that every kind of game has, drawn from a set-up and a list of what is hidden or fixed.
void main() {
  Future<List<GameSetup>> open(WidgetTester tester, GameSetup setup,
      {Set<SetupOption> hidden = const {}, Set<SetupOption> fixed = const {}}) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final told = <GameSetup>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: GameOptionsPanel(setup: setup, onChanged: told.add, hidden: hidden, fixed: fixed)),
      ),
    ));
    return told;
  }

  Finder row(String keyPrefix, String label) => find.byKey(ValueKey('$keyPrefix-$label'));

  testWidgets('shows a row for every option, the sky only with events on', (tester) async {
    await open(tester, const GameSetup());
    for (final k in ['spacing-Close', 'zoom-Close', 'fog-Off', 'world-Realistic', 'diplomacy-Classic', 'events-Off']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const ValueKey('sky-help')), findsNothing, reason: 'no sky events without events');
    await open(tester, const GameSetup(events: EventFrequency.normal));
    expect(find.byKey(const ValueKey('sky-help')), findsOneWidget);
  });

  testWidgets('tells the set-up with the choice made and nothing else changed', (tester) async {
    const setup = GameSetup(levels: ['medium', 'easy'], fogOfWar: false);
    final told = await open(tester, setup);
    await tester.tap(row('fog', 'On'));
    expect(told, hasLength(1));
    expect(told.single.fogOfWar, isTrue);
    expect(told.single.levels, setup.levels);
    await tester.tap(row('spacing', CitySpacing.wide.label));
    expect(told.last.citySpacing, CitySpacing.wide);
  });

  testWidgets('has no row for an option that is hidden', (tester) async {
    await open(tester, const GameSetup(events: EventFrequency.normal), hidden: {SetupOption.worldStyle, SetupOption.sky});
    expect(find.byKey(const ValueKey('world-help')), findsNothing);
    expect(find.byKey(const ValueKey('sky-help')), findsNothing, reason: 'hidden, though events are on');
    expect(find.byKey(const ValueKey('fog-help')), findsOneWidget);
  });

  testWidgets('shows a fixed option but does not let it be changed', (tester) async {
    final told = await open(tester, const GameSetup(), fixed: {SetupOption.fogOfWar});
    expect(find.byKey(const ValueKey('fog-help')), findsOneWidget);
    await tester.tap(row('fog', 'On'));
    expect(told, isEmpty);
    await tester.tap(row('diplomacy', DiplomacyMode.deep.label));
    expect(told.single.diplomacy, DiplomacyMode.deep, reason: 'the others still work');
  });
}
