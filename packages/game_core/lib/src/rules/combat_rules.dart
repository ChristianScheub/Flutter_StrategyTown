import '../models/list_changes.dart';
import '../models/buildings/building.dart';
import '../models/buildings/wall.dart';
import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../services/score_service.dart';
import 'action_result.dart';
import 'diplomacy_rules.dart';
import 'research_rules.dart';
import 'rule_helpers.dart';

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
  static Unit? targetAt(GameState state, Unit attacker, Position pos) {
    final x = pos.x, y = pos.y;
    // The first aircraft standing there, else the first unit: what the sort
    // below gives as long as it sorts by insertion (up to 32 entries, where
    // equal entries keep their order). More hits on one tile take the sort.
    Unit? first, firstAir;
    var count = 0;
    final units = state.units;
    // Units of one owner stand together on a tile: the war check is made
    // once per run of owners.
    String? lastOwner;
    var lastWar = false;
    final hits = _hits..clear();
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (u.position.x != x || u.position.y != y) continue;
      final owner = u.ownerID;
      if (!identical(owner, lastOwner)) {
        lastOwner = owner;
        lastWar = DiplomacyRules.atWar(state, attacker.ownerID, owner);
      }
      if (lastWar &&
          !state.isEmbarked(u.id) &&
          CombatSystem.canHit(attacker, u)) {
        first ??= u;
        if (u.isAir) firstAir ??= u;
        count++;
        hits.add(u);
      }
    }
    if (count <= 32) return firstAir ?? first;
    // Every unit that may be hit, in list order (collected in the pass above).
    final candidates = hits.sublist(0);
    hits.clear();
    candidates.sort((a, b) =>
        (b.isAir ? 1 : 0).compareTo(a.isAir ? 1 : 0));
    return candidates.first;
  }

  /// Kept for [targetAt]: the units it may hit, filled anew on every call.
  static final List<Unit> _hits = [];

  /// The hostile unit that stops [mover] from entering [pos]: only units in
  /// the same layer (air or surface) block.
  static Unit? blockingUnitAt(GameState state, Unit mover, Position pos) {
    final x = pos.x, y = pos.y;
    for (final u in state.units) {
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

  static Building? hostileBuildingAt(GameState state, String playerId, Position pos) {
    final buildings = state.buildings;
    final at = _buildingsAt(buildings)[(pos.x + 1048576) * 4194304 + (pos.y + 1048576)];
    if (at == null) return null;
    for (final i in at) {
      final b = buildings[i];
      if (DiplomacyRules.atWar(state, playerId, b.ownerID)) return b;
    }
    return null;
  }

  /// The indices of the buildings by tile, in the order of the list. Kept per
  /// list (a state's lists are never changed): moves ask again and again
  /// while the buildings stay the same. A new list whose buildings all stand
  /// where those of the last one stood takes over its indices.
  static Map<int, List<int>> _buildingsAt(List<Building> buildings) {
    // The list asked last first (before the expando).
    if (identical(buildings, _askedList)) return _askedIndex!;
    _askedList = buildings;
    return _askedIndex = _buildingsAt0(buildings);
  }

  static List<Building>? _askedList;
  static Map<int, List<int>>? _askedIndex;

  static Map<int, List<int>> _buildingsAt0(List<Building> buildings) {
    final known = _byTile[buildings];
    if (known != null) return known;
    final last = _lastList?.target;
    final index = last != null && _samePlaces(last, buildings) ? _lastIndex! : _group(buildings);
    _lastList = WeakReference(buildings);
    _lastIndex = index;
    return _byTile[buildings] = index;
  }

  static final Expando<Map<int, List<int>>> _byTile = Expando();
  static WeakReference<List<Building>>? _lastList;
  static Map<int, List<int>>? _lastIndex;

  static bool _samePlaces(List<Building> a, List<Building> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (identical(x, y)) continue;
      final p = x.position, q = y.position;
      if (p.x != q.x || p.y != q.y) return false;
    }
    return true;
  }

  static Map<int, List<int>> _group(List<Building> buildings) {
    final out = <int, List<int>>{};
    for (var i = 0; i < buildings.length; i++) {
      final p = buildings[i].position;
      (out[(p.x + 1048576) * 4194304 + (p.y + 1048576)] ??= []).add(i);
    }
    return out;
  }

  /// Whether [attacker] could attack [target] right now.
  static bool canAttack(GameState state, Unit attacker, Position target) {
    final cap = attacker.combatCapability;
    if (cap == null || !attacker.canAct) return false;
    if (!cap.canAttackAt(attacker.position, target)) return false;
    if (targetAt(state, attacker, target) != null) return true;
    final building = hostileBuildingAt(state, attacker.ownerID, target);
    return building != null &&
        (building is Wall || attacker.isSiege || (attacker.canCapture && !_isRanged(attacker)));
  }

  /// Units that fight from a distance (archers) cannot capture buildings, so
  /// they cannot take things from behind a wall.
  static bool _isRanged(Unit unit) => (unit.combatCapability?.attackRange ?? 1) > 1;

  /// [unitId] attacks whatever hostile unit or building is at [target].
  /// Units are attacked first; walls are damaged, other buildings are captured
  /// (by melee units only; ranged units can only hit units and walls).
  /// An attack uses up all remaining action points.
  static ActionResult attack(
      GameState state, String playerId, String unitId, Position target) {
    final (unit, err) = RuleLookup.ownedUnit(state, playerId, unitId);
    if (unit == null) return ActionResult.fail(state, err!);
    if (unit.combatCapability == null) {
      return ActionResult.fail(state, ActionError.wrongUnitType);
    }
    if (!unit.canAct) return ActionResult.fail(state, ActionError.cannotAct);
    if (!unit.combatCapability!.canAttackAt(unit.position, target)) {
      return ActionResult.fail(state, ActionError.outOfRange);
    }

    GameState next;
    final defender = targetAt(state, unit, target);
    if (defender != null) {
      next = CombatSystem.performAttack(state, unit, defender, spentId: unit.id);
      // The attacker is spent in the same copy (unless nothing happened).
      if (!identical(next, state)) return ActionResult.ok(next);
    } else {
      final building = hostileBuildingAt(state, playerId, target);
      if (building == null) return ActionResult.fail(state, ActionError.nothingToAttack);
      if (building is! Wall && !unit.isSiege && (_isRanged(unit) || !unit.canCapture)) {
        return ActionResult.fail(state, ActionError.cannotCaptureAtRange);
      }
      next = unit.isSiege
          ? _ramBuilding(state, unit, building)
          : building is Wall
              ? _damageWall(state, unit, building)
              : captureBuilding(state, building, playerId);
    }
    final spent = next.units.sublist(0); // a copy (sublist copies in one go)
    final replaced = GameState.placesOf(next.units, unit.id);
    for (final i in replaced) {
      spent[i] = spent[i].copyWith(actionsLeft: 0);
    }
    ListChanges.replaced(spent, next.units, replaced);
    return ActionResult.ok(next.copyWith(units: spent));
  }

  /// A battering ram wrecks buildings. A city centre is damaged but never
  /// destroyed (it must be captured), everything else is destroyed at 0 health.
  static GameState _ramBuilding(GameState state, Unit ram, Building building) {
    final bonus = 1 + ResearchRules.attackBonus(state, ram.ownerID, ram.type);
    final multiplier = ram.spec.buildingDamage;
    final damage = (ram.combatCapability!.attackValue * multiplier * bonus).round();
    var health = building.currentHealth - damage;
    if (building.type == BuildingType.cityCenter) {
      if (health < 1) health = 1;
    } else if (health <= 0) {
      return state.withoutBuilding(building);
    }
    return state.copyWith(
      buildings: state.buildings
          .map((b) => b.id == building.id ? b.copyWith(currentHealth: health) : b)
          .toList(),
    );
  }

  static GameState _damageWall(GameState state, Unit attacker, Wall wall) {
    final health = wall.currentHealth - attacker.combatCapability!.attackValue;
    if (health <= 0) return state.withoutBuilding(wall);
    return state.copyWith(
      buildings: state.buildings
          .map((b) => b.id == wall.id ? wall.copyWith(currentHealth: health) : b)
          .toList(),
    );
  }

  /// Hands [building] over to [newOwner] (with the score for the capture).
  static GameState captureBuilding(GameState state, Building building, String newOwner) {
    final scored = ScoreService.handleBuildingCapture(state, building, newOwner);
    return scored.copyWith(
      buildings: scored.buildings
          .map((b) => b.id == building.id ? b.copyWith(ownerID: newOwner) : b)
          .toList(),
    );
  }
}
