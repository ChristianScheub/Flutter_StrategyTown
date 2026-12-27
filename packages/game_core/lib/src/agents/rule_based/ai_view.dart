import '../../rules/air/air_patrols.dart';
import '../../rules/air/air_bases.dart';
import '../../models/same_entry.dart';
import 'package:equatable/equatable.dart';
import 'dart:math' show max, min;
import '../../rules/rule_helpers.dart';
import '../../rules/capital_rules.dart';
import 'ai_plan.dart';
import '../../models/buildings/buildings_by_owner.dart';
import '../../models/list_changes.dart';
import 'dart:typed_data';

import '../../models/buildings/building.dart';
import '../../models/combat/combat_role.dart';
import '../../models/buildings/defensive_tower.dart';
import '../../models/buildings/wall.dart';
import '../../models/game/diplomacy.dart';
import '../../rules/combat_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/territory.dart';
import '../../rules/diplomacy_rules.dart';
import '../../models/game/game_state.dart';
import '../../models/game/type_counts.dart';
import '../../models/game/player_manager.dart';
import '../../models/research/player_research.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/path_finder.dart';
import '../../rules/mastery_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/terrain_events.dart';
import '../../rules/tile_area.dart';
import '../../rules/veteran_rules.dart';
import 'cell_index.dart';
import 'counter_picker.dart';
import '../../models/same_sort.dart';

/// A read-only snapshot of the game from one player's point of view.
///
/// Cheap to rebuild, so the AI creates a fresh one whenever it needs current
/// information after issuing commands. There is no fog of war in the game,
/// so the view contains everything (the AI is omniscient, like the UI).
class AiView {
  final GameState state;
  final String me;

  /// With [planning] the view counts everybody as a possible opponent who is
  /// not allied or bound by a pact (used to decide whom to declare war on);
  /// otherwise only the players at war are opponents.
  AiView(this.state, this.me, {this.planning = false});

  final bool planning;

  /// Public AGI race information.  This is deliberately not fogged: the
  /// research-victory race is a public answer to a public victory condition.
  Map<String, ({int stage, ActiveResearch? running})> get researchRace =>
      ResearchRules.raceOf(state);

  late final Set<String> opponents = _opponents();

  Set<String> _opponents() {
    final unitOwners = _owners(state.units, (Unit u) => u.ownerID, 0);
    final buildingOwners = _owners(state.buildings, (Building b) => b.ownerID, 1);
    final last = _lastOpponents;
    if (last != null &&
        last.me == me &&
        last.planning == planning &&
        identical(last.diplomacy, state.diplomacy) &&
        identical(last.unitOwners, unitOwners) &&
        identical(last.buildingOwners, buildingOwners) &&
        last.players.sameRoster(state.playerManager)) {
      return last.opponents;
    }
    final found = {
      for (final id in state.playerManager.playerIds)
        if (id != me &&
            (planning
                ? !const {DiplomaticStatus.alliance, DiplomaticStatus.pact}
                    .contains(state.diplomacy.status(me, id))
                : DiplomacyRules.atWar(state, me, id)))
          id,
      // Owners that are not in the player list but own things (scenarios).
      for (final id in {...unitOwners, ...buildingOwners})
        if (id != me &&
            !state.playerManager.hasPlayer(id) &&
            (planning ? true : DiplomacyRules.atWar(state, me, id)))
          id,
    };
    _lastOpponents = (
      me: me,
      planning: planning,
      diplomacy: state.diplomacy,
      unitOwners: unitOwners,
      buildingOwners: buildingOwners,
      players: state.playerManager,
      opponents: found,
      key: 'enemy\n${found.join('\n')}',
    );
    return found;
  }

  /// The opponents last worked out, with everything they depend on (the
  /// views of one turn mostly ask the same again).
  static ({
    String me,
    bool planning,
    Diplomacy diplomacy,
    List<String> unitOwners,
    List<String> buildingOwners,
    PlayerManager players,
    Set<String> opponents,
    String key,
  })? _lastOpponents;

  /// The distinct owners in a list of units or buildings, in order of first
  /// appearance. A state's lists are never changed, so this is worked out once
  /// per list (kept for the last lists asked) instead of once per view.
  static List<String> _owners<T>(List<T> items, String Function(T) owner, int kind) {
    // The last lists asked first.
    final recent = _ownersRecent;
    for (var i = 0; i < recent.length; i++) {
      if (identical(recent[i], items)) return _ownersRecentLists[i];
    }
    final known = _ownersFor(items, owner, kind);
    final slot = _ownersSlot = (_ownersSlot + 1) & 3;
    recent[slot] = items;
    _ownersRecentLists[slot] = known;
    return known;
  }

  static final List<Object?> _ownersRecent = List.filled(4, null);
  static final List<List<String>> _ownersRecentLists = List.filled(4, const []);
  static int _ownersSlot = 0;

  // Where two entries of lists are compared below, one side is cast to [Equatable] (units and buildings are): with a type
  // that no number has, [identical] compares the two references; with a type parameter it first looks for numbers.
  static List<String> _ownersFor<T>(List<T> items, String Function(T) owner, int kind) {
    final last = _lastOwners[kind];
    final owners = (last != null &&
            (_sameOwners(last.items, items, owner) || _oneMoreOrLess(last, items, owner)))
        ? last.owners
        : _distinctOwners(items, owner);
    _lastOwners[kind] = _LastOwners(items, owners);
    return owners;
  }

  /// Whether [now] has the owners of [last], in the same order, when it is
  /// its list with one entry added at the end (whose owner is among them),
  /// or with one entry taken out whose owner stands before it as well.
  static bool _oneMoreOrLess<T>(_LastOwners last, List<T> now, String Function(T) owner) {
    // Typed once for the whole list (it holds units or buildings) instead of at every entry.
    final before = last.items as List<Equatable>;
    final after = now;
    if (after.length == before.length + 1) {
      for (var i = 0; i < before.length; i++) {
        if (!sameEntry(before[i], after[i])) return false;
      }
      return _listed(last.owners, owner(now[now.length - 1]));
    }
    if (after.length + 1 == before.length) {
      var k = 0;
      while (k < after.length && sameEntry(before[k], after[k])) {
        k++;
      }
      for (var i = k; i < after.length; i++) {
        if (!sameEntry(before[i + 1], after[i])) return false;
      }
      final gone = owner(before[k] as T);
      for (var i = 0; i < k; i++) {
        final o = owner(now[i]);
        if (identical(o, gone) || o == gone) return true;
      }
      return false;
    }
    return false;
  }

  /// The owners in order of first appearance. There are a few players only:
  /// a look through the owners found so far costs less than a set.
  static List<String> _distinctOwners<T>(List<T> items, String Function(T) owner) {
    final out = <String>[];
    var last = '';
    for (var i = 0; i < items.length; i++) {
      final o = owner(items[i]);
      // Entries of one owner mostly stand together.
      if (identical(o, last)) continue;
      last = o;
      if (!_listed(out, o)) out.add(o);
    }
    return out;
  }

  /// Whether [owner] is among [owners]. The entries of a player mostly carry one and the same id string, so it is looked
  /// for as an object first: comparing it letter by letter with every other player's costs more.
  static bool _listed(List<String> owners, String owner) {
    for (var i = 0; i < owners.length; i++) {
      if (identical(owners[i], owner)) return true;
    }
    for (var i = 0; i < owners.length; i++) {
      if (owners[i] == owner) return true;
    }
    return false;
  }

  /// The list the owners of each kind of entry (0 units, 1 buildings) were
  /// last worked out for.
  static final List<_LastOwners?> _lastOwners = List.filled(2, null);

  /// Whether [now] has the owners of [before] in the same order: true when it
  /// only replaces entries by entries of the same owner (a command replaces
  /// the unit it moved, a new round every unit).
  static bool _sameOwners<T>(List<Object?> before, List<T> now, String Function(T) owner) {
    if (before.length != now.length) return false;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      if (sameEntry(before[i], now[i])) continue;
      final was = owner(before[i] as T), current = owner(now[i]);
      if (!identical(was, current) && was != current) return false;
    }
    return true;
  }

  late final List<Unit> myUnits =
      _part(state.units, _keyed(_mineKeys, 'mine', me), (Unit u) => _isMe(u.ownerID));
  late final List<Building> myBuildings = BuildingsByOwner.of(state.buildings, me);
  late final List<Unit> enemyUnits =
      _part(state.units, _enemyKey, (Unit u) => _isOpponent(u.ownerID));
  late final List<Building> enemyBuildings =
      _part(state.buildings, _enemyKey, (Building b) => _isOpponent(b.ownerID));

  /// The key of a part for [id] ('[prefix]\n[id]'), the same string each
  /// time: a key made anew was hashed and compared letter by letter.
  static String _keyed(Map<String, String> keys, String prefix, String id) =>
      keys[id] ??= '$prefix\n$id';

  static final Map<String, String> _mineKeys = {}, _workerKeys = {};

  /// Whether [owner] is in [opponents], the answer for the last owner asked
  /// kept (lists hold the entries of one owner after another).
  bool _isOpponent(String owner) {
    // As an object: the set answers for an equal string just the same, and a different owner is not compared first.
    if (identical(owner, _askedOwner)) return _askedIsOpponent;
    _askedOwner = owner;
    return _askedIsOpponent = opponents.contains(owner);
  }

  String? _askedOwner;
  bool _askedIsOpponent = false;

  /// Whether [owner] is [me], the answer for the last owner asked kept as in [_isOpponent].
  bool _isMe(String owner) {
    if (identical(owner, _askedMineOf)) return _askedIsMe;
    _askedMineOf = owner;
    return _askedIsMe = owner == me;
  }

  String? _askedMineOf;
  bool _askedIsMe = false;

  late final String _enemyKey = identical(_lastOpponents?.opponents, opponents)
      ? _lastOpponents!.key
      : 'enemy\n${opponents.join('\n')}';

  /// Parts of a list (mine, the enemy's, ...) by a key that names what they
  /// hold. A state's lists are never changed, and the views of one state (or
  /// of states that share a list, like the buildings while units move) ask
  /// for the same parts again and again: each part is filtered once per list.
  /// The parts are read-only and in the order of the list.

  /// The parts of the last lists asked, in a ring.
  static _Parts _partsFor(List<Object?> items) {
    final recent = _partsRecent;
    for (var i = 0; i < recent.length; i++) {
      if (identical(recent[i], items)) return _partsRecentParts[i]!;
    }
    // A list not among the last ones asked starts without parts: each is
    // worked out again (mostly from the part of the last list).
    final parts = _Parts();
    final slot = _partsSlot = (_partsSlot + 1) & 15;
    recent[slot] = items;
    _partsRecentParts[slot] = parts;
    return parts;
  }

  static final List<Object?> _partsRecent = List.filled(16, null);
  static final List<_Parts?> _partsRecentParts = List.filled(16, null);
  static int _partsSlot = 0;

  /// The parts of the buildings by kind that nearly every view asks for, worked out in one walk over a list that none of
  /// them can be followed to from the one before (see [_part]).
  static void _kindParts(List<Building> buildings) {
    final parts = _partsFor(buildings).byKey;
    if (parts.containsKey('anyCity')) return;
    final kinds = <String, bool Function(Building)>{
      'anyCity': _isCity,
      'anyBarracks': _isBarracks,
      'anyTower': _isTower,
      'anyLibrary': _isLibrary,
      'anyWall': _isWall,
    };
    final missing = <String>[];
    for (final MapEntry(:key, value: test) in kinds.entries) {
      final last = _lastPart[(Building, key)];
      final after = last == null ? null : _partAfter(buildings, last, test);
      if (after == null) {
        missing.add(key);
        continue;
      }
      _lastPart[(Building, key)] = _LastPart(buildings, after);
      parts[key] = after;
    }
    if (missing.isEmpty) return;
    final cities = <Building>[], barracks = <Building>[], towers = <Building>[], libraries = <Building>[], walls = <Building>[];
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (_isCity(b)) cities.add(b);
      if (_isBarracks(b)) barracks.add(b);
      if (_isTower(b)) towers.add(b);
      if (_isLibrary(b)) libraries.add(b);
      if (_isWall(b)) walls.add(b);
    }
    final found = {'anyCity': cities, 'anyBarracks': barracks, 'anyTower': towers, 'anyLibrary': libraries, 'anyWall': walls};
    for (final key in missing) {
      _lastPart[(Building, key)] = _LastPart(buildings, found[key]!);
      parts[key] = found[key]!;
    }
  }

  static bool _isLibrary(Building b) => b.type == BuildingType.library;
  static bool _isWall(Building b) => b is Wall;

  static List<T> _part<T>(List<T> items, String key, bool Function(T) test) {
    final parts = _partsFor(items).byKey;
    final known = parts[key];
    if (known != null) return known as List<T>;
    final last = _lastPart[(T, key)];
    final after = last == null ? null : _partAfter(items, last, test);
    final part = after ?? _filtered(items, test);
    _lastPart[(T, key)] = _LastPart(items, part);
    return parts[key] = part;
  }

  /// The entries of [items] that pass [test], in order, to be read only (a
  /// plain loop: an iterator chain cost more than the tests). Not copied into
  /// an unmodifiable list: that copy checked the type of every entry and cost
  /// a good part of the filtering; no part is ever changed.
  static List<T> _filtered<T>(List<T> items, bool Function(T) test) {
    final out = <T>[];
    for (var i = 0; i < items.length; i++) {
      final e = items[i];
      if (test(e)) out.add(e);
    }
    return out;
  }

  /// The list each part (by kind of entry and key) was last filtered from,
  /// with the part.
  static final Map<(Type, String), _LastPart> _lastPart = {};

  /// Forgets the lists the parts were last filtered from (called at the start
  /// of each turn). An entry holds a whole list of units or buildings, and
  /// with it what is kept per list (the territory, indexes): hundreds of
  /// entries no later turn could follow from kept half a gigabyte alive late
  /// in a large game. The parts are the same with or without them.
  static void forgetLists() => _lastPart.clear();

  /// The part of [items] worked out from the part of the list it was last
  /// filtered from, when that list differs in a few entries only (a command
  /// replaces the unit it moved). Entries that are the same object pass the
  /// test as before; a changed entry that is left out before and after leaves
  /// the part as it was, and one that is in it before and after takes its
  /// place. Null when that does not settle it.
  static List<T>? _partAfter<T>(List<T> items, _LastPart last, bool Function(T) test) {
    final before = last.items, part = last.part;
    if (before.length != items.length) return _partOneMoreOrLess(items, last, test);
    List<int>? changed;
    final hint = ListChanges.between(before, items);
    for (var k = 0, count = hint?.length ?? items.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      if (sameEntry(before[i], items[i])) continue;
      (changed ??= []).add(i);
      if (changed.length > 64) return null;
    }
    if (changed == null) return part as List<T>;
    List<T>? out;
    List<int>? places;
    for (final i in changed) {
      final was = test(before[i] as T), now = test(items[i]);
      if (was != now) return null;
      if (!was) continue;
      // Where the old entry stood in the part.
      final at = last.placeIn(i);
      if (at < 0) return null;
      (out ??= (part as List<T>).sublist(0))[at] = items[i];
      (places ??= []).add(at);
    }
    if (out == null) return part as List<T>;
    ListChanges.replaced(out, part, places!);
    return out;
  }

  /// [_partAfter] for a list with one entry taken out (a unit that died or
  /// went out of sight) or one added at the end (a new unit, every other
  /// entry the same object in the same order). Null when that does not settle
  /// it.
  static List<T>? _partOneMoreOrLess<T>(List<T> items, _LastPart last, bool Function(T) test) {
    final before = last.items, part = last.part as List<T>;
    if (items.length + 1 == before.length) {
      final r = GameState.removedAt(items, before);
      // Not noted by a rule (the attacker was replaced too, or the list a
      // player sees was made anew): the lists are compared entry by entry.
      if (r < 0) return _partLessCompared(items, last, test);
      if (!test(before[r] as T)) return part;
      final at = last.placeIn(r);
      if (at < 0) return null;
      return part.sublist(0)..removeAt(at); // copied in one go
    }
    if (items.length == before.length + 1) {
      // Typed once for the whole list (it holds units or buildings) instead of at every entry.
      final old = before as List<Equatable>;
      for (var i = 0; i < old.length; i++) {
        if (!sameEntry(old[i], items[i])) return null;
      }
      final added = items[before.length];
      return test(added) ? [...part, added] : part;
    }
    return null;
  }

  /// [_partOneMoreOrLess] for [items] one shorter than the list of [last],
  /// where no rule noted the entry that went: found by going through both
  /// lists, which costs a fraction of asking every entry [test]. Other entries
  /// may be replaced by ones of the same id that pass the test as before (a
  /// few, as in [_partAfter]). Null when the lists differ in more than that.
  static List<T>? _partLessCompared<T>(List<T> items, _LastPart last, bool Function(T) test) {
    // Typed once for the whole list (units or buildings) instead of at every entry.
    final old = last.items as List<Equatable>;
    final now = items as List<Equatable>;
    var gone = -1, replaced = 0;
    final changed = <int>[];
    for (var i = 0, j = 0; i < now.length; i++, j++) {
      if (sameEntry(old[j], now[i])) continue;
      if (_idOf(old[j]) != _idOf(now[i])) {
        if (gone >= 0 || _idOf(old[j + 1]) != _idOf(now[i])) return null;
        gone = j++;
        if (sameEntry(old[j], now[i])) continue;
      }
      if (++replaced > 64) return null;
      final was = test(old[j] as T);
      if (was != test(items[i])) return null;
      if (was) changed..add(j)..add(i);
    }
    if (gone < 0) gone = now.length;
    final part = last.part as List<T>;
    final goneAt = test(old[gone] as T) ? last.placeIn(gone) : null;
    if (goneAt != null && goneAt < 0) return null;
    if (changed.isEmpty && goneAt == null) return part;
    final out = part.sublist(0);
    for (var k = 0; k < changed.length; k += 2) {
      final at = last.placeIn(changed[k]);
      if (at < 0) return null;
      out[at] = items[changed[k + 1]];
    }
    if (goneAt != null) out.removeAt(goneAt);
    return out;
  }

  static String _idOf(Object entry) => entry is Unit ? entry.id : (entry as Building).id;

  // ---- by owner -----------------------------------------------------------------------------------------------------
  //
  // "What does this player have?" is asked once per other player (a planning view of a big map has dozens of them), and
  // each of those questions used to look through every enemy building or unit. The lists are grouped by owner once
  // instead, every group in the order of its list, so a first match, a sum or a tie comes out as with the whole list.

  /// What each opponent holds, the owners in order of first appearance in the list of buildings (as in
  /// [enemyBuildings]). Put together from the lists of all cities and barracks, which every view shares, so that a
  /// planning view need not filter the buildings of all its opponents; kept per list of buildings and opponents.
  late final Map<String, _Holding> _holdings = _holdingsNow();

  Map<String, _Holding> _holdingsNow() {
    final buildings = state.buildings, of = opponents;
    final kept = _holdingsFor[buildings];
    if (kept != null && identical(kept.opponents, of)) return kept.byOwner;
    final out = <String, _Holding>{};
    for (final owner in _owners(buildings, (Building b) => b.ownerID, 1)) {
      if (of.contains(owner)) out[owner] = _Holding();
    }
    for (final city in _allCities) {
      out[city.ownerID]?.cities.add(city);
    }
    for (final b in _part(buildings, 'anyBarracks', _isBarracks)) {
      out[b.ownerID]?.barracks.add(b);
    }
    _holdingsFor[buildings] = _Holdings(of, out);
    return out;
  }

  static final Expando<_Holdings> _holdingsFor = Expando();

  /// All cities of the state, whoever owns them (filtered once per list).
  List<Building> get _allCities {
    _kindParts(state.buildings);
    return _part(state.buildings, 'anyCity', _isCity);
  }

  /// [_allCities] that belong to [owner]: grouped once per list of cities (the same object while no city is built,
  /// taken or lost), so that a distance asked of one player does not walk over everybody's cities.
  List<Building> _citiesOfOwner(String owner) {
    final cities = _allCities;
    if (!identical(cities, _groupedCities)) {
      final groups = <String, List<Building>>{};
      for (var i = 0; i < cities.length; i++) {
        (groups[cities[i].ownerID] ??= []).add(cities[i]);
      }
      _groupedCities = cities;
      _cityGroups = groups;
    }
    return _cityGroups[owner] ?? const <Building>[];
  }

  static List<Building>? _groupedCities;
  static Map<String, List<Building>> _cityGroups = const {};

  static bool _isBarracks(Building b) => b.type == BuildingType.barracks;

  /// Every building of [owner], an opponent, in order: asked only of a player without city or barracks, so
  /// looked for when asked (and kept).
  List<Building> _allOf(_Holding holding, String owner) =>
      holding.all ??= _filtered(state.buildings, (b) => b.ownerID == owner);

  /// The building of an opponent with the id [id] (the entry of [enemyBuildings]), or null.
  Building? enemyBuildingById(String id) {
    // Ids are unique within a list, so the building of that id is the only one to look at.
    final at = RuleLookup.placeOfBuilding(state.buildings, id);
    if (at < 0) return null;
    final b = state.buildings[at];
    return _isOpponent(b.ownerID) ? b : null;
  }

  /// The libraries among [enemyBuildings], in their order.
  List<Building> get enemyLibraries =>
      _opponentsOnly(_part(state.buildings, 'anyLibrary', (Building b) => b.type == BuildingType.library));

  /// The entries of [enemyBuildings] that belong to [owner], in order (to be read only).
  List<Building> enemyBuildingsOf(String owner) {
    final holding = _holdings[owner];
    return holding == null ? const [] : _allOf(holding, owner);
  }

  /// [enemyUnits] by owner.
  late final Map<String, List<Unit>> _enemyUnitsByOwner = _unitsByOwner(enemyUnits);

  /// [visibleEnemyUnits] by owner.
  late final Map<String, List<Unit>> _seenByOwner =
      identical(visibleEnemyUnits, enemyUnits) ? _enemyUnitsByOwner : _unitsByOwner(visibleEnemyUnits);

  static Map<String, List<Unit>> _unitsByOwner(List<Unit> units) {
    final out = <String, List<Unit>>{};
    String? owner;
    List<Unit>? group;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (!identical(u.ownerID, owner)) group = out[owner = u.ownerID] ??= [];
      group!.add(u);
    }
    return out;
  }

  /// The fighters of [owner] in sight, commanders left out, in the order of [visibleEnemyUnits] (a new list).
  List<Unit> seenFightersOf(String owner) => [
        for (final u in _seenByOwner[owner] ?? const <Unit>[])
          if (u.isCombatUnit && u.type != UnitType.commander) u,
      ];

  /// Whether a barracks of [owner] is known and in sight (what [anyVisibleEnemyBuilding] would answer for it: a
  /// barracks is no city, so it must be seen).
  bool seesBarracksOf(String owner) {
    final barracks = _holdings[owner]?.barracks;
    if (barracks == null) return false;
    for (var i = 0; i < barracks.length; i++) {
      if (visible(barracks[i].position)) return true;
    }
    return false;
  }

  /// Whether [owner] has a commander (known wherever it is).
  bool hasCommander(String owner) {
    final units = _enemyUnitsByOwner[owner];
    if (units == null) return false;
    for (var i = 0; i < units.length; i++) {
      if (units[i].type == UnitType.commander) return true;
    }
    return false;
  }

  /// How far the AI sees around its own buildings and units.
  static const visionRadius = 12;

  /// Extra sight per player (see AiHandicap.visionBonus); the agent sets its own.
  static final Map<String, int> visionBonus = {};

  int get _sight => visionRadius + (visionBonus[me] ?? 0);

  /// Where my buildings and units stand, each tile once (soldiers stand in
  /// heaps, and only the nearest of them matters).
  late final List<Position> _eyes = _eyesOf();

  /// [_eyes]: the tiles of my buildings, then of my units, each once (in the
  /// order [_distinct] keeps), marked in an array over the box around them.
  List<Position> _eyesOf() {
    final bs = myBuildings, us = myUnits;
    if (bs.isEmpty && us.isEmpty) return [];
    var x0 = 1 << 30, y0 = 1 << 30, x1 = -(1 << 30), y1 = -(1 << 30);
    for (var i = 0; i < bs.length; i++) {
      final p = bs[i].position;
      if (p.x < x0) x0 = p.x;
      if (p.x > x1) x1 = p.x;
      if (p.y < y0) y0 = p.y;
      if (p.y > y1) y1 = p.y;
    }
    for (var i = 0; i < us.length; i++) {
      final p = us[i].position;
      if (p.x < x0) x0 = p.x;
      if (p.x > x1) x1 = p.x;
      if (p.y < y0) y0 = p.y;
      if (p.y > y1) y1 = p.y;
    }
    final w = x1 - x0 + 1, h = y1 - y0 + 1;
    if (w * h > 1 << 22 || us.length >= 1 << 14) {
      return _distinct([
        ...bs.map((b) => b.position),
        ...us.map((u) => u.position),
      ]);
    }
    // Per tile: twice the number of my units on it, plus one if one of my
    // buildings stands there (kept for [_unitsOnTile] and [_builtOnTile]).
    final seen = Uint16List(w * h);
    final out = <Position>[];
    for (var i = 0; i < bs.length; i++) {
      final p = bs[i].position;
      final at = (p.x - x0) * h + (p.y - y0);
      if (seen[at] == 0) {
        seen[at] = 1;
        out.add(p);
      }
    }
    for (var i = 0; i < us.length; i++) {
      final p = us[i].position;
      final at = (p.x - x0) * h + (p.y - y0);
      final was = seen[at];
      if (was == 0) out.add(p);
      seen[at] = was + 2;
    }
    _tiles = seen;
    _tilesX0 = x0;
    _tilesY0 = y0;
    _tilesW = w;
    _tilesH = h;
    return out;
  }

  /// See [_eyesOf]: the marks per tile over the box around my buildings and
  /// units (null when the box was too big for an array).
  Uint16List? _tiles;
  int _tilesX0 = 0, _tilesY0 = 0, _tilesW = 0, _tilesH = 0;

  /// How many of my units stand on [p].
  int _unitsOnTile(Position p) {
    _eyes;
    final tiles = _tiles;
    if (tiles == null) return _unitsAt[_key(p)] ?? 0;
    final dx = p.x - _tilesX0, dy = p.y - _tilesY0;
    if (dx < 0 || dy < 0 || dx >= _tilesW || dy >= _tilesH) return 0;
    return tiles[dx * _tilesH + dy] >> 1;
  }

  /// Whether one of my buildings stands on [p].
  bool _builtOnTile(Position p) {
    _eyes;
    final tiles = _tiles;
    if (tiles == null) return _buildingsAt.contains(_key(p));
    final dx = p.x - _tilesX0, dy = p.y - _tilesY0;
    if (dx < 0 || dy < 0 || dx >= _tilesW || dy >= _tilesH) return false;
    return tiles[dx * _tilesH + dy] & 1 != 0;
  }

  static List<Position> _distinct(List<Position> ps) {
    if (ps.isEmpty) return [];
    var x0 = ps[0].x, x1 = x0, y0 = ps[0].y, y1 = y0;
    for (var i = 1; i < ps.length; i++) {
      final p = ps[i];
      if (p.x < x0) x0 = p.x;
      if (p.x > x1) x1 = p.x;
      if (p.y < y0) y0 = p.y;
      if (p.y > y1) y1 = p.y;
    }
    final h = y1 - y0 + 1;
    if ((x1 - x0 + 1) * h > 1 << 20) {
      final seen = <int>{};
      return [
        for (final p in ps)
          if (seen.add((p.x + 16384) * 32768 + (p.y + 16384))) p,
      ];
    }
    // The tiles marked in an array over the box around them (the first
    // position on each tile kept, in order).
    final marks = Uint8List((x1 - x0 + 1) * h), out = <Position>[];
    for (var i = 0; i < ps.length; i++) {
      final p = ps[i];
      final at = (p.x - x0) * h + (p.y - y0);
      if (marks[at] != 0) continue;
      marks[at] = 1;
      out.add(p);
    }
    return out;
  }

  /// Units that see farther than the rest (scout planes), with how much.
  late final List<(Position, int)> _farEyes = _makeFarEyes();

  List<(Position, int)> _makeFarEyes() {
    final out = <(Position, int)>[];
    final mine = myUnits;
    for (var i = 0, n = mine.length; i < n; i++) {
      final u = mine[i];
      if (u.spec.vision > 0) {
        // A parked aircraft sees only as far as its base; a patrolling one from the centre of its patrol.
        if (!AirBases.isBased(u)) {
          out.add((u.position, u.spec.vision));
        } else if (AirPatrols.of(state, u) case final patrol?) {
          out.add((patrol.centre, u.spec.vision));
        }
      }
    }
    return out;
  }

  /// Cells of a third of the sight: most cells near an enemy lie wholly
  /// within or wholly beyond sight, so few eyes are looked at one by one.
  late final _NearGrid _eyeGrid = _NearGrid(_eyes, _fineCell);

  /// A third of the sight (at least 2 tiles).
  int get _fineCell => _sight ~/ 3 < 2 ? 2 : _sight ~/ 3;

  late final bool _globalSight = Vision.agiSight(state, me);

  bool visible(Position p) =>
      _globalSight ||
      _eyeGrid.anyWithin(p, _sight) ||
      _farEyes.any((e) => e.$1.manhattanDistance(p) <= _sight + e.$2);

  /// Enemy units the AI knows about: everything within its vision, plus every
  /// commander wherever it is (so it is never completely unprepared).
  late final List<Unit> visibleEnemyUnits = _globalSight ? enemyUnits : (_visibleAfterMoves() ?? _visibleEnemyUnits());

  List<Unit> _visibleEnemyUnits() {
    _sightRef[me] = this;
    // Enemies stand in stacks: each tile is asked once (a stack mostly
    // stands together in the list: the last tile's answer first).
    final seen = <int, bool>{};
    final enemies = enemyUnits, out = <Unit>[];
    var lastX = 0, lastY = 0, last = false, any = false;
    for (var i = 0; i < enemies.length; i++) {
      final u = enemies[i];
      if (u.type == UnitType.commander) {
        out.add(u);
        continue;
      }
      final p = u.position;
      if (!any || p.x != lastX || p.y != lastY) {
        any = true;
        lastX = p.x;
        lastY = p.y;
        last = seen[(p.x + 16384) * 32768 + (p.y + 16384)] ??= visible(p);
      }
      if (last) out.add(u);
    }
    return out;
  }

  /// The last view per player whose enemies in sight were worked out in full.
  static final Map<String, AiView> _sightRef = {};

  /// The enemies in sight, worked out from the last full answer when only some
  /// of my units moved since (the enemy, my buildings and my scouts are the
  /// same). An enemy that a moved unit now sees is in sight; one that no eye
  /// that left its tile used to see keeps its answer; for the rest the old
  /// eyes without the tiles left empty are asked. Null when that does not
  /// settle it.
  List<Unit>? _visibleAfterMoves() {
    final ref = _sightRef[me];
    if (ref == null || ref._sight != _sight || !_sameSpots(ref.myBuildings, myBuildings, _buildingAt)) {
      return null;
    }
    // Enemy units hit since then stand where they stood: each is asked as the
    // unit it replaced.
    List<int>? hit;
    if (!identical(ref.enemyUnits, enemyUnits)) {
      final was = ref.enemyUnits, enemies = enemyUnits;
      if (was.length != enemies.length) return null;
      hit = [];
      final hint = ListChanges.between(was, enemies);
      for (var k = 0, count = hint?.length ?? enemies.length; k < count; k++) {
        final i = hint == null ? k : hint[k];
        final a = was[i], b = enemies[i];
        if (sameEntry(a, b)) continue;
        if (hit.length >= 8 ||
            a.position != b.position ||
            (a.type == UnitType.commander) != (b.type == UnitType.commander)) {
          return null;
        }
        hit.add(i);
      }
    }
    final before = ref.myUnits, now = myUnits;
    if (before.length != now.length) return null;
    final left = <Position>[], arrived = <Position>[];
    var changed = 0;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (++changed > 16 || a.spec.vision > 0 || b.spec.vision > 0) return null;
      if (a.position != b.position) {
        left.add(a.position);
        arrived.add(b.position);
      }
    }
    // Nobody moved and no enemy was hit (attacks, hits on my units): every
    // enemy keeps its answer, so the list is the same.
    if (left.isEmpty && hit == null) return ref.visibleEnemyUnits;
    final sight = _sight;
    // Tiles left without any of my units or buildings on them.
    final empty = <int>{
      for (final p in left)
        if (ref._unitsOnTile(p) + _movedTo(p, left, arrived) == 0 && !ref._builtOnTile(p)) _key(p),
    };
    final emptied = [
      for (final p in left)
        if (empty.contains((p.x + 16384) * 32768 + (p.y + 16384))) p,
    ];
    // Only enemies within sight of a tile a unit came to or left empty can
    // change their answer (commanders are always in sight): one that was not
    // in sight is when it is near a tile a unit came to, and one that was is
    // not when it is near a tile left empty only and the eyes left there saw
    // it. The places of the last answer's enemies are found by grid cell, and
    // they stand where the enemies stand now (a hit enemy stands where it stood).
    final refSeen = ref.visibleEnemyUnits, enemies = enemyUnits;
    final seenAt = ref._seenAt;
    // Per enemy: 1 now in sight, 2 no longer, 0 as before.
    Int8List? changes;
    if (arrived.length > 1) {
      // Several units came to one tile: the tile is asked once.
      final once = <int>{};
      arrived.retainWhere((a) => once.add(_key(a)));
    }
    if (arrived.isNotEmpty) {
      final unseen = ref._unseenGrid;
      for (final a in arrived) {
        unseen.within(a, sight, (i) => (changes ??= Int8List(enemies.length))[i] = 1);
      }
    }
    if (emptied.isNotEmpty) {
      final seen = ref._seenGrid;
      // Each enemy is asked once (marked by its place in the list).
      final asked = emptied.length > 1 ? Uint8List(enemies.length) : null;
      for (final r in emptied) {
        seen.within(r, sight, (i) {
          if (asked != null) {
            if (asked[i] != 0) return;
            asked[i] = 1;
          }
          final p = enemies[i].position;
          for (var k = 0; k < arrived.length; k++) {
            if (arrived[k].manhattanDistance(p) <= sight) return;
          }
          if (ref._eyeGrid.anyWithin(p, sight, except: empty)) return;
          final far = ref._farEyes;
          for (var k = 0; k < far.length; k++) {
            if (far[k].$1.manhattanDistance(p) <= sight + far[k].$2) return;
          }
          (changes ??= Int8List(enemies.length))[i] = 2;
        });
      }
    }
    final news = changes;
    if (news == null) {
      if (hit == null) return refSeen;
      // The same enemies in sight, with the hit ones as they are now.
      final out = List<Unit>.of(refSeen);
      for (final i in hit) {
        if (seenAt[i] >= 0) out[seenAt[i]] = enemies[i];
      }
      return out;
    }
    return [
      for (var i = 0; i < enemies.length; i++)
        if (news[i] == 0 ? seenAt[i] >= 0 : news[i] == 1) enemies[i],
    ];
  }

  /// How many more (or fewer) of my units stand on [p] than then: those that
  /// [arrived] there less those that [left] it (a few moves only).
  static int _movedTo(Position p, List<Position> left, List<Position> arrived) {
    var n = 0;
    for (var i = 0; i < left.length; i++) {
      final a = left[i], b = arrived[i];
      if (a.x == p.x && a.y == p.y) n--;
      if (b.x == p.x && b.y == p.y) n++;
    }
    return n;
  }

  /// Whether my buildings [now] stand where they stood [before] (what they
  /// see does not depend on anything else).
  static bool _sameSpots<T>(List<T> before, List<T> now, Position Function(T) at) {
    if (identical(before, now)) return true;
    if (before.length != now.length) return false;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      if (!sameEntry(before[i], now[i]) && at(before[i]) != at(now[i])) return false;
    }
    return true;
  }

  static Position _buildingAt(Building b) => b.position;
  static Position _unitAt(Unit u) => u.position;

  /// For each of [enemyUnits]: its place in [visibleEnemyUnits], or -1 if it
  /// is not in sight (for the views worked out from this one).
  late final Int32List _seenAt = _seenPlaces();

  Int32List _seenPlaces() {
    final seen = visibleEnemyUnits, enemies = enemyUnits;
    final at = Int32List(enemies.length)..fillRange(0, enemies.length, -1);
    var j = 0;
    for (var i = 0; i < enemies.length && j < seen.length; i++) {
      if (sameEntry(seen[j], enemies[i])) at[i] = j++;
    }
    return at;
  }

  /// The places in [enemyUnits] by grid cell: of the enemies not in sight,
  /// and of those in sight but commanders.
  late final _IndexGrid _unseenGrid = _IndexGrid(enemyUnits, _sight, (i) => _seenAt[i] < 0);
  late final _IndexGrid _seenGrid = _IndexGrid(
      enemyUnits, _sight, (i) => _seenAt[i] >= 0 && enemyUnits[i].type != UnitType.commander);

  /// How many of my units stand on each tile, and the tiles of my buildings
  /// (keyed by [_key]).
  late final Map<int, int> _unitsAt = () {
    final at = <int, int>{};
    for (final u in myUnits) {
      final k = _key(u.position);
      at[k] = (at[k] ?? 0) + 1;
    }
    return at;
  }();
  late final Set<int> _buildingsAt = {for (final b in myBuildings) _key(b.position)};

  static int _key(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// Enemy buildings the AI knows about: everything within its vision, plus
  /// every city.
  List<Building> get visibleEnemyBuildings => _visibleEnemyBuildings ??= enemyBuildings
      .where((b) => b.type == BuildingType.cityCenter || visible(b.position))
      .toList();
  List<Building>? _visibleEnemyBuildings;

  /// Whether one of [visibleEnemyBuildings] passes [test]: only the enemy
  /// buildings that pass it are asked whether they are in sight, unless the
  /// list is known already.
  bool anyVisibleEnemyBuilding(bool Function(Building) test) {
    final known = _visibleEnemyBuildings;
    if (known != null) return known.any(test);
    return enemyBuildings
        .any((b) => test(b) && (b.type == BuildingType.cityCenter || visible(b.position)));
  }

  /// Ids of all other players that own anything.
  /// The owners of enemy buildings, then of enemy units, each once in the
  /// order of first appearance.
  List<String> get enemyOwners {
    final out = <String>[..._holdings.keys];
    String? last;
    void add(String o) {
      if (identical(o, last)) return;
      last = o;
      if (!_listed(out, o)) out.add(o);
    }

    final units = enemyUnits;
    for (var i = 0; i < units.length; i++) {
      add(units[i].ownerID);
    }
    return out;
  }

  /// Distance from [p] to the nearest of my buildings or units.
  int distToNearestOwn(Position p) {
    var best = 1 << 30;
    for (final e in _eyes) {
      final d = e.manhattanDistance(p);
      if (d < best) best = d;
    }
    return best;
  }

  /// [distToNearestOwn] where it is at most [limit]; otherwise a number
  /// larger than [limit] (only the near ones are looked at, by grid cell).
  int distToNearestOwnUpTo(Position p, int limit) => _eyeGrid.nearestWithin(p, limit);

  /// Distance between my nearest city and the nearest city of [owner] (null for a player that is no opponent).
  int? cityDistanceTo(String owner) {
    final mine = _part(myBuildings, 'cities', _isCity);
    if (mine.isEmpty || !_isOpponent(owner)) return null;
    // All cities of the state (filtered once per list), not those among [enemyBuildings]: a planning view that is asked
    // for distances only (a pact offer) need not filter the buildings of all its opponents for them.
    final theirs = _citiesOfOwner(owner);
    int? best;
    for (var j = 0; j < theirs.length; j++) {
      final city = theirs[j];
      final q = city.position;
      for (var i = 0; i < mine.length; i++) {
        final d = mine[i].position.manhattanDistance(q);
        if (best == null || d < best) best = d;
      }
    }
    return best;
  }

  /// The asset of [owner] nearest to [from] (cities and buildings first).
  Position? nearestEnemyAssetTo(String owner, Position from) =>
      attackTargetOf(owner, from);

  /// How safe one of my cities is: distance to the nearest enemy city,
  /// barracks or visible fighter, plus a bonus for towers next to it.
  double citySafety(Building city) => _safety[city] ??= _keptSafety(city);

  /// Per player: the lists the safety values were worked out with, and the
  /// values by tile. A value depends on the city's tile, the kinds and tiles
  /// of the enemy buildings and of my buildings and on where the enemies in
  /// sight stand and whether they fight only, so it is used again while those
  /// are the same.
  static final Map<String, _SafetyRef> _safetyRef = {};

  double _keptSafety(Building city) {
    final ref = _safetyRef[me]?.r;
    Map<int, double> known;
    if (ref != null &&
        _sameFightersAndSpots(ref.$2, visibleEnemyUnits) &&
        _sameKindsAndSpots(ref.$1, enemyBuildings) &&
        _sameKindsAndSpots(ref.$3, myBuildings)) {
      known = ref.$4;
      if (!identical(ref.$1, enemyBuildings) ||
          !identical(ref.$2, visibleEnemyUnits) ||
          !identical(ref.$3, myBuildings)) {
        _safetyRef[me] = _SafetyRef((enemyBuildings, visibleEnemyUnits, myBuildings, known));
      }
    } else {
      known = {};
      _safetyRef[me] = _SafetyRef((enemyBuildings, visibleEnemyUnits, myBuildings, known));
    }
    return known[_key(city.position)] ??= _citySafety(city);
  }

  /// Whether the units [now] fight or not and stand where those [before] do,
  /// entry by entry (all a city's safety asks of the enemies in sight).
  static bool _sameFightersAndSpots(List<Unit> before, List<Unit> now) {
    if (identical(before, now)) return true;
    if (before.length != now.length) return false;
    for (var i = 0; i < now.length; i++) {
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (a.isCombatUnit != b.isCombatUnit ||
          a.position.x != b.position.x ||
          a.position.y != b.position.y) {
        return false;
      }
    }
    return true;
  }

  /// Whether the buildings [now] are of the kinds and on the tiles of those
  /// [before], entry by entry.
  static bool _sameKindsAndSpots(List<Building> before, List<Building> now) {
    if (identical(before, now)) return true;
    if (before.length != now.length) return false;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (a.type != b.type || a.position.x != b.position.x || a.position.y != b.position.y) return false;
    }
    return true;
  }

  /// The safety of each city asked for (a view of one state).
  final Map<Building, double> _safety = Map.identity();

  double _citySafety(Building city) {
    // The nearest distance (whole tiles, at most 40): the minimum of the same
    // values taken as doubles.
    var d = 40;
    final cx = city.position.x, cy = city.position.y;
    final bs = enemyBuildings;
    for (var i = 0; i < bs.length; i++) {
      final b = bs[i];
      if (b.type == BuildingType.cityCenter || b.type == BuildingType.barracks) {
        final p = b.position;
        final e = (cx - p.x).abs() + (cy - p.y).abs();
        if (e < d) d = e;
      }
    }
    final us = visibleEnemyUnits;
    for (var i = 0; i < us.length; i++) {
      final u = us[i];
      if (!u.isCombatUnit) continue;
      final p = u.position;
      final e = (cx - p.x).abs() + (cy - p.y).abs();
      if (e < d) d = e;
    }
    return d.toDouble() + 2.0 * buildingsNear(city.position, radius: 5, type: BuildingType.defensiveTower);
  }

  /// The city closest to the enemy (where barracks and towers belong), or null
  /// if there is no enemy.
  late final Building? frontCity = _frontCity();

  Building? _frontCity() {
    if (enemyBuildings.isEmpty || myCities.isEmpty) return null;
    // A city inside enemy tower reach cannot be a front base: whatever appears
    // there is shot at once.
    final usable = myCities.where((c) => !underTowerFire(c.position)).toList();
    if (usable.isEmpty) return null;
    // Each city's safety once, not once per comparison (same values, same order).
    final safety = Map<Building, double>.identity();
    double safe(Building c) => safety[c] ??= citySafety(c);
    final sorted = [...usable]..sortSame((a, b) => safe(a).compareTo(safe(b)));
    return sorted.first;
  }

  /// My cities in the order workers should be sent to: safe cities first, then
  /// the least built-up. Workers can be killed, so they stay away from the front.
  List<Building> economyCities(Position from, {BuildingType? type}) {
    final cities = _part(myBuildings, 'cities', _isCity), list = <Building>[];
    for (var i = 0; i < cities.length; i++) {
      if (!underTowerFire(cities[i].position)) list.add(cities[i]);
    }
    // Each city's keys once, not once per comparison (same values, same order):
    // safe first, then the least built-up, then the nearest, sorted by place.
    final n = list.length;
    if (n < 2) return list;
    final keys = List<int>.filled(n, 0), order = List<int>.generate(n, (i) => i);
    for (var i = 0; i < n; i++) {
      final c = list[i];
      keys[i] = (citySafety(c) < 12 ? 0x10000000000 : 0) +
          buildingsNear(c.position, type: type) * 0x100000 +
          c.position.manhattanDistance(from);
    }
    order.sortSame((a, b) => keys[a].compareTo(keys[b]));
    return [for (var i = 0; i < n; i++) list[order[i]]];
  }

  List<Building> get myCities =>
      _part(myBuildings, 'cities', _isCity).toList();
  List<Building> get enemyCities => _enemyCityList.toList();

  /// The city centres and the towers among [enemyBuildings], in its order: picked from those of the whole state (which
  /// follow the list from building to building) instead of from every enemy building for each new list.
  late final List<Building> _enemyCityList = _opponentsOnly(_allCities);
  late final List<Building> _enemyTowerList = _opponentsOnly(_part(state.buildings, 'anyTower', _isTower));

  /// The entries of [all] that are an opponent's (read only): picked once per list and set of opponents.
  List<Building> _opponentsOnly(List<Building> all) =>
      (_opponentParts[all] ??= {})[_enemyKey] ??= _filtered(all, (b) => _isOpponent(b.ownerID));

  /// Kept apart from [_part]: the same key there names the part of [enemyBuildings].
  static final Expando<Map<String, List<Building>>> _opponentParts = Expando();

  static bool _isCity(Building b) => b.type == BuildingType.cityCenter;

  // My buildings and units are those of the lists owned by me: counted per list.
  int buildingCount(BuildingType t) => TypeCounts.buildings(state.buildings, me, t);
  int unitCount(UnitType t) => TypeCounts.units(state.units, me, t);
  List<Unit> unitsOf(UnitType t) {
    final units = myUnits, out = <Unit>[];
    for (var i = 0; i < units.length; i++) {
      if (units[i].type == t) out.add(units[i]);
    }
    return out;
  }

  int get turn => state.turn;

  /// The mineral that is currently more urgently needed: stone for
  /// buildings first, then iron for soldiers.
  ResourceType get scarceMineral => amount(ResourceType.stone) < 150
      ? ResourceType.stone
      : (amount(ResourceType.iron) < 250 ? ResourceType.iron : ResourceType.stone);

  int amount(ResourceType t) => state.getPlayerResources(me).getAmount(t);

  bool canAfford(Map<ResourceType, int> cost) =>
      state.getPlayerResources(me).hasEnoughMultiple(cost);

  /// Fighting units that belong to the land army (commanders are builders).
  /// Worked out once per view (read-only): it is asked many times a turn.
  late final List<Unit> army = _armyAfter() ?? _armyOf();

  List<Unit> _armyOf() {
    final out = _filtered(myUnits, _inArmy);
    _lastArmy[me] = _LastArmy(myUnits, state.cargo, out);
    return out;
  }

  /// The army of the last view per player, with my units and the cargo it
  /// was worked out from.
  static final Map<String, _LastArmy> _lastArmy = {};

  /// The army of the last view carried over, when my units differ from its
  /// units in a few entries only and the cargo is the same: an entry that is
  /// the same object is in the army as before; a changed one that is out of
  /// it before and after leaves the army as it was, and one that is in it
  /// before and after takes its place. Null when that does not settle it.
  List<Unit>? _armyAfter() {
    final last = _lastArmy[me];
    if (last == null || !identical(last.cargo, state.cargo)) return null;
    final before = last.units, now = myUnits, part = last.army;
    if (identical(before, now)) return part;
    if (before.length != now.length) return null;
    List<int>? changed;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      if (sameEntry(before[i], now[i])) continue;
      (changed ??= []).add(i);
      if (changed.length > 4) return null;
    }
    if (changed == null) {
      _lastArmy[me] = _LastArmy(now, state.cargo, part);
      return part;
    }
    List<Unit>? out;
    List<int>? places;
    for (final i in changed) {
      final was = _inArmy(before[i]), isNow = _inArmy(now[i]);
      if (was != isNow) return null;
      if (!was) continue;
      // Where the old entry stood in the army (it must stand there once).
      var at = -1;
      for (var j = 0; j < part.length; j++) {
        if (!sameEntry(part[j], before[i])) continue;
        if (at >= 0) return null;
        at = j;
      }
      if (at < 0) return null;
      (out ??= part.sublist(0))[at] = now[i];
      (places ??= []).add(at);
    }
    final result = out ?? part;
    if (out != null) ListChanges.replaced(out, part, places!);
    _lastArmy[me] = _LastArmy(now, state.cargo, result);
    return result;
  }

  bool _inArmy(Unit u) =>
      u.isCombatUnit &&
      u.type != UnitType.commander &&
      !u.isAir &&
      !u.isNaval &&
      !state.isEmbarked(u.id);

  /// Whether the way by land from [probe] to [target] is shut or a long
  /// detour (walls, water, a mountain range): then the sky or the sea is the
  /// better way.
  bool landWayShutOrLong(Unit probe, Position target) {
    final route = PathFinder.path(state, probe, target, maxNodes: 6000);
    if (route == null) return true;
    return route.length > probe.position.manhattanDistance(target) * 1.4 + 6;
  }

  /// Armed ships.
  List<Unit> get navy => myUnits.where((u) => u.isCombatUnit && u.isNaval).toList();

  /// Armed aircraft.
  List<Unit> get airForce => myUnits.where((u) => u.isCombatUnit && u.isAir && !u.spec.expendable).toList();

  /// The enemy aircraft in sight, which the air defence is built to match.
  late final int enemyAircraft = visibleEnemyUnits.where((u) => u.isAir && !u.spec.expendable).length;

  /// Flak towers against enemy aircraft: one per city up to three, more for a large air force (one per three aircraft).
  int get flakTowersWanted => max(myCities.length.clamp(1, 3), min(8, (enemyAircraft + 2) ~/ 3));

  /// SAM launchers against enemy aircraft: one, and one more per five of them.
  int get samLaunchersWanted => min(4, 1 + enemyAircraft ~/ 5);

  /// Whether the AI has seen enemy aircraft or an enemy airfield.
  late final bool enemyAirSeen = visibleEnemyUnits.any((u) => u.isAir) ||
      anyVisibleEnemyBuilding((b) => b.type == BuildingType.airfield);

  /// Armed aerial drones in sight.
  late final bool enemyDronesSeen = visibleEnemyUnits.any((u) => u.spec.role == CombatRole.drone);

  /// Enemy ships in sight.
  late final List<Unit> visibleEnemyShips = visibleEnemyUnits.where((u) => u.isNaval).toList();

  /// Every other player still in the game (a view for choosing doctrines
  /// sees them all, at war or not).
  late final List<String> opponentsAndNeutrals = [
    for (final id in state.activePlayerIds)
      if (id != me && !state.diplomacy.alliesOf(me).contains(id)) id,
  ];

  /// The army strength of [owner] (everything it has, seen or not).
  double strengthOfPlayer(String owner) {
    final units = state.units;
    var sum = 0.0;
    String? asked;
    var theirs = false;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (!identical(u.ownerID, asked)) theirs = (asked = u.ownerID) == owner;
      if (theirs && u.isCombatUnit && u.type != UnitType.commander) sum = sum + powerOf(state, u);
    }
    return sum;
  }

  /// How many of my fighting units have the role [role] (the air roles fighter, bomber and helicopter are held by aircraft alone, so
  /// "over the air force" of 6.5 and "over every fighting unit" are the same today): two aircraft of the role fighter are two fighters whatever their
  /// type (the arsenal concept, 6.5: the counts by role replace the counts by type).
  int roleCount(CombatRole role) {
    final units = myUnits;
    var n = 0;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (u.isCombatUnit && u.spec.role == role) n++;
    }
    return n;
  }

  /// The strength of [mine] against [theirs]: `powerOf` of each unit times how well its type hits the opposing mix, blended with 1.0 by
  /// [weight] (`ArsenalSkill.counterWeight`; 0 gives the plain sum of `powerOf`, so a level without the dial compares as before). The
  /// raw `strengthOf` and `powerOf` that the network sees are unchanged (C-04). The logic is in `CounterPicker.matchupPower`.
  double matchupPower(List<Unit> mine, List<Unit> theirs, {required double weight}) =>
      CounterPicker.matchupPower(this, mine, theirs, weight: weight);

  /// The strength of one unit against [theirs] as [matchupPower] sums it, for a loop that asks for many units against one opposing mix.
  double Function(Unit) matchupPowerOf(List<Unit> theirs, {required double weight}) =>
      CounterPicker.matchupPowerOf(this, theirs, weight: weight);

  /// Enemy flak towers (aircraft stay out of their reach).
  late final List<Building> knownEnemyFlak =
      enemyBuildings.where((b) => b.type == BuildingType.flakTower).toList();

  static double strengthOf(Unit u) {
    final cap = u.combatCapability;
    if (cap == null) return 0;
    return cap.attackValue * 1.5 + cap.defenseValue + cap.currentHealth / 10;
  }

  /// [strengthOf] with the attack bonus its owner's mastery gives the unit's
  /// line in [state] and the rank of the unit (the health that mastery adds is
  /// in the unit's current health already). Equal to [strengthOf] for an owner without mastery.
  /// Technology bonuses are not in it, as before.
  static double powerOf(GameState state, Unit u) {
    final cap = u.combatCapability;
    if (cap == null) return 0;
    final f = MasteryRules.attackFactor(state, u.ownerID, u.type);
    // Veterans: the rank is a factor of its own next to the mastery (as in a
    // fight), and an Elite's defence point counts.
    if (cap.xp >= VeteranRules.veteranXp) {
      return cap.attackValue * f * VeteranRules.attackFactor(u) * 1.5 +
          cap.defenseValue +
          VeteranRules.defencePoints(u) +
          cap.currentHealth / 10;
    }
    if (f == 1.0) return cap.attackValue * 1.5 + cap.defenseValue + cap.currentHealth / 10;
    return cap.attackValue * f * 1.5 + cap.defenseValue + cap.currentHealth / 10;
  }

  /// The raw army strength (attack, defence and health as they stand, no
  /// bonus of mastery): what the neural net is shown, unchanged.
  double get armyStrength => _armyStrength;

  /// The strength of my army as the rules judge it: [armyStrength] with the
  /// attack bonus of the mastery of each unit's line (see [powerOf]). The same
  /// as [armyStrength] while no mastery has been bought.
  double get armyPower => state.researchOf(me).mastery.isEmpty ? _armyStrength : _armyPower;

  late final double _armyPower = _powerAfter() ?? _powerOfArmy();

  double _powerOfArmy() {
    final power = army.fold(0.0, (s, u) => s + powerOf(state, u));
    _lastPower[me] = _LastPower((myUnits, state.cargo, state.researchOf(me), power));
    return power;
  }

  /// The list of my units, the cargo, my research and the army power of the last view.
  static final Map<String, _LastPower> _lastPower = {};

  /// As [_strengthAfter], for [_armyPower] (which depends on my research as well).
  double? _powerAfter() {
    final last = _lastPower[me]?.r;
    if (last == null || !identical(last.$2, state.cargo) || !identical(last.$3, state.researchOf(me))) return null;
    final before = last.$1, now = myUnits;
    if (identical(before, now)) return last.$4;
    if (before.length != now.length) return null;
    var changed = 0;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (++changed > 4) return null;
      final inA = _inArmy(a), inB = _inArmy(b);
      if (inA != inB || (inA && powerOf(state, a) != powerOf(state, b))) return null;
    }
    _lastPower[me] = _LastPower((now, state.cargo, last.$3, last.$4));
    return last.$4;
  }

  late final double _armyStrength = _strengthAfter() ?? _strengthOfArmy();

  double _strengthOfArmy() {
    final strength = army.fold(0.0, (s, u) => s + strengthOf(u));
    _lastStrength[me] = _LastStrength((myUnits, state.cargo, strength));
    return strength;
  }

  /// The list of my units, the cargo and the army strength of the last view.
  static final Map<String, _LastStrength> _lastStrength = {};

  /// The army strength of the last view, when my units differ from its units
  /// in a few entries only, each in the army before and after with the same
  /// strength or out of it both times: then the same numbers are added in
  /// the same order. Null when that does not settle it.
  double? _strengthAfter() {
    final last = _lastStrength[me]?.r;
    if (last == null || !identical(last.$2, state.cargo)) return null;
    final before = last.$1, now = myUnits;
    if (identical(before, now)) return last.$3;
    if (before.length != now.length) return null;
    var changed = 0;
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (++changed > 4) return null;
      final inA = _inArmy(a), inB = _inArmy(b);
      if (inA != inB || (inA && strengthOf(a) != strengthOf(b))) return null;
    }
    _lastStrength[me] = _LastStrength((now, state.cargo, last.$3));
    return last.$3;
  }

  /// Ids of the other players that still own anything (a city, a barracks, any
  /// building or any unit), so a player who lost the capital is still a target.
  /// The owners of enemy buildings, then of enemy fighters, each once in the
  /// order of first appearance (a look through the few found so far).
  List<String> get enemyOwnersWithCities {
    final out = <String>[..._holdings.keys];
    String? last;
    void add(String o) {
      if (identical(o, last)) return;
      last = o;
      if (!_listed(out, o)) out.add(o);
    }

    final units = enemyUnits;
    for (var i = 0; i < units.length; i++) {
      if (units[i].isCombatUnit) add(units[i].ownerID);
    }
    return out;
  }

  /// The city of [owner] that is its capital (whose fall starts the countdown), or null.
  String? enemyCapitalOf(String owner) => CapitalRules.applies(state) ? state.capitals[owner] : null;

  /// Where to hit [owner] next: a city first, then a barracks, then any other
  /// building, then fighters. Nearest to [from] within each kind; the own
  /// captured capital comes before all, and its owner's capital counts as nearer.
  Position? attackTargetOf(String owner, Position from) {
    final holding = _holdings[owner];
    if (holding != null) {
      final of = holding.cities.isNotEmpty
          ? holding.cities
          : (holding.barracks.isNotEmpty ? holding.barracks : _allOf(holding, owner));
      final claim = CapitalRules.claimOf(state, me);
      final capital = enemyCapitalOf(owner);
      var best = of[0].position;
      var bestDistance = 0;
      for (var i = 0; i < of.length; i++) {
        final p = of[i].position;
        if (claim != null && of[i].id == claim.cityId) return p;
        final d = p.manhattanDistance(from) - (of[i].id == capital ? AiPlan.capitalBonus : 0);
        if (i == 0 || d < bestDistance) {
          bestDistance = d;
          best = p;
        }
      }
      return best;
    }
    // No building: the nearest fighter.
    final units = _enemyUnitsByOwner[owner];
    if (units == null) return null;
    Position? best;
    var bestDistance = 0;
    for (var i = 0; i < units.length; i++) {
      if (!units[i].isCombatUnit) continue;
      final p = units[i].position;
      final d = p.manhattanDistance(from);
      if (best == null || d < bestDistance) {
        bestDistance = d;
        best = p;
      }
    }
    return best;
  }

  /// The enemy cities of [owner] (a new list).
  List<Building> citiesOf(String owner) => [...?_holdings[owner]?.cities];

  double armyStrengthOf(String owner) {
    final units = _seenByOwner[owner] ?? const <Unit>[];
    var s = 0.0;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (u.isCombatUnit) s = s + powerOf(state, u);
    }
    return s;
  }

  int armySizeOf(String owner) {
    final units = _seenByOwner[owner] ?? const <Unit>[];
    var n = 0;
    for (var i = 0; i < units.length; i++) {
      if (units[i].isCombatUnit) n++;
    }
    return n;
  }

  /// Enemy towers I can see.
  late final List<Building> visibleEnemyTowers = visibleEnemyBuildings
      .where((b) => b.type == BuildingType.defensiveTower)
      .toList();

  /// Enemy towers the AI knows about: those in sight, plus the ones around an
  /// enemy city (cities are always known, and towers do not move).
  late final List<Building> knownEnemyTowers = _knownEnemyTowers();

  List<Building> _knownEnemyTowers() {
    final towers = _enemyTowerList, out = <Building>[];
    for (var i = 0; i < towers.length; i++) {
      final t = towers[i];
      if (knowsTower(t)) out.add(t);
    }
    return out;
  }

  /// The towers of all opponents, seen or not, in the order of the buildings (read only): [knownEnemyTowers] are those
  /// of them that pass [knowsTower]. A question about the few towers near one unit looks here and asks only about
  /// those, instead of having the whole list made for one view.
  List<Building> get enemyTowers => _enemyTowerList;

  /// Whether the tower [t] of an opponent is known: near one of its cities, or in sight (the same as being in
  /// [visibleEnemyTowers], without filtering every enemy building for it).
  bool knowsTower(Building t) {
    final cities = _enemyCityList;
    for (var j = 0; j < cities.length; j++) {
      if (cities[j].position.manhattanDistance(t.position) <= 14) return true;
    }
    return visible(t.position);
  }

  static bool _isTower(Building b) => b.type == BuildingType.defensiveTower;

  /// Tower reach (a tower shoots this far, once per round).
  static const int towerRange = 5;

  /// The mean health of my fighters (what a tower's shot has to get through
  /// per unit), 100 with none.
  late final double _armyHealth = () {
    final a = army;
    if (a.isEmpty) return 100.0;
    return a.fold(0.0, (s, u) => s + u.currentHealth) / a.length;
  }();

  /// How many fighters of mine stand on one tile, on average (at least 1): a
  /// shot's overflow can fell this many at most.
  late final double _armyStack = () {
    final a = army;
    if (a.isEmpty) return 1.0;
    final tiles = <int>{for (final u in a) (u.position.x + 16384) * 32768 + (u.position.y + 16384)};
    return max(1.0, a.length / tiles.length);
  }();

  /// How many of my units [tower] fells in a round, in expectation: every
  /// shot goes at another tile and its damage runs through that stack, so it
  /// fells damage / health units, at most a stack of them. Deterministic.
  double towerKills(Building tower) {
    if (tower.type == BuildingType.cityCenter) return 0; // a city centre does not shoot
    final t = tower is DefensiveTower
        ? tower
        : DefensiveTower(
            id: '', position: tower.position, level: tower.level, baseAttackValue: 10, ownerID: tower.ownerID);
    final damage = t.attackValue * (1 + ResearchRules.attackBonus(state, tower.ownerID, UnitType.virtualTower));
    return t.shots * min(damage / _armyHealth, _armyStack);
  }

  // ---- towers fall by damage (docs/tower-breach.md) ----------------------------

  /// A tower is not worth attacking when the army needs more rounds than this
  /// to break it (it is repaired a tenth of its health every round).
  static const int maxBreakRounds = 5;

  /// What my units within [radius] of [tower] do to its health in a round
  /// (melee: the four neighbouring tiles hold one unit each at best, so the
  /// four hardest hitters; ranged, siege, ships: all of them), and the part
  /// of it that melee units do. Aircraft count when [air] is set.
  (int, int) damagePerRound(Building tower, {int radius = 12, bool air = true}) {
    var ranged = 0;
    final melee = <int>[];
    for (final u in myUnits) {
      if (!u.isCombatUnit || u.type == UnitType.commander) continue;
      if (u.isAir && !air) continue;
      if (u.position.manhattanDistance(tower.position) > radius) continue;
      final d = CombatRules.damageToBuilding(state, u);
      if (CombatRules.isMeleeCapturer(u)) {
        melee.add(d);
      } else {
        ranged += d;
      }
    }
    melee.sortSame((a, b) => b.compareTo(a));
    final top = melee.take(4).fold(0, (a, b) => a + b);
    return (ranged + top, top);
  }

  /// Rounds my army near [tower] needs to bring it into breach (below a
  /// quarter of its health), against its repair of a tenth of the maximum a
  /// round; null when it never gets there. 0 when it is in breach already.
  int? roundsToBreach(Building tower, {int radius = 12, bool air = true}) {
    if (CombatRules.inBreach(tower)) return 0;
    final need = tower.currentHealth - (tower.maxHealth * 0.25).ceil() + 1;
    final net = damagePerRound(tower, radius: radius, air: air).$1 - (tower.maxHealth * 0.1).ceil();
    if (net <= 0) return null;
    return (need / net).ceil();
  }

  /// Rounds my army needs to wear [tower] down to 0 (siege, ranged, ships and
  /// aircraft only: melee leaves it at 1); null when it never does.
  int? roundsToDemolish(Building tower, {int radius = 12, bool air = true}) {
    final all = damagePerRound(tower, radius: radius, air: air);
    final net = all.$1 - all.$2 - (tower.maxHealth * 0.1).ceil();
    if (net <= 0) return null;
    return (tower.currentHealth / net).ceil();
  }

  /// Whether my army is worth sending against [tower]: it brings the tower
  /// into breach within [maxBreakRounds] rounds, and the fighters it fells
  /// meanwhile ([towerKills] a round) are no more than a third of the army.
  /// Aircraft (which the tower cannot shoot) only need the rounds.
  bool canBreak(Building tower, {int radius = 12}) {
    final rounds = roundsToBreach(tower, radius: radius);
    if (rounds == null || rounds > maxBreakRounds) return false;
    if (rounds == 0) return true;
    final lost = rounds * towerKills(tower);
    return lost <= army.length / 3 + 1;
  }

  /// Whether my siege and ranged units alone (melee units not counted) wear
  /// [tower] down faster than it is repaired: the army can wait for them to
  /// open it before the rest goes into its reach.
  bool siegeOpens(Building tower, {int radius = 20}) {
    final all = damagePerRound(tower, radius: radius);
    return all.$1 - all.$2 > 1.2 * (tower.maxHealth * 0.1).ceil();
  }

  /// Whether enough of my siege and ranged units stand within [radius] of
  /// [tower] to go in together: they wear it into breach in two rounds, or
  /// four fifths of all they have stand there already.
  bool siegeGathered(Building tower, {int radius = 9}) {
    final near = damagePerRound(tower, radius: radius);
    final all = damagePerRound(tower, radius: 60);
    final nearRanged = near.$1 - near.$2, allRanged = all.$1 - all.$2;
    final need = (tower.currentHealth - (tower.maxHealth * 0.25).ceil()) / 2 + (tower.maxHealth * 0.1).ceil();
    return nearRanged >= need || nearRanged >= 0.8 * allRanged;
  }

  /// How many siege units of the cheapest kind [tower] needs to be brought
  /// into breach in [rounds] rounds (repair counted), at most 30.
  int siegeUnitsFor(Building tower, UnitType type, {int rounds = 4}) {
    final spec = UnitSpecs.of(type);
    final factor = spec.buildingDamage > 0 ? spec.buildingDamage : 1;
    final per = max(
        1.0,
        spec.attack *
            factor *
            (1 + ResearchRules.attackBonus(state, me, type) + MasteryRules.buildingDamageBonus(state.researchOf(me))));
    final need = tower.currentHealth - (tower.maxHealth * 0.25).ceil() + 1;
    final wanted = (need / rounds + tower.maxHealth * 0.1) / per;
    return wanted.isFinite ? wanted.ceil().clamp(1, 30) : 30;
  }

  /// How many fighters a siege of the visible towers needs: the towers fell
  /// units each round ([towerKills]), so the army must be big enough to break
  /// through before it runs out. 0 when no tower is in sight.
  int get siegeSize => knownEnemyTowers.isEmpty
      ? 0
      : 20 + knownEnemyTowers.fold(0, (sum, t) => sum + _siegeWeight(t));

  /// The fighters one tower adds to a siege: 3, and 2.5 for each unit it fells per round.
  int _siegeWeight(Building t) => 3 + (2.5 * towerKills(t)).round();

  /// The wall the army should break open first on its way to [target], or null
  /// if the way is open. Plans the cheapest route in which walls can be broken
  /// (a wall tile costs more the more health it has) and tiles under tower
  /// fire cost extra, so the plan prefers the weakest and least covered side
  /// even if several walls must fall. The first wall on that route is the
  /// breach; once it is gone the plan is made again.
  Building? findBreach(Unit probe, Position target) {
    if (PathFinder.path(state, probe, target, maxNodes: 8000) != null) return null;
    // Tiles are keyed by one integer (hashing positions is the bulk of the
    // work otherwise), and each tile's cost is worked out once; the search,
    // its order and its sums are the same as with positions.
    int key(int x, int y) => (x + 16384) * 32768 + (y + 16384);
    final tx = target.x, ty = target.y;
    final sx = probe.position.x, sy = probe.position.y;
    // Each tile's cost (worked out once), its distance and the step that
    // reached it are kept in arrays around the start, stamped per search, and
    // in maps for tiles farther off: the same values as with maps alone.
    if (++_breachGen >= 0x3fffffff) {
      _breachCostStamp.fillRange(0, _breachCostStamp.length, 0);
      _breachDistStamp.fillRange(0, _breachDistStamp.length, 0);
      _breachFromStamp.fillRange(0, _breachFromStamp.length, 0);
      _breachBlockedStamp.fillRange(0, _breachBlockedStamp.length, 0);
      _breachWallStamp.fillRange(0, _breachWallStamp.length, 0);
      _breachUnitStamp.fillRange(0, _breachUnitStamp.length, 0);
      _breachCoverStamp.fillRange(0, _breachCoverStamp.length, 0);
      _breachGen = 1;
    }
    final gen = _breachGen;
    const size = _breachSize;
    // The arrays lie around the start, shifted towards the target (the start stays well inside): the search goes that
    // way, and a tile outside them costs look-ups in maps.
    final ox = sx - size ~/ 2 + ((tx - sx) ~/ 2).clamp(-96, 96), oy = sy - size ~/ 2 + ((ty - sy) ~/ 2).clamp(-96, 96);
    int slot(int x, int y) {
      final ix = x - ox, iy = y - oy;
      return ix >= 0 && ix < size && iy >= 0 && iy < size ? ix * size + iy : -1;
    }

    // The tiles with a building that blocks (an opponent's, not a wall, not the
    // target) are stamped in an array around the start.
    final blockedStamp = _breachBlockedStamp;
    final buildings = state.buildings;
    for (var i = 0; i < buildings.length; i++) {
      final b = buildings[i];
      if (b is Wall || !_isOpponent(b.ownerID)) continue;
      final p = b.position;
      if (p == target) continue;
      final slotAt = slot(p.x, p.y);
      if (slotAt >= 0) blockedStamp[slotAt] = gen;
    }
    // Few searches get beyond the arrays (a big map has most of its buildings
    // and units out there): those sets are made when one does.
    Set<int>? farBlockedKept, farUnitsKept;
    Set<int> farBlocked() => farBlockedKept ??= {
          for (final b in buildings)
            if (b is! Wall && _isOpponent(b.ownerID) && b.position != target && slot(b.position.x, b.position.y) < 0)
              key(b.position.x, b.position.y),
        };
    Set<int> farUnits() => farUnitsKept ??= {
          for (final u in state.units)
            if (_isOpponent(u.ownerID) && slot(u.position.x, u.position.y) < 0) key(u.position.x, u.position.y),
        };
    // The opponents' walls and the tiles their units stand on, stamped the same
    // way (of two walls on one tile the later one of the list counts).
    final wallStamp = _breachWallStamp, unitStamp = _breachUnitStamp;
    final farWalls = <int, Wall>{};
    for (final b in _part(state.buildings, 'anyWall', (Building b) => b is Wall)) {
      if (b is! Wall || !_isOpponent(b.ownerID)) continue;
      final p = b.position;
      final at = slot(p.x, p.y);
      if (at < 0) {
        farWalls[key(p.x, p.y)] = b;
      } else {
        wallStamp[at] = gen;
        _breachWalls[at] = b;
      }
    }
    final units = state.units;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (!_isOpponent(u.ownerID)) continue;
      final p = u.position;
      final at = slot(p.x, p.y);
      if (at >= 0) unitStamp[at] = gen;
    }
    final towers = knownEnemyTowers;
    // What the towers add to each tile of the window, entered tower by tower in their order (the same sums as asking
    // every tower about the tile) when the search first asks for a cost.
    final coverStamp = _breachCoverStamp, cover = _breachCover;
    var covered = false;
    void enterCover() {
      covered = true;
      for (final t in towers) {
        final weight = 0.5 + towerKills(t) / 4;
        final cx = t.position.x, cy = t.position.y;
        for (var dx = -towerRange; dx <= towerRange; dx++) {
          final reach = towerRange - dx.abs();
          for (var dy = -reach; dy <= reach; dy++) {
            final at = slot(cx + dx, cy + dy);
            if (at < 0) continue;
            if (coverStamp[at] != gen) {
              coverStamp[at] = gen;
              cover[at] = 1.0;
            }
            cover[at] += weight;
          }
        }
      }
    }

    double costAt(int x, int y, int k) {
      if (!covered) enterCover();
      final at = slot(x, y);
      var c = 1.0;
      if (at >= 0) {
        if (coverStamp[at] == gen) c = cover[at];
      } else {
        for (final t in towers) {
          if ((t.position.x - x).abs() + (t.position.y - y).abs() <= towerRange) {
            c += 0.5 + towerKills(t) / 4;
          }
        }
      }
      final Wall? w = at < 0 ? farWalls[k] : (wallStamp[at] == gen ? _breachWalls[at] : null);
      if (w != null) c += w.currentHealth / 150.0;
      if (at < 0 ? farUnits().contains(k) : unitStamp[at] == gen) c += 3;
      return c;
    }

    bool enterable(int x, int y) {
      if (!state.map.isWalkableAt(x, y)) return false;
      final at = slot(x, y);
      return at < 0 ? !farBlocked().contains(key(x, y)) : blockedStamp[at] != gen;
    }

    // A route ends at the target and only steps on enterable tiles. If the
    // target's area of such tiles is small and the probe is not next to it,
    // there is no route and the search below could only fail (it would look
    // at up to 40000 tiles first).
    if (sx != tx || sy != ty) {
      if (!enterable(tx, ty)) return null;
      if (TileArea.cutOff(tx, ty, enterable, 3000, sx, sy)) return null;
    }
    final farCost = <int, double>{}, farDist = <int, double>{};
    final farFrom = <int, int>{};
    final map = state.map;
    final costs = _breachCost, dists = _breachDist, froms = _breachFrom;
    final costStamp = _breachCostStamp, distStamp = _breachDistStamp, fromStamp = _breachFromStamp;
    final open = CostHeap();
    final targetKey = key(tx, ty);
    final startAt = slot(sx, sy);
    distStamp[startAt] = gen;
    dists[startAt] = 0;
    open.add(((sx - tx).abs() + (sy - ty).abs()).toDouble(), sx, sy);
    var explored = 0;
    while (open.isNotEmpty && explored < 40000) {
      open.removeFirst();
      final f = open.lastCost, px = open.lastX, py = open.lastY;
      final pk = key(px, py);
      final pat = slot(px, py);
      final d = pat < 0 ? (farDist[pk] ?? double.infinity) : (distStamp[pat] == gen ? dists[pat] : double.infinity);
      if (f > d + ((px - tx).abs() + (py - ty).abs()).toDouble() + 1e-9) continue;
      if (pk == targetKey) break;
      explored++;
      // The four neighbours in the order east, west, south, north, written out
      // one after the other (a loop over them keeps a dozen values on the stack).
      {
        final nx = px + 1, ny = py;
        if (map.isWalkableAt(nx, ny)) {
          final ix = nx - ox, iy = ny - oy;
          if (ix >= 0 && ix < size && iy >= 0 && iy < size) {
            final at = ix * size + iy;
            if (blockedStamp[at] != gen) { // units can be fought, so they only cost extra
              final double c;
              if (costStamp[at] == gen) {
                c = costs[at];
              } else {
                c = costAt(nx, ny, key(nx, ny));
                costStamp[at] = gen;
                costs[at] = c;
              }
              final nd = d + c;
              if (nd < (distStamp[at] == gen ? dists[at] : double.infinity)) {
                distStamp[at] = gen;
                dists[at] = nd;
                fromStamp[at] = gen;
                froms[at] = 0;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          } else {
            final nk = key(nx, ny);
            if (!farBlocked().contains(nk)) {
              final nd = d + (farCost[nk] ??= costAt(nx, ny, nk));
              if (nd < (farDist[nk] ?? double.infinity)) {
                farDist[nk] = nd;
                farFrom[nk] = pk;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          }
        }
      }
      {
        final nx = px - 1, ny = py;
        if (map.isWalkableAt(nx, ny)) {
          final ix = nx - ox, iy = ny - oy;
          if (ix >= 0 && ix < size && iy >= 0 && iy < size) {
            final at = ix * size + iy;
            if (blockedStamp[at] != gen) { // units can be fought, so they only cost extra
              final double c;
              if (costStamp[at] == gen) {
                c = costs[at];
              } else {
                c = costAt(nx, ny, key(nx, ny));
                costStamp[at] = gen;
                costs[at] = c;
              }
              final nd = d + c;
              if (nd < (distStamp[at] == gen ? dists[at] : double.infinity)) {
                distStamp[at] = gen;
                dists[at] = nd;
                fromStamp[at] = gen;
                froms[at] = 1;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          } else {
            final nk = key(nx, ny);
            if (!farBlocked().contains(nk)) {
              final nd = d + (farCost[nk] ??= costAt(nx, ny, nk));
              if (nd < (farDist[nk] ?? double.infinity)) {
                farDist[nk] = nd;
                farFrom[nk] = pk;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          }
        }
      }
      {
        final nx = px, ny = py + 1;
        if (map.isWalkableAt(nx, ny)) {
          final ix = nx - ox, iy = ny - oy;
          if (ix >= 0 && ix < size && iy >= 0 && iy < size) {
            final at = ix * size + iy;
            if (blockedStamp[at] != gen) { // units can be fought, so they only cost extra
              final double c;
              if (costStamp[at] == gen) {
                c = costs[at];
              } else {
                c = costAt(nx, ny, key(nx, ny));
                costStamp[at] = gen;
                costs[at] = c;
              }
              final nd = d + c;
              if (nd < (distStamp[at] == gen ? dists[at] : double.infinity)) {
                distStamp[at] = gen;
                dists[at] = nd;
                fromStamp[at] = gen;
                froms[at] = 2;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          } else {
            final nk = key(nx, ny);
            if (!farBlocked().contains(nk)) {
              final nd = d + (farCost[nk] ??= costAt(nx, ny, nk));
              if (nd < (farDist[nk] ?? double.infinity)) {
                farDist[nk] = nd;
                farFrom[nk] = pk;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          }
        }
      }
      {
        final nx = px, ny = py - 1;
        if (map.isWalkableAt(nx, ny)) {
          final ix = nx - ox, iy = ny - oy;
          if (ix >= 0 && ix < size && iy >= 0 && iy < size) {
            final at = ix * size + iy;
            if (blockedStamp[at] != gen) { // units can be fought, so they only cost extra
              final double c;
              if (costStamp[at] == gen) {
                c = costs[at];
              } else {
                c = costAt(nx, ny, key(nx, ny));
                costStamp[at] = gen;
                costs[at] = c;
              }
              final nd = d + c;
              if (nd < (distStamp[at] == gen ? dists[at] : double.infinity)) {
                distStamp[at] = gen;
                dists[at] = nd;
                fromStamp[at] = gen;
                froms[at] = 3;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          } else {
            final nk = key(nx, ny);
            if (!farBlocked().contains(nk)) {
              final nd = d + (farCost[nk] ??= costAt(nx, ny, nk));
              if (nd < (farDist[nk] ?? double.infinity)) {
                farDist[nk] = nd;
                farFrom[nk] = pk;
                open.add(nd + ((nx - tx).abs() + (ny - ty).abs()).toDouble(), nx, ny);
              }
            }
          }
        }
      }
    }
    final targetAt = slot(tx, ty);
    final reached = targetAt < 0 ? farFrom.containsKey(targetKey) : _breachFromStamp[targetAt] == gen;
    if (!reached) return null;
    // Walk the route back to the start; the wall nearest the army is the breach.
    Building? breach;
    var cx = tx, cy = ty;
    while (cx != sx || cy != sy) {
      final ck = key(cx, cy);
      final at = slot(cx, cy);
      final Wall? w = at < 0 ? farWalls[ck] : (wallStamp[at] == gen ? _breachWalls[at] : null);
      if (w != null) breach = w;
      if (at < 0) {
        final prev = farFrom[ck]!;
        cx = prev ~/ 32768 - 16384;
        cy = prev % 32768 - 16384;
      } else {
        final di = _breachFrom[at];
        if (di == 0) {
          cx -= 1;
        } else if (di == 1) {
          cx += 1;
        } else if (di == 2) {
          cy -= 1;
        } else {
          cy += 1;
        }
      }
    }
    return breach;
  }

  static const _breachSize = 512;
  static final Float64List _breachCost = Float64List(_breachSize * _breachSize);
  static final Float64List _breachDist = Float64List(_breachSize * _breachSize);
  static final Uint8List _breachFrom = Uint8List(_breachSize * _breachSize);
  static final Int32List _breachCostStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachDistStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachFromStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachBlockedStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachWallStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachUnitStamp = Int32List(_breachSize * _breachSize);
  static final Int32List _breachCoverStamp = Int32List(_breachSize * _breachSize);
  static final Float64List _breachCover = Float64List(_breachSize * _breachSize);
  static final List<Wall?> _breachWalls = List.filled(_breachSize * _breachSize, null);
  static int _breachGen = 0;

  /// Fighters a siege needs when the army works at [near] (the wall to break,
  /// or the target itself). Towers that cover the firing positions around
  /// [near] bleed the army for the whole breach; the others only for the last
  /// dash to the target. 0 when no tower is known.
  int siegeNeed(Position near) {
    if (knownEnemyTowers.isEmpty) return 0;
    var need = 20.0;
    for (final t in knownEnemyTowers) {
      final weight = _siegeWeight(t);
      final covers = t.position.manhattanDistance(near) <= towerRange + 3;
      need += covers ? weight : weight * 0.25;
    }
    return need.round();
  }

  /// How far [tower] shoots (its owner's research included).
  int towerRangeOf(Building tower) => _rangeOf(tower);

  int _rangeOf(Building tower) => _towerRanges[tower.ownerID] ??=
      towerRange + ResearchRules.towerRangeBonus(state, tower.ownerID);

  /// Tower reach per owner (asked for every tile a move or a step looks at).
  final Map<String, int> _towerRanges = {};

  // The visible enemy towers as numbers (made on the first question: the
  // list never changes): their places and how far each shoots.
  Int32List? _towerX, _towerY, _towerReach;

  void _makeTowerTable() {
    final towers = knownEnemyTowers;
    final n = towers.length;
    final xs = Int32List(n), ys = Int32List(n), rs = Int32List(n);
    for (var i = 0; i < n; i++) {
      final t = towers[i];
      xs[i] = t.position.x;
      ys[i] = t.position.y;
      rs[i] = _rangeOf(t);
    }
    _towerX = xs;
    _towerY = ys;
    _towerReach = rs;
  }

  /// Whether [p] is within reach of a visible enemy tower.
  bool inTowerRange(Position p) => _towerWithin(p, 0);

  /// Whether a visible enemy tower reaches [p] with [extra] tiles more.
  bool _towerWithin(Position p, int extra) {
    if (_towerReach == null) _makeTowerTable();
    final xs = _towerX!, ys = _towerY!, rs = _towerReach!;
    final px = p.x, py = p.y;
    for (var i = 0, n = xs.length; i < n; i++) {
      if ((xs[i] - px).abs() + (ys[i] - py).abs() <= rs[i] + extra) return true;
    }
    return false;
  }

  /// Whether [p] is a place to keep out of: within reach of a visible enemy
  /// tower, or (random events) in the ring of a meteorite or on land a flood
  /// stands on or reaches next round.
  bool inDanger(Position p) =>
      inTowerRange(p) || (state.eventFrequency.isOn && TerrainEvents.hazardAt(state, p));

  /// Whether new units appearing at or next to [p] would be shot at once
  /// (tower reach plus the tiles around a building where units appear).
  bool underTowerFire(Position p) => _towerWithin(p, 2);

  /// The mean strength of one of my fighters (a tower's kills are worth this much each).
  late final double _armyUnitPower =
      army.isEmpty ? 25.0 : army.fold(0.0, (s, u) => s + powerOf(state, u)) / army.length;

  /// Rough defensive value of an enemy's army plus its towers.
  double defenceOf(String owner, {bool towers = true}) {
    final army = armyStrengthOf(owner);
    var fell = 0.0;
    if (towers) {
      final known = knownEnemyTowers;
      for (var i = 0; i < known.length; i++) {
        final t = known[i];
        if (t.ownerID == owner) fell = fell + (1 + 2 * towerKills(t)) * _armyUnitPower; // what it fells in a round
      }
    }
    return army + fell;
  }

  /// The enemy that is easiest and closest to attack, or null.
  ///
  /// With [busyDiscount] below 1, a rival that is at war with somebody else
  /// counts as that much weaker (its army is busy elsewhere).
  String? weakestNeighbour({double distanceWeight = 0.8, double busyDiscount = 1}) {
    String? best;
    var bestScore = double.infinity;
    final cities = myCities;
    List<String>? active;
    for (final owner in enemyOwnersWithCities) {
      var nearest = 1 << 30;
      for (final mine in cities) {
        final target = attackTargetOf(owner, mine.position);
        if (target == null) continue;
        final d = mine.position.manhattanDistance(target);
        if (d < nearest) nearest = d;
      }
      if (nearest == 1 << 30) continue;
      var defence = defenceOf(owner);
      if (busyDiscount < 1 &&
          (active ??= state.activePlayerIds)
              .any((o) => o != me && o != owner && DiplomacyRules.atWar(state, owner, o))) {
        defence *= busyDiscount;
      }
      final score = defence + distanceWeight * nearest;
      if (score < bestScore) {
        bestScore = score;
        best = owner;
      }
    }
    return best;
  }

  /// Enemy fighting units that could be a danger: the fighters among
  /// [visibleEnemyUnits], in order (read only).
  late final List<Unit> enemyArmy = _enemyArmy();

  List<Unit> _enemyArmy() {
    final seen = visibleEnemyUnits, out = <Unit>[];
    for (var i = 0; i < seen.length; i++) {
      if (seen[i].isCombatUnit) out.add(seen[i]);
    }
    return out;
  }

  double get enemyArmyStrength => enemyArmy.fold(0.0, (s, u) => s + powerOf(state, u));

  /// Enemy fighting units close to anything of mine, nearest first.
  List<Unit> threatsNear({int radius = 9}) => _threats[radius] ??= _sharedThreats(radius);

  /// The threats depend on the enemy's fighters and on where my buildings and
  /// my workers stand only (see [_threatsNear]): while those are the same (my
  /// fighters move, nothing else changes) the last answer is still right.
  List<Unit> _sharedThreats(int radius) {
    if (radius > _sight) return _threatsNear(radius);
    final key = (me, radius);
    final last = _lastThreats[key];
    if (last != null &&
        _sameSpots(last.buildings, myBuildings, _buildingAt) &&
        _sameSpots(last.workers, _myWorkers, _unitAt)) {
      if (identical(last.enemies, enemyUnits)) {
        if (!identical(last.buildings, myBuildings) || !identical(last.workers, _myWorkers)) {
          _lastThreats[key] = _Threats(enemyUnits, myBuildings, _myWorkers, last.threats);
        }
        return last.threats;
      }
      final kept = _threatsAfterHits(last.enemies, last.threats);
      if (kept != null) {
        _lastThreats[key] = _Threats(enemyUnits, myBuildings, _myWorkers, kept);
        return kept;
      }
    }
    final threats = _threatsNear(radius); // a fresh list, only read
    _lastThreats[key] = _Threats(enemyUnits, myBuildings, _myWorkers, threats);
    return threats;
  }

  static final Map<(String, int), _Threats> _lastThreats = {};

  /// The threats of [before] carried over to the enemy units of this view,
  /// when those only replace a few units by units on the same tile that fight
  /// as much as before (a hit): the threats depend on tiles and on fighting
  /// only, so the same entries come out in the same order, each now the unit
  /// that replaced it. Null when the lists differ in any other way.
  List<Unit>? _threatsAfterHits(List<Unit> before, List<Unit> threats) {
    final now = enemyUnits;
    if (before.length != now.length) return null;
    // At most 8 replaced units: a look through them costs less than an
    // identity map.
    final olds = <Unit>[], news = <Unit>[];
    final hint = ListChanges.between(before, now);
    for (var k = 0, count = hint?.length ?? now.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (olds.length >= 8 || a.position != b.position || a.isCombatUnit != b.isCombatUnit) {
        return null;
      }
      olds.add(a);
      news.add(b);
    }
    // Nothing replaced: the same entries.
    if (olds.isEmpty) return threats;
    // A copy (sublist copies in one go) with each entry replaced as needed.
    final out = threats.sublist(0);
    for (var i = 0; i < out.length; i++) {
      out[i] = _replacedBy(out[i], olds, news);
    }
    return out;
  }

  /// [t], or what replaced it.
  static Unit _replacedBy(Unit t, List<Unit> olds, List<Unit> news) {
    // The last entry wins, as the map it replaces.
    for (var j = olds.length - 1; j >= 0; j--) {
      if (sameEntry(olds[j], t)) return news[j];
    }
    return t;
  }

  /// My units that do not fight, in list order.
  late final List<Unit> _myWorkers =
      _part(state.units, _keyed(_workerKeys, 'workers', me), (Unit u) => u.ownerID == me && !u.isCombatUnit);

  final Map<int, List<Unit>> _threats = {};

  final Map<int, List<Unit>> _homeThreats = {};

  /// The threats of "AI defends": enemy fighters in sight on my land, or within [radius] of my buildings or of my civilians
  /// on my land. A spy or settler far from home does not count (with it the army marched to it), nor does a garrison that
  /// stays in its own city or tower.
  List<Unit> homeThreats(int radius) => _homeThreats[radius] ??= () {
        final land = Territory.of(state);
        final anchors = <Position>{
          for (final b in myBuildings) b.position,
          for (final u in _myWorkers)
            if (land.claimedBy(me, u.position)) u.position,
        };
        final threats = <(int, Unit)>[];
        for (final e in visibleEnemyUnits) {
          if (!e.isCombatUnit) continue;
          final p = e.position;
          if (!land.claimedBy(me, p) &&
              (CombatRules.hostileBuildingAt(state, me, p) != null || !anchors.any((a) => a.manhattanDistance(p) <= radius))) {
            continue;
          }
          threats.add((_distToNearestOwn(p), e));
        }
        threats.sortSame((a, b) => a.$1.compareTo(b.$1));
        return [for (final t in threats) t.$2];
      }();

  List<Unit> _threatsNear(int radius) {
    final bs = myBuildings, ws = _myWorkers;
    final anchors = _distinct([
      for (var i = 0; i < bs.length; i++) bs[i].position,
      for (var i = 0; i < ws.length; i++) ws[i].position,
    ]);
    // Each distance is worked out once instead of in every comparison; the
    // comparisons, and so the order, stay the same.
    final near = _NearGrid(anchors, radius);
    // My buildings and workers are among the eyes and see farther than
    // [radius]: an enemy this close to one of them is in sight anyway, so the
    // sight test can be skipped (the list and its order stay the same).
    final all = radius <= _sight;
    final enemies = all ? enemyUnits : enemyArmy;
    final threats = <(int, Unit)>[];
    // Enemies stand in heaps, one after another: the answers for the last
    // tile asked are kept.
    var lastX = 0, lastY = 0, lastDist = -1;
    var asked = false, lastNear = false;
    for (var i = 0; i < enemies.length; i++) {
      final e = enemies[i];
      if (all && !e.isCombatUnit) continue;
      final p = e.position;
      if (!asked || p.x != lastX || p.y != lastY) {
        asked = true;
        lastX = p.x;
        lastY = p.y;
        lastNear = near.anyWithin(p, radius);
        lastDist = -1;
      }
      if (lastNear) {
        if (lastDist < 0) lastDist = _distToNearestOwn(p);
        threats.add((lastDist, e));
      }
    }
    threats.sortSame((a, b) => a.$1.compareTo(b.$1));
    return [for (final t in threats) t.$2];
  }

  int _distToNearestOwn(Position p) {
    // Enemies stand still while I move: asked again and again per list of buildings.
    final buildings = myBuildings;
    final Map<int, int> known;
    if (identical(buildings, _nearestOwnList)) {
      known = _nearestOwnMap!;
    } else {
      known = _nearestOwn[buildings] ??= {};
      _nearestOwnList = buildings;
      _nearestOwnMap = known;
    }
    return known[(p.x + 16384) * 32768 + (p.y + 16384)] ??= () {
      var best = 1 << 30;
      final mine = myBuildings;
      for (var i = 0, count = mine.length; i < count; i++) {
        final d = mine[i].position.manhattanDistance(p);
        if (d < best) best = d;
      }
      return best;
    }();
  }

  static final Expando<Map<int, int>> _nearestOwn = Expando();

  /// The list [_distToNearestOwn] asked last, checked before the expando.
  static List<Building>? _nearestOwnList;
  static Map<int, int>? _nearestOwnMap;

  /// How many of my buildings stand within [radius] of [center]
  /// (optionally only of one [type]).
  int buildingsNear(Position center, {int radius = 8, BuildingType? type}) {
    // The counts depend on the kinds and tiles of my buildings only: they are
    // kept per player while those stay the same.
    final ref = _nearRef[me]?.r;
    Map<(int, int, BuildingType?), int> known;
    if (ref != null && _sameKindsAndSpots(ref.$1, myBuildings)) {
      known = ref.$2;
      if (!identical(ref.$1, myBuildings)) _nearRef[me] = _NearRef((myBuildings, known));
    } else {
      known = {};
      _nearRef[me] = _NearRef((myBuildings, known));
    }
    return known[(_key(center), radius, type)] ??= _buildingsNear(center, radius, type);
  }

  static final Map<String, _NearRef> _nearRef = {};

  int _buildingsNear(Position center, int radius, BuildingType? type) {
    var n = 0;
    final mine = myBuildings;
    for (var i = 0, count = mine.length; i < count; i++) {
      final b = mine[i];
      if ((type == null || b.type == type) && b.position.manhattanDistance(center) <= radius) n++;
    }
    return n;
  }

  /// My cities, least built-up first (ties: nearest to [from] first). New and
  /// captured cities get workers and buildings before the already busy ones.
  List<Building> citiesNeedingGrowth(Position from, {BuildingType? type}) {
    final list = [...myCities];
    final near = Map<Building, int>.identity();
    int built(Building c) => near[c] ??= buildingsNear(c.position, type: type);
    list.sortSame((a, b) {
      final c = built(a).compareTo(built(b));
      return c != 0
          ? c
          : a.position.manhattanDistance(from).compareTo(b.position.manhattanDistance(from));
    });
    return list;
  }

  /// The nearest of my cities to [p], or null if I have none.
  Building? nearestCity(Position p) {
    Building? best;
    var bestD = 1 << 30;
    // The part itself, not the copy [myCities] hands out: asked for every unit and tower.
    for (final c in _part(myBuildings, 'cities', _isCity)) {
      final d = c.position.manhattanDistance(p);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best;
  }
}

/// Positions sorted into square cells, to answer "is any of them within this
/// Manhattan distance of a point?" by looking only at the nearby cells (the
/// same answer as checking all of them).
class _NearGrid {
  final int _size;

  /// The cells of the box around all positions, row by row, when it is small
  /// enough: the positions of cell c are [_xs] and [_ys] from [_start][c] to
  /// [_start][c + 1]. Otherwise [_far] holds the cells by key.
  final Int32List? _start;
  final Int32List _xs, _ys;
  final Map<int, List<Position>>? _far;
  final int _x0, _y0, _width, _height;

  static final Int32List _none = Int32List(0);

  factory _NearGrid(List<Position> positions, int size) {
    final s = size < 1 ? 1 : size;
    if (positions.isEmpty) return _NearGrid._(s, null, _none, _none, null, 0, 0, 0, 0);
    var x0 = _ofSize(positions.first.x, s), x1 = x0;
    var y0 = _ofSize(positions.first.y, s), y1 = y0;
    for (final p in positions) {
      final cx = _ofSize(p.x, s), cy = _ofSize(p.y, s);
      if (cx < x0) x0 = cx;
      if (cx > x1) x1 = cx;
      if (cy < y0) y0 = cy;
      if (cy > y1) y1 = cy;
    }
    final width = x1 - x0 + 1, height = y1 - y0 + 1;
    if (width * height > 4096 + 4 * positions.length) {
      final far = <int, List<Position>>{};
      for (final p in positions) {
        (far[_cell(_ofSize(p.x, s), _ofSize(p.y, s))] ??= []).add(p);
      }
      return _NearGrid._(s, null, _none, _none, far, 0, 0, 0, 0);
    }
    // Counted per cell, then placed (the order within a cell does not matter:
    // the questions ask whether any is near, or how near the nearest is).
    final n = positions.length;
    final cellOf = Int32List(n);
    final start = Int32List(width * height + 1);
    for (var i = 0; i < n; i++) {
      final p = positions[i];
      final c = (_ofSize(p.x, s) - x0) * height + (_ofSize(p.y, s) - y0);
      cellOf[i] = c;
      start[c + 1]++;
    }
    for (var c = 0; c < width * height; c++) {
      start[c + 1] += start[c];
    }
    final fill = Int32List.fromList(start);
    final xs = Int32List(n), ys = Int32List(n);
    for (var i = 0; i < n; i++) {
      final at = fill[cellOf[i]]++;
      xs[at] = positions[i].x;
      ys[at] = positions[i].y;
    }
    return _NearGrid._(s, start, xs, ys, null, x0, y0, width, height);
  }

  _NearGrid._(this._size, this._start, this._xs, this._ys, this._far, this._x0, this._y0, this._width,
      this._height);

  static int _ofSize(int v, int size) => v >= 0 ? v ~/ size : -((-v - 1) ~/ size) - 1;
  int _of(int v) => _ofSize(v, _size);
  static int _cell(int cx, int cy) => (cx + 16384) * 32768 + (cy + 16384);

  /// The distance from [p] to the nearest position, when it is at most
  /// [radius]; otherwise [radius] + 1.
  int nearestWithin(Position p, int radius) {
    var best = radius + 1;
    if (radius < 0) return best;
    var x0 = _of(p.x - radius), x1 = _of(p.x + radius);
    var y0 = _of(p.y - radius), y1 = _of(p.y + radius);
    final start = _start;
    if (start != null) {
      if (x0 < _x0) x0 = _x0;
      if (x1 >= _x0 + _width) x1 = _x0 + _width - 1;
      if (y0 < _y0) y0 = _y0;
      if (y1 >= _y0 + _height) y1 = _y0 + _height - 1;
    } else if (_far == null) {
      return best;
    }
    final size = _size, px = p.x, py = p.y;
    final xs = _xs, ys = _ys;
    for (var cx = x0; cx <= x1; cx++) {
      final left = cx * size, right = left + size - 1;
      final nearX = px < left ? left - px : (px > right ? px - right : 0);
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * size, bottom = top + size - 1;
        final nearY = py < top ? top - py : (py > bottom ? py - bottom : 0);
        // No tile of the cell is nearer than the best so far.
        if (nearX + nearY >= best) continue;
        if (start != null) {
          final c = (cx - _x0) * _height + (cy - _y0);
          for (var j = start[c], end = start[c + 1]; j < end; j++) {
            final d = (xs[j] - px).abs() + (ys[j] - py).abs();
            if (d < best) best = d;
          }
        } else {
          final list = _far![_cell(cx, cy)];
          if (list == null) continue;
          for (final e in list) {
            final d = (e.x - px).abs() + (e.y - py).abs();
            if (d < best) best = d;
          }
        }
      }
    }
    return best;
  }

  /// Whether a position lies within [radius] of [p] (positions keyed in
  /// [except] do not count).
  bool anyWithin(Position p, int radius, {Set<int>? except}) {
    if (radius < 0) return false;
    var x0 = _of(p.x - radius), x1 = _of(p.x + radius);
    var y0 = _of(p.y - radius), y1 = _of(p.y + radius);
    final start = _start;
    if (start != null) {
      if (x0 < _x0) x0 = _x0;
      if (x1 >= _x0 + _width) x1 = _x0 + _width - 1;
      if (y0 < _y0) y0 = _y0;
      if (y1 >= _y0 + _height) y1 = _y0 + _height - 1;
    } else if (_far == null) {
      return false;
    }
    final size = _size, px = p.x, py = p.y;
    final xs = _xs, ys = _ys;
    for (var cx = x0; cx <= x1; cx++) {
      // The nearest and farthest columns of the cell from [p].
      final left = cx * size, right = left + size - 1;
      final nearX = px < left ? left - px : (px > right ? px - right : 0);
      final farX = px - left > right - px ? px - left : right - px;
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * size, bottom = top + size - 1;
        final nearY = py < top ? top - py : (py > bottom ? py - bottom : 0);
        // No tile of the cell is within reach.
        if (nearX + nearY > radius) continue;
        if (start != null) {
          final c = (cx - _x0) * _height + (cy - _y0);
          final from = start[c], end = start[c + 1];
          if (from == end) continue;
          // Every tile of the cell is within reach (and a position stands in it).
          if (except == null) {
            final farY = py - top > bottom - py ? py - top : bottom - py;
            if (farX + farY <= radius) return true;
          }
          for (var j = from; j < end; j++) {
            final ex = xs[j], ey = ys[j];
            if ((ex - px).abs() + (ey - py).abs() <= radius &&
                (except == null || !except.contains(_cell(ex, ey)))) {
              return true;
            }
          }
        } else {
          final list = _far![_cell(cx, cy)];
          if (list == null) continue;
          if (except == null) {
            final farY = py - top > bottom - py ? py - top : bottom - py;
            if (farX + farY <= radius) return true;
          }
          for (final e in list) {
            if ((e.x - px).abs() + (e.y - py).abs() <= radius &&
                (except == null || !except.contains(_cell(e.x, e.y)))) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }
}

/// Values kept in static maps are held in plain classes: a record of
/// generic lists stored in a map had its types checked on every store.
final class _LastOwners {
  final List<Object?> items;
  final List<String> owners;
  _LastOwners(this.items, this.owners);
}

final class _LastArmy {
  final List<Unit> units;
  final Map<String, List<String>> cargo;
  final List<Unit> army;
  _LastArmy(this.units, this.cargo, this.army);
}

final class _SafetyRef {
  final (List<Building>, List<Unit>, List<Building>, Map<int, double>) r;
  _SafetyRef(this.r);
}

final class _LastPower {
  final (List<Unit>, Map<String, List<String>>, Object, double) r;
  _LastPower(this.r);
}

final class _LastStrength {
  final (List<Unit>, Map<String, List<String>>, double) r;
  _LastStrength(this.r);
}

final class _NearRef {
  final (List<Building>, Map<(int, int, BuildingType?), int>) r;
  _NearRef(this.r);
}

/// See [AiView._sharedThreats]: the last answer per player and radius, with
/// what it was worked out from (a plain class: a record of lists stored in a
/// map had its generic types checked on every store).
final class _Threats {
  final List<Unit> enemies;
  final List<Building> buildings;
  final List<Unit> workers;
  final List<Unit> threats;
  _Threats(this.enemies, this.buildings, this.workers, this.threats);
}

/// Places in a list of units by grid cell, to find those near a position.
class _IndexGrid {
  final int _size;
  final CellIndex _index;

  /// Where each unit kept stands, read without going through the unit.
  final Int32List _xs, _ys;

  _IndexGrid._(this._size, this._index, this._xs, this._ys);

  /// The places of the [units] that pass [test].
  factory _IndexGrid(List<Unit> units, int size, bool Function(int) test) {
    final s = size < 1 ? 1 : size;
    final n = units.length;
    final xs = Int32List(n), ys = Int32List(n);
    final skip = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (!test(i)) {
        skip[i] = 1;
        continue;
      }
      final p = units[i].position;
      xs[i] = p.x;
      ys[i] = p.y;
    }
    return _IndexGrid._(s, CellIndex(n, s, xs, ys, skip), xs, ys);
  }

  int _of(int v) => v >= 0 ? v ~/ _size : -((-v - 1) ~/ _size) - 1;

  /// Calls [f] with the place of every position within [radius] of [p].
  void within(Position p, int radius, void Function(int) f) {
    if (radius < 0) return;
    final x0 = _of(p.x - radius), x1 = _of(p.x + radius);
    final y0 = _of(p.y - radius), y1 = _of(p.y + radius);
    final size = _size, px = p.x, py = p.y;
    final index = _index, start = index.start, items = index.items;
    for (var cx = x0; cx <= x1; cx++) {
      final left = cx * size, right = left + size - 1;
      final nearX = px < left ? left - px : (px > right ? px - right : 0);
      final farX = px - left > right - px ? px - left : right - px;
      for (var cy = y0; cy <= y1; cy++) {
        final top = cy * size, bottom = top + size - 1;
        final nearY = py < top ? top - py : (py > bottom ? py - bottom : 0);
        if (nearX + nearY > radius) continue; // the cell lies beyond reach
        final slot = index.slotOf(cx, cy);
        if (slot < 0) continue;
        final end = start[slot + 1];
        var k = start[slot];
        if (k == end) continue;
        final farY = py - top > bottom - py ? py - top : bottom - py;
        if (farX + farY <= radius) {
          // The whole cell lies within reach.
          for (; k < end; k++) {
            f(items[k]);
          }
          continue;
        }
        final xs = _xs, ys = _ys;
        for (; k < end; k++) {
          final i = items[k];
          if ((xs[i] - px).abs() + (ys[i] - py).abs() <= radius) f(i);
        }
      }
    }
  }
}

// Values kept per list in an [Expando] are held in plain classes: storing a
// value checks its type, and for a generic type like a map that check cost
// far more than the class check.

/// The list a part was last filtered from, with the part (see
/// [AiView._partAfter]).
final class _LastPart {
  final List<Object?> items;
  final List<Object?> part;
  _LastPart(this.items, this.part);

  /// The place in the part of entry [i] of the list (-1 when it is not in
  /// it). The part holds the entries that pass, in list order: the entry is
  /// looked for from where it would stand if the part were spread evenly over
  /// the list, outwards (a few changed entries are asked, once each).
  int placeIn(int i) {
    final item = items[i], n = part.length;
    if (n == 0) return -1;
    final guess = items.length <= 1 ? 0 : (i * (n - 1)) ~/ (items.length - 1);
    for (var d = 0; d < n; d++) {
      final up = guess + d, down = guess - d - 1;
      if (up < n && sameEntry(part[up], item)) return up;
      if (down >= 0 && sameEntry(part[down], item)) return down;
      if (up >= n && down < 0) break;
    }
    return -1;
  }
}

final class _Parts {
  final Map<String, List<Object?>> byKey = {};
}

/// What one owner holds in a list of enemy buildings: the cities and the barracks, each in the order of that list, and
/// [all] of its buildings once somebody asked (see [AiView._holdings]).
final class _Holding {
  final List<Building> cities = [], barracks = [];
  List<Building>? all;
}

final class _Holdings {
  final Set<String> opponents;
  final Map<String, _Holding> byOwner;
  _Holdings(this.opponents, this.byOwner);
}
