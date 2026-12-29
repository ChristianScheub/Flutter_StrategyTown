import 'dart:math' as math;
import 'dart:typed_data';

import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/map/position.dart';
import '../models/same_entry.dart';
import '../models/units/detectors.dart';
import '../models/units/stealth.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'air/air_patrols.dart';
import 'combat_rules.dart';
import 'fog_of_war.dart';
import 'research_rules.dart';
import 'territory.dart';
import 'territory_rules.dart';

/// Stealth and detection (arsenal concept 6.2.2): which units are **concealed** from a side, and the exposure that ends a concealment.
///
/// A stealth unit (`UnitSpec.stealth`) is concealed from the side `S` iff its owner is not on `S`, it is not exposed and no detector of
/// `S` found it. A detector at distance `d` finds a stealth unit of the same medium iff
/// `d <= max(1, baseRange + bonus - signature)` (Manhattan distance, the one `Vision.sees` uses); the base range is `UnitSpec.detects`
/// of a unit or [Detectors] of a building, the bonus is the sum of `Technology.detectionBonus` of the detector's owner
/// ([ResearchRules.detectionBonus]), and **a unit of the side next to the stealth unit always finds it**. Detection is shared by the
/// side ([Vision.sideOf]). Nothing here reads fog of war: concealment is a detection layer on top of sight (D-18).
///
/// The set is derived, never stored. It is worked out **outward from the stealth units** (11.4 (2)): for each stealth unit of a player
/// that is not on the side, the tiles within the largest detection range of its medium are looked at through the tile indexes of
/// [CombatRules] (units) and its building index, so the cost is O(S x r^2) for S stealth units and does not grow with the number of
/// detectors. The result is a last-value cache with one slot per side, valid for one identity of the unit list, the building list, the
/// research and diplomacy maps and one round, and a game without a stealth unit pays one scan of the unit list per new list
/// ([anyStealth]).
class StealthRules {
  StealthRules._();

  /// The factor of the strike of a stealth unit that is not exposed (6.2.2 rule 9, proposal): flat, whether or not the target's side
  /// happens to see the unit, so the preview leaks no detector.
  static const double stealthStrikeFactor = 1.25;

  /// How many rounds a stealth unit is exposed after it struck, hit a mine, was hit by an area effect or bumped (6.2.2 rule 6,
  /// proposal): the round of the event and the next one.
  static const int exposeRounds = 2;

  // ---- the fast path -----------------------------------------------------------

  /// Whether a unit of [units] has a stealth (see [stealthUnits]).
  static bool anyStealth(List<Unit> units) => stealthUnits(units).isNotEmpty;

  /// The units of [units] that have a stealth, in the order of the list; read
  /// only. Kept per list (a state's lists are never changed), and every list
  /// is gone through once at most: whether there is such a unit, who is
  /// concealed and what a search routes through all ask here. A list noted as
  /// a copy of one asked lately (see [ListChanges]) is answered from the
  /// replaced entries: the game itself and the game as a player sees it are
  /// asked in turns, each a copy of its own list.
  static List<Unit> stealthUnits(List<Unit> units) {
    if (identical(units, _listed[0])) return _listedUnits[0];
    var found = _stealthKept[units];
    if (found == null) {
      for (var k = 0; found == null && k < _listedKept; k++) {
        found = _followed(units, k);
      }
      found = _stealthKept[units] = found ?? _collect(units);
    }
    // To the front; the others move back one place, the oldest drops out.
    var k = 1;
    while (k < _listedKept - 1 && !identical(_listed[k], units)) {
      k++;
    }
    for (; k > 0; k--) {
      _listed[k] = _listed[k - 1];
      _listedUnits[k] = _listedUnits[k - 1];
    }
    _listed[0] = units;
    return _listedUnits[0] = found;
  }

  static const List<Unit> _noStealth = [];

  static List<Unit> _collect(List<Unit> units) {
    final types = _stealthTypes;
    List<Unit>? found;
    for (var i = 0, n = units.length; i < n; i++) {
      if (types[units[i].type.index] != 0) (found ??= []).add(units[i]);
    }
    return found ?? _noStealth;
  }

  /// [stealthUnits] of [units] from that of the list asked lately in place [k],
  /// when [units] is noted as a copy of it: the same list while no replaced
  /// entry has a stealth, else with those entries in their new form. Null when
  /// the list is not noted so, or an entry gained or lost a stealth.
  static List<Unit>? _followed(List<Unit> units, int k) {
    final before = _listed[k];
    if (before == null) return null;
    final changed = ListChanges.between(before, units);
    if (changed == null) return null;
    List<Unit>? out;
    for (final i in changed) {
      final was = before[i], now = units[i];
      final had = isStealthType(was.type);
      if (had != isStealthType(now.type)) return null;
      if (!had || sameEntry(was, now)) continue;
      final list = out ??= _listedUnits[k].sublist(0);
      var at = 0;
      while (at < list.length && !identical(list[at], was)) {
        at++;
      }
      if (at == list.length) return null;
      list[at] = now;
    }
    return out ?? _listedUnits[k];
  }

  static final Expando<List<Unit>> _stealthKept = Expando();
  static const _listedKept = 4;
  static final List<List<Unit>?> _listed = List.filled(_listedKept, null);
  static final List<List<Unit>> _listedUnits = List.filled(_listedKept, _noStealth);

  /// Whether a unit of [type] has a stealth, as a table by type: whole lists
  /// of units are gone through for it, and the table costs a fraction of the
  /// way through the unit's specification.
  static bool isStealthType(UnitType type) => _stealthTypes[type.index] != 0;

  static final Uint8List _stealthTypes =
      Uint8List.fromList([for (final t in UnitType.values) UnitSpecs.of(t).stealth == null ? 0 : 1]);

  // ---- ranges -------------------------------------------------------------------

  /// How far a detector finds a stealth unit: `max(1, base + bonus - signature)` tiles (6.2.2 rule 3).
  static int rangeOf(int base, int bonus, int signature) => math.max(1, base + bonus - signature);

  /// The tiles within which a detector with the base range [base] finds a stealth bomber, without research.
  static int stealthAircraftRange(int base) =>
      rangeOf(base, 0, UnitSpecs.of(UnitType.stealthBomber).stealth!.signature);

  /// The base range [unit] detects [medium] with (null: none). A parked aircraft has none of its own.
  static int? _detects(GameState state, Unit unit, StealthMedium medium) {
    final base = unit.spec.detects[medium];
    return base != null && !AirPatrols.grounded(state, unit) ? base : null;
  }

  /// The technology bonus of [player] for [medium] (the sum of `Technology.detectionBonus` of its completed technologies).
  static int bonusOf(GameState state, String player, StealthMedium medium) => ResearchRules.detectionBonus(state, player, medium);

  /// The largest base range of any detector of [medium] that exists (a unit type or a building): the scan looks this far plus the
  /// largest bonus of the side, less the signature.
  static int maxBase(StealthMedium medium) => _maxBase[medium.index];

  static final List<int> _maxBase = [
    for (final m in StealthMedium.values)
      math.max(
        [for (final t in UnitType.values) UnitSpecs.of(t).detects[m] ?? 0].fold(0, math.max),
        [for (final b in BuildingType.values) Detectors.baseRange(b, m)].fold(0, math.max),
      ),
  ];

  // ---- exposure -------------------------------------------------------------------

  /// Whether [unit] is exposed: it is a stealth unit with an `exposedRound` above the round, so every player sees it (6.2.2 rule 6). An
  /// unarmed stealth unit has no capability and is never exposed.
  static bool isExposed(GameState state, Unit unit) => state.turn < (unit.combatCapability?.exposedRound ?? 0);

  /// The factor of an attack of [attacker]: [stealthStrikeFactor] for a stealth unit that is not exposed, 1 for every other unit (6.2.2
  /// rule 9). The attack exposes the attacker ([expose]), so the factor is not repeated in the next round.
  static double strikeFactor(GameState state, Unit attacker) =>
      attacker.spec.stealth != null && !isExposed(state, attacker) ? stealthStrikeFactor : 1.0;

  /// [state] with the stealth units of [ids] exposed for [exposeRounds] rounds from now (the same state when no unit changes). A unit
  /// that is no stealth unit, or has no capability (the unarmed `reconDrone` and `spy`), is left alone: it cannot be exposed.
  static GameState expose(GameState state, Iterable<String> ids) {
    final until = state.turn + exposeRounds;
    List<Unit>? units;
    final changed = <int>[];
    for (final id in ids) {
      for (final i in GameState.placesOf(state.units, id)) {
        final u = (units ?? state.units)[i];
        final cap = u.combatCapability;
        if (cap == null || u.spec.stealth == null || cap.exposedRound >= until) continue;
        units ??= state.units.sublist(0);
        units[i] = u.copyWith(combatCapability: cap.copyWith(exposedRound: until));
        changed.add(i);
      }
    }
    if (units == null) return state;
    changed.sort();
    ListChanges.replaced(units, state.units, changed);
    return state.copyWith(units: units);
  }

  // ---- detection at a place --------------------------------------------------------

  /// Whether a detector of [side] finds a stealth unit with [stealth] standing on [at]: a pure question about the real state (a unit next to
  /// it always does, a detector of the medium within `max(1, base + bonus - signature)`; the units of the stealth unit's own owner never
  /// count, its [owner] is left out). Used for the tiles of a path (`seenOnPath`); the concealed set answers the same question for where
  /// the units stand.
  static bool detectedAt(GameState state, Set<String> side, Position at, Stealth stealth, {String? owner}) {
    if (Vision.sideHasAgi(state, side)) return true;
    final units = AirPatrols.deployed(state).units;
    final medium = stealth.medium, signature = stealth.signature;
    var bonus = 0;
    for (final p in side) {
      bonus = math.max(bonus, bonusOf(state, p, medium));
    }
    final reach = rangeOf(maxBase(medium), bonus, signature);
    for (var dx = -reach; dx <= reach; dx++) {
      final rest = reach - dx.abs();
      for (var dy = -rest; dy <= rest; dy++) {
        final distance = dx.abs() + dy.abs();
        final x = at.x + dx, y = at.y + dy;
        final places = CombatRules.unitPlacesAt(units, x, y);
        if (places != null) {
          for (final i in places) {
            final d = units[i];
            if (!side.contains(d.ownerID) || d.ownerID == owner) continue;
            if (distance <= 1) return true;
            final base = _detects(state, d, medium);
            if (base != null && distance <= rangeOf(base, bonusOf(state, d.ownerID, medium), signature)) return true;
          }
        }
        final b = CombatRules.buildingAt(state, Position(x: x, y: y));
        if (b != null && side.contains(b.ownerID) && b.ownerID != owner) {
          final base = Detectors.baseRange(b.type, medium);
          if (base > 0 && distance <= rangeOf(base, bonusOf(state, b.ownerID, medium), signature)) return true;
        }
      }
    }
    return false;
  }

  /// Whether [unit], moving along [path], was within the detection range of the side of the land owner on a tile of the path that lies on
  /// land closed to the unit's owner (6.2.3 rule 4): a pure bool on the real state (no hidden information is read: the detectors stand
  /// where they stand), true when the owner's side would have found the unit there. The move has already succeeded; this decides only the
  /// consequence.
  static bool seenOnPath(GameState state, Unit unit, List<Position> path) {
    final stealth = unit.spec.stealth;
    if (stealth == null) return false;
    final closed = TerritoryRules.closedLand(state, unit.ownerID);
    if (closed.isEmpty) return false;
    final land = Territory.of(state);
    for (final p in path) {
      if (!closed.closedAt(p.x, p.y)) continue;
      final owner = land.ownerIdAt(p.x, p.y);
      if (owner == null) continue;
      if (detectedAt(state, Vision.sideOf(state, owner), p, stealth, owner: unit.ownerID)) return true;
    }
    return false;
  }

  /// How many detectors that [perceived] shows (the state a player or an agent sees, so only detectors it can see) cover a tile of [path] for a
  /// unit with a stealth: units and buildings of the other players whose range, `max(1, base + bonus - signature)`, reaches a tile of the path (a
  /// unit next to a tile counts). 0: none is seen. An estimate for the hint of the UI and for `CovertModule`; the rules never read it (6.2.2).
  static int detectionRisk(GameState perceived, Unit unit, List<Position> path) {
    final stealth = unit.spec.stealth;
    if (stealth == null || path.isEmpty) return 0;
    final medium = stealth.medium, signature = stealth.signature;
    final mine = Vision.sideOf(perceived, unit.ownerID);
    bool covers(Position at, int base, String owner) {
      final range = rangeOf(base, bonusOf(perceived, owner, medium), signature);
      for (final p in path) {
        if (p.manhattanDistance(at) <= range) return true;
      }
      return false;
    }

    var count = 0;
    for (final d in perceived.units) {
      if (mine.contains(d.ownerID)) continue;
      final base = _detects(perceived, d, medium);
      if (base != null ? covers(d.position, base, d.ownerID) : path.any((p) => p.manhattanDistance(d.position) <= 1)) count++;
    }
    for (final b in perceived.buildings) {
      if (mine.contains(b.ownerID)) continue;
      final base = Detectors.baseRange(b.type, medium);
      if (base > 0 && covers(b.position, base, b.ownerID)) count++;
    }
    return count;
  }

  // ---- the concealed set -----------------------------------------------------------

  /// The ids of the stealth units that are concealed from [side] (`Vision.sideOf`): empty (the same constant) when there is none. One scan
  /// of a state works out **which players** found each stealth unit (every detector credits its owner), so the answer for any side is
  /// derived from it and kept per side: a state is scanned **at most once, for every viewer** (a second viewer, or the mover's side in the
  /// path finder, costs nothing), and a viewer that asks again gets the same set. The scan is kept for the last few states (the real one and
  /// the ones the agents see are asked in turns) until the units, the buildings, the research, the diplomacy or the round change.
  static Set<String> concealedFrom(GameState state, Set<String> side) {
    if (!anyStealth(state.units) || Vision.sideHasAgi(state, side)) return const {};
    // Patrolling aircraft are found, and find, at the centre of their patrol.
    final scan = _scanOf(AirPatrols.deployed(state));
    final key = _keyOf(side);
    final kept = scan.bySide[key];
    if (kept != null) return kept;
    final concealed = scan.concealedFrom(side);
    return scan.bySide[key] = concealed;
  }

  /// Whether [unit] is concealed from [side].
  static bool isConcealed(GameState state, Unit unit, Set<String> side) =>
      unit.spec.stealth != null && concealedFrom(state, side).contains(unit.id);

  /// The last states scanned, the one asked last first.
  static final List<_Scan> _scans = [];
  static const int _scanSlots = 4;

  static _Scan _scanOf(GameState state) {
    for (var i = 0; i < _scans.length; i++) {
      final kept = _scans[i];
      if (!kept.matches(state)) continue;
      if (i > 0) {
        _scans.removeAt(i);
        _scans.insert(0, kept);
      }
      // Tests (`PerceptionTracker.check`): the kept scan is compared with one worked out from scratch, the oracle of the cache.
      if (PerceptionTracker.check) {
        final fresh = _scan(state);
        if (!fresh.sameAs(kept)) throw StateError('StealthRules: the kept detection of a state is stale');
      }
      return kept;
    }
    final scan = _followedScan(state) ?? _scan(state);
    _scans.insert(0, scan);
    if (_scans.length > _scanSlots) _scans.removeLast();
    return scan;
  }

  /// The scan of [state] taken from a kept one whose unit list [state]'s is noted as a copy of (see [ListChanges]), when
  /// no replaced unit can change what was found: none is or was a stealth unit, and each either stands where it stood
  /// with the same owner and type, or neither was nor is within reach of any candidate. The building list may be a
  /// noted copy too, as long as every replaced building keeps what a detector reads of it (see [_sameDetectors]).
  /// Null otherwise.
  static _Scan? _followedScan(GameState state) {
    for (var k = 0; k < _scans.length; k++) {
      final kept = _scans[k];
      if (!kept.sameBesidesLists(state) || !_sameDetectors(kept.buildings, state.buildings)) continue;
      final before = kept.units, now = state.units;
      final changed = ListChanges.between(before, now);
      if (changed == null || changed.length > 64) continue;
      var same = true;
      for (var n = 0; same && n < changed.length; n++) {
        final a = before[changed[n]], b = now[changed[n]];
        if (sameEntry(a, b)) continue;
        if (a.spec.stealth != null || b.spec.stealth != null) {
          same = false;
        } else if (a.ownerID != b.ownerID || a.type != b.type || a.position != b.position) {
          same = !kept.inReach(a.position) && !kept.inReach(b.position);
        }
      }
      if (!same) continue;
      final scan = kept.onto(state);
      // Tests (`PerceptionTracker.check`): compared with one worked out from scratch.
      if (PerceptionTracker.check && !_scan(state).sameAs(scan)) {
        throw StateError('StealthRules: the followed detection of a state is wrong');
      }
      return scan;
    }
    return null;
  }

  /// Whether [now] is [before] as far as detection goes: the same list, or a noted copy of it in which every replaced
  /// building keeps its type, owner and tile (an upgrade, a repair, a hit). Its level and health find nothing.
  static bool _sameDetectors(List<Building> before, List<Building> now) {
    if (identical(before, now)) return true;
    final changed = ListChanges.between(before, now);
    if (changed == null || changed.length > 64) return false;
    for (final i in changed) {
      final a = before[i], b = now[i];
      if (sameEntry(a, b)) continue;
      if (a.type != b.type || a.ownerID != b.ownerID || a.position != b.position) return false;
    }
    return true;
  }

  static String _keyOf(Set<String> side) {
    if (side.length == 1) return side.first;
    final ids = side.toList()..sort();
    return ids.join('\u0000');
  }

  /// One scan of [state]: for each stealth unit that is not exposed, the players that have a detector that finds it.
  static _Scan _scan(GameState state) {
    final units = state.units;
    if (Perception.measure) Perception.perceptionScans++;
    final candidates = <Unit>[];
    final reaches = <int>[];
    final foundBy = <String, Set<String>>{};
    // The largest bonus of any player per medium, worked out once: it sets how far from a stealth unit a detector may stand.
    final bonus = List<int?>.filled(StealthMedium.values.length, null);
    int mostBonus(StealthMedium m) => bonus[m.index] ??= state.research.keys.fold<int>(0, (a, p) => math.max(a, bonusOf(state, p, m)));
    for (final u in stealthUnits(units)) {
      final stealth = u.spec.stealth!;
      if (isExposed(state, u)) continue;
      candidates.add(u);
      final reach = rangeOf(maxBase(stealth.medium), mostBonus(stealth.medium), stealth.signature);
      foundBy[u.id] = _detectors(state, u, stealth, reach);
      // A unit right next to it finds it whatever the reach.
      reaches.add(math.max(1, reach));
    }
    return _Scan(state, candidates, reaches, foundBy, {});
  }

  /// The players with a detector that finds [target]: the tiles within [reach] of it (the largest range of any detector) are looked at.
  static Set<String> _detectors(GameState state, Unit target, Stealth stealth, int reach) {
    final units = state.units;
    final at = target.position;
    final medium = stealth.medium, signature = stealth.signature;
    final found = <String>{};
    for (var dx = -reach; dx <= reach; dx++) {
      final rest = reach - dx.abs();
      for (var dy = -rest; dy <= rest; dy++) {
        if (Perception.measure) Perception.concealTiles++;
        final distance = dx.abs() + dy.abs();
        final x = at.x + dx, y = at.y + dy;
        final places = CombatRules.unitPlacesAt(units, x, y);
        if (places != null) {
          for (final i in places) {
            final d = units[i];
            if (d.ownerID == target.ownerID || found.contains(d.ownerID)) continue;
            // A unit next to it always finds it; farther away only a detector of the medium does.
            if (distance <= 1) {
              found.add(d.ownerID);
              continue;
            }
            final base = _detects(state, d, medium);
            if (base != null && distance <= rangeOf(base, bonusOf(state, d.ownerID, medium), signature)) found.add(d.ownerID);
          }
        }
        final b = CombatRules.buildingAt(state, Position(x: x, y: y));
        if (b != null && b.ownerID != target.ownerID && !found.contains(b.ownerID)) {
          final base = Detectors.baseRange(b.type, medium);
          if (base > 0 && distance <= rangeOf(base, bonusOf(state, b.ownerID, medium), signature)) found.add(b.ownerID);
        }
      }
    }
    return found;
  }
}

/// One scan of a state and what it was worked out from: the stealth units that are not exposed and the players that found each.
class _Scan {
  final List<Unit> units;
  final List<Building> buildings;
  final Object research, diplomacy;
  final int turn;
  final List<Unit> candidates;

  /// For each of [candidates] how far from it a unit may matter to who finds it.
  final List<int> reaches;
  final Map<String, Set<String>> foundBy;

  /// The concealed set per side, derived from [foundBy] (the same set for the same side, so the lists made from it keep their identity).
  final Map<String, Set<String>> bySide;

  _Scan(GameState state, this.candidates, this.reaches, this.foundBy, this.bySide)
      : units = state.units,
        buildings = state.buildings,
        research = state.research,
        diplomacy = state.diplomacy,
        turn = state.turn;

  /// This scan for [state], whose other units cannot change it (see [StealthRules._followedScan]).
  _Scan onto(GameState state) => _Scan(state, candidates, reaches, foundBy, bySide);

  bool inReach(Position p) {
    for (var i = 0; i < candidates.length; i++) {
      if (candidates[i].position.manhattanDistance(p) <= reaches[i]) return true;
    }
    return false;
  }

  bool sameBesidesLists(GameState state) =>
      identical(research, state.research) &&
      identical(diplomacy, state.diplomacy) &&
      turn == state.turn;

  bool matches(GameState state) =>
      identical(units, state.units) &&
      identical(buildings, state.buildings) &&
      identical(research, state.research) &&
      identical(diplomacy, state.diplomacy) &&
      turn == state.turn;

  /// The stealth units of players not on [side] that no player of [side] found.
  Set<String> concealedFrom(Set<String> side) {
    Set<String>? concealed;
    for (final u in candidates) {
      if (side.contains(u.ownerID)) continue;
      final by = foundBy[u.id]!;
      var seen = false;
      for (final p in side) {
        if (by.contains(p)) {
          seen = true;
          break;
        }
      }
      if (!seen) (concealed ??= <String>{}).add(u.id);
    }
    return concealed ?? const {};
  }

  bool sameAs(_Scan other) {
    if (foundBy.length != other.foundBy.length) return false;
    for (final e in foundBy.entries) {
      final o = other.foundBy[e.key];
      if (o == null || o.length != e.value.length || !o.containsAll(e.value)) return false;
    }
    return true;
  }
}
