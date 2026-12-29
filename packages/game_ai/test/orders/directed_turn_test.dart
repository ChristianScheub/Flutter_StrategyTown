// The turn with its directive: who gets which one (`DirectiveReader`) and in which order it is taken (`DirectedTurn`).
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/ports/computer_round.dart';
import 'package:test/test.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
];

const _foe = 'ai_player_1';

/// A mission whose side `foe` is directed (or follows the script with [role]), ten tiles from the player.
GameState _start({SideBrief brief = const SideBrief(), SeatRole? role = SeatRole.directed, int player = 0}) {
  final mission = Objectives(
    stages: const [
      Stage('one', [Goal('never', RoundReached(999))])
    ],
    briefs: {if (role == SeatRole.directed) 'foe': brief},
  );
  ObjectiveLibrary.register('test.turn', mission);
  return ScenarioStart.build(
          Scenario(
            id: 'test.turn',
            title: 'Turn',
            objectives: mission,
            wars: const [War(['home', 'foe'])],
            start: PlacedStart(mapId: 'turn_sketch', rows: _rows, sides: [
              Side(const Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, player, 1)]),
              Side(const Seat.ai('Foe', id: 'foe', level: 'medium'), const [Piece.unit(UnitType.soldierTroop, 10, 1)],
                  role: role, brief: role == SeatRole.directed ? brief : null),
            ]),
          ).resolve(const GameSetup()),
          worldSeed: 1)
      .state;
}

/// Writes down what it is told.
final class _Told implements PlayerAgent {
  final List<String> log;
  _Told(this.log, {this.look});
  AiDirective? directive;
  final void Function(PlayerSession)? look;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    this.directive = directive;
    log.add('play${PathFinder.memoize ? ' remembering' : ''}');
    look?.call(session);
  }
}

void main() {
  setUpAll(() => Maps.register('turn_sketch', SketchWorld(_rows)));
  setUp(() => GameRng.seed(3));

  group('who is told what', () {
    test('a free game and a side no mission directs play freely', () {
      expect(DirectiveReader.of(GameState.initial(), 'ai_player_1'), same(AiDirective.free));
      expect(DirectiveReader.of(_start(role: null), _foe), same(AiDirective.free));
    });

    test('a directed side never negotiates and founds no city, whatever its brief says', () {
      for (final economy in [false, true]) {
        final directive = DirectiveReader.of(_start(brief: SideBrief(economy: economy)), _foe);
        expect((directive.economy, directive.expansion, directive.diplomacy, directive.fieldArmy),
            (economy, false, false, true));
        expect(directive.reserved, isEmpty);
      }
    });

    test('its orders are those of the mission, and what a unit without one does', () {
      final quiet = DirectiveReader.of(_start(), _foe);
      expect(quiet.otherwise, isA<Stand>());
      expect(quiet.orders.values.single, isA<Stand>());
      final free = DirectiveReader.of(_start(brief: const SideBrief(quietRounds: 0)), _foe);
      expect(free.otherwise, isA<Free>());
      expect(free.orders, isEmpty);
    });

    test('so it leaves an offer of the player unanswered, which a free side does not', () {
      final start = _start(brief: const SideBrief(quietRounds: 0));
      // No command makes such an offer any more; one can still lie in an older save.
      final offered = start.copyWith(
          diplomacy: start.diplomacy
              .copyWith(proposals: [Proposal('human_player_1', _foe, ProposalKind.peace, start.turn)]));
      bool waits(AiDirective directive) {
        final session = PlayerSession(offered, _foe);
        RuleBasedAgent(profile: AiDifficulty.medium.profile).playTurn(session, directive);
        return session.real.diplomacy.proposals.any((p) => p.to == _foe);
      }

      expect(waits(AiDirective.free), isFalse);
      expect(waits(DirectiveReader.of(offered, _foe)), isTrue);
    });
  });

  group('the turn', () {
    final dials = AiDifficulty.medium.profile;

    /// Whether the player is asked after the orders of [directive], and the session of that turn.
    (bool, PlayerSession) asked(GameState state, AiDirective directive) {
      final log = <String>[];
      final session = PlayerSession(state, _foe);
      DirectedTurn.play(_Told(log), session, directive, dials: dials);
      return (log.isNotEmpty, session);
    }

    AiDirective told({bool economy = false, bool diplomacy = false, Map<String, Behaviour> orders = const {},
            Behaviour otherwise = const Free(), Set<String> reserved = const {}}) =>
        AiDirective(
            economy: economy,
            expansion: false,
            diplomacy: diplomacy,
            orders: orders,
            otherwise: otherwise,
            reserved: reserved);

    String soldier(GameState state) => state.units.firstWhere((u) => u.ownerID == _foe).id;

    test('without orders the player is only asked', () {
      final log = <String>[];
      final agent = _Told(log);
      DirectedTurn.play(agent, PlayerSession(GameState.initial(), 'ai_player_1'), AiDirective.free, dials: dials);
      expect(log, ['play']);
      expect(agent.directive, same(AiDirective.free));
    });

    test('orders are carried out first, and their units are locked before the player plays', () {
      final state = _start(brief: const SideBrief(quietRounds: 0, otherwise: Assault(), economy: true));
      final id = soldier(state);
      final log = <String>[];
      Position? then;
      ActionError? error;
      DirectedTurn.play(
          _Told(log, look: (s) {
            then = s.real.units.firstWhere((u) => u.id == id).position;
            error = s.issue(MoveUnit(_foe, id, const Position(x: 11, y: 1))).error;
          }),
          PlayerSession(state, _foe),
          DirectiveReader.of(state, _foe),
          dials: dials);
      // (no route of the orders is remembered any more when the player is asked)
      expect(log, ['play']);
      expect(then!.x, lessThan(10));
      expect(error, ActionError.cannotAct);
    });

    test('the orders are read once, so nobody changes their mind in the middle of the turn', () {
      // Both march while nobody has arrived. The first arrives in this very turn: the second marches all the same.
      const there = Area(9, 0, 9, 2);
      const mission = Objectives(
        stages: [
          Stage('one', [Goal('never', RoundReached(999))])
        ],
        briefs: {'foe': SideBrief(quietRounds: 0, otherwise: Stand())},
        orders: [Order('foe', Advance(there), when: Not(GroupIn({'march'}, there)))],
      );
      ObjectiveLibrary.register('test.once', mission);
      final state = ScenarioStart.build(
              Scenario(
                id: 'test.once',
                title: 'Once',
                objectives: mission,
                wars: const [War(['home', 'foe'])],
                start: PlacedStart(mapId: 'turn_sketch', rows: _rows, sides: const [
                  Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 0, 1)]),
                  Side(
                      Seat.ai('Foe', id: 'foe', level: 'medium'),
                      [
                        Piece.unit(UnitType.soldierTroop, 10, 0, tag: 'march'),
                        Piece.unit(UnitType.soldierTroop, 12, 2, tag: 'march'),
                      ],
                      role: SeatRole.directed,
                      brief: SideBrief(quietRounds: 0, otherwise: Stand())),
                ]),
              ).resolve(const GameSetup()),
              worldSeed: 1)
          .state;
      final after = CentralPlayers().runAiPlayers(state.copyWith(currentPlayerId: ScenarioStart.humanId));
      final second = state.units.lastWhere((u) => u.ownerID == _foe);
      expect(after.units.firstWhere((u) => u.id == second.id).position.x, lessThan(second.position.x));
    });

    test('the reserved units are locked too', () {
      final state = _start();
      final id = soldier(state);
      final (_, session) = asked(state, AiDirective.combat(reserved: {id}, defendOnly: false));
      expect(session.issue(MoveUnit(_foe, id, const Position(x: 11, y: 1))).error, ActionError.cannotAct);
    });

    test('what is trained in the turn is held back unless the side is free otherwise', () {
      final state = _start();
      for (final otherwise in const <Behaviour>[Stand(), Free()]) {
        ActionError? error;
        DirectedTurn.play(
            _Told([], look: (s) {
              final fresh = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 14, y: 1), ownerID: _foe);
              s.state = s.real.copyWith(units: [...s.real.units, fresh]);
              error = s.issue(MoveUnit(_foe, fresh.id, const Position(x: 15, y: 1))).error;
            }),
            PlayerSession(state.copyWith(currentPlayerId: _foe), _foe),
            told(otherwise: otherwise),
            dials: dials);
        expect(error == ActionError.cannotAct, otherwise is Stand, reason: '$otherwise');
      }
    });

    test('an ordered unit aboard does not hold its boat', () {
      final start = _start();
      final id = soldier(start);
      final boat = UnitFactory.createUnit(UnitType.galley, const Position(x: 14, y: 1), ownerID: _foe);
      final state = start.copyWith(units: [...start.units, boat], cargo: {boat.id: [id]});
      final (_, session) = asked(state, told(orders: {id: const Stand()}, economy: true));
      expect(session.lock.refuses(session.real, MoveUnit(_foe, boat.id, const Position(x: 15, y: 1))), isFalse);
      expect(session.lock.refuses(session.real, Disembark(_foe, id, const Position(x: 13, y: 1))), isFalse);
    });

    test('a side whose units are all bound and that neither builds nor negotiates is not asked', () {
      final state = _start();
      final bound = {soldier(state): const Stand()};
      expect(asked(state, told(orders: bound)).$1, isFalse);
      expect(asked(state, told(orders: bound, otherwise: const Stand())).$1, isFalse);
      expect(asked(state, told(orders: bound, economy: true)).$1, isTrue);
      expect(asked(state, told(orders: bound, diplomacy: true)).$1, isTrue);
      // A unit an order frees is not under one.
      expect(asked(state, told(otherwise: const Stand())).$1, isTrue);
    });

    test('a side without orders that is free otherwise is always asked, whatever is reserved', () {
      final state = _start();
      expect(asked(state, told()).$1, isTrue);
      expect(asked(state, told(reserved: {soldier(state)})).$1, isTrue);
    });

    test('a side without any unit is asked only when it is free otherwise', () {
      final state = _start();
      final none = state.copyWith(units: [for (final u in state.units) if (u.ownerID != _foe) u]);
      expect(asked(none, told()).$1, isTrue);
      expect(asked(none, told(otherwise: const Stand())).$1, isFalse);
      expect(asked(none, told(otherwise: const Stand(), economy: true)).$1, isTrue);
    });
  });

  group('the quiet start', () {
    setUpAll(() => CentralPlayers.verbose = false);

    GameState turn(GameState state) => ComputerRound.turn(state, CentralPlayers(), _foe, const AiSetting(AiDifficulty.medium));
    Unit of(GameState state, String owner) => state.units.firstWhere((u) => u.ownerID == owner);
    const home = 'human_player_1';

    test('the standing units do not shoot while the player keeps away', () {
      final state = _start(player: 4);
      final after = turn(state);
      expect(of(after, _foe).position, of(state, _foe).position);
      expect(of(after, home).currentHealth, of(state, home).currentHealth);
    });

    test('once the player attacks, the side answers in its turn of the same round', () {
      final state = _start(player: 9);
      final attacked = executeCommand(state, Attack(home, of(state, home).id, of(state, _foe).position));
      expect(attacked.ok, isTrue);
      final after = turn(attacked.state);
      expect(of(after, home).currentHealth, lessThan(of(attacked.state, home).currentHealth));
    });

    test('once the player comes near, the side answers in its turn of the same round', () {
      final state = _start(brief: const SideBrief(near: 2), player: 6);
      expect(of(turn(state), home).currentHealth, of(state, home).currentHealth);
      final near = executeCommand(state, MoveUnit(home, of(state, home).id, const Position(x: 8, y: 1)));
      expect(near.ok, isTrue, reason: near.error?.name);
      final after = turn(near.state);
      expect(of(after, home).currentHealth, lessThan(of(near.state, home).currentHealth));
    });
  });
}
