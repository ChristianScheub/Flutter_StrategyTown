import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'support/solutions_caesar.dart';
import 'package:game_ai/internals.dart';

/// Everybody who fights, the commander left at home.
List<String> _soldiers(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u.id];

/// Ways to the relief's general (west of its army): straight at him, or round it to the north or the south.
const _toTheGeneral = <String, List<(int, int)>>{
  'straight': [],
  'round the north': [(8, 9), (3, 9)],
  'round the south': [(8, 20), (3, 20)],
  'far round the north': [(8, 5), (2, 5), (2, 10)],
  'far round the south': [(8, 24), (2, 24), (2, 19)],
};

/// Sends [ids] along [route] and on to the general, striking on the way; [reached] keeps how far each got.
void _hunt(Bot bot, Iterable<String> ids, List<(int, int)> route, Map<String, int> reached) {
  final tag = bot.state.scenario!.objectives!.tags['relief.general']!;
  final general = bot.state.units.where((u) => tag.contains(u.id)).firstOrNull?.position;
  if (general == null) return;
  bot.strike();
  for (final id in ids) {
    final unit = bot.unit(id);
    if (unit == null) continue;
    var i = reached[id] ?? 0;
    while (i < route.length && Bot.distance(unit.position, Position(x: route[i].$1, y: route[i].$2)) <= 2) {
      i++;
    }
    reached[id] = i;
    bot.march(id, i < route.length ? Position(x: route[i].$1, y: route[i].$2) : general);
  }
  bot.strike();
}

GameState startOf(Scenario m) => ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;

void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  // The age every chapter is set in. A new chapter must be entered here.
  const ages = {'foundations': 1, 'alexander': 1, 'caesar': 1, 'hannibal': 1, 'genghis': 2, 'frederick': 3,
    'napoleon': 3, 'ww1': 4, 'ww2': 5, 'modern': 6};

  test('every mission starts for all its sides in the era of its chapter', () {
    for (final chapter in Campaign.chapters) {
      expect(ages, contains(chapter.id));
      for (final m in chapter.missions) {
        final state = startOf(m);
        for (final id in {ScenarioStart.humanId, ...state.scenario!.factionOf.keys}) {
          // (the research of the side, and the era it shows)
          expect(EraRules.eraOf(state, id), ages[chapter.id], reason: '${m.id} $id');
        }
      }
    }
  });

  // The screens of the campaign take the first and the last mission of a chapter.
  test('no chapter is empty', () {
    for (final c in Campaign.chapters) {
      expect(c.missions, isNotEmpty, reason: c.id);
    }
  });

  test('no computer side that follows a script runs out of food before the round limit', () {
    for (final m in Campaign.missions) {
      // (a directed side with an economy feeds itself)
      for (final side in (m.start as PlacedStart).sides.where((s) => s.role != null && !(s.brief?.economy ?? false))) {
        final eaten = side.pieces.fold(0, (a, p) => a + (p.unit == null ? 0 : UnitSpecs.of(p.unit!).upkeep));
        final food = side.stock?[ResourceType.food] ?? 0;
        expect(food, greaterThanOrEqualTo(eaten * (m.objectives!.roundLimit ?? 80)), reason: '${m.id} ${side.seat.name}');
      }
    }
  });

  test('every farm a mission starts with stands on farmland', () {
    for (final m in Campaign.missions) {
      final state = startOf(m);
      for (final b in state.buildings.whereType<Farm>()) {
        expect(state.map.getTile(b.position).isFarmland, isTrue, reason: '${m.id} at ${b.position.x},${b.position.y}');
      }
    }
  });

  // A farm is built on wheat only: every mission offers the player a field for one, free, not on a city's tiles or
  // foreign land, near a city or settler of the player and walkable from it. "The Right Weapon" and the battles
  // without a city or settler have no economy.
  test('every mission with an economy offers the player a field for a farm', () {
    for (final m in Campaign.missions) {
      final state = startOf(m);
      final me = ScenarioStart.humanId;
      final homes = [
        for (final b in state.buildings)
          if (b.ownerID == me && b is CityCenter) b.position,
        for (final u in state.units)
          if (u.ownerID == me && u.type == UnitType.settler) u.position,
      ];
      if (homes.isEmpty) {
        expect(const ['foundations_04', 'caesar_02', 'caesar_06', 'caesar_07', 'caesar_09', 'alexander_02', 'alexander_03', 'alexander_05',
          'alexander_06', 'alexander_07', 'hannibal_03', 'hannibal_04', 'hannibal_05',
          'hannibal_06', 'hannibal_08', 'hannibal_09', 'genghis_01', 'genghis_02', 'genghis_04', 'genghis_05', 'genghis_07',
          'genghis_08', 'genghis_09', 'frederick_01', 'frederick_03', 'frederick_04',
          'frederick_06', 'frederick_07', 'frederick_08', 'frederick_09',
          'napoleon_01', 'napoleon_02', 'napoleon_03', 'napoleon_05', 'napoleon_06', 'napoleon_07', 'napoleon_08',
          'foch_01', 'foch_03', 'foch_04', 'foch_05', 'foch_06', 'foch_08', 'foch_09', 'ike_01', 'ike_03', 'ike_04', 'ike_05', 'ike_06', 'ike_08', 'ike_09', 'varga_01b', 'varga_02', 'varga_04', 'varga_05', 'varga_06', 'varga_07', 'varga_08'], contains(m.id));
        continue;
      }
      final farmer = UnitFactory.createUnit(UnitType.farmer, homes.first, ownerID: me);
      final reach = PathFinder.reachableSteps(state, farmer, 15);
      final rows = (m.start as PlacedStart).rows;
      final fields = [
        for (var y = 0; y < rows.length; y++)
          for (var x = 0; x < rows[y].length; x++)
            if (state.map.getTile(Position(x: x, y: y)).canBuildFarm() &&
                BuildRules.zoneError(state, me, BuildingType.farm, Position(x: x, y: y)) == null &&
                homes.any((h) => h.manhattanDistance(Position(x: x, y: y)) <= 9) &&
                reach.containsKey(Position(x: x, y: y)))
              Position(x: x, y: y),
      ];
      expect(fields, isNotEmpty, reason: m.id);
    }
  });

  for (final m in Campaign.missions) {
    test('${m.id} starts, plays on while the player waits, and survives saving', () {
      var state = startOf(m);
      expect(state.isGameOver, isFalse);
      final orchestrator = CentralPlayers();
      final errors = CentralPlayers.agentErrors;
      final limit = (m.objectives!.roundLimit ?? 40) + 5;
      while (!state.isGameOver && state.turn < limit) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
        if (state.turn == 4) state = GameState.fromJson(state.toJson());
      }
      expect(CentralPlayers.agentErrors, errors);
      final verdict = state.scenario!.objectives!.verdict;
      print('${m.id}: waiting ends ${verdict == null ? 'open' : verdict.won ? 'WON' : 'lost'} in round ${verdict?.round}');
      expect(verdict?.won ?? false, isFalse, reason: 'doing nothing must not win');
    });
  }

  group('Alesia', () {
    const gaps = [Position(x: 29, y: 11), Position(x: 29, y: 18)];

    GameState closed() {
      final state = startOf(Campaign.byId('caesar_05')!);
      return state.copyWith(buildings: [
        ...state.buildings,
        for (final gap in gaps) Building.create(BuildingType.wall, gap, ownerID: ScenarioStart.humanId),
      ]);
    }

    String sideOf(GameState state, String owner) => state.scenario!.factionOf[owner]!;

    test('is not won by closing the ring and then sitting still', () {
      var state = closed();
      final orchestrator = CentralPlayers();
      while (!state.isGameOver && state.turn < 95) {
        state = TurnService.finishRound(orchestrator.runAiPlayers(state));
      }
      expect(state.scenario!.objectives!.verdict?.won ?? false, isFalse);
    });

    // The great battle asks for something: what a careless player does loses it.
    for (final (what, policy) in <(String, void Function(Bot))>[
      ('closing the ring and only training and shooting', (bot) {
        bot.train(UnitType.legionary);
        bot.strike();
      }),
      ('leaving the gaps open and waiting inside', (bot) => bot.strike()),
      ('marching everybody against the town', (bot) => go(bot, at(36, 14), _soldiers(bot))),
      ('leaving the outer ring to hunt the relief army', (bot) => go(bot, at(4, 14), _soldiers(bot))),
    ]) {
      test('is lost by $what', () {
        final bot = Bot('caesar_05');
        if (!what.startsWith('leaving the gaps')) {
          bot.state = bot.state.copyWith(buildings: [
            ...bot.state.buildings,
            for (final gap in gaps) Building.create(BuildingType.wall, gap, ownerID: ScenarioStart.humanId),
          ]);
        }
        expect(bot.play(policy, rounds: 90)?.won, isFalse);
      });
    }

    test('is won by the test player only with losses, after both rings have been attacked', () {
      final bot = Bot('caesar_05');
      final start = bot.mine().length;
      final hit = <String>{};
      expect(
          bot.play((b) {
            for (final w in b.built(BuildingType.wall)) {
              if (w.currentHealth < w.maxHealth) hit.add(w.position.x < 25 ? 'outer' : 'inner');
            }
            alesiaPolicy(b);
          }, rounds: 90)?.won,
          isTrue);
      expect(hit, {'outer', 'inner'});
      // At least a quarter of the army as it stood at the start does not come home.
      final lost = bot.state.scenario!.objectives!.lost[bot.me]!;
      final fallen = [for (final t in UnitType.values) lost[t.name] ?? 0].fold(0, (a, b) => a + b);
      expect(fallen * 4, greaterThanOrEqualTo(start));
    });

    // The general stays behind his army with his guard: no ride round it reaches him, whenever it sets out.
    for (final closing in [true, false]) {
      for (final after in [0, 3, 6, 9]) {
        for (final MapEntry(key: way, value: route) in _toTheGeneral.entries) {
          test('keeps its general from riders leaving after round $after, $way, the ring ${closing ? 'closed' : 'left open'}', () {
            final bot = Bot('caesar_05');
            if (closing) bot.state = closed();
            final reached = <String, int>{};
            bot.play((b) {
              if (b.state.turn > after) _hunt(b, [for (final u in b.mine(UnitType.rider)) u.id], route, reached);
            }, rounds: 28);
            expect(bot.state.scenario!.objectives!.fired, isNot(contains('break')));
          });
        }
      }
    }

    // Everybody who stands outside the town sent at the general as soon as the ring is closed: it costs the game.
    for (final MapEntry(key: way, value: route) in _toTheGeneral.entries) {
      test('is lost by sending the whole field army at the general, $way', () {
        final bot = Bot('caesar_05')..state = closed();
        final reached = <String, int>{};
        final verdict = bot.play((b) {
          b.train(UnitType.legionary);
          _hunt(b, [for (final id in _soldiers(b)) if ((b.unit(id)?.position.x ?? 99) < 22) id], route, reached);
        }, rounds: 90);
        expect(verdict?.won, isFalse);
      });
    }

    test('flees once half of its fighters are gone', () {
      final state = startOf(Campaign.byId('caesar_05')!);
      final battle = Campaign.byId('caesar_05')!.objectives!.battle!;
      final tags = state.scenario!.objectives!.tags;
      expect([for (final g in battle.army) ...tags[g]!].length, battle.fleesBelow! * 2);
    });

    test('is won with all three stars by the bold test player', () {
      final verdict = Bot('caesar_05').play(alesiaBoldPolicy, rounds: 90);
      expect((verdict?.won, verdict?.stars), (true, 3));
    });

    test('ends with a last sally of Vercingetorix, the German riders in his back', () {
      final bot = Bot('caesar_05');
      final germans = <String>{
        for (final u in bot.state.units)
          if (sideOf(bot.state, u.ownerID) == 'germans') u.id,
      };
      var out = false, rode = false;
      final verdict = bot.play((b) {
        final progress = b.state.scenario!.objectives!;
        if (progress.fired.contains('lastSally')) {
          out = true;
          rode = rode || b.state.units.any((u) => germans.contains(u.id) && u.position.x >= 28);
        }
        // The bold player: the German riders only live to follow if the relief is met early.
        alesiaBoldPolicy(b);
      }, rounds: 90);
      expect(verdict?.won, isTrue);
      expect(out, isTrue);
      expect(rode, isTrue);
    });

    // In the last act too a careless player loses.
    for (final (what, policy) in <(String, void Function(Bot))>[
      ('waiting and shooting', (bot) => bot.strike()),
      ('marching away to the west', (bot) => go(bot, at(4, 14), _soldiers(bot))),
    ]) {
      test('is lost in the last act by $what', () {
        final bot = Bot('caesar_05');
        final verdict = bot.play((b) {
          if (b.state.scenario!.objectives!.stage != 'town') return alesiaPolicy(b);
          policy(b);
        }, rounds: 90);
        expect(bot.state.scenario!.objectives!.fired, contains('lastSally'));
        expect(verdict?.won, isFalse);
      });
    }

    test('lets nobody out of the town once the inner ring is closed', () {
      var state = closed();
      final sally = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 33, y: 14),
          ownerID: state.units.firstWhere((u) => sideOf(state, u.ownerID) == 'alesia').ownerID);
      state = state.copyWith(units: [...state.units, sally]);
      expect(PathFinder.path(state, sally, const Position(x: 22, y: 14)), isNull);
    });

    test('has one war for every hostile pair, and none between allies', () {
      final state = startOf(Campaign.byId('caesar_05')!);
      final owners = state.scenario!.factionOf;
      final wars = {
        for (final a in owners.keys)
          for (final b in owners.keys)
            if (a.compareTo(b) < 0 && DiplomacyRules.atWar(state, a, b)) ({owners[a]!, owners[b]!}.toList()..sort()).join('-'),
      };
      expect(wars, {'alesia-you', 'relief-you', 'alesia-germans', 'germans-relief'});
    });

    test('breaks the relief army when its general is beaten in the first act, and can still be won', () {
      final bot = Bot('caesar_05');
      final general = bot.state.scenario!.objectives!.tags['relief.general']!.single;
      // The general comes within reach of a legion, badly hurt.
      bot.state = bot.state.copyWith(units: [
        for (final u in bot.state.units)
          u.id == general
              ? u.copyWith(position: const Position(x: 13, y: 10), combatCapability: u.combatCapability!.copyWith(currentHealth: 1))
              : u,
      ]);
      final legion = bot.mine(UnitType.legionary).firstWhere((u) => u.position == const Position(x: 12, y: 10));
      expect(bot.run(Attack(bot.me, legion.id, const Position(x: 13, y: 10))), isTrue);
      final progress = bot.state.scenario!.objectives!;
      expect(progress.fired, contains('break'));
      expect(progress.stage, 'ring');
      expect(bot.state.units.where((u) => sideOf(bot.state, u.ownerID) == 'relief'), isEmpty);
      expect(bot.play(alesiaPolicy, rounds: 90)?.won, isTrue);
    });

    test('plays on to a win after saving and loading in the middle of the battle', () {
      final bot = Bot('caesar_05');
      bot.play(alesiaPolicy, rounds: 7);
      expect(bot.state.scenario!.objectives!.stage, 'relief');
      final saved = bot.state.toJson();
      bot.state = GameState.fromJson(saved);
      expect(bot.state.toJson(), saved);
      expect(bot.play(alesiaPolicy, rounds: 90)?.won, isTrue);
    });
  });

  test('a Caesar battle with a city lets the player recruit more men', () {
    final state = startOf(Campaign.byId('caesar_01')!);
    final city = state.buildings
        .firstWhere((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter);
    final result = executeCommand(state, TrainUnit(ScenarioStart.humanId, city.id, UnitType.farmer));
    expect(result.ok, isTrue, reason: '${result.error}');
  });

  for (final m in Campaign.missions.where((m) => m.objectives!.defeat.isNotEmpty)) {
    test('${m.id} is lost when everything of the player is gone', () {
      var state = startOf(m);
      final me = ScenarioStart.humanId;
      state = state.copyWith(
        buildings: [for (final b in state.buildings) if (b.ownerID != me) b],
        units: [for (final u in state.units) if (u.ownerID != me) u],
      );
      for (var i = 0; i < 12 && !state.isGameOver; i++) {
        state = TurnService.finishRound(state);
      }
      expect(state.scenario!.objectives!.verdict?.won, isFalse);
    });
  }
}
