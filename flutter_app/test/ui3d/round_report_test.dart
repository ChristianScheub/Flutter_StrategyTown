// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/render/defense_view.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

Building bld(BuildingType t, int x, int y, {String owner = 'player'}) =>
    Building.create(t, Position(x: x, y: y), ownerID: owner);

void main() {
  group('round report', () {
    test('says what was lost or hurt on balance, with the situation next to it, never a guessed attacker', () {
      final troop = unitAt(UnitType.soldierTroop, 5, 5, id: 's');
      final farmer = unitAt(UnitType.farmer, 7, 5, id: 'f');
      final knight = unitAt(UnitType.knight, 6, 5, owner: 'ai_player', id: 'k');
      final farm = bld(BuildingType.farm, 9, 9);
      final before = world(testMap(), [troop, farmer, knight], buildings: [bld(BuildingType.cityCenter, 4, 4), farm], war: true);
      final after = before.copyWith(
        units: [
          for (final u in before.units)
            if (u.id == 's') u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.currentHealth - 14))
            else if (u.id != 'f') u
        ],
        buildings: [for (final b in before.buildings) b.id == farm.id ? b.copyWith(ownerID: 'ai_player') : b],
        turn: before.turn + 1,
      );
      final r = RoundReport.between(before, after, 'player');
      final texts = r.entries.map((e) => e.text).toList();
      expect(texts, contains('1 Soldier Troop −14 hp · enemy Knight next to them'));
      expect(texts.any((t) => t.startsWith('Lost: 1 Farmer · enemy Knight near its place')), isTrue);
      expect(texts.any((t) => t.endsWith('took your Farm')), isTrue);
      expect(r.hits, 1);
      expect(r.losses, 2);
      expect(r.urgent, isTrue);
      expect(r.of(ReportSection.underAttack).first.place, startsWith('Near '));
    });

    test('a pact that ran out is told, once; an alliance that can be left now is done news', () {
      GameState at(DiplomaticStatus status, int since, int turn) => world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')])
          .copyWith(turn: turn, diplomacy: Diplomacy().withRelation('player', 'ai_player', Relation(status, since: since)));
      final before = at(DiplomaticStatus.pact, 10, 19);
      final after = DiplomacyRules.endOfRound(before.copyWith(turn: 20));
      expect(after.diplomacy.status('player', 'ai_player'), DiplomaticStatus.peace);
      final r = RoundReport.between(before, after, 'player');
      final e = r.entries.singleWhere((x) => x.text.startsWith('The pact with'));
      expect(e.text, 'The pact with ${after.playerManager.getPlayer('ai_player')!.name} has ended');
      expect(e.section, ReportSection.needsYou);
      expect(r.needs, 1);
      // Nothing changed: no line. War is not "ended" either.
      expect(RoundReport.between(before, before.copyWith(turn: 20), 'player').entries.where((x) => x.text.contains('pact')), isEmpty);
      final war = before.copyWith(diplomacy: before.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war)));
      expect(RoundReport.between(before, war, 'player').entries.where((x) => x.text.contains('pact')), isEmpty);
      // The alliance: from the round it can be left.
      final ally = at(DiplomaticStatus.alliance, 10, 24);
      final later = ally.copyWith(turn: 25);
      final a = RoundReport.between(ally, later, 'player');
      expect(a.entries.map((x) => x.text), [contains('alliance with')]);
      expect(a.entries.single.section, ReportSection.done);
      expect(RoundReport.between(later, later.copyWith(turn: 26), 'player').entries, isEmpty);
      // The report only reads: the states stay as they were.
      expect(before.diplomacy.status('player', 'ai_player'), DiplomaticStatus.pact);
    });

    test('a coalition against you is announced, opens the report and says from when war may follow', () {
      final before = world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')]).copyWith(turn: 50);
      final name = before.playerManager.getPlayer('ai_player')!.name;
      final after = before.copyWith(
          turn: 51,
          diplomacy: before.diplomacy.copyWith(pledges: [const CoalitionPledge('ai_player', 'player', 50)]));
      final r = RoundReport.between(before, after, 'player');
      final e = r.entries.singleWhere((x) => x.text.contains('coalition'));
      expect(e.text, '$name joined a coalition against you · war may follow from round 55');
      expect(e.section, ReportSection.needsYou);
      expect(r.urgent, isTrue);
      // Told once; then its war, and in the end that it left.
      final later = after.copyWith(turn: 52);
      expect(RoundReport.coalitionNews(after, later, 'player'), isEmpty);
      final war = later.copyWith(
          diplomacy: later.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war)));
      expect(RoundReport.coalitionNews(later, war, 'player').single.text,
          '$name of the coalition against you is now at war with you');
      final left = war.copyWith(diplomacy: war.diplomacy.copyWith(pledges: const []));
      final gone = RoundReport.coalitionNews(war, left, 'player').single;
      expect(gone.text, '$name left the coalition against you');
      expect(gone.section, ReportSection.done);
    });

    test('order news: waiting needs you, arrived is done, walking on is left out', () {
      final s = world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')]);
      final e = RoundReport.fromNotices(s, const [
        AutoNotice('f', AutoNoticeKind.enemyNear, 'Farmer waits this round: enemy near'),
        AutoNotice('f', AutoNoticeKind.arrived, 'Farmer arrived at (3, 3)'),
        AutoNotice('f', AutoNoticeKind.walking, 'Farmer walks on'),
      ]);
      expect(e.map((x) => x.section), [ReportSection.needsYou, ReportSection.done]);
      expect(e.first.at, const Position(x: 3, y: 3));
      final quiet = const RoundReport(4, 'player', []).plus(e);
      expect(quiet.needs, 1);
      expect(quiet.urgent, isFalse);
    });

    test('the same news from many units is one line with a count; "every field has its workers" is left out', () {
      final s = world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')]);
      final e = RoundReport.fromNotices(s, const [
        AutoNotice('f', AutoNoticeKind.waiting, 'Farmer: no food in reach, waiting'),
        AutoNotice('g', AutoNoticeKind.waiting, 'Farmer: no food in reach, waiting'),
        AutoNotice('h', AutoNoticeKind.waiting, 'Farmer: no food in reach, waiting'),
        AutoNotice('i', AutoNoticeKind.waiting, 'Farmer: every field within 40 steps has its workers, waiting'),
      ]);
      expect(e.map((x) => x.text), ['Farmer: no food in reach, waiting (\u00d73)']);
    });

    testWidgets('the view: sections, places, "Show first", done folded', (tester) async {
      final looked = <Position>[];
      final r = RoundReport(5, 'player', const [
        ReportEntry(ReportSection.underAttack, Icons.close, HudStyle.bad, 'Lost: 1 Farmer · cause unknown',
            at: Position(x: 1, y: 1), place: 'Near Riverford', lost: true),
        ReportEntry(ReportSection.needsYou, Icons.pause, HudStyle.gold, 'Farmer waits', needs: true),
        ReportEntry(ReportSection.done, Icons.check, HudStyle.good, 'Research done: Masonry'),
      ]);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: RoundReportView(report: r, onLookAt: looked.add, onClose: () {}))));
      expect(find.text('Near Riverford'), findsOneWidget);
      expect(find.textContaining('NEEDS YOU'), findsOneWidget);
      expect(find.text('Research done: Masonry'), findsNothing, reason: 'done is folded');
      await tester.tap(find.textContaining('DONE'));
      await tester.pump();
      expect(find.text('Research done: Masonry'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reportShowFirst')));
      expect(looked, [const Position(x: 1, y: 1)]);
    });
  });

  group('defence and attack', () {
    test('move tiles in reach of an enemy tower are danger, with what its shot does', () {
      final archer = unitAt(UnitType.archer, 3, 3, id: 'a');
      final s = world(testMap(), [archer], buildings: [bld(BuildingType.defensiveTower, 12, 3, owner: 'ai_player')], war: true);
      final v = DefenseView.of(s, 'player', unit: archer, moves: const [Position(x: 4, y: 3), Position(x: 8, y: 3)]);
      expect(v.danger.keys, [const Position(x: 8, y: 3)]);
      expect(v.danger.values.single, greaterThan(0));
      final own = bld(BuildingType.defensiveTower, 2, 2);
      final w = DefenseView.of(world(testMap(), [], buildings: [own]), 'player', selected: own);
      expect(w.rings.single.range, greaterThanOrEqualTo(5));
    });

    for (final stride in [1, 2]) {
      test('round_report approach at stride $stride', () {
        final guard = unitAt(UnitType.archer, 5, 9, id: 'a').copyWith(actionsLeft: 1);
        final s = world(testMap(), [
          unitAt(UnitType.knight, 7, 5, owner: 'ai_player', id: 'k'), guard,
        ], buildings: [bld(BuildingType.cityCenter, 5, 5)], war: true).copyWith(research: {
          'player': PlayerResearch(completed: {if (stride == 2) 'exoskeletons'}),
        });
        final need = ArmyOverview.of(s).needs.first;
        expect(need.guardId, guard.id);
        expect(need.guardRounds, ((4 - stride) / (stride * guard.maxActions)).ceil());
        final path = PathFinder.path(s, guard, need.focus)!;
        expect(path[MovementRules.reachBudget(s, guard) - 1], Position(x: 5, y: 9 - stride));
      });
    }

    test('an empty city an enemy can reach is the first need, with the nearest free fighter', () {
      final city = bld(BuildingType.cityCenter, 5, 5);
      final s = world(testMap(), [
        unitAt(UnitType.knight, 7, 5, owner: 'ai_player', id: 'k'),
        unitAt(UnitType.archer, 5, 9, id: 'a'),
      ], buildings: [city], war: true);
      final o = ArmyOverview.of(s);
      expect(o.needs.first.kind, ArmyNeedKind.cityEmpty);
      expect(o.needs.first.title, contains('has no defenders · Knight 2 tiles away'));
      expect(o.needs.first.guardId, 'a');
    });

    test('a joint attack: other troops that reach the target join it', () {
      final s = world(testMap(), [
        unitAt(UnitType.archer, 3, 3, id: 'a1'),
        unitAt(UnitType.archer, 4, 6, id: 'a2'),
        unitAt(UnitType.soldierTroop, 9, 9, id: 'far'),
        unitAt(UnitType.knight, 4, 4, owner: 'ai_player', id: 'k'),
      ], war: true);
      final helpers = TroopAttack.helpers(s, const Position(x: 4, y: 4), {'a1'});
      expect(helpers.map((t) => t.lead!.id), ['a2']);
      final plan = TroopAttack.plan(s, [
        GameState.unitById(s.units, 'a1')!,
        ...TroopAttack.reaching(s, helpers.single, const Position(x: 4, y: 4), {'a1'}),
      ], const Position(x: 4, y: 4));
      expect(plan.attackers, ['a1', 'a2']);
    });
  });
}
