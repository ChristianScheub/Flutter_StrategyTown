import 'dart:math';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/erratic_agent.dart';
import 'package:game_core/src/agents/rule_based/event_response.dart';
import 'package:game_core/src/agents/rule_based/ruin_module.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'ai_event_response_test.dart' as events;
import 'fortify_test.dart' as fort;
import 'hunt_test.dart' as hunt;
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show world, unit, me, pos;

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
          lessThanOrEqualTo(start.units.single.maxActions * stride));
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
      final session = AgentSession(state, 'c');
      EventResponseModule(session, AiMemory()).run();
      expect(session.real.units.single.position, pos(-7 - stride, 9));

      final target = events.unit(UnitType.soldierTroop, -11, 9, owner: 'h');
      final occupied = state.copyWith(units: [weak, target]);
      expect(MapScan(occupied).stepToAttack(weak, target.position, 1),
          pos(-7 - stride, 9));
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
        final session = AgentSession(state, 'c');
        if (event) {
          EventResponseModule(session, AiMemory()).run();
        } else {
          RuinModule(session, AiMemory()).run();
        }
        expect(session.real.units.single.position,
            pos(-10 + seeker.actionsLeft * stride, 9),
            reason: 'event=$event');
      }
    });

    test('raiding soldiers follow the same budget at stride $stride', () {
      final fighter = unit(UnitType.soldierTroop, -8, 10);
      final start = applyStride(world(units: [fighter]), me);
      final session = AgentSession(start, me);
      final agent = ErraticAgent(_Wait(), Random(3), 0)
        ..raidLeft = 1
        ..raidOn = 'player';
      agent.playTurn(session);
      expect(
          session.real.units.single.position
              .manhattanDistance(fighter.position),
          fighter.actionsLeft * stride);
    });

    test('complete Hard turn advances the assigned builder at stride $stride',
        () {
      GameRng.seed(79);
      final worker = unit(UnitType.farmer, -17, 0);
      final state =
          world(units: [worker], done: {if (stride == 2) 'exoskeletons'});
      final session = AgentSession(state, me);
      final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
      agent.memory.builders.add(worker.id);
      agent.memory.buildSites[worker.id] = pos(-2, 0);
      agent.playTurn(session);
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
  void playTurn(AgentSession session) {}
}
