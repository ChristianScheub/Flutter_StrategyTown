// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/border_prompt.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/stealth_lines.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The stealth layer in the screens (arsenal concept 6.4, stage 2, PR 2.5): the unit panel lines (`StealthInfo`, `StealthLines`), the "Go covert"
/// choice of the border question with the hint of `StealthRules.detectionRisk`, and the round report lines of `RoundReport.stealthNews`. Derived
/// values only; the rules are tested in game_core. 'player' is the viewer, 'ai_player' the owner of a city on a small island (its land the diamond
/// of radius 5), at peace.
const me = 'player', rival = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(actionsLeft: 24);

GameState world(List<Unit> units, {int turn = 30, Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= -1 && x <= 1 && y >= -1 && y <= 1 ? TileType.grass : TileType.water));
    }
  }
  return GameState.empty().copyWith(
    map: map,
    turn: turn,
    diplomacyDeep: true,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: units,
    buildings: [Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: rival)],
    research: {me: PlayerResearch(completed: done)},
  );
}

void main() {
  Widget host(Widget child) =>
      ProviderScope(child: MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(body: SingleChildScrollView(child: child))));
  String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).textSpan?.toPlainText() ?? tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  group('StealthInfo (the view-model of the unit panel)', () {
    test('a submarine: submerged, signature 2, found from 4 tiles by the best detector (range 6 minus 2), concealed until it strikes', () {
      final sub = unit(UnitType.submarine, -8, 0);
      final s = world([sub]);
      final info = StealthInfo.of(s, sub);
      expect(info.stealth?.medium, StealthMedium.submerged);
      expect(info.stealth?.signature, 2);
      expect(info.farthestFound, 4);
      expect(info.exposedRounds, 0);
      expect(info.detects, isEmpty);
      final struck = StealthRules.expose(s, [sub.id]);
      expect(StealthInfo.of(struck, struck.units.single).exposedRounds, StealthRules.exposeRounds);
    });

    test('a destroyer detects submerged units within 6 tiles, plus the bonus of the sonar of its owner; an ordinary unit has nothing to show', () {
      final d = unit(UnitType.destroyer, -8, 0);
      expect([for (final e in StealthInfo.of(world([d]), d).detects) (e.medium, e.range)], [(StealthMedium.submerged, 6)]);
      final sonar = world([d], done: {'sonar'});
      expect(StealthInfo.of(sonar, d).detects.single.range, 6 + StealthRules.bonusOf(sonar, me, StealthMedium.submerged));
      expect(StealthInfo.of(sonar, d).detects.single.range, greaterThan(6));
      final soldier = unit(UnitType.soldierTroop, 5, 5);
      expect(StealthInfo.of(world([soldier]), soldier).any, isFalse);
    });
  });

  test('a detector outside sight cannot change the crossing prompt', () {
    final sub = unit(UnitType.submarine, -8, 0);
    final patrol = unit(UnitType.patrolBomber, 3, 2, rival);
    final bare = world([sub]).copyWith(fogOfWar: true);
    final watched = bare.copyWith(units: [sub, patrol]);
    expect(Perception.of(watched, me).units, isNot(contains(patrol)));
    final target = pos(8, 0);
    final plain = BorderPrompt.covertFor(bare, [sub], target);
    expect(plain, isNotNull);
    expect(BorderPrompt.covertFor(watched, [sub], target), plain);
    expect(BorderPrompt.covertFor(watched.copyWith(fogOfWar: false), [sub], target), isNot(plain));
  });

  test('an intruder exits through closed tiles by troop or travel order without war', () {
    final sub = unit(UnitType.submarine, -2, 0);
    final s = world([sub]);
    final goal = pos(-7, 0);
    expect(TerritoryRules.isClosedAt(s, me, sub.position), isTrue);
    expect(MovementRules.isValidMove(s, sub, goal), isTrue);
    expect(BorderPrompt.orderFor(s, [sub], goal), isNull);
    expect(TroopMove.execute(s, [sub], goal, (command) {
      expect((command as MoveUnit).covert, isTrue);
      return executeCommand(s, command);
    }), 1);
    expect(AutoTravelService.warOwners(s, [sub], goal), isEmpty);
    final plan = AutoTravelService.planUnit(s, me, sub.id, AutoOrder.travel(goal));
    expect((plan.steps.single.command as MoveUnit).covert, isTrue);
    expect(MovementRules.continuesCovertly(s, sub.copyWith(position: goal)), isFalse);
  });

  group('StealthLines', () {
    testWidgets('radar, AWACS and special forces show their own detection values', (tester) async {
      for (final (kind, range) in [(UnitType.mobileRadar, 9), (UnitType.awacs, 12)]) {
        final detector = unit(kind, 0, 0);
        final s = world([detector], done: {'radar', 'aesa_radar'});
        await tester.pumpWidget(host(StealthLines(state: s, unit: detector)));
        expect(textOf(tester, 'stealthDetects'), contains('$range tiles'));
      }
      final squad = unit(UnitType.specialForces, 0, 0);
      await tester.pumpWidget(host(StealthLines(state: world([squad]), unit: squad)));
      expect(textOf(tester, 'stealthKind'), contains('signature 2'));
      expect(textOf(tester, 'stealthState'), contains('Concealed'));
    });

    testWidgets('own concealed submarine: the kind, "Concealed" with its icon, the range; exposed: "Exposed for 2 more rounds"', (tester) async {
      final sub = unit(UnitType.submarine, -8, 0);
      final s = world([sub]);
      await tester.pumpWidget(host(StealthLines(state: s, unit: sub)));
      expect(textOf(tester, 'stealthKind'), contains('submerged, signature 2'));
      expect(textOf(tester, 'stealthState'), contains('Concealed'));
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);
      expect(textOf(tester, 'stealthRange'), contains('4 tiles'));
      final struck = StealthRules.expose(s, [sub.id]);
      await tester.pumpWidget(host(StealthLines(state: struck, unit: struck.units.single)));
      expect(textOf(tester, 'stealthState'), contains('Exposed for 2 more rounds'));
      expect(find.byIcon(Icons.visibility), findsOneWidget, reason: 'the state is told by an icon and words, not by colour alone');
    });

    testWidgets('a foreign stealth unit has no "concealed" line; a destroyer lists what it detects; an ordinary unit shows nothing', (tester) async {
      final sub = unit(UnitType.submarine, -8, 0, rival);
      await tester.pumpWidget(host(StealthLines(state: world([sub]), unit: sub, mine: false)));
      expect(find.byKey(const ValueKey('stealthKind')), findsOneWidget);
      expect(find.byKey(const ValueKey('stealthState')), findsNothing);
      final d = unit(UnitType.destroyer, -8, 0);
      await tester.pumpWidget(host(StealthLines(state: world([d]), unit: d)));
      expect(textOf(tester, 'stealthDetects'), 'Detects: submerged units within 6 tiles');
      expect(find.byKey(const ValueKey('stealthKind')), findsNothing);
      final soldier = unit(UnitType.soldierTroop, 5, 5);
      await tester.pumpWidget(host(StealthLines(state: world([soldier]), unit: soldier)));
      expect(find.byType(Text), findsNothing);
    });
  });

  group('"Go covert" in the border question', () {
    test('offered for a stealth unit with a covert way, with the hint of the detectors that the player sees; not for an ordinary unit', () {
      final sub = unit(UnitType.submarine, -8, 0);
      final clear = BorderPrompt.covertFor(world([sub]), [sub], pos(8, 0));
      expect(clear?.label, 'Go covert');
      expect(clear?.hint, contains('No detector that you can see covers the way'));
      final watched = world([sub, unit(UnitType.destroyer, -3, 2, rival)]);
      final risky = BorderPrompt.covertFor(watched, [sub], pos(8, 0));
      expect(risky?.hint, contains('detector'));
      expect(risky?.hint, isNot(contains('No detector')));
      final boat = unit(UnitType.galleon, -8, 0);
      expect(BorderPrompt.covertFor(world([boat]), [boat], pos(8, 0)), isNull);
      expect(BorderPrompt.covertFor(world([sub, boat]), [sub, boat], pos(8, 0)), isNull, reason: 'one unit that cannot go covert ends the offer');
    });

    testWidgets('the question has the button and the hint; the button ends the question with a no (no war) and calls the covert move', (tester) async {
      final sub = unit(UnitType.submarine, -8, 0);
      final s = world([sub]);
      final covert = BorderPrompt.covertFor(s, [sub], pos(8, 0));
      bool? answer;
      var went = 0;
      await tester.pumpWidget(host(Consumer(
        builder: (context, ref, _) => TextButton(
            onPressed: () async => answer = await BorderPrompt.ask(context, ref, s, {rival}, covert: covert, onCovert: () => went++),
            child: const Text('ask')),
      )));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-covert')), findsOneWidget);
      expect(find.byKey(const ValueKey('war-covert-hint')), findsOneWidget);
      expect(find.text('Go covert'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-covert')));
      await tester.pumpAndSettle();
      expect((answer, went), (false, 1));
      // Without the option there is no button.
      await tester.pumpWidget(host(Consumer(
        builder: (context, ref, _) => TextButton(onPressed: () => BorderPrompt.ask(context, ref, s, {rival}), child: const Text('ask')),
      )));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-covert')), findsNothing);
    });
  });

  group('RoundReport.stealthNews', () {
    test('an own unit that is exposed now, a stealth unit of another player that is seen now, and a covert intruder that was found', () {
      final mine = unit(UnitType.submarine, -8, 0);
      final theirs = unit(UnitType.submarine, 9, 9, rival);
      final before = world([mine]);
      final after = StealthRules.expose(world([mine, theirs]), [mine.id]);
      final withIncident = after.copyWith(
          diplomacy: after.diplomacy.copyWith(incidents: [...after.diplomacy.incidents, Incident(IncidentKind.covertIntrusion, rival, me, after.turn)]));
      final lines = [for (final e in RoundReport.stealthNews(before, withIncident, me)) e.text];
      expect(lines, hasLength(3));
      expect(lines[0], startsWith('Exposed: your Submarine'));
      expect(lines[1], startsWith('Spotted: a Submarine of'));
      expect(lines[2], contains('covert intruder'));
      expect(RoundReport.stealthNews(withIncident, withIncident, me).where((e) => e.text.startsWith('Spotted')), isEmpty, reason: 'told once');
      expect(RoundReport.stealthNews(world([unit(UnitType.soldierTroop, 5, 5)]), world([unit(UnitType.soldierTroop, 5, 6)]), me), isEmpty);
    });
  });
}
