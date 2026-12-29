import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/napoleon/n01.dart';
import 'package:game_scenarios/src/campaign/napoleon/n02.dart';
import 'package:game_scenarios/src/campaign/napoleon/n03.dart';
import 'package:game_scenarios/src/campaign/napoleon/n04.dart';
import 'package:game_scenarios/src/campaign/napoleon/n05.dart';
import 'package:game_scenarios/src/campaign/napoleon/n06.dart';
import 'package:game_scenarios/src/campaign/napoleon/n07.dart';
import 'package:game_scenarios/src/campaign/napoleon/n08.dart';
import 'package:game_scenarios/src/campaign/napoleon/n09.dart';
import 'package:game_scenarios/src/campaign/napoleon/n10.dart';
import 'package:test/test.dart';

import 'support/blunt.dart';
import 'support/bot.dart';
import 'support/ride_past.dart';
import 'support/star_proof.dart';
import 'support/solutions_napoleon.dart';
import 'package:game_ai/internals.dart';

/// The ten missions of Napoleon's life.
final missions = [
  napoleonToulon, napoleonLodi, napoleonPyramids, napoleonMarengo, napoleonAusterlitz, napoleonJena, napoleonBorodino, napoleonBerezina, napoleonLeipzig, napoleonWaterloo,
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
      final verdict = bot.play(napoleonSolutions[m.id]!(), rounds: m.objectives!.roundLimit! + 2);
      final o = bot.state.scenario!.objectives!;
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${o.stage} units ${bot.mine().length} lost ${o.lost}');
      expect(verdict?.won, isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  test('the battle of Austerlitz names its goals, and the armies of its break', () {
    final o = napoleonAusterlitz.objectives!;
    expect(o.battle!.places.keys.toSet(), {for (final stage in o.stages) for (final g in stage.goals) g.id});
    final state = ScenarioStart.build(napoleonAusterlitz.resolve(const GameSetup()), worldSeed: 1).state;
    final tags = state.scenario!.objectives!.tags;
    expect(o.battle!.fleesBelow, [for (final g in o.battle!.army) ...tags[g]!].length ~/ 2);
    expect(tags[o.battle!.general], hasLength(1));
  });

  // One way of playing earns every bonus star of every mission.
  for (final m in missions) {
    test('${m.id}: every bonus star can be earned', () {
      final got = starsOf(m, napoleonSolutions[m.id]!(), (wait: 0, radius: 7, seed: 5));
      expect(got, {for (final s in m.objectives!.stars) s.id});
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  group('the bait of Austerlitz', () {
    GameState after({required int onTheRight}) {
      var state = ScenarioStart.build(napoleonAusterlitz.resolve(const GameSetup()), worldSeed: 1).state;
      final tags = state.scenario!.objectives!.tags;
      // The centre is over the stream, and [onTheRight] units stand on the right wing.
      final centre = tags['centre']!.toSet();
      final army = [for (final id in [...tags['wing']!, ...tags['army']!]) id];
      var back = 0, right = 0;
      state = state.copyWith(units: [
        for (final u in state.units)
          if (centre.contains(u.id))
            u.copyWith(position: Position(x: 2 + back % 12, y: 2 + back++ ~/ 12))
          else if (army.contains(u.id))
            u.copyWith(position: right < onTheRight ? Position(x: 18 + right % 8, y: 21 + right++ ~/ 8) : Position(x: 6 + back % 6, y: 18 + back++ % 6))
          else
            u,
      ]);
      final orchestrator = CentralPlayers();
      for (var i = 0; i < 2; i++) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
      }
      return state;
    }

    test('a weak right wing draws them down', () {
      expect(after(onTheRight: 8).scenario!.objectives!.fired, contains('down'));
    });

    test('a strong right wing draws nobody', () {
      expect(after(onTheRight: 16).scenario!.objectives!.fired, isNot(contains('down')));
    });
  });

  /// [state] after [rounds] rounds of the computer sides.
  GameState pass(GameState state, [int rounds = 1]) {
    final orchestrator = CentralPlayers();
    for (var i = 0; i < rounds; i++) {
      state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    }
    return state;
  }

  group('Borodino', () {
    test('a small redoubt taken and left empty gets fresh infantry, only once', () {
      var state = ScenarioStart.build(napoleonBorodino.resolve(const GameSetup()), worldSeed: 1).state;
      const redoubts = [Position(x: 24, y: 8), Position(x: 24, y: 17)];
      state = state.copyWith(
        buildings: [for (final b in state.buildings) if (!redoubts.contains(b.position)) b],
        units: [for (final u in state.units) if (u.position.x < 22 || u.position.x > 26) u],
      );
      state = pass(state);
      final fired = state.scenario!.objectives!.fired;
      expect(fired.where((id) => id.startsWith('fresh')), hasLength(1));
      expect(state.scenario!.objectives!.tags['fresh'], hasLength(8));
    });
  });

  group('the rider to Grouchy', () {
    int secondWave({required bool rider}) {
      var state = ScenarioStart.build(napoleonWaterloo.resolve(const GameSetup()), worldSeed: 1).state;
      final progress = state.scenario!.objectives!;
      var sent = !rider;
      state = state.copyWith(
        units: [
          for (final u in state.units)
            if (!sent && u.type == UnitType.rider && (sent = true)) u.copyWith(position: const Position(x: 44, y: 16)) else u,
        ],
        scenario: state.scenario!.withObjectives(progress.copyWith(stage: 'home', since: state.turn)),
      );
      state = pass(state, 6);
      return state.scenario!.objectives!.tags['blucher']!.length;
    }

    test('brings the second Prussian wave down to half', () {
      expect(secondWave(rider: false), 12);
      expect(secondWave(rider: true), 6);
    });
  });

  noRidePast(napoleonAusterlitz, 'allies.general', const {
    'straight ahead': [],
    'above': [Position(x: 24, y: 3), Position(x: 40, y: 3)],
    'below': [Position(x: 17, y: 24), Position(x: 40, y: 23)],
  });

  // Attacking and nothing else wins none of them, whether the army moves as one or every unit for itself, and whether
  // the commander stays at home, comes along among the men or keeps behind them.
  for (final m in missions) {
    for (final (name, stubborn) in [
      ('the whole army at the nearest enemy', blunt),
      ('every unit at its own nearest enemy', bluntEach),
      ('the whole army and the commander at the nearest enemy', withCommander(blunt)),
      ('every unit at its own nearest enemy, the commander with them', withCommander(bluntEach)),
      ('the whole army at the nearest enemy, the commander behind it', withCommanderBehind(blunt)),
      ('every unit at its own nearest enemy, the commander behind them', withCommanderBehind(bluntEach)),
    ]) {
      test('${m.id} is not won by sending $name', () {
        for (final seed in const [1, 5, 9]) {
          GameRng.seed(seed);
          final bot = Bot.of(m);
          expect(bot.play(stubborn, rounds: 90)?.won, isFalse, reason: 'seed $seed');
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }
  }

  // Nobody appears from nowhere: whoever comes later comes in at the edge of the map, on ground that carries him.
  for (final m in missions) {
    test('${m.id}: every arrival is at the edge of the map, on a free walkable tile', () {
      final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
      final height = (m.start as PlacedStart).rows.length, width = (m.start as PlacedStart).rows.first.length;
      for (final trigger in m.objectives!.allTriggers) {
        final spots = <Position>{};
        for (final spawn in trigger.then.whereType<Spawn>()) {
          expect(trigger.warning, greaterThanOrEqualTo(2), reason: '${trigger.id} is not announced');
          for (final (type, x, y) in spawn.units) {
            final at = Position(x: x, y: y), reason = '${trigger.id}: ${type.name} at $x,$y';
            expect(state.map.getTile(at).isWalkable, isTrue, reason: reason);
            expect(state.getBuildingAt(at), isNull, reason: reason);
            expect(spots.add(at), isTrue, reason: 'two units: $reason');
            expect(x <= 4 || y <= 4 || x >= width - 5 || y >= height - 5, isTrue, reason: 'inland: $reason');
          }
        }
      }
    });
  }

  test('Marengo: Desaix is in the fight before he falls', () {
    GameRng.seed(5);
    final bot = Bot.of(napoleonMarengo);
    final plan = napoleonSolutions[napoleonMarengo.id]!();
    bot.play(plan, rounds: 45);
    final progress = bot.state.scenario!.objectives!;
    final his = progress.tags['desaix']!.toSet();
    final standing = bot.state.units.where((u) => his.contains(u.id)).length;
    expect(standing, lessThan(his.length), reason: 'nobody ever reached him');
    if (progress.fired.contains('falls')) expect(standing, 0);
  });

  test('Marengo: Desaix does not fall before his men have met the enemy', () {
    var state = ScenarioStart.build(napoleonMarengo.resolve(const GameSetup()), worldSeed: 1).state;
    // The army has fallen back and then stands still: Desaix marches on the Austrians by himself.
    final army = state.scenario!.objectives!.tags['army']!.toSet();
    var back = 0;
    state = state.copyWith(units: [
      for (final u in state.units)
        army.contains(u.id) && back < 12 ? u.copyWith(position: Position(x: 10 + back % 6, y: 9 + back++ ~/ 6)) : u,
    ]);
    var arrived = 0;
    for (var round = 0; round < 40 && !state.isGameOver; round++) {
      state = pass(state);
      final progress = state.scenario!.objectives!;
      final his = progress.tags['desaix']?.toSet() ?? const <String>{};
      final standing = state.units.where((u) => his.contains(u.id)).length;
      if (arrived == 0) arrived = standing;
      if (progress.fired.contains('falls')) break;
      if (arrived > 0) expect(standing, greaterThanOrEqualTo(6), reason: 'half of them gone and he has not fallen');
    }
    expect(state.scenario!.objectives!.fired, contains('falls'));
  });

  test('Waterloo: an undefended Plancenoit falls to the Prussians', () {
    var state = ScenarioStart.build(napoleonWaterloo.resolve(const GameSetup()), worldSeed: 1).state;
    const town = Position(x: 14, y: 25);
    // Nobody is left near the town, and the battle has reached its second act.
    final progress = state.scenario!.objectives!;
    state = state.copyWith(
      units: [
        for (final u in state.units)
          if (u.ownerID != ScenarioStart.humanId || u.type == UnitType.commander || Bot.distance(u.position, town) > 10) u,
      ],
      scenario: state.scenario!.withObjectives(progress.copyWith(stage: 'centre', since: state.turn)),
    );
    for (var round = 0; round < 40 && !state.isGameOver; round++) {
      state = pass(state);
    }
    expect(state.scenario!.objectives!.verdict?.won, isFalse);
    expect(state.getBuildingAt(town)?.ownerID, isNot(ScenarioStart.humanId));
  });
}
