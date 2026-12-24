import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/farm_work.dart';
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show world, me, pos;

/// The computer player trains no more farmers than there are fields for.
void main() {
  Building city() => Building.create(BuildingType.cityCenter, pos(-6, 0), ownerID: me);

  /// The world of the counter picker tests with plain grass round every city, so that only the fields of a test are there.
  GameState bare(List<Building> buildings) {
    final s = world(buildings: buildings);
    return s.copyWith(
        map: s.map.withTiles([
      for (var x = -32; x <= 0; x++)
        for (var y = -22; y <= 22; y++) Tile(position: pos(x, y), type: TileType.grass),
    ]));
  }

  GameState withFields(GameState s, List<Position> fields, {int amount = 0}) => s.copyWith(
      map: s.map.withTiles([
    for (final p in fields)
      s.map.getTile(p).copyWith(resourceType: ResourceType.food, resourceAmount: amount),
  ]));

  int farmersTrained(GameState s) {
    final session = AgentSession(s, me);
    final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
    agent.playTurn(session);
    return session.real.units.where((u) => u.ownerID == me && u.type == UnitType.farmer).length;
  }

  test('no field, no farmer', () {
    final s = bare([city()]);
    expect(FarmWork.fields(AiView(s, me), 9), 0);
    expect(farmersTrained(s), 0);
  });

  test('one field, at most one farmer', () {
    final s = withFields(bare([city()]), [pos(-10, 0)]);
    expect(FarmWork.fields(AiView(s, me), 9), 1);
    expect(farmersTrained(s), 1);
  });

  test('the count stops at the limit', () {
    final s = withFields(bare([city()]), [for (var y = -2; y <= 2; y++) pos(-10, y)]);
    expect(FarmWork.fields(AiView(s, me), 2), 2);
    expect(FarmWork.fields(AiView(s, me), 9), 5);
  });

  test('a field under a farm counts while it has wheat to harvest', () {
    final farm = Building.create(BuildingType.farm, pos(-10, 0), ownerID: me);
    GameState at(int amount) {
      final s = withFields(bare([city(), farm]), [farm.position], amount: amount);
      return s.copyWith(map: s.map.withTile(s.map.getTile(farm.position).copyWith(hasBuilding: true)));
    }

    expect(FarmWork.fields(AiView(at(20), me), 9), 1);
    expect(FarmWork.fields(AiView(at(0), me), 9), 0);
  });

  test('without fields the computer player still sends out settlers', () {
    bool expands(GameState s) => AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.hardRules.profile).wantsExpansion;
    expect(expands(bare([city()])), isTrue);
    expect(expands(withFields(bare([city()]), [pos(-10, 0)])), isFalse, reason: 'a farmer for the field comes first');
  });
}
