import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert.dart' show Recording, me, other, pos, unit, world;
import 'package:test/test.dart';

import '../../support/covert.dart' show planOf;

void main() {
  setUp(() => GameRng.seed(1));

  test('a recruit that finds a concealed enemy makes the training read the enemy army again', () {
    final partisan = unit(UnitType.partisan, 0, 1, other);
    final barracks = Building.create(BuildingType.barracks, pos(-1, 1), ownerID: me);
    final session = Recording(world(units: [partisan], mine: [barracks], war: true), me);
    final module = TrainingModule(TurnContext.forPlan(session, AiMemory(), planOf(session, ArsenalSkill.advanced)));
    List<String> seen() => [for (final u in module.enemy(AiView(session.state, me)).army) u.id];

    expect(seen(), isEmpty, reason: 'the partisan is concealed');
    expect(session.train(barracks.id, UnitType.soldierTroop), isTrue);
    expect(seen(), [partisan.id], reason: 'the recruit stands next to it');
  });
}
