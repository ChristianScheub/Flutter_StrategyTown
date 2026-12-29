import 'dart:math';

import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart' show MapScan;
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/counter_picker.dart' show me, pos, unit, world;
import 'package:game_core/testing/cyber.dart' as home;
import 'package:game_core/testing/event_response.dart' as events;
import 'package:game_core/testing/fortify.dart' as fort;
import 'package:game_core/testing/hunt.dart' as hunt;
import 'package:test/test.dart';

import '../support/cyber.dart' as home;
import '../support/fortify.dart' as fort;
import '../support/hunt.dart' as hunt;

void main() {
  for (final stride in [1, 2]) {
    GameState applyStride(GameState s, String owner) {
      final techs = {...s.researchOf(owner).completed}..remove('exoskeletons');
      if (stride == 2) techs.add('exoskeletons');
      final next = s.copyWith(
          research: {...s.research, owner: PlayerResearch(completed: techs)});
      expect(ResearchRules.landStride(next.researchOf(owner)), stride);
      return next;
    }

    test('route cuts, approach tiles and reserved work at stride $stride', () {
      final builder = unit(UnitType.architect, -14, 0).copyWith(actionsLeft: 2);
      final state = applyStride(world(units: [builder]), me);
      final steps = [for (var i = 1; i <= 8; i++) pos(-14 + i, 0)];
      expect(
          MovementRules.legEnd(state, builder, steps), steps[2 * stride - 1]);
      expect(MapScan(state).stepToward(builder, steps.last, reserve: 1),
          steps[stride - 1]);
      expect(MovementRules.legEnd(state, builder, steps, reserve: 2), isNull);
      expect(
          MovementRules.legEnd(state, builder, steps.take(2).toList(),
              stopBeforeGoal: true),
          steps.first);
      expect(
          MovementRules.legEnd(state, builder, [steps.first],
              stopBeforeGoal: true),
          isNull);
    });

    test(
        'a scout walks to the shore overlooking an unseen island at stride $stride',
        () {
      final walker =
          unit(UnitType.soldierTroop, -10, 0).copyWith(actionsLeft: 1);
      final start =
          hunt.world(units: [walker], rivalX: 10).copyWith(research: {});
      final hidden = applyStride(
          start.copyWith(
            fogOfWar: true,
            units: [
              ...start.units,
              UnitFactory.createUnit(UnitType.settler, pos(10, 0),
                  ownerID: hunt.rival)
            ],
          ),
          me);
      final memory = AiMemory()
        ..hunt.search = pos(5, 0)
        ..hunt.walker = walker.id;
      final drafted = <String>{};
      final end = hunt.hunt(hidden, memory, drafted: drafted);
      expect(drafted, contains(walker.id));
      // Its own land goes twice as far.
      expect(GameState.unitById(end.units, walker.id)!.position,
          pos(-10 + 2 * stride, 0));
    });

    for (final portCity in [true, false]) {
      test(
          'island invasion approaches a ${portCity ? "harbour" : "port city"} site at stride $stride',
          () {
        final worker =
            unit(portCity ? UnitType.architect : UnitType.settler, -8, 0)
                .copyWith(actionsLeft: 1);
        final start = hunt.world(units: [worker], rivalX: 12);
        // Five tiles across, beyond the bridge limit. The older city is either
        // close enough for a harbour or too far inland to reach the coast.
        final s = applyStride(
            start.copyWith(
              map: start.map.withTiles([
                for (var x = 4; x <= 6; x++)
                  for (var y = -2; y <= 2; y++)
                    Tile(position: pos(x, y), type: TileType.water),
              ]),
              buildings: [
                Building.create(
                    BuildingType.cityCenter, pos(portCity ? -1 : -11, 0),
                    ownerID: me),
                ...start.buildings.where((b) => b.ownerID != me),
              ],
            ),
            me);
        final mem = AiMemory();
        final end = hunt.hunt(s, mem);
        expect(mem.hunt.goal, pos(12, 0));
        expect(portCity ? mem.hunt.builder : mem.hunt.settler, worker.id);
        expect(
            GameState.unitById(end.units, worker.id)!
                .position
                .manhattanDistance(worker.position),
            // Partly over own land, which costs half.
            stride == 2 ? 3 : (portCity ? 1 : 2));
      });
    }

    test('bridge and fortification builders at stride $stride', () {
      GameRng.seed(1);
      final builder = unit(UnitType.architect, -4, 0);
      var s = applyStride(hunt.world(units: [builder], rivalX: 9), me);
      final memory = AiMemory();
      for (var i = 0; i < 7; i++) {
        s = hunt.hunt(
            s.copyWith(units: [
              for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)
            ]),
            memory);
      }
      expect(s.getBuildingAt(pos(2, 0))?.type, BuildingType.dam);
      final start = applyStride(fort.world(architects: 1), me);
      final end = fort.round(start, AiMemory());
      expect(end.units.single.position, isNot(start.units.single.position));
      expect(
          end.units.single.position
              .manhattanDistance(start.units.single.position),
          lessThanOrEqualTo(2 * start.units.single.maxActions * stride));
    });

    for (final library in [false, true]) {
      test(
          'defend ${library ? "library" : "city"} without research victory at stride $stride',
          () {
        final x = library ? -2 : 0;
        final y = library ? -2 : 0;
        final guard = unit(UnitType.soldierTroop, x - stride * 2, y)
            .copyWith(actionsLeft: 1);
        final foe = UnitFactory.createUnit(UnitType.soldierTroop, pos(x + 2, y),
            ownerID: 'foe');
        final base = home.world(units: [guard, foe]);
        final state = applyStride(
            base.copyWith(
              researchVictory: false,
              buildings: base.buildings
                  .where((b) => library || b.type != BuildingType.library)
                  .toList(),
              map: base.map.withTiles([
                for (var i = x - 5; i <= x + 2; i++)
                  Tile(position: pos(i, y), type: TileType.grass),
              ]),
            ),
            me);
        final session = PlayerSession(state, me);
        final memory = AiMemory();
        MilitaryModule(TurnContext.forPlan(session, memory, home.planOf(state, AiDifficulty.hardRules, memory)))
            .run();
        // Over own land the guard gets farther: all the way to the city.
        expect(GameState.unitById(session.real.units, guard.id)!.position,
            pos(library && stride == 2 ? x - 1 : x, y));
      });
    }

    test('unfunded architect approaches a library site at stride $stride', () {
      final worker = unit(UnitType.architect, -12, 0).copyWith(actionsLeft: 1);
      final base = home.world(units: [worker], stock: 0, peace: true);
      final state = applyStride(
          base.copyWith(
            researchVictory: false,
            buildings: base.buildings
                .where((b) =>
                    b.type != BuildingType.library &&
                    b.type != BuildingType.university)
                .toList(),
            map: base.map.withTiles([
              for (var x = -12; x <= 5; x++)
                for (var y = -5; y <= 5; y++)
                  Tile(position: pos(x, y), type: TileType.grass),
            ]),
          ),
          me);
      final session = PlayerSession(state, me);
      final memory = AiMemory();
      ResearchModule(TurnContext.forPlan(session, memory, home.planOf(state, AiDifficulty.hardRules, memory)))
          .run();
      expect(memory.homeProject[worker.id], BuildingType.library);
      expect(
          session.real.units.single.position.manhattanDistance(worker.position),
          stride);
    });

    test('plague retreat and approach to an occupied target at stride $stride',
        () {
      GameRng.seed(9);
      final weak = events
          .hurt(events.unit(UnitType.soldierTroop, -7, 9), 20)
          .copyWith(actionsLeft: 1);
      final start = events.world(units: [weak]);
      final clear = start.map.withTiles([
        for (var x = -12; x <= -7; x++)
          Tile(position: pos(x, 9), type: TileType.grass),
      ]);
      final state = applyStride(
          EventRules.forceStart(start.copyWith(map: clear), EventKind.plague),
          'c');
      final session = PlayerSession(state, 'c');
      EventResponseModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
      expect(session.real.units.single.position, pos(-7 - 2 * stride, 9));

      final target = events.unit(UnitType.soldierTroop, -11, 9, owner: 'h');
      final occupied = state.copyWith(units: [weak, target]);
      expect(MapScan(occupied).stepToAttack(weak, target.position, 1),
          pos(-7 - 2 * stride, 9));
      final offshore = occupied.copyWith(
          map: clear
              .withTile(Tile(position: target.position, type: TileType.water)));
      expect(PathFinder.path(offshore, weak, target.position), isNull,
          reason: 'exercise the fallback to an adjacent firing position');
      expect(MapScan(offshore).stepToAttack(weak, target.position, 1),
          pos(stride == 2 ? -10 : -9, 9));
    });

    test('event and ruin seekers follow a known route at stride $stride', () {
      final seeker = events.unit(UnitType.soldierTroop, -10, 9);
      final start = events.world(units: [seeker]);
      final state = applyStride(
          start.copyWith(
              map: start.map.withTiles([
                for (var x = -10; x <= 2; x++)
                  Tile(position: pos(x, 9), type: TileType.grass),
              ]),
              events: GameEvents.none.copyWith(sites: [
                FindSite(
                    id: 'r',
                    kind: EventKind.find,
                    player: 'c',
                    x: 2,
                    y: 9,
                    seen: true),
              ])),
          'c');
      for (final event in [true, false]) {
        final session = PlayerSession(state, 'c');
        if (event) {
          EventResponseModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
        } else {
          RuinModule(TurnContext(session, AiMemory(), AiProfile.balanced)).run();
        }
        expect(session.real.units.single.position,
            // The first tiles are own land.
            pos(-10 + seeker.actionsLeft * stride + 1, 9),
            reason: 'event=$event');
      }
    });

    test('raiding soldiers follow the same budget at stride $stride', () {
      final fighter = unit(UnitType.soldierTroop, -8, 10);
      final start = applyStride(world(units: [fighter]), me);
      final session = PlayerSession(start, me);
      final agent = ErraticAgent(_Wait(), Random(3), 0)
        ..raidLeft = 1
        ..raidOn = 'player';
      agent.playTurn(session, AiDirective.free);
      expect(
          session.real.units.single.position
              .manhattanDistance(fighter.position),
          fighter.actionsLeft * stride);
    });

    test('complete Hard turn advances the assigned builder at stride $stride',
        () {
      GameRng.seed(79);
      final worker = unit(UnitType.farmer, -17, 0);
      final open =
          world(units: [worker], done: {if (stride == 2) 'exoskeletons'});
      // The farm needs its field.
      final state = open.copyWith(
          map: open.map.withTile(open.map
              .getTile(pos(-2, 0))
              .copyWith(resourceType: ResourceType.food)));
      final session = PlayerSession(state, me);
      final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
      agent.memory.builders.add(worker.id);
      agent.memory.buildSites[worker.id] = pos(-2, 0);
      agent.playTurn(session, AiDirective.free);
      final after = session.real.units.firstWhere((u) => u.id == worker.id);
      expect(after.position, pos(-17 + worker.actionsLeft * stride, 0));
      expect(after.actionsLeft, 0);
      expect(session.rejected.keys.where((key) => key.startsWith('moveUnit:')),
          isEmpty);
    });
  }
}

class _Wait implements PlayerAgent {
  @override
  void playTurn(PlayerSession session, AiDirective directive) {}
}
