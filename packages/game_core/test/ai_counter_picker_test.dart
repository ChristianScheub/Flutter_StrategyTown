import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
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
        map: TileMap.generated(seed: 1).withTiles(tiles),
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
/// A session that writes down what it trains, and where ([Trained.trained]).
PlayerSession recording(GameState real, String playerId) {
  final trained = <String>[];
  final session = PlayerSession(real, playerId, send: (session, command) {
    final result = PlayerSession.usualSend(session, command);
    if (command is TrainUnit && result.ok) {
      final at = session.real.buildings.firstWhere((b) => b.id == command.buildingId).type.name;
      trained.add('${command.unitType.name}@$at');
    }
    return result;
  });
  _trained[session] = trained;
  return session;
}

final _trained = Expando<List<String>>();

extension Trained on PlayerSession {
  List<String> get trained => _trained[this]!;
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
    final session = recording(state, me);
    final plan = AiPlan.decide(AiView(session.state, me), AiMemory(), level.profile);
    final mem = AiMemory();
    switch (module) {
      case 'fleet':
        FleetModule(TurnContext.forPlan(session, mem, plan)).run();
      case 'air':
        AirModule(TurnContext.forPlan(session, mem, plan)).train();
      case 'land':
        TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
    }
    out[module] = session.trained;
  }
  return out;
}

void main() {
  test('none preserves the land roster after researching legions and elephants', () {
    final s = world(
      units: [unit(UnitType.archer, -6, 0)],
      buildings: [building(BuildingType.barracks, -8, 3)],
      done: {...base, 'legions', 'war_elephants'},
    );
    final session = recording(s, me);
    final mem = AiMemory();
    final plan = AiPlan.decide(AiView(session.state, me), mem, AiDifficulty.easy.profile);
    TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
    expect(session.trained, isNotEmpty);
    expect(session.trained, isNot(contains('warElephant@barracks')));
    expect(session.trained, isNot(contains('legionary@barracks')));
  });

  test('only advanced armies recruit partisans for covert moves', () {
    final s = world(
      units: [unit(UnitType.archer, -6, 0), unit(UnitType.rider, -7, 0, 'player')],
      buildings: [building(BuildingType.barracks, -8, 3)],
      done: {...base, 'guerrilla_warfare'},
    );
    for (final skill in ArsenalSkill.values) {
      final session = recording(s, me);
      final mem = AiMemory();
      final plan = AiPlan.decide(AiView(session.state, me), mem, AiDifficulty.hard.profile.copyWith(arsenal: skill));
      TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
      expect(session.trained.contains('partisan@barracks'), skill.crossesCovertly, reason: '$skill: ${session.trained}');
    }
  });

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

  // The computer player trains a farmer only when there is a field for one; the rows were recorded before that rule, when
  // any grass would do, so the fixed states get fields next to the own city (empty ones, nothing to harvest).
  GameState withFields(GameState s) => s.copyWith(
      map: s.map.withTiles([
    for (final p in [pos(-16, 7), pos(-16, 8), pos(-15, 7), pos(-15, 8)])
      s.map.getTile(p).copyWith(resourceType: ResourceType.food),
  ]));

  group('the golden choices of Very easy and Easy (ArsenalSkill.none)', () {
    for (final entry in states.entries) {
      for (final level in levels.entries) {
        test('${entry.key} | ${level.key}', () {
          expect(choices(withFields(entry.value()), level.value), golden['${entry.key} | ${level.key}'],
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

  // ---- the picker (arsenal concept, stage 1, PR 1.4): cases added to the file of PR 0.3d; the golden rows above are never edited ----

  group('the CounterPicker', () {
    AiView viewOf({List<Unit> mine = const [], List<Unit> theirs = const []}) {
      final s = world(units: [...mine, ...theirs], buildings: [building(BuildingType.barracks, -8, 3)]);
      return AiView(s, me);
    }

    // A concrete price schedule for testing the general cost-weighted picker.
    final barracks = Barracks(id: 'b', position: pos(0, 0), level: 3, ownerID: me);
    double price(UnitType t) => barracks.canTrainUnit(t)
        ? barracks.getTrainingCost(t).values.fold(0, (a, b) => a + b).toDouble()
        : UnitSpecs.of(t).foodCost * 2.0;

    List<UnitType> rank(AiView v, ArsenalSkill skill, List<UnitType> candidates) =>
        CounterPicker.rank(v, AiDifficulty.easy.profile.copyWith(arsenal: skill), candidates, costOf: price);

    const land = [UnitType.soldierTroop, UnitType.archer, UnitType.musketeer, UnitType.pikeman, UnitType.dragoon, UnitType.antiTankGun, UnitType.tankDestroyer, UnitType.mobileFlak];
    List<Unit> foes(UnitType t, int n) => [for (var i = 0; i < n; i++) unit(t, -4 - i % 3, i ~/ 3, enemy)];

    test('ArsenalSkill.none returns the input order unchanged, whatever is in sight, and draws no id', () {
      final v = viewOf(theirs: foes(UnitType.rider, 6));
      final before = GameRng.idCalls;
      for (final candidates in [land, land.reversed.toList(), [UnitType.tank], const <UnitType>[]]) {
        expect(rank(v, ArsenalSkill.none, candidates), candidates);
      }
      expect(GameRng.idCalls, before);
      expect(identical(rank(v, ArsenalSkill.none, land), land), isFalse, reason: 'a new list: the caller may change it');
    });

    test('land recruitment preserves the strength order without a target or at none', () {
      const candidates = [UnitType.tankDestroyer, UnitType.soldierTroop];
      for (final skill in ArsenalSkill.values) {
        final v = viewOf(theirs: skill == ArsenalSkill.none ? foes(UnitType.rider, 3) : []);
        final before = GameRng.idCalls;
        final ranked = CounterPicker.rankLand(v, AiDifficulty.easy.profile.copyWith(arsenal: skill), candidates,
            strengthOf: (_) => fail('unexpected strength lookup'), costOf: (_) => fail('unexpected price lookup'));
        expect(ranked, candidates);
        expect(identical(ranked, candidates), isFalse);
        expect(GameRng.idCalls, before);
      }
    });

    test('a covered cavalry threat no longer fills every slot with cheap pikemen', () {
      final own = [unit(UnitType.pikeman, -10, 0)];
      List<UnitType> picks(int riders) => CounterPicker.rankLand(
        viewOf(mine: own, theirs: foes(UnitType.rider, riders)), AiDifficulty.hardRules.profile,
        [UnitType.tank, UnitType.pikeman], strengthOf: (t) => t == UnitType.tank ? 50 : 10,
        costOf: (t) => t == UnitType.tank ? 500 : 20);
      expect(picks(1).first, UnitType.tank);
      expect(picks(2).first, UnitType.pikeman);
    });

    test('land slots still counter visible cavalry, armour and aircraft at equal strength', () {
      for (final (enemy, answer) in [
        (UnitType.rider, UnitType.pikeman),
        (UnitType.tank, UnitType.tankDestroyer),
        (UnitType.bomber, UnitType.mobileFlak),
      ]) {
        final v = viewOf(theirs: foes(enemy, 3));
        final candidates = [UnitType.soldierTroop, answer];
        for (final skill in [ArsenalSkill.basic, ArsenalSkill.advanced]) {
          final before = GameRng.idCalls;
          final ranked = CounterPicker.rankLand(v, AiDifficulty.easy.profile.copyWith(arsenal: skill), candidates,
              strengthOf: (_) => 10, costOf: (_) => 100);
          expect(ranked.first, answer, reason: '${skill.name} vs ${enemy.name}');
          expect(GameRng.idCalls, before);
        }
      }
    });

    test('against cavalry the pikeman comes first, at Medium and at Hard (x1.6 against it, the cavalry x0.6 against the pikeman)', () {
      final v = viewOf(theirs: [...foes(UnitType.rider, 3), ...foes(UnitType.knight, 2), ...foes(UnitType.dragoon, 2)]);
      expect(rank(v, ArsenalSkill.basic, land).first, UnitType.pikeman);
      expect(rank(v, ArsenalSkill.advanced, land).first, UnitType.pikeman);
    });

    test('against armour the anti-armour units come first, the tank destroyer before the gun that dies to a tank', () {
      final v = viewOf(theirs: foes(UnitType.tank, 4));
      final ranked = rank(v, ArsenalSkill.advanced, land);
      expect(ranked.take(2), unorderedEquals([UnitType.tankDestroyer, UnitType.antiTankGun]));
      expect(ranked.first, UnitType.tankDestroyer);
      expect(ranked.indexOf(UnitType.soldierTroop), lessThan(ranked.indexOf(UnitType.musketeer)), reason: 'the footman hits armour at x0.8, a ranged unit at x0.6 (the table)');
    });

    test('against aircraft the mobile flak comes first, because nothing else on the list can hit them', () {
      final v = viewOf(theirs: [...foes(UnitType.fighter, 2), ...foes(UnitType.bomber, 2)]);
      expect(rank(v, ArsenalSkill.basic, land).first, UnitType.mobileFlak);
      expect(rank(v, ArsenalSkill.advanced, land).first, UnitType.mobileFlak);
    });

    test('with no enemy in sight the score is strength over cost, the same for every weight (diversity apart)', () {
      final v = viewOf();
      expect(rank(v, ArsenalSkill.basic, land), rank(v, ArsenalSkill.advanced, land));
      final byStrengthOverCost = [...land]..sort((a, b) {
          double q(UnitType t) => UnitFacts.strengthOf(t) / price(t);
          return q(b).compareTo(q(a));
        });
      expect(rank(v, ArsenalSkill.advanced, land), byStrengthOverCost);
    });

    test('a weight of 0.5 moves the order less than 1.0: the score of the pikeman against cavalry grows with the weight', () {
      final enemyMix = {UnitType.rider: 3, UnitType.knight: 2};
      double score(double w) => CounterPicker.score(UnitType.pikeman, enemy: enemyMix, ownShare: 0, weight: w, strength: 27, cost: 140);
      expect(score(0), 27 / 140);
      expect(score(0.5), greaterThan(score(0)));
      expect(score(1.0), greaterThan(score(0.5)));
    });

    test('the diversity keeps the AI from one role only: a candidate of the role it has most of scores lower', () {
      final base = CounterPicker.score(UnitType.musketeer, enemy: const {}, ownShare: 0, weight: 1, strength: 37, cost: 170);
      final crowded = CounterPicker.score(UnitType.musketeer, enemy: const {}, ownShare: 1, weight: 1, strength: 37, cost: 170);
      expect(crowded, closeTo(base / 1.5, 1e-12));
      // The own army counts: an army of musketeers lowers the next musketeer against the same enemy.
      final theirs = foes(UnitType.soldierTroop, 3);
      final plain = viewOf(theirs: theirs);
      final ranged = viewOf(mine: [for (var i = 0; i < 6; i++) unit(UnitType.musketeer, -12, i)], theirs: theirs);
      final pa = rank(plain, ArsenalSkill.advanced, [UnitType.musketeer, UnitType.mercenary]);
      final pb = rank(ranged, ArsenalSkill.advanced, [UnitType.musketeer, UnitType.mercenary]);
      expect(pb.first, UnitType.mercenary);
      expect(pa.length, pb.length);
    });

    test('the exposure is floored: nothing of the enemy can hit an aircraft of mine, and the score stays finite', () {
      final s = CounterPicker.score(UnitType.fighter, enemy: {UnitType.soldierTroop: 4}, ownShare: 0, weight: 1, strength: 30, cost: 380);
      expect(s.isFinite, isTrue);
      // offence of an aircraft against infantry is 1.0 (the fighter row has no entry), its exposure 0, so the floor 0.1 is the divisor.
      expect(s, closeTo(30 * 1.0 / 0.1 / 380, 1e-9));
    });

    test('equal scores keep the input order, and the answer is the same for the same state', () {
      final v = viewOf();
      final twice = [UnitType.soldierTroop, UnitType.soldierTroop, UnitType.soldierTroop];
      expect(rank(v, ArsenalSkill.advanced, twice), twice);
      expect(rank(v, ArsenalSkill.advanced, land), rank(v, ArsenalSkill.advanced, land));
    });

    test('UnitFacts draws one id whether the strength is known or not, so the ids that follow do not depend on the cache', () {
      final first = GameRng.idCalls;
      UnitFacts.strengthOf(UnitType.pikeman);
      UnitFacts.strengthOf(UnitType.pikeman);
      UnitFacts.strengthOf(UnitType.pikeman);
      expect(GameRng.idCalls - first, 3);
    });
  });

  group('CounterPicker.matchupPower and roleCount', () {
    test('a weight of 0 is the plain sum of powerOf, so a level without the dial compares as before', () {
      final s = world(units: [unit(UnitType.pikeman, -12, 0), unit(UnitType.pikeman, -12, 1), unit(UnitType.rider, -4, 0, enemy)]);
      final v = AiView(s, me);
      final mine = v.myUnits.where((u) => u.type == UnitType.pikeman).toList();
      final theirs = v.enemyUnits;
      final plain = mine.fold(0.0, (a, u) => a + AiView.powerOf(s, u));
      expect(CounterPicker.matchupPower(v, mine, theirs, weight: 0), plain);
      expect(CounterPicker.matchupPower(v, mine, const [], weight: 1.0), plain, reason: 'no enemy: nothing to weigh');
    });

    test('a weight of 1 multiplies each unit by its matchup against the mix: pikemen against cavalry count x1.6, against infantry x1.0', () {
      final s = world(units: [unit(UnitType.pikeman, -12, 0), unit(UnitType.rider, -4, 0, enemy), unit(UnitType.soldierTroop, -4, 1, enemy)]);
      final v = AiView(s, me);
      final mine = v.myUnits.where((u) => u.type == UnitType.pikeman).toList();
      final power = AiView.powerOf(s, mine.single);
      expect(CounterPicker.matchupPower(v, mine, [unit(UnitType.rider, -4, 0, enemy)], weight: 1.0), closeTo(power * 1.6, 1e-9));
      expect(CounterPicker.matchupPower(v, mine, [unit(UnitType.soldierTroop, -4, 0, enemy)], weight: 1.0), closeTo(power, 1e-9));
      expect(CounterPicker.matchupPower(v, mine, [unit(UnitType.rider, -4, 0, enemy), unit(UnitType.soldierTroop, -4, 1, enemy)], weight: 1.0), closeTo(power * 1.3, 1e-9));
      expect(CounterPicker.matchupPower(v, mine, [unit(UnitType.rider, -4, 0, enemy)], weight: 0.5), closeTo(power * 1.3, 1e-9));
    });

    test('roleCount counts the own fighting units of a role, whatever their type', () {
      final s = world(units: [
        unit(UnitType.soldierTroop, -12, 0), unit(UnitType.mercenary, -12, 1), unit(UnitType.pikeman, -12, 2), unit(UnitType.fighter, -10, 0),
        unit(UnitType.patrolBomber, -10, 1), unit(UnitType.bomber, -10, 2), unit(UnitType.fighter, -4, 0, enemy), unit(UnitType.settler, -13, 0),
      ]);
      final v = AiView(s, me);
      expect(v.roleCount(CombatRole.footman), 2);
      expect(v.roleCount(CombatRole.pikeman), 1);
      expect(v.roleCount(CombatRole.fighter), 1, reason: 'the enemy fighter is not mine');
      expect(v.roleCount(CombatRole.bomber), 2, reason: 'the bomber and the patrol bomber');
      expect(v.roleCount(CombatRole.none), 0, reason: 'a settler is no fighting unit');
    });
  });

  test('a player that plays to win and is rich takes the strongest units, not the cheapest for their strength', () {
    GameState at(int resources) => world(
          units: [unit(UnitType.knight, -2, 0, enemy), ...soldiers(4)],
          done: {...base, ...landTech},
          resources: resources,
        );
    const candidates = [UnitType.tank, UnitType.pikeman];
    List<UnitType> picked(AiDifficulty level, int resources) => CounterPicker.rank(
          AiView(at(resources), me),
          level.profile,
          candidates,
          strengthOf: (t) => t == UnitType.tank ? 100 : 30,
          costOf: (t) => t == UnitType.tank ? 200 : 40,
        );
    expect(picked(AiDifficulty.hardRules, 500).first, UnitType.pikeman, reason: 'a full store buys by price');
    expect(picked(AiDifficulty.hardRules, 100000).first, UnitType.tank, reason: 'far more than it can spend');
    expect(picked(AiDifficulty.medium, 100000).first, UnitType.pikeman, reason: 'Medium does not play to win');
  });

}
