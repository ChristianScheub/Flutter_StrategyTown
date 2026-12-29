import 'package:game_core/game_core.dart';
import 'package:game_core/src/ports/computer_round.dart';
import 'package:test/test.dart';

/// The round of the computer players, told apart from the players themselves: a made-up filler of the port writes down
/// who is asked to move, with what, and marks the state it gives back.
final class _Recorder implements ComputerPlayers {
  final List<String> ids = [];
  final List<AiSetting> settings = [];
  final List<GameState> received = [];
  final List<GameState> returned = [];

  @override
  void playTurn(PlayerSession session, AiSetting setting) {
    ids.add(session.playerId);
    settings.add(setting);
    received.add(session.real);
    final after = session.real.copyWith(cameraPosition: Position(x: ids.length, y: 0));
    returned.add(after);
    session.real = after;
  }

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}

/// Moves its unit one tile and then throws, if it is [breaks]; else does nothing.
final class _Thrower implements ComputerPlayers {
  _Thrower(this.breaks);

  final String breaks;
  final List<String> ids = [];

  @override
  void playTurn(PlayerSession session, AiSetting setting) {
    ids.add(session.playerId);
    if (session.playerId != breaks) return;
    final unit = session.real.units.firstWhere((u) => u.ownerID == breaks);
    expect(session.move(unit.id, Position(x: unit.position.x, y: unit.position.y + 1)), isTrue);
    throw StateError('broken');
  }

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}

const _fallback = AiSetting(AiDifficulty.easy);

GameState _game({int turn = 3, Map<String, String> levels = const {}, Map<String, String> styles = const {}}) {
  var players = PlayerManager.withDefaultPlayersAndAI();
  for (final id in ['ai_2', 'ai_3']) {
    players = players.addPlayer(Player.ai(id: id, name: id, resources: ResourcesCollection.initial()));
  }
  // Grass wherever a unit stands or steps: an empty map draws its land at random.
  var map = TileMap(seed: 1);
  for (var x = -2; x <= 26; x++) {
    for (var y = -2; y <= 2; y++) {
      map = map.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
    }
  }
  return GameState.empty().copyWith(
    map: map,
    turn: turn,
    playerManager: players,
    currentPlayerId: 'player',
    units: [
      for (final (i, id) in players.playerIds.indexed)
        UnitFactory.createUnit(UnitType.knight, Position(x: i * 8, y: 0), ownerID: id),
    ],
    aiLevels: levels,
    aiStyles: styles,
  );
}

List<String> _moved(GameState state) {
  final players = _Recorder();
  ComputerRound.steps(state, players, _fallback).toList();
  return players.ids;
}

void main() {
  test('the order rotates with the round', () {
    expect(_moved(_game(turn: 3)), ['ai_player', 'ai_2', 'ai_3']);
    expect(_moved(_game(turn: 4)), ['ai_2', 'ai_3', 'ai_player']);
    expect(_moved(_game(turn: 5)), ['ai_3', 'ai_player', 'ai_2']);
  });

  test('a person and a player who is out are passed over', () {
    final state = _game(turn: 4);
    final out = state.copyWith(
        playerManager: state.playerManager.updatePlayer(state.playerManager.getPlayer('ai_2')!.copyWith(isActive: false)));
    expect(out.isEliminated('ai_2'), isTrue);
    expect(_moved(out), ['ai_player', 'ai_3']);
  });

  test('each player gets what the one before left, and one state is given per player', () {
    final state = _game();
    final players = _Recorder();
    final steps = ComputerRound.steps(state, players, _fallback).toList();
    expect(players.received.first, same(state));
    expect(players.received.skip(1), [for (final s in players.returned.take(2)) same(s)]);
    expect(steps, [for (final s in players.returned) same(s)]);
  });

  test('the patrols and reveals of a player end before its turn, and only its own', () {
    const centre = Position(x: 1, y: 1);
    final state = _game().copyWith(reveals: const [
      Reveal(playerId: 'ai_2', centre: centre, radius: 2),
      Reveal(playerId: 'player', centre: centre, radius: 2),
    ]);
    final players = _Recorder();
    ComputerRound.steps(state, players, _fallback).toList();
    final ofTurn = {for (var i = 0; i < players.ids.length; i++) players.ids[i]: players.received[i]};
    expect(ofTurn['ai_player'], same(state));
    expect([for (final r in ofTurn['ai_2']!.reveals) r.playerId], ['player']);
  });

  test('level and style come from the state, anything that names no level gives the fallback', () {
    final players = _Recorder();
    ComputerRound.steps(
            _game(levels: {'ai_player': 'hardRules', 'ai_2': 'hard'}, styles: {'ai_player': 'turtle', 'ai_2': 'turtle'}),
            players,
            _fallback)
        .toList();
    expect(players.settings, const [
      AiSetting(AiDifficulty.hardRules, style: 'turtle'),
      AiSetting(AiDifficulty.hard),
      _fallback,
    ]);
    for (final name in ['nope', 'veryHard', '']) {
      final other = _Recorder();
      ComputerRound.steps(_game(levels: {'ai_player': name}, styles: {'ai_player': 'turtle'}), other, _fallback).toList();
      expect(other.settings.first, _fallback, reason: 'level "$name"');
    }
  });

  test('without computer players there is one state, the one given', () {
    final players = _Recorder();
    final state = GameState.empty();
    expect(ComputerRound.steps(state, players, _fallback).toList(), [same(state)]);
    expect(players.ids, isEmpty);
  });

  test('a player that throws keeps what it has done, is counted, and the next one moves', () {
    final players = _Thrower('ai_player');
    final errors = ComputerRound.agentErrors;
    final after = ComputerRound.steps(_game(), players, _fallback).last;
    expect(players.ids, ['ai_player', 'ai_2', 'ai_3']);
    expect(ComputerRound.agentErrors, errors + 1);
    expect(after.units.firstWhere((u) => u.ownerID == 'ai_player').position.y, 1);
  });
}
