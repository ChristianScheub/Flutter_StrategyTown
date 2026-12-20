import 'dart:math';

import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/map/tile_map.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';

/// The one circle placement of the free game (moved from the start service, unchanged): every player without a unit gets a
/// settler on a circle of [radius] tiles round the origin, on grass, apart from the others and on one connected stretch of
/// land. The positions are drawn from [rng] (`GameRng.misc` in a game), the settlers' ids from the game's id stream, in
/// the order of [playerIds]: both are pinned by the differential tests.
GameState placeSettlerCircle(GameState state, List<String> playerIds, int radius, Random rng) {
  if (playerIds.isEmpty) return state;
  final units = <Unit>[...state.units];
  final positions = SettlerCircle._positions(state, playerIds.length, radius, rng);
  for (var i = 0; i < playerIds.length; i++) {
    final id = playerIds[i];
    if (!state.playerHasUnits(id)) { // Only give units if player doesn't have any
      units.add(UnitFactory.createUnit(UnitType.settler, positions[i], ownerID: id, currentTurn: state.turn));
    }
  }
  return state.copyWith(units: units);
}

/// The search for the start positions of [placeSettlerCircle].
abstract final class SettlerCircle {
  /// Generiert unterschiedliche Startpositionen für Spieler
  /// Stellt sicher, dass Startpositionen:
  /// 1. Nur auf Gras-Kacheln sind (nicht auf Wasser/Berg/Wald)
  /// 2. Nicht direkt nebeneinander liegen
  /// 3. Ausreichend begehbare Nachbarfelder haben (nicht isoliert sind)
  static List<Position> _positions(GameState gameState, int playerCount, int radius, Random random) {
    final positions = <Position>[];
    final baseSpacing = radius; // Radius des Kreises der Startpositionen
    const maxAttempts = 100; // Erhöhte Anzahl von Versuchen
    const minPlayerDistance = 5; // Mindestabstand zwischen Spielern (Manhattan-Distanz)
    const minWalkableTiles = 4; // Mindestanzahl an begehbaren Nachbarkacheln
    
    // Nachbarpositionen (orthogonal und diagonal)
    final neighborOffsets = [
      Position(x: -1, y: 0), // links
      Position(x: 1, y: 0),  // rechts
      Position(x: 0, y: -1), // oben
      Position(x: 0, y: 1),  // unten
      Position(x: -1, y: -1), // oben links
      Position(x: 1, y: -1),  // oben rechts
      Position(x: -1, y: 1),  // unten links
      Position(x: 1, y: 1),   // unten rechts
    ];
    
    // All players must start on one connected stretch of walkable land, and
    // the first one on a large stretch (not a pocket cut off by water, a river
    // or mountains): see [_regionOk].
    final map = gameState.map;
    final smallRegion = <int>{};
    _WalkableRegion? mainRegion;

    // Startwinkel für den ersten Spieler - zufällig, um Variation zu haben
    final startAngle = random.nextDouble() * 2 * pi;
    
    for (int i = 0; i < playerCount; i++) {
      // Startposition im Kreis berechnen (als Ausgangspunkt)
      final angle = startAngle + (2 * pi * i) / playerCount;
      int baseX = (baseSpacing * cos(angle)).round();
      int baseY = (baseSpacing * sin(angle)).round();
      Position? validPosition; // Null bis wir eine gültige Position gefunden haben
      
      // Versuche, eine gültige Position zu finden
      bool foundValid = false;
      
      // Erhöhe schrittweise den Suchradius
      for (int radius = 1; radius <= 10 && !foundValid; radius++) {
        for (int attempt = 0; attempt < maxAttempts && !foundValid; attempt++) {
          // Variiere die Position abhängig vom aktuellen Suchradius
          int testX = baseX + random.nextInt(radius * 2 + 1) - radius;
          int testY = baseY + random.nextInt(radius * 2 + 1) - radius;
          final testPosition = Position(x: testX, y: testY);
          
          // Prüfen, ob die Position gültig ist
          if (!gameState.map.isValidPosition(testPosition)) continue;
          
          final tile = gameState.map.getTile(testPosition);
          
          // Prüfe 1: Position muss auf Gras sein
          if (tile.type != TileType.grass) continue;
          
          // Prüfe 2: Position darf kein Gebäude haben
          if (tile.hasBuilding) continue;
          
          // Prüfe 3: Mindestabstand zu anderen Spielern einhalten
          bool tooCloseToOther = false;
          for (final existingPos in positions) {
            if (testPosition.manhattanDistance(existingPos) < minPlayerDistance) {
              tooCloseToOther = true;
              break;
            }
          }
          if (tooCloseToOther) continue;
          
          // Prüfe 4: Ausreichend begehbare Nachbarkacheln haben
          int walkableNeighbors = 0;
          for (final offset in neighborOffsets) {
            final neighborPos = testPosition + offset;
            if (!gameState.map.isValidPosition(neighborPos)) continue;
            
            final neighborTile = gameState.map.getTile(neighborPos);
            if (neighborTile.isWalkable) walkableNeighbors++;
          }
          
          if (walkableNeighbors >= minWalkableTiles && _regionOk(map, testPosition, mainRegion, smallRegion)) {
            validPosition = testPosition;
            foundValid = true;
          }
        }
      }
      
      // Wenn keine gültige Position gefunden wurde, versuche eine letzte Notlösung:
      // Suche einfach irgendwo auf der Map nach einer Grassfläche
      if (!foundValid) {
        
        // Suche in einem größeren Bereich der Map
        final reach = baseSpacing + 40;
        for (int y = -reach; y <= reach && !foundValid; y += 5) {
          for (int x = -reach; x <= reach && !foundValid; x += 5) {
            final testPosition = Position(x: x, y: y);
            
            if (!gameState.map.isValidPosition(testPosition)) continue;
            
            final tile = gameState.map.getTile(testPosition);
            if (tile.type == TileType.grass && !tile.hasBuilding) {
              int walkableNeighbors = 0;
              for (final offset in neighborOffsets) {
                final neighborPos = testPosition + offset;
                if (!gameState.map.isValidPosition(neighborPos)) continue;
                
                final neighborTile = gameState.map.getTile(neighborPos);
                if (neighborTile.isWalkable) walkableNeighbors++;
              }
              
              if (walkableNeighbors >= minWalkableTiles && _regionOk(map, testPosition, mainRegion, smallRegion)) {
                validPosition = testPosition;
                foundValid = true;
              }
            }
          }
        }
      }
      
      // Absoluter Fallback, nur wenn alles andere fehlschlägt
      if (validPosition == null) {
        validPosition = Position(x: 5 * i, y: 5); // Letzte Rettung
      }
      
      positions.add(validPosition);
      // The land of the first player is the land of all.
      if (i == 0) mainRegion = _WalkableRegion(map, validPosition, _mainRegionCap);
    }
    
    return positions;
  }

  /// The key of a tile in the sets of walkable land (the same in the fill and in the lazy fill).
  static int _key(int x, int y) => (x + 100000) * 200001 + (y + 100000);

  /// A stretch of walkable land at least this large is a region a player may
  /// start on (a pocket of a few hundred tiles behind a river, a lake and
  /// mountains is not).
  static const int _largeRegion = 3000;
  static const int _mainRegionCap = 120000;

  /// The walkable tiles (on foot, four directions) reachable from [from], at
  /// most [cap] of them, as keys.
  static Set<int> _walkableRegion(TileMap map, Position from, int cap) {
    final seen = <int>{_key(from.x, from.y)};
    final queue = <int>[from.x, from.y];
    for (var head = 0; head < queue.length && seen.length < cap; head += 2) {
      final x = queue[head], y = queue[head + 1];
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + d.$1, ny = y + d.$2;
        if (seen.contains(_key(nx, ny)) || !map.isWalkableAt(nx, ny)) continue;
        seen.add(_key(nx, ny));
        queue..add(nx)..add(ny);
      }
    }
    return seen;
  }

  /// Whether [p] may be a start: the first start must lie on a large region,
  /// every later one on the region of the first ([mainRegion]). Regions found
  /// to be small are remembered in [smallRegion].
  static bool _regionOk(TileMap map, Position p, _WalkableRegion? mainRegion, Set<int> smallRegion) {
    if (mainRegion != null) return mainRegion.contains(_key(p.x, p.y));
    if (smallRegion.contains(_key(p.x, p.y))) return false;
    final region = _walkableRegion(map, p, _largeRegion);
    if (region.length >= _largeRegion) return true;
    smallRegion.addAll(region);
    return false;
  }
}

/// What `SettlerCircle._walkableRegion` gives (the walkable tiles
/// reachable on foot from a tile, at most `cap` of them, as keys), found only as
/// far as the questions asked of it need. A question about a tile the fill has
/// not met yet goes on filling, in the same order, until the tile is found or
/// the fill is over (no more tiles, or `cap` of them): so the answer is the
/// same as with the whole fill done up front, and tiles that no question
/// concerns are never looked at (a game with one player asks nothing).
final class _WalkableRegion {
  _WalkableRegion(this._map, Position from, this._cap) {
    _seen.add(SettlerCircle._key(from.x, from.y));
    _queue..add(from.x)..add(from.y);
  }

  final TileMap _map;
  final int _cap;
  final Set<int> _seen = <int>{};
  final List<int> _queue = <int>[];
  int _head = 0;


  /// Whether the tile with this key is in the region.
  bool contains(int key) {
    if (_seen.contains(key)) return true;
    final seen = _seen, queue = _queue, map = _map;
    while (_head < queue.length && seen.length < _cap) {
      final x = queue[_head], y = queue[_head + 1];
      _head += 2;
      var found = false;
      for (var k = 0; k < 4; k++) {
        final nx = k == 0 ? x + 1 : (k == 1 ? x - 1 : x);
        final ny = k == 2 ? y + 1 : (k == 3 ? y - 1 : y);
        final nk = SettlerCircle._key(nx, ny);
        if (seen.contains(nk) || !map.isWalkableAt(nx, ny)) continue;
        seen.add(nk);
        queue..add(nx)..add(ny);
        if (nk == key) found = true;
      }
      if (found) return true;
    }
    return false;
  }
}
