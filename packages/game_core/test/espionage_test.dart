import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'covert_crossing_test.dart' show world, me, owner, pos, unit;

GameState setupSpy(Unit spy, {Set<String> known = const {}, Set<String> rival = const {'tools'}, bool library = true}) {
  final s = world(units: [spy], done: {owner: rival, me: known},
      extra: [Building.create(BuildingType.cityCenter, pos(-10, 0), ownerID: me), if (library) Building.create(BuildingType.library, pos(-9, 0), ownerID: me)]);
  var map = s.map;
  for (var x = -10; x < 0; x++) {
    map = map.withTile(Tile(position: pos(x, 0), type: TileType.grass));
  }
  return s.copyWith(map: map);
}

void main() {
  setUp(() => GameRng.seed(1));
  test('theft through the codec consumes the spy and opens the trade window', () {
    final spy = unit(UnitType.spy, -3, 0, me);
    final s = setupSpy(spy, rival: {'tools', 'writing'});
    final c = CommandCodec.fromJson(CommandCodec.toJson(StealTechnology(me, spy.id, 'tools')));
    final result = executeCommand(s, c);
    expect(result.ok, isTrue, reason: result.error?.name);
    final after = result.state;
    expect(after.researchOf(me).completed, {'tools'});
    expect(after.researchOf(owner).completed, {'tools', 'writing'});
    expect(after.units, isEmpty);
    final t = after.diplomacy.techTransfers.single;
    expect((t.from, t.to, t.techId), (owner, me, 'tools'));
    expect(TechTradeRules.windowLeft(after, me, owner), greaterThan(0));
    expect(executeCommand(after, c).error, ActionError.unitNotFound);
  });

  test('no gain when known, unavailable, missing prerequisites or out of range', () {
    final spy = unit(UnitType.spy, -3, 0, me);
    for (final (s, id) in [
      (setupSpy(spy, known: {'tools'}), 'tools'),
      (setupSpy(spy, rival: {}), 'tools'),
      (setupSpy(spy, rival: {'sawmilling'}), 'sawmilling'),
      (setupSpy(spy, library: false), 'tools'),
      (setupSpy(spy.copyWith(position: pos(-4, 0))), 'tools'),
      (setupSpy(spy.copyWith(actionsLeft: 0)), 'tools'),
    ]) {
      final result = executeCommand(s, StealTechnology(me, spy.id, id));
      expect(result.ok, isFalse, reason: id);
      expect(result.state, same(s));
    }
  });
}
