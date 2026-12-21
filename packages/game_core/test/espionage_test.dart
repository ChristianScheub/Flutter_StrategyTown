import 'package:game_core/src/agents/rule_based/covert_module.dart';
import 'ai_covert_module_test.dart' show Recording, planOf;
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
      (setupSpy(spy, rival: {'agi_1'}), 'agi_1'),
      (setupSpy(spy, known: {'agi_1'}, rival: {'agi_2'}), 'agi_2'),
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

  test('counter-intelligence extends range and reports a successful theft once', () {
    final spy = unit(UnitType.spy, -3, 0, me);
    for (final protected in [false, true]) {
      final s = setupSpy(spy, rival: {'tools', if (protected) 'counter_intelligence'});
      final result = executeCommand(s, StealTechnology(me, spy.id, 'tools'));
      expect(result.ok, isTrue);
      final incidents = result.state.diplomacy.incidents;
      expect(incidents.length, protected ? 1 : 0);
      if (protected) expect(incidents.single.kind, IncidentKind.espionage);
      for (final distance in [2, 3, 4, 5]) {
        expect(StealthRules.detectedAt(s, {owner}, pos(-distance, 0), spy.spec.stealth!), distance <= (protected ? 4 : 2));
      }
    }
  });

  test('a detected spy is expelled and incurs the espionage penalty instead of intrusion', () {
    final spy = unit(UnitType.spy, -2, 0, me);
    final s = setupSpy(spy);
    final (after, incidents, moved) = CovertRules.settle(s, {});
    expect(moved, contains(spy.id));
    expect(TerritoryRules.isClosedAt(after, me, GameState.unitById(after.units, spy.id)!.position), isFalse);
    expect(incidents.single.kind, IncidentKind.espionage);
    expect(incidents.single.kind.weight, -6);
    final recorded = DiplomacyRules.recordCovertIntrusion(s, me, owner, kind: IncidentKind.espionage);
    expect(CovertRules.settle(recorded, {}).$2, isEmpty);
    expect(CovertRules.settle(recorded.copyWith(turn: s.turn + 3), {}).$2, hasLength(1));
  });

  test('only advanced spies move and steal with a remaining action', () {
    final spy = UnitFactory.createUnit(UnitType.spy, pos(-5, 0), ownerID: me);
    for (final skill in ArsenalSkill.values) {
      final session = Recording(setupSpy(spy), me);
      CovertModule(session, planOf(session, skill), AiMemory()).run();
      expect(session.real.researchOf(me).completed.contains('tools'), skill == ArsenalSkill.advanced);
    }
  });

  test('a stolen technology counts towards the next era immediately', () {
    final ids = TechTree.standard.technologies.where((t) => t.era == 1).map((t) => t.id);
    final threshold = (ids.length * TechTree.eraProgress).ceil();
    final known = {TechTree.eraKeys[1]!, ...ids.where((id) => id != 'tools' && id != TechTree.eraKeys[1]).take(threshold - 2)};
    final spy = unit(UnitType.spy, -3, 0, me);
    final s = setupSpy(spy, known: known);
    expect(EraRules.eraOf(s, me), 1);
    final result = executeCommand(s, StealTechnology(me, spy.id, 'tools'));
    expect(result.ok, isTrue);
    expect(EraRules.eraOf(result.state, me), 2);
  });
}
