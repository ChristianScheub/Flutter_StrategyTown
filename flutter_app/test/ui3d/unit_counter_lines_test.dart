// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/combat_verdict.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/unit_counter_lines.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

/// The role badge and the counter lines of the unit panel, and the "Counter" line of the attack preview (arsenal concept, 6.4,
/// stage 1): derived from `CounterTable` through `UnitCounterInfo`, shown in words (nothing is told by colour alone).
void main() {
  Widget host(Widget child) => MaterialApp(theme: HudStyle.theme(ThemeData()), home: Scaffold(body: child));
  String textOf(WidgetTester tester, String key) => (tester.widget<Text>(find.byKey(ValueKey(key)))).textSpan!.toPlainText();

  testWidgets('chemical artillery identifies its target restrictions', (tester) async {
    await tester.pumpWidget(host(UnitCounterLines(spec: UnitSpecs.of(UnitType.gasArtillery))));
    expect(find.text('Hits enemy units only. Cannot damage buildings.'), findsOneWidget);
    expect(textOf(tester, 'strongAgainst'), contains('Footman x1.5'));
  });

  group('UnitCounterInfo (the view-model)', () {
    test('a pikeman: strong against ranged x2 and cavalry x1.6, weak against armour x0.7 and the machine gun x0.8, countered by ranged, machine gun, siege and gas', () {
      final info = UnitCounterInfo.of(UnitSpecs.of(UnitType.pikeman))!;
      expect(info.roleLabel, 'Pikeman');
      expect([for (final e in info.strongAgainst) e.text], ['Ranged x2', 'Cavalry x1.6']);
      expect([for (final e in info.weakAgainst) e.text], ['Armour x0.7', 'Machine gun x0.8']);
      expect(info.counteredBy, [CombatRole.ranged, CombatRole.machineGun, CombatRole.siege, CombatRole.gas]);
      expect(info.hitsAir, isFalse);
    });

    test('the lists are the row of the table, strongest first; the 18 roles of the table have a label, units without a role have no info', () {
      for (final role in CombatRole.values) {
        expect(role.label, isNotEmpty);
      }
      expect(CombatRole.values.map((r) => r.label).toSet(), hasLength(19));
      for (final t in UnitType.values) {
        final spec = UnitSpecs.of(t);
        final info = UnitCounterInfo.of(spec);
        if (spec.role == CombatRole.none) {
          expect(info, isNull, reason: t.name);
          continue;
        }
        // A unit with factors of its own against a domain says what the fight does (game_core's counter_types_test).
        if (spec.strongAgainst.isEmpty) {
          expect({for (final e in info!.strongAgainst) e.role}, CounterTable.strongAgainstOf(spec.role).toSet(), reason: t.name);
        }
        expect(info!.counteredBy, CounterTable.counteredBy(spec.role), reason: t.name);
        for (var i = 1; i < info.strongAgainst.length; i++) {
          expect(info.strongAgainst[i - 1].factor, greaterThanOrEqualTo(info.strongAgainst[i].factor), reason: t.name);
        }
        for (final e in info.weakAgainst) {
          expect(e.factor, lessThan(1.0), reason: t.name);
        }
      }
    });

    test('a factor reads without a trailing zero, a product of two factors with two decimals', () {
      expect(UnitCounterLines.factorText(1.6), '1.6');
      expect(UnitCounterLines.factorText(2), '2');
      expect(UnitCounterLines.factorText(1.0499999999999998), '1.05');
      expect(UnitCounterLines.factorText(0.7), '0.7');
    });
  });

  group('UnitCounterLines (the widget)', () {
    testWidgets('shows the role, "Hits harder" and "Hits softer" in words', (tester) async {
      await tester.pumpWidget(host(UnitCounterLines(spec: UnitSpecs.of(UnitType.pikeman))));
      expect(textOf(tester, 'unitRole'), contains('Type: Pikeman'));
      expect(textOf(tester, 'strongAgainst'), 'Hits harder: Ranged x2, Cavalry x1.6');
      expect(textOf(tester, 'weakAgainst'), 'Hits softer: Armour x0.7, Machine gun x0.8');
    });

    testWidgets('the mobile flak says that it shoots at aircraft; a role with no weak entry shows no "Hits softer" line', (tester) async {
      await tester.pumpWidget(host(UnitCounterLines(spec: UnitSpecs.of(UnitType.mobileFlak))));
      expect(textOf(tester, 'unitRole'), contains('shoots at aircraft'));
      await tester.pumpWidget(host(UnitCounterLines(spec: UnitSpecs.of(UnitType.fighter))));
      expect(find.byKey(const ValueKey('weakAgainst')), findsNothing, reason: 'the fighter row has no factor below 1');
      expect(textOf(tester, 'strongAgainst'), 'Hits harder: Helicopter x2.5, Bomber x2.5, Drone x2.5');
    });

    testWidgets('a unit without a role shows nothing', (tester) async {
      await tester.pumpWidget(host(UnitCounterLines(spec: UnitSpecs.of(UnitType.settler))));
      expect(find.byKey(const ValueKey('unitRole')), findsNothing);
      expect(find.byType(Text), findsNothing);
    });
  });

  group('the unit panel and the attack preview', () {
    GameState fight(UnitType mine, UnitType theirs) {
      var s = eraWorld();
      s = s.copyWith(diplomacy: s.diplomacy.withRelation('h', 'a', const Relation(DiplomaticStatus.war, since: 1)));
      final a = UnitFactory.createUnit(mine, const Position(x: 10, y: 10), ownerID: 'h');
      final t = UnitFactory.createUnit(theirs, const Position(x: 11, y: 10), ownerID: 'a');
      return s.copyWith(units: [...s.units, a, t]);
    }

    testWidgets('the action panel of a selected combat unit (here a unit of another player) shows its role and the counter lines', (tester) async {
      final s = fight(UnitType.pikeman, UnitType.rider);
      final pike = s.units.firstWhere((u) => u.ownerID == 'h' && u.type == UnitType.pikeman);
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(Align(
        alignment: Alignment.bottomCenter,
        child: ActionPanel3D(
          gameState: s.copyWith(currentPlayerId: 'a'),
          selection: ResolvedSelection(Selection(unitId: pike.id), s.copyWith(currentPlayerId: 'a')),
          details: const Text('CLASSIC'),
          onFoundCity: () {},
          onHarvest: () {},
          onBuild: (_) {},
          onTrain: (_) {},
          onUpgrade: () {},
          onRepairWall: () {},
          onLayMine: () {},
          onClose: () {},
        ),
      )));
      expect(textOf(tester, 'unitRole'), contains('Pikeman'));
      expect(textOf(tester, 'strongAgainst'), contains('Cavalry x1.6'));
    });

    test('the preview line is "Counter" with the factor of the table: a pikeman on a rider x1.6, the rider on the pikeman x0.6', () {
      final s = fight(UnitType.pikeman, UnitType.rider);
      final pike = s.units.firstWhere((u) => u.type == UnitType.pikeman), rider = s.units.firstWhere((u) => u.type == UnitType.rider);
      final line = CombatSystem.breakdown(s, pike, rider).lines.firstWhere((l) => l.key == 'kind');
      expect((line.label, line.factor), ('Counter', 1.6));
      expect(CombatSystem.breakdown(s, rider, pike).lines.firstWhere((l) => l.key == 'kind').factor, 0.6);
      // The preview equals the damage (the same function).
      expect(CombatSystem.breakdown(s, pike, rider).damage, CombatSystem.attackDamage(s, pike, rider));
    });

    test('a pair without a role entry has no Counter line', () {
      final s = fight(UnitType.soldierTroop, UnitType.mercenary);
      final a = s.units.firstWhere((u) => u.type == UnitType.soldierTroop), t = s.units.firstWhere((u) => u.type == UnitType.mercenary);
      expect(CombatSystem.breakdown(s, a, t).lines.where((l) => l.key == 'kind'), isEmpty);
    });

    testWidgets('the verdict card names the counter in "Why?" as "Counter x1.6"', (tester) async {
      final s = fight(UnitType.pikeman, UnitType.rider);
      final pike = s.units.firstWhere((u) => u.type == UnitType.pikeman);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final odds = CombatPreview.of(s, pike);
      final verdict = CombatVerdict.of(s, pike, odds.first);
      expect(verdict.influences.map((i) => i.label), contains('Counter x1.6'));
      await tester.pumpWidget(host(CombatVerdictCard(state: s, attacker: pike, odds: odds, onAttack: (_) {})));
      await tester.tap(find.byKey(const ValueKey('whyButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calculation')), findsOneWidget);
      expect(find.text('Counter'), findsOneWidget);
      expect(find.text('x1.6'), findsOneWidget);
    });
  });
}
