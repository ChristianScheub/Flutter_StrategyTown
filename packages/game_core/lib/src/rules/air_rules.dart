import 'dart:math' as math;

import 'air/air_bases.dart';
import '../models/buildings/building.dart';
import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import '../models/research/mastery.dart';
import 'mastery_rules.dart';
import '../models/same_sort.dart';

/// The base an aircraft stands in reach of, for the screens ([AirRules.nearestBase]): an airfield and how far it is, or a carrier with the
/// seat the aircraft holds on it ("carrier, seat 2/5, 5 tiles").
class AirBase {
  /// The airfield, or null when the base is a carrier.
  final Building? airfield;

  /// The carrier, or null when the base is an airfield.
  final Unit? carrier;

  /// The Manhattan distance to the base.
  final int distance;

  /// For a carrier: the number of the seat of the aircraft (1 and up, in the order of the ids of the aircraft that sit on the carrier) and the
  /// seats of the carrier ([AirRules.seatsOf]); null for an airfield (airfields have no cap).
  final int? seat;
  final int? seats;

  const AirBase({this.airfield, this.carrier, required this.distance, this.seat, this.seats});

  bool get isCarrier => carrier != null;

  /// "airfield, 3 tiles" or "carrier, seat 2/5, 5 tiles".
  String get text {
    final tiles = '$distance ${distance == 1 ? 'tile' : 'tiles'}';
    return isCarrier ? 'carrier, seat $seat/$seats, $tiles' : 'airfield, $tiles';
  }
}

/// Aircraft live off their bases: they must end a round within their fuel range of one of their own airfields, or on a seat of one of their own
/// carriers, and they recover on an airfield (arsenal concept 6.2.9, D-30).
class AirRules {
  AirRules._();

  /// Share of its maximum health an aircraft loses per round out of fuel range.
  static const double outOfFuelDamage = 0.5;

  /// The distance from [unit] to its nearest own airfield (null: it has none).
  static int? distanceToAirfield(GameState state, Unit unit) {
    int? best;
    for (final b in state.buildings) {
      if (b.type != BuildingType.airfield || b.ownerID != unit.ownerID) continue;
      final d = b.position.manhattanDistance(unit.position);
      if (best == null || d < best) best = d;
    }
    return best;
  }

  /// How many tiles an airfield's level adds to the fuel range of aircraft
  /// around it: one for every two levels (up to +5 at level 10).
  static int fuelBonus(Building airfield) => airfield.effectiveLevel ~/ 2;

  /// How far [unit] could still be from its own bases and stay in fuel range: the most, over its airfields, of its fuel plus the airfield's
  /// [fuelBonus] minus its distance, and, **when it holds a seat on a carrier of its owner** ([carrierSeats]), its fuel minus its distance to that
  /// carrier (a carrier has no [fuelBonus]); the best of them counts (null: it has no base in reach). Each airfield covers its own radius, so a far,
  /// upgraded one can reach where a near one does not. An aircraft in range of an own airfield takes no seat, so for it the carriers do not count.
  /// [at] asks for another place than the one the unit is on: the carrier part then answers only if a seat would still be free for the unit there
  /// (the seats the other aircraft hold now are taken as they are).
  static int? fuelSlack(GameState state, Unit unit, [Position? at]) {
    final place = at ?? unit.position;
    int? best;
    for (final b in state.buildings) {
      if (b.type != BuildingType.airfield || b.ownerID != unit.ownerID) continue;
      final slack = unit.spec.fuel + fuelBonus(b) - b.position.manhattanDistance(place);
      if (best == null || slack > best) best = slack;
    }
    // A game without a carrier gets the airfields' answer and computes nothing more (one memoised scan of the unit list).
    if ((best != null && best >= 0) || !unit.isAir || unit.spec.fuel == 0 || !anyCarrier(state.units)) return best;
    final carrier = _carrierSlack(state, unit, place, at != null);
    if (carrier == null) return best;
    return best == null || carrier > best ? carrier : best;
  }

  /// Whether [unit] is within reach of an own base: an own airfield, or a seat on an own carrier (always true for anything that needs no fuel).
  static bool inFuelRange(GameState state, Unit unit) {
    if (!unit.isAir || unit.spec.fuel == 0) return true;
    final slack = fuelSlack(state, unit);
    return slack != null && slack >= 0;
  }

  /// The share of its maximum health an aircraft that did not fly gets back in a round.
  static const double airfieldRepair = 0.35;
  static const double carrierRepair = 0.15;

  /// The ids of the aircraft of [state] that used their order this round.
  static Set<String> flown(GameState state) => {
        for (final u in state.units)
          if (AirBases.isBased(u) && u.actionsLeft < u.maxActions) u.id,
      };

  /// End of round: aircraft out of fuel range are damaged (and fall when nothing is left), and those on a base that did
  /// not fly ([flown]) are repaired in part.
  static GameState endOfRound(GameState state, {Set<String> flown = const {}}) {
    var s = state;
    for (final unit in state.units.where((u) => u.isAir)) {
      if (!inFuelRange(s, unit)) {
        final damage = (unit.maxHealth * outOfFuelDamage).round();
        s = CombatSystem.damageUnit(s, unit, damage, unit.ownerID, isTower: true);
        continue;
      }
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

  // ---- carriers: the hangar (6.2.9, D-30) -------------------------------------------------------------------------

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

  /// Aircraft id -> id of the carrier that holds its seat, for the aircraft of [ownerId]. Derived from the positions and never stored (D-30): an
  /// aircraft takes a seat only when it is **not** within fuel range of an own airfield (an airfield has no cap, so an aircraft that could use
  /// either takes none) and **is** within fuel range of a carrier (the Manhattan distance is at most its fuel). The seats are allocated in two
  /// passes so that an aircraft that could use another carrier is not left without a seat by one that had no other choice: first the aircraft that
  /// have **exactly one** carrier in range, in the order of their ids, each taking a seat there if one is free; then every other aircraft in the
  /// order of its ids, each at the **nearest** carrier in its range that still has a free seat (ties: the lower carrier id). An aircraft with no
  /// seat is out of fuel range ([fuelSlack], [inFuelRange]), so the existing attrition of [endOfRound] applies; nothing else happens.
  ///
  /// The answer is kept as a last-value record per owner, keyed by the identities of the unit list and the building list and by the owner's navy
  /// level (the three things it depends on: an `UpgradeBuilding` of an airfield changes the seats and leaves the unit list as it is). The record is a pure
  /// function of its key, so the unit card and the move preview, which exist only in the app, can fill it without making a live game differ from its
  /// replay. A game without a carrier gets the empty map after one memoised scan.
  static Map<String, String> carrierSeats(GameState state, String ownerId) {
    if (!anyCarrier(state.units)) return const {};
    final carriers = carriersOf(state, ownerId);
    if (carriers.isEmpty) return const {};
    final level = state.researchOf(ownerId).levelOf(MasteryLine.navy);
    final record = _records[ownerId];
    if (record != null && identical(record.units, state.units) && identical(record.buildings, state.buildings) && record.level == level) {
      return record.seats;
    }
    final seats = _allocate(state, ownerId, carriers);
    _records[ownerId] = _Seats(state.units, state.buildings, level, seats);
    return seats;
  }

  static final Map<String, _Seats> _records = {};

  /// How many times the allocation was worked out rather than read from the record (for the tests and the measurement of Appendix C).
  static int seatsComputed = 0;

  static Map<String, String> _allocate(GameState state, String ownerId, List<Unit> carriers) {
    seatsComputed++;
    final bonus = MasteryRules.hangarBonus(state.researchOf(ownerId));
    final free = {for (final c in carriers) c.id: c.spec.hangar + bonus};
    final airfields = [for (final b in state.buildings) if (b.type == BuildingType.airfield && b.ownerID == ownerId) b];
    final aircraft = [for (final u in state.units) if (u.ownerID == ownerId && u.isAir && u.spec.fuel > 0) u]..sortSame((a, b) => a.id.compareTo(b.id));
    final single = <Unit>[], others = <Unit>[];
    for (final a in aircraft) {
      var onAirfield = false;
      for (final f in airfields) {
        if (a.spec.fuel + fuelBonus(f) - f.position.manhattanDistance(a.position) >= 0) {
          onAirfield = true;
          break;
        }
      }
      if (onAirfield) continue;
      var inRange = 0;
      for (final c in carriers) {
        if (c.position.manhattanDistance(a.position) <= a.spec.fuel) inRange++;
      }
      if (inRange == 0) continue;
      (inRange == 1 ? single : others).add(a);
    }
    final seat = <String, String>{};
    for (final a in [...single, ...others]) {
      Unit? best;
      var bestDistance = 1 << 30;
      for (final c in carriers) {
        final d = c.position.manhattanDistance(a.position);
        if (d <= a.spec.fuel && free[c.id]! > 0 && d < bestDistance) {
          best = c;
          bestDistance = d;
        }
      }
      if (best != null) {
        seat[a.id] = best.id;
        free[best.id] = free[best.id]! - 1;
      }
    }
    return seat;
  }

  /// The slack of [unit] at [place] through a carrier: its fuel minus the distance to the carrier of its seat, or (when [hypothetical], that is
  /// at another place than its own) to the nearest carrier in range that would still have a seat free for it, the seats of the other aircraft
  /// taken as they are. Null: no seat.
  static int? _carrierSlack(GameState state, Unit unit, Position place, bool hypothetical) {
    final carriers = carriersOf(state, unit.ownerID);
    if (carriers.isEmpty) return null;
    final seats = carrierSeats(state, unit.ownerID);
    int? best;
    if (!hypothetical) {
      final id = seats[unit.id];
      if (id == null) return null;
      for (final c in carriers) {
        if (c.id == id) return unit.spec.fuel - c.position.manhattanDistance(place);
      }
      return null;
    }
    final bonus = MasteryRules.hangarBonus(state.researchOf(unit.ownerID));
    for (final c in carriers) {
      final d = c.position.manhattanDistance(place);
      if (d > unit.spec.fuel) continue;
      var used = 0;
      for (final e in seats.entries) {
        if (e.value == c.id && e.key != unit.id) used++;
      }
      if (used >= c.spec.hangar + bonus) continue;
      final slack = unit.spec.fuel - d;
      if (best == null || slack > best) best = slack;
    }
    return best;
  }

  /// The base [unit] stands in reach of, for the unit card: the nearest own airfield whose range holds it, else the carrier whose seat it holds
  /// (null: no base in reach; the card then says what it said before: the distance to the nearest airfield, or that there is none).
  static AirBase? nearestBase(GameState state, Unit unit) {
    if (!unit.isAir || unit.spec.fuel == 0) return null;
    Building? field;
    var fieldDistance = 1 << 30;
    for (final b in state.buildings) {
      if (b.type != BuildingType.airfield || b.ownerID != unit.ownerID) continue;
      final d = b.position.manhattanDistance(unit.position);
      if (unit.spec.fuel + fuelBonus(b) - d >= 0 && d < fieldDistance) {
        field = b;
        fieldDistance = d;
      }
    }
    if (field != null) return AirBase(airfield: field, distance: fieldDistance);
    if (!anyCarrier(state.units)) return null;
    final seats = carrierSeats(state, unit.ownerID);
    final id = seats[unit.id];
    if (id == null) return null;
    final carrier = carriersOf(state, unit.ownerID).firstWhere((c) => c.id == id);
    final onIt = [for (final e in seats.entries) if (e.value == id) e.key]..sort();
    return AirBase(
      carrier: carrier,
      distance: carrier.position.manhattanDistance(unit.position),
      seat: onIt.indexOf(unit.id) + 1,
      seats: seatsOf(state, carrier),
    );
  }

  /// The seats in use on [carrier] now (the aircraft that hold one).
  static int seatsUsed(GameState state, Unit carrier) {
    var used = 0;
    for (final id in carrierSeats(state, carrier.ownerID).values) {
      if (id == carrier.id) used++;
    }
    return used;
  }

  /// The own aircraft that holds a seat now and would hold none if [unit] moved to [to] (null: none, or the owner has no carrier): the move
  /// preview names it ("takes the seat of ..."), the displaced aircraft would take half of its health at the end of the round. One allocation of
  /// the hypothetical state, worked out without touching the records of [carrierSeats].
  static Unit? displacedBy(GameState state, Unit unit, Position to) =>
      displacedByTroop(state, [unit], to).firstOrNull;

  /// Allocate once for the whole troop. Two arrivals can fill the last free
  /// seat and displace a plane even when either arrival alone would fit.
  static List<Unit> displacedByTroop(GameState state, List<Unit> movers, Position to) {
    if (movers.isEmpty || !movers.first.isAir || movers.first.spec.fuel == 0 || !anyCarrier(state.units)) return const [];
    final owner = movers.first.ownerID;
    final before = carrierSeats(state, owner);
    if (before.isEmpty) return const [];
    final ids = movers.map((u) => u.id).toSet();
    final moved = state.copyWith(units: [for (final u in state.units) ids.contains(u.id) ? u.copyWith(position: to) : u]);
    final after = _allocate(moved, owner, carriersOf(moved, owner));
    return [for (final u in state.units) if (before.containsKey(u.id) && !ids.contains(u.id) && !after.containsKey(u.id)) u]
      ..sortSame((a, b) => a.id.compareTo(b.id));
  }
}

/// One answer of [AirRules.carrierSeats] and what it was worked out from.
class _Seats {
  final List<Unit> units;
  final List<Building> buildings;
  final int level;
  final Map<String, String> seats;
  const _Seats(this.units, this.buildings, this.level, this.seats);
}
