import 'air/air_bases.dart';
import '../models/same_entry.dart';
import 'dart:typed_data';
import '../models/list_changes.dart';
import '../models/buildings/airfield.dart';
import '../models/buildings/building.dart';
import '../models/buildings/defensive_tower.dart';
import '../models/buildings/flak_tower.dart';
import '../models/buildings/fortress.dart';
import '../models/buildings/wall.dart';
import '../models/combat/combat_role.dart';
import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import 'score.dart';
import 'action_result.dart';
import 'air/air_defence.dart';
import 'air/air_ground.dart';
import 'air/air_patrols.dart';
import 'city_fall.dart';
import 'diplomacy_rules.dart';
import 'event_rules.dart';
import 'mastery_rules.dart';
import 'fog_of_war.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';
import 'stealth_rules.dart';
import 'strike_rules.dart';
import 'tower_balance.dart';
import 'swim_rules.dart';
import '../models/same_sort.dart';

/// Attacks between players. Targets are units and buildings of anyone else.
class CombatRules {
  CombatRules._();

  static Unit? hostileUnitAt(GameState state, String playerId, Position pos) => state
      .units
      .where((u) =>
          u.position == pos &&
          DiplomacyRules.atWar(state, playerId, u.ownerID) &&
          !state.isEmbarked(u.id))
      .firstOrNull;

  /// The hostile unit [attacker] would hit on [pos]: it must be allowed to
  /// (aircraft only by anti-air units), and fighters pick aircraft first.
  static Unit? targetAt(GameState state, Unit attacker, Position pos, {Set<String>? hidden}) {
    final x = pos.x, y = pos.y;
    // The first aircraft standing there, else the first unit: what the sort
    // below gives as long as it sorts by insertion (up to 32 entries, where
    // equal entries keep their order). More hits on one tile take the sort.
    Unit? first, firstAir, parked;
    var count = 0;
    final units = state.units;
    // The units on the tile, in list order.
    final at = _unitsByTile(units)[(x + 16384) * 32768 + (y + 16384)];
    if (at == null || at.isEmpty) return null;
    final n = _ascending(at);
    final here = _order;
    // A player cannot target what its side does not see (6.2.2 rule 8): the stealth units that no detector of the attacker's side found
    // are left out, whoever asks (the rules choose on the real state). Empty, and no look at all, when no stealth unit is on the map.
    // [hidden] is asked by a flight: what is concealed from it is settled from its base, not from next to the target.
    final concealed = hidden ??
        (StealthRules.anyStealth(units)
            ? StealthRules.concealedFrom(state, Vision.sideOf(state, attacker.ownerID))
            : const <String>{});
    // Units of one owner stand together on a tile: the war check is made
    // once per run of owners.
    String? lastOwner;
    var lastWar = false;
    // The units that may be hit, in list order: the first [count] entries of
    // a list used again from call to call (clearing it gave its room back).
    final hits = _hits;
    for (var j = 0; j < n; j++) {
      final u = units[here[j]];
      final owner = u.ownerID;
      if (!identical(owner, lastOwner)) {
        lastOwner = owner;
        lastWar = DiplomacyRules.atWar(state, attacker.ownerID, owner);
      }
      if (lastWar &&
          !state.isEmbarked(u.id) &&
          (concealed.isEmpty || !concealed.contains(u.id)) &&
          CombatSystem.canHitIn(state, attacker, u)) {
        if (u.isAir && AirGround.isParked(state, u)) {
          // Troops on an airfield are hit before the aircraft parked there; of those the weakest first.
          if (parked == null || u.currentHealth < parked.currentHealth) parked = u;
          continue;
        }
        first ??= u;
        if (u.isAir) firstAir ??= u;
        if (count < hits.length) {
          hits[count] = u;
        } else {
          hits.add(u);
        }
        count++;
      }
    }
    if (count == 0) return parked;
    if (count <= 32) return firstAir ?? first;
    final candidates = hits.sublist(0, count);
    candidates.sortSame((a, b) =>
        (b.isAir ? 1 : 0).compareTo(a.isAir ? 1 : 0));
    return candidates.first;
  }

  /// The places of the buildings on ([x], [y]) in [buildings] (read only), or null when none stands there.
  static List<int>? buildingPlacesAt(List<Building> buildings, int x, int y) => _buildingsAt(buildings).at(x, y);

  /// The places of the units standing on ([x], [y]) in [units], in no order
  /// (read only), or null when none stands there.
  static List<int>? unitPlacesAt(List<Unit> units, int x, int y) =>
      _unitsByTile(units)[(x + 16384) * 32768 + (y + 16384)];


  /// The places of the units by tile (in no order), for the last few lists
  /// asked: the game's own, the ones the computer players see under fog of war
  /// (and a what-if copy now and then) are asked in turns, so there is one
  /// index for each, every one followed from its own earlier list. A new list
  /// is compared with the index of the list it is made from (the one that
  /// holds the same units at the same places): only the places that hold
  /// another unit (one that moved, came or went) are looked at again. A list
  /// that none of them is near is indexed anew in the one asked longest ago.
  static Map<int, List<int>> _unitsByTile(List<Unit> units) {
    final slots = _tileSlots;
    for (var s = 0; s < slots.length; s++) {
      final x = slots[s];
      if (identical(x.list, units)) {
        if (s > 0) {
          // Now the one asked last.
          for (var k = s; k > 0; k--) {
            slots[k] = slots[k - 1];
          }
          slots[0] = x;
        }
        return x.index;
      }
    }
    // The index whose list shares most of 16 places spread over the list.
    final n = units.length;
    var at = -1, best = 5;
    for (var s = 0; s < slots.length; s++) {
      final before = slots[s].list;
      // Following a list that holds several units more or less moves most
      // places one by one, far more than an index of its own costs: the
      // game's list and the one a computer player sees with stealth units
      // about differ like that, and took the index from each other in turns.
      if (before == null || (before.length - n).abs() > 2) continue;
      final m = before.length < n ? before.length : n;
      if (m < 2) continue;
      // The places as they are, and with one unit gone or come in front.
      var same = 0, gone = 0, came = 0;
      for (var k = 0; k < 16; k++) {
        final i = (k * (m - 2)) ~/ 15;
        if (sameEntry(before[i], units[i])) same++;
        if (sameEntry(before[i + 1], units[i])) gone++;
        if (sameEntry(before[i], units[i + 1])) came++;
      }
      if (gone > same) same = gone;
      if (came > same) same = came;
      if (same > best) {
        best = same;
        at = s;
      }
    }
    final _TileIndex use;
    if (at >= 0) {
      use = slots[at];
      for (var k = at; k > 0; k--) {
        slots[k] = slots[k - 1];
      }
      slots[0] = use;
      use.follow(units);
    } else {
      use = slots[slots.length - 1];
      for (var k = slots.length - 1; k > 0; k--) {
        slots[k] = slots[k - 1];
      }
      slots[0] = use;
      use.rebuild(units);
    }
    return use.index;
  }

  /// The indices, the one asked last first.
  static final List<_TileIndex> _tileSlots = [_TileIndex(), _TileIndex(), _TileIndex(), _TileIndex()];

  static int _tileKey(Position p) => (p.x + 16384) * 32768 + (p.y + 16384);

  /// Kept for [targetAt]: the units it may hit.
  static final List<Unit> _hits = [];

  /// [places] in ascending order, written to [_order]; returns how many.
  static int _ascending(List<int> places) {
    final m = places.length;
    if (_order.length < m) _order = Int32List(2 * m);
    final out = _order;
    if (m > 256) {
      out.setRange(0, m, places.toList()..sort());
      return m;
    }
    // Mostly in order already: each one put in its place from the back.
    for (var k = 0; k < m; k++) {
      final v = places[k];
      var j = k;
      while (j > 0 && out[j - 1] > v) {
        out[j] = out[j - 1];
        j--;
      }
      out[j] = v;
    }
    return m;
  }

  /// See [_ascending] (the buffer is used again from call to call).
  static Int32List _order = Int32List(64);

  /// The hostile unit that stops [mover] from entering [pos]: only units in
  /// the same layer (air or surface) block.
  static Unit? blockingUnitAt(GameState state, Unit mover, Position pos) {
    final x = pos.x, y = pos.y;
    // The path finder's blockers leave out the units that are concealed from the mover's side (6.2.2 rule 10): so does this.
    final concealed = StealthRules.anyStealth(state.units)
        ? StealthRules.concealedFrom(state, Vision.sideOf(state, mover.ownerID))
        : const <String>{};
    for (final u in state.units) {
      if (u.spec.expendable || concealed.contains(u.id)) continue;
      final p = u.position;
      if (p.x == x &&
          p.y == y &&
          DiplomacyRules.atWar(state, mover.ownerID, u.ownerID) &&
          !state.isEmbarked(u.id) &&
          u.isAir == mover.isAir) {
        return u;
      }
    }
    return null;
  }

  /// The first building on [pos] (looked up in the index by tile).
  static Building? buildingAt(GameState state, Position pos) {
    final buildings = state.buildings;
    final at = _buildingsAt(buildings).at(pos.x, pos.y);
    return at == null || at.isEmpty ? null : buildings[at.first];
  }

  /// [GameState.hasDamAt], from the index by tile.
  static bool damAt(GameState state, Position pos) {
    final buildings = state.buildings;
    final at = _buildingsAt(buildings).at(pos.x, pos.y);
    if (at == null) return false;
    for (final i in at) {
      if (buildings[i].type == BuildingType.dam) return true;
    }
    return false;
  }

  /// The places in [buildings] of the buildings within [range] tiles (Manhattan) of [center], in the order of the list:
  /// what a walk over all of them finds, asked tile by tile.
  static List<int> buildingPlacesWithin(List<Building> buildings, Position center, int range) {
    final index = _buildingsAt(buildings);
    final out = <int>[];
    for (var dx = -range; dx <= range; dx++) {
      final rest = range - dx.abs();
      for (var dy = -rest; dy <= rest; dy++) {
        final at = index.at(center.x + dx, center.y + dy);
        if (at != null) out.addAll(at);
      }
    }
    return out..sort();
  }

  static Building? hostileBuildingAt(GameState state, String playerId, Position pos) {
    final buildings = state.buildings;
    final at = _buildingsAt(buildings).at(pos.x, pos.y);
    if (at == null) return null;
    for (final i in at) {
      final b = buildings[i];
      if (DiplomacyRules.atWar(state, playerId, b.ownerID)) return b;
    }
    return null;
  }

  /// The indices of the buildings by tile, in the order of the list, for the
  /// two lists asked last (the game's own and the one a computer player sees
  /// are mostly asked in turns). A new list is followed from one of them
  /// (the one asked last first), see [_follow]; any other list is grouped
  /// anew in the place of the one asked before.
  static _TileLists _buildingsAt(List<Building> buildings) {
    final last = _askedList, index = _askedIndex;
    if (identical(buildings, last)) return index!;
    final other = _otherList, otherIndex = _otherIndex;
    _askedList = buildings;
    if (identical(buildings, other)) {
      _otherList = last;
      _otherIndex = index;
      return _askedIndex = otherIndex!;
    }
    // A list with every building where one of the two had it takes that index over as it is. Only then is an index
    // changed: changing the one of the older list first, while the newer one could have been taken over, made a caller
    // that goes back and forth between an older state and the current one group all buildings at every turn of it.
    final n = buildings.length;
    if (last != null && last.length == n && _samePlaces(last, buildings)) return index!;
    if (other != null && other.length == n && _samePlaces(other, buildings)) {
      _otherList = last;
      _otherIndex = index;
      return _askedIndex = otherIndex!;
    }
    if (last != null && index != null && _follow(last, index, buildings)) return index;
    if (other != null && otherIndex != null && _follow(other, otherIndex, buildings)) {
      _otherList = last;
      _otherIndex = index;
      return _askedIndex = otherIndex;
    }
    if (last != null) {
      _otherList = last;
      _otherIndex = index;
    }
    return _askedIndex = _group(buildings);
  }

  static List<Building>? _askedList, _otherList;
  static _TileLists? _askedIndex, _otherIndex;

  /// Changes [index] (that of [from]) into that of [buildings] if that is
  /// quick: one with a building more at the end (a building put up, a what-if
  /// wall), one whose last building stands elsewhere (the next what-if wall)
  /// or one taken away changes it in place. (A list whose buildings
  /// stand where those of [from] stood needs no change, see [_buildingsAt].)
  static bool _follow(List<Building> from, _TileLists index, List<Building> buildings) {
    final n = from.length;
    if (buildings.length == n + 1 && _samePrefix(from, buildings, n)) {
      final p = buildings[n].position;
      index.ensure(p.x, p.y).add(n);
      return true;
    }
    if (buildings.length == n && n > 0 && _samePrefix(from, buildings, n - 1)) {
      final was = from[n - 1].position, now = buildings[n - 1].position;
      index.at(was.x, was.y)!.remove(n - 1);
      index.ensure(now.x, now.y).add(n - 1);
      return true;
    }
    if (buildings.length + 1 == n) {
      // One taken out, wherever it stood: every other building stands where it did, the later ones a place further down.
      var gone = 0;
      while (gone < n - 1 && _sameTile(from[gone], buildings[gone])) {
        gone++;
      }
      for (var i = gone; i < n - 1; i++) {
        if (!_sameTile(from[i + 1], buildings[i])) return false;
      }
      final p = from[gone].position;
      // (The list of the tile stays, maybe empty, in the table.)
      index.at(p.x, p.y)!.remove(gone);
      if (gone < n - 1) index.moveDownAfter(gone);
      return true;
    }
    return false;
  }

  static bool _sameTile(Building a, Building b) {
    if (sameEntry(a, b)) return true;
    final p = a.position, q = b.position;
    return p.x == q.x && p.y == q.y;
  }

  /// Whether the first [n] buildings of [a] and [b] stand on the same tiles.
  static bool _samePrefix(List<Building> a, List<Building> b, int n) {
    for (var i = 0; i < n; i++) {
      final x = a[i], y = b[i];
      if (identical(x, y)) continue;
      final p = x.position, q = y.position;
      if (p.x != q.x || p.y != q.y) return false;
    }
    return true;
  }

  static bool _samePlaces(List<Building> a, List<Building> b) {
    if (a.length != b.length) return false;
    // A list noted as a copy (an upgrade, a hit) differs at the noted places only.
    final hint = ListChanges.between(a, b);
    for (var k = 0, count = hint?.length ?? a.length; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final x = a[i], y = b[i];
      if (identical(x, y)) continue;
      final p = x.position, q = y.position;
      if (p.x != q.x || p.y != q.y) return false;
    }
    return true;
  }

  static _TileLists _group(List<Building> buildings) {
    final out = _TileLists(buildings.length);
    for (var i = 0; i < buildings.length; i++) {
      final p = buildings[i].position;
      out.ensure(p.x, p.y).add(i);
    }
    return out;
  }

  /// Whether [attacker] could attack [target] right now with the command `Attack` (never an aircraft with a base: it flies
  /// an air order).
  static bool canAttack(GameState state, Unit attacker, Position target) {
    if (AirBases.isBased(attacker)) return false;
    // Patrolling aircraft are where their patrol is, as in [attack].
    state = AirPatrols.deployed(state);
    final cap = attacker.combatCapability;
    if (cap == null || !attacker.canAct || SwimRules.isSwimming(state, attacker) || !StrikeRules.canLaunch(state, attacker)) {
      return false;
    }
    if (!cap.canAttackAt(attacker.position, target)) return false;
    if (attacker.spec.nuclearBlast) return state.map.isValidPosition(target);
    if (targetAt(state, attacker, target) case final defender?) {
      return !(defender.isAir && spentOnAircraft(state, attacker));
    }
    if (attacker.spec.role == CombatRole.gas) return false;
    final building = hostileBuildingAt(state, attacker.ownerID, target);
    return building != null &&
        (building is Wall ||
            fallsByDamage(building) ||
            attacker.isSiege ||
            (attacker.canCapture && !_isRanged(attacker)));
  }

  /// Whether [attacker] has no shot left for aircraft this round: a unit that fires at passing aircraft has one, whether it
  /// takes it on the way or with an attack. It then cannot attack a tile where [targetAt] is an aircraft.
  static bool spentOnAircraft(GameState state, Unit attacker) =>
      AirDefence.units.contains(attacker.type) && (state.shotsUsed[attacker.id] ?? 0) > 0;

  /// The buildings that fall by damage: every combat unit hurts them, they are
  /// taken over by a melee unit once in breach and demolished at 0 health by
  /// everything else, and they cannot be taken by stepping on them
  /// (docs/tower-breach.md). Walls and all other buildings keep their rules.
  static bool fallsByDamage(Building b) => fallsByDamageType(b.type);

  static bool fallsByDamageType(BuildingType t) =>
      t == BuildingType.defensiveTower ||
      t == BuildingType.fortress ||
      t == BuildingType.flakTower ||
      t == BuildingType.airfield ||
      t == BuildingType.cityCenter;

  /// Whether [b] is in breach: its health is below a quarter of its maximum
  /// ([TowerBalance.breachShare]). At exactly a quarter it is not.
  static bool inBreach(Building b) => b.currentHealth < b.maxHealth * TowerBalance.breachShare;

  /// Whether [unit] takes buildings over in melee (not a ranged unit, not
  /// siege, ship or aircraft).
  static bool isMeleeCapturer(Unit unit) => unit.canCapture && !_isRanged(unit);

  /// Units that fight from a distance (archers) cannot capture buildings, so
  /// they cannot take things from behind a wall.
  static bool _isRanged(Unit unit) => (unit.combatCapability?.attackRange ?? 1) > 1;

  /// [unitId] attacks whatever hostile unit or building is at [target].
  /// Units are attacked first; walls are damaged, other buildings are captured
  /// (by melee units only; ranged units can only hit units and walls).
  /// An attack uses up all remaining action points.
  static ActionResult attack(
      GameState state, String playerId, String unitId, Position target, {Set<String>? hidden}) {
    // Patrolling aircraft are where their patrol is.
    final there = AirPatrols.deployed(state);
    final result = _attack(there, playerId, unitId, target, hidden);
    if (identical(there, state)) return result;
    return result.ok ? ActionResult.ok(AirPatrols.recalled(result.state, state)) : ActionResult.fail(state, result.error!);
  }

  static ActionResult _attack(
      GameState state, String playerId, String unitId, Position target, Set<String>? hidden) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (unit.combatCapability == null) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (SwimRules.isSwimming(state, unit)) return ActionResult.fail(state, ActionError.swimming);
    if (!StrikeRules.canLaunch(state, unit)) return ActionResult.fail(state, ActionError.wrongUnitType);
    if (!unit.combatCapability!.canAttackAt(unit.position, target)) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }

    if (unit.spec.nuclearBlast) {
      if (!state.map.isValidPosition(target)) return ActionResult.fail(state, ActionError.outOfRange);
      return ActionResult.ok(StrikeRules.nuclearBlast(state, unit, target));
    }

    GameState next;
    final defender = targetAt(state, unit, target, hidden: hidden);
    final atAircraft = defender != null && defender.isAir;
    if (atAircraft && spentOnAircraft(state, unit)) return ActionResult.fail(state, ActionError.cannotAct);
    if (defender != null) {
      next = CombatSystem.performAttack(state, unit, defender, spentId: unit.spec.expendable ? null : unit.id, hidden: hidden);
      if (unit.spec.expendable) return ActionResult.ok(_consume(next, unit));
      if (!identical(next, state) && unit.spec.role == CombatRole.gas) {
        next = DiplomacyRules.recordChemicalAttack(next, playerId, defender.ownerID);
      }
      // The attacker is spent in the same copy (unless nothing happened).
      if (!identical(next, state)) {
        if (atAircraft && AirDefence.units.contains(unit.type)) next = next.copyWith(shotsUsed: {...next.shotsUsed, unitId: 1});
        return ActionResult.ok(_exposedBy(next, unit));
      }
    } else {
      if (unit.spec.role == CombatRole.gas) return ActionResult.fail(state, ActionError.nothingToAttack);
      final building = hostileBuildingAt(state, playerId, target);
      if (building == null) return ActionResult.fail(state, ActionError.nothingToAttack);
      if (fallsByDamage(building)) {
        next = _attackDefensive(state, unit, building);
      } else {
        if (building is! Wall && !unit.isSiege && (_isRanged(unit) || !unit.canCapture)) {
          return ActionResult.fail(state, ActionError.cannotCaptureAtRange);
        }
        next = unit.isSiege
            ? _ramBuilding(state, unit, building)
            : building is Wall
                ? _damageWall(state, unit, building)
                : captureBuilding(state, building, playerId);
      }
    }
    if (unit.spec.expendable) return ActionResult.ok(_consume(next, unit));
    final spent = next.units.sublist(0); // a copy (sublist copies in one go)
    final replaced = GameState.placesOf(next.units, unit.id);
    for (final i in replaced) {
      spent[i] = spent[i].spent();
    }
    ListChanges.replaced(spent, next.units, replaced);
    return ActionResult.ok(_exposedBy(next.copyWith(units: spent), unit));
  }

  /// [buildings] with the building of id [id] (ids are unique within a list) replaced by [change] of it, in a copy that notes the replaced places (see
  /// [ListChanges]): what follows the list from hit to hit (the territory, the views) then looks at these entries only.
  static List<Building> buildingsReplaced(List<Building> buildings, String id, Building Function(Building) change) {
    final out = buildings.sublist(0);
    final places = <int>[];
    final at = RuleLookup.placeOfBuilding(buildings, id);
    if (at >= 0) {
      out[at] = change(out[at]);
      places.add(at);
    }
    ListChanges.replaced(out, buildings, places);
    return out;
  }

  static GameState _consume(GameState state, Unit unit) =>
      state.copyWith(units: state.units.where((u) => u.id != unit.id).toList());

  /// [state] after [attacker] struck: a stealth unit is exposed for two rounds by its strike (6.2.2 rule 6), whatever it hit.
  static GameState _exposedBy(GameState state, Unit attacker) =>
      attacker.spec.stealth == null ? state : StealthRules.expose(state, [attacker.id]);

  /// A battering ram wrecks buildings (city centres fall by damage and never get here).
  static GameState _ramBuilding(GameState state, Unit ram, Building building) {
    final damage = damageToBuilding(state, ram, building);
    var health = building.currentHealth - damage;
    if (building.type == BuildingType.cityCenter) {
      if (health < 1) health = 1;
    } else if (health <= 0) {
      return StrikeRules.onBuildingLost(state.withoutBuilding(building), building);
    }
    return state.copyWith(
      buildings: buildingsReplaced(state.buildings, building.id, (b) => b.copyWith(currentHealth: health)),
    );
  }

  /// What one attack of [unit] does to a building's health (no rank, no
  /// defence of the building): the attack value with the technology and
  /// mastery bonus and the sword of the events; a unit with a building factor
  /// (siege, ships, bombers) multiplies it and gets the siege mastery's extra
  /// against buildings, any other unit hits with its attack as it is.
  static int damageToBuilding(GameState state, Unit unit, [Building? target]) {
    if (unit.spec.role == CombatRole.gas) return 0;
    final siege = unit.isSiege;
    final bonus = 1 +
        ResearchRules.attackBonus(state, unit.ownerID, unit.type) +
        (siege ? MasteryRules.buildingDamageBonus(state.researchOf(unit.ownerID)) : 0);
    final multiplier = siege ? unit.spec.buildingDamage : 1;
    final interception = target == null ? 1.0 : StrikeRules.interceptionFactor(state, target.position, unit, target.ownerID,
        cityCentre: target.type == BuildingType.cityCenter);
    return (unit.combatCapability!.attackValue * multiplier * bonus * EventRules.attackFactor(state, unit) * interception).round();
  }

  /// What [unit]'s attack on the tower, fortress or flak tower [building]
  /// (nothing standing on its tile) would do: damage, take it over, or
  /// demolish it. [attack] does exactly this.
  static BuildingAttackPreview _planDefensive(GameState state, Unit unit, Building building) {
    final damage = damageToBuilding(state, unit, building);
    final max = building.maxHealth, before = building.currentHealth;
    final breachBefore = inBreach(building);
    if (breachBefore && isMeleeCapturer(unit)) {
      final taken = takenOver(state, building, unit.ownerID);
      return BuildingAttackPreview(
        building: building,
        kind: BuildingAttackKind.capture,
        damage: 0,
        healthBefore: before,
        healthAfter: taken.currentHealth,
        maxHealthBefore: max,
        maxHealthAfter: taken.maxHealth,
        levelBefore: building.level,
        levelAfter: taken.level,
        breachBefore: true,
        breachAfter: inBreach(taken),
      );
    }
    var after = before - damage;
    var kind = BuildingAttackKind.damage;
    if (after <= 0) {
      if (isMeleeCapturer(unit) || building.type == BuildingType.cityCenter) {
        // Nobody demolishes with melee, and a city centre is never demolished:
        // the building holds on by a thread.
        after = 1;
      } else {
        after = 0;
        kind = BuildingAttackKind.demolish;
      }
    }
    return BuildingAttackPreview(
      building: building,
      kind: kind,
      damage: before - after,
      healthBefore: before,
      healthAfter: after,
      maxHealthBefore: max,
      maxHealthAfter: max,
      levelBefore: building.level,
      levelAfter: building.level,
      breachBefore: breachBefore,
      breachAfter: after * 1.0 < max * TowerBalance.breachShare,
    );
  }

  static GameState _attackDefensive(GameState state, Unit unit, Building building) {
    final plan = _planDefensive(state, unit, building);
    switch (plan.kind) {
      case BuildingAttackKind.capture:
        return captureBuilding(state, building, unit.ownerID);
      case BuildingAttackKind.demolish:
        return StrikeRules.onBuildingLost(state.withoutBuilding(building), building);
      case BuildingAttackKind.damage:
        return state.copyWith(
          buildings: buildingsReplaced(state.buildings, building.id, (b) => b.copyWith(currentHealth: plan.healthAfter)),
        );
    }
  }

  /// What [attackerId] attacking the tile [target] would do to the tower,
  /// fortress or flak tower standing there: how much health it takes, whether
  /// the attack only damages, captures (with the level and health the
  /// building has afterwards) or demolishes it. Null when the attack hits
  /// something else: units on the tile are attacked first, the building is
  /// not a tower, fortress or flak tower, it is not hostile, or the unit
  /// cannot attack there. For the screens: it is what [attack] does.
  static BuildingAttackPreview? buildingAttackPreview(GameState state, Unit attacker, Position target) {
    final cap = attacker.combatCapability;
    if (cap == null || !attacker.canAct || SwimRules.isSwimming(state, attacker) || !StrikeRules.canLaunch(state, attacker)) {
      return null;
    }
    if (!cap.canAttackAt(attacker.position, target)) return null;
    if (attacker.spec.nuclearBlast || attacker.spec.role == CombatRole.gas || targetAt(state, attacker, target) != null) return null;
    final building = hostileBuildingAt(state, attacker.ownerID, target);
    if (building == null) return null;
    if (!fallsByDamage(building)) {
      if (!attacker.isSiege || attacker.spec.missileClass == null) return null;
    }
    return _planDefensive(state, attacker, building);
  }

  /// [building] as its new owner [newOwner] has it after taking it over: the
  /// level halved (rounded down, at least 1), the maximum health worked out
  /// again for that level (the mastery of the new owner counts, as for a
  /// building of its own that was raised to that level), half of it as
  /// health, no garrison (the units on the tile stay theirs).
  static Building takenOver(GameState state, Building building, String newOwner) {
    // A city centre: see [CityFall] (half the level, half the new maximum health).
    if (building.type == BuildingType.cityCenter) {
      return CityFall.preview(state, building.id, newOwner)?.fallen ?? building;
    }
    final level = _levelAfterCapture(building);
    Building fresh = switch (building) {
      DefensiveTower() => DefensiveTower(
          id: building.id, position: building.position, baseAttackValue: building.baseAttackValue, ownerID: newOwner),
      FlakTower() => FlakTower(id: building.id, position: building.position, ownerID: newOwner),
      Airfield() => Airfield(id: building.id, position: building.position, ownerID: newOwner),
      _ => Fortress(id: building.id, position: building.position, ownerID: newOwner),
    };
    fresh = ResearchRules.shapeNewBuilding(state, newOwner, fresh);
    while (fresh.level < level) {
      fresh = fresh.upgrade();
    }
    final health = (fresh.maxHealth * TowerBalance.captureHealthShare).round();
    return fresh.copyWith(currentHealth: health < 1 ? 1 : health);
  }

  static int _levelAfterCapture(Building b) {
    final l = b.effectiveLevel ~/ TowerBalance.captureLevelDivisor;
    return l < 1 ? 1 : l;
  }

  /// [state] after the share [share] of an attack of [unit] hit the airfield [field] (what an attack had left after the
  /// aircraft parked on it). A melee unit does not demolish.
  static GameState airfieldHit(GameState state, Unit unit, Building field, double share) {
    final full = unit.type == UnitType.virtualTower
        ? ResearchRules.towerDamage(state, unit.ownerID, unit.combatCapability!.attackValue)
        : damageToBuilding(state, unit, field);
    var health = field.currentHealth - (full * share).round();
    if (health <= 0) {
      if (!isMeleeCapturer(unit)) return StrikeRules.onBuildingLost(state.withoutBuilding(field), field);
      health = 1;
    }
    return state.copyWith(buildings: buildingsReplaced(state.buildings, field.id, (b) => b.copyWith(currentHealth: health)));
  }

  static GameState _damageWall(GameState state, Unit attacker, Wall wall) {
    final sword = EventRules.attackFactor(state, attacker);
    final value = attacker.combatCapability!.attackValue;
    final health = wall.currentHealth - (sword == 1.0 ? value : (value * sword).round());
    if (health <= 0) return state.withoutBuilding(wall);
    return state.copyWith(
      buildings: buildingsReplaced(state.buildings, wall.id, (b) => wall.copyWith(currentHealth: health)),
    );
  }

  /// Hands [building] over to [newOwner] (with the score for the capture).
  static GameState captureBuilding(GameState state, Building building, String newOwner) {
    // A city falls with its loot and its losses (see [CityFall]).
    if (building.type == BuildingType.cityCenter) return CityFall.take(state, building.id, newOwner);
    // The glory counts the level the building had (ScoreService); a tower,
    // fortress or flak tower comes over with half the levels.
    final scored = ScoreService.handleBuildingCapture(state, building, newOwner);
    final taken = fallsByDamage(building) ? takenOver(state, building, newOwner) : null;
    final handed = StrikeRules.onBuildingLost(scored, building).copyWith(
      buildings: buildingsReplaced(scored.buildings, building.id, (b) => (taken ?? b.copyWith(ownerID: newOwner))),
      // The old owner's self-repair setting does not go with it.
      autoRepair: scored.autoRepair.contains(building.id)
          ? ({...scored.autoRepair}..remove(building.id))
          : null,
    );
    // A conquered city is remembered.
    return building.type == BuildingType.cityCenter
        ? DiplomacyRules.recordCityTaken(handed, newOwner, building.ownerID)
        : handed;
  }
}

/// What an attack on a tower, fortress or flak tower does.
enum BuildingAttackKind {
  /// Health goes down; the building stays (a melee attack that would bring it
  /// to 0 leaves it at 1).
  damage,

  /// A melee unit takes the building over (it was in breach).
  capture,

  /// The building is gone (health reached 0 by a unit that cannot capture).
  demolish,
}

/// The outcome of one attack on a tower, fortress or flak tower, as
/// [CombatRules.buildingAttackPreview] gives it before the attack and as
/// [CombatRules.attack] does it.
class BuildingAttackPreview {
  final Building building;
  final BuildingAttackKind kind;

  /// The health the attack takes (0 for a capture).
  final int damage;
  final int healthBefore, healthAfter;
  final int maxHealthBefore, maxHealthAfter;
  final int levelBefore, levelAfter;

  /// Whether the building is in breach (health below a quarter) before and
  /// after the attack; after a capture, of the building as its new owner has it.
  final bool breachBefore, breachAfter;

  const BuildingAttackPreview({
    required this.building,
    required this.kind,
    required this.damage,
    required this.healthBefore,
    required this.healthAfter,
    required this.maxHealthBefore,
    required this.maxHealthAfter,
    required this.levelBefore,
    required this.levelAfter,
    required this.breachBefore,
    required this.breachAfter,
  });

  bool get captures => kind == BuildingAttackKind.capture;
  bool get demolishes => kind == BuildingAttackKind.demolish;
}

/// The places of a list of units by tile (see [CombatRules._unitsByTile]).
final class _TileIndex {
  List<Unit>? list;
  final Map<int, List<int>> index = {};

  /// Where each place stands in the places of its tile, and the list of the
  /// places of its tile.
  final List<int> _slotOf = [];
  final List<List<int>?> _listOf = [];

  /// Makes this the index of [units] without looking at the list it held.
  void rebuild(List<Unit> units) {
    index.clear();
    list = units;
    for (var i = 0; i < units.length; i++) {
      _addAt(CombatRules._tileKey(units[i].position), i);
    }
  }

  /// Makes this the index of [units], from the list it holds now.
  void follow(List<Unit> units) {
    final before = list;
    list = units;
    if (before == null) {
      for (var i = 0; i < units.length; i++) {
        _addAt(CombatRules._tileKey(units[i].position), i);
      }
      return;
    }
    final n0 = before.length, n1 = units.length;
    // One unit less or more in the middle of the list (one died, came into
    // sight or went out of it): the places after it move by one.
    if (n1 == n0 - 1 && _removed(before, units)) return;
    if (n1 == n0 + 1 && _inserted(before, units)) return;
    final common = n0 < n1 ? n0 : n1;
    final hint = n0 == n1 ? ListChanges.between(before, units) : null;
    for (var k = 0, count = hint?.length ?? common; k < count; k++) {
      final i = hint == null ? k : hint[k];
      final a = before[i], b = units[i];
      if (sameEntry(a, b)) continue;
      _refile(a, b, i);
    }
    for (var i = n0 - 1; i >= common; i--) {
      _takeAt(CombatRules._tileKey(before[i].position), i);
    }
    for (var i = common; i < n1; i++) {
      _addAt(CombatRules._tileKey(units[i].position), i);
    }
  }

  /// [units] is [before] without one unit (one died), with others changed or
  /// not: the places after it come down by one, and only the units that stand
  /// on another tile are filed again (the walk over all places below would
  /// file nearly every one of them again). False, with nothing changed, when
  /// the two do not line up like that. (The ids only line the lists up: each
  /// place is filed by the tiles of the two entries paired, whatever they are.)
  bool _removed(List<Unit> before, List<Unit> units) {
    final n1 = units.length;
    var gone = n1;
    final changed = <int>[]; // places of [units] that hold another entry
    for (var i = 0; i < n1; i++) {
      var a = before[i < gone ? i : i + 1];
      final b = units[i];
      if (sameEntry(a, b)) continue;
      if (a.id != b.id) {
        if (i >= gone) return false;
        gone = i;
        a = before[i + 1];
        if (sameEntry(a, b)) continue;
        if (a.id != b.id) return false;
      }
      changed.add(i);
    }
    _takeAt(CombatRules._tileKey(before[gone].position), gone);
    for (var q = gone + 1; q <= n1; q++) {
      final at = _listOf[q]!, slot = _slotOf[q];
      at[slot] = q - 1;
      _listOf[q - 1] = at;
      _slotOf[q - 1] = slot;
    }
    for (final i in changed) {
      _refile(before[i < gone ? i : i + 1], units[i], i);
    }
    return true;
  }

  /// Files place [i], where [a] was and [b] is now, under the tile of [b].
  void _refile(Unit a, Unit b, int i) {
    final from = CombatRules._tileKey(a.position), to = CombatRules._tileKey(b.position);
    if (from == to) return;
    _takeAt(from, i);
    _addAt(to, i);
  }

  /// [units] is [before] with one unit more: the places from it go up by one.
  bool _inserted(List<Unit> before, List<Unit> units) {
    final n0 = before.length;
    var p = 0;
    while (p < n0 && sameEntry(before[p], units[p])) {
      p++;
    }
    for (var i = p; i < n0; i++) {
      if (!sameEntry(before[i], units[i + 1])) return false;
    }
    while (_slotOf.length <= n0) {
      _slotOf.add(0);
      _listOf.add(null);
    }
    for (var q = n0 - 1; q >= p; q--) {
      final at = _listOf[q]!, slot = _slotOf[q];
      at[slot] = q + 1;
      _listOf[q + 1] = at;
      _slotOf[q + 1] = slot;
    }
    _addAt(CombatRules._tileKey(units[p].position), p);
    return true;
  }

  void _addAt(int key, int i) {
    while (_slotOf.length <= i) {
      _slotOf.add(0);
      _listOf.add(null);
    }
    var at = index[key];
    if (at == null) {
      // The first unit of a tile (most tiles hold one): a list of one, which
      // is made at its size instead of growing to it.
      index[key] = at = [i];
      _slotOf[i] = 0;
    } else {
      _slotOf[i] = at.length;
      at.add(i);
    }
    _listOf[i] = at;
  }

  void _takeAt(int key, int i) {
    final at = _listOf[i]!;
    final last = at.removeLast();
    if (last != i) {
      final j = _slotOf[i];
      at[j] = last;
      _slotOf[last] = j;
    }
    _listOf[i] = null;
  }
}

/// Lists of places by tile, in an open-addressing table over the tile's
/// coordinates (a hash map of integer keys cost a hundred instructions a
/// look-up, and the buildings of a tile are asked for all the time). A tile
/// keeps its list when it empties.
final class _TileLists {
  Int32List _xs, _ys;
  List<List<int>?> _lists;
  int _used = 0;

  /// A table with room for [tiles] tiles, so that it need not grow while they
  /// are entered.
  factory _TileLists(int tiles) {
    var size = 64;
    while (size < 2 * (tiles + 1)) {
      size *= 2;
    }
    return _TileLists._(Int32List(size), Int32List(size), List.filled(size, null));
  }

  _TileLists._(this._xs, this._ys, this._lists);

  static int _slot(int x, int y) => (x * 73856093) ^ (y * 19349663);

  /// The list of the tile ([x], [y]), or null when it never had one.
  List<int>? at(int x, int y) {
    final lists = _lists, xs = _xs, ys = _ys, mask = lists.length - 1;
    var i = _slot(x, y) & mask;
    while (true) {
      final l = lists[i];
      if (l == null) return null;
      if (xs[i] == x && ys[i] == y) return l;
      i = (i + 1) & mask;
    }
  }

  /// The list of the tile ([x], [y]), made when there is none yet.
  List<int> ensure(int x, int y) {
    if (2 * (_used + 1) > _lists.length) _grow();
    final lists = _lists, xs = _xs, ys = _ys, mask = lists.length - 1;
    var i = _slot(x, y) & mask;
    while (true) {
      final l = lists[i];
      if (l == null) {
        final made = <int>[];
        lists[i] = made;
        xs[i] = x;
        ys[i] = y;
        _used++;
        return made;
      }
      if (xs[i] == x && ys[i] == y) return l;
      i = (i + 1) & mask;
    }
  }

  /// Lowers every place above [gone] by one (the entry at [gone] was taken out of the list).
  void moveDownAfter(int gone) {
    final lists = _lists;
    for (var k = 0; k < lists.length; k++) {
      final l = lists[k];
      if (l == null) continue;
      for (var j = 0; j < l.length; j++) {
        if (l[j] > gone) l[j]--;
      }
    }
  }

  void _grow() {
    final oldLists = _lists, oldXs = _xs, oldYs = _ys;
    final size = oldLists.length * 2;
    final lists = List<List<int>?>.filled(size, null);
    final xs = Int32List(size), ys = Int32List(size);
    final mask = size - 1;
    for (var k = 0; k < oldLists.length; k++) {
      final l = oldLists[k];
      if (l == null) continue;
      var i = _slot(oldXs[k], oldYs[k]) & mask;
      while (lists[i] != null) {
        i = (i + 1) & mask;
      }
      lists[i] = l;
      xs[i] = oldXs[k];
      ys[i] = oldYs[k];
    }
    _lists = lists;
    _xs = xs;
    _ys = ys;
  }
}
