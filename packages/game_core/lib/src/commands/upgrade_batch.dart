import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/game_rng.dart';
import '../models/list_changes.dart';
import '../rules/research_rules.dart';
import '../rules/rule_helpers.dart';
import '../rules/territory.dart';
import '../rules/territory_expulsion.dart';
import '../rules/territory_source.dart';
import 'game_command.dart';
import 'game_event_log.dart';
import 'game_recorder.dart';

/// What [UpgradeBatch] needs of whoever upgrades: the session of a turn.
abstract interface class UpgradeHost {
  /// The game itself, and as the player knows it.
  GameState get real;
  set real(GameState state);
  GameState get state;
  String get playerId;

  /// Whether commands are permitted and sent as usual, so that a batch may write into [real].
  bool get batches;
  bool Function(GameCommand, String?)? get allowsPurchase;
  Map<String, int> get accepted;

  /// One [UpgradeBuilding] by the usual way.
  bool upgrade(String buildingId);
}

/// A computer player's upgrades of one step of its turn, carried out with **one**
/// copy of the building list and one look at the borders: the same states and
/// recording as one [UpgradeBuilding] each, which copy the whole list (and patch
/// the territory) every time.
///
/// The way to it is [UpgradeHost], which the session of a turn is: a host that permits or sends its own way
/// ([UpgradeHost.batches] false) gets one command each.
///
/// [upgrade] pays at once (the session's stores are those after it), the
/// buildings change at [commit]: until then ask [building] for one, not the
/// session's list. A city, a game that keeps something per command (finds,
/// goals, the event log), and a set that would move a unit over a border go
/// through the usual command. (Fog of war keeps nothing per upgrade: a player
/// remembers others' buildings only, and only around a unit or a building that
/// acted, see [FogRules.afterCommand].)
class UpgradeBatch {
  UpgradeBatch(this.s);

  final UpgradeHost s;

  /// The game before the first upgrade that waits.
  GameState? _start;

  /// The buildings upgraded and not yet in the list, by id.
  final Map<String, Building> _waiting = {};

  /// The upgrades that wait, in order, with the ids drawn before each.
  final List<(String, int)> _order = [];

  static bool _batchable(GameState state) {
    final objectives = state.scenario?.objectives;
    return !GameEventLog.enabled &&
        state.events.sites.isEmpty &&
        (objectives == null || objectives.verdict != null);
  }

  /// The building with [id] as the upgrades so far left it, or null.
  Building? building(String id) {
    final waiting = _waiting[id];
    if (waiting != null) return waiting;
    final buildings = s.state.buildings;
    final at = RuleLookup.placeOfBuilding(buildings, id);
    return at < 0 ? null : buildings[at];
  }

  /// [b] as the upgrades so far left it (itself unless one of them waits).
  Building current(Building b) => _waiting[b.id] ?? b;

  /// Whether a waiting upgrade claims more land than the building it replaces: then the borders, and perhaps units,
  /// move with the list.
  bool _claims = false;

  /// [commit] when the borders may change with it. The others can wait: nothing but the levels, the health and the
  /// stores differs until then, and a turn's steps ask [current] for those.
  void settleBorders() {
    if (_claims) commit();
  }

  /// One upgrade, as the command would; true when accepted.
  bool upgrade(String id) {
    // A second upgrade of a building that waits: what may be bought is asked about the building in the list.
    if (s.allowsPurchase != null && _waiting.containsKey(id)) commit();
    final state = s.real;
    final current = s.batches && _batchable(state) ? building(id) : null;
    if (current == null || current.type == BuildingType.cityCenter) {
      commit();
      return s.upgrade(id);
    }
    final me = s.playerId;
    // The refusals of the command, in its order.
    if (s.allowsPurchase?.call(UpgradeBuilding(me, id), null) == false) return false;
    if (state.isGameOver || state.isEliminated(me) || current.ownerID != me || current.atMaxLevel) return false;
    final cost = ResearchRules.upgradeCost(state, me, current);
    final resources = state.getPlayerResources(me);
    if (!resources.hasEnoughMultiple(cost)) return false;
    _start ??= state;
    _order.add((id, GameRng.idCalls));
    final next = current.upgrade();
    _claims = _claims || TerritorySource.claimOf(next) != TerritorySource.claimOf(current);
    _waiting[id] = next;
    s.real = state.updatePlayerResources(me, resources.subtractMultiple(cost));
    return true;
  }

  /// Puts the waiting upgrades into the building list.
  void commit() {
    final start = _start;
    if (start == null) return;
    final state = s.real;
    final buildings = state.buildings;
    final out = buildings.sublist(0);
    final places = <int>[];
    for (final e in _waiting.entries) {
      final at = RuleLookup.placeOfBuilding(buildings, e.key);
      out[at] = e.value;
      places.add(at);
    }
    places.sort();
    ListChanges.replaced(out, buildings, places);
    final next = state.copyWith(buildings: out);
    final order = List.of(_order);
    _start = null;
    _claims = false;
    _waiting.clear();
    _order.clear();
    // Sources only grow by upgrades: when nobody stands on land closed to them
    // at the end, nobody did after any single upgrade either.
    final moves = !identical(Territory.of(start), Territory.of(next)) &&
        !identical(TerritoryExpulsion.settle(next).$1, next);
    if (moves) {
      // One by one, each moving whom it moves.
      s.real = start;
      for (final (id, _) in order) {
        s.upgrade(id);
      }
      return;
    }
    s.real = next;
    for (final (id, ids) in order) {
      s.accepted['upgradeBuilding'] = (s.accepted['upgradeBuilding'] ?? 0) + 1;
      GameRecorder.active?.command(state, UpgradeBuilding(s.playerId, id), ids);
    }
  }
}
