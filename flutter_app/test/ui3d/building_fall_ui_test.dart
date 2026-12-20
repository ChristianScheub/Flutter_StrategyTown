// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_fall.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState land(List<Building> buildings, List<Unit> units) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -12; y <= 12; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: buildings,
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: 5,
      );
}

Building city({int level = 4, int? health}) {
  var b = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'ai_player');
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return health == null ? b : b.copyWith(currentHealth: health);
}

Unit unit(UnitType t, int x, int y) => UnitFactory.createUnit(t, pos(x, y), ownerID: 'player');

Widget host(Widget child) => MaterialApp(home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: child)));

void main() {
  setUp(() => GameRng.seed(1));

  group('a city in breach', () {
    final c = city();
    final breached = c.copyWith(currentHealth: BuildingFall.breachBelow(c) - 1);
    final soldier = unit(UnitType.soldierTroop, 1, 0);

    test('the preview says capture and what it changes', () {
      final s = land([breached], [soldier]);
      final o = CombatPreview.of(s, soldier).single;
      expect(o.captured, isTrue);
      expect(o.kind, BuildingAttackKind.capture);
      expect(o.facts.first, startsWith('Level 4 → 2'));
      expect(o.facts.any((f) => f.contains('Their last city')), isTrue, reason: 'one city: everything is looted');
      final v = CombatVerdict.of(s, soldier, o);
      expect(v.captures, isTrue);
      expect(v.level, VerdictLevel.sure);
    });

    testWidgets('the button says Capture', (tester) async {
      final s = land([breached], [soldier]);
      await tester.pumpWidget(host(CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {})));
      expect(find.descendant(of: find.byKey(const ValueKey('attackButton')), matching: find.text('Capture')), findsOneWidget);
      expect(find.byKey(const ValueKey('verdictNotes')), findsOneWidget);
    });

    test('a ranged unit only damages and is told that a melee unit must take it', () {
      final s = land([breached], [unit(UnitType.archer, 2, 0)]);
      final archer = s.units.single;
      final o = CombatPreview.of(s, archer).single;
      expect(o.captured, isFalse);
      expect(o.breachBefore, isTrue);
      final v = CombatVerdict.of(s, archer, o);
      expect(v.captures, isFalse);
      expect(v.notes.single, 'Already in breach: only a melee unit can take it');
    });

    test('the troop plan gives the facts and the card says Capture', () {
      final s = land([breached], [soldier]);
      final plan = TroopAttack.plan(s, [soldier], pos(0, 0));
      expect(plan.buildingCaptured, isTrue);
      expect(plan.captureFacts, isNotEmpty);
    });
  });

  group('a healthy city', () {
    final soldier = unit(UnitType.soldierTroop, 1, 0);

    test('the verdict names the breach and the attack stays an attack', () {
      final c = city();
      final s = land([c], [soldier]);
      final o = CombatPreview.of(s, soldier).single;
      expect(o.captured, isFalse);
      expect(o.breachBelow, BuildingFall.breachBelow(c));
      final v = CombatVerdict.of(s, soldier, o);
      expect(v.captures, isFalse);
      expect(v.notes.single, startsWith('Breach below'));
    });

    test('an attack that opens the breach says so', () {
      final c = city();
      final s0 = land([c], [soldier]);
      final damage = CombatRules.damageToBuilding(s0, soldier);
      final hurt = c.copyWith(currentHealth: BuildingFall.breachBelow(c) + damage - 1);
      final s = land([hurt], [soldier]);
      final o = CombatPreview.of(s, soldier).single;
      expect(o.breachAfter, isTrue);
      expect(CombatVerdict.of(s, soldier, o).notes.single, 'This opens the breach: a melee unit can take it next');
    });

    testWidgets('the troop card shows the breach and keeps Attack', (tester) async {
      final s = land([city()], [soldier]);
      final plan = TroopAttack.plan(s, [soldier], pos(0, 0));
      await tester.pumpWidget(host(TroopAttackCard(
          attack: plan, type: UnitType.soldierTroop, defenderName: 'AI', defenderColor: Colors.red, onConfirm: () {}, onCancel: () {})));
      expect(find.text('Breach'), findsOneWidget);
      expect(find.textContaining('Attack · 1 unit'), findsOneWidget);
    });
  });

  test('a tower is taken over: level halves, no loot lines', () {
    var t = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'ai_player');
    for (var l = 1; l < 6; l++) {
      t = t.upgrade();
    }
    final hurt = t.copyWith(currentHealth: BuildingFall.breachBelow(t) - 1);
    final s = land([hurt], [unit(UnitType.soldierTroop, 1, 0)]);
    final facts = BuildingFall.captureFacts(s, hurt, 'player');
    expect(facts, hasLength(1));
    expect(facts.single, startsWith('Level 6 → 3'));
  });

  testWidgets('the health bar draws the breach line only for buildings that fall by damage', (tester) async {
    await tester.pumpWidget(host(const SizedBox(width: 100, child: BreachBar(hp: 10, max: 100, falls: true))));
    expect(find.byKey(const ValueKey('breachLine')), findsOneWidget);
    await tester.pumpWidget(host(const SizedBox(width: 100, child: BreachBar(hp: 10, max: 100))));
    expect(find.byKey(const ValueKey('breachLine')), findsNothing);
  });

  test('the round report tells of a city that fell, and not again of its buildings', () {
    final c = city(level: 6);
    final farm = Building.create(BuildingType.farm, pos(5, 0), ownerID: 'ai_player'); // outside the new core: stays
    final mine = Building.create(BuildingType.mine, pos(0, 2), ownerID: 'ai_player'); // inside it: goes with the city
    final breached = c.copyWith(currentHealth: 1);
    final soldier = unit(UnitType.soldierTroop, 1, 0);
    final before = land([breached, farm, mine], [soldier]);
    final after = CombatRules.attack(before, 'player', soldier.id, pos(0, 0)).state.copyWith(turn: 6);
    expect(after.events.captures, hasLength(1));
    final report = RoundReport.between(before, after, 'ai_player');
    final lines = [for (final e in report.entries) e.text];
    final fell = lines.where((t) => t.contains('took')).toList();
    expect(fell, hasLength(1), reason: lines.join(' | '));
    expect(fell.single, contains('level 6'));
    expect(fell.single, contains('now level 3'));
    expect(fell.single, contains('1 building went with it'));
    expect(after.buildings.firstWhere((b) => b.id == mine.id).ownerID, 'player');
    expect(after.buildings.firstWhere((b) => b.id == farm.id).ownerID, 'ai_player');
    expect(report.losses, 1, reason: 'the city is one loss; the mine that went with it and the farm that stayed add none');
    expect(report.entries.firstWhere((e) => e.text.contains('took')).lost, isTrue);
    expect(lines.where((t) => t.contains('destroyed')), isEmpty);
    // My own capture (already in the state before) is not told again.
    expect(RoundReport.between(after, after, 'ai_player').entries.where((e) => e.text.contains('took')), isEmpty);
  });
}
