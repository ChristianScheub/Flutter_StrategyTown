import 'dart:math' as math;

import '../models/game/game_state.dart';
import '../models/same_sort.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import 'air/air_bases.dart';
import 'mastery_rules.dart';

/// What the round end does for aircraft, and the carriers as their bases. Where aircraft live and fly from is
/// [AirBases] and the air orders (concept ConceptAirBases.md).
class AirRules {
  AirRules._();

  /// The share of its maximum health an aircraft that did not fly gets back in a round.
  static const double airfieldRepair = 0.35;
  static const double carrierRepair = 0.15;

  /// The ids of the aircraft of [state] that used their order this round.
  static Set<String> flown(GameState state) => {
        for (final u in state.units)
          if (AirBases.isBased(u) && u.actionsLeft < u.maxActions) u.id,
      };

  /// End of round: aircraft on a base that did not fly ([flown]) are repaired in part.
  static GameState endOfRound(GameState state, {Set<String> flown = const {}}) {
    var s = state;
    for (final unit in state.units) {
      if (!AirBases.isBased(unit) || flown.contains(unit.id) || unit.currentHealth >= unit.maxHealth) continue;
      final share = AirBases.airfieldAt(s, unit.ownerID, unit.position) != null
          ? airfieldRepair
          : AirBases.carrierAt(s, unit.ownerID, unit.position) != null
              ? carrierRepair
              : 0.0;
      if (share == 0) continue;
      final health = math.min(unit.maxHealth, unit.currentHealth + (unit.maxHealth * share).round());
      final healed = unit.combatCapability != null
          ? unit.copyWith(combatCapability: unit.combatCapability!.copyWith(currentHealth: health))
          : (unit as CivilianUnit).copyWithBase(currentHealth: health);
      s = s.copyWith(units: s.units.map((u) => u.id == unit.id ? healed : u).toList());
    }
    return s;
  }

  // ---- carriers: the hangar (arsenal concept 6.2.9) -------------------------------------------------------------------------

  /// Whether a unit of [units] is a carrier (`UnitSpec.hangar` above 0): one scan of the list, kept per list (a state's lists are never changed).
  /// A game without a carrier pays this one check and computes nothing else of the hangar.
  static bool anyCarrier(List<Unit> units) {
    if (identical(units, _scanned)) return _scannedAnswer;
    final known = _hasCarrier[units];
    final bool answer;
    if (known != null) {
      answer = known;
    } else {
      var found = false;
      for (var i = 0; i < units.length; i++) {
        if (units[i].spec.hangar > 0) {
          found = true;
          break;
        }
      }
      answer = _hasCarrier[units] = found;
    }
    _scanned = units;
    _scannedAnswer = answer;
    return answer;
  }

  static final Expando<bool> _hasCarrier = Expando();
  static List<Unit>? _scanned;
  static bool _scannedAnswer = false;

  /// The carriers of [ownerId], in the order of their ids (empty for most games).
  static List<Unit> carriersOf(GameState state, String ownerId) {
    if (!anyCarrier(state.units)) return const [];
    final out = [for (final u in state.units) if (u.ownerID == ownerId && u.spec.hangar > 0) u];
    out.sortSame((a, b) => a.id.compareTo(b.id));
    return out;
  }

  /// The seats of [carrier]: its `UnitSpec.hangar` and one more for every two levels of its owner's navy mastery ([MasteryRules.hangarBonus]).
  static int seatsOf(GameState state, Unit carrier) =>
      carrier.spec.hangar > 0 ? carrier.spec.hangar + MasteryRules.hangarBonus(state.researchOf(carrier.ownerID)) : 0;
}
