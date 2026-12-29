import '../ai_module.dart';
import 'package:game_core/ai_support.dart';
import '../../analysis/event_outlook.dart';
import '../../perception/ai_view.dart';
import '../../perception/unit_places.dart';

/// The moves of [EventOutlook] that need units: in a plague the wounded go
/// home to heal, and a fighter walks to a ruin that has been seen. Runs
/// before the army, which then leaves them alone.
base class EventResponseModule extends AiModule {
  EventResponseModule(super.t);

  String get me => s.playerId;

  /// Below this share of their health units go to heal in a plague.
  static const double wounded = 0.6;

  /// How far (in moves of this round) a city may be to go there.
  static const int reach = 2;

  void run() {
    _plague();
    _find();
    _dam();
  }

  /// What a dam needs to leave in the store.
  static const _damKeep = {ResourceType.wood: 150, ResourceType.stone: 100};

  void _dam() {
    final state = s.state;
    if (!EventOutlook.on(state, me, 'evDam')) return;
    final site = EventOutlook.damSite(state, me);
    if (site == null) return;
    final cost = baseBuildingCosts[BuildingType.dam] ?? const {};
    final res = state.getPlayerResources(me);
    if (cost.entries.any((e) => res.getAmount(e.key) < e.value + (_damKeep[e.key] ?? 0))) return;
    // The nearest free architect, to a dry tile beside the site.
    Unit? builder;
    var bestD = 1 << 30;
    for (final u in state.units) {
      if (u.ownerID != me || u.type != UnitType.architect || !u.canAct || u.actionsLeft <= 0 || mem.homeBusy.contains(u.id)) continue;
      final d = u.position.manhattanDistance(site);
      if (d < bestD) {
        bestD = d;
        builder = u;
      }
    }
    if (builder == null) return;
    mem.homeBusy.add(builder.id);
    if (bestD == 1) {
      s.issue(BuildOnWater(me, builder.id, BuildingType.dam, site));
      return;
    }
    Position? shore;
    var shoreD = 1 << 30;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final p = Position(x: site.x + dx, y: site.y + dy);
      final t = state.map.getTile(p);
      if (!t.isWalkable || t.type == TileType.water || state.units.any((o) => o.position == p && o.ownerID != me)) continue;
      final d = p.manhattanDistance(builder.position);
      if (d < shoreD) {
        shoreD = d;
        shore = p;
      }
    }
    if (shore == null) return;
    final route = PathFinder.path(state, builder, shore);
    if (route == null || route.isEmpty) return;
    final leg = MovementRules.legEnd(s.state, builder, route);
    if (leg != null) s.move(builder.id, leg);
    final moved = UnitPlaces.find(s.state.units, builder.id);
    if (moved != null && moved.position.manhattanDistance(site) == 1 && moved.actionsLeft > 0) {
      s.issue(BuildOnWater(me, moved.id, BuildingType.dam, site));
    }
  }

  /// How far a ruin may be (in tiles) for a fighter to go there.
  static const int findReach = 30;

  void _find() {
    final real = s.real;
    if (!EventOutlook.on(real, me, 'evFind')) return;
    if (real.events.sites.isEmpty) {
      mem.ruinSeeker = null;
      return;
    }
    Position? ruin;
    for (final site in EventRules.visibleSites(real, me)) {
      if (site.kind == EventKind.find && site.player == me) ruin = Position(x: site.x, y: site.y);
    }
    if (ruin == null || AiView(s.state, me).opponents.isNotEmpty) {
      mem.ruinSeeker = null;
      return;
    }
    final target = ruin;
    var seeker = mem.ruinSeeker == null ? null : UnitPlaces.find(s.state.units, mem.ruinSeeker!);
    if (seeker == null) {
      var best = findReach + 1;
      for (final u in s.state.units) {
        if (u.ownerID != me || !u.isCombatUnit || u.isNaval || u.isAir || u.type == UnitType.commander) continue;
        if (s.state.isEmbarked(u.id) || !u.canAct || u.actionsLeft <= 0) continue;
        final d = u.position.manhattanDistance(target);
        if (d < best) {
          best = d;
          seeker = u;
        }
      }
    }
    if (seeker == null) return;
    mem.ruinSeeker = seeker.id;
    if (!seeker.canAct || seeker.actionsLeft <= 0) return;
    mem.drafted.add(seeker.id);
    final route = PathFinder.path(s.state, seeker, target);
    if (route == null || route.isEmpty) {
      mem.ruinSeeker = null;
      return;
    }
    final leg = MovementRules.legEnd(s.state, seeker, route);
    if (leg != null) s.move(seeker.id, leg);
  }

  void _plague() {
    final state = s.state;
    // From the warning on (three rounds ahead), so they heal before it breaks out.
    if (!EventOutlook.on(state, me, 'evPlague') ||
        !(EventOutlook.running(state, me, EventKind.plague) || EventOutlook.coming(state, me, EventKind.plague) != null)) {
      return;
    }
    final cities = [for (final b in state.buildings) if (b.ownerID == me && b.type == BuildingType.cityCenter) b];
    if (cities.isEmpty) return;
    final area = CityArea.of(state);
    final housed = <String>{};
    for (final b in state.buildings) {
      if (b.ownerID != me || b.type != BuildingType.housing) continue;
      final city = area.homeCityOf(me, b.position);
      if (city != null) housed.add(city.id);
    }
    final ids = [
      for (final u in state.units)
        if (u.ownerID == me && u.isCombatUnit && !u.isNaval && !u.isAir && u.canAct && u.actionsLeft > 0 &&
            !state.isEmbarked(u.id) && u.currentHealth < wounded * u.maxHealth &&
            !cities.any((c) => c.position.manhattanDistance(u.position) <= 1) &&
            !_enemyNear(state, u.position))
          u.id,
    ];
    for (final id in ids) {
      final u = UnitPlaces.find(s.state.units, id);
      if (u == null) continue;
      final to = _home(u, cities, housed);
      if (to == null) continue;
      mem.drafted.add(u.id);
      final route = PathFinder.path(s.state, u, to);
      if (route == null || route.isEmpty) continue;
      final leg = MovementRules.legEnd(s.state, u, route);
      if (leg != null) s.move(u.id, leg);
    }
  }

  bool _enemyNear(GameState state, Position p) {
    for (final o in state.units) {
      if (o.ownerID != me && o.isCombatUnit && o.position.manhattanDistance(p) <= 2 && state.playerManager.getPlayer(o.ownerID) != null) {
        return true;
      }
    }
    return false;
  }

  /// A free tile next to a city of [u]'s within [reach] rounds: housing first, then the nearest.
  Position? _home(Unit u, List<Building> cities, Set<String> housed) {
    final moves = MovementRules.fullReach(s.state, u);
    Building? best;
    var bestScore = 1 << 30;
    for (final c in cities) {
      final d = c.position.manhattanDistance(u.position);
      if (d > reach * moves + 1) continue;
      final score = d - (housed.contains(c.id) ? moves : 0);
      if (score < bestScore) {
        bestScore = score;
        best = c;
      }
    }
    if (best == null) return null;
    Position? spot;
    var spotD = 1 << 30;
    for (final (dx, dy) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final p = Position(x: best.position.x + dx, y: best.position.y + dy);
      final tile = s.state.map.getTile(p);
      if (!tile.isWalkable && !(dx == 0 && dy == 0)) continue;
      if (s.state.units.any((o) => o.position == p && o.ownerID != me)) continue;
      final d = p.manhattanDistance(u.position);
      if (d < spotD) {
        spotD = d;
        spot = p;
      }
    }
    return spot;
  }
}
