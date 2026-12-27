import 'package:game_core/game_core.dart';

import '../hud/fire_stats.dart';

/// What a reach on the map does: hit ground troops, hit aircraft, or find a
/// stealth aircraft. The order is the order they are drawn and listed in.
enum ReachKind { ground, air, radar }

/// One reach on the map: the tiles within [range] steps of [at].
class TowerReach {
  final Position at;
  final int range;
  final String owner;
  final ReachKind kind;

  /// It belongs to someone the viewer is at war with.
  final bool enemy;

  const TowerReach(this.at, this.range, this.owner, {this.kind = ReachKind.ground, this.enemy = false});

  bool get airOnly => kind == ReachKind.air;

  /// The tiles it reaches (counted along the grid, as towers aim).
  Set<Position> get tiles => {
        for (var dx = -range; dx <= range; dx++)
          for (var dy = -(range - dx.abs()); dy <= range - dx.abs(); dy++) Position(x: at.x + dx, y: at.y + dy),
      };
}

/// The reaches of one kind and one side together, as one set of tiles.
typedef ReachArea = ({ReachKind kind, bool enemy, Set<Position> tiles});

/// Where defences reach, for the map:
/// * the reaches of the selected own building or unit (or of a known enemy
///   one), or with the defence view on of all own ones and of the known ones
///   of players one is at war with;
/// * the tiles a selected own unit could move to that lie in reach of an
///   enemy tower, with what its shot would do there (B2).
class DefenseView {
  final List<TowerReach> rings;

  /// Move tiles in reach of an enemy tower -> the most one shot takes there.
  final Map<Position, int> danger;

  /// An own unit is chosen: the enemy's areas keep only their edges, so that
  /// the danger tiles stay clear on top.
  final bool enemyOutlineOnly;

  const DefenseView({this.rings = const [], this.danger = const {}, this.enemyOutlineOnly = false});

  bool get isEmpty => rings.isEmpty && danger.isEmpty;

  /// The reaches joined per side and kind, the enemy's last (on top).
  List<ReachArea> get areas => areasOf(rings);

  static List<ReachArea> areasOf(List<TowerReach> rings) => [
        for (final enemy in const [false, true])
          for (final kind in ReachKind.values)
            if (rings.any((r) => r.enemy == enemy && r.kind == kind))
              (
                kind: kind,
                enemy: enemy,
                tiles: {for (final r in rings) if (r.enemy == enemy && r.kind == kind) ...r.tiles},
              ),
      ];

  static GameState? _asked;
  static String? _askedBy;
  static List<ReachArea> _answer = const [];

  /// The looks of the whole defence view of [me], for the legend. Kept for the
  /// last state asked, so that a rebuild of the screen works them out once.
  static List<ReachArea> allAreas(GameState state, String me) {
    if (!identical(state, _asked) || me != _askedBy) {
      _asked = state;
      _askedBy = me;
      _answer = of(state, me, all: true).areas;
    }
    return _answer;
  }

  /// The units that are air defence or radar.
  static const Set<UnitType> airDefence = {UnitType.mobileFlak, UnitType.samLauncher, UnitType.flakCruiser};

  /// The shot of [b] (null: it does not fire).
  static TowerReach? reachOf(GameState state, Building b, {bool enemy = false}) {
    final f = TowerFire.of(state, b);
    return f == null
        ? null
        : TowerReach(b.position, f.range, b.ownerID, kind: f.airOnly ? ReachKind.air : ReachKind.ground, enemy: enemy);
  }

  /// How far [owner]'s detector with the base range [base] finds a stealth
  /// bomber.
  static int _radar(GameState state, String owner, int base) {
    final stealth = UnitSpecs.of(UnitType.stealthBomber).stealth!;
    return StealthRules.rangeOf(base, StealthRules.bonusOf(state, owner, stealth.medium), stealth.signature);
  }

  /// All that [b] reaches: its shot and its radar.
  static List<TowerReach> reachesOf(GameState state, Building b, {bool enemy = false}) {
    final base = Detectors.baseRange(b.type, StealthMedium.lowObservable);
    return [
      ?reachOf(state, b, enemy: enemy),
      if (base > 0) TowerReach(b.position, _radar(state, b.ownerID, base), b.ownerID, kind: ReachKind.radar, enemy: enemy),
    ];
  }

  /// All that the unit [u] reaches as air defence or radar (not cargo: it
  /// does nothing while carried).
  static List<TowerReach> reachesOfUnit(GameState state, Unit u, {bool enemy = false}) {
    // An AWACS is a radar only while it patrols, and it looks out from the patrol's centre.
    final patrol = u.type == UnitType.awacs ? AirPatrols.of(state, u) : null;
    if (!airDefence.contains(u.type) && u.type != UnitType.mobileRadar && patrol == null) return const [];
    // On board: it does nothing, and nobody is told that it is there.
    if (state.isEmbarked(u.id)) return const [];
    final shot = u.combatCapability?.attackRange ?? 0;
    final base = u.spec.detects[StealthMedium.lowObservable] ?? 0;
    return [
      if (airDefence.contains(u.type) && shot > 0)
        TowerReach(u.position, shot, u.ownerID, kind: ReachKind.air, enemy: enemy),
      // (of the aircraft only the patrolling AWACS is shown as a radar)
      if ((u.type == UnitType.mobileRadar || patrol != null) && base > 0)
        TowerReach(patrol?.centre ?? u.position, _radar(state, u.ownerID, base), u.ownerID, kind: ReachKind.radar, enemy: enemy),
    ];
  }

  /// The towers (towers, fortresses, flak) of players at war with [me].
  static List<(Building, TowerReach)> enemyTowers(GameState state, String me) => [
        for (final b in state.buildings)
          if (b.ownerID != me && DiplomacyRules.atWar(state, me, b.ownerID))
            if (reachOf(state, b) case final r?) (b, r),
      ];

  /// The most one enemy tower shot takes from [unit] standing at [at] (0:
  /// none reaches it). Towers fire at the end of the round, one shot each,
  /// at the nearest fighter first, so it is "up to".
  static int threatAt(GameState state, Unit unit, Position at, [List<(Building, TowerReach)>? towers]) {
    var worst = 0;
    // Made for the first tower in reach: a copy of the game with all its units, for every tile a unit can go to.
    late final probe = unit.copyWith(position: at);
    late final there = state.copyWith(units: [for (final u in state.units) u.id == unit.id ? probe : u]);
    for (final (b, r) in towers ?? enemyTowers(state, unit.ownerID)) {
      if (b.position.manhattanDistance(at) > r.range) continue;
      if (r.airOnly != unit.isAir) continue;
      final shot = switch (b) {
        DefensiveTower t => t.damageTo(there, probe, rangeBonus: ResearchRules.towerRangeBonus(state, b.ownerID)),
        _ => TowerFire.of(state, b)?.damage ?? 0,
      };
      if (shot > worst) worst = shot;
    }
    return worst;
  }

  /// [state] is the game as [me] knows it, so nothing unseen is shown. [tile]
  /// is a tapped tile: what of the enemy stands there shows how far it reaches.
  static DefenseView of(GameState state, String me,
      {Building? selected, bool all = false, Unit? unit, Position? tile, List<Position> moves = const []}) {
    bool foe(String owner) => owner != me && DiplomacyRules.atWar(state, me, owner);
    final rings = <TowerReach>[];
    if (all) {
      for (final b in state.buildings) {
        final enemy = foe(b.ownerID);
        if (b.ownerID == me || enemy) rings.addAll(reachesOf(state, b, enemy: enemy));
      }
      for (final u in state.units) {
        if (u.ownerID != me && !foe(u.ownerID)) continue;
        rings.addAll(reachesOfUnit(state, u, enemy: u.ownerID != me));
      }
    } else {
      if (selected != null && (selected.ownerID == me || foe(selected.ownerID))) {
        rings.addAll(reachesOf(state, selected, enemy: selected.ownerID != me));
      }
      if (unit != null && (unit.ownerID == me || foe(unit.ownerID))) {
        rings.addAll(reachesOfUnit(state, unit, enemy: unit.ownerID != me));
      }
      if (tile != null) {
        for (final b in state.buildings) {
          if (b.position == tile && b.id != selected?.id && foe(b.ownerID)) rings.addAll(reachesOf(state, b, enemy: true));
        }
        for (final u in state.units) {
          if (u.position == tile && u.id != unit?.id && foe(u.ownerID)) rings.addAll(reachesOfUnit(state, u, enemy: true));
        }
      }
    }
    final danger = <Position, int>{};
    final chosen = unit != null && unit.ownerID == me;
    if (chosen && moves.isNotEmpty) {
      final towers = enemyTowers(state, me);
      if (towers.isNotEmpty) {
        for (final p in moves) {
          final hit = threatAt(state, unit, p, towers);
          if (hit > 0) danger[p] = hit;
        }
      }
    }
    return DefenseView(rings: rings, danger: danger, enemyOutlineOnly: chosen);
  }

  /// The number of own buildings and units that reach anywhere (what the
  /// message of the defence view counts).
  static int ownSources(GameState state, String me) =>
      state.buildings.where((b) => b.ownerID == me && reachesOf(state, b).isNotEmpty).length +
      state.units.where((u) => u.ownerID == me && reachesOfUnit(state, u).isNotEmpty).length;
}
