import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

/// No airfield too far back again: of the places where the enemy starts or arrives, at least the share [share] lies
/// within [reach] tiles of one of the player's airfields, those the engineers lay later included. With the airfields
/// as they were, each of these fails.
const _near = {
  'varga_02': (reach: 21, share: 90),
  'varga_03': (reach: 27, share: 40),
  'varga_04': (reach: 21, share: 60),
  'varga_05': (reach: 21, share: 45),
  'varga_06': (reach: 21, share: 70),
  'varga_08': (reach: 21, share: 65),
  'varga_10': (reach: 21, share: 70),
};

/// The missions whose card tells the player to relocate, and to which aircraft.
const _cards = {
  'varga_02': {UnitType.stealthFighter, UnitType.attackHelicopter},
  'varga_06': {UnitType.reconDrone, UnitType.combatDrone},
  'varga_08': {UnitType.stealthFighter, UnitType.stealthBomber, UnitType.transportHelicopter},
  'varga_10': {UnitType.stealthFighter, UnitType.stealthBomber},
};

/// Where a card promises that a place can be reached from the new field.
const _promised = {
  'varga_08': [Position(x: 28, y: 11)],
};

void main() {
  setUpAll(Campaign.install);

  for (final MapEntry(key: id, value: told) in _cards.entries) {
    test('$id: the aircraft the card names can relocate to the new field, and fit on it', () {
      final mission = Campaign.byId(id)!;
      var state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
      final me = ScenarioStart.humanId;
      GameState apply(Effect e) => e.apply(ObjectiveView(state, state.scenario!.objectives!, state.turn));
      final triggers = mission.objectives!.allTriggers;
      // (aircraft that arrive during the mission)
      for (final t in triggers) {
        for (final e in t.then.whereType<Spawn>()) {
          if (e.side == ScenarioStart.humanId || e.side == 'you') state = apply(e);
        }
      }
      final lay = [for (final t in triggers) ...t.then.whereType<Lay>()].single;
      state = apply(lay);
      final flyers = [for (final u in state.units) if (u.ownerID == me && told.contains(u.type)) u];
      expect({for (final u in flyers) u.type}, told);
      for (final u in flyers) {
        expect(AirOrders.cannotRelocate(state, u.resetActions(), lay.at), isNull, reason: '${u.type.name} at ${u.position.x},${u.position.y}');
      }
      expect(AirBases.freeSeatsAt(state, me, lay.at), greaterThanOrEqualTo(flyers.length));
      if (_promised[id] case final places?) {
        for (final u in flyers.where((u) => u.spec.airOrders.contains(AirOrder.attack))) {
          final radius = AirFlight.radiusOf(state, u.copyWith(position: lay.at));
          expect(places.any((p) => lay.at.manhattanDistance(p) <= radius), isTrue, reason: '${u.type.name}: $radius');
        }
      }
    });
  }

  for (final MapEntry(key: id, value: want) in _near.entries) {
    test('$id: an airfield of the player is near the front', () {
      final mission = Campaign.byId(id)!;
      final sides = (mission.start as PlacedStart).sides;
      final player = sides.firstWhere((s) => !s.seat.isAi);
      final enemies = {for (final w in mission.wars) if (w.members.contains(player.seat.id)) ...w.members}
        ..remove(player.seat.id);
      final triggers = mission.objectives!.allTriggers;
      final theirs = [
        for (final s in sides)
          if (enemies.contains(s.seat.id))
            for (final p in s.pieces)
              if (p.building != BuildingType.wall) Position(x: p.x, y: p.y),
        for (final t in triggers)
          for (final e in t.then.whereType<Brings>())
            if (enemies.contains(e.side))
              for (final (_, x, y) in e.units) Position(x: x, y: y),
      ];
      final fields = [
        for (final p in player.pieces)
          if (p.building == BuildingType.airfield) Position(x: p.x, y: p.y),
        for (final t in triggers)
          for (final e in t.then.whereType<Lay>()) e.at,
      ];
      final near = theirs.where((p) => fields.any((f) => f.manhattanDistance(p) <= want.reach)).length;
      expect(100 * near ~/ theirs.length, greaterThanOrEqualTo(want.share));
    });
  }
}
