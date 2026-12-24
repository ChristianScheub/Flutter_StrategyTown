import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:test/test.dart';

import 'ai_covert_module_test.dart' show planOf, Recording, world, unit, pos, me, other;

void main() {
  setUp(() => GameRng.seed(1));

  test('a recruit that finds a concealed enemy makes the training read the enemy army again', () {
    final partisan = unit(UnitType.partisan, 0, 1, other);
    final barracks = Building.create(BuildingType.barracks, pos(-1, 1), ownerID: me);
    final session = Recording(world(units: [partisan], mine: [barracks], war: true), me);
    final module = TrainingModule(session, planOf(session, ArsenalSkill.advanced), AiMemory());
    List<String> seen() => [for (final u in module.enemy(AiView(session.state, me)).army) u.id];

    expect(seen(), isEmpty, reason: 'the partisan is concealed');
    expect(session.train(barracks.id, UnitType.soldierTroop), isTrue);
    expect(seen(), [partisan.id], reason: 'the recruit stands next to it');
  });
}
