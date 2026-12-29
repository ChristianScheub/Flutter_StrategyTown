// `directed(...)`: what a mission writes once for a side the computer player plays for it.
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/mission_kit.dart';
import 'package:test/test.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
  '....................',
  '....................',
];

Scenario _mission(Side foe, {int age = 1}) => mission(
      id: 'test.kit',
      title: 'Kit',
      rows: _rows,
      age: age,
      sides: [player(const [Piece.unit(UnitType.soldierTroop, 1, 1)]), foe],
      objectives: const Objectives(stages: [
        Stage('one', [Goal('never', RoundReached(999))])
      ]),
    );

Side _side(Scenario m) => (m.start as PlacedStart).sides.last;

void main() {
  const pieces = [Piece.unit(UnitType.soldierTroop, 15, 1)];

  test('the brief is written once and stands in the objectives, in every age', () {
    for (final age in [1, 3]) {
      final m = _mission(directed('foe', 'Foe', pieces, quietRounds: 3, near: 4, otherwise: const Stand()), age: age);
      final side = _side(m);
      expect(side.role, SeatRole.directed);
      final brief = m.objectives!.briefs['foe']!;
      expect(brief, same(side.brief));
      expect((brief.quietRounds, brief.near, brief.economy), (3, 4, false));
      expect(brief.otherwise, isA<Stand>());
    }
  });

  test('a mission without directed sides keeps its objectives', () {
    final m = _mission(scripted('foe', 'Foe', SeatRole.guard, pieces));
    expect(m.objectives!.briefs, isEmpty);
  });

  test('the level is Medium unless said, and food is endless only without an economy and a stock', () {
    final plain = _side(_mission(directed('foe', 'Foe', pieces)));
    expect((plain.seat.level, plain.seat.style), ('medium', null));
    expect(plain.stock, {ResourceType.food: 99999});
    expect(_side(_mission(directed('foe', 'Foe', pieces, economy: true))).stock, isNull);
    expect(_side(_mission(directed('foe', 'Foe', pieces, stock: const {ResourceType.food: 50}))).stock,
        {ResourceType.food: 50});
  });
}
