import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/genghis/g01.dart';
import 'package:game_scenarios/src/campaign/genghis/g02.dart';
import 'package:game_scenarios/src/campaign/genghis/g03.dart';
import 'package:game_scenarios/src/campaign/genghis/g04.dart';
import 'package:game_scenarios/src/campaign/genghis/g05.dart';
import 'package:game_scenarios/src/campaign/genghis/g06.dart';
import 'package:game_scenarios/src/campaign/genghis/g07.dart';
import 'package:game_scenarios/src/campaign/genghis/g08.dart';
import 'package:game_scenarios/src/campaign/genghis/g09.dart';
import 'package:game_scenarios/src/campaign/genghis/g10.dart';
import 'package:test/test.dart';

import 'support/blunt.dart';
import 'support/bot.dart';
import 'support/ride_past.dart';
import 'support/star_proof.dart';
import 'support/solutions_genghis.dart';
import 'package:game_ai/internals.dart';

/// The ten missions of Genghis Khan's life.
final missions = [
  genghisBride, genghisGorge, genghisTatars, genghisNight, genghisFires, genghisXia, genghisPass, genghisGrain, genghisSamarkand, genghisIndus,
];

void main() {
  setUpAll(() {
    for (final m in missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('every side of the chapter stands in the second era', () {
    for (final m in missions) {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      for (final id in {ScenarioStart.humanId, ...state.scenario!.factionOf.keys}) {
        expect(EraRules.eraOf(state, id), 2, reason: '${m.id} $id');
      }
    }
  });

  test('no side knows a technology without what it builds on', () {
    for (final m in missions) {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      for (final id in {ScenarioStart.humanId, ...state.scenario!.factionOf.keys}) {
        final known = state.researchOf(id).completed;
        for (final t in known) {
          expect(known, containsAll(TechTree.standard.byId(t)!.requires), reason: '${m.id} $id $t');
        }
      }
    }
  });

  test('a goal and a bonus goal never share an id: each has its own text', () {
    for (final m in missions) {
      final o = m.objectives!;
      final ids = [for (final stage in o.stages) for (final g in stage.goals) g.id, for (final g in o.stars) g.id];
      expect(ids.toSet().length, ids.length, reason: m.id);
    }
  });

  for (final m in missions) {
    test('${m.id} stands on its map: farms on wheat, nothing in water or mountain', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      for (final b in state.buildings.whereType<Farm>()) {
        expect(state.map.getTile(b.position).isFarmland, isTrue, reason: 'farm at ${b.position.x},${b.position.y}');
      }
      final spots = <String>{};
      for (final u in state.units) {
        final tile = state.map.getTile(u.position);
        expect(u.isNaval ? tile.type == TileType.water : tile.isWalkable, isTrue,
            reason: '${u.type.name} at ${u.position.x},${u.position.y}');
        expect(spots.add('${u.position.x},${u.position.y}'), isTrue, reason: 'two units at ${u.position.x},${u.position.y}');
        expect(state.getBuildingAt(u.position)?.ownerID ?? u.ownerID, u.ownerID, reason: 'on a foreign building');
      }
    });

    test('${m.id} is not won by waiting and survives saving', () {
      var state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final orchestrator = CentralPlayers();
      final errors = CentralPlayers.agentErrors;
      while (!state.isGameOver && state.turn < m.objectives!.roundLimit! + 5) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
        if (state.turn == 4) state = GameState.fromJson(state.toJson());
      }
      expect(CentralPlayers.agentErrors, errors);
      final verdict = state.scenario!.objectives!.verdict;
      print('${m.id}: waiting ends ${verdict?.won} in round ${verdict?.round}');
      expect(verdict?.won, isFalse);
    });

    test('${m.id}: without a city the start food lasts to the round limit', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final me = ScenarioStart.humanId;
      if (state.buildings.any((b) => b.ownerID == me && b is CityCenter)) return;
      final eaten = [for (final u in state.units) if (u.ownerID == me) u.spec.upkeep].fold(0, (a, b) => a + b);
      expect(state.getPlayerResources(me).getAmount(ResourceType.food), greaterThanOrEqualTo(eaten * m.objectives!.roundLimit!));
    });

    test('${m.id} can be won', () {
      final bot = Bot.of(m);
      final verdict = bot.play(genghisSolutions[m.id]!(), rounds: m.objectives!.roundLimit! + 2);
      final o = bot.state.scenario!.objectives!;
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${o.stage} units ${bot.mine().length} lost ${o.lost}');
      expect(verdict?.won, isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  test('the Indus can be won with all three stars', () {
    final bot = Bot.of(genghisIndus);
    final verdict = bot.play(indusBoldPolicy, rounds: genghisIndus.objectives!.roundLimit! + 2);
    print('genghis_10 bold: ${verdict?.won} round ${verdict?.round} stars ${verdict?.stars} units ${bot.mine().length}');
    expect(verdict?.stars, 3);
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('the battle of the Indus names its goals, and the armies of its break', () {
    final o = genghisIndus.objectives!;
    final goals = {for (final stage in o.stages) for (final g in stage.goals) g.id};
    expect(o.battle!.places.keys.toSet(), goals);
    final state = ScenarioStart.build(genghisIndus.resolve(const GameSetup()), worldSeed: 1).state;
    final tags = state.scenario!.objectives!.tags;
    final fighters = [for (final g in o.battle!.army) ...tags[g]!];
    expect(o.battle!.fleesBelow, fighters.length ~/ 2);
    expect(tags[o.battle!.general], hasLength(1));
  });

  // The plain way of playing earns every bonus star of missions 1 to 9 (the Indus has its own test).
  for (final m in missions.take(9)) {
    test('${m.id}: every bonus star can be earned', () {
      final got = starsOf(m, genghisSolutions[m.id]!(), (wait: 0, radius: 7, seed: 5));
      expect(got, {for (final s in m.objectives!.stars) s.id});
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  noRidePast(genghisIndus, 'khwarazm.general', const {
    'straight ahead': [],
    'above': [Position(x: 24, y: 8), Position(x: 37, y: 8)],
    'below': [Position(x: 24, y: 26), Position(x: 37, y: 24)],
  });

  test('the Indus is lost by marching the whole army at the nearest enemy', () {
    for (final seed in const [1, 5, 9]) {
      GameRng.seed(seed);
      final bot = Bot.of(genghisIndus);
      expect(bot.play(blunt, rounds: 90)?.won, isFalse, reason: 'seed $seed');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
