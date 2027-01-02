import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/frederick/f01.dart';
import 'package:game_scenarios/src/campaign/frederick/f02.dart';
import 'package:game_scenarios/src/campaign/frederick/f03.dart';
import 'package:game_scenarios/src/campaign/frederick/f04.dart';
import 'package:game_scenarios/src/campaign/frederick/f05.dart';
import 'package:game_scenarios/src/campaign/frederick/f06.dart';
import 'package:game_scenarios/src/campaign/frederick/f07.dart';
import 'package:game_scenarios/src/campaign/frederick/f08.dart';
import 'package:game_scenarios/src/campaign/frederick/f09.dart';
import 'package:game_scenarios/src/campaign/frederick/f10.dart';
import 'package:test/test.dart';

import 'support/army_plays.dart';
import 'support/blunt.dart';
import 'support/bot.dart';
import 'support/ride_past.dart';
import 'support/star_proof.dart';
import 'support/solutions_frederick.dart';
import 'package:game_ai/internals.dart';

/// The ten missions of Frederick's life.
final missions = [
  frederickMollwitz, frederickChotusitz, frederickHohenfriedberg, frederickSoor, frederickLobositz, frederickPrague, frederickKolin, frederickRossbach, frederickNeumarkt, frederickLeuthen,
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

  test('every side of the chapter stands in the third era', () {
    for (final m in missions) {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      for (final id in {ScenarioStart.humanId, ...state.scenario!.factionOf.keys}) {
        expect(EraRules.eraOf(state, id), 3, reason: '${m.id} $id');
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
      final verdict = bot.play(frederickSolutions[m.id]!(), rounds: m.objectives!.roundLimit! + 2);
      final o = bot.state.scenario!.objectives!;
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${o.stage} units ${bot.mine().length} lost ${o.lost}');
      expect(verdict?.won, isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  test('the battle of Leuthen names its goals, and the armies of its break', () {
    final o = frederickLeuthen.objectives!;
    expect(o.battle!.places.keys.toSet(), {for (final stage in o.stages) for (final g in stage.goals) g.id});
    final state = ScenarioStart.build(frederickLeuthen.resolve(const GameSetup()), worldSeed: 1).state;
    final tags = state.scenario!.objectives!.tags;
    expect(o.battle!.fleesBelow, [for (final g in o.battle!.army) ...tags[g]!].length ~/ 2);
    expect(tags[o.battle!.general], hasLength(1));
  });

  // The ways a test player earns each bonus star: (rounds it waits, how near the foe must be, the dice).
  const ways = <String, List<Way>>{
    'frederick_01': [(wait: 0, radius: 7, seed: 5)],
    'frederick_02': [(wait: 11, radius: 11, seed: 5), (wait: 0, radius: 7, seed: 5)],
    'frederick_03': [(wait: 0, radius: 7, seed: 5)],
    'frederick_04': [(wait: 0, radius: 7, seed: 5), (wait: 4, radius: 11, seed: 5)],
    'frederick_05': [(wait: 0, radius: 7, seed: 5), (wait: 2, radius: 7, seed: 5)],
    'frederick_06': [(wait: 0, radius: 7, seed: 5)],
    'frederick_07': [(wait: 0, radius: 7, seed: 5)],
    'frederick_08': [(wait: 4, radius: 4, seed: 5), (wait: 0, radius: 7, seed: 5)],
    'frederick_09': [(wait: 0, radius: 7, seed: 5), (wait: 2, radius: 11, seed: 5)],
    'frederick_10': [(wait: 0, radius: 7, seed: 5)],
  };

  for (final m in missions) {
    test('${m.id}: every bonus star can be earned', () {
      final earned = <String>{};
      for (final way in ways[m.id]!) {
        earned.addAll(starsOf(m, frederickSolutions[m.id]!(), way) ?? const {});
      }
      expect(earned, {for (final s in m.objectives!.stars) s.id});
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  noRidePast(frederickLeuthen, 'austria.general', const {
    'straight ahead': [],
    'above': [Position(x: 26, y: 2), Position(x: 40, y: 4)],
    'below': [Position(x: 26, y: 31), Position(x: 40, y: 29)],
  });

  test('Leuthen is lost by marching the whole army at the nearest enemy', () {
    for (final seed in const [1, 5, 9]) {
      GameRng.seed(seed);
      final bot = Bot.of(frederickLeuthen);
      expect(bot.play(blunt, rounds: 90)?.won, isFalse, reason: 'seed $seed');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  // Prague can be won that way, but at a price: the star for few losses asks for a plan.
  for (final (name, stubborn) in [
    ('the whole army at the nearest enemy', blunt),
    ('every unit at its own nearest enemy', bluntEach),
    ('the whole army and the commander at the nearest enemy', withCommander(blunt)),
    ('every unit at its own nearest enemy, the commander with them', withCommander(bluntEach)),
    ('the whole army at the nearest enemy, the commander behind it', withCommanderBehind(blunt)),
    ('every unit at its own nearest enemy, the commander behind them', withCommanderBehind(bluntEach)),
    ('the army as one body at the nearest enemy', (bot) => huntAll(bot, const Position(x: 24, y: 12))),
  ]) {
    test('Prague gives no star for few losses for sending $name', () {
      for (final wait in const [0, 3, 6]) {
        final stars = starsOf(frederickPrague, stubborn, (wait: wait, radius: 7, seed: 5));
        expect(stars ?? const <String>{}, isNot(contains('few')), reason: 'after $wait rounds');
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
