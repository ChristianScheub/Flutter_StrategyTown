// Pictures for the "towers and cities fall by damage" screens: runs only with
// --dart-define=SCREENSHOTS=true. They go to `docs/pr-screenshots/buildings-fall-ui/`.
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_fall.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/foreign_card_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

Position pos(int x, int y) => Position(x: x, y: y);

GameState land(List<Building> buildings, List<Unit> units) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -12; y <= 12; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  final s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: buildings,
        units: units,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        turn: 40,
      );
  return s.updatePlayerResources('ai_player',
      ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 900)}));
}

Building up(Building b, int level) {
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return b;
}

Building city(int level, {String owner = 'ai_player', Position? at}) =>
    up(Building.create(BuildingType.cityCenter, at ?? pos(0, 0), ownerID: owner), level);
Building tower(int level) => up(Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'ai_player'), level);
Unit unit(UnitType t, int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

void main() {
  setUpAll(() async {
    await loadFonts();
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  Future<void> show(WidgetTester tester, Widget child, {required Size size, double textScale = 1.0, double height = 330}) async {
    useSize(tester, size);
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    final base = HudStyle.theme(ThemeData(brightness: Brightness.dark));
    await tester.pumpWidget(shootable(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
          textTheme: base.textTheme.apply(fontFamilyFallback: emoji),
          primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: emoji)),
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: c!),
      home: Scaffold(
        backgroundColor: const Color(0xFF2B3A2D),
        body: Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.all(8), child: child)),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 200));
  }

  const phone = Size(390, 700);
  const landscape = Size(844, 390);

  final c = city(8);
  final inBreach = c.copyWith(currentHealth: BuildingFall.breachBelow(c) - 3);
  final soldier = unit(UnitType.soldierTroop, 1, 0);

  shotTest('01 verdict: the city is in breach, a melee unit takes it', (tester) async {
    final s = land([inBreach], [soldier]);
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}), size: phone);
    expect(find.text('Capture'), findsOneWidget);
    await shoot(tester, 'buildings-fall-ui/01-verdict-capture-city-phone');
  });

  shotTest('02 verdict: the same at text scale 1.3 and sideways', (tester) async {
    final s = land([inBreach], [soldier]);
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}),
        size: phone, textScale: 1.3);
    await shoot(tester, 'buildings-fall-ui/02-verdict-capture-city-text-1-3');
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}), size: landscape);
    await shoot(tester, 'buildings-fall-ui/03-verdict-capture-city-landscape');
  });

  shotTest('04 verdict: a healthy city, the breach is named', (tester) async {
    final s = land([c], [soldier]);
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}), size: phone);
    await shoot(tester, 'buildings-fall-ui/04-verdict-healthy-city-phone');
  });

  shotTest('05 verdict: this attack opens the breach', (tester) async {
    final s0 = land([c], [soldier]);
    final damage = CombatRules.damageToBuilding(s0, soldier);
    final s = land([c.copyWith(currentHealth: BuildingFall.breachBelow(c) + damage - 1)], [soldier]);
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}), size: phone);
    await shoot(tester, 'buildings-fall-ui/05-verdict-opens-breach-phone');
  });

  shotTest('06 verdict: a ranged unit, the city is in breach already', (tester) async {
    final s = land([inBreach], [unit(UnitType.archer, 2, 0)]);
    await show(tester, CombatVerdictCard(state: s, attacker: s.units.single, odds: CombatPreview.of(s, s.units.single), onAttack: (_) {}),
        size: phone);
    await shoot(tester, 'buildings-fall-ui/06-verdict-ranged-in-breach-phone');
  });

  shotTest('07 verdict: a tower is taken over', (tester) async {
    final t = tower(10);
    final hurt = t.copyWith(currentHealth: BuildingFall.breachBelow(t) - 1);
    final s = land([hurt], [soldier]);
    await show(tester, CombatVerdictCard(state: s, attacker: soldier, odds: CombatPreview.of(s, soldier), onAttack: (_) {}), size: phone);
    await shoot(tester, 'buildings-fall-ui/07-verdict-capture-tower-phone');
  });

  shotTest('08 troop card: a troop takes a city', (tester) async {
    final troop = [for (var i = 0; i < 6; i++) unit(UnitType.knight, 1, 0)];
    final s = land([inBreach], troop);
    final plan = TroopAttack.plan(s, troop, pos(0, 0));
    await show(tester, TroopAttackCard(attack: plan, type: UnitType.knight, defenderName: 'Computer', defenderColor: Colors.red, onConfirm: () {}, onCancel: () {}),
        size: phone);
    expect(find.textContaining('Capture ·'), findsOneWidget);
    await shoot(tester, 'buildings-fall-ui/08-troop-capture-city-phone');
  });

  shotTest('09 troop card: a troop hurts a healthy city', (tester) async {
    final troop = [for (var i = 0; i < 6; i++) unit(UnitType.knight, 1, 0)];
    final s = land([c], troop);
    final plan = TroopAttack.plan(s, troop, pos(0, 0));
    await show(tester, TroopAttackCard(attack: plan, type: UnitType.knight, defenderName: 'Computer', defenderColor: Colors.red, onConfirm: () {}, onCancel: () {}),
        size: phone);
    await shoot(tester, 'buildings-fall-ui/09-troop-hurt-city-phone');
  });

  shotTest('10 the card of a foreign city and tower (health bar with the breach line)', (tester) async {
    for (final (name, b) in [('city', inBreach), ('city-healthy', c.copyWith(currentHealth: (c.maxHealth * 0.6).round())), ('tower', tower(12).copyWith(currentHealth: 40))]) {
      final s = land([b], const []);
      await show(tester, ForeignCard3D(state: s, tile: pos(0, 0), onClose: () {}, big: true), size: phone);
      await shoot(tester, 'buildings-fall-ui/10-foreign-card-$name-phone');
    }
  });

  shotTest('11 round report: my city was taken', (tester) async {
    final mine = city(6, owner: 'ai_player');
    final farm = Building.create(BuildingType.farm, pos(5, 0), ownerID: 'ai_player');
    final before = land([mine.copyWith(currentHealth: 1), farm], [soldier]);
    final after = CombatRules.attack(before, 'player', soldier.id, pos(0, 0)).state.copyWith(turn: 41);
    final report = RoundReport.between(before, after, 'ai_player');
    await show(tester,
        HudPanel(padding: const EdgeInsets.fromLTRB(12, 6, 6, 6), child: SizedBox(width: 370, child: RoundReportView(report: report, onLookAt: (_) {}, onClose: () {}, big: false))),
        size: phone);
    await shoot(tester, 'buildings-fall-ui/11-round-report-city-taken-phone');
  });
}
