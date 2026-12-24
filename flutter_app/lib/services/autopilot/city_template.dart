import 'package:game_core/game_core.dart';

import 'architect_sites.dart';
import 'architect_settings.dart';

/// The templates a city can be built after. No farms, mines or lumber camps
/// (the workers build those) and no walls.
enum CityTemplate {
  economy,
  research,
  frontier,
  harbour;

  static CityTemplate? byName(Object? name) {
    for (final t in values) {
      if (t.name == name) return t;
    }
    return null;
  }

  /// The build list, in order.
  List<TemplateEntry> get entries => switch (this) {
        CityTemplate.economy => const [
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.mill),
            TemplateEntry(BuildingType.sawmill),
            TemplateEntry(BuildingType.masonsLodge),
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.market),
            TemplateEntry(BuildingType.granary, minLevel: 5),
          ],
        CityTemplate.research => const [
            TemplateEntry(BuildingType.library),
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.university),
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.university, minLevel: 3),
            TemplateEntry(BuildingType.greatLibrary, minLevel: 5),
          ],
        CityTemplate.frontier => const [
            TemplateEntry(BuildingType.defensiveTower),
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.barracks),
            TemplateEntry(BuildingType.defensiveTower),
            TemplateEntry(BuildingType.flakTower),
            TemplateEntry(BuildingType.fortress),
            TemplateEntry(BuildingType.arena, minLevel: 5),
          ],
        CityTemplate.harbour => const [
            TemplateEntry(BuildingType.harbour),
            TemplateEntry(BuildingType.market),
            TemplateEntry(BuildingType.housing),
            TemplateEntry(BuildingType.defensiveTower),
            TemplateEntry(BuildingType.lighthouse, minLevel: 5),
          ],
      };
}

/// One line of a template; [minLevel]: the city level it needs (0: none).
class TemplateEntry {
  final BuildingType type;
  final int minLevel;
  const TemplateEntry(this.type, {this.minLevel = 0});
}

/// What happens to one line of a template in one city.
enum TemplateStatus {
  /// A building of this kind stands in the city already.
  stands,

  /// The player's own build plan has it.
  inPlan,

  /// The architects would build it now.
  next,

  /// Skipped for now, caught up later (see [TemplateLine.waits]).
  waits,
}

/// Why a line waits.
enum TemplateWait {
  research,
  cityLevel,

  /// The player has as many of it as allowed.
  limit,

  /// The landmark stands in another city.
  landmarkTaken,

  /// The city has no free landmark place.
  landmarkSlot,

  /// Only a city at open water can have it.
  noCoast,

  /// No free tile for it.
  noSite,
}

/// A bonus the chosen place gives.
enum TemplateBonus {
  /// University beside library and housing: research one round faster.
  researchRound,

  /// Barracks beside housing: training there 10 % cheaper.
  cheaperTraining,

  /// Workshop at the city edge with its farm, camp or mine close: +5 %.
  workshopEdge,

  /// Market beside housing or a harbour: more for every ten bought.
  tradeExtra,

  /// Housing beside housing: more people.
  neighbourPeople,
}

/// One line of a template with its place.
class TemplateLine {
  /// Its number in the list, from 1.
  final int number;
  final BuildingType type;
  final TemplateStatus status;

  /// Where it stands or would be built (null: no place).
  final Position? site;
  final TemplateWait? waits;

  /// The technology ([TemplateWait.research]) or city level
  /// ([TemplateWait.cityLevel]) it waits for.
  final String? tech;
  final int level;
  final List<TemplateBonus> bonuses;

  const TemplateLine(this.number, this.type, this.status,
      {this.site, this.waits, this.tech, this.level = 0, this.bonuses = const []});

  /// Whether the preview shows a building that is not there yet.
  bool get isNew => status != TemplateStatus.stands && site != null;

  /// It can never be built here (it is not caught up later either).
  bool get impossible =>
      waits == TemplateWait.limit || waits == TemplateWait.landmarkTaken || waits == TemplateWait.noCoast;
}

/// Where the buildings of a template go in one city. A pure function of the
/// state: the preview shows its result, and the autopilot can build from it.
class TemplatePlanner {
  TemplatePlanner._();

  /// How many partial layouts the search keeps at each line.
  static const int beamWidth = 80;

  /// The lines of [template] for [cityId] of [me]. [planned]: the build plan
  /// of this city (the player's lines stay and are not doubled); [taken]:
  /// tiles other plans already use.
  static List<TemplateLine> plan(GameState state, String me, String cityId, CityTemplate template,
      {List<BuildJob> planned = const [], Set<Position> taken = const {}}) {
    final area = CityArea.of(state);
    final city = area.cities.where((c) => c.id == cityId).firstOrNull;
    if (city == null || city.ownerID != me) return const [];

    final standing = [
      for (final b in state.buildings)
        if (b.ownerID == me &&
            b.type != BuildingType.cityCenter &&
            b.position.manhattanDistance(city.position) <= CityArea.claimRadiusFor(city.level) + 1 &&
            area.homeCityOf(me, b.position)?.id == cityId)
          b,
    ];
    final used = <Building>{};
    final jobs = [...planned];
    final mine = <BuildingType, int>{};
    for (final b in state.buildings) {
      if (b.ownerID == me) mine[b.type] = (mine[b.type] ?? 0) + 1;
    }

    final lines = <TemplateLine?>[];
    final open = <int>[]; // indexes of lines that need a place
    final fixed = <(BuildingType, Position)>[
      for (final b in state.buildings)
        if (b.ownerID == me) (b.type, b.position),
      for (final j in planned)
        if (j.site != null) (j.type, j.site!),
    ];
    final wanted = <BuildingType, int>{};
    var universities = standing.where((b) => b.type == BuildingType.university).length;
    var landmarks = standing.where((b) => landmarkTypes.contains(b.type)).length;

    for (final (i, e) in template.entries.indexed) {
      final number = i + 1;
      final b = standing.where((b) => b.type == e.type && !used.contains(b)).firstOrNull;
      if (b != null) {
        used.add(b);
        lines.add(TemplateLine(number, e.type, TemplateStatus.stands, site: b.position));
        continue;
      }
      final job = jobs.where((j) => j.type == e.type).firstOrNull;
      if (job != null) {
        jobs.remove(job);
        if (e.type == BuildingType.university) universities++;
        if (landmarkTypes.contains(e.type)) landmarks++;
        lines.add(TemplateLine(number, e.type, TemplateStatus.inPlan, site: job.site));
        continue;
      }
      final total = (mine[e.type] ?? 0) + (wanted[e.type] ?? 0);
      TemplateWait? wait;
      var level = 0;
      String? tech;
      final max = BuildRules.maxPerPlayer[e.type];
      if (max != null && total >= max) {
        wait = TemplateWait.limit;
      } else if (landmarkTypes.contains(e.type) && total > 0) {
        wait = TemplateWait.landmarkTaken;
      } else if (!ResearchRules.canBuild(state, me, e.type)) {
        wait = TemplateWait.research;
        tech = buildingRequiresTech[e.type];
      } else if (city.level < e.minLevel) {
        wait = TemplateWait.cityLevel;
        level = e.minLevel;
      } else if (e.type == BuildingType.university && universities >= CityArea.universitiesFor(city.level)) {
        wait = TemplateWait.cityLevel;
        level = 3;
      } else if (landmarkTypes.contains(e.type) && landmarks >= CityArea.landmarkSlotsFor(city.level)) {
        wait = TemplateWait.landmarkSlot;
      }
      // A line that can never be built here gets no place at all.
      final never = wait == TemplateWait.limit || wait == TemplateWait.landmarkTaken;
      if (!never) {
        wanted[e.type] = (wanted[e.type] ?? 0) + 1;
        if (e.type == BuildingType.university) universities++;
        if (landmarkTypes.contains(e.type)) landmarks++;
        open.add(lines.length);
      }
      lines.add(TemplateLine(number, e.type, wait == null ? TemplateStatus.next : TemplateStatus.waits,
          waits: wait, tech: tech, level: level));
    }

    final search = _Search(state, me, city, {...taken, for (final j in planned) if (j.site != null) j.site!}, fixed);
    final sites = search.run([for (final i in open) lines[i]!.type]);
    for (final (k, i) in open.indexed) {
      final line = lines[i]!;
      final site = sites[k];
      var waits = line.waits;
      var status = line.status;
      if (site == null) {
        final coast = line.type == BuildingType.harbour || line.type == BuildingType.lighthouse;
        if (coast && !search.hasCoast) {
          waits = TemplateWait.noCoast;
        } else {
          waits ??= TemplateWait.noSite;
        }
        status = TemplateStatus.waits;
      }
      lines[i] = TemplateLine(line.number, line.type, status,
          site: site, waits: waits, tech: line.tech, level: line.level);
    }

    final all = [...fixed, for (final l in lines) if (l!.isNew && l.status != TemplateStatus.inPlan) (l.type, l.site!)];
    return [
      for (final l in lines)
        if (l!.site == null)
          l
        else
          TemplateLine(l.number, l.type, l.status,
              site: l.site,
              waits: l.waits,
              tech: l.tech,
              level: l.level,
              bonuses: search.bonusesAt(l.type, l.site!, all)),
    ];
  }
}

class _Layout {
  final List<Position?> sites;
  final List<(BuildingType, Position)> buildings;
  final Set<Position> used;
  final int score;
  const _Layout(this.sites, this.buildings, this.used, this.score);
}

/// A beam search over the lines of a template, in order: each line takes one
/// of the tiles the rules allow, the layout with the most bonuses wins (then
/// the one closest to where each building belongs).
class _Search {
  final GameState state;
  final String me;
  final CityCenter city;
  final Set<Position> blocked;
  final List<(BuildingType, Position)> fixed;
  final CityArea area;

  /// The nearest enemy city in a war (towers face it).
  final Position? front;

  _Search(this.state, this.me, this.city, this.blocked, this.fixed)
      : area = CityArea.of(state),
        front = _frontOf(state, me, city);

  static Position? _frontOf(GameState state, String me, CityCenter city) {
    Position? best;
    for (final c in CityArea.of(state).cities) {
      if (c.ownerID == me || state.diplomacy.status(me, c.ownerID) != DiplomaticStatus.war) continue;
      if (best == null || c.position.manhattanDistance(city.position) < best.manhattanDistance(city.position)) {
        best = c.position;
      }
    }
    return best;
  }

  /// Whether a tile of the city touches open water.
  late final bool hasCoast = area.coreOf(city.id).any((p) => BuildRules.touchesWater(state, p));

  final Map<BuildingType, List<Position>> _candidates = {};

  /// The tiles the rules allow for [type] in this city. Research, city level
  /// and number limits are left to the lines: a waiting line shows where it
  /// will go.
  List<Position> candidates(BuildingType type) => _candidates[type] ??= () {
        final reach = CityArea.claimRadiusFor(city.level) + 1;
        final out = <Position>[];
        for (var dx = -reach; dx <= reach; dx++) {
          final left = reach - dx.abs();
          for (var dy = -left; dy <= left; dy++) {
            final p = Position(x: city.position.x + dx, y: city.position.y + dy);
            if (!blocked.contains(p) && _allowed(type, p)) out.add(p);
          }
        }
        return out;
      }();

  bool _allowed(BuildingType type, Position p) {
    if (!state.map.isValidPosition(p)) return false;
    final tile = state.map.getTile(p);
    if (!tile.canBuildOn || tile.hasBuilding || state.getBuildingAt(p) != null) return false;
    // Everything stays with its city: on its tiles, towers and barracks may also stand in its countryside.
    final onCore = area.cityAt(p)?.id == city.id;
    final outside = type == BuildingType.defensiveTower ||
        type == BuildingType.flakTower ||
        type == BuildingType.fortress ||
        type == BuildingType.barracks ||
        type == BuildingType.harbour;
    if (!onCore && !outside) return false;
    if (!onCore && area.homeCityOf(me, p)?.id != city.id) return false;
    if ((type == BuildingType.harbour || type == BuildingType.lighthouse) && !BuildRules.touchesWater(state, p)) {
      return false;
    }
    final error = BuildRules.zoneError(state, me, type, p);
    if (error == ActionError.cityTooSmall || error == ActionError.cityLimit || error == ActionError.alreadyBuilt) {
      return true; // The line waits for that.
    }
    if (error != null) return false;
    // Towers and fortresses may claim linked neutral land; the rest needs what the architect autopilot needs.
    if (type == BuildingType.defensiveTower || type == BuildingType.fortress) return true;
    return ArchitectSites.allowed(state, me, type, p);
  }

  static const _around = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  static bool _beside(List<(BuildingType, Position)> all, Position p, BuildingType type) =>
      all.any((b) => b.$1 == type && b.$2.manhattanDistance(p) == 1);

  /// Whether a farm, camp or mine that [workshop] serves stands within two tiles.
  static bool _served(List<(BuildingType, Position)> all, BuildingType workshop, Position p) {
    final served = ResearchRules.servedBy(workshop);
    return served != null && all.any((b) => b.$1 == served && b.$2.manhattanDistance(p) <= 2);
  }

  /// The bonuses a building of [type] at [p] gets with [all] buildings.
  List<TemplateBonus> bonusesAt(BuildingType type, Position p, List<(BuildingType, Position)> all) => [
        if (type == BuildingType.university &&
            _beside(all, p, BuildingType.library) &&
            _beside(all, p, BuildingType.housing))
          TemplateBonus.researchRound,
        if (type == BuildingType.barracks && _beside(all, p, BuildingType.housing)) TemplateBonus.cheaperTraining,
        if (ResearchRules.servedBy(type) != null && area.isEdge(p) && _served(all, type, p)) TemplateBonus.workshopEdge,
        if (type == BuildingType.market &&
            (_beside(all, p, BuildingType.housing) || _beside(all, p, BuildingType.harbour)))
          TemplateBonus.tradeExtra,
        if (type == BuildingType.housing && _beside(all, p, BuildingType.housing)) TemplateBonus.neighbourPeople,
      ];

  /// What the whole layout is worth (the bonuses, counted over all buildings).
  int _worth(List<(BuildingType, Position)> all) {
    var n = 0;
    for (final (type, p) in all) {
      for (final bonus in bonusesAt(type, p, all)) {
        n += switch (bonus) {
          TemplateBonus.researchRound => 1000,
          TemplateBonus.cheaperTraining => 600,
          TemplateBonus.workshopEdge => 500,
          TemplateBonus.tradeExtra => 300,
          TemplateBonus.neighbourPeople => 150,
        };
      }
    }
    return n;
  }

  /// How well [p] suits a building of [type] by itself (higher is better).
  int _placeScore(BuildingType type, Position p, List<(BuildingType, Position)> picked) {
    final d = p.manhattanDistance(city.position);
    if (type == BuildingType.defensiveTower || type == BuildingType.flakTower || type == BuildingType.fortress) {
      // Towards the enemy, else at the rim of the city; apart from each other; a tower of a harbour beside it.
      final harbour = picked.where((b) => b.$1 == BuildingType.harbour).firstOrNull;
      var score = front != null ? -20 * p.manhattanDistance(front!) : -30 * (d - CityArea.radiusFor(city.level)).abs();
      if (harbour != null) score -= 40 * p.manhattanDistance(harbour.$2);
      for (final (t, q) in picked) {
        if ((t == type) && p.manhattanDistance(q) < 3) score -= 60;
      }
      return score;
    }
    if (ResearchRules.servedBy(type) != null) {
      // At the rim, near where its farms, camps or mines are or can be.
      final resource = switch (type) {
        BuildingType.mill => ResourceType.food,
        BuildingType.sawmill => ResourceType.wood,
        _ => ResourceType.stone,
      };
      var near = 0;
      for (var dx = -2; dx <= 2; dx++) {
        for (var dy = -(2 - dx.abs()); dy <= 2 - dx.abs(); dy++) {
          final q = Position(x: p.x + dx, y: p.y + dy);
          if (state.map.isValidPosition(q) && state.map.getTile(q).resourceType == resource) near++;
        }
      }
      return (area.isEdge(p) ? 60 : 0) + 8 * (near > 4 ? 4 : near) - d;
    }
    // Everything else stays close to the centre, leaving the rim to the workshops.
    return -10 * d - (area.isEdge(p) ? 5 : 0);
  }

  /// Whether a free tile beside [p] could still take a partner later (keeps
  /// room for the neighbour bonuses of the lines to come).
  int _room(Position p, Set<Position> used) {
    var n = 0;
    for (final (dx, dy) in _around) {
      final q = Position(x: p.x + dx, y: p.y + dy);
      if (area.cityAt(q)?.id == city.id && !used.contains(q) && state.getBuildingAt(q) == null &&
          state.map.getTile(q).canBuildOn) {
        n++;
      }
    }
    return n;
  }

  List<Position?> run(List<BuildingType> types) {
    var beam = [_Layout(const [], fixed, const {}, 0)];
    for (final type in types) {
      final next = <_Layout>[];
      final spots = candidates(type);
      for (final layout in beam) {
        final before = _worth(layout.buildings);
        var any = false;
        for (final p in spots) {
          if (layout.used.contains(p)) continue;
          any = true;
          final all = [...layout.buildings, (type, p)];
          final used = {...layout.used, p};
          final score = layout.score +
              _worth(all) -
              before +
              _placeScore(type, p, layout.buildings.sublist(fixed.length)) +
              (type == BuildingType.library || type == BuildingType.housing ? _room(p, used) : 0);
          next.add(_Layout([...layout.sites, p], all, used, score));
        }
        if (!any) {
          next.add(_Layout([...layout.sites, null], layout.buildings, layout.used, layout.score - 100000));
        }
      }
      // Best first; the same score in a fixed order (by place), so that the same game gives the same layout.
      next.sort((a, b) {
        if (a.score != b.score) return b.score.compareTo(a.score);
        for (var i = 0; i < a.sites.length; i++) {
          final p = a.sites[i], q = b.sites[i];
          if (p == q) continue;
          if (p == null || q == null) return p == null ? 1 : -1;
          return p.y != q.y ? p.y.compareTo(q.y) : p.x.compareTo(q.x);
        }
        return 0;
      });
      beam = next.length > TemplatePlanner.beamWidth ? next.sublist(0, TemplatePlanner.beamWidth) : next;
    }
    return beam.first.sites;
  }
}
