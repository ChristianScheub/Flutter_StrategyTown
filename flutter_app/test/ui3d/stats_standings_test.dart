// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

/// The players list that used to sit on the map is the overview of the Empire:
/// era marks, relations, what is known of every player, the relations among the others.
void main() {
  Future<void> open(WidgetTester tester, GameState state, {StatsTab tab = StatsTab.overview}) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(child: TextButton(onPressed: () => Stats3D.show(context, tab: tab), child: const Text('open'))),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the overview carries the era marks of the player and the rivals', (tester) async {
    await open(tester, eraWorld(research: {'a': upToEra(3)}));
    expect(find.byKey(const ValueKey('eraMark-h')), findsOneWidget);
    expect(find.byKey(const ValueKey('eraMark-a')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('eraMark-a')), matching: find.text('IV')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('eraMark-h')), matching: find.text('III')), findsOneWidget);
  });

  testWidgets('with fog of war there is no era mark of a rival out of sight', (tester) async {
    await open(tester, eraWorld(research: {'a': upToEra(3)}, fog: true));
    expect(find.byKey(const ValueKey('eraMark-h')), findsOneWidget);
    expect(find.byKey(const ValueKey('eraMark-a')), findsNothing);
  });

  testWidgets('a war shows as a symbol on the rival', (tester) async {
    final s = eraWorld();
    final war = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 5)));
    await open(tester, war);
    expect(find.byKey(const ValueKey('relation-a-war')), findsOneWidget);
    expect(find.byKey(const ValueKey('relation-b-war')), findsNothing);
  });

  testWidgets('what is known of every player: cities, units, fighters, buildings', (tester) async {
    await open(tester, eraWorld());
    expect(find.byKey(const ValueKey('standing-h')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('standing-h'))).data, contains('1 city'));
    expect(tester.widget<Text>(find.byKey(const ValueKey('standing-h'))).data, contains('fighters'));
  });

  testWidgets('with fog of war the others\' units are counted as far as they are seen', (tester) async {
    await open(tester, eraWorld(fog: true));
    final other = tester.widget<Text>(find.byKey(const ValueKey('standing-a'))).data!;
    expect(other, contains('0 units seen'), reason: 'the rival stands far away and is not counted');
    expect(other, isNot(contains('fighters')), reason: 'only my own line counts fighters');
    expect(other, isNot(contains('Eliminated')));
  });

  testWidgets('the relations among the others are listed', (tester) async {
    final s = eraWorld();
    final pact = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.pact, since: 3)));
    await open(tester, pact);
    // The list stands under the ranking: further down than the window shows.
    final line = find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('–') && (w.data ?? '').contains('pact'));
    await tester.scrollUntilVisible(line, 100,
        scrollable: find.ancestor(of: find.byKey(const ValueKey('standing-h')), matching: find.byType(Scrollable)).first);
    expect(line, findsOneWidget);
  });

  testWidgets('the Eras tab compares the eras of the players, without a box or a close button of its own', (tester) async {
    await open(tester, eraWorld(), tab: StatsTab.eras);
    expect(find.byKey(const ValueKey('statsEras')), findsOneWidget);
    expect(find.text('Eras compared'), findsOneWidget);
    expect(find.text('Rival 1'), findsWidgets);
    expect(find.byKey(const ValueKey('eraCompareClose')), findsNothing);
    expect(find.byKey(const ValueKey('eraHelpButton')), findsOneWidget);
  });

  testWidgets('a player who is out of the game has no standing line, the others keep theirs', (tester) async {
    final s = eraWorld();
    final gone = s.copyWith(
      buildings: s.buildings.where((b) => b.ownerID != 'c').toList(),
      units: s.units.where((u) => u.ownerID != 'c').toList(),
    );
    await open(tester, gone);
    expect(find.byKey(const ValueKey('standing-c')), findsNothing);
    expect(find.byKey(const ValueKey('standing-a')), findsOneWidget);
  });

  testWidgets('a player without a city and a settler shows the rounds left', (tester) async {
    final s = eraWorld();
    final homeless = s.copyWith(
      buildings: s.buildings.where((b) => b.ownerID != 'b').toList(),
      homeless: {'b': s.turn - 2},
    );
    final left = homeless.roundsToTakeCity('b');
    expect(left, isNotNull);
    await open(tester, homeless);
    expect(tester.widget<Text>(find.byKey(const ValueKey('standing-b'))).data, contains('No city, no settler: $left rounds left'));
  });
}
