import '../../rules/movement_rules.dart';
import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/game/game_events.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/event_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/terrain_events.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import 'ai_view.dart';

/// Random events, answered the way a careful player answers them: from the
/// same weather report a human reads ([EventRules.upcoming]) and what is
/// running now ([EventRules.activeFor]).
///
/// Each answer has a name of its own, so it can be switched off on its own
/// ([AiExperiment.off]):
///  * `evPlague`: Medicine first when a plague is announced; from the warning
///    on the wounded go into a city (one with housing first) to heal there.
///  * `evFood`: food that a drought would spoil, or a rich harvest brings in,
///    is turned into soldiers.
///  * `evFlood`: nothing is built on land an announced flood will cover; farms
///    go on the fertile mud a flood leaves behind.
///  * `evCrater`: miners go for the iron of a meteorite's crater.
///  * `evWar`: an enemy whose army an event has just hurt is attacked sooner.
///  * `evDam`: a player a flood threatens researches Hydraulics, and an
///    architect builds a dam on the river where it keeps most of its
///    buildings dry (rivers only: a dam on the coast would shut the harbours).
///  * `evSword`: the bearer of an enemy's magic sword is the first target.
///  * `evFind`: a fighter goes for a ruin of its own once one has been seen
///    (not before, and not while a war is on).
class EventResponse {
  EventResponse._();

  /// The answers every computer player plays, on every level (each can be
  /// switched off for a comparison with [AiExperiment.off]); others would
  /// only be played on trial.
  static const Set<String> adopted = {
    'evPlague', 'evFood', 'evFlood', 'evCrater', 'evDam', 'evFind', 'evWar', 'evSword',
  };

  /// Whether [player] plays the answer [name] (events must be on).
  static bool on(GameState state, String player, String name) =>
      state.eventFrequency.isOn &&
      (adopted.contains(name) ? AiExperiment.on(name) : AiExperiment.trial(player, name));

  static final Map<String, (int, List<EventForecast>)> _reports = {};

  /// The weather report of [player] this round (worked out once a round).
  static List<EventForecast> report(GameState state, String player) {
    final kept = _reports[player];
    final key = state.turn ^ (state.map.seed << 12);
    if (kept != null && kept.$1 == key) return kept.$2;
    final r = EventRules.upcoming(state, player);
    _reports[player] = (key, r);
    return r;
  }

  /// An event of [kind] that may still come (announced, not called off).
  static EventForecast? coming(GameState state, String player, EventKind kind) {
    for (final f in report(state, player)) {
      if (f.kind == kind && f.affected && (!f.certain || f.happens)) return f;
    }
    return null;
  }

  static bool running(GameState state, String player, EventKind kind) {
    for (final e in state.events.effects) {
      if (e.kind == kind && e.player == player && e.runsIn(state.turn)) return true;
    }
    return false;
  }

  // ---- plague ----------------------------------------------------------------

  /// A plague is announced or runs: Medicine is worth more now.
  static bool wantsMedicine(GameState state, String player) =>
      on(state, player, 'evPlague') &&
      (running(state, player, EventKind.plague) || coming(state, player, EventKind.plague) != null);

  // ---- food ------------------------------------------------------------------

  /// Extra soldiers to train this round: food that a full drought starting
  /// next round would spoil (no granary), or the surplus of a rich harvest.
  static int extraSoldiers(GameState state, String player) {
    if (!on(state, player, 'evFood')) return 0;
    for (final f in report(state, player)) {
      if (f.kind != EventKind.drought || !f.certain || !f.happens || f.mild || !f.affected) continue;
      final spoil = EventRules.spoilEstimate(state, player);
      if (spoil >= 60) return (spoil ~/ 60).clamp(1, 4);
    }
    if (running(state, player, EventKind.richHarvest)) return 1;
    return 0;
  }

  /// The food the trainer keeps back may be spent when it would spoil anyway.
  static bool spendFood(GameState state, String player) {
    if (!on(state, player, 'evFood')) return false;
    for (final f in report(state, player)) {
      if (f.kind == EventKind.drought && f.certain && f.happens && !f.mild && f.affected) {
        return EventRules.spoilEstimate(state, player) > 0;
      }
    }
    return false;
  }

  // ---- flood -----------------------------------------------------------------

  static final Map<String, (int, Set<int>)> _flood = {};

  /// Tiles an announced flood of [player] will cover (or covers now).
  static Set<int> floodLand(GameState state, String player) {
    final kept = _flood[player];
    final key = state.turn ^ (state.map.seed << 12) ^ (state.buildings.length << 40);
    if (kept != null && kept.$1 == key) return kept.$2;
    final out = <int>{};
    for (final f in report(state, player)) {
      if (f.kind != EventKind.flood || !f.affected || (f.certain && !f.happens)) continue;
      for (final (p, _) in TerrainEvents.planFor(state, player, f.start).tiles) {
        out.add(TerrainEvents.key(p.x, p.y));
      }
    }
    for (final c in state.events.terrain) {
      if (c.kind == TerrainKind.flood) out.add(TerrainEvents.key(c.x, c.y));
    }
    _flood[player] = (key, out);
    return out;
  }

  /// Whether a building of [player] at [p] would stand in the water soon.
  static bool floodSite(GameState state, String player, Position p) =>
      on(state, player, 'evFlood') && floodLand(state, player).contains(TerrainEvents.key(p.x, p.y));

  /// Farms: the fertile mud of a flood first.
  static bool mudFirst(GameState state, String player) =>
      on(state, player, 'evFlood') && state.events.terrain.isNotEmpty;

  static bool mud(GameState state, Tile t) => TerrainEvents.hasMud(state, t.position);

  // ---- dams ------------------------------------------------------------------

  /// A flood is announced, or has struck [player] before.
  static bool floodThreat(GameState state, String player) {
    if (coming(state, player, EventKind.flood) != null) return true;
    for (final e in state.events.log) {
      if (e.kind == EventKind.flood && e.player == player && e.phase == 'started') return true;
    }
    return false;
  }

  /// Hydraulics is worth more: a flood threatens and a river runs near.
  static bool wantsHydraulics(GameState state, String player) {
    if (!on(state, player, 'evDam') || !floodThreat(state, player)) return false;
    final home = EventRules.homeCity(state, player);
    return home != null && TerrainEvents.scan(state, home.position).rivers.isNotEmpty;
  }

  /// The least buildings a dam must keep dry to be worth it.
  static const int damWorth = 3;

  /// The best place for a dam of [player]: a river tile, still water and free,
  /// with land beside it, that keeps the most of its buildings out of the
  /// flood (those not kept dry by a dam yet); null when none keeps [damWorth].
  static Position? damSite(GameState state, String player) {
    if (!on(state, player, 'evDam') || !state.researchOf(player).completed.contains('hydraulics')) return null;
    if (!floodThreat(state, player)) return null;
    final home = EventRules.homeCity(state, player);
    if (home == null) return null;
    final dams = TerrainEvents.damsOf(state);
    final exposed = <Position>[
      for (final b in state.buildings)
        if (b.ownerID == player &&
            b.type != BuildingType.cityCenter &&
            b.type != BuildingType.dam &&
            (state.map.getTile(b.position).type == TileType.grass || state.map.getTile(b.position).type == TileType.forest) &&
            !TerrainEvents.protectedBy(dams, b.position))
          b.position,
    ];
    if (exposed.length < damWorth) return null;
    final taken = {for (final b in state.buildings) b.position, for (final u in state.units) u.position};
    Position? best;
    var most = damWorth - 1;
    for (final r in TerrainEvents.scan(state, home.position).rivers) {
      final t = state.map.getTile(r);
      if (t.type != TileType.water || t.hasBuilding || taken.contains(r) || TerrainEvents.isFlooded(state, r)) continue;
      if (BuildRules.zoneError(state, player, BuildingType.dam, r) != null) continue; // another player's water
      var n = 0;
      for (final p in exposed) {
        if (p.manhattanDistance(r) <= TerrainEvents.damReach) n++;
      }
      if (n > most) {
        most = n;
        best = r;
      }
    }
    return best;
  }

  // ---- crater ----------------------------------------------------------------

  /// A crater: a mountain with at least the iron a meteorite leaves.
  static bool crater(Tile t) =>
      t.type == TileType.mountain && t.resourceType == ResourceType.iron && t.resourceAmount >= TerrainEvents.craterIron;

  static bool craterFirst(GameState state, String player) =>
      on(state, player, 'evCrater') && state.events.log.any((e) => e.kind == EventKind.meteor);

  // ---- the sword -------------------------------------------------------------

  /// What is added to the value of attacking [e]: much when it carries an
  /// enemy's magic sword (its fall leaves the sword lying, and the attack of
  /// everything round it is doubled while it lives).
  static double targetBonus(GameState state, String player, Unit e) {
    if (state.events.sites.isEmpty || e.type != UnitType.commander || !on(state, player, 'evSword')) return 0;
    for (final site in state.events.sites) {
      if (site.kind == EventKind.sword && site.carrier == e.id && site.player != player && state.turn <= site.until) return 8;
    }
    return 0;
  }

  // ---- war -------------------------------------------------------------------

  /// How many rounds after an event an enemy counts as weakened.
  static const int window = 4;

  /// Units of [player] events have hurt in the last [window] rounds.
  static int hurtRecently(GameState state, String player) {
    var n = 0;
    final log = state.events.log;
    for (var i = log.length - 1; i >= 0; i--) {
      final e = log[i];
      if (e.round < state.turn - window) break;
      if (e.player != player) continue;
      if ((e.kind == EventKind.plague && e.phase == 'started') ||
          (e.kind == EventKind.flood && e.phase == 'hit') ||
          (e.kind == EventKind.meteor && e.phase == 'struck')) {
        n += e.amount;
      }
    }
    return n;
  }

  /// What is added to the aggressiveness: an enemy (at war) that events have
  /// hurt clearly more than [player].
  static double aggression(GameState state, String player, Iterable<String> enemies) {
    if (!on(state, player, 'evWar') || state.events.log.isEmpty) return 0;
    final mine = hurtRecently(state, player);
    for (final o in enemies) {
      final theirs = hurtRecently(state, o);
      if (theirs >= 3 && theirs >= 2 * mine + 2) return 0.2;
    }
    return 0;
  }
}

/// The moves of [EventResponse] that need units: in a plague the wounded go
/// home to heal, and a fighter walks to a ruin that has been seen. Runs
/// before the army, which then leaves them alone.
class EventResponseModule {
  final AgentSession s;
  final AiMemory mem;

  EventResponseModule(this.s, this.mem);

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
    if (!EventResponse.on(state, me, 'evDam')) return;
    final site = EventResponse.damSite(state, me);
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
    final steps = route.length < MovementRules.reachBudget(s.state, builder) ? route.length : MovementRules.reachBudget(s.state, builder);
    s.move(builder.id, route[steps - 1]);
    final moved = GameState.unitById(s.state.units, builder.id);
    if (moved != null && moved.position.manhattanDistance(site) == 1 && moved.actionsLeft > 0) {
      s.issue(BuildOnWater(me, moved.id, BuildingType.dam, site));
    }
  }

  /// An architect to build the dam with (the trainer asks).
  static bool wantsArchitect(GameState state, String player) =>
      EventResponse.damSite(state, player) != null &&
      !state.units.any((u) => u.ownerID == player && u.type == UnitType.architect);

  /// How far a ruin may be (in tiles) for a fighter to go there.
  static const int findReach = 30;

  void _find() {
    final real = s.real;
    if (!EventResponse.on(real, me, 'evFind')) return;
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
    var seeker = mem.ruinSeeker == null ? null : GameState.unitById(s.state.units, mem.ruinSeeker!);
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
    final steps = route.length < MovementRules.reachBudget(s.state, seeker) ? route.length : MovementRules.reachBudget(s.state, seeker);
    s.move(seeker.id, route[steps - 1]);
  }

  void _plague() {
    final state = s.state;
    // From the warning on (three rounds ahead), so they heal before it breaks out.
    if (!EventResponse.on(state, me, 'evPlague') ||
        !(EventResponse.running(state, me, EventKind.plague) || EventResponse.coming(state, me, EventKind.plague) != null)) {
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
      final u = GameState.unitById(s.state.units, id);
      if (u == null) continue;
      final to = _home(u, cities, housed);
      if (to == null) continue;
      mem.drafted.add(u.id);
      final route = PathFinder.path(s.state, u, to);
      if (route == null || route.isEmpty) continue;
      final steps = route.length < MovementRules.reachBudget(s.state, u) ? route.length : MovementRules.reachBudget(s.state, u);
      s.move(u.id, route[steps - 1]);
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
