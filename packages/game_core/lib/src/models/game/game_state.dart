import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:game_core/src/models/engine_log.dart';
import 'package:game_world/game_world.dart' show Maps, RegionLayer;

import '../../rules/air_rules.dart';
import '../../rules/build_rules.dart';
import '../../rules/capital_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/city_names.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/heal_zones.dart';
import '../../rules/healing_rules.dart';
import '../../rules/objectives/objective_library.dart';
import '../../rules/research_rules.dart';
import '../../rules/rule_helpers.dart';
import '../../rules/upkeep_rules.dart';
import '../buildings/airfield.dart';
import '../buildings/barracks.dart';
import '../buildings/building.dart';
import '../buildings/buildings_by_owner.dart';
import '../buildings/city_building.dart';
import '../buildings/city_center.dart';
import '../buildings/dam.dart';
import '../buildings/defensive_tower.dart';
import '../buildings/farm.dart';
import '../buildings/flak_tower.dart';
import '../buildings/fortress.dart';
import '../buildings/harbour.dart';
import '../buildings/library.dart';
import '../buildings/lumber_camp.dart';
import '../buildings/market.dart';
import '../buildings/masons_lodge.dart';
import '../buildings/mill.dart';
import '../buildings/mine.dart';
import '../buildings/missile_silo.dart';
import '../buildings/sawmill.dart';
import '../buildings/university.dart';
import '../buildings/wall.dart';
import '../buildings/warehouse.dart';
import '../id_table.dart';
import '../list_changes.dart';
import '../map/position.dart';
import '../map/tile_map.dart';
import '../research/player_research.dart';
import '../research/technology.dart';
import '../resource/resource.dart';
import '../resource/resources_collection.dart';
import '../same_entry.dart';
import '../units/civilian/settler.dart';
import '../units/unit.dart';
import '../units/unit_factory.dart';
import 'air_state.dart';
import 'capital_claim.dart';
import 'diplomacy.dart';
import 'fog_memory.dart';
import 'game_events.dart';
import 'player.dart';
import 'player_manager.dart';
import 'round_stats.dart';
import 'scenario_state.dart';

/// Main state class for the game, following equatable pattern
enum VictoryKind { conquest, research, mission }

class GameState extends Equatable {
  final TileMap map;
  final List<Unit> units;
  final List<Building> buildings;
  final ResourcesCollection resources; // Legacy: kept for main player resources
  final Position cameraPosition;
  final int turn;
  final PlayerManager playerManager;
  final String currentPlayerId; // ADDED: Aktueller Spieler für Mehrspielerzüge

  /// Research of each player (missing entry = nothing researched).
  final Map<String, PlayerResearch> research;

  /// Land units carried by boats: boat id -> ids of the units on board.
  final Map<String, List<String>> cargo;

  /// Sea mines: "x,y" -> the player who laid it. Hidden from other players.
  final Map<String, String> mines;

  /// The level each AI player plays on (`AiDifficulty.name`); saved with the game.
  final Map<String, String> aiLevels;

  /// Players with no city and no settler: the round since which that is so.
  /// They have [homelessLimit] rounds to take a city, or they have lost.
  final Map<String, int> homeless;

  /// The city each player named as capital (player -> city id), and the
  /// round it last did so (see CityArea.capitalOf).
  final Map<String, String> capitals;
  final Map<String, int> capitalMoved;

  /// The running countdowns of captured capitals, in the order of the captures
  /// (see `CapitalRules`).
  final List<CapitalClaim> capitalClaims;

  /// How many capitals each player has lost (player -> count).
  final Map<String, int> capitalsLost;

  /// The highest era each player ever reached (only above 1), for the price of
  /// a new capital.
  final Map<String, int> capitalEra;

  /// The round each building was last repaired in (building id -> round):
  /// a building takes one repair of a tenth of its health per round.
  final Map<String, int> repaired;

  /// Buildings their owner has repair themselves every round (as far as the
  /// stores allow).
  final Set<String> autoRepair;

  /// Who is at war, at peace, in a pact or an alliance with whom.
  final Diplomacy diplomacy;

  /// A few numbers of every player at the end of each round (the statistics'
  /// timeline). Not part of [GameRecorder.checksum].
  final List<RoundStats> history;

  /// Fog of war (chosen when the game starts): every player knows only what
  /// its own units and buildings, and those of its allies, see now, and the
  /// buildings it has seen before (see [fogMemory] and `Perception`).
  final bool fogOfWar;

  /// The least distance between two city centres (|dx| + |dy|), chosen when
  /// the game starts. 0: only the land of a city is closed to a new city.
  final int cityGap;
  final bool researchVictory;

  /// How often random events happen (chosen when the game starts; see
  /// `EventRules`). Off: nothing of it happens.
  final EventFrequency eventFrequency;

  /// How often the sky strikes (meteorites); only with events on.
  final EventFrequency skyFrequency;

  /// What events have put into the game: running effects, ruins, choices.
  final GameEvents events;

  /// With [fogOfWar]: what each player remembers of the others' buildings.
  final Map<String, FogMemory> fogMemory;

  /// The scenario this game was started from (null: a free game; never set by a free start, so its JSON does not move).
  final ScenarioState? scenario;

  /// The fixed play style (a doctrine name) of the computer players that were given one when the game was set up
  /// (player id to style); empty for most games. Saved only when it is not empty, so that a loaded game keeps its
  /// play styles (decision D-62).
  final Map<String, String> aiStyles;

  /// Aircraft on patrol (in the order they took off) and the areas scouting flights uncovered; both end at their owner's next turn.
  final List<Patrol> patrols;
  final List<Reveal> reveals;

  /// The shots air defence has used this round (building or unit id -> shots); they come back when the round ends.
  final Map<String, int> shotsUsed;

  /// Only in the game as one player knows it (`Perception`): the players
  /// still in the game, whose units and buildings may be out of sight, so
  /// they do not look eliminated. Null in the game itself; never saved.
  final Set<String>? playersIn;

  /// Rounds a player without a city and without a settler has to take a city.
  static const int homelessLimit = 15;

  const GameState({
    required this.map,
    required this.units,
    required this.buildings,
    required this.resources,
    required this.cameraPosition,
    required this.turn,
    required this.playerManager,
    this.currentPlayerId = '', // Leerer String als Default - wird erst beim Hinzufügen von Spielern gesetzt
    this.research = const {},
    this.cargo = const {},
    this.mines = const {},
    this.aiLevels = const {},
    this.homeless = const {},
    this.capitals = const {},
    this.capitalMoved = const {},
    this.capitalClaims = const [],
    this.capitalsLost = const {},
    this.capitalEra = const {},
    this.repaired = const {},
    this.autoRepair = const {},
    this.diplomacy = const Diplomacy(),
    this.history = const [],
    this.fogOfWar = false,
    this.cityGap = 0,
    this.researchVictory = true,
    this.eventFrequency = EventFrequency.off,
    this.skyFrequency = EventFrequency.off,
    this.events = GameEvents.none,
    this.fogMemory = const {},
    this.scenario,
    this.aiStyles = const {},
    this.playersIn,
    this.patrols = const [],
    this.reveals = const [],
    this.shotsUsed = const {},
  });

  factory GameState.initial() {
    final map = TileMap.generated();
    final initialPosition = const Position(x: 0, y: 0);
    return GameState(
      map: map,
      units: [
        Settler.create(initialPosition, ownerID: 'player'),
      ],
      buildings: [],
      resources: ResourcesCollection.initial(),
      cameraPosition: initialPosition,
      turn: 1,
      playerManager: PlayerManager.withDefaultPlayer(),
    );
  }

  /// Factory für ein leeres Spiel
  /// Wird für moderne Multiplayer-Initialisierung verwendet
  factory GameState.empty() {
    final map = TileMap.generated();
    final initialPosition = const Position(x: 0, y: 0);
    
    // Erstelle einen komplett leeren PlayerManager ohne Default-Spieler
    final playerManager = PlayerManager.empty();
    
    return GameState(
      map: map,
      units: [],
      buildings: [],
      resources: ResourcesCollection.initial(), // Legacy-Ressourcen für UI-Kompatibilität
      cameraPosition: initialPosition,
      turn: 1,
      playerManager: playerManager,
      currentPlayerId: '' // Wird beim Hinzufügen von Spielern gesetzt
    );
  }

  GameState copyWith({
    TileMap? map,
    List<Unit>? units,
    List<Building>? buildings,
    ResourcesCollection? resources,
    Position? cameraPosition,
    int? turn,
    PlayerManager? playerManager,
    String? currentPlayerId,
    Map<String, PlayerResearch>? research,
    Map<String, List<String>>? cargo,
    Map<String, String>? mines,
    Map<String, String>? aiLevels,
    Map<String, int>? homeless,
    Map<String, String>? capitals,
    Map<String, int>? capitalMoved,
    List<CapitalClaim>? capitalClaims,
    Map<String, int>? capitalsLost,
    Map<String, int>? capitalEra,
    Map<String, int>? repaired,
    Set<String>? autoRepair,
    Diplomacy? diplomacy,
    List<RoundStats>? history,
    bool? fogOfWar,
    int? cityGap,
    bool? researchVictory,
    EventFrequency? eventFrequency,
    EventFrequency? skyFrequency,
    GameEvents? events,
    Map<String, FogMemory>? fogMemory,
    ScenarioState? scenario,
    Map<String, String>? aiStyles,
    Set<String>? playersIn,
    List<Patrol>? patrols,
    List<Reveal>? reveals,
    Map<String, int>? shotsUsed,
  }) {
    return GameState(
      map: map ?? this.map,
      units: units ?? this.units,
      buildings: buildings ?? this.buildings,
      resources: resources ?? this.resources,
      cameraPosition: cameraPosition ?? this.cameraPosition,
      turn: turn ?? this.turn,
      playerManager: playerManager ?? this.playerManager,
      currentPlayerId: currentPlayerId ?? this.currentPlayerId,
      research: research ?? this.research,
      cargo: cargo ?? this.cargo,
      mines: mines ?? this.mines,
      aiLevels: aiLevels ?? this.aiLevels,
      homeless: homeless ?? this.homeless,
      capitals: capitals ?? this.capitals,
      capitalMoved: capitalMoved ?? this.capitalMoved,
      capitalClaims: capitalClaims ?? this.capitalClaims,
      capitalsLost: capitalsLost ?? this.capitalsLost,
      capitalEra: capitalEra ?? this.capitalEra,
      repaired: repaired ?? this.repaired,
      autoRepair: autoRepair ?? this.autoRepair,
      diplomacy: diplomacy ?? this.diplomacy,
      history: history ?? this.history,
      fogOfWar: fogOfWar ?? this.fogOfWar,
      cityGap: cityGap ?? this.cityGap,
      researchVictory: researchVictory ?? this.researchVictory,
      eventFrequency: eventFrequency ?? this.eventFrequency,
      skyFrequency: skyFrequency ?? this.skyFrequency,
      events: events ?? this.events,
      fogMemory: fogMemory ?? this.fogMemory,
      scenario: scenario ?? this.scenario,
      aiStyles: aiStyles ?? this.aiStyles,
      patrols: patrols ?? this.patrols,
      reveals: reveals ?? this.reveals,
      shotsUsed: shotsUsed ?? this.shotsUsed,
      playersIn: playersIn ?? this.playersIn,
    );
  }

  /// Whether a dam stands on [p] (a water tile land units can then cross).
  bool hasDamAt(Position p) =>
      buildings.any((b) => b.type == BuildingType.dam && b.position == p);

  static String mineKey(Position p) => '${p.x},${p.y}';

  static Position mineKeyPosition(String key) {
    final parts = key.split(',');
    return Position(x: int.parse(parts[0]), y: int.parse(parts[1]));
  }

  /// The mines [playerId] can see: its own, and enemy mines right next to one
  /// of its boats.
  Map<String, String> visibleMines(String playerId) {
    if (mines.isEmpty) return const {};
    final boats = units.where((u) => u.ownerID == playerId && u.isNaval).toList();
    return {
      for (final e in mines.entries)
        if (e.value == playerId ||
            boats.any((b) => mineKey(b.position) == e.key ||
                _adjacent(b.position, e.key)))
          e.key: e.value,
    };
  }

  static bool _adjacent(Position p, String key) {
    final parts = key.split(',');
    final x = int.parse(parts[0]), y = int.parse(parts[1]);
    return (p.x - x).abs() + (p.y - y).abs() <= 1;
  }

  /// Whether the unit is on board a boat (it then cannot act or be hit).
  bool isEmbarked(String unitId) {
    final c = cargo;
    if (c.isEmpty) return false;
    // The last map asked is kept aside: the same one is asked again and again.
    if (!identical(c, _lastCargo)) {
      _lastCargo = c;
      _lastAboard = _aboard[c] ??= {for (final l in c.values) ...l};
    }
    return _lastAboard.contains(unitId);
  }

  static Map<String, List<String>>? _lastCargo;
  static Set<String> _lastAboard = const {};

  /// Every passenger of a cargo map (those maps are never changed once a
  /// state holds them), instead of a look through all lists per question.
  static final Expando<Set<String>> _aboard = Expando();

  /// Drops cargo whose boat is gone (the passengers drown) and entries of
  /// units that no longer exist.
  GameState cleanedCargo() {
    if (cargo.isEmpty) return this;
    // Only the ids named in the cargo matter: collect which of them are alive.
    final ids = _aliveNamed();
    // Usually every boat and passenger is still there: nothing to drop.
    // The answer for a set of ids is kept: a set is only used again for the
    // same cargo map.
    if (!identical(ids, _allAliveOf)) {
      _allAliveOf = ids;
      _allAliveWas = _allAlive(ids);
    }
    if (_allAliveWas) return this;
    final lost = <String>{};
    final kept = <String, List<String>>{};
    for (final e in cargo.entries) {
      if (!ids.contains(e.key)) {
        lost.addAll(e.value);
      } else {
        final alive = e.value.where(ids.contains).toList();
        if (alive.isNotEmpty) kept[e.key] = alive;
      }
    }
    if (lost.isEmpty && kept.length == cargo.length &&
        kept.entries.every((e) => e.value.length == cargo[e.key]!.length)) {
      return this;
    }
    return copyWith(
      units: units.where((u) => !lost.contains(u.id)).toList(),
      cargo: kept,
    );
  }

  /// What [playerId] has researched and is researching.
  PlayerResearch researchOf(String playerId) {
    // Asked millions of times a game, about the same few players of the same
    // research map (a state's research is never changed): the last four answers
    // are kept, found by the identity of the id (the same string object as long
    // as it comes from the same player), else by what it says.
    final map = research;
    if (!identical(map, _researchMap)) {
      _researchMap = map;
      for (var k = 0; k < 4; k++) {
        _researchIds[k] = null;
      }
    } else {
      for (var k = 0; k < 4; k++) {
        if (identical(_researchIds[k], playerId)) return _researchValues[k];
      }
      for (var k = 0; k < 4; k++) {
        if (_researchIds[k] == playerId) return _researchValues[k];
      }
    }
    final value = map[playerId] ?? PlayerResearch.none;
    final k = _researchNext;
    _researchNext = (k + 1) & 3;
    _researchIds[k] = playerId;
    _researchValues[k] = value;
    return value;
  }

  static Map<String, PlayerResearch>? _researchMap;
  static final List<String?> _researchIds = List.filled(4, null);
  static final List<PlayerResearch> _researchValues = List.filled(4, PlayerResearch.none);
  static int _researchNext = 0;

  // Get units at position
  List<Unit> getUnitsAt(Position position) {
    return units.where((unit) => unit.position == position).toList();
  }

  // Get buildings at position (the first in list order, from the index of the buildings by tile)
  Building? getBuildingAt(Position position) => CombatRules.buildingAt(this, position);

  // Get units by ownerID
  List<Unit> getUnitsByOwner(String ownerID) {
    return units.where((unit) => unit.ownerID == ownerID).toList();
  }

  // Get buildings by ownerID
  List<Building> getBuildingsByOwner(String ownerID) {
    return buildings.where((building) => building.ownerID == ownerID).toList();
  }

  // Player management methods using PlayerManager
  List<String> getAllPlayerIDs() => playerManager.playerIds;
  bool hasPlayer(String playerID) => playerManager.hasPlayer(playerID);
  bool isAIPlayer(String playerID) => playerManager.isAIPlayer(playerID);
  bool isHumanPlayer(String playerID) => playerManager.isHumanPlayer(playerID);
  List<String> getHumanPlayers() => playerManager.humanPlayers.map((p) => p.id).toList();
  List<String> getAIPlayers() => playerManager.aiPlayers.map((p) => p.id).toList();
  int get playerCount => playerManager.playerCount;
  int get humanPlayerCount => playerManager.humanPlayerCount;
  int get aiPlayerCount => playerManager.aiPlayerCount;
  /// Always returns true as the game now only uses multiplayer mode
  bool get isMultiplayer => true;
  
  // ADDED: Mehrspielerzug-Management
  /// Wechselt zum nächsten Spieler
  GameState switchToNextPlayer() {
    final playerIds = playerManager.activePlayers.map((p) => p.id).toList();
    if (playerIds.isEmpty) return this;
    
    // Wenn kein aktueller Spieler gesetzt ist oder der aktuelle Spieler nicht mehr existiert,
    // setze den ersten Spieler als aktuell
    if (currentPlayerId.isEmpty || !playerIds.contains(currentPlayerId)) {
      return copyWith(currentPlayerId: playerIds[0]);
    }
    
    final currentIndex = playerIds.indexOf(currentPlayerId);
    final nextIndex = (currentIndex + 1) % playerIds.length;
    
    return copyWith(currentPlayerId: playerIds[nextIndex]);
  }
  
  /// Wechselt zu einem bestimmten Spieler
  GameState switchToPlayer(String playerId) {
    // Prüfe ob der Spieler existiert
    if (playerId.isEmpty || !hasPlayer(playerId)) {
      engineLog('Warnung: Versuch, zu ungültigem Spieler "$playerId" zu wechseln');
      return this;
    }
    return copyWith(currentPlayerId: playerId);
  }
  
  /// Prüft ob der aktuelle Spieler ein Mensch ist
  bool get isCurrentPlayerHuman => currentPlayerId.isNotEmpty && isHumanPlayer(currentPlayerId);
  
  /// Prüft ob der aktuelle Spieler KI ist
  bool get isCurrentPlayerAI => currentPlayerId.isNotEmpty && isAIPlayer(currentPlayerId);
  
  /// Holt den aktuellen Spieler
  Player? get currentPlayer => currentPlayerId.isNotEmpty ? playerManager.getPlayer(currentPlayerId) : null;
  
  /// Holt Einheiten des aktuellen Spielers
  List<Unit> get currentPlayerUnits => currentPlayerId.isNotEmpty ? getUnitsByOwner(currentPlayerId) : [];
  
  /// Holt Gebäude des aktuellen Spielers
  List<Building> get currentPlayerBuildings => currentPlayerId.isNotEmpty ? getBuildingsByOwner(currentPlayerId) : [];
  
  /// Holt Ressourcen des aktuellen Spielers
  ResourcesCollection get currentPlayerResources => 
      currentPlayerId.isNotEmpty ? getPlayerResources(currentPlayerId) : ResourcesCollection.initial();

  // ---- elimination and game over -------------------------------------------

  bool _hasCityOrSettler(String playerId) =>
      (_cityOwners[buildings] ??= {
        for (final b in buildings)
          if (b.type == BuildingType.cityCenter) b.ownerID,
      }).contains(playerId) ||
      _ownersOf(units).$2.contains(playerId);

  static final Expando<Set<String>> _cityOwners = Expando();

  /// How many rounds [playerId] has left to take a city when it has neither a
  /// city nor a settler (0: its time is up), or null when it is not in that
  /// position. A countdown for a captured capital that runs longer counts.
  int? roundsToTakeCity(String playerId) {
    if (homeless.isEmpty) return null; // nearly always: no need to hash the id
    final since = homeless[playerId];
    if (since == null || _hasCityOrSettler(playerId)) return null;
    var left = homelessLimit - (turn - since);
    final claim = CapitalRules.claimOf(this, playerId);
    if (claim != null) left = max(left, CapitalRules.roundsLeft(this, claim));
    return left < 0 ? 0 : left;
  }

  /// Every player at war with every other (for tests and scenarios; a normal
  /// game starts at peace).
  GameState withEveryoneAtWar() =>
      copyWith(diplomacy: diplomacy.copyWith(defaultStatus: DiplomaticStatus.war));

  /// The diplomacy of the round's end: pacts run out and old proposals lapse; units that stand on land they have no right to be
  /// on are moved out of it (see `TerritoryExpulsion`); diplomacy settles its deals and counts its
  /// incidents (see [DiplomacyRules.endOfRound]).
  GameState withDiplomacyAged() => DiplomacyRules.endOfRound(this);

  /// Events: effects that ran out end, the event of the new round starts.
  GameState withEventsAdvanced() => EventRules.endOfRound(this);

  /// The players without a city and a settler start (or stop) their count.
  GameState withHomelessTracked() {
    // A mission says itself what ends it; several of them have no city.
    if (turn < 2 || scenario?.objectives != null) return this;
    final next = {...homeless};
    for (final id in playerManager.playerIds) {
      if (_hasCityOrSettler(id)) {
        next.remove(id);
      } else {
        next.putIfAbsent(id, () => turn);
      }
    }
    return next.length == homeless.length && next.entries.every((e) => homeless[e.key] == e.value)
        ? this
        : copyWith(homeless: next);
  }

  /// Whether [playerId] has anything left that could get it back in: a city
  /// center, a barracks, a settler or a fighter.
  bool hasMeans(String playerId) =>
      _baseOwnersOf(buildings).contains(playerId) || _ownersOf(units).$1.contains(playerId);

  /// A player is eliminated when nothing is left that could get them back in:
  /// no city center, no settler, no barracks (which can still train soldiers)
  /// and no fighter (who can still take a city or building over); while its
  /// captured capital counts down, an ally that could take it back keeps it in
  /// (see `CapitalRules.keptIn`). Before the
  /// first round ends the start units may not exist yet, so nobody is
  /// eliminated then.
  bool isEliminated(String playerId) {
    // The scripted sides of a mission stay, with their buildings, also without units.
    if (scenario?.seats.containsKey(playerId) ?? false) return false;
    if (turn < 2 || !playerManager.hasPlayer(playerId)) return false;
    // As a player knows the game: whoever is in, even out of sight.
    final known = playersIn;
    if (known != null) return !known.contains(playerId);
    // Who gave up is out, whatever it still has (see `SurrenderRules`).
    if (playerManager.getPlayer(playerId)?.isActive == false) return true;
    if (roundsToTakeCity(playerId) == 0) return true;
    // Asked for every player after every command: the owners of a base and of
    // a settler or fighter are collected once per list instead of searching
    // the lists per player.
    final hasBase = _baseOwnersOf(buildings).contains(playerId);
    if (hasBase) return false;
    final hasUnit = _ownersOf(units).$1.contains(playerId);
    return !hasUnit && !CapitalRules.keptIn(this, playerId);
  }

  static bool _isFighter(Unit u) => u.type == UnitType.settler || u.isCombatUnit;

  /// The owners of a settler or fighter in [units], and the owners of a
  /// settler; kept per list, and taken over from the list last worked out
  /// when [units] only replaces a few units by units of the same owner and
  /// kind (a move, a hit).
  static (Set<String>, Set<String>) _ownersOf(List<Unit> units) {
    _ownersAsked = true;
    if (identical(units, _ownersList)) return _ownersFound!;
    // The last lists asked, in a ring (an expando's table grew with every
    // list and was rebuilt often); a list not among them is worked out again
    // (from the last one, mostly).
    final lists = _ownersRing;
    (Set<String>, Set<String>)? found;
    for (var i = 0; i < lists.length; i++) {
      if (identical(lists[i], units)) {
        found = _ownersRingFound[i];
        break;
      }
    }
    if (found == null) {
      found = _unitOwnersOf(units);
      final slot = _ownersRingNext = (_ownersRingNext + 1) & 7;
      lists[slot] = units;
      _ownersRingFound[slot] = found;
    }
    _ownersList = units;
    return _ownersFound = found;
  }

  static final List<List<Unit>?> _ownersRing = List.filled(8, null);
  static final List<(Set<String>, Set<String>)?> _ownersRingFound = List.filled(8, null);
  static int _ownersRingNext = 0;

  /// The list [_ownersOf] answered last, with its answer.
  static List<Unit>? _ownersList;
  static (Set<String>, Set<String>)? _ownersFound;


  static (Set<String>, Set<String>) _unitOwnersOf(List<Unit> units) {
    final last = _lastUnitOwners;
    if (last != null && (last.$1.length - units.length).abs() == 1) {
      // A unit more (trained) or less (it died): the owners follow from the one
      // that came or went.
      final owners = _ownersAfterOne(last.$1, last.$2, units);
      if (owners != null) {
        _lastUnitOwners = (units, owners);
        return owners;
      }
    }
    if (last != null && last.$1.length == units.length) {
      final before = last.$1;
      var same = true;
      final hint = ListChanges.between(before, units);
      for (var k = 0, count = hint?.length ?? units.length; k < count; k++) {
        final i = hint == null ? k : hint[k];
        final a = before[i], b = units[i];
        if (sameEntry(a, b)) continue;
        // However many changed (a stack that moved): the same owner and kind place by place give the same owners.
        if (a.ownerID != b.ownerID ||
            _isFighter(a) != _isFighter(b) ||
            (a.type == UnitType.settler) != (b.type == UnitType.settler)) {
          same = false;
          break;
        }
      }
      if (same) {
        _lastUnitOwners = (units, last.$2);
        return last.$2;
      }
    }
    final owners = (
      {
        for (final u in units)
          if (_isFighter(u)) u.ownerID,
      },
      {
        for (final u in units)
          if (u.type == UnitType.settler) u.ownerID,
      },
    );
    _lastUnitOwners = (units, owners);
    return owners;
  }

  static (List<Unit>, (Set<String>, Set<String>))? _lastUnitOwners;

  /// The owners of [now] (see [_unitOwnersOf]) when it is [before] with one
  /// unit added at the end or one taken out (every other entry the same
  /// object), worked out from the owners of [before]; null when that does not
  /// settle it. Owners keep their order of first appearance in the list.
  static (Set<String>, Set<String>)? _ownersAfterOne(
      List<Unit> before, (Set<String>, Set<String>) owners, List<Unit> now) {
    final Unit unit;
    if (now.length == before.length + 1) {
      for (var i = 0, n = before.length; i < n; i++) {
        if (!sameEntry(before[i], now[i])) return null;
      }
      unit = now[before.length];
      if (!_isFighter(unit)) return owners;
      final o = unit.ownerID;
      final fighters = owners.$1.contains(o) ? owners.$1 : ({...owners.$1, o});
      final settlers = unit.type != UnitType.settler || owners.$2.contains(o) ? owners.$2 : ({...owners.$2, o});
      return identical(fighters, owners.$1) && identical(settlers, owners.$2) ? owners : (fighters, settlers);
    }
    // One taken out, at the place noted by the rule that took it out.
    final at = removedAt(now, before);
    if (at < 0) return null;
    unit = before[at];
    if (!_isFighter(unit)) return owners;
    final o = unit.ownerID;
    var fighters = owners.$1, settlers = owners.$2;
    var stays = false, staysSettler = unit.type != UnitType.settler;
    for (var i = 0, n = now.length; i < n && !(stays && staysSettler); i++) {
      final u = now[i];
      if (u.ownerID != o) continue;
      if (!stays && _isFighter(u)) stays = true;
      if (!staysSettler && u.type == UnitType.settler) staysSettler = true;
    }
    if (!stays) fighters = {for (final x in fighters) if (x != o) x};
    if (!staysSettler) settlers = {for (final x in settlers) if (x != o) x};
    return identical(fighters, owners.$1) && identical(settlers, owners.$2) ? owners : (fighters, settlers);
  }

  /// The ids named in the cargo that belong to a unit, in list order. Kept
  /// from the last call when the cargo is the same and the units only differ
  /// by units replaced with units of the same ids (after every command).
  /// Whether every boat in the cargo and every passenger is in [ids] (and no
  /// boat is listed without passengers).
  bool _allAlive(Set<String> ids) {
    for (final e in cargo.entries) {
      if (e.value.isEmpty || !ids.contains(e.key)) return false;
      for (final id in e.value) {
        if (!ids.contains(id)) return false;
      }
    }
    return true;
  }

  Set<String> _aliveNamed() {
    final last = _lastAlive;
    if (last != null && identical(last.$1, cargo) && last.$2.length == units.length) {
      final before = last.$2;
      var same = true;
      final hint = ListChanges.between(before, units);
      for (var k = 0, count = hint?.length ?? units.length; k < count; k++) {
        final i = hint == null ? k : hint[k];
        if (sameEntry(before[i], units[i])) continue;
        if (before[i].id != units[i].id) {
          same = false;
          break;
        }
      }
      if (same) {
        _lastAlive = (cargo, units, last.$3);
        return last.$3;
      }
    } else if (last != null && identical(last.$1, cargo) && _oneMoreOrLessUnnamed(last.$2, units)) {
      // A unit trained or one fallen, and not one the cargo names.
      _lastAlive = (cargo, units, last.$3);
      return last.$3;
    }
    // The named ids that are in the list (only asked whether they are in
    // it): from the id index of the list when it is already there.
    final index = _idsAmong(units);
    final Set<String> ids;
    if (index != null) {
      ids = <String>{
        for (final id in cargo.keys)
          if (index.at(id) != null) id,
        for (final list in cargo.values)
          for (final id in list)
            if (index.at(id) != null) id,
      };
    } else {
      final named = {...cargo.keys, for (final list in cargo.values) ...list};
      ids = {
        for (final u in units)
          if (named.contains(u.id)) u.id,
      };
    }
    _lastAlive = (cargo, units, ids);
    return ids;
  }

  static (Map<String, List<String>>, List<Unit>, Set<String>)? _lastAlive;

  /// Whether [now] is [before] with one unit added at the end or one taken
  /// out, every other entry the same object, and the cargo does not name
  /// that unit's id.
  bool _oneMoreOrLessUnnamed(List<Unit> before, List<Unit> now) {
    final Unit odd;
    if (now.length == before.length + 1) {
      for (var i = 0; i < before.length; i++) {
        if (!sameEntry(before[i], now[i])) return false;
      }
      odd = now[before.length];
    } else if (now.length + 1 == before.length) {
      // The rule that took a unit out usually noted where (see [noteRemoved]): then the lists need no comparing.
      var k = removedAt(now, before);
      if (k < 0) {
        k = 0;
        while (k < now.length && sameEntry(before[k], now[k])) {
          k++;
        }
        for (var i = k; i < now.length; i++) {
          if (!sameEntry(before[i + 1], now[i])) return false;
        }
      }
      odd = before[k];
    } else {
      return false;
    }
    final id = odd.id;
    if (cargo.containsKey(id)) return false;
    for (final list in cargo.values) {
      if (list.contains(id)) return false;
    }
    return true;
  }
  static Set<String>? _allAliveOf;
  static bool _allAliveWas = false;

  /// The first unit with [id] in [units], or null. The ids are indexed once
  /// per list; a list made by replacing units with units of the same ids (a
  /// move, a hit, a new round) has the same ids at the same places and takes
  /// the index over.
  /// The places of the units with id [id] in [units], in list order: from the
  /// index when every id is in the list once (always in a game), else by a
  /// pass over the list.
  static List<int> placesOf(List<Unit> units, String id) {
    final ids = _idIndex(units);
    if (ids.unique) {
      final at = ids.at(id);
      return at == null ? const [] : [at];
    }
    return [
      for (var i = 0; i < units.length; i++)
        if (units[i].id == id) i,
    ];
  }

  static Unit? unitById(List<Unit> units, String id) {
    final at = _idIndex(units).at(id);
    return at == null ? null : units[at];
  }

  /// Notes that [copy] is [from] without the entry at [at] (a unit that died):
  /// the index of [copy] is then the one of [from] with that place taken out,
  /// instead of a new one built over the whole list.
  static void noteRemoved(List<Unit> copy, List<Unit> from, int at) {
    _removal = (copy, from, at);
  }

  static (List<Unit>, List<Unit>, int)? _removal;

  /// The place [copy] took out of [from], when that was the last removal
  /// noted (see [noteRemoved]); -1 when not known.
  static int removedAt(List<Object?> copy, List<Object?> from) {
    final r = _removal;
    return r != null && identical(r.$1, copy) && identical(r.$2, from) ? r.$3 : -1;
  }

  static _Ids _idIndex(List<Unit> units) {
    // The list asked last first: most questions are about the latest list.
    final recent = _lastIds;
    if (recent != null && identical(recent.$1, units)) return recent.$2;
    final known = _idsAmong(units);
    if (known != null) return known;
    // The list worked from: the last one asked, or else the latest one kept
    // of about the same length (questions about a what-if copy of the game
    // with other units come in between).
    var last = _lastIds;
    if (last == null || (last.$1.length - units.length).abs() > 1) last = _idsNear(units.length) ?? last;
    _Ids? ids;
    if (last != null && last.$1.length == units.length) {
      final before = last.$1;
      ids = last.$2;
      final hint = ListChanges.between(before, units);
      for (var k = 0, count = hint?.length ?? units.length; k < count; k++) {
        final i = hint == null ? k : hint[k];
        if (sameEntry(before[i], units[i])) continue;
        if (before[i].id != units[i].id) {
          ids = null;
          break;
        }
      }
    }
    // One unit more at the end (one trained): the index of the list before,
    // with the new id noted.
    if (ids == null && last != null && units.length == last.$1.length + 1) {
      final before = last.$1, from = last.$2;
      if (from.unique && from.steps.length < 32) {
        var same = true;
        for (var i = 0; i < before.length; i++) {
          if (!sameEntry(before[i], units[i]) && before[i].id != units[i].id) {
            same = false;
            break;
          }
        }
        final id = units[before.length].id;
        if (same && !from.everHeld(id)) ids = from.withAdded(id, before.length);
      }
    }
    final removal = _removal;
    if (ids == null && removal != null && identical(removal.$1, units)) {
      final from = _idsAmong(removal.$2);
      if (from != null && from.unique && from.steps.length < 32) ids = from.withRemoved(removal.$3);
    }
    if (ids == null) {
      // The first place of each id: filled from the back, the first place is
      // written last (the index is only looked up, its order is never read).
      final index = IdTable(units.length);
      for (var i = units.length - 1; i >= 0; i--) {
        index.put(units[i].id, i);
      }
      ids = _Ids(index, const [], const [], index.length == units.length);
    }
    _lastIds = (units, ids);
    final slot = _idsNext = (_idsNext + 1) & 7;
    _idsLists[slot] = units;
    _idsKept[slot] = ids;
    return ids;
  }

  /// The latest list kept whose length differs from [length] by one at most,
  /// with its index.
  static (List<Unit>, _Ids)? _idsNear(int length) {
    for (var k = 0; k < 8; k++) {
      final slot = (_idsNext - k) & 7;
      final list = _idsLists[slot];
      if (list != null && (list.length - length).abs() <= 1) return (list, _idsKept[slot]!);
    }
    return null;
  }

  /// The index of [units] if it is one of the last lists indexed.
  static _Ids? _idsAmong(List<Unit> units) {
    final lists = _idsLists;
    for (var i = 0; i < lists.length; i++) {
      if (identical(lists[i], units)) return _idsKept[i];
    }
    return null;
  }

  /// The last lists indexed, in a ring (an expando's table grew with every
  /// list and was rebuilt often); a list not among them is indexed again.
  static final List<List<Unit>?> _idsLists = List.filled(8, null);
  static final List<_Ids?> _idsKept = List.filled(8, null);
  static int _idsNext = 0;

  static (List<Unit>, _Ids)? _lastIds;

  /// Whether every id is in [units] once, when that is already known for this
  /// very list (no index is made for the question); false when not known.
  static bool idsKnownUnique(List<Unit> units) {
    final recent = _lastIds;
    if (recent != null && identical(recent.$1, units)) return recent.$2.unique;
    final known = _idsAmong(units);
    return known != null && known.unique;
  }

  /// Owners of a city or barracks, per list of buildings; owners of a settler
  /// or fighter, per list of units (a state's lists are never changed).
  static final Expando<Set<String>> _baseOwners = Expando();

  /// The list [_baseOwnersOf] answered last, checked before the expando.
  static List<Building>? _baseList;
  static Set<String>? _baseFound;

  static Set<String> _baseOwnersOf(List<Building> buildings) {
    if (identical(buildings, _baseList)) return _baseFound!;
    final last = _baseList, lastFound = _baseFound;
    _baseList = buildings;
    // A building that only changed otherwise (an upgrade, a unit in training),
    // or one added at the end, leaves the owners of a base as they were.
    if (last != null && lastFound != null && _sameBaseOwners(last, buildings, lastFound)) {
      return _baseFound = lastFound;
    }
    return _baseFound = _baseOwners[buildings] ??= {
      for (final b in buildings)
        if (_isBase(b)) b.ownerID,
    };
  }

  static bool _isBase(Building b) => b.type == BuildingType.cityCenter || b.type == BuildingType.barracks;

  /// Whether [now] has the base owners [found] of [before]: the same list but
  /// for entries replaced by ones of the same owner that are a base exactly
  /// when those were, or with one entry added at the end that is no base or
  /// whose owner has one already.
  static bool _sameBaseOwners(List<Building> before, List<Building> now, Set<String> found) {
    if (now.length == before.length + 1) {
      for (var i = 0; i < before.length; i++) {
        if (!sameEntry(before[i], now[i])) return false;
      }
      final added = now[before.length];
      return !_isBase(added) || found.contains(added.ownerID);
    }
    if (now.length != before.length) return false;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      final base = _isBase(a);
      if (base != _isBase(b) || base && a.ownerID != b.ownerID) return false;
    }
    return true;
  }

  /// Players that are still in the game.
  List<String> get activePlayerIds =>
      playerManager.playerIds.where((id) => !isEliminated(id)).toList();

  /// The game ends when at most one player is left, or when no human is left
  /// (so a defeated human is not stuck in a game that keeps running).
  bool get isGameOver {
    final mission = scenario?.objectives;
    if (mission != null) return mission.verdict != null;
    if (turn < 2 || playerManager.playerCount < 2) return false;
    // Asked before every command. The answer depends on the round, the
    // players (who they are and whether human), the homeless counts, the
    // diplomacy, the buildings, the captured capitals and, if they were asked, the owners of
    // settlers and fighters only: while those are the same (a move, a hit, a
    // harvest), the last answer is still right.
    final last = _lastGameOver;
    if (last != null &&
        last.$1 == turn &&
        identical(last.$8, research) && last.$9 == researchVictory &&
        identical(last.$10, capitalClaims) &&
        identical(last.$3, homeless) &&
        identical(last.$4, diplomacy) &&
        identical(last.$5, buildings) &&
        last.$2.sameRoster(playerManager) &&
        (last.$6 == null || identical(last.$6, _ownersOf(units)))) {
      return last.$7;
    }
    _ownersAsked = false;
    if (measure) gameOverRuns++;
    final over = _gameOver();
    final owners = _ownersAsked ? _ownersOf(units) : null;
    _lastGameOver =
        (turn, playerManager, homeless, diplomacy, buildings, owners, over, research, researchVictory, capitalClaims);
    return over;
  }

  static (
    int,
    PlayerManager,
    Map<String, int>,
    Diplomacy,
    List<Building>,
    (Set<String>, Set<String>)?,
    bool,
    Map<String, PlayerResearch>,
    bool,
    List<CapitalClaim>
  )? _lastGameOver;

  /// A work counter of the performance gate (arsenal concept N-02), counted only while [measure] is on (a tool
  /// switches it on): how often [isGameOver] was worked out, that is, how often its last-value cache missed.
  static bool measure = false;
  static int gameOverRuns = 0;

  /// Set when the owners of settlers and fighters are asked for.
  static bool _ownersAsked = false;

  bool _gameOver() => _conquestOver() ||
      (researchVictory &&
          research.values.any((r) => r.completed.contains(ResearchRules.victoryTech)) &&
          ResearchRules.victors(this).isNotEmpty);

  VictoryKind? get victoryKind => !isGameOver
      ? null
      : scenario?.objectives != null
          ? VictoryKind.mission
          : _conquestOver()
              ? VictoryKind.conquest
              : VictoryKind.research;

  bool _conquestOver() {
    // The players still in are counted without building the list, and the
    // alliance of the first one is kept per diplomacy (which is never changed).
    final ids = playerManager.playerIds;
    String? first;
    var active = 0;
    for (final id in ids) {
      if (isEliminated(id)) continue;
      active++;
      first ??= id;
    }
    if (active <= 1) return true;
    // One alliance left: it wins together.
    final group = (_groups[diplomacy] ??= {})[first!] ??= diplomacy.groupOf(first);
    var oneGroup = true;
    for (final id in ids) {
      if (!group.contains(id) && !isEliminated(id)) {
        oneGroup = false;
        break;
      }
    }
    if (oneGroup) return true;
    final humans = playerManager.humanPlayers;
    return humans.isNotEmpty && humans.every((h) => isEliminated(h.id));
  }

  static final Expando<Map<String, Set<String>>> _groups = Expando();

  /// The last player standing, or null while the game goes on (or on a draw).
  String? get winnerId {
    final active = winnerIds;
    return active.length == 1 ? active.first : null;
  }

  /// Everybody who has won: the last player, or the last alliance together.
  List<String> get winnerIds {
    if (!isGameOver) return const [];
    final mission = scenario?.objectives;
    if (mission != null) return mission.verdict!.won ? [mission.side] : const [];
    if (!_conquestOver()) return ResearchRules.victors(this);
    final active = activePlayerIds;
    if (active.length <= 1) return active;
    return diplomacy.groupOf(active.first).containsAll(active) ? active : const [];
  }

  /// Removes everything that belongs to eliminated players.
  GameState withoutEliminatedAssets() {
    final out = playerManager.playerIds.where(isEliminated).toSet();
    if (out.isEmpty) return this;
    return copyWith(
      units: units.where((u) => !out.contains(u.ownerID)).toList(),
      buildings: buildings.where((b) => !out.contains(b.ownerID)).toList(),
      patrols: patrols.any((p) => out.contains(p.ownerId)) ? [for (final p in patrols) if (!out.contains(p.ownerId)) p] : null,
      reveals: reveals.any((r) => out.contains(r.playerId)) ? [for (final r in reveals) if (!out.contains(r.playerId)) r] : null,
    );
  }

  // Next turn
  GameState nextTurn() {
    // Collect resources for all players
    var s = this;
    for (final playerID in playerManager.playerIds) {
      final current = getPlayerResources(playerID);
      s = s.updatePlayerResources(playerID, collectResourcesForPlayer(playerID, current));
    }

    // The units eat; without food they starve.
    s = UpkeepRules.apply(s);

    // Research moves on a round; without a library knowledge is lost.
    s = ResearchRules.advance(s);

    // Wounded units recover next to their cities, then everyone gets the
    // action points back.
    final raining = s.events.effects.any((e) => e.kind == EventKind.plague);
    final zones = HealZones.of(s);
    // Asked before the orders are given back: who flew is not repaired.
    final flown = AirRules.flown(s);
    final newUnits = HealingRules.heal(s._resetUnitActions(), zones.zoneOf,
        fractionFor: (owner) => ResearchRules.healFraction(s, owner),
        healsAnywhere: (owner) => ResearchRules.healsAnywhere(s, owner),
        // A plague (events): no recovery away from cities, more in a city with housing.
        blocked: raining ? (u) => EventRules.healBlocked(s, u, zones) : null,
        bonusFor: raining ? (u) => EventRules.healBonus(s, u) : null);

    // Buildings set to repair themselves take their tenth of health as the
    // new round begins: that is the round's repair (no second one by hand).
    return BuildRules.autoRepairAll(AirRules.endOfRound(s.copyWith(units: newUnits, turn: turn + 1, shotsUsed: const {}), flown: flown))
        .cleanedCargo()
        .withHomelessTracked()
        .withDiplomacyAged()
        .withEventsAdvanced();
  }

  /// The region layer of this game: the countries, provinces or tribes of its map and their cities' real names,
  /// or null when the game has none (the free game). The layer the scenario names; interim, for a game without a
  /// [scenario] on the map of Europe (a save from before the scenario was kept in the state): the countries of today.
  RegionLayer? get regionLayer {
    final named = scenario?.regions;
    if (named != null) return Maps.layerOf(named);
    final mapId = map.mapId;
    final layerId = mapId == null ? null : Maps.defaultLayerOf(mapId);
    return layerId == null ? null : Maps.layerOf(layerId);
  }

  /// [buildings] without the one of id [id] (ids are unique within a list), in a new list.
  List<Building> _without(String id) {
    final out = buildings.sublist(0);
    final at = RuleLookup.placeOfBuilding(buildings, id);
    if (at >= 0) out.removeAt(at);
    return out;
  }

  /// Removes a destroyed building and frees its tile.
  GameState withoutBuilding(Building building) {
    final tile = map.getTile(building.position);
    return copyWith(
      buildings: _without(building.id),
      map: map.withTile(tile.copyWith(hasBuilding: false)),
    );
  }

  // Collect resources for a specific player
  ResourcesCollection collectResourcesForPlayer(String playerID, ResourcesCollection currentResources) {
    // Research and bonus buildings raise the output of farms, camps and mines.
    final food = ResearchRules.yieldMultiplier(this, playerID, YieldKind.food);
    final wood = ResearchRules.yieldMultiplier(this, playerID, YieldKind.wood);
    final minerals = ResearchRules.yieldMultiplier(this, playerID, YieldKind.minerals);

    // The amounts after each building's yield, added one after another as
    // [ResourcesCollection.add] would, in the order the types were first
    // added; the collection is made once at the end.
    final have = currentResources.resources;
    final totals = <ResourceType, int>{};
    void add(ResourceType type, int amount) {
      totals[type] = Resource.saturatingAdd(totals[type] ?? have[type]?.amount ?? 0, amount);
    }

    // Farms, camps and mines in the countryside of a city yield more (see
    // CityArea.countrysideBonus).
    final area = CityArea.of(this);
    for (final building in BuildingsByOwner.of(buildings, playerID)) {
      if (building is Farm) {
        final c = area.countrysideBonus(playerID, building.position);
        final yielded = (building.foodPerTurn * (food + c)).round();
        // Weather (events) is a factor on the finished yield, not on the multiplier.
        add(ResourceType.food,
            !events.touchesFood ? yielded : (yielded * EventRules.foodFactor(this, playerID, building.position)).round());
      } else if (building is Mine) {
        final c = area.countrysideBonus(playerID, building.position);
        add(ResourceType.stone, (building.stonePerTurn * (minerals + c)).round());
        add(ResourceType.iron, (building.ironPerTurn * (minerals + c)).round());
      } else if (building is LumberCamp) {
        final c = area.countrysideBonus(playerID, building.position);
        add(ResourceType.wood, (building.woodPerTurn * (wood + c)).round());
      }
    }
    if (totals.isEmpty) return currentResources;
    final out = Map<ResourceType, Resource>.from(have);
    totals.forEach((type, amount) => out[type] = Resource(type: type, amount: amount));
    return ResourcesCollection(resources: out);
  }

  // Reset unit actions for new turn
  List<Unit> _resetUnitActions() {
    return units.map((unit) => unit.resetActions()).toList();
  }

  // Helper to create the right building type
  Building createBuilding(BuildingType type, Position position, {required String ownerID}) {
    switch (type) {
      case BuildingType.cityCenter:
        return CityCenter.create(position, ownerID: ownerID);
      case BuildingType.farm:
        return Farm.create(position, ownerID: ownerID);
      case BuildingType.mine:
        return Mine.create(position, ownerID: ownerID);
      case BuildingType.lumberCamp:
        return LumberCamp.create(position, ownerID: ownerID);
      case BuildingType.warehouse:
        return Warehouse.create(position, ownerID: ownerID);
      case BuildingType.barracks:
        return Barracks.create(position, ownerID: ownerID);
      case BuildingType.defensiveTower:
        return DefensiveTower.create(position, ownerID: ownerID);
      case BuildingType.wall:
        return Wall.create(position, ownerID: ownerID);
      case BuildingType.library:
        return Library.create(position, ownerID: ownerID);
      case BuildingType.university:
        return University.create(position, ownerID: ownerID);
      case BuildingType.sawmill:
        return Sawmill.create(position, ownerID: ownerID);
      case BuildingType.mill:
        return Mill.create(position, ownerID: ownerID);
      case BuildingType.masonsLodge:
        return MasonsLodge.create(position, ownerID: ownerID);
      case BuildingType.market:
        return Market.create(position, ownerID: ownerID);
      case BuildingType.fortress:
        return Fortress.create(position, ownerID: ownerID);
      case BuildingType.harbour:
        return Harbour.create(position, ownerID: ownerID);
      case BuildingType.dam:
        return Dam.create(position, ownerID: ownerID);
      case BuildingType.airfield:
        return Airfield.create(position, ownerID: ownerID);
      case BuildingType.flakTower:
        return FlakTower.create(position, ownerID: ownerID);
      case BuildingType.missileSilo:
        return MissileSilo.create(position, ownerID: ownerID);
      case BuildingType.housing:
      case BuildingType.greatLibrary:
      case BuildingType.arena:
      case BuildingType.granary:
      case BuildingType.lighthouse:
      case BuildingType.manhattanProject:
      case BuildingType.missileDefence:
      case BuildingType.dataCentre:
      case BuildingType.spaceCentre:
      case BuildingType.laserDefence:
        return CityBuilding.create(type, position, ownerID: ownerID);
    }
  }

  // Helper to create the right unit type using the UnitFactory
  Unit createUnit(UnitType type, Position position, {required String ownerID}) {
    return UnitFactory.createUnit(type, position, ownerID: ownerID);
  }

  // Player management methods that modify state
  GameState addPlayer(String playerID, String playerName) {
    try {
      final updatedPlayerManager = playerManager.addHumanPlayer(
        id: playerID,
        name: playerName,
      );
      return copyWith(playerManager: updatedPlayerManager);
    } catch (e) {
      return this; // Player already exists
    }
  }
  
  GameState removePlayer(String playerID) {
    final updatedPlayerManager = playerManager.removePlayer(playerID);
    
    // Remove all units and buildings owned by this player
    final remainingUnits = units.where((unit) => unit.ownerID != playerID).toList();
    final remainingBuildings = buildings.where((building) => building.ownerID != playerID).toList();
    
    return copyWith(
      playerManager: updatedPlayerManager,
      units: remainingUnits,
      buildings: remainingBuildings,
    );
  }
  
  GameState addAIPlayer(String aiID, String aiName) {
    try {
      final updatedPlayerManager = playerManager.addAIPlayer(
        id: aiID,
        name: aiName,
      );
      return copyWith(playerManager: updatedPlayerManager);
    } catch (e) {
      return this; // Player already exists
    }
  }

  GameState addMultipleAIPlayers(int count, {String namePrefix = 'AI Player'}) {
    final updatedPlayerManager = playerManager.addMultipleAIPlayers(count, namePrefix: namePrefix);
    return copyWith(playerManager: updatedPlayerManager);
  }
  
  // Get resources for a specific player
  ResourcesCollection getPlayerResources(String playerID) {
    final player = playerManager.getPlayer(playerID);
    return player?.resources ?? ResourcesCollection.initial();
  }
  
  // Update player resources
  GameState updatePlayerResources(String playerID, ResourcesCollection newResources) {
    try {
      final updatedPlayerManager = playerManager.updatePlayerResources(playerID, newResources);
      
      // Also update legacy resources if it's the main player
      final updatedLegacyResources = playerID == 'player' ? newResources : resources;
      
      return copyWith(
        playerManager: updatedPlayerManager,
        resources: updatedLegacyResources,
      );
    } catch (e) {
      return this; // Player not found
    }
  }
  
  // Check if player owns any units
  bool playerHasUnits(String playerID) {
    return units.any((unit) => unit.ownerID == playerID);
  }
  
  // Check if player owns any buildings
  bool playerHasBuildings(String playerID) {
    return buildings.any((building) => building.ownerID == playerID);
  }
  
  // Check if player is still active (has units or buildings)
  bool isPlayerActive(String playerID) {
    return playerHasUnits(playerID) || playerHasBuildings(playerID);
  }
  
  // Get all active players (those with units or buildings)
  List<String> getActivePlayers() {
    return playerManager.playerIds.where((playerID) => isPlayerActive(playerID)).toList();
  }
  
  // Remove inactive players (no units or buildings)
  GameState removeInactivePlayers() {
    final inactivePlayers = playerManager.playerIds
        .where((playerID) => !isPlayerActive(playerID))
        .toList();
    
    GameState newState = this;
    for (final playerID in inactivePlayers) {
      newState = newState.removePlayer(playerID);
    }
    
    return newState;
  }
  
  // Get player statistics
  Map<String, Map<String, dynamic>> getPlayerStatistics() {
    final baseStats = playerManager.getPlayerStatistics();
    
    // Add game-specific statistics
    for (final playerID in playerManager.playerIds) {
      baseStats[playerID] = {
        ...baseStats[playerID]!,
        'units': getUnitsByOwner(playerID).length,
        'buildings': getBuildingsByOwner(playerID).length,
        'settlements': getBuildingsByOwner(playerID)
            .where((building) => building.type == BuildingType.cityCenter)
            .length,
      };
    }
    
    return baseStats;
  }

  // Serialization methods
  /// [withMap] false leaves out the map, [withView] false the camera, who
  /// is selected and the statistics' [history] (a checksum of the game needs
  /// none of them). [withFogMemory] false leaves out the last key, `fogMemory`
  /// (the checksum adds it from the kept texts of the buildings).
  Map<String, dynamic> toJson(
      {bool withMap = true, bool withView = true, bool withUnits = true, bool withBuildings = true, bool withFogMemory = true}) {
    return {
      if (withMap) 'map': map.toJson(),
      if (withUnits) 'units': units.map((unit) => unit.toJson()).toList(),
      if (withBuildings) 'buildings': buildings.map((building) => building.toJson()).toList(),
      'resources': resources.toJson(),
      if (withView) 'cameraPosition': cameraPosition.toJson(),
      'turn': turn,
      'playerManager': playerManager.toJson(),
      if (withView) 'currentPlayerId': currentPlayerId,
      'research': {for (final e in research.entries) e.key: e.value.toJson()},
      'cargo': {for (final e in cargo.entries) e.key: e.value},
      'mines': mines,
      'aiLevels': aiLevels,
      'homeless': homeless,
      if (capitals.isNotEmpty) 'capitals': capitals,
      if (capitalMoved.isNotEmpty) 'capitalMoved': capitalMoved,
      if (capitalClaims.isNotEmpty) 'capitalClaims': [for (final c in capitalClaims) c.toJson()],
      if (capitalsLost.isNotEmpty) 'capitalsLost': capitalsLost,
      if (capitalEra.isNotEmpty) 'capitalEra': capitalEra,
      if (repaired.isNotEmpty) 'repaired': repaired,
      if (autoRepair.isNotEmpty) 'autoRepair': autoRepair.toList()..sort(),
      if (patrols.isNotEmpty) 'patrols': [for (final p in patrols) p.toJson()],
      if (reveals.isNotEmpty) 'reveals': [for (final r in reveals) r.toJson()],
      if (shotsUsed.isNotEmpty) 'shotsUsed': shotsUsed,
      'diplomacy': diplomacy.toJson(),
      if (withView && history.isNotEmpty) 'history': [for (final r in history) r.toJson()],
      // Only in games with fog of war, so other games stay as they were.
      if (fogOfWar) 'fogOfWar': true,
      if (cityGap > 0) 'cityGap': cityGap,
      if (!researchVictory) 'researchVictory': false,
      if (eventFrequency.isOn) 'eventFrequency': eventFrequency.name,
      if (skyFrequency.isOn) 'skyFrequency': skyFrequency.name,
      if (!events.isEmpty || (withView && (events.log.isNotEmpty || events.promotions.isNotEmpty || events.captures.isNotEmpty || events.expulsions.isNotEmpty || events.capitalNews.isNotEmpty || events.airFlights.isNotEmpty || events.airNoBase.isNotEmpty))) 'events': events.toJson(withLog: withView),
      if (scenario != null) 'scenario': scenario!.toJson(),
      if (aiStyles.isNotEmpty) 'aiStyles': {for (final k in (aiStyles.keys.toList()..sort())) k: aiStyles[k]},
      if (withFogMemory && fogOfWar && fogMemory.values.any((m) => !m.isEmpty))
        'fogMemory': {
          for (final e in fogMemory.entries)
            if (!e.value.isEmpty) e.key: e.value.toJson(),
        },
    };
  }
  
  // Deserialization from JSON
  /// The scenario of a saved game; a mission that is not registered (or has no such stage) throws.
  static ScenarioState? _scenarioFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final scenario = ScenarioState.fromJson(json);
    final mission = scenario.objectives;
    if (mission != null) ObjectiveLibrary.of(scenario.id, stage: mission.stage);
    return scenario;
  }

  /// A saved game. The cities of a save from before they carried their names get the names they showed (see [CityNames]).
  factory GameState.fromJson(Map<String, dynamic> json) => CityNames.assign(GameState._read(json));

  factory GameState._read(Map<String, dynamic> json) {
    return GameState(
      map: TileMap.fromJson(json['map']),
      units: (json['units'] as List<dynamic>)
          .map((unitJson) => UnitFactory.fromJson(unitJson))
          .toList(),
      buildings: (json['buildings'] as List<dynamic>)
          .map((buildingJson) => _deserializeBuilding(buildingJson))
          .toList(),
      resources: ResourcesCollection.fromJson(json['resources']),
      cameraPosition: Position.fromJson(json['cameraPosition']),
      turn: json['turn'],
      playerManager: json['playerManager'] != null 
          ? PlayerManager.fromJson(json['playerManager'])
          : PlayerManager.withDefaultPlayer(),
      currentPlayerId: json['currentPlayerId'] ?? 'player',
      research: {
        for (final e in (json['research'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: PlayerResearch.fromJson(e.value as Map<String, dynamic>),
      },
      cargo: {
        for (final e in (json['cargo'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: (e.value as List<dynamic>).cast<String>(),
      },
      mines: {
        for (final e in (json['mines'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as String,
      },
      aiLevels: {
        for (final e in (json['aiLevels'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as String,
      },
      diplomacy: Diplomacy.fromJson(json['diplomacy'] as Map<String, dynamic>?),
      homeless: {
        for (final e in (json['homeless'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as int,
      },
      capitals: {
        for (final e in (json['capitals'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as String,
      },
      capitalMoved: {
        for (final e in (json['capitalMoved'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as int,
      },
      capitalClaims: [
        for (final c in (json['capitalClaims'] as List<dynamic>? ?? const []))
          CapitalClaim.fromJson(c as Map<String, dynamic>),
      ],
      capitalsLost: {
        for (final e in (json['capitalsLost'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as int,
      },
      capitalEra: {
        for (final e in (json['capitalEra'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as int,
      },
      repaired: {
        for (final e in (json['repaired'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: e.value as int,
      },
      autoRepair: {for (final id in (json['autoRepair'] as List<dynamic>? ?? const [])) id as String},
      patrols: [for (final p in (json['patrols'] as List<dynamic>? ?? const [])) Patrol.fromJson(p as Map<String, dynamic>)],
      reveals: [for (final r in (json['reveals'] as List<dynamic>? ?? const [])) Reveal.fromJson(r as Map<String, dynamic>)],
      shotsUsed: {for (final e in (json['shotsUsed'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as int},
      history: [
        for (final r in (json['history'] as List<dynamic>? ?? const []))
          RoundStats.fromJson(r as Map<String, dynamic>),
      ],
      fogOfWar: json['fogOfWar'] == true,
      cityGap: json['cityGap'] as int? ?? 0,
      researchVictory: json['researchVictory'] != false,
      eventFrequency: EventFrequency.values.firstWhere((e) => e.name == json['eventFrequency'], orElse: () => EventFrequency.off),
      skyFrequency: EventFrequency.values.firstWhere((e) => e.name == json['skyFrequency'], orElse: () => EventFrequency.off),
      events: GameEvents.fromJson(json['events'] as Map<String, dynamic>?),
      fogMemory: {
        for (final e in (json['fogMemory'] as Map<String, dynamic>? ?? const {}).entries)
          e.key: FogMemory.fromJson(e.value as Map<String, dynamic>?, _deserializeBuilding),
      },
      scenario: _scenarioFromJson(json['scenario'] as Map<String, dynamic>?),
      aiStyles: {for (final e in (json['aiStyles'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String},
    );
  }

  /// A building from its JSON (as [toJson] writes them).
  static Building buildingFromJson(Map<String, dynamic> json) => _deserializeBuilding(json);

  // Helper for deserializing buildings
  static Building _deserializeBuilding(Map<String, dynamic> json) {
    // Production values and similar stats are not stored: they follow from the
    // building type and level. Replaying the upgrades restores them exactly
    // (and repairs older saves where they had been reset to level 1).
    final level = (json['level'] as int?) ?? 1;
    var built = _buildFromJson(json).copyWith(level: 1);
    for (var l = 1; l < level; l++) {
      built = built.upgrade();
    }
    final max = json['maxHealth'] as int?;
    final current = json['currentHealth'] as int?;
    if (max == null && current == null) return built; // older saves
    return built.copyWith(maxHealth: max, currentHealth: current);
  }

  static Building _buildFromJson(Map<String, dynamic> json) {
    final typeString = json['type'];
    BuildingType? buildingType;
    
    for (final type in BuildingType.values) {
      if (type.name == typeString) {
        buildingType = type;
        break;
      }
    }
    
    if (buildingType == null) {
      throw Exception('Unknown building type: $typeString');
    }
    
    final position = Position.fromJson(json['position']);
    final id = json['id'];
    final level = json['level'] ?? 1;
    final ownerID = json['ownerID'] ?? 'player'; // Fallback für alte Speicherstände
    
    // Create the specific building type based on the type
    switch (buildingType) {
      case BuildingType.cityCenter:
        return CityCenter.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level, cityName: json['cityName'] as String?);
      case BuildingType.farm:
        return Farm.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.mine:
        // A mine on iron pays other yields than one on stone: the saved flag says which it was.
        return Mine.create(position, isIronMine: json['ironMine'] == true, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.lumberCamp:
        return LumberCamp.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.warehouse:
        return Warehouse.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.barracks:
        return Barracks.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.defensiveTower:
        return DefensiveTower.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.wall:
        return Wall.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.library:
        return Library.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.university:
        return University.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.sawmill:
        return Sawmill.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.mill:
        return Mill.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.masonsLodge:
        return MasonsLodge.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.market:
        return Market.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.fortress:
        return Fortress.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.harbour:
        return Harbour.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.dam:
        return Dam.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.airfield:
        return Airfield.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.flakTower:
        return FlakTower.create(position, ownerID: ownerID)
            .copyWith(id: id, level: level);
      case BuildingType.missileSilo:
        return MissileSilo(id: id, position: position, ownerID: ownerID, level: level);
      case BuildingType.housing:
      case BuildingType.greatLibrary:
      case BuildingType.arena:
      case BuildingType.granary:
      case BuildingType.lighthouse:
      case BuildingType.manhattanProject:
      case BuildingType.missileDefence:
      case BuildingType.dataCentre:
      case BuildingType.spaceCentre:
      case BuildingType.laserDefence:
        return CityBuilding.create(buildingType, position, ownerID: ownerID)
            .copyWith(id: id, level: level);
    }
  }

  @override
  List<Object?> get props => [
    map,
    units,
    buildings,
    resources,
    cameraPosition,
    turn,
    playerManager,
    currentPlayerId, // ADDED: Aktueller Spieler
    research,
    cargo,
    mines,
    aiLevels,
    homeless,
    capitals,
    capitalMoved,
    capitalClaims,
    capitalsLost,
    capitalEra,
    repaired,
    autoRepair,
    diplomacy,
    history,
    fogOfWar,
    cityGap,
    researchVictory,
    eventFrequency,
    skyFrequency,
    events,
    fogMemory,
    scenario,
    aiStyles,
    patrols,
    reveals,
    shotsUsed,
  ];
}

/// The place of each id in a list of units: [index] over an earlier list,
/// followed by [steps] one after the other: a place taken out (a value of 0
/// or more), or an id added at the end (-1, its id in [added] in the same
/// order). [unique]: every id is in the list once.
final class _Ids {
  final IdTable index;
  final List<int> steps;
  final List<String> added;
  final bool unique;
  _Ids(this.index, this.steps, this.added, this.unique);

  /// Whether [id] was in any of the lists this index followed.
  bool everHeld(String id) => index.containsKey(id) || added.contains(id);

  _Ids withRemoved(int at) => _Ids(index, [...steps, at], added, true);

  _Ids withAdded(String id, int at) => _Ids(index, [...steps, -1 - at], [...added, id], true);

  int? at(String id) {
    final first = index.get(id);
    int? at = first < 0 ? null : first;
    var from = 0;
    if (at == null) {
      // An id added on the way: its place then, moved by the steps after.
      var a = 0;
      for (var j = 0; j < steps.length && at == null; j++) {
        if (steps[j] >= 0) continue;
        if (added[a++] == id) {
          at = -1 - steps[j];
          from = j + 1;
        }
      }
      if (at == null) return null;
    }
    for (var j = from; j < steps.length; j++) {
      final r = steps[j];
      if (r < 0) continue; // an id added at the end moves no one
      if (at == r) return null;
      if (at! > r) at--;
    }
    return at;
  }
}
