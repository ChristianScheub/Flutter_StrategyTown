// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/game_options_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The rows of the options that every kind of game has, drawn from a set-up and a list of what is hidden or fixed.
void main() {
  Future<List<GameSetup>> open(WidgetTester tester, GameSetup setup,
      {Set<SetupOption> hidden = const {}, Set<SetupOption> fixed = const {}, String rival = 'rival', String rivals = 'rivals'}) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final told = <GameSetup>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
            child: GameOptionsPanel(setup: setup, onChanged: told.add, hidden: hidden, fixed: fixed, rival: rival, rivals: rivals)),
      ),
    ));
    return told;
  }

  Finder row(String keyPrefix, String label) => find.byKey(ValueKey('$keyPrefix-$label'));

  testWidgets('shows a row for every option, the sky only with events on', (tester) async {
    await open(tester, const GameSetup());
    for (final k in ['spacing-Close', 'fog-Off', 'world-Realistic', 'events-Off']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const ValueKey('sky-help')), findsNothing, reason: 'no sky events without events');
    await open(tester, const GameSetup(events: EventFrequency.normal));
    expect(find.byKey(const ValueKey('sky-help')), findsOneWidget);
  });

  testWidgets('says the words it is given for the other players', (tester) async {
    await open(tester, const GameSetup(fogOfWar: true), rival: 'country', rivals: 'countries');
    expect(tester.widget<Text>(find.byKey(const ValueKey('fog-help'))).data, startsWith('You see countries only where'));
    await open(tester, const GameSetup(), rival: 'country', rivals: 'countries');
    expect(tester.widget<Text>(find.byKey(const ValueKey('fog-help'))).data, contains('every country'));
    await open(tester, const GameSetup(), );
    expect(tester.widget<Text>(find.byKey(const ValueKey('fog-help'))).data, contains('every rival'));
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

  testWidgets('the coalition against a leader is on, names the levels that join it and can be switched off',
      (tester) async {
    String help() => tester.widget<Text>(find.byKey(const ValueKey('coalitions-help'))).data!;
    final told = await open(tester, const GameSetup());
    expect(help(), contains('computer players on Hard'));
    expect(help(), isNot(contains('Medium')));
    await tester.tap(row('coalitions', 'Off'));
    expect(told.single.coalitions, isFalse);
    await open(tester, told.single);
    expect(help(), startsWith('Off:'));
    await open(tester, const GameSetup(), hidden: {SetupOption.coalitions});
    expect(find.byKey(const ValueKey('coalitions-help')), findsNothing);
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
    expect(tester.widget<InkWell>(row('fog', 'On')).onTap, isNull, reason: 'a fixed row has nothing to tap');
    expect(tester.widget<InkWell>(row('spacing', CitySpacing.wide.label)).onTap, isNotNull);
    await tester.tap(row('fog', 'On'));
    expect(told, isEmpty);
    await tester.tap(row('spacing', CitySpacing.wide.label));
    expect(told.single.citySpacing, CitySpacing.wide, reason: 'the others still work');
  });
}
