import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/cyber.dart' show me, pos, world;
import 'package:test/test.dart';

import '../../support/cyber.dart' show planOf;

void main() {
  test('only advanced upgrades rested troops and the deterministic cap is four', () {
    GameRng.seed(16);
    final units = [for (var i = 0; i < 6; i++)
      UnitFactory.createUnit(UnitType.rider, pos(i % 3, i ~/ 3), ownerID: me)];
    units.sort((a, b) => a.id.compareTo(b.id));
    final veteran = units.last;
    units.last = veteran.copyWith(combatCapability: veteran.combatCapability!.copyWith(xp: VeteranRules.eliteXp));
    final base = world(mine: {'cavalry_tactics'}, units: units, peace: true);
    final start = base.copyWith(buildings: [...base.buildings,
        Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
    List<String> upgraded(AiDifficulty level, {int reserve = 0}) {
      final s = PlayerSession(start, me);
      UnitUpgradeModule(TurnContext.forPlan(s, AiMemory(), planOf(start, level)), reserveIron: reserve).run();
      return [for (final u in s.state.units) if (u.type == UnitType.dragoon) u.id];
    }
    expect(upgraded(AiDifficulty.medium), isEmpty);
    expect(upgraded(AiDifficulty.hardRules, reserve: 100000000), isEmpty);
    final first = upgraded(AiDifficulty.hardRules);
    expect(first, hasLength(4));
    expect(first, contains(veteran.id));
    expect(first, isNot(contains(units[3].id)));
    expect(first, upgraded(AiDifficulty.hardRules));
  });

  test('Hard keeps a galley available as a ferry even when empty', () {
    final galley = UnitFactory.createUnit(UnitType.galley, pos(1, 0), ownerID: me);
    final base = world(mine: {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id},
        units: [galley], peace: true);
    final s = base.copyWith(buildings: [...base.buildings, Harbour(id: 'port', position: pos(1, 0), ownerID: me)]);
    expect(UnitUpgradeRules.canUpgrade(s, me, galley.id), isTrue);
    final session = PlayerSession(s, me);
    UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.hardRules))).run();
    expect(session.state.units.single.type, UnitType.galley);
  });

  test('defence postpones an affordable upgrade of a rested rider', () {
    final rider = UnitFactory.createUnit(UnitType.rider, pos(1, 0), ownerID: me);
    final base = world(mine: {'cavalry_tactics'}, units: [
      rider,
      for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.tank, pos(i - 3, 1), ownerID: 'foe'),
    ]);
    final s = base.copyWith(buildings: [...base.buildings, Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
    expect(UnitUpgradeRules.canUpgrade(s, me, rider.id), isTrue);
    final plan = planOf(s, AiDifficulty.hardRules);
    expect(plan.phase, AiPhase.defend);
    final session = PlayerSession(s, me);
    UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    expect(session.state.units.first.type, UnitType.rider);
  });
}
