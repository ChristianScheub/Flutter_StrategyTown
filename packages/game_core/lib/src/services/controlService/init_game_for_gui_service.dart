import 'dart:math';
import 'package:collection/collection.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_core/src/models/game_rng.dart';
import 'package:game_core/src/models/map/tile.dart'; // Added for TileType
import 'package:game_core/src/models/units/unit.dart';
import 'package:game_core/src/models/units/unit_factory.dart';
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/services/controlService/game_controller.dart';
import 'package:game_core/src/services/game/game_state_notifier.dart';
import 'package:game_core/src/agents/rule_based/ai_difficulty.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/models/models.dart';
import 'package:game_core/src/services/controlService/europe_start_service.dart';

/// Service zur Initialisierung von Spielen für die GUI
/// Stellt vorkonfigurierte Spielsetups zur Verfügung
class InitGameForGuiService {
  final Ref _ref;
  
  InitGameForGuiService(this._ref);
  
  GameController get _gameController => _ref.read(gameControllerProvider);

  /// Radius of the circle the start positions lie on (see [StartDistance]).
  int _spawnRadius = StartDistance.near.radius;
  
  /// Initialisiert ein "Einzelspielerspiel" (nutzt intern trotzdem Mehrspieler-Modus)
  /// Fügt einen menschlichen Spieler und einen KI-Gegner hinzu
  bool initSinglePlayerGame({
    String humanPlayerName = "Player",
    String aiPlayerName = "Computer",
    GameSetup setup = const GameSetup(levels: ['easy'], distance: StartDistance.near),
  }) {
    // A scenario has a start of its own.
    if (setup.scenario == TileMap.europeScenario) return _ref.read(europeStartServiceProvider).start(setup);
    try {
      // Neues Spiel starten (im Mehrspieler-Modus)
      _gameController.startNewGame();
      // The world is generated in its style before anybody is placed on it.
      _ref.read(gameStateProvider.notifier).setWorldStyle(setup.worldStyle);
      
      // Menschlichen Spieler hinzufügen
      final humanAdded = _gameController.addHumanPlayer(
        humanPlayerName,
        playerId: "human_player_1",
      );
      
      if (!humanAdded) {
        print('Fehler: Konnte menschlichen Spieler nicht hinzufügen');
        return false;
      }
      
      // KI-Spieler hinzufügen
      for (var i = 1; i <= setup.opponents; i++) {
        final aiAdded = _gameController.addAIPlayer(
          i == 1 ? aiPlayerName : '$aiPlayerName $i',
          playerId: "ai_player_$i",
        );
        if (!aiAdded) {
          print('Fehler: Konnte KI-Spieler nicht hinzufügen');
          return false;
        }
        // Each opponent plays on its own level.
        final level = AiDifficulty.byName(setup.levels[i - 1]);
        if (level != null && level.available) {
          // A fixed play style (a doctrine) only for the levels that play doctrines.
          final style = level.allowsPlaystyle ? setup.styleOf(i - 1) : null;
          final profile = style == null ? level.profile : level.profile.copyWith(fixedDoctrine: style);
          _ref.read(gameStateProvider.notifier).setAiPlayerProfile("ai_player_$i", profile);
        }
      }
      
      // Setze den menschlichen Spieler als aktuellen Player
      _gameController.switchToPlayer("human_player_1");
      
      // Alle Spieler bekommen einen Startsiedler
      _spawnRadius = setup.distance.radius;
      _giveStartingUnitsToAllPlayers();
      _ref.read(gameStateProvider.notifier).setFogOfWar(setup.fogOfWar);
      _ref.read(gameStateProvider.notifier).setCityGap(setup.citySpacing.gap);
      _ref.read(gameStateProvider.notifier).setDiplomacyDeep(setup.diplomacy == DiplomacyMode.deep);
      _ref.read(gameStateProvider.notifier).setEventFrequency(setup.events);
      _ref.read(gameStateProvider.notifier).setSkyFrequency(setup.events.isOn ? setup.sky : EventFrequency.off);
      
      print('Spiel erfolgreich initialisiert (Mehrspielermodus mit einem menschlichen Spieler)');
      print('- Menschlicher Spieler: $humanPlayerName');
      print('- KI-Spieler: $aiPlayerName');
      
      return true;
    } catch (e) {
      print('Fehler beim Initialisieren des Spiels: $e');
      return false;
    }
  }
  
  /// Initialisiert ein Mehrspielerspiel mit mehreren menschlichen Spielern
  bool initMultiPlayerGame({
    required List<String> playerNames,
    bool includeAI = false,
    String aiPlayerName = "Computer",
  }) {
    try {
      // Neues Spiel starten
      _gameController.startNewGame();
      
      // Menschliche Spieler hinzufügen
      for (int i = 0; i < playerNames.length; i++) {
        final playerName = playerNames[i];
        final playerId = "human_player_${i + 1}";
        
        final added = _gameController.addHumanPlayer(playerName, playerId: playerId);
        if (!added) {
          print('Fehler: Konnte Spieler $playerName nicht hinzufügen');
          return false;
        }
      }
      
      // Optional KI-Spieler hinzufügen
      if (includeAI) {
        final aiAdded = _gameController.addAIPlayer(
          aiPlayerName,
          playerId: "ai_player_1",
        );
        
        if (!aiAdded) {
          print('Fehler: Konnte KI-Spieler nicht hinzufügen');
          return false;
        }
      }
      
      // ADDED: Setze den ersten menschlichen Spieler als aktuellen Player
      if (playerNames.isNotEmpty) {
        _gameController.switchToPlayer("human_player_1");
      }
      
      // ADDED: Alle Spieler bekommen einen Startsiedler
      _giveStartingUnitsToAllPlayers();
      
      print('Mehrspielerspiel erfolgreich initialisiert');
      print('- Menschliche Spieler: ${playerNames.join(", ")}');
      if (includeAI) {
        print('- KI-Spieler: $aiPlayerName');
      }
      
      return true;
    } catch (e) {
      print('Fehler beim Initialisieren des Mehrspielerspiels: $e');
      return false;
    }
  }
  
  /// Initialisiert ein KI-Testspiel (nur KI-Spieler)
  bool initAITestGame({
    int aiPlayerCount = 2,
    String aiNamePrefix = "AI Player",
    StartDistance distance = StartDistance.near,
    int? radius,
    int cityGap = 0,
    WorldStyle worldStyle = WorldStyle.realistic,
  }) {
    try {
      // Neues Spiel starten
      _gameController.startNewGame();
      _ref.read(gameStateProvider.notifier).setWorldStyle(worldStyle);
      
      // KI-Spieler hinzufügen
      for (int i = 0; i < aiPlayerCount; i++) {
        final aiName = "$aiNamePrefix ${i + 1}";
        final aiId = "ai_player_${i + 1}";
        
        final added = _gameController.addAIPlayer(aiName, playerId: aiId);
        if (!added) {
          print('Fehler: Konnte KI-Spieler $aiName nicht hinzufügen');
          return false;
        }
      }
      
      // ADDED: Setze den ersten KI-Spieler als aktuellen Player
      if (aiPlayerCount > 0) {
        _gameController.switchToPlayer("ai_player_1");
      }
      
      // ADDED: Alle Spieler bekommen einen Startsiedler
      _spawnRadius = radius ?? distance.radius;
      _giveStartingUnitsToAllPlayers();
      _ref.read(gameStateProvider.notifier).setCityGap(cityGap);
      
      print('KI-Testspiel erfolgreich initialisiert');
      print('- Anzahl KI-Spieler: $aiPlayerCount');
      
      return true;
    } catch (e) {
      print('Fehler beim Initialisieren des KI-Testspiels: $e');
      return false;
    }
  }
  
  /// Initialisiert ein Spiel basierend auf einer Konfiguration
  bool initCustomGame({
    required List<PlayerConfig> playerConfigs,
  }) {
    try {
      // Neues Spiel starten
      _gameController.startNewGame();
      
      // Spieler basierend auf Konfiguration hinzufügen
      for (int i = 0; i < playerConfigs.length; i++) {
        final config = playerConfigs[i];
        final playerId = config.playerId ?? "${config.isAI ? 'ai' : 'human'}_player_${i + 1}";
        
        bool added;
        if (config.isAI) {
          added = _gameController.addAIPlayer(config.name, playerId: playerId);
        } else {
          added = _gameController.addHumanPlayer(config.name, playerId: playerId);
        }
        
        if (!added) {
          print('Fehler: Konnte Spieler ${config.name} nicht hinzufügen');
          return false;
        }
      }
      
      // ADDED: Setze den ersten Spieler als aktuellen Player
      final firstHumanPlayerConfig = playerConfigs.where((config) => !config.isAI).firstOrNull;
      if (firstHumanPlayerConfig != null) {
        final firstHumanId = firstHumanPlayerConfig.playerId ?? "human_player_1";
        _gameController.switchToPlayer(firstHumanId);
      } else if (playerConfigs.isNotEmpty) {
        // If no human players, set first player as current
        final firstPlayerId = playerConfigs[0].playerId ?? "ai_player_1";
        _gameController.switchToPlayer(firstPlayerId);
      }
      
      // ADDED: Alle Spieler bekommen einen Startsiedler
      _giveStartingUnitsToAllPlayers();
      
      print('Benutzerdefiniertes Spiel erfolgreich initialisiert');
      print('- Anzahl Spieler: ${playerConfigs.length}');
      
      return true;
    } catch (e) {
      print('Fehler beim Initialisieren des benutzerdefinierten Spiels: $e');
      return false;
    }
  }

  /// Public wrapper to give all players starting settlers
  void giveStartingUnitsToAllPlayers() {
    _giveStartingUnitsToAllPlayers();
  }

  /// Gibt allen Spielern einen Startsiedler
  void _giveStartingUnitsToAllPlayers() {
    _giveSettlers();
    // AI players with a handicap start with more.
    final notifier = _ref.read(gameStateProvider.notifier);
    var state = _ref.read(gameStateProvider);
    for (final p in state.playerManager.allPlayers.where((p) => p.isAI)) {
      final handicap = notifier.aiProfileOf(p.id).handicap;
      if (!handicap.isNone) state = AiHandicap.applyAtStart(state, p.id, handicap);
    }
    notifier.updateState(state);
  }

  void _giveSettlers() {
    final gameState = _ref.read(gameStateProvider);
    final notifier = _ref.read(gameStateProvider.notifier);
    
    // Hole alle Spieler-IDs
    final allPlayerIds = gameState.playerManager.playerIds;
    if (allPlayerIds.isEmpty) {
      print('Keine Spieler zum Initialisieren gefunden');
      return;
    }
    
    final updatedUnits = <Unit>[...gameState.units];
    
    // Finde unterschiedliche Startpositionen für jeden Spieler
    final startPositions = _generateStartPositions(allPlayerIds.length);
    
    for (int i = 0; i < allPlayerIds.length; i++) {
      final playerId = allPlayerIds[i];
      if (!gameState.playerHasUnits(playerId)) { // Only give units if player doesn't have any
        final startPosition = startPositions[i];
        
        // Erstelle einen Siedler für diesen Spieler
        final settler = UnitFactory.createUnit(
          UnitType.settler, 
          startPosition, 
          ownerID: playerId,
          currentTurn: gameState.turn,
        );
        
        updatedUnits.add(settler);
        print('Siedler erstellt für Spieler $playerId bei Position ($startPosition)');
      }
    }
    
    notifier.updateState(gameState.copyWith(units: updatedUnits));
  }
  
  /// Generiert unterschiedliche Startpositionen für Spieler
  /// Stellt sicher, dass Startpositionen:
  /// 1. Nur auf Gras-Kacheln sind (nicht auf Wasser/Berg/Wald)
  /// 2. Nicht direkt nebeneinander liegen
  /// 3. Ausreichend begehbare Nachbarfelder haben (nicht isoliert sind)
  List<Position> _generateStartPositions(int playerCount) {
    final gameState = _ref.read(gameStateProvider);
    final positions = <Position>[];
    final baseSpacing = _spawnRadius; // Radius des Kreises der Startpositionen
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
    final random = GameRng.misc;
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
            print('Gültige Startposition für Spieler $i gefunden: ($testX, $testY) mit $walkableNeighbors begehbaren Nachbarfeldern');
          }
        }
      }
      
      // Wenn keine gültige Position gefunden wurde, versuche eine letzte Notlösung:
      // Suche einfach irgendwo auf der Map nach einer Grassfläche
      if (!foundValid) {
        print('Keine gültige Startposition für Spieler $i gefunden, suche Notlösung...');
        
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
                print('Notlösung für Spieler $i gefunden: (${testPosition.x}, ${testPosition.y})');
              }
            }
          }
        }
      }
      
      // Absoluter Fallback, nur wenn alles andere fehlschlägt
      if (validPosition == null) {
        validPosition = Position(x: 5 * i, y: 5); // Letzte Rettung
        print('WARNUNG: Keine spielbare Position gefunden für Spieler $i, verwende Fallback-Position');
      }
      
      positions.add(validPosition);
      // The land of the first player is the land of all.
      if (i == 0) mainRegion = _WalkableRegion(map, validPosition, _mainRegionCap);
    }
    
    return positions;
  }

  /// A stretch of walkable land at least this large is a region a player may
  /// start on (a pocket of a few hundred tiles behind a river, a lake and
  /// mountains is not).
  static const int _largeRegion = 3000;
  static const int _mainRegionCap = 120000;

  /// The walkable tiles (on foot, four directions) reachable from [from], at
  /// most [cap] of them, as keys.
  static Set<int> _walkableRegion(TileMap map, Position from, int cap) {
    int key(int x, int y) => (x + 100000) * 200001 + (y + 100000);
    final seen = <int>{key(from.x, from.y)};
    final queue = <int>[from.x, from.y];
    for (var head = 0; head < queue.length && seen.length < cap; head += 2) {
      final x = queue[head], y = queue[head + 1];
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + d.$1, ny = y + d.$2;
        if (seen.contains(key(nx, ny)) || !map.isWalkableAt(nx, ny)) continue;
        seen.add(key(nx, ny));
        queue..add(nx)..add(ny);
      }
    }
    return seen;
  }

  /// Whether [p] may be a start: the first start must lie on a large region,
  /// every later one on the region of the first ([mainRegion]). Regions found
  /// to be small are remembered in [smallRegion].
  static bool _regionOk(TileMap map, Position p, _WalkableRegion? mainRegion, Set<int> smallRegion) {
    int key(int x, int y) => (x + 100000) * 200001 + (y + 100000);
    if (mainRegion != null) return mainRegion.contains(key(p.x, p.y));
    if (smallRegion.contains(key(p.x, p.y))) return false;
    final region = _walkableRegion(map, p, _largeRegion);
    if (region.length >= _largeRegion) return true;
    smallRegion.addAll(region);
    return false;
  }
}

/// What `InitGameForGuiService._walkableRegion` gives (the walkable tiles
/// reachable on foot from a tile, at most `cap` of them, as keys), found only as
/// far as the questions asked of it need. A question about a tile the fill has
/// not met yet goes on filling, in the same order, until the tile is found or
/// the fill is over (no more tiles, or `cap` of them): so the answer is the
/// same as with the whole fill done up front, and tiles that no question
/// concerns are never looked at (a game with one player asks nothing).
final class _WalkableRegion {
  _WalkableRegion(this._map, Position from, this._cap) {
    _seen.add(_key(from.x, from.y));
    _queue..add(from.x)..add(from.y);
  }

  final TileMap _map;
  final int _cap;
  final Set<int> _seen = <int>{};
  final List<int> _queue = <int>[];
  int _head = 0;

  static int _key(int x, int y) => (x + 100000) * 200001 + (y + 100000);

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
        final nk = _key(nx, ny);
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

/// Konfiguration für einen Spieler
class PlayerConfig {
  final String name;
  final bool isAI;
  final String? playerId;
  
  const PlayerConfig({
    required this.name,
    required this.isAI,
    this.playerId,
  });
  
  factory PlayerConfig.human(String name, {String? playerId}) {
    return PlayerConfig(name: name, isAI: false, playerId: playerId);
  }
  
  factory PlayerConfig.ai(String name, {String? playerId}) {
    return PlayerConfig(name: name, isAI: true, playerId: playerId);
  }
}

/// Provider für den InitGameForGuiService
final initGameForGuiServiceProvider = Provider<InitGameForGuiService>((ref) {
  return InitGameForGuiService(ref);
});
