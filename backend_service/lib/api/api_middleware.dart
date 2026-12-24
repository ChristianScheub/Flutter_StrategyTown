import 'dart:io' show stdout;
import 'dart:convert';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/game_core.dart';
import 'package:shelf/shelf.dart';

/// Middleware for API request logging and monitoring
class ApiMiddleware {
  final ProviderContainer container;
  
  ApiMiddleware(this.container);
  
  /// Logs API calls with detailed information
  void logApiCall(String method, String path, Map<String, String> pathParams, [Map<String, dynamic>? bodyParams]) {
    // Skip logging for certain endpoints that generate too much noise
    final skipLogging = [
      '/scoreboard',
      '/detailed-game-status'
    ];
    
    if (skipLogging.any((endpoint) => path.contains(endpoint))) {
      return;
    }
    
    try {
      final gameController = container.read(gameControllerProvider);
      final gameState = gameController.currentGameState;
      
      final currentPlayer = gameState.playerManager.getPlayer(gameState.currentPlayerId);
      final playerInfo = currentPlayer != null 
          ? '${currentPlayer.name} (${gameState.currentPlayerId})'
          : 'Unknown';
      
      final timestamp = DateTime.now().toIso8601String();
      
      stdout.writeln('=== API CALL LOG ===');
      stdout.writeln('Timestamp: $timestamp');
      stdout.writeln('Method: $method');
      stdout.writeln('Path: $path');
      stdout.writeln('Triggered by Player: $playerInfo');
      stdout.writeln('Turn: ${gameState.turn}');
      
      if (pathParams.isNotEmpty) {
        stdout.writeln('Path Params: $pathParams');
      }
      
      if (bodyParams != null && bodyParams.isNotEmpty) {
        stdout.writeln('Body Params: $bodyParams');
      }
      
      stdout.writeln('==================');
    } catch (e) {
      stdout.writeln('Error logging API call: $e');
    }
  }

  /// Middleware function to log all requests
  Handler loggingMiddleware(Handler innerHandler) {
    return (Request request) async {
      final method = request.method;
      final path = request.url.path;
      
      // Extract path parameters
      final pathParams = <String, String>{};
      
      // Extract body parameters if present
      Map<String, dynamic>? bodyParams;
      if (request.method == 'POST' || request.method == 'PUT') {
        try {
          final body = await request.readAsString();
          if (body.isNotEmpty) {
            bodyParams = jsonDecode(body);
          }
        } catch (e) {
          // Body might not be JSON, that's okay
        }
      }
      
      // Extract query parameters
      final queryParams = request.url.queryParameters;
      if (queryParams.isNotEmpty) {
        pathParams.addAll(queryParams);
      }
      
      // Log the API call
      logApiCall(method, path, pathParams, bodyParams);
      
      // Continue with the original handler
      return await innerHandler(request);
    };
  }
}
