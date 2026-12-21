import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:game_core/src/agents/rule_based/fleet_module.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:test/test.dart';

/// The golden choices of Very easy and Easy (arsenal concept, 6.5, stage 0, PR 0.3d): **the only frozen record of
/// how these two levels choose what to train.**
///
/// A fixed set of states, none of them played: the owner of each has only legacy technologies and none of the five
/// legacy technologies that gain an unlock in a later stage (`anti_air`, `radar`, `siege_crews`, `heavy_ordnance`,
/// `armoured_warfare`). For each state and each of the two levels the test lets `FleetModule`, `AirModule` and the land
/// list (`TrainingModule`) work on it and records the `TrainUnit` commands they issue (type at building). These are
/// the choices at `ArsenalSkill.none`, which Very easy and Easy have.
///
/// The expected values are literals, recorded from the modules **before any change of the AI** (PR 0.3d). The test is
/// a function of a state, not of a played game, so no later stage can move it: at `none` the picker returns the
/// input order, the fleet and air lists are today's lists and the land list is sorted by `strengthOf`. It is never
/// regenerated; a red one means that a frozen rule moved and the pull request is wrong. The one permitted exception is
/// PR 16.3 (a legacy type that its successor hides leaves the list; the rows whose list held it are re-recorded there,
/// one row of the determinism table each).

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const enemy = 'player';

/// The five legacy technologies that gain an unlock in a later stage (6.3): no fixed owner knows one.
const laterUnlocks = {'anti_air', 'radar', 'siege_crews', 'heavy_ordnance', 'armoured_warfare'};

/// The first 31 unit types are the legacy ones (new types are appended to the enum).
final legacyTypes = UnitType.values.take(31).toSet();

const base = {'tools', 'sawmilling', 'milling', 'quarrying', 'granaries', 'writing', 'mathematics', 'medicine', 'bronze_weapons', 'archery'};
const seaTech = {'shipbuilding', 'navigation', 'naval_supremacy', 'steel_hulls', 'fishing'};
const airTech = {'flight', 'fighters', 'bombers', 'maritime_patrol', 'air_transport', 'paratroopers'};
const landTech = {'horseback_riding', 'mercenaries', 'siege_engineering', 'gunpowder', 'cavalry_tactics', 'artillery', 'combustion', 'engineering'};

/// Land for x <= 0, sea for x >= 1; every player keeps a city far away, so the game is not over.
GameState world({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Set<String> done = const {},
  int resources = 3000,
}) {
  final tiles = [
    for (var x = -20; x <= 14; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1, style: WorldStyle.classic).withTiles(tiles),
        units: units,
        buildings: [
          ...buildings,
          // The economy gate of the plan: a farm, a lumber camp and a mine.
          Building.create(BuildingType.farm, pos(-14, 6), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-14, 8), ownerID: me),
          Building.create(BuildingType.mine, pos(-14, 4), ownerID: me),
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
        research: {me: PlayerResearch(completed: done)},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, resources);
  }
  return s.updatePlayerResources(me, res);
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);
Building building(BuildingType t, int x, int y, [String owner = me]) => Building.create(t, pos(x, y), ownerID: owner);

List<Unit> soldiers(int n) => [for (var i = 0; i < n; i++) unit(UnitType.soldierTroop, -12 - i % 3, -4 + i ~/ 3)];

/// The fixed states, by name. The owner of each is 'ai_player'; its enemy is 'player'.
final Map<String, GameState Function()> states = {
  'harbour, no enemy ship': () => world(
        units: soldiers(16),
        buildings: [building(BuildingType.harbour, 0, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, ...seaTech},
      ),
  'harbour, enemy ships in sight': () => world(
        units: [...soldiers(16), unit(UnitType.warship, 3, 1, enemy), unit(UnitType.galleon, 4, -2, enemy)],
        buildings: [building(BuildingType.harbour, 0, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, ...seaTech},
      ),
  'harbour, warship only': () => world(
        units: soldiers(24),
        buildings: [building(BuildingType.harbour, 0, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, 'shipbuilding', 'navigation'},
      ),
  'harbour, poor': () => world(
        units: soldiers(16),
        buildings: [building(BuildingType.harbour, 0, 0)],
        done: {...base, ...seaTech},
        resources: 300,
      ),
  'airfield, no enemy aircraft': () => world(
        units: soldiers(16),
        buildings: [building(BuildingType.airfield, -10, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, ...airTech},
      ),
  'airfield, enemy aircraft': () => world(
        units: [...soldiers(16), unit(UnitType.fighter, -6, 2, enemy), unit(UnitType.bomber, -5, -2, enemy)],
        buildings: [building(BuildingType.airfield, -10, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, ...airTech},
      ),
  'airfield, enemy ships in sight': () => world(
        units: [...soldiers(16), unit(UnitType.warship, 2, 2, enemy)],
        buildings: [building(BuildingType.airfield, -10, 0), building(BuildingType.harbour, 0, 0)],
        done: {...base, ...airTech, ...seaTech},
      ),
  'airfield, enemy towers and a city': () => world(
        units: soldiers(16),
        buildings: [
          building(BuildingType.airfield, -10, 0),
          building(BuildingType.defensiveTower, -4, 0, enemy),
          building(BuildingType.cityCenter, -3, 4, enemy),
        ],
        done: {...base, ...airTech},
      ),
  'barracks, no cavalry in sight': () => world(
        units: [...soldiers(4), unit(UnitType.soldierTroop, -4, 0, enemy), unit(UnitType.archer, -4, 1, enemy)],
        buildings: [building(BuildingType.barracks, -8, 3)],
        done: {...base},
      ),
  'barracks, enemy cavalry': () => world(
        units: [...soldiers(4), unit(UnitType.rider, -4, 0, enemy), unit(UnitType.knight, -4, 1, enemy), unit(UnitType.dragoon, -3, 2, enemy)],
        buildings: [building(BuildingType.barracks, -8, 3)],
        done: {...base, ...landTech},
      ),
  'barracks, enemy tanks': () => world(
        units: [...soldiers(4), unit(UnitType.tank, -4, 0, enemy), unit(UnitType.tank, -4, 1, enemy)],
        buildings: [building(BuildingType.barracks, -8, 3)],
        done: {...base, ...landTech},
      ),
  'barracks, all land technologies, rich': () => world(
        units: soldiers(10),
        buildings: [building(BuildingType.barracks, -8, 3), building(BuildingType.barracks, -8, -3)],
        done: {...base, ...landTech},
        resources: 20000,
      ),
  'barracks, poor': () => world(
        units: soldiers(4),
        buildings: [building(BuildingType.barracks, -8, 3)],
        done: {...base, ...landTech},
        resources: 250,
      ),
  'fortress and barracks, enemy infantry and cannon': () => world(
        units: [...soldiers(6), unit(UnitType.musketeer, -4, 0, enemy), unit(UnitType.cannon, -5, 1, enemy)],
        buildings: [building(BuildingType.barracks, -8, 3), building(BuildingType.fortress, -8, -3)],
        done: {...base, ...landTech, 'fortification'},
      ),
  'harbour, airfield and barracks, a mixed enemy': () => world(
        units: [
          ...soldiers(16),
          unit(UnitType.warship, 3, 1, enemy),
          unit(UnitType.fighter, -6, 2, enemy),
          unit(UnitType.rider, -4, 0, enemy),
        ],
        buildings: [building(BuildingType.harbour, 0, 0), building(BuildingType.airfield, -10, 0), building(BuildingType.barracks, -8, 3)],
        done: {...base, ...seaTech, ...airTech, ...landTech},
      ),
};

/// A session that notes every accepted `TrainUnit`: type at building.
class Recording extends AgentSession {
  final List<String> trained = [];
  Recording(super.real, super.playerId);

  @override
  ActionResult issue(GameCommand command) {
    final result = super.issue(command);
    if (command is TrainUnit && result.ok) {
      final at = real.buildings.firstWhere((b) => b.id == command.buildingId).type.name;
      trained.add('${command.unitType.name}@$at');
    }
    return result;
  }
}

/// The golden choices: `state | level` to what the three modules train there, recorded from the unchanged modules
/// (PR 0.3d). `fleet` is `FleetModule.run`, `air` is `AirModule.train`, `land` is `TrainingModule.run`.
const Map<String, Map<String, List<String>>> golden = {
  'harbour, no enemy ship | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, no enemy ship | easy': {'fleet': ['galleon@harbour'], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, enemy ships in sight | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, enemy ships in sight | easy': {'fleet': ['galleon@harbour'], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, warship only | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, warship only | easy': {'fleet': ['warship@harbour'], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, poor | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter']},
  'harbour, poor | easy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter']},
  'airfield, no enemy aircraft | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, no enemy aircraft | easy': {'fleet': [], 'air': ['bomber@airfield', 'fighter@airfield', 'scoutPlane@airfield'], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy aircraft | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy aircraft | easy': {'fleet': [], 'air': ['fighter@airfield', 'bomber@airfield', 'scoutPlane@airfield'], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy ships in sight | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy ships in sight | easy': {'fleet': ['galleon@harbour'], 'air': ['bomber@airfield', 'patrolBomber@airfield', 'scoutPlane@airfield'], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy towers and a city | veryEasy': {'fleet': [], 'air': [], 'land': ['commander@cityCenter', 'farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter']},
  'airfield, enemy towers and a city | easy': {'fleet': [], 'air': ['bomber@airfield', 'fighter@airfield', 'scoutPlane@airfield'], 'land': ['commander@cityCenter', 'architect@cityCenter', 'farmer@cityCenter', 'farmer@cityCenter']},
  'barracks, no cavalry in sight | veryEasy': {'fleet': [], 'air': [], 'land': ['archer@barracks', 'archer@barracks', 'farmer@cityCenter', 'farmer@cityCenter']},
  'barracks, no cavalry in sight | easy': {'fleet': [], 'air': [], 'land': ['archer@barracks', 'archer@barracks', 'architect@cityCenter', 'farmer@cityCenter']},
  'barracks, enemy cavalry | veryEasy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'farmer@cityCenter']},
  'barracks, enemy cavalry | easy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'architect@cityCenter']},
  'barracks, enemy tanks | veryEasy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'farmer@cityCenter']},
  'barracks, enemy tanks | easy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'architect@cityCenter']},
  'barracks, all land technologies, rich | veryEasy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'farmer@cityCenter']},
  'barracks, all land technologies, rich | easy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'architect@cityCenter']},
  'barracks, poor | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'barracks, poor | easy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'fortress and barracks, enemy infantry and cannon | veryEasy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'farmer@cityCenter']},
  'fortress and barracks, enemy infantry and cannon | easy': {'fleet': [], 'air': [], 'land': ['cannon@barracks', 'musketeer@barracks', 'musketeer@barracks', 'architect@cityCenter']},
  'harbour, airfield and barracks, a mixed enemy | veryEasy': {'fleet': [], 'air': [], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
  'harbour, airfield and barracks, a mixed enemy | easy': {'fleet': ['galleon@harbour'], 'air': ['fighter@airfield', 'bomber@airfield', 'scoutPlane@airfield'], 'land': ['farmer@cityCenter', 'farmer@cityCenter', 'lumberjack@cityCenter', 'lumberjack@cityCenter']},
};

const levels = {'veryEasy': AiDifficulty.veryEasy, 'easy': AiDifficulty.easy};

/// What each of the three modules trains in [state] for [level].
Map<String, List<String>> choices(GameState state, AiDifficulty level) {
  GameRng.seed(1);
  final out = <String, List<String>>{};
  for (final module in const ['fleet', 'air', 'land']) {
    final session = Recording(state, me);
    final plan = AiPlan.decide(AiView(session.state, me), AiMemory(), level.profile);
    final mem = AiMemory();
    switch (module) {
      case 'fleet':
        FleetModule(session, plan, mem).run();
      case 'air':
        AirModule(session, plan, mem).train();
      case 'land':
        TrainingModule(session, plan, mem).run();
    }
    out[module] = session.trained;
  }
  return out;
}

void main() {
  test('the fixed states hold only legacy technologies and none that gains an unlock later (a test-setup check)', () {
    expect(states.length, greaterThanOrEqualTo(12));
    for (final entry in states.entries) {
      final done = entry.value().researchOf(me).completed;
      expect(done.intersection(laterUnlocks), isEmpty, reason: '${entry.key} knows a technology that gains an unlock later');
      for (final id in done) {
        final tech = TechTree.standard.technologies.firstWhere((t) => t.id == id, orElse: () => throw StateError('${entry.key}: unknown technology $id'));
        expect(tech.unlocksUnits.toSet().difference(legacyTypes), isEmpty, reason: '${entry.key}: $id unlocks a new type');
      }
    }
  });

  group('the golden choices of Very easy and Easy (ArsenalSkill.none)', () {
    for (final entry in states.entries) {
      for (final level in levels.entries) {
        test('${entry.key} | ${level.key}', () {
          expect(choices(entry.value(), level.value), golden['${entry.key} | ${level.key}'],
              reason: 'a frozen rule moved: the golden choices are never regenerated (section 6.5 of the arsenal concept)');
        });
      }
    }

    test('every fixed state has a golden row for both levels, and no row is left over', () {
      expect({for (final k in golden.keys) k}, {
        for (final name in states.keys)
          for (final level in levels.keys) '$name | $level',
      });
    });

    test('the rows are not all empty: the fleet, the air force and the land list each train something somewhere', () {
      for (final module in const ['fleet', 'air', 'land']) {
        expect(golden.values.any((row) => row[module]!.isNotEmpty), isTrue, reason: module);
      }
    });
  });
}
