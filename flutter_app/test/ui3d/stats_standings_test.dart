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
    expect(other, contains('units seen').or(contains('unit seen')));
    expect(other, isNot(contains('fighters')), reason: 'only my own line counts fighters');
  });

  testWidgets('the relations among the others are listed', (tester) async {
    final s = eraWorld();
    final pact = s.copyWith(diplomacy: s.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.pact, since: 3)));
    await open(tester, pact);
    expect(find.textContaining('pact'), findsWidgets);
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('–') && (w.data ?? '').contains('pact')), findsOneWidget);
  });

  testWidgets('the Eras tab compares the eras of the players (what the popover under the era chip shows)', (tester) async {
    await open(tester, eraWorld(), tab: StatsTab.eras);
    expect(find.byKey(const ValueKey('statsEras')), findsOneWidget);
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
