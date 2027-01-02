import '../../services/auto_harvest/auto_travel_service.dart';
import 'dart:convert';

import 'package:game_core/game_core.dart';
import '../hud/round_report.dart' show nearestCityName;
import '../render/defense_view.dart';

import '../../services/auto_harvest/auto_harvest_service.dart';
import '../../services/auto_harvest/auto_order.dart';
import '../../services/auto_harvest/march_service.dart';
import '../../utils/unit_names.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// What the player wants to be reminded of (the switches of the overview).
/// Units in danger and stopped marches are always told.
class ArmyReminders {
  /// Workers and other civilians without an order that have not acted yet.
  final bool idleWorkers;

  /// Units trained this round.
  final bool newTroops;

  /// Soldiers in the field without a task (off: in peace they just stand).
  final bool readyField;

  /// Units that can be turned into their successor right now.
  final bool upgradeable;

  const ArmyReminders({this.idleWorkers = true, this.newTroops = false, this.readyField = false, this.upgradeable = true});

  ArmyReminders copyWith({bool? idleWorkers, bool? newTroops, bool? readyField, bool? upgradeable}) => ArmyReminders(
        idleWorkers: idleWorkers ?? this.idleWorkers,
        newTroops: newTroops ?? this.newTroops,
        readyField: readyField ?? this.readyField,
        upgradeable: upgradeable ?? this.upgradeable,
      );

  String encode() => jsonEncode({'idleWorkers': idleWorkers, 'newTroops': newTroops, 'readyField': readyField, 'upgradeable': upgradeable});

  /// The reminders in [text], or the defaults when it cannot be read.
  static ArmyReminders decode(String? text) {
    if (text == null) return const ArmyReminders();
    try {
      final json = jsonDecode(text);
      if (json is! Map) return const ArmyReminders();
      bool flag(String key, bool fallback) => json[key] is bool ? json[key] as bool : fallback;
      return ArmyReminders(
        idleWorkers: flag('idleWorkers', true),
        newTroops: flag('newTroops', false),
        readyField: flag('readyField', false),
        upgradeable: flag('upgradeable', true),
      );
    } catch (_) {
      return const ArmyReminders();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ArmyReminders &&
      other.idleWorkers == idleWorkers &&
      other.newTroops == newTroops &&
      other.readyField == readyField &&
      other.upgradeable == upgradeable;

  @override
  int get hashCode => Object.hash(idleWorkers, newTroops, readyField, upgradeable);
}

enum ArmyNeedKind {
  /// An own city with nobody on it that an enemy can reach next turn: the
  /// first enemy melee unit that enters takes it.
  cityEmpty,

  /// Units an enemy can hit next turn (one entry per front).
  front,

  /// A march stopped because enemies came in reach.
  march,

  /// Civilians without an order.
  idleWorkers,

  /// Units trained this round.
  newTroops,

  /// Soldiers in the field without a task.
  readyField,

  /// Aircraft on their bases that can still be given an order.
  readyAir,

  /// Units of one kind that can be upgraded now, as many as the store pays for.
  upgradeable,
}

/// Something that needs the player, with where to look.
class ArmyNeed {
  final ArmyNeedKind kind;

  /// "Front near (2, −13): 45 units in danger".
  final String title;

  /// "33 Knights + 12 Archers · 2 enemy stacks can hit them next turn".
  final String detail;

  /// The tile to look at, and the kind of unit to select there.
  final Position focus;
  final UnitType focusType;

  /// The units concerned.
  final List<String> unitIds;

  /// The stopped march (for [ArmyNeedKind.march]).
  final String? group;

  /// For a front: the strength of my units there, of the enemies that can
  /// hit them, and how many enemy towers reach them (facts, no advice).
  final (int, int, int)? strength;

  /// For an empty city: the nearest free fighter to send, and the rounds it
  /// takes (0: it arrives this round).
  final String? guardId;
  final int? guardRounds;

  /// For an upgrade: whether [unitIds] are all that can be upgraded (false: the store pays for no more).
  final bool all;

  const ArmyNeed(this.kind, this.title, this.detail, this.focus, this.focusType, this.unitIds,
      {this.group, this.strength, this.guardId, this.guardRounds, this.all = true});
}

/// Units without a task near each other.
class ArmyPlace {
  /// "Near (6, −9)" or "At sea and in the air".
  final String label;

  /// The tile with the most of them (where the camera goes).
  final Position center;
  final List<Unit> units;

  const ArmyPlace(this.label, this.center, this.units);
}

/// The player's units at a glance: what needs the player, and what is fine
/// (in or near the cities, busy with an order, or without a task in the
/// field). Worked out from the game state and the app's standing orders; no
/// unit has to be confirmed or marked by hand.
class ArmyOverview {
  /// The game it was read from (for the names a mission gives units).
  final GameState state;

  /// In the order they should be looked at (fronts first).
  final List<ArmyNeed> needs;

  /// In or within [garrisonRange] tiles of an own city (ships in port too).
  final List<Unit> garrison;

  /// Of [garrison]: trained this round.
  final int garrisonNew;

  /// Of [garrison]: ships.
  final int garrisonShips;

  /// With a standing order.
  final int harvesting;
  final int marching;
  final int building;

  /// Without a task in the field, by place; ships and aircraft away from a base last.
  final List<ArmyPlace> ready;

  /// The aircraft on own bases, one place for each base: all of them, also those a need tells of.
  final List<ArmyPlace> airBases;

  /// Of [airBases]: told in a need above (in danger or newly trained), so not counted as fine.
  final int airTold;

  /// How many of [airBases] can still be given an order.
  final int airReady;

  /// Whether [airBases] is told as a need (one can still fly and the player asked to be reminded).
  final bool airIsNeed;

  /// Whether [ready] is told as a need (the player asked to be reminded).
  final bool readyIsNeed;

  /// All own units counted (units on board a ship are counted with it).
  final int total;

  /// Whether the player is at war with anyone.
  final bool atWar;

  const ArmyOverview({
    required this.state,
    required this.needs,
    required this.garrison,
    required this.garrisonNew,
    required this.garrisonShips,
    required this.harvesting,
    required this.marching,
    required this.building,
    required this.ready,
    required this.readyIsNeed,
    required this.airBases,
    required this.airTold,
    required this.airReady,
    required this.airIsNeed,
    required this.total,
    required this.atWar,
  });

  /// How many things the map's buttons tell of: all upgrades together count as one, they can wait.
  int get alerts {
    final upgrades = needs.where((n) => n.kind == ArmyNeedKind.upgradeable).length;
    return needs.length - upgrades + (upgrades > 0 ? 1 : 0);
  }

  int get busy => harvesting + marching + building;
  int get readyCount => ready.fold(0, (n, p) => n + p.units.length);
  int get airCount => airBases.fold(0, (n, p) => n + p.units.length);

  /// Units this close to an own city (in tiles, both ways) count as its
  /// garrison.
  static const int garrisonRange = 2;

  /// Units in danger this close to each other are one front.
  static const int frontRange = 3;

  /// Ready units this close to the first of a place belong to it.
  static const int placeRange = 4;

  /// The overview of the current player's units.
  ///
  /// [orders]: the standing orders (harvest, travel, march) by unit id;
  /// [builders]: units busy with a wall plan; [marches] and [stops]: the
  /// marches and those waiting for the player; [known]: the units the player
  /// had when the round began (null: none is new); [visible]: tiles whose
  /// enemies the player can see (null: all).
  static ArmyOverview of(
    GameState state, {
    Map<String, AutoOrder> orders = const {},
    Set<String> builders = const {},
    Set<String> waiting = const {},
    Map<String, List<String>> marches = const {},
    Map<String, MarchStop> stops = const {},
    Set<String>? known,
    ArmyReminders reminders = const ArmyReminders(),
    bool Function(Position)? visible,
  }) {
    final me = state.currentPlayerId;
    final own = [
      for (final u in state.units)
        if (u.ownerID == me && !state.isEmbarked(u.id)) u,
    ];
    final cities = [
      for (final b in state.buildings)
        if (b.ownerID == me && b.type == BuildingType.cityCenter) b.position,
    ];
    final shelter = {
      for (final b in state.buildings)
        if (b.ownerID == me && (b.type == BuildingType.cityCenter || b.type == BuildingType.fortress)) b.position,
    };
    final allEnemies = AutoHarvestService.enemiesOf(state, me);
    final enemies = [
      for (final e in allEnemies)
        if (visible == null || visible(e.position)) e,
    ];
    final atWar = state.playerManager.playerIds.any((p) => p != me && DiplomacyRules.atWar(state, me, p));

    var harvesting = 0, marching = 0, building = 0;
    final danger = <Unit>[];
    final idle = <Unit>[];
    final fresh = <Unit>[];
    final garrison = <Unit>[];
    final field = <Unit>[];
    final air = <Unit>[];
    final upgradeable = <Unit>[];
    var garrisonNew = 0, garrisonShips = 0;
    final hitCache = <Position, bool>{};
    bool hit(Position p) => hitCache[p] ??= enemies.any((e) => MarchService.canHit(e, p, state: state));

    for (final u in own) {
      final order = orders[u.id];
      if (order != null || builders.contains(u.id)) {
        if (order == null || order.isTravel && order.build != null) {
          building++;
        } else if (order.isHarvest) {
          harvesting++;
        } else {
          marching++;
        }
        continue;
      }
      if (u.actionsLeft > 0 && !shelter.contains(u.position) && enemies.isNotEmpty && hit(u.position)) {
        danger.add(u);
        continue;
      }
      // Waits at a rally point as the player wished: nothing to remind of.
      if (waiting.contains(u.id)) continue;
      // An aircraft on its base is told with the base, never as garrison, worker or in the field.
      final based = AirBases.isBased(u) && AirBases.hasBaseAt(state, me, u.position);
      // (a unit the mission needs can take no work: it is never one without any)
      final bound = ObjectiveLibrary.namedTagOf(state, u.id) != null;
      if (!based && reminders.idleWorkers && !bound && !u.isCombatUnit && u.canAct && u.actionsLeft >= u.maxActions) {
        idle.add(u);
        continue;
      }
      final isNew = known != null && !known.contains(u.id);
      if (isNew && reminders.newTroops) {
        fresh.add(u);
        continue;
      }
      if (based) {
        air.add(u);
      } else if (cities.any((c) => _near(c, u.position, garrisonRange))) {
        garrison.add(u);
        if (isNew) garrisonNew++;
        if (u.isNaval) garrisonShips++;
      } else {
        field.add(u);
      }
    }

    if (reminders.upgradeable) {
      for (final u in own) {
        // (who has an order keeps to it)
        if (u.spec.successor == null || orders.containsKey(u.id) || builders.contains(u.id)) continue;
        if (UnitUpgradeRules.canUpgrade(state, me, u.id)) upgradeable.add(u);
      }
    }

    final needs = <ArmyNeed>[
      ..._emptyCities(state, own, enemies),
      ..._fronts(state, danger, enemies),
      for (final e in stops.entries)
        ?_march(state, e.key, marches[e.key] ?? const [], e.value),
      if (idle.isNotEmpty) _group(ArmyNeedKind.idleWorkers, idle, _idleTitle(idle, state), tr('armyOverview:noOrder', args: {'units': armyName(idle, state)})),
      if (fresh.isNotEmpty)
        _group(
            ArmyNeedKind.newTroops, fresh, tr('armyOverview:newThisRound', args: {'count': fresh.length}),
            tr('armyOverview:trainedThisRound', args: {'units': armyName(fresh, state)})),
    ];
    final ready = _places(state, field);
    final free = [for (final u in field) if (ObjectiveLibrary.namedTagOf(state, u.id) == null) u];
    if (reminders.readyField && free.isNotEmpty) {
      needs.add(_group(ArmyNeedKind.readyField, free, tr('armyOverview:readyInField', args: {'count': free.length}),
          tr('armyOverview:noTaskNoEnemy', args: {'units': armyName(free, state)})));
    }
    bool canFly(Unit u) => u.actionsLeft > 0 && AirPatrols.of(state, u) == null;
    // The row has every aircraft on a base; the reminder leaves out what a need above has told already.
    final allAir = [for (final u in own) if (AirBases.isBased(u) && AirBases.hasBaseAt(state, me, u.position)) u];
    final airBases = _airBases(state, allAir);
    final freeFlyers = [for (final u in air) if (canFly(u) && ObjectiveLibrary.namedTagOf(state, u.id) == null) u];
    final airIsNeed = reminders.readyField && freeFlyers.isNotEmpty;
    if (airIsNeed) {
      // (the view goes to the base where most can still fly)
      needs.add(_group(ArmyNeedKind.readyAir, freeFlyers, tr('armyOverview:airReady', args: {'count': freeFlyers.length}),
          armyName(freeFlyers, state)));
    }
    // Last: an upgrade can wait, a front cannot.
    for (final group in _upgradeGroups(upgradeable)) {
      needs.add(_upgradeable(group, state));
    }
    return ArmyOverview(
      state: state,
      needs: needs,
      garrison: garrison,
      garrisonNew: garrisonNew,
      garrisonShips: garrisonShips,
      harvesting: harvesting,
      marching: marching,
      building: building,
      ready: ready,
      readyIsNeed: reminders.readyField && free.isNotEmpty,
      airBases: airBases,
      airTold: allAir.length - air.length,
      airReady: allAir.where(canFly).length,
      airIsNeed: airIsNeed,
      total: own.length,
      atWar: atWar,
    );
  }

  /// The units of one kind that the store pays for, the most experienced first. All that follows from the upgrade stands
  /// in the row, as the button asks nothing more.
  static ArmyNeed _upgradeable(List<Unit> units, GameState state) {
    final old = units.first;
    final next = UnitSpecs.of(old.type).successor!;
    final price = UnitUpgradeRules.price(old.type, next);
    final store = state.getPlayerResources(state.currentPlayerId);
    final paid = price.entries.map((e) => store.getAmount(e.key) ~/ e.value).fold(units.length, (a, b) => b < a ? b : a);
    final ranked = [...units]..sort((a, b) {
        final xp = (b.combatCapability?.xp ?? 0).compareTo(a.combatCapability?.xp ?? 0);
        return xp != 0 ? xp : a.id.compareTo(b.id);
      });
    final chosen = ranked.take(paid).toList();
    final cost = price.entries.map((e) => '${e.value * chosen.length} ${e.key.wordIn(null)}').join(tr('armyOverview:costAnd'));
    final range = old.combatCapability?.attackRange, nextRange = UnitSpecs.of(next).range;
    final need = _group(ArmyNeedKind.upgradeable, chosen,
        tr('armyOverview:upgradeable', args: {
          'count': chosen.length,
          'from': nameOfUnits(null, state, old.type, chosen, count: chosen.length),
          'to': troopName(next, chosen.length),
        }),
        [
          cost,
          tr('armyOverview:upgradeRests'),
          if (range != null && nextRange < range) tr('actionCards:upgradeRange', args: {'from': range, 'to': nextRange}),
        ].join(' · '));
    return ArmyNeed(need.kind, need.title, need.detail, need.focus, need.focusType, need.unitIds, all: paid >= units.length);
  }

  static List<List<Unit>> _upgradeGroups(List<Unit> units) {
    final byType = <UnitType, List<Unit>>{};
    for (final u in units) {
      (byType[u.type] ??= []).add(u);
    }
    return byType.values.toList();
  }

  static bool _near(Position a, Position b, int range) => (a.x - b.x).abs() <= range && (a.y - b.y).abs() <= range;

  /// Own cities nobody stands on that an enemy who takes cities can reach
  /// next turn, with the nearest free fighter to send there.
  /// The player's empty cities a visible enemy melee unit can reach next
  /// turn (the round report lists them too).
  static List<ArmyNeed> emptyCities(GameState state, {bool Function(Position)? visible}) {
    final me = state.currentPlayerId;
    return _emptyCities(state, [
      for (final u in state.units)
        if (u.ownerID == me && !state.isEmbarked(u.id)) u,
    ], [
      for (final e in AutoHarvestService.enemiesOf(state, me))
        if (visible == null || visible(e.position)) e,
    ]);
  }

  static List<ArmyNeed> _emptyCities(GameState state, List<Unit> own, List<Unit> enemies) {
    if (enemies.isEmpty) return const [];
    final me = state.currentPlayerId;
    final area = CityArea.of(state);
    final cityTiles = {
      for (final b in state.buildings)
        if (b.type == BuildingType.cityCenter) b.position,
    };
    final out = <ArmyNeed>[];
    for (final c in state.buildings) {
      if (c.ownerID != me || c.type != BuildingType.cityCenter) continue;
      if (own.any((u) => u.position == c.position && u.isCombatUnit)) continue;
      Unit? threat;
      for (final e in enemies) {
        if (!e.canCapture || !MarchService.canHit(e, c.position, state: state)) continue;
        if (threat == null || e.position.manhattanDistance(c.position) < threat.position.manhattanDistance(c.position)) {
          threat = e;
        }
      }
      if (threat == null) continue;
      // The nearest fighter not holding a city itself.
      Unit? guard;
      for (final u in own) {
        if (!u.isCombatUnit || u.isAir || u.isNaval || u.type == UnitType.commander) continue;
        if (cityTiles.contains(u.position)) continue;
        if (guard == null || u.position.manhattanDistance(c.position) < guard.position.manhattanDistance(c.position)) {
          guard = u;
        }
      }
      final d = threat.position.manhattanDistance(c.position);
      final route = guard == null ? null : AutoTravelService.routeFor(state, guard, c.position, maxNodes: 3000);
      final rounds = guard == null || route == null
          ? null
          // The turns after this one.
          : (AutoTravelService.estimateFor(guard, route.length,
                          stride: MovementRules.strideOf(state, guard), costs: AutoTravelService.stepCosts(state, guard, route))
                      .turns! -
                  (guard.canAct ? 1 : 0))
              .clamp(0, route.length);
      out.add(ArmyNeed(
        ArmyNeedKind.cityEmpty,
        tr('armyOverview:cityEmpty', count: d, args: {'city': area.nameOf(c.id), 'threat': threat.type.nameIn(null)}),
        tr('armyOverview:cityEmptyDetail'),
        c.position,
        UnitType.soldierTroop,
        const [],
        guardId: route == null ? null : guard?.id,
        guardRounds: rounds,
      ));
    }
    return out;
  }

  /// Units in danger, one entry per front (largest first), with the
  /// strength on both sides.
  static List<ArmyNeed> _fronts(GameState state, List<Unit> danger, List<Unit> enemies) {
    if (danger.isEmpty) return const [];
    final clusters = _cluster(danger, frontRange);
    final out = <ArmyNeed>[];
    for (final c in clusters) {
      final tiles = {for (final u in c) u.position};
      final stacks = {
        for (final e in enemies)
          if (tiles.any((p) => MarchService.canHit(e, p, state: state))) e.position,
      };
      final (focus, type) = _focus(c);
      var mine = 0.0, theirs = 0.0;
      for (final u in c) {
        mine += UnitStrength.strengthOf(u);
      }
      for (final e in enemies) {
        if (stacks.contains(e.position)) theirs += UnitStrength.strengthOf(e);
      }
      final towers = DefenseView.enemyTowers(state, state.currentPlayerId)
          .where((t) => tiles.any((p) => t.$1.position.manhattanDistance(p) <= t.$2.range && !t.$2.airOnly))
          .length;
      out.add(ArmyNeed(
        strength: (mine.round(), theirs.round(), towers),
        ArmyNeedKind.front,
        tr('armyOverview:front', count: c.length, args: {'city': nearestCityName(state, state.currentPlayerId, focus)}),
        [
          armyName(c, state),
          if (stacks.isNotEmpty) tr('armyOverview:frontStacks', count: stacks.length),
          if (towers > 0) tr('armyOverview:frontTowers', count: towers),
        ].join(' · '),
        focus,
        type,
        [for (final u in c) u.id],
      ));
    }
    return out;
  }

  static ArmyNeed? _march(GameState state, String group, List<String> ids, MarchStop stop) {
    final units = [
      for (final id in ids)
        ?GameState.unitById(state.units, id),
    ];
    if (units.isEmpty) return null;
    final (focus, type) = _focus(units);
    return ArmyNeed(ArmyNeedKind.march, tr('armyOverview:marchStopped', args: {'units': armyName(units, state)}), stop.reason, focus, type,
        [for (final u in units) u.id],
        group: group);
  }

  static String _idleTitle(List<Unit> idle, GameState state) {
    final kinds = {for (final u in idle) u.type};
    return kinds.length == 1
        ? tr('armyOverview:unitIdle', args: {'count': idle.length, 'unit': nameOfUnits(null, state, kinds.first, idle, count: idle.length)})
        : tr('armyOverview:workersIdle', args: {'count': idle.length});
  }

  static ArmyNeed _group(ArmyNeedKind kind, List<Unit> units, String title, String detail) {
    final (focus, type) = _focus(units);
    return ArmyNeed(kind, title, detail, focus, type, [for (final u in units) u.id]);
  }

  /// The tile with the most of [units] and its most common kind.
  static (Position, UnitType) _focus(List<Unit> units) {
    final byTile = <Position, List<Unit>>{};
    for (final u in units) {
      (byTile[u.position] ??= []).add(u);
    }
    final best = byTile.entries.reduce((a, b) => b.value.length > a.value.length ? b : a);
    final kinds = <UnitType, int>{};
    for (final u in best.value) {
      kinds[u.type] = (kinds[u.type] ?? 0) + 1;
    }
    final type = kinds.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return (best.key, type);
  }

  /// [units] in groups: a tile joins the group of a tile at most [range]
  /// away (both ways), the fullest tiles first. Largest group first.
  static List<List<Unit>> _cluster(List<Unit> units, int range) {
    final byTile = <Position, List<Unit>>{};
    for (final u in units) {
      (byTile[u.position] ??= []).add(u);
    }
    final tiles = byTile.keys.toList()
      ..sort((a, b) {
        final n = byTile[b]!.length.compareTo(byTile[a]!.length);
        if (n != 0) return n;
        return a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y);
      });
    final groups = <List<Position>>[];
    for (final t in tiles) {
      final home = groups.where((g) => g.any((p) => _near(p, t, range))).firstOrNull;
      if (home == null) {
        groups.add([t]);
      } else {
        home.add(t);
      }
    }
    final out = [
      for (final g in groups) [for (final t in g) ...byTile[t]!],
    ]..sort((a, b) => b.length.compareTo(a.length));
    return out;
  }

  /// Ready units by place: land units near each other, then ships and
  /// aircraft away from a base together.
  static List<ArmyPlace> _places(GameState state, List<Unit> field) {
    final land = [
      for (final u in field)
        if (!u.isNaval && !u.isAir) u
    ];
    final other = [
      for (final u in field)
        if (u.isNaval || u.isAir) u
    ];
    final out = <ArmyPlace>[];
    for (final c in _cluster(land, placeRange)) {
      final (focus, _) = _focus(c);
      out.add(ArmyPlace(tr('armyOverview:near', args: {'tile': tileText(focus)}), focus, c));
    }
    if (other.isNotEmpty) {
      final (focus, _) = _focus(other);
      out.add(ArmyPlace(tr('armyOverview:seaAir'), focus, other));
    }
    return out;
  }

  /// The aircraft [air] by the base they stand on.
  static List<ArmyPlace> _airBases(GameState state, List<Unit> air) {
    final me = state.currentPlayerId;
    final bases = <Position, List<Unit>>{};
    for (final u in air) {
      (bases[u.position] ??= []).add(u);
    }
    final names = {
      for (final at in bases.keys)
        at: AirBases.airfieldAt(state, me, at) != null
            ? tr('armyOverview:airfieldNear', args: {'city': nearestCityName(state, me, at)})
            : tr('armyOverview:onCarrier'),
    };
    // (two bases of one name are told apart by a number)
    final seen = <String, int>{};
    final out = <ArmyPlace>[];
    for (final e in bases.entries) {
      final name = names[e.key]!;
      final same = names.values.where((n) => n == name).length;
      final number = seen[name] = (seen[name] ?? 0) + 1;
      out.add(ArmyPlace(same > 1 ? '$name $number' : name, e.key, e.value));
    }
    return out;
  }
}
