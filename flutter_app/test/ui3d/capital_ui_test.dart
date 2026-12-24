// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/savings.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_fall.dart';
import 'package:flutter_city_frontend/ui3d/hud/capital_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/money_order.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

/// What the player sees of the capital rule: the countdown on the map and the news of the round.
void main() {
  Building city(int x, int y, {String owner = 'player'}) =>
      Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  /// Two players with two cities each, in round 20; the first city of each is its capital.
  GameState start() {
    final buildings = [city(4, 4), city(4, 14), city(18, 4, owner: 'ai_player'), city(18, 14, owner: 'ai_player')];
    return world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')], buildings: buildings, war: true)
        .copyWith(turn: 20, capitals: {'player': buildings[0].id, 'ai_player': buildings[2].id});
  }

  GameState taken(GameState s, int index, String taker) => CombatRules.captureBuilding(s, s.buildings[index], taker);

  Future<List<Position>> pumpPanel(WidgetTester tester, GameState state,
      {Size size = const Size(1200, 900), String me = 'player'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final looked = <Position>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: CapitalPanel(state: state, me: me, onLookAt: looked.add))),
    ));
    await tester.pumpAndSettle();
    return looked;
  }

  group('the countdown panel', () {
    testWidgets('is not there without a countdown', (tester) async {
      await pumpPanel(tester, start());
      expect(find.byKey(const ValueKey('capital-countdown')), findsNothing);
      expect(find.byKey(const ValueKey('capital-countdown-open')), findsNothing);
    });

    testWidgets('says who holds the own capital, how long and what a new one costs, and shows the city', (tester) async {
      final state = taken(start(), 0, 'ai_player');
      final looked = await pumpPanel(tester, state);
      final ai = state.playerManager.getPlayer('ai_player')!.name;
      expect(find.textContaining('$ai holds'), findsOneWidget);
      expect(find.textContaining('16 rounds'), findsOneWidget);
      expect(find.textContaining('A new capital costs'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('capital-show-player')));
      expect(looked, [const Position(x: 4, y: 4)]);
      await tester.tap(find.byKey(const ValueKey('capital-countdown-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('capital-countdown')), findsNothing);
      expect(find.byKey(const ValueKey('capital-countdown-open')), findsOneWidget);
    });

    testWidgets('the capital of another player that I hold starts folded on a phone', (tester) async {
      final state = taken(start(), 2, 'player');
      await pumpPanel(tester, state, size: const Size(390, 844));
      expect(find.byKey(const ValueKey('capital-countdown')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('capital-countdown-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('capital-countdown-ai_player')), findsOneWidget);
      expect(find.textContaining('You hold'), findsOneWidget);
      expect(find.textContaining('A new capital costs'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a folded panel opens again when the own capital is lost', (tester) async {
    final held = taken(start(), 2, 'player');
    await pumpPanel(tester, held);
    await tester.tap(find.byKey(const ValueKey('capital-countdown-close')));
    await tester.pumpAndSettle();
    await pumpPanel(tester, held);
    expect(find.byKey(const ValueKey('capital-countdown')), findsNothing, reason: 'it stays folded');
    await pumpPanel(tester, taken(held, 0, 'ai_player'));
    expect(find.byKey(const ValueKey('capital-countdown-player')), findsOneWidget);
  });

  testWidgets('at one screen every player sees their own side of a countdown', (tester) async {
    final state = taken(start(), 0, 'ai_player');
    await pumpPanel(tester, state);
    expect(find.textContaining('your capital'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('capital-countdown-close')));
    await tester.pumpAndSettle();
    // The other player takes the seat: theirs is open (on a big screen), and says they hold it.
    await pumpPanel(tester, state, me: 'ai_player');
    expect(find.textContaining('You hold'), findsOneWidget);
    expect(find.textContaining('your capital'), findsNothing);
  });

  testWidgets('the money order says what is kept from the autopilots', (tester) async {
    Future<void> pump(GameState state) async {
      const settings = HubSettings(mode: ControlMode.selective);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MoneyOrder(
                settings: settings,
                savings: Savings(settings: () => settings, targets: const {}, first: CapitalRules.reserve),
                state: state,
                isOn: (_) => true,
                onChanged: (_) {}),
          ),
        ),
      ));
    }

    await pump(start());
    expect(find.byKey(const ValueKey('hubMoneyCapital')), findsNothing);
    final lost = taken(start(), 0, 'ai_player');
    await pump(lost.updatePlayerResources('player',
        ResourcesCollection.empty().add(ResourceType.wood, 900).add(ResourceType.stone, 900).add(ResourceType.iron, 900)));
    expect(find.textContaining('for a new capital: 500'), findsOneWidget);
  });

  group('the preview of a capture', () {
    test('names the capital, and the city that brings the own one home', () {
      final before = start();
      final theirs = before.buildings[2], other = before.buildings[3];
      expect(BuildingFall.captureFacts(before, theirs, 'player').first, contains('Their capital: hold it for 15 rounds'));
      expect(BuildingFall.captureFacts(before, other, 'player').join(), isNot(contains('capital')));
      final lost = taken(before, 0, 'ai_player');
      expect(BuildingFall.captureFacts(lost, lost.buildings.firstWhere((b) => b.id == before.buildings[0].id), 'player').first,
          'Your capital: the countdown ends');
    });
  });

  group('the end of the game', () {
    GameState rounds(GameState s, int n) {
      for (var i = 0; i < n; i++) {
        s = TurnService.finishRound(s);
      }
      return s;
    }

    test('says that the capital was kept when the countdown ran out, and looks at it', () {
      var s = taken(start(), 0, 'ai_player');
      expect(endPosition(s, 'player'), const Position(x: 4, y: 4));
      s = rounds(s, 15);
      expect(s.isEliminated('player'), isFalse);
      s = rounds(s, 1);
      expect(s.isEliminated('player'), isTrue);
      final end = GameEndData.of(s);
      expect(end.victory, isFalse);
      expect(end.why, contains('kept your capital'));
      expect(endPosition(s, 'player'), const Position(x: 4, y: 4));
    });

    test('does not say so of a player with nothing left, out at once', () {
      var s = start();
      s = s.copyWith(buildings: [s.buildings[0], s.buildings[2], s.buildings[3]], units: const []);
      s = rounds(taken(s, 0, 'ai_player'), 1);
      expect(s.isEliminated('player'), isTrue);
      expect(GameEndData.of(s).why, isNot(contains('kept your capital')));
    });
  });

  group('the news of the round', () {
    test('a taken capital is urgent for the loser and good for the taker', () {
      final before = start();
      final lost = taken(before, 0, 'ai_player');
      final mine = RoundReport.capitalNews(before, lost, 'player');
      expect(mine.single.text, contains('took your capital'));
      expect(mine.single.text, contains('16 rounds'));
      expect(mine.single.section, ReportSection.underAttack);
      final held = RoundReport.capitalNews(before, taken(before, 2, 'player'), 'player');
      expect(held.single.text, startsWith('You took'));
      expect(held.single.section, ReportSection.done);
      // Told once.
      expect(RoundReport.capitalNews(lost, lost, 'player'), isEmpty);
    });

    test('the holder is told that the countdown is over', () {
      final held = taken(start(), 2, 'player');
      final rich = held.updatePlayerResources(
          'ai_player',
          held.getPlayerResources('ai_player').add(ResourceType.wood, 900).add(ResourceType.stone, 900).add(ResourceType.iron, 900));
      final moved = BuildRules.moveCapital(rich, 'ai_player', rich.buildings[3].id);
      expect(moved.ok, isTrue);
      final news = RoundReport.capitalNews(held, moved.state, 'player');
      expect(news.single.text, contains('the countdown is over'));
    });
  });
}
