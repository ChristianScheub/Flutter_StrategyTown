import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:shelf/shelf.dart';

/// Versioned, stateless entry points (/api/v1). They use the same commands and
/// executor as the UI and the AI, so every client is validated identically.
class CommandHandlers {
  final ProviderContainer container;

  CommandHandlers(this.container);

  GameController get _controller => container.read(gameControllerProvider);

  /// POST /api/v1/commands
  ///
  /// Body: a command as JSON, e.g.
  /// `{"type":"moveUnit","playerId":"ai_player_1","unitId":"...","x":3,"y":4}`.
  /// Success: 200 `{"ok":true}`. Rejected by the rules: 422 with the
  /// [ActionError] name in `error`. Malformed input: 400 `invalidCommand`.
  Future<Response> execute(Request request) async {
    final GameCommand command;
    try {
      final body = jsonDecode(await request.readAsString());
      if (body is! Map<String, dynamic>) {
        return _error(400, 'invalidCommand', 'Body must be a JSON object');
      }
      command = CommandCodec.fromJson(body);
    } on CommandParseException catch (e) {
      return _error(400, 'invalidCommand', e.message);
    } on FormatException catch (e) {
      return _error(400, 'invalidCommand', 'Invalid JSON: ${e.message}');
    }

    final result = _controller.dispatch(command);
    if (result.ok) return _json(200, {'ok': true});
    return _error(422, result.error!.name, 'Command rejected by the rules');
  }

  /// GET /api/v1/state - the full game state as JSON.
  Response getState(Request request) =>
      _json(200, {
        'ok': true,
        'status': {
          'gameOver': _controller.currentGameState.isGameOver,
          'winner': _controller.currentGameState.winnerId,
          'activePlayers': _controller.currentGameState.activePlayerIds,
        },
        'state': _controller.currentGameState.toJson(),
      });

  Response _error(int status, String code, String message) =>
      _json(status, {'ok': false, 'error': code, 'message': message});

  Response _json(int status, Map<String, dynamic> body) => Response(
        status,
        body: jsonEncode(body),
        headers: {'content-type': 'application/json'},
      );
}
