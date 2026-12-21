import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/expansion_module.dart';
import 'package:game_core/src/agents/rule_based/front_builder.dart';
import 'package:test/test.dart';

import 'build_territory_test.dart' show world, bld, pos, me;

void main() {
  setUp(() => GameRng.seed(45));

  test('a tower values unclaimed tiles without counting the territory of a neighbour', () {
    final s = world([bld(BuildingType.cityCenter, 0, 0)]);
    final edge = pos(6, 0);
    final nearby = s.copyWith(buildings: [...s.buildings, bld(BuildingType.farm, 8, 0, owner: 'ai_player')]);
    int gain(GameState state, Position p) => TerritoryRules.neutralGain(state, BuildingType.defensiveTower, p);
    expect(gain(s, pos(2, 0)), 0);
    expect(gain(s, edge), greaterThan(0));
    expect(gain(nearby, edge), lessThan(gain(s, edge)));
    expect(TerritoryRules.neutralGain(s, BuildingType.wall, edge), 0);
  });

  test('an unthreatened AI builds a linked tower on the frontier', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(0, -6), ownerID: me);
    final s = world([bld(BuildingType.cityCenter, 0, 0), bld(BuildingType.cityCenter, 21, 0, owner: 'ai_player')],
        units: [architect]).copyWith(research: {me: const PlayerResearch(completed: {'watchtowers'})});
    final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.hardRules.profile);
    final session = AgentSession(s, me);
    FrontBuilder(session, plan).run();
    final tower = session.state.buildings.singleWhere((b) => b.type == BuildingType.defensiveTower);
    expect(BuildRules.zoneError(s, me, tower.type, tower.position), isNull);
    expect(Territory.of(s).ownerAt(tower.position), isNull);
    expect(Territory.of(session.state).ownerAt(tower.position), me);
  });

  test('a settler releases its target when a new border isolates the neutral site', () {
    final settler = UnitFactory.createUnit(UnitType.settler, pos(0, 0), ownerID: me);
    final s = world([
      bld(BuildingType.cityCenter, -12, 0), bld(BuildingType.cityCenter, 22, 0, owner: 'ai_player'),
      for (final (x, y) in [(2, 0), (-2, 0), (0, 2), (0, -2)]) bld(BuildingType.farm, x, y, owner: 'ai_player'),
    ], units: [settler]).copyWith(research: const {});
    expect(TerritoryRules.isClosedAt(s, me, pos(1, 0)), isTrue);
    expect(BuildRules.citySiteError(s, me, pos(10, 0)), isNull);
    final memory = AiMemory()..settleTargets[settler.id] = pos(10, 0);
    final session = AgentSession(s, me);
    ExpansionModule(session, memory).run();
    expect(memory.settleTargets[settler.id], isNull);
  });
}
