// The situations of the parity test (concept `docs/concept/central_ai`, section 17 and 21.5): each is set up once with
// a free computer side and once with a directed side without orders and without a quiet start, and the computer player
// must then give the same commands in both. The test itself comes with the executor of the orders; it moves to
// `packages/game_ai/test/orders/` together with this file.
import 'package:game_core/game_core.dart';

const _land = [
  '............',
  '............',
  '............',
  '............',
  '............',
  '............',
  '............',
];

/// Land in the west, open water from x = 4 on.
const _sea = [
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
  '....~~~~~~~~',
];

const _map = 'parity_land', _water = 'parity_sea';

/// The side under test.
const me = 'me';

final class ParityScene {
  const ParityScene(this.name,
      {required this.expected,
      required this.mine,
      required this.foe,
      this.water = false,
      this.third = const [],
      this.allied = false,
      this.prepare});

  final String name;

  /// What a player would expect of [mine]; the parity test itself only compares the two sides.
  final String expected;
  final List<Piece> mine, foe;
  final bool water;

  /// A third side that only stands there, allied with [mine] or at peace with it.
  final List<Piece> third;
  final bool allied;

  /// What the pieces cannot say: wounds, passengers, sea mines.
  final GameState Function(GameState state)? prepare;

  /// The first state: [me] is directed by a mission without orders and quiet start, or a free computer side. Both have
  /// the level [level] (without a head start, which only one of them would get), and there is no fog.
  GameState start({required bool directed, String level = 'hardRules'}) {
    final brief = directed ? const SideBrief(quietRounds: 0) : null;
    final mission = Objectives(
      stages: const [
        Stage('one', [Goal('never', RoundReached(999))])
      ],
      briefs: {if (brief != null) me: brief},
    );
    final id = 'test.parity.$name.${directed ? 'directed' : 'free'}';
    ObjectiveLibrary.register(id, mission);
    Maps.register(_map, SketchWorld(_land));
    Maps.register(_water, SketchWorld(_sea));
    final state = ScenarioStart.build(
            Scenario(
              id: id,
              title: name,
              objectives: mission,
              wars: const [War(['foe', me])],
              alliances: [if (allied) const Alliance([me, 'third'])],
              start: PlacedStart(mapId: water ? _water : _map, rows: water ? _sea : _land, sides: [
                Side(const Seat.human('Foe', id: 'foe'), foe, stock: const {ResourceType.food: 500}),
                Side(Seat.ai('Me', id: me, level: level), mine,
                    role: directed ? SeatRole.directed : null, brief: brief, stock: const {ResourceType.food: 500}),
                if (third.isNotEmpty)
                  Side(const Seat.ai('Third', id: 'third'), third,
                      role: SeatRole.guard, stock: const {ResourceType.food: 500}),
              ]),
            ).resolve(const GameSetup()),
            worldSeed: 1)
        .state;
    return prepare?.call(state) ?? state;
  }
}

/// [state] with the unit at [x], [y] at half its health.
GameState _wounded(GameState state, int x, int y) => state.copyWith(units: [
      for (final u in state.units)
        u.position == Position(x: x, y: y)
            ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.maxHealth ~/ 2))
            : u,
    ]);

/// [state] with the unit at [from] aboard the boat at [boat].
GameState _aboard(GameState state, Position from, Position boat) {
  final passenger = state.units.firstWhere((u) => u.position == from);
  final ship = state.units.firstWhere((u) => u.position == boat);
  return state.copyWith(
    units: [for (final u in state.units) u.id == passenger.id ? u.copyWith(position: boat) : u],
    cargo: {
      ...state.cargo,
      ship.id: [passenger.id]
    },
  );
}

/// The player id of the side [faction] in [state].
String playerIn(GameState state, String faction) =>
    state.scenario!.factionOf.entries.firstWhere((e) => e.value == faction).key;

const _soldier = UnitType.soldierTroop;

final List<ParityScene> parityScenes = [
  const ParityScene('enemy_beside', expected: 'strikes it',
      mine: [Piece.unit(_soldier, 5, 3)], foe: [Piece.unit(_soldier, 6, 3)]),
  const ParityScene('one_tile_out_of_reach', expected: 'steps up and strikes it',
      mine: [Piece.unit(_soldier, 5, 3)], foe: [Piece.unit(_soldier, 7, 3)]),
  const ParityScene('walking_past', expected: 'goes after it and strikes it',
      mine: [Piece.unit(_soldier, 5, 3)], foe: [Piece.unit(_soldier, 7, 5)]),
  ParityScene('weak_and_strong', expected: 'strikes the wounded archer, not the knight',
      mine: const [Piece.unit(_soldier, 5, 3)],
      foe: const [Piece.unit(UnitType.archer, 6, 3), Piece.unit(UnitType.knight, 4, 3)],
      prepare: (s) => _wounded(s, 6, 3)),
  const ParityScene('tower_ahead', expected: 'as the level judges a tower it cannot bring down',
      mine: [Piece.unit(_soldier, 4, 3)],
      foe: [Piece.building(BuildingType.defensiveTower, 7, 3), Piece.unit(_soldier, 8, 3)]),
  const ParityScene('wall_between', expected: 'breaks the wall or goes round it',
      mine: [Piece.unit(_soldier, 5, 3)],
      foe: [
        Piece.building(BuildingType.wall, 6, 1),
        Piece.building(BuildingType.wall, 6, 2),
        Piece.building(BuildingType.wall, 6, 3),
        Piece.building(BuildingType.wall, 6, 4),
        Piece.building(BuildingType.wall, 6, 5),
        Piece.unit(_soldier, 7, 3),
      ]),
  ParityScene('wounded', expected: 'without a city it stays and fights',
      mine: const [Piece.unit(_soldier, 5, 3)],
      foe: const [Piece.unit(_soldier, 6, 3)],
      prepare: (s) => _wounded(s, 5, 3)),
  const ParityScene('outnumbered', expected: 'as the level judges the odds',
      mine: [Piece.unit(_soldier, 5, 3)],
      foe: [
        Piece.unit(_soldier, 7, 2),
        Piece.unit(_soldier, 7, 3),
        Piece.unit(_soldier, 7, 4),
        Piece.unit(UnitType.knight, 8, 3),
      ]),
  const ParityScene('siege_unit', expected: 'the catapult shoots the tower, the soldier covers it',
      mine: [Piece.unit(UnitType.catapult, 3, 3), Piece.unit(_soldier, 4, 3)],
      foe: [Piece.building(BuildingType.defensiveTower, 6, 3)]),
  const ParityScene('archer', expected: 'shoots from where it is not hit back',
      mine: [Piece.unit(UnitType.archer, 5, 3)], foe: [Piece.unit(_soldier, 7, 3)]),
  const ParityScene('ship_against_ship', expected: 'the galley attacks the galley', water: true,
      mine: [Piece.unit(UnitType.galley, 6, 3)], foe: [Piece.unit(UnitType.galley, 8, 3)]),
  const ParityScene('ship_against_coast', expected: 'the galley shoots the soldier on the shore', water: true,
      mine: [Piece.unit(UnitType.galley, 5, 3)], foe: [Piece.unit(_soldier, 3, 3)]),
  const ParityScene('aircraft_against_unit', expected: 'the fighter strikes or patrols from its base',
      mine: [Piece.building(BuildingType.airfield, 2, 3), Piece.unit(UnitType.fighter, 2, 3)],
      foe: [Piece.unit(_soldier, 8, 3)]),
  ParityScene('unit_with_cargo', expected: 'the galley with a soldier aboard fights like the empty one', water: true,
      mine: const [Piece.unit(UnitType.galley, 4, 3), Piece.unit(_soldier, 3, 3)],
      foe: const [Piece.unit(UnitType.galley, 8, 3)],
      prepare: (s) => _aboard(s, const Position(x: 3, y: 3), const Position(x: 4, y: 3))),
  const ParityScene('stealth_unit', expected: 'does not see the special forces three tiles away',
      mine: [Piece.unit(_soldier, 5, 3)], foe: [Piece.unit(UnitType.specialForces, 8, 3)]),
  const ParityScene('own_building_threatened', expected: 'turns to the enemy at the house',
      mine: [Piece.building(BuildingType.housing, 2, 3), Piece.unit(_soldier, 5, 3)],
      foe: [Piece.unit(_soldier, 1, 3)]),
  const ParityScene('empty_building_to_take', expected: 'takes or destroys the farm',
      mine: [Piece.unit(_soldier, 5, 3)], foe: [Piece.building(BuildingType.farm, 7, 3)]),
  const ParityScene('ally_beside', expected: 'leaves the ally alone and attacks the enemy', allied: true,
      mine: [Piece.unit(_soldier, 5, 3)],
      foe: [Piece.unit(_soldier, 7, 3)],
      third: [Piece.unit(_soldier, 5, 4)]),
  const ParityScene('neutral_beside', expected: 'leaves the neutral alone and attacks the enemy',
      mine: [Piece.unit(_soldier, 5, 3)],
      foe: [Piece.unit(_soldier, 7, 3)],
      third: [Piece.unit(_soldier, 5, 4)]),
  ParityScene('mine_ahead', expected: 'sails into the hidden mine or round it, as the free side does', water: true,
      mine: const [Piece.unit(UnitType.galley, 5, 3)],
      foe: const [Piece.unit(UnitType.galley, 10, 3)],
      prepare: (s) => s.copyWith(mines: {GameState.mineKey(const Position(x: 7, y: 3)): playerIn(s, 'foe')})),
];
