// ignore_for_file: avoid_print, unused_element, prefer_final_locals, unnecessary_this
//
// THE LEGACY ORACLE (concept `docs/concept/scenario_engine/ConceptScenarioEngine.md`, D-32, K-24).
//
// A FROZEN, test-only copy of the start code as it was on 2026-12-20, before the scenario
// engine: the free-game starts of `InitGameForGuiService` (`LegacyInitGame`) and the Europe
// start (`LegacyEuropeStart`, ex `EuropeStartService`). It was generated mechanically from
// the two source files (two renames, the Europe branch pointing at the legacy Europe start,
// and the `PlayerConfig` class and the provider left out); nothing else was changed, so it
// is the old behaviour byte for byte, including its draws from `GameRng`.
//
// The differential tests (`start_differential_test.dart`) compare the NEW start against this
// copy: the full `state.toJson()` hash, `GameRng.idCalls` and a probe of `GameRng.misc`.
// Rules: do not "fix" this file; it is deleted after PR 4 is merged and verified. It runs on
// the CURRENT engine (map, notifier, rules), so it proves that the start code is equivalent,
// never that an engine change in the same PR is harmless (K-24): no engine change in a PR
// that relies on the oracle alone.
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Service zur Initialisierung von Spielen für die GUI
/// Stellt vorkonfigurierte Spielsetups zur Verfügung
class LegacyInitGame {
  final Ref _ref;
  
  LegacyInitGame(this._ref);
  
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
    if (setup.scenario == TileMap.europeScenario) return LegacyEuropeStart(_ref).start(setup);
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

/// Starts the Europe scenario: the fixed map, every country a player with its
/// cities already founded, one common level for the computer players.
///
/// A country starts with its capital and `EuropeNation.cities` more cities (the
/// real cities of `europe_data.dart`, moved to the nearest free grass tile of
/// the country), a settler at the capital, and start resources that grow with
/// the number of cities. Everything else is as in a free game: the options of
/// the set-up (fog of war, diplomacy, events, city spacing) are applied the same
/// way, and the computer players play with the level the player chose.
class LegacyEuropeStart {
  final Ref _ref;
  LegacyEuropeStart(this._ref);

  /// The id of the player (the human plays one country).
  static const String humanId = 'human_player_1';

  /// The country played when the set-up names none (or an unknown one).
  static const String defaultNation = 'DEU';

  /// The start resources of a country are the classic start times
  /// `1 + resourcesPerExtraCity x (cities - 1)`. A first value, not tuned.
  static const double resourcesPerExtraCity = 0.5;

  /// Iron lies only on mountains, so some small flat countries have none. A
  /// country without iron within [ironReach] tiles of its capital gets
  /// [ironDeposits] deposits (a mountain with iron) outside its city land.
  static const int ironReach = 12;
  static const int ironDeposits = 2;
  static const int ironAmount = 40;

  /// How far the start cities are built up. A city starts as a town (level [cityLevel], the capital
  /// level [capitalLevel]: a bigger area of its own, radius 3 and 4), with the [housing] that level
  /// needs people for (see `CityArea.peopleNeededFor`), and farms, lumber camps and mines in its
  /// countryside, on the nearest tiles that fit. First values, not tuned.
  static const int cityLevel = 3, capitalLevel = 5;
  static const int housing = 2, capitalHousing = 3;
  static const int farms = 2, lumberCamps = 2, mines = 1;

  /// How far from its site in the table (counted along the grid) a city may be
  /// moved to find a free grass tile of its country: the ordinary generator
  /// makes forests and mountains in blocks, and a real city can lie in one. The
  /// capital may move farther, so that it stays the first city (the block of forest and
  /// mountain round Belgrade is about 16 tiles wide: with 24 the capital of Serbia is at most
  /// 18 tiles from the real one in 12 seeds).
  static const int capitalReach = 24;
  static const int cityReach = 10;

  /// The country of the set-up (the default one when it names none).
  static EuropeNation nationOf(GameSetup setup) =>
      europeNations.firstWhere((n) => n.id == setup.nation, orElse: () => europeNations.firstWhere((n) => n.id == defaultNation));

  /// Starts the game of [setup] (see `GameSetup.scenario`); false when it
  /// could not be started.
  bool start(GameSetup setup) {
    try {
      final human = nationOf(setup);
      final controller = _ref.read(gameControllerProvider);
      final notifier = _ref.read(gameStateProvider.notifier);
      controller.startNewGame();
      // The fixed map instead of a generated one; the seed shapes its mountains, forests and resources.
      final fresh = _ref.read(gameStateProvider);
      notifier.updateState(fresh.copyWith(map: TileMap(seed: fresh.map.seed, scenario: TileMap.europeScenario)));

      // The players: the human first, then the others by name.
      final playerOf = <String, String>{}; // country id -> player id
      if (!controller.addHumanPlayer(human.name, playerId: humanId)) return false;
      playerOf[human.id] = humanId;
      var k = 0;
      for (final n in europeNations) {
        if (n.id == human.id) continue;
        final id = 'ai_player_${++k}';
        if (!controller.addAIPlayer(n.name, playerId: id)) return false;
        playerOf[n.id] = id;
      }
      // One level for all computer players (Easy when the set-up names none, an unknown one or one that cannot be played).
      final named = AiDifficulty.byName(setup.levels.firstOrNull ?? '');
      final level = named != null && named.available ? named : AiDifficulty.easy;
      for (final e in playerOf.entries) {
        if (e.value != humanId) notifier.setAiPlayerProfile(e.value, level.profile);
      }
      controller.switchToPlayer(humanId);

      var state = _ref.read(gameStateProvider);
      final capitals = <String, Position>{};
      final cityCount = <String, int>{};
      for (var i = 0; i < europeNations.length; i++) {
        final nation = europeNations[i];
        final owner = playerOf[nation.id]!;
        var cities = 0;
        for (final site in nation.sites) {
          if (cities >= 1 + nation.cities) break;
          final founded = _foundNear(state, owner, site, i, cities == 0 ? capitalReach : cityReach);
          if (founded == null) continue;
          state = founded.$1;
          capitals.putIfAbsent(nation.id, () => founded.$2);
          cities++;
        }
        final capital = capitals[nation.id];
        if (capital == null) return false;
        cityCount[nation.id] = cities;
        state = state.copyWith(units: [
          ...state.units,
          UnitFactory.createUnit(UnitType.settler, capital, ownerID: owner, currentTurn: state.turn),
        ]);
        state = state.updatePlayerResources(owner, _startResources(state.getPlayerResources(owner), cities));
      }
      for (var i = 0; i < europeNations.length; i++) {
        state = _ensureIron(state, i, capitals[europeNations[i].id]!);
      }
      state = _buildUp(state);
      // The head start of the level (more resources, a second settler), as in a free game.
      for (final e in playerOf.entries) {
        if (e.value == humanId) continue;
        final handicap = notifier.aiProfileOf(e.value).handicap;
        if (!handicap.isNone) state = AiHandicap.applyAtStart(state, e.value, handicap);
      }
      // The map opens on the capital of the country the player plays.
      state = state.copyWith(cameraPosition: capitals[human.id]);
      notifier.updateState(state);

      notifier.setFogOfWar(setup.fogOfWar);
      notifier.setCityGap(setup.citySpacing.gap);
      notifier.setDiplomacyDeep(setup.diplomacy == DiplomacyMode.deep);
      notifier.setEventFrequency(setup.events);
      notifier.setSkyFrequency(setup.events.isOn ? setup.sky : EventFrequency.off);
      return true;
    } catch (e, st) {
      print('The Europe scenario could not be started: $e\n$st');
      return false;
    }
  }

  static ResourcesCollection _startResources(ResourcesCollection base, int cities) {
    final factor = 1 + resourcesPerExtraCity * (cities - 1);
    var res = base;
    for (final t in ResourceType.values) {
      final extra = (base.getAmount(t) * (factor - 1)).round();
      if (extra > 0) res = res.add(t, extra);
    }
    return res;
  }

  /// The tiles around the origin by their distance (nearest first), up to [capitalReach].
  static final List<(int, int)> _spiral = () {
    final all = <(int, int)>[
      for (var dy = -capitalReach; dy <= capitalReach; dy++)
        for (var dx = -capitalReach; dx <= capitalReach; dx++)
          if (dx.abs() + dy.abs() <= capitalReach) (dx, dy),
    ];
    all.sort((a, b) {
      final d = (a.$1.abs() + a.$2.abs()).compareTo(b.$1.abs() + b.$2.abs());
      return d != 0 ? d : (a.$2 * 64 + a.$1).compareTo(b.$2 * 64 + b.$1);
    });
    return all;
  }();

  /// Founds a city of [owner] on the free grass tile of country [nationIndex]
  /// nearest to [site], with the rule of the game (a settler, so that every
  /// condition is checked). Returns the new state and the tile, or null.
  (GameState, Position)? _foundNear(GameState state, String owner, EuropeSite site, int nationIndex, int reach) {
    for (final (dx, dy) in _spiral) {
      if (dx.abs() + dy.abs() > reach) break;
      final x = site.x + dx, y = site.y + dy;
      if (state.map.nationIndexAt(x, y) != nationIndex) continue;
      if (!state.map.getTileAt(x, y).canBuildOn) continue;
      final at = Position(x: x, y: y);
      final settler = UnitFactory.createUnit(UnitType.settler, at, ownerID: owner, currentTurn: state.turn);
      final result = BuildRules.foundCity(state.copyWith(units: [...state.units, settler]), owner, settler.id);
      if (result.ok) return (result.state, at);
    }
    return null;
  }

  /// Builds up every city: its level, its housing in the core and farms, lumber camps and mines in its
  /// countryside, all of them directly (the start is not paid for: no resources are spent and nothing
  /// needs to be researched), on tiles that fit and are free, outside the cores for the farms (the
  /// rule of the game), in the country of the city. The cities and the tiles are worked out once.
  GameState _buildUp(GameState state) {
    // The levels first: they decide the size of the cores.
    final firstOf = <String, String>{}; // player -> its first city, the capital
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) firstOf.putIfAbsent(b.ownerID, () => b.id);
    }
    int target(Building b) => firstOf[b.ownerID] == b.id ? capitalLevel : cityLevel;
    GameState leveled(Set<String> small) => state.copyWith(buildings: [
          for (final b in state.buildings)
            if (b.type == BuildingType.cityCenter) _leveled(b, small.contains(b.id) ? 2 : target(b)) else b,
        ]);
    // A city whose core has no room for its housing stays a village (level 2 needs no people).
    final first = leveled(const {});
    final small = <String>{};
    {
      final area = CityArea.of(first);
      final used = {for (final b in first.buildings) b.position};
      for (final city in area.cities) {
        final home = first.map.nationIndexAt(city.position.x, city.position.y);
        final free = area.coreOf(city.id).where((p) => !used.contains(p) && first.map.nationIndexAt(p.x, p.y) == home && first.map.getTile(p).canBuildOn).length;
        if (free < (firstOf[city.ownerID] == city.id ? capitalHousing : housing)) small.add(city.id);
      }
    }
    state = small.isEmpty ? first : leveled(small);
    final area = CityArea.of(state);
    final map = state.map;
    final used = <Position>{for (final b in state.buildings) b.position};
    final added = <Building>[];
    final changed = <Tile>[];

    void place(Building b, Tile t) {
      added.add(b);
      used.add(b.position);
      changed.add(t.copyWith(hasBuilding: true));
    }

    for (final city in area.cities) {
      final nation = map.nationIndexAt(city.position.x, city.position.y);
      final isCapital = firstOf[city.ownerID] == city.id;
      // The housing on the core, nearest to the centre first.
      final core = [...area.coreOf(city.id)]..sort((a, b) => a.manhattanDistance(city.position).compareTo(b.manhattanDistance(city.position)));
      var houses = small.contains(city.id) ? 0 : (isCapital ? capitalHousing : housing);
      for (final p in core) {
        if (houses == 0) break;
        final t = map.getTile(p);
        // A core can reach over a border: the housing stands in the country of its city.
        if (used.contains(p) || !t.canBuildOn || map.nationIndexAt(p.x, p.y) != nation) continue;
        place(state.createBuilding(BuildingType.housing, p, ownerID: city.ownerID), t);
        houses--;
      }
      // The countryside: the tiles round the core, in the country of the city, free, outside every core.
      final reach = CityArea.radiusFor(city.level) + CityArea.countrysideReach;
      final near = <(int, Position, Tile)>[];
      for (var dy = -reach; dy <= reach; dy++) {
        for (var dx = -reach; dx <= reach; dx++) {
          if (dx.abs() + dy.abs() > reach) continue;
          final p = Position(x: city.position.x + dx, y: city.position.y + dy);
          if (used.contains(p) || map.nationIndexAt(p.x, p.y) != nation || area.cityAt(p) != null) continue;
          near.add((dx.abs() + dy.abs(), p, map.getTile(p)));
        }
      }
      near.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : (a.$2.y * 4096 + a.$2.x).compareTo(b.$2.y * 4096 + b.$2.x));
      /// Builds up to [count] of what [make] makes on the nearest tiles that [fits]; how many it built.
      int take(int count, bool Function(Tile) fits, Building Function(Position, Tile) make) {
        var n = count;
        for (final (_, p, t) in near) {
          if (n <= 0) break;
          if (used.contains(p) || t.hasBuilding || !fits(t)) continue;
          place(make(p, t), t);
          n--;
        }
        return count - (n < 0 ? 0 : n);
      }

      // The mines on the stone and iron first (a farm must not take their tile), then the camps on wood
      // (forest with wood before the bare), then the farms on grass without a resource or with food.
      take(mines, (t) => t.canBuildMine(), (p, t) => Mine.create(p, isIronMine: t.resourceType == ResourceType.iron, ownerID: city.ownerID));
      final onWood = take(lumberCamps, (t) => t.canBuildLumberCamp() && t.resourceType == ResourceType.wood, (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(lumberCamps - onWood, (t) => t.canBuildLumberCamp(), (p, t) => LumberCamp.create(p, ownerID: city.ownerID));
      take(farms, (t) => t.canBuildFarm() && (t.resourceType == null || t.resourceType == ResourceType.food), (p, t) => Farm.create(p, ownerID: city.ownerID));
    }
    if (added.isEmpty) return state;
    return state.copyWith(buildings: [...state.buildings, ...added], map: map.withTiles(changed));
  }

  static Building _leveled(Building b, int level) {
    var x = b;
    while (x.level < level) {
      x = x.upgrade();
    }
    return x;
  }

  /// Gives the country at [nationIndex] iron deposits when it has none near its capital.
  GameState _ensureIron(GameState state, int nationIndex, Position capital) {
    final map = state.map;
    for (var dy = -ironReach; dy <= ironReach; dy++) {
      for (var dx = -ironReach; dx <= ironReach; dx++) {
        final x = capital.x + dx, y = capital.y + dy;
        if (map.nationIndexAt(x, y) == nationIndex && map.getTileAt(x, y).resourceType == ResourceType.iron) return state;
      }
    }
    final area = CityArea.of(state);
    final placed = <Position>[];
    final tiles = <Tile>[];
    // Outside the core of the capital as it will be (see [capitalLevel]) and within its countryside.
    for (var dist = CityArea.radiusFor(capitalLevel) + 1; dist <= 9 && tiles.length < ironDeposits; dist++) {
      for (var dy = -dist; dy <= dist && tiles.length < ironDeposits; dy++) {
        for (var dx = -dist; dx <= dist && tiles.length < ironDeposits; dx++) {
          if (dx.abs() + dy.abs() != dist) continue;
          final p = Position(x: capital.x + dx, y: capital.y + dy);
          if (map.nationIndexAt(p.x, p.y) != nationIndex) continue;
          final t = map.getTile(p);
          if (!t.canBuildOn || area.cityAt(p) != null) continue;
          if (placed.any((q) => q.manhattanDistance(p) < 3)) continue;
          placed.add(p);
          tiles.add(t.copyWith(type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: ironAmount));
        }
      }
    }
    return tiles.isEmpty ? state : state.copyWith(map: map.withTiles(tiles));
  }
}

/// The oracle's providers (as `initGameForGuiServiceProvider` and `europeStartServiceProvider` were).
final legacyInitGameProvider = Provider<LegacyInitGame>((ref) => LegacyInitGame(ref));
final legacyEuropeStartProvider = Provider<LegacyEuropeStart>((ref) => LegacyEuropeStart(ref));
