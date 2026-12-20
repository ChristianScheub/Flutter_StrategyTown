import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'games.dart';

/// 32-bit FNV-1a over the UTF-16 code units of [text]: a stable, cheap hash for
/// comparing two states inside one test run (never pinned in a file: D-32).
int fnv(String text) {
  var h = 0x811c9dc5;
  for (final c in text.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// A readable fingerprint of a freshly started game: what the differential tests
/// compare (D-32). Everything is derived from the game that [game] holds, so two
/// starts are the same exactly when their fingerprints are equal.
///
/// - `json`: the hash of the whole `state.toJson()` (map overrides included) and,
///   per top-level key, the hash of that part, so a failure names the part;
/// - `idCalls`: how many ids the start drew (the id stream is pinned);
/// - `misc`: the next values of `GameRng.misc` after the start (this CONSUMES them,
///   so it is read last, once);
/// - `profiles`: the AI profile table as the orchestrator holds it;
/// - the players and the settlers, in order.
///
/// It does not hash the rounds an AI plays: the AI changes in parallel (D-53).
Map<String, Object?> startFingerprint(Game game) {
  final state = game.live;
  // `aiStyles` is written by the new start only when a play style was chosen (D-62, K-30); the legacy start never wrote it.
  // The styles are compared through the profile table (the doctrine of every profile); `scenario_kit_test.dart` pins the key.
  final json = state.toJson()..remove('aiStyles');
  final notifier = game.container.read(gameStateProvider.notifier);
  return {
    'json': fnv(jsonEncode(json)),
    'parts': {for (final e in json.entries) e.key: fnv(jsonEncode(e.value))},
    'idCalls': GameRng.idCalls,
    'players': [
      for (final p in state.playerManager.allPlayers) '${p.id}|${p.name}|${p.isAI ? 'ai' : 'human'}',
    ],
    'currentPlayer': state.currentPlayerId,
    'profiles': profileTable(game),
    'default profile': _profileText(notifier.aiProfile),
    'settlers': [
      for (final u in state.units.where((u) => u.type == UnitType.settler)) '${u.ownerID}@${u.position.x},${u.position.y}',
    ],
    'camera': '${state.cameraPosition.x},${state.cameraPosition.y}',
    'misc': [for (var i = 0; i < 3; i++) GameRng.misc.nextInt(1 << 30)],
  };
}

/// The AI profile table of a started game: for every computer player the level
/// name in the state (`aiLevels`, null when none was set), the level its profile
/// matches, its fixed doctrine and its handicap. The play style (`fixedDoctrine`)
/// lives only in the orchestrator, so this is read from the notifier (K-03).
Map<String, String> profileTable(Game game) {
  final state = game.live;
  final notifier = game.container.read(gameStateProvider.notifier);
  return {
    for (final p in state.playerManager.allPlayers)
      if (p.isAI) p.id: '${state.aiLevels[p.id] ?? '-'} => ${_profileText(notifier.aiProfileOf(p.id))}',
  };
}

String _profileText(AiProfile p) {
  final h = p.handicap;
  return '${AiDifficulty.of(p).name}'
      ' doctrine=${p.fixedDoctrine ?? '-'}'
      ' handicap=${h.resourceFactor}/${h.visionBonus}/${h.extraSettlers}/${h.resourceFloor}';
}

/// A hash over the tiles of the box [minX, maxX] x [minY, maxY] of [map]: the
/// terrain, the resource, whether a building stands there and whether it can be
/// walked, and for a map with countries the country of every tile. Equal
/// fingerprints mean the same world on that box (the world fingerprint of D-32).
int worldFingerprint(TileMap map, {required int minX, required int minY, required int maxX, required int maxY}) {
  var h = 0x811c9dc5;
  void add(int v) => h = ((h ^ (v & 0xffffffff)) * 0x01000193) & 0xffffffff;
  for (var y = minY; y <= maxY; y++) {
    for (var x = minX; x <= maxX; x++) {
      final t = map.getTileAt(x, y);
      add(t.type.index);
      add(t.resourceType == null ? 0 : t.resourceType!.index + 1);
      add(t.resourceAmount);
      add(t.hasBuilding ? 1 : 0);
      add(t.isWalkable ? 1 : 0);
      add(map.nationIndexAt(x, y) + 1);
    }
  }
  return h;
}

/// The box that holds the whole raster of the Europe scenario.
({int minX, int minY, int maxX, int maxY}) get europeFrame {
  final r = EuropeRaster.instance;
  return (minX: r.originX, minY: r.originY, maxX: r.originX + r.width - 1, maxY: r.originY + r.height - 1);
}
