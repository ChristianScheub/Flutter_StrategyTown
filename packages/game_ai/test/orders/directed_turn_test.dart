// The turn with its directive: who gets which one (`DirectiveReader`) and in which order it is taken (`DirectedTurn`).
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

const _rows = [
  '....................',
  '....................',
  '....................',
];

const _foe = 'ai_player_1';

/// A mission whose side `foe` is directed (or follows the script with [role]), ten tiles from the player.
GameState _start({SideBrief brief = const SideBrief(), SeatRole role = SeatRole.directed}) {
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
              const Side(Seat.human('Home', id: 'home'), [Piece.unit(UnitType.soldierTroop, 0, 1)]),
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
  _Told(this.log);
  AiDirective? directive;

  @override
  void playTurn(PlayerSession session, AiDirective directive) {
    this.directive = directive;
    log.add('play${PathFinder.memoize ? ' remembering' : ''}');
  }
}

void main() {
  setUpAll(() => Maps.register('turn_sketch', SketchWorld(_rows)));
  setUp(() => GameRng.seed(3));

  group('who is told what', () {
    test('a free game and a side of the script play freely', () {
      expect(DirectiveReader.of(GameState.initial(), 'ai_player_1'), same(AiDirective.free));
      expect(DirectiveReader.of(_start(role: SeatRole.guard), _foe), same(AiDirective.free));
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
      final offered = executeCommand(start, const Propose('human_player_1', _foe, ProposalKind.peace));
      expect(offered.ok, isTrue);
      bool waits(AiDirective directive) {
        final session = PlayerSession(offered.state, _foe);
        RuleBasedAgent(profile: AiDifficulty.medium.profile).playTurn(session, directive);
        return session.real.diplomacy.proposals.any((p) => p.to == _foe);
      }

      expect(waits(AiDirective.free), isFalse);
      expect(waits(DirectiveReader.of(offered.state, _foe)), isTrue);
    });
  });

  group('the turn', () {
    test('without orders the player is only asked', () {
      final log = <String>[];
      final agent = _Told(log);
      DirectedTurn.play(agent, PlayerSession(GameState.initial(), 'ai_player_1'), AiDirective.free,
          dials: AiDifficulty.medium.profile, carryOut: (s, d) => log.add('orders'));
      expect(log, ['play']);
      expect(agent.directive, same(AiDirective.free));
    });

    test('orders are carried out first, with routes remembered for them alone', () {
      final log = <String>[];
      final state = _start(brief: const SideBrief(economy: true));
      // The side has an economy, so the player is asked after the orders.
      DirectedTurn.play(_Told(log), PlayerSession(state, _foe), DirectiveReader.of(state, _foe),
          dials: AiDifficulty.medium.profile,
          carryOut: (s, d) => log.add('orders${PathFinder.memoize ? ' remembering' : ''}'));
      expect(log, ['orders remembering', 'play']);
      expect(PathFinder.memoize, isFalse);
    });

    test('the units with an order and the reserved ones are locked before the player plays', () {
      final state = _start();
      final session = PlayerSession(state, _foe);
      final directive = DirectiveReader.of(state, _foe);
      final id = directive.orders.keys.single;
      DirectedTurn.play(_Told([]), session, directive,
          dials: AiDifficulty.medium.profile,
          carryOut: (s, d) => expect(s.lock.isEmpty, isTrue, reason: 'the orders are still to be carried out'));
      expect(session.issue(MoveUnit(_foe, id, const Position(x: 11, y: 1))).error, ActionError.cannotAct);

      final other = PlayerSession(state, _foe);
      DirectedTurn.play(_Told([]), other, AiDirective.combat(reserved: {id}, defendOnly: false),
          dials: AiDifficulty.medium.profile);
      expect(other.issue(MoveUnit(_foe, id, const Position(x: 11, y: 1))).error, ActionError.cannotAct);
    });

    test('a side whose units all have orders and that does not build is not asked further', () {
      final log = <String>[];
      final state = _start();
      DirectedTurn.play(_Told(log), PlayerSession(state, _foe), DirectiveReader.of(state, _foe),
          dials: AiDifficulty.medium.profile, carryOut: (s, d) => log.add('orders'));
      expect(log, ['orders']);
    });
  });
}
