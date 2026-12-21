import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/unit_upgrade_module.dart';
import 'package:test/test.dart';
import 'ai_cyber_module_test.dart' show world, me, planOf, pos;

void main() {
  test('only advanced upgrades rested troops and the deterministic cap is four', () {
    GameRng.seed(16);
    final units = [for (var i = 0; i < 6; i++)
      UnitFactory.createUnit(UnitType.rider, pos(i % 3, i ~/ 3), ownerID: me)];
    final base = world(mine: {'cavalry_tactics'}, units: units, peace: true);
    final start = base.copyWith(buildings: [...base.buildings,
        Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
    List<String> upgraded(AiDifficulty level, {int reserve = 0}) {
      final s = AgentSession(start, me);
      UnitUpgradeModule(s, planOf(start, level), reserveIron: reserve).run();
      return [for (final u in s.state.units) if (u.type == UnitType.dragoon) u.id];
    }
    expect(upgraded(AiDifficulty.medium), isEmpty);
    expect(upgraded(AiDifficulty.hardRules, reserve: 100000000), isEmpty);
    final first = upgraded(AiDifficulty.hardRules);
    expect(first, hasLength(4));
    expect(first, upgraded(AiDifficulty.hardRules));
  });
}
