// `Engagement` chooses the target and the tile for a free and for an ordered unit; an ordered one has tiles it may
// stand on, and then only a target counts that it can hit from one of them.
import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart';
import 'package:game_core/game_core.dart' show ScenarioStart, Scenario, PlacedStart, Side, Seat, Piece, War, GameSetup, SketchWorld, Maps;
import 'package:test/test.dart';

const _rows = [
  '............',
  '............',
  '............',
  '............',
  '............',
  '............',
  '............',
];

/// The same with the sea in the west.
final _coast = [for (final row in _rows) '~~~${row.substring(3)}'];

/// The player id of the side that strikes.
const _me = 'ai_player_1';

const _post = Position(x: 5, y: 3);

GameState _start(List<Piece> mine, List<Piece> foe, {List<String> rows = _rows}) => ScenarioStart.build(
        Scenario(
          id: 'test.engagement',
          title: 'Engagement',
          wars: const [War(['foe', 'me'])],
          start: PlacedStart(mapId: rows == _rows ? 'engagement_sketch' : 'engagement_coast', rows: rows, sides: [
            Side(const Seat.human('Foe', id: 'foe'), foe),
            Side(const Seat.ai('Me', id: 'me'), mine),
          ]),
        ).resolve(const GameSetup()),
        worldSeed: 1)
    .state;

/// [state] with the one at [x], [y] at [share] of its health.
GameState _hurt(GameState state, int x, int y, double share) => state.copyWith(
      units: [
        for (final u in state.units)
          u.position == Position(x: x, y: y)
              ? u.copyWith(
                  combatCapability:
                      u.combatCapability!.copyWith(currentHealth: (u.maxHealth * share).ceil()))
              : u,
      ],
      buildings: [
        for (final b in state.buildings)
          b.position == Position(x: x, y: y) ? b.copyWith(currentHealth: (b.maxHealth * share).ceil()) : b,
      ],
    );

/// What the unit on [from] does, and the tile of what it attacked (null: nothing was harmed).
(Struck, Position?) _strike(GameState state, Position from,
    {bool Function(Position)? mayStand, bool breaks = true}) {
  final session = PlayerSession(state, _me);
  final unit = session.state.units.firstWhere((u) => u.ownerID == _me && u.position == from);
  final enemies = [for (final u in session.state.units) if (u.ownerID != _me) u];
  final buildings = [for (final b in session.state.buildings) if (b.ownerID != _me) b];
  final struck = Engagement(session, AiDifficulty.hardRules.profile, mayBreak: (_) => breaks)
      .strike(unit, enemies, buildings, mayStand: mayStand);
  Position? harmed;
  for (final u in enemies) {
    final now = session.real.units.where((o) => o.id == u.id).firstOrNull;
    if (now == null || now.currentHealth < u.currentHealth) harmed = u.position;
  }
  for (final b in buildings) {
    final now = session.real.buildings.where((o) => o.id == b.id).firstOrNull;
    if (now == null || now.currentHealth < b.currentHealth) harmed = b.position;
  }
  return (struck, harmed);
}

bool _onPost(Position p) => p == _post;

void main() {
  setUpAll(() {
    Maps.register('engagement_sketch', SketchWorld(_rows));
    Maps.register('engagement_coast', SketchWorld(_coast));
  });
  setUp(() => GameRng.seed(3));

  const soldier = Piece.unit(UnitType.soldierTroop, 5, 3);

  test('an ordered unit hits the second best when the best cannot be hit from its tiles', () {
    final state = _hurt(
        _start(const [soldier],
            const [Piece.unit(UnitType.archer, 7, 3), Piece.unit(UnitType.knight, 4, 3)]),
        7, 3, 0.05);
    expect(_strike(state, _post).$2, const Position(x: 7, y: 3));
    expect(_strike(state, _post, mayStand: _onPost), (Struck.hit, const Position(x: 4, y: 3)));
  });

  test('a launcher that has spent its shot at aircraft hits the ship in reach instead', () {
    final state = _start(const [Piece.unit(UnitType.samLauncher, 5, 3)],
        const [Piece.unit(UnitType.fighter, 7, 3), Piece.unit(UnitType.destroyer, 2, 3)], rows: _coast);
    // The aircraft is nearly down: with its shot the launcher prefers it.
    final fresh = _hurt(state, 7, 3, 0.05);
    final launcher = fresh.units.firstWhere((u) => u.ownerID == _me);
    final spent = fresh.copyWith(shotsUsed: {launcher.id: 1});
    for (final mayStand in [null, _onPost]) {
      expect(_strike(fresh, _post, mayStand: mayStand), (Struck.hit, const Position(x: 7, y: 3)));
      expect(_strike(spent, _post, mayStand: mayStand), (Struck.hit, const Position(x: 2, y: 3)));
    }
  });

  test('and it leaves a ship alone that lies under an aircraft', () {
    final state = _hurt(
        _start(const [Piece.unit(UnitType.samLauncher, 5, 3)],
            const [Piece.unit(UnitType.fighter, 7, 3), Piece.unit(UnitType.destroyer, 2, 3), Piece.unit(UnitType.destroyer, 2, 5)],
            rows: _coast),
        2, 3, 0.05);
    // The attack on that tile would go at the aircraft, so the ship beside it is the one to hit.
    final launcher = state.units.firstWhere((u) => u.ownerID == _me);
    final stacked = state.copyWith(shotsUsed: {launcher.id: 1}, units: [
      for (final u in state.units) u.type == UnitType.fighter ? u.copyWith(position: const Position(x: 2, y: 3)) : u,
    ]);
    expect(_strike(stacked, _post, mayStand: _onPost), (Struck.hit, const Position(x: 2, y: 5)));
  });

  test('a free unit that cannot get at the best target strikes the next', () {
    // The wounded archer is worth more, but every tile beside it is taken.
    final state = _hurt(
        _start(const [soldier], const [
          Piece.unit(UnitType.archer, 9, 3),
          Piece.unit(UnitType.knight, 5, 4),
          Piece.unit(UnitType.soldierTroop, 8, 3),
          Piece.unit(UnitType.soldierTroop, 10, 3),
          Piece.unit(UnitType.soldierTroop, 9, 2),
          Piece.unit(UnitType.soldierTroop, 9, 4),
        ]),
        9, 3, 0.05);
    expect(_strike(state, _post), (Struck.hit, const Position(x: 5, y: 4)));
  });

  test('with nothing to hit from its tiles it does not strike', () {
    final state = _start(const [soldier], const [Piece.unit(UnitType.soldierTroop, 7, 3)]);
    expect(_strike(state, _post).$1, Struck.hit);
    expect(_strike(state, _post, mayStand: _onPost), (Struck.none, null));
  });

  test('a siege unit under an order does not leave a breached tower to a comrade', () {
    final state = _hurt(
        _start(const [Piece.unit(UnitType.catapult, 5, 3), Piece.unit(UnitType.soldierTroop, 7, 5)],
            const [Piece.building(BuildingType.defensiveTower, 7, 3)]),
        7, 3, 0.1);
    expect(_strike(state, _post).$1, Struck.none);
    expect(_strike(state, _post, mayStand: (_) => true), (Struck.hit, const Position(x: 7, y: 3)));
  });

  test('a ranged unit under an order shoots a building in breach, which a free one leaves to a melee unit', () {
    final state = _hurt(
        _start(const [Piece.unit(UnitType.archer, 5, 3)], const [Piece.building(BuildingType.defensiveTower, 7, 3)]),
        7, 3, 0.1);
    expect(_strike(state, _post).$1, Struck.none);
    expect(_strike(state, _post, mayStand: _onPost), (Struck.hit, const Position(x: 7, y: 3)));
  });

  test('gas strikes the unit beside a tower, not the tower the rules refuse it', () {
    final state = _start(const [Piece.unit(UnitType.gasArtillery, 5, 3)],
        const [Piece.building(BuildingType.defensiveTower, 6, 3), Piece.unit(UnitType.soldierTroop, 5, 4)]);
    expect(_strike(state, _post).$2, const Position(x: 5, y: 4));
    expect(_strike(state, _post, mayStand: _onPost), (Struck.hit, const Position(x: 5, y: 4)));
  });

  test('a tower that is not worth breaking is left alone', () {
    final state = _start(const [soldier], const [Piece.building(BuildingType.defensiveTower, 6, 3)]);
    expect(_strike(state, _post, mayStand: _onPost, breaks: false), (Struck.none, null));
    expect(_strike(state, _post, mayStand: _onPost), (Struck.hit, const Position(x: 6, y: 3)));
  });
}
