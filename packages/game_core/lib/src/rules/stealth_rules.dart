import 'dart:math' as math;

import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/map/position.dart';
import '../models/units/detectors.dart';
import '../models/units/stealth.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'combat_rules.dart';
import 'fog_of_war.dart';
import 'research_rules.dart';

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

  /// Whether a unit of [units] has a stealth: one scan of the list, kept per list (a state's lists are never changed).
  static bool anyStealth(List<Unit> units) {
    if (identical(units, _scanned)) return _scannedAnswer;
    final known = _hasStealth[units];
    final bool answer;
    if (known != null) {
      answer = known;
    } else {
      var found = false;
      for (var i = 0; i < units.length; i++) {
        if (units[i].spec.stealth != null) {
          found = true;
          break;
        }
      }
      answer = _hasStealth[units] = found;
    }
    _scanned = units;
    _scannedAnswer = answer;
    return answer;
  }

  static final Expando<bool> _hasStealth = Expando();
  static List<Unit>? _scanned;
  static bool _scannedAnswer = false;

  // ---- ranges -------------------------------------------------------------------

  /// How far a detector finds a stealth unit: `max(1, base + bonus - signature)` tiles (6.2.2 rule 3).
  static int rangeOf(int base, int bonus, int signature) => math.max(1, base + bonus - signature);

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

  // ---- the concealed set -----------------------------------------------------------

  /// The ids of the stealth units that are concealed from [side] (`Vision.sideOf`): empty (the same constant) when there is none. The
  /// answer is kept per side until the units, the buildings, the research, the diplomacy or the round change.
  static Set<String> concealedFrom(GameState state, Set<String> side) {
    final units = state.units;
    if (!anyStealth(units)) return const {};
    final key = _keyOf(side);
    final slot = _slots[key];
    if (slot != null && slot.matches(state)) return slot.result;
    final result = _compute(state, side);
    _slots[key] = _Slot(state, result);
    return result;
  }

  /// Whether [unit] is concealed from [side].
  static bool isConcealed(GameState state, Unit unit, Set<String> side) =>
      unit.spec.stealth != null && concealedFrom(state, side).contains(unit.id);

  static final Map<String, _Slot> _slots = {};

  static String _keyOf(Set<String> side) {
    if (side.length == 1) return side.first;
    final ids = side.toList()..sort();
    return ids.join('\u0000');
  }

  static Set<String> _compute(GameState state, Set<String> side) {
    final units = state.units;
    if (Perception.measure) Perception.perceptionScans++;
    Set<String>? concealed;
    // The largest bonus of the side per medium, worked out once.
    final bonus = List<int?>.filled(StealthMedium.values.length, null);
    int sideBonus(StealthMedium m) => bonus[m.index] ??= side.fold<int>(0, (a, p) => math.max(a, bonusOf(state, p, m)));
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      final stealth = u.spec.stealth;
      if (stealth == null || side.contains(u.ownerID) || isExposed(state, u)) continue;
      final reach = rangeOf(maxBase(stealth.medium), sideBonus(stealth.medium), stealth.signature);
      if (_found(state, side, u, stealth, reach)) continue;
      (concealed ??= <String>{}).add(u.id);
    }
    return concealed ?? const {};
  }

  /// Whether a detector of [side] finds [target]: the tiles within [reach] of it (the largest range of any detector) are looked at.
  static bool _found(GameState state, Set<String> side, Unit target, Stealth stealth, int reach) {
    final units = state.units;
    final at = target.position;
    final medium = stealth.medium, signature = stealth.signature;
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
            if (!side.contains(d.ownerID)) continue;
            // A unit next to it always finds it; farther away only a detector of the medium does.
            if (distance <= 1) return true;
            final base = d.spec.detects[medium];
            if (base != null && distance <= rangeOf(base, bonusOf(state, d.ownerID, medium), signature)) return true;
          }
        }
        final b = CombatRules.buildingAt(state, Position(x: x, y: y));
        if (b != null && side.contains(b.ownerID)) {
          final base = Detectors.baseRange(b.type, medium);
          if (base > 0 && distance <= rangeOf(base, bonusOf(state, b.ownerID, medium), signature)) return true;
        }
      }
    }
    return false;
  }
}

/// One answer of [StealthRules.concealedFrom] and what it was worked out from.
class _Slot {
  final Object units, buildings, research, diplomacy;
  final int turn;
  final bool deep;
  final Set<String> result;

  _Slot(GameState state, this.result)
      : units = state.units,
        buildings = state.buildings,
        research = state.research,
        diplomacy = state.diplomacy,
        turn = state.turn,
        deep = state.diplomacyDeep;

  bool matches(GameState state) =>
      identical(units, state.units) &&
      identical(buildings, state.buildings) &&
      identical(research, state.research) &&
      identical(diplomacy, state.diplomacy) &&
      turn == state.turn &&
      deep == state.diplomacyDeep;
}
