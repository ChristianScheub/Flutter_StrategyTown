import 'dart:math';

import 'package:game_world/game_world.dart' show WorldKind;

import '../models/buildings/building.dart';
import '../models/buildings/city_center.dart';
import '../models/buildings/farm.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/map/tile_map.dart';
import '../models/resource/resource.dart';
import '../models/same_sort.dart';
import '../models/units/unit.dart';
import 'city_area.dart';
import 'diplomacy_rules.dart';
import 'event_rules.dart';
import 'nearest_tile.dart';
import 'path_finder.dart';
import 'territory_rules.dart';

/// What a flood (or a drought) knows about one player: the land that will lie
/// under water, ring by ring, and the water it comes from.
class FloodPlan {
  /// The water tiles the flood starts from (river tiles; or the coast of a
  /// sea or a lake: a storm surge).
  final List<Position> sources;

  /// The land that floods, with its ring (1 is next to the water), worked out
  /// for [peak] rings.
  final List<(Position, int)> tiles;

  /// How many rings the flood reaches at its highest.
  final int peak;

  /// The flood comes from the sea or a lake, not a river (at most 2 rings).
  final bool surge;

  const FloodPlan(this.sources, this.tiles, this.peak, this.surge);

  static const FloodPlan none = FloodPlan([], [], 0, false);

  bool get isEmpty => tiles.isEmpty;
}

/// The tiles of the map that events change for a while: the flood (land that
/// turns to water ring by ring and falls back), the receding water of a
/// drought (water that turns to land and comes back), the mud after a flood;
/// and the sky: meteorites that leave craters with iron. The original of a
/// changed tile is kept in [GameEvents.terrain]; it is put back by changing
/// the tile that lies there then, so what happened meanwhile is not lost.
class TerrainEvents {
  TerrainEvents._();

  // ---- tuning ----------------------------------------------------------------

  /// How far from the capital the water is looked for (a player with no river
  /// and no coast so near is spared the flood).
  static const int scanRadius = 40;

  /// The most land one player's flood puts under water.
  static const int floodCap = 400;

  /// Rings of a river flood (2 or 3, by the dice); of a storm surge (2).
  static const int surgePeak = 2;

  /// Land within this many tiles (|dx| + |dy|) of a dam is not flooded.
  static const int damReach = 3;

  /// How many stretches of river flood at once, how far one stretch reaches
  /// along the river, and the least distance between two stretches.
  static const int sections = 3;
  static const int sectionReach = 9;
  static const int sectionSpacing = 14;

  /// What a flood or the water coming back does to units it moves, and to
  /// buildings it covers (share of the maximum health, in percent).
  static const int unitLoss = 50;
  static const int buildingLoss = 50;

  /// Fertile mud: farms on it yield this much more, for this many rounds.
  static const double mudFactor = 1.2;
  static const int mudRounds = 10;

  /// How many rounds the water of a drought stays away, and the most tiles.
  static const int dryRounds = 5;
  static const int dryCap = 400;

  /// Meteorites: strikes, reach (rings of radius 1), rounds of warning, the
  /// loss of units and buildings, the least distance between two strikes and
  /// from a capital, and the iron in a crater.
  static const int strikes = 4;
  static const int strikeRadius = 1;
  static const int strikeWarning = 2;
  static const int strikeUnitLoss = 60;
  static const int strikeBuildingLoss = 50;
  static const int strikeSpacing = 6;
  static const int strikeFromCapital = 3;
  static const int craterIron = 500;

  // ---- keys and the index ----------------------------------------------------

  static int key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  static final Expando<_Index> _indexed = Expando();

  static _Index _index(GameState state) {
    final list = state.events.terrain;
    if (list.isEmpty) return _Index.empty;
    return _indexed[list] ??= _Index(list);
  }

  /// Whether the tile at [p] is under the water of a flood now.
  static bool isFlooded(GameState state, Position p) =>
      state.events.terrain.isNotEmpty && _index(state).flooded.contains(key(p.x, p.y));

  /// Whether the tile at [p] fell dry in a drought and has not been covered again.
  static bool isDried(GameState state, Position p) =>
      state.events.terrain.isNotEmpty && _index(state).dried.contains(key(p.x, p.y));

  /// Whether the tile at [p] is changed by an event now (a flood or a drought).
  static bool isChanged(GameState state, Position p) => isFlooded(state, p) || isDried(state, p);

  /// Whether [p] is covered with fertile mud in the round [state] is in.
  static bool hasMud(GameState state, Position p) {
    if (state.events.terrain.isEmpty) return false;
    final until = _index(state).mud[key(p.x, p.y)];
    return until != null && state.turn <= until;
  }

  /// The tile at ([x], [y]) as it is when no event has changed it: what a city
  /// counts its building sites on, so that a flood does not move its land.
  static Tile baseTile(GameState state, int x, int y) {
    final tile = state.map.getTileAt(x, y);
    if (state.events.terrain.isEmpty) return tile;
    final c = _index(state).under[key(x, y)];
    if (c == null) return tile;
    final res = c.resource >= 0 ? ResourceType.values[c.resource] : null;
    return Tile(
        position: tile.position,
        type: TileType.values[c.type],
        resourceType: res,
        resourceAmount: res == null ? 0 : c.amount,
        hasBuilding: tile.hasBuilding);
  }

  /// Whether [p] is somewhere a unit should not be in this round: land the
  /// flood stands on or covers next round, or the ring of a meteorite (what
  /// the computer players keep out of).
  static bool hazardAt(GameState state, Position p) {
    if (state.events.effects.isEmpty) return false;
    if (inStrikeRing(state, p)) return true;
    if (state.events.terrain.isEmpty) return false;
    final index = _index(state);
    if (index.threatTurn != state.turn) {
      index.threat.clear();
      final effects = {for (final e in state.events.effects) e.id: e};
      for (final c in state.events.terrain) {
        if (c.kind != TerrainKind.flood) continue;
        final e = effects[c.effect];
        if (e == null || !e.runsIn(state.turn)) continue;
        // The rings that are under water, and the one that comes next.
        if (c.ring <= floodLevel(e, state.turn + 1) || c.on) index.threat.add(key(c.x, c.y));
      }
      index.threatTurn = state.turn;
    }
    return index.threat.contains(key(p.x, p.y));
  }

  /// Whether a boat at [p] lies on land (the water fell away under it).
  static bool stranded(GameState state, Unit unit) {
    if (!unit.isNaval || state.events.terrain.isEmpty) return false;
    return _index(state).dried.contains(key(unit.position.x, unit.position.y));
  }

  // ---- dams ------------------------------------------------------------------

  static List<Position> damsOf(GameState state) =>
      [for (final b in state.buildings) if (b.type == BuildingType.dam) b.position];

  /// Whether the dam at one of [dams] keeps the water from [p].
  static bool protectedBy(List<Position> dams, Position p) {
    for (final d in dams) {
      if (d.manhattanDistance(p) <= damReach) return true;
    }
    return false;
  }

  static bool protectedByDam(GameState state, Position p) => protectedBy(damsOf(state), p);

  // ---- finding the water -----------------------------------------------------

  static final Map<String, ({List<Position> rivers, List<Position> coast})> _scans = {};

  /// The river tiles and the coast of seas and lakes round ([home]), worked
  /// out from a map made from the seed alone (and the fixed map of a scenario,
  /// if the game has one), so it never depends on what has happened to the real
  /// one, and the same on every run.
  static ({List<Position> rivers, List<Position> coast}) scan(GameState state, Position home) {
    final k = '${state.map.seed}|${state.map.mapId}|${home.x},${home.y}';
    final known = _scans[k];
    if (known != null) return known;
    final fresh = state.map.pristine();
    final rivers = <Position>[];
    final coast = <Position>[];
    bool water(int x, int y) => fresh.getTileAt(x, y).type == TileType.water;
    for (var dy = -scanRadius; dy <= scanRadius; dy++) {
      final span = scanRadius - dy.abs();
      for (var dx = -span; dx <= span; dx++) {
        final x = home.x + dx, y = home.y + dy;
        if (!water(x, y)) continue;
        if (water(x + 1, y) && water(x - 1, y) && water(x, y + 1) && water(x, y - 1)) continue; // no shore
        final p = Position(x: x, y: y);
        final kind = fresh.waterKindAt(x, y);
        if (kind == WorldKind.river) {
          rivers.add(p);
        } else if (fresh.isOpenWater(x, y)) {
          coast.add(p);
        }
      }
    }
    int order(Position a, Position b) => a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
    rivers.sortSame(order);
    coast.sortSame(order);
    if (_scans.length > 48) _scans.remove(_scans.keys.first);
    return _scans[k] = (rivers: rivers, coast: coast);
  }

  static bool _floodable(Tile t) => t.type == TileType.grass || t.type == TileType.forest;

  static final Map<String, FloodPlan> _plans = {};

  /// What a flood that starts in [round] does to [player]: [FloodPlan.none]
  /// when there is no river and no coast within [scanRadius] of the capital.
  static FloodPlan planFor(GameState state, String player, int round) {
    final home = EventRules.homeCity(state, player);
    if (home == null) return FloodPlan.none;
    final dams = damsOf(state);
    final cities = [for (final b in state.buildings) if (b is CityCenter) b.position];
    final k = '${state.map.seed}|${state.map.mapId}|$player|$round|${home.position.x},${home.position.y}|'
        '${[for (final d in dams) '${d.x},${d.y}'].join(';')}|'
        '${[for (final c in cities) '${c.x},${c.y}'].join(';')}|${state.events.terrain.length}';
    final known = _plans[k];
    if (known != null) return known;
    final plan = _plan(state, player, round, home.position, dams, cities);
    if (_plans.length > 64) _plans.remove(_plans.keys.first);
    return _plans[k] = plan;
  }

  static FloodPlan _plan(GameState state, String player, int round, Position home, List<Position> dams, List<Position> cities) {
    final found = scan(state, home);
    final index = state.playerManager.playerIds.indexOf(player);
    final rng = Random(EventRules.hash(state, [401, round, index]));
    var surge = false;
    var pool = found.rivers;
    if (pool.isEmpty) {
      pool = found.coast;
      surge = true;
    }
    // Only water that is still water, with land at its edge to climb.
    final live = <Position>[
      for (final p in pool)
        if (state.map.getTile(p).type == TileType.water && _hasShore(state, p)) p,
    ];
    if (live.isEmpty) return FloodPlan.none;
    final centres = <Position>[];
    for (var attempt = 0; attempt < 40 && centres.length < (surge ? 2 : sections); attempt++) {
      final c = live[rng.nextInt(live.length)];
      if (centres.any((o) => o.manhattanDistance(c) < sectionSpacing)) continue;
      centres.add(c);
    }
    final sources = [
      for (final p in live)
        if (centres.any((c) => c.manhattanDistance(p) <= sectionReach)) p,
    ];
    final peak = surge ? surgePeak : 2 + rng.nextInt(2);
    final tiles = _rings(state, sources, peak, dams, cities, const {});
    if (tiles.isEmpty) return FloodPlan.none;
    return FloodPlan(sources, tiles, peak, surge);
  }

  static bool _hasShore(GameState state, Position p) {
    for (final (dx, dy) in _four) {
      if (_floodable(state.map.getTileAt(p.x + dx, p.y + dy))) return true;
    }
    return false;
  }

  static const _four = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// The land within [peak] steps of [sources], by ring; the water does not
  /// climb mountains or city centres, nor land near a dam, nor through it.
  static List<(Position, int)> _rings(GameState state, List<Position> sources, int peak, List<Position> dams,
      List<Position> cities, Set<int> taken) {
    final seen = <int>{for (final s in sources) key(s.x, s.y)};
    final cityKeys = {for (final c in cities) key(c.x, c.y)};
    var frontier = List<Position>.of(sources);
    final out = <(Position, int)>[];
    for (var ring = 1; ring <= peak; ring++) {
      final next = <Position>[];
      for (final f in frontier) {
        for (final (dx, dy) in _four) {
          final x = f.x + dx, y = f.y + dy;
          final k = key(x, y);
          if (!seen.add(k)) continue;
          final t = state.map.getTileAt(x, y);
          if (!_floodable(t) || cityKeys.contains(k) || taken.contains(k)) continue;
          final p = Position(x: x, y: y);
          if (protectedBy(dams, p)) continue;
          out.add((p, ring));
          next.add(p);
        }
      }
      frontier = next;
    }
    out.sortSame((a, b) {
      if (a.$2 != b.$2) return a.$2.compareTo(b.$2);
      return a.$1.y != b.$1.y ? a.$1.y.compareTo(b.$1.y) : a.$1.x.compareTo(b.$1.x);
    });
    return out.length > floodCap ? out.sublist(0, floodCap) : out;
  }

  /// How a flood that starts at [start] and reaches [peak] rings stands in
  /// [round]: 0 before and after, [peak] at its highest.
  static int floodLevel(ActiveEffect e, int round) {
    if (round < e.start) return 0;
    final r = round - e.start;
    final peak = e.value;
    if (r < peak) return r + 1;
    final level = 2 * peak - 1 - r;
    return level < 0 ? 0 : level;
  }

  /// The last round of a flood of [peak] rings that starts in [start].
  static int floodEnd(int start, int peak) => start + 2 * peak - 1;

  // ---- what a flood would do (the report) ------------------------------------

  /// What a flood (a [FloodPlan]) would put under water of [player]'s.
  static FloodImpact impactOf(GameState state, String player, FloodPlan plan) {
    final keys = {for (final t in plan.tiles) key(t.$1.x, t.$1.y)};
    var farms = 0, buildings = 0, units = 0;
    Position? firstUnit, firstBuilding;
    for (final b in state.buildings) {
      if (!keys.contains(key(b.position.x, b.position.y))) continue;
      if (b.ownerID == player) {
        buildings++;
        firstBuilding ??= b.position;
        if (b is Farm) farms++;
      }
    }
    for (final u in state.units) {
      if (u.ownerID != player || u.isNaval || u.isAir || state.isEmbarked(u.id)) continue;
      if (keys.contains(key(u.position.x, u.position.y))) {
        units++;
        firstUnit ??= u.position;
      }
    }
    return FloodImpact(plan.tiles.length, farms, buildings, units, firstUnit, firstBuilding);
  }

  // ---- changing the map ------------------------------------------------------

  static Tile _flooded(Tile t) => Tile(position: t.position, type: TileType.water, hasBuilding: t.hasBuilding, isSelected: t.isSelected);

  /// Seabed: land that cannot be built on (a tile with a building cannot be).
  static Tile _dried(Tile t) => Tile(position: t.position, type: TileType.grass, hasBuilding: true, isSelected: t.isSelected);

  static Tile _restored(Tile now, TerrainChange c, {required bool building}) {
    final keep = now.resourceType != null;
    final res = keep ? now.resourceType : (c.resource >= 0 ? ResourceType.values[c.resource] : null);
    return Tile(
        position: now.position,
        type: TileType.values[c.type],
        resourceType: res,
        resourceAmount: res == null ? 0 : (keep ? now.resourceAmount : c.amount),
        hasBuilding: building,
        isSelected: now.isSelected);
  }

  static GameState _withMap(GameState s, TileMap map) {
    // The routes the computer players remember for a turn are about the old map.
    PathFinder.clearMemo();
    return s.copyWith(map: map);
  }

  // ---- the flood -------------------------------------------------------------

  /// Starts the flood of [player] now: its effect, and the tiles it will
  /// cover (none is changed yet; [advance] raises the water).
  static GameState startFlood(GameState state, String player, List<EventLogEntry> log) {
    if (!EventRules.remediesOpen(state, player)) return state;
    // A drought and a flood do not meet in one region.
    if (state.events.effects.any((e) => e.kind == EventKind.drought && e.player == player && e.runsIn(state.turn))) {
      return state;
    }
    final plan = planFor(state, player, state.turn);
    if (plan.isEmpty) return state;
    final home = EventRules.homeCity(state, player)!;
    // Land that another player's flood of this round covers stays with it.
    final taken = {for (final t in state.events.terrain) if (t.kind == TerrainKind.flood) key(t.x, t.y)};
    final area = CityArea.of(state);
    final farms = {for (final b in state.buildings) if (b is Farm) key(b.position.x, b.position.y)};
    final id = EventRules.choiceKey(EventKind.flood, state.turn, player);
    final changes = <TerrainChange>[];
    for (final (p, ring) in plan.tiles) {
      if (taken.contains(key(p.x, p.y))) continue;
      final t = state.map.getTile(p);
      // Where a farm stands (an old save may have one on plain grass) or may
      // be built.
      final farmland = (farms.contains(key(p.x, p.y)) || t.canBuildFarm()) &&
          area.cityAt(p) == null;
      changes.add(TerrainChange(
          x: p.x,
          y: p.y,
          kind: TerrainKind.flood,
          effect: id,
          ring: ring,
          type: t.type.index,
          resource: t.resourceType?.index ?? -1,
          amount: t.resourceAmount,
          farmland: farmland));
    }
    if (changes.isEmpty) return state;
    final effect = ActiveEffect(
        id: id,
        kind: EventKind.flood,
        player: player,
        start: state.turn,
        end: floodEnd(state.turn, plan.peak),
        x: home.position.x,
        y: home.position.y,
        radius: scanRadius,
        value: plan.peak,
        mild: plan.surge);
    log.add(EventLogEntry(
        round: state.turn,
        kind: EventKind.flood,
        player: player,
        phase: 'started',
        detail: plan.surge ? 'surge' : '',
        amount: changes.length));
    return state.copyWith(
        events: state.events.copyWith(effects: [...state.events.effects, effect], terrain: [...state.events.terrain, ...changes]));
  }

  /// Raises or lowers the water of every flood that runs, to the level of this
  /// round; puts back what was flooded and is no longer; ends the mud that is
  /// over; puts back anything that belongs to an effect that is gone.
  static GameState advance(GameState state, List<EventLogEntry> log) {
    if (state.events.terrain.isEmpty) return state;
    var s = state;
    final turn = s.turn;
    final effects = {for (final e in s.events.effects) e.id: e};
    final dams = damsOf(s);

    final tiles = <Tile>[];
    final changed = <int>{}; // tiles that turned to water now
    final next = <TerrainChange>[];
    final hitKeys = <int>{};
    for (final c in s.events.terrain) {
      switch (c.kind) {
        case TerrainKind.mud:
          if (turn <= c.until) next.add(c);
        case TerrainKind.flood:
          final e = effects[c.effect];
          final want = e != null && c.ring <= floodLevel(e, turn);
          final now = s.map.getTileAt(c.x, c.y);
          final p = Position(x: c.x, y: c.y);
          if (want && !c.on) {
            // A ruin must stay reachable even when it appeared after the flood forecast.
            if (!_floodable(now) || protectedBy(dams, p) || s.events.sites.any((site) => site.x == c.x && site.y == c.y)) {
              next.add(c); // a dam (built since) or something else holds it back
              continue;
            }
            tiles.add(_flooded(now));
            changed.add(key(c.x, c.y));
            hitKeys.add(key(c.x, c.y));
            next.add(c.copyWith(on: true));
          } else if (!want && c.on) {
            if (now.type == TileType.water) tiles.add(_restored(now, c, building: now.hasBuilding));
            if (c.farmland) {
              next.add(c.copyWith(kind: TerrainKind.mud, on: false, until: turn + mudRounds));
            }
          } else if (e != null) {
            next.add(c);
          }
        case TerrainKind.dry:
          final e = effects[c.effect];
          if (e != null && turn < c.until) {
            next.add(c);
            continue;
          }
          final now = s.map.getTileAt(c.x, c.y);
          if (c.on && now.type != TileType.water) {
            tiles.add(_restored(now, c, building: false));
            changed.add(key(c.x, c.y));
          }
      }
    }
    if (tiles.isEmpty && next.length == s.events.terrain.length && !_differs(next, s.events.terrain)) return s;
    if (tiles.isNotEmpty) s = _withMap(s, s.map.withTiles(tiles));
    s = s.copyWith(events: s.events.copyWith(terrain: next));

    // What stands in the new water: units are moved, buildings hurt.
    final moved = <String, int>{};
    final hurt = <String, int>{};
    if (changed.isNotEmpty) {
      final r = _displace(s, changed);
      s = r.$1;
      moved.addAll(r.$2);
    }
    if (hitKeys.isNotEmpty) {
      final r = _hurtBuildings(s, hitKeys, buildingLoss);
      s = r.$1;
      hurt.addAll(r.$2);
    }
    for (final owner in {...moved.keys, ...hurt.keys}) {
      log.add(EventLogEntry(
          round: turn,
          kind: EventKind.flood,
          player: owner,
          phase: 'hit',
          detail: 'moved:${moved[owner] ?? 0}',
          amount: hurt[owner] ?? 0));
    }
    return s;
  }

  static bool _differs(List<TerrainChange> a, List<TerrainChange> b) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return true;
    }
    return false;
  }

  // ---- the receding water of a drought ---------------------------------------

  /// The water along the shores within [EventRules.regionRadius] of the
  /// capital falls dry (one ring) for [dryRounds] rounds.
  static GameState startDry(GameState state, String player, ActiveEffect drought, List<EventLogEntry> log) {
    final dams = <int>{for (final b in state.buildings) key(b.position.x, b.position.y)};
    final home = Position(x: drought.x, y: drought.y);
    final r = EventRules.regionRadius;
    bool land(int x, int y) => state.map.getTileAt(x, y).type != TileType.water;
    final taken = {for (final t in state.events.terrain) key(t.x, t.y)};
    final found = <(Position, int)>[];
    for (var dy = -r; dy <= r; dy++) {
      final span = r - dy.abs();
      for (var dx = -span; dx <= span; dx++) {
        final x = home.x + dx, y = home.y + dy;
        final t = state.map.getTileAt(x, y);
        if (t.type != TileType.water || t.hasBuilding) continue;
        final k = key(x, y);
        if (dams.contains(k) || taken.contains(k)) continue;
        if (!(land(x + 1, y) || land(x - 1, y) || land(x, y + 1) || land(x, y - 1))) continue;
        found.add((Position(x: x, y: y), dx.abs() + dy.abs()));
      }
    }
    if (found.isEmpty) return state;
    found.sortSame((a, b) {
      if (a.$2 != b.$2) return a.$2.compareTo(b.$2);
      return a.$1.y != b.$1.y ? a.$1.y.compareTo(b.$1.y) : a.$1.x.compareTo(b.$1.x);
    });
    final use = found.length > dryCap ? found.sublist(0, dryCap) : found;
    final tiles = <Tile>[];
    final changes = <TerrainChange>[];
    for (final (p, _) in use) {
      final t = state.map.getTile(p);
      tiles.add(_dried(t));
      changes.add(TerrainChange(
          x: p.x,
          y: p.y,
          kind: TerrainKind.dry,
          effect: drought.id,
          type: t.type.index,
          resource: t.resourceType?.index ?? -1,
          amount: t.resourceAmount,
          on: true,
          until: drought.start + dryRounds));
    }
    var s = _withMap(state, state.map.withTiles(tiles));
    s = s.copyWith(events: s.events.copyWith(terrain: [...s.events.terrain, ...changes]));
    final stranded = [for (final u in s.units) if (u.isNaval && changes.any((c) => c.x == u.position.x && c.y == u.position.y)) u].length;
    log.add(EventLogEntry(
        round: state.turn, kind: EventKind.drought, player: player, phase: 'receded', amount: changes.length, detail: 'stranded:$stranded'));
    return s;
  }

  // ---- units and buildings in the way ----------------------------------------

  /// Moves the land units on the tiles [keys] (now water) to the nearest dry
  /// tile; they lose [unitLoss] percent of their health (one health stays).
  static (GameState, Map<String, int>) _displace(GameState state, Set<int> keys) {
    final moved = <String, int>{};
    final units = List<Unit>.of(state.units);
    final occupied = <int, List<String>>{};
    for (final u in units) {
      (occupied[key(u.position.x, u.position.y)] ??= []).add(u.ownerID);
    }
    final built = {for (final b in state.buildings) key(b.position.x, b.position.y)};
    final closedFor = <String, ClosedLand>{};
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (u.isNaval || u.isAir || state.isEmbarked(u.id)) continue;
      final k = key(u.position.x, u.position.y);
      if (!keys.contains(k)) continue;
      final to = _nearestDry(state, u, keys, occupied, built, closedFor[u.ownerID] ??= TerritoryRules.closedLand(state, u.ownerID));
      final hurt = EventRules.withHealth(u, max(1, u.currentHealth - (u.maxHealth * unitLoss / 100).round()));
      units[i] = to == null ? hurt : hurt.copyWith(position: to);
      if (to != null) {
        occupied[k]?.remove(u.ownerID);
        (occupied[key(to.x, to.y)] ??= []).add(u.ownerID);
      }
      moved[u.ownerID] = (moved[u.ownerID] ?? 0) + 1;
    }
    if (moved.isEmpty) return (state, moved);
    return (state.copyWith(units: units), moved);
  }

  /// The nearest tile [u] can stand on that is not one of [keys] and not closed land: empty and without a building if there is
  /// one, else with units of friends only.
  static Position? _nearestDry(
      GameState state, Unit u, Set<int> keys, Map<int, List<String>> occupied, Set<int> built, ClosedLand closed) {
    for (var pass = 0; pass < 2; pass++) {
      final found = NearestTile.find(u.position, (x, y) {
        final k = key(x, y);
        if (keys.contains(k) || built.contains(k) || closed.closedAt(x, y)) return false;
        if (!state.map.getTileAt(x, y).isWalkable) return false;
        final here = occupied[k];
        if (pass == 0) return here == null || here.isEmpty;
        return here == null || !here.any((o) => o != u.ownerID && DiplomacyRules.atWar(state, u.ownerID, o));
      });
      if (found != null) return found;
    }
    return null;
  }

  static (GameState, Map<String, int>) _hurtBuildings(GameState state, Set<int> keys, int loss) {
    final n = <String, int>{};
    final out = <Building>[];
    for (final b in state.buildings) {
      if (keys.contains(key(b.position.x, b.position.y)) && b.type != BuildingType.cityCenter) {
        final health = max(1, b.currentHealth - (b.maxHealth * loss / 100).round());
        if (health < b.currentHealth) {
          out.add(b.copyWith(currentHealth: health));
          n[b.ownerID] = (n[b.ownerID] ?? 0) + 1;
          continue;
        }
      }
      out.add(b);
    }
    return n.isEmpty ? (state, n) : (state.copyWith(buildings: out), n);
  }

  // ---- meteorites ------------------------------------------------------------

  /// The sky's raster: every few rounds a chance for a strike. Pure in the
  /// world seed and the round.
  static int _skySpacing(EventFrequency f) => switch (f) {
        EventFrequency.off => 0,
        EventFrequency.rare => 20,
        EventFrequency.normal => 10,
        EventFrequency.wild => 4,
      };

  /// The first round meteorites may strike.
  static const int skyFirstRound = 20;

  /// Whether the dice put a strike in [round] (it needs the events and the
  /// sky switched on).
  static bool strikeAt(GameState state, int round) {
    if (!state.eventFrequency.isOn) return false;
    final sp = _skySpacing(state.skyFrequency);
    if (sp == 0 || round < skyFirstRound) return false;
    final offset = EventRules.hash(state, const [19]) % sp;
    if ((round - offset) % sp != 0) return false;
    final k = (round - offset) ~/ sp;
    return Random(EventRules.hash(state, [502, k])).nextInt(100) < 50;
  }

  /// The strikes of the shower that lands in [round]: where, and on whose
  /// behalf (the player whose land it is near). Worked out from the world as
  /// it is now; empty when no player may be hit yet.
  static List<ActiveEffect> strikesFor(GameState state, int round) {
    final players = <String>[
      for (final id in state.playerManager.playerIds)
        if (!state.isEliminated(id) && EventRules.homeCity(state, id) != null && EventRules.remediesOpenAt(state, id, round)) id,
    ];
    if (players.isEmpty) return const [];
    final rng = Random(EventRules.hash(state, [503, round]));
    final turnOrder = rng.nextInt(players.length);
    final capitals = <Position>[
      for (final id in state.playerManager.playerIds)
        if (EventRules.homeCity(state, id) != null) EventRules.homeCity(state, id)!.position,
    ];
    final cityPositions = [for (final b in state.buildings) if (b is CityCenter) b.position];
    final out = <ActiveEffect>[];
    final centres = <Position>[];
    var citiesHit = 0;
    final built = {for (final b in state.buildings) key(b.position.x, b.position.y)};
    for (var i = 0; i < strikes; i++) {
      // The player the strike is for; where its land is all sea, the next one's.
      for (var k = 0; k < players.length; k++) {
        final player = players[(turnOrder + i + k) % players.length];
        final home = EventRules.homeCity(state, player)!.position;
        var placed = false;
        for (var attempt = 0; attempt < 80 && !placed; attempt++) {
          final dist = 5 + rng.nextInt(14);
          final dx = rng.nextInt(2 * dist + 1) - dist;
          final dy = (rng.nextBool() ? 1 : -1) * (dist - dx.abs());
          final p = Position(x: home.x + dx, y: home.y + dy);
          final t = state.map.getTile(p);
          if (t.type == TileType.water || built.contains(key(p.x, p.y)) || isChanged(state, p)) continue;
          if (capitals.any((c) => c.manhattanDistance(p) < strikeFromCapital)) continue;
          if (centres.any((c) => c.manhattanDistance(p) < strikeSpacing)) continue;
          var hitCities = 0;
          for (final c in cityPositions) {
            if (c.manhattanDistance(p) <= strikeRadius) hitCities++;
          }
          if (hitCities > 1 || citiesHit + hitCities > 1) continue;
          citiesHit += hitCities;
          centres.add(p);
          out.add(ActiveEffect(
              id: '${EventRules.choiceKey(EventKind.meteor, round, player)}#$i',
              kind: EventKind.meteor,
              player: player,
              start: round,
              end: round,
              x: p.x,
              y: p.y,
              radius: strikeRadius,
              value: i));
          placed = true;
        }
        if (placed) break;
      }
    }
    return out;
  }

  /// The strikes of the shower ahead in the rounds before it lands.
  static GameState announceStrikes(GameState state) {
    final round = state.turn + strikeWarning;
    if (!strikeAt(state, round)) return state;
    final found = strikesFor(state, round);
    if (found.isEmpty) return state;
    return state.copyWith(events: state.events.copyWith(effects: [...state.events.effects, ...found]));
  }

  /// The strikes that are announced and have not landed yet.
  static List<ActiveEffect> coming(GameState state) => [
        for (final e in state.events.effects)
          if (e.kind == EventKind.meteor && e.start > state.turn) e,
      ];

  /// Tiles of the rings of the strikes that are announced, with the rounds left.
  static List<(Position, int)> ringTiles(GameState state) {
    final out = <(Position, int)>[];
    for (final e in state.events.effects) {
      if (e.kind != EventKind.meteor || e.start <= state.turn) continue;
      for (var dx = -e.radius; dx <= e.radius; dx++) {
        for (var dy = -(e.radius - dx.abs()); dy <= e.radius - dx.abs(); dy++) {
          out.add((Position(x: e.x + dx, y: e.y + dy), e.start - state.turn));
        }
      }
    }
    return out;
  }

  /// Whether [p] lies in the ring of a strike that has been announced and has
  /// not landed (a place to move out of).
  static bool inStrikeRing(GameState state, Position p) {
    if (state.events.effects.isEmpty) return false;
    for (final e in state.events.effects) {
      if (e.kind == EventKind.meteor && e.start > state.turn && p.manhattanDistance(Position(x: e.x, y: e.y)) <= e.radius) {
        return true;
      }
    }
    return false;
  }

  /// The strikes of this round land: units in the rings lose
  /// [strikeUnitLoss] percent of their health, buildings [strikeBuildingLoss]
  /// percent (one health stays), and the middle tile becomes a crater.
  static GameState strike(GameState state, List<EventLogEntry> log) {
    final now = [for (final e in state.events.effects) if (e.kind == EventKind.meteor && e.start == state.turn) e];
    if (now.isEmpty) return state;
    var s = state;
    for (final e in now) {
      final centre = Position(x: e.x, y: e.y);
      var hurt = 0;
      final units = <Unit>[];
      for (final u in s.units) {
        if (!u.isAir && !s.isEmbarked(u.id) && u.position.manhattanDistance(centre) <= e.radius) {
          final health = max(1, u.currentHealth - (u.maxHealth * strikeUnitLoss / 100).round());
          if (health < u.currentHealth) {
            units.add(EventRules.withHealth(u, health));
            hurt++;
            continue;
          }
        }
        units.add(u);
      }
      var damaged = 0;
      final buildings = <Building>[];
      for (final b in s.buildings) {
        if (b.position.manhattanDistance(centre) <= e.radius) {
          final health = max(1, b.currentHealth - (b.maxHealth * strikeBuildingLoss / 100).round());
          if (health < b.currentHealth) {
            buildings.add(b.copyWith(currentHealth: health));
            damaged++;
            continue;
          }
        }
        buildings.add(b);
      }
      s = s.copyWith(units: units, buildings: buildings);
      // The crater: ground with iron to mine (a mountain with iron can be walked).
      final t = s.map.getTile(centre);
      if (t.type != TileType.water) {
        final amount = (t.resourceType == ResourceType.iron ? t.resourceAmount : 0) + craterIron;
        s = _withMap(
            s,
            s.map.withTile(Tile(
                position: centre,
                type: TileType.mountain,
                resourceType: ResourceType.iron,
                resourceAmount: amount,
                hasBuilding: t.hasBuilding,
                isSelected: t.isSelected)));
      }
      log.add(EventLogEntry(
          round: s.turn, kind: EventKind.meteor, player: e.player, phase: 'struck', detail: 'buildings:$damaged', amount: hurt));
    }
    return s;
  }

  // ---- fog -------------------------------------------------------------------

  static const int fogRounds = 3;

  /// The sight during the fog (half of [Vision.sight]).
  static const int fogSight = 6;

  static GameState startFog(GameState state, List<EventLogEntry> log) {
    if (!state.fogOfWar) return state;
    if (state.events.effects.any((e) => e.kind == EventKind.fog && e.runsIn(state.turn))) return state;
    final e = ActiveEffect(
        id: EventRules.choiceKey(EventKind.fog, state.turn, '*'),
        kind: EventKind.fog,
        player: '*',
        start: state.turn,
        end: state.turn + fogRounds - 1,
        x: 0,
        y: 0,
        radius: 0,
        value: fogSight);
    for (final id in state.playerManager.playerIds) {
      if (state.isEliminated(id)) continue;
      log.add(EventLogEntry(round: state.turn, kind: EventKind.fog, player: id, phase: 'started'));
    }
    return state.copyWith(events: state.events.copyWith(effects: [...state.events.effects, e]));
  }
}

/// What a flood would do to one player (numbers for the report).
class FloodImpact {
  final int tiles;
  final int farms;
  final int buildings;
  final int units;
  final Position? firstUnit;
  final Position? firstBuilding;
  const FloodImpact(this.tiles, this.farms, this.buildings, this.units, this.firstUnit, this.firstBuilding);
}

class _Index {
  static final _Index empty = _Index(const []);

  final Set<int> flooded = {};
  final Set<int> dried = {};
  final Map<int, int> mud = {};
  final Map<int, TerrainChange> under = {};
  final Set<int> threat = {};
  int threatTurn = -1;

  _Index(List<TerrainChange> list) {
    for (final c in list) {
      final k = TerrainEvents.key(c.x, c.y);
      switch (c.kind) {
        case TerrainKind.flood:
          if (c.on) {
            flooded.add(k);
            under[k] = c;
          }
        case TerrainKind.dry:
          if (c.on) {
            dried.add(k);
            under[k] = c;
          }
        case TerrainKind.mud:
          mud[k] = c.until;
      }
    }
  }
}
