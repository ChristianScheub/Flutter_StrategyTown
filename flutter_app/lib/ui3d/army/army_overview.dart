import 'dart:convert';

import 'package:game_core/game_core.dart';

import '../../services/auto_harvest/auto_harvest_service.dart';
import '../../services/auto_harvest/auto_order.dart';
import '../../services/auto_harvest/march_service.dart';
import '../../utils/unit_names.dart';

/// What the player wants to be reminded of (the switches of the overview).
/// Units in danger and stopped marches are always told.
class ArmyReminders {
  /// Workers and other civilians without an order that have not acted yet.
  final bool idleWorkers;

  /// Units trained this round.
  final bool newTroops;

  /// Soldiers in the field without a task (off: in peace they just stand).
  final bool readyField;

  const ArmyReminders({this.idleWorkers = true, this.newTroops = false, this.readyField = false});

  ArmyReminders copyWith({bool? idleWorkers, bool? newTroops, bool? readyField}) => ArmyReminders(
        idleWorkers: idleWorkers ?? this.idleWorkers,
        newTroops: newTroops ?? this.newTroops,
        readyField: readyField ?? this.readyField,
      );

  String encode() => jsonEncode({'idleWorkers': idleWorkers, 'newTroops': newTroops, 'readyField': readyField});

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
      other.readyField == readyField;

  @override
  int get hashCode => Object.hash(idleWorkers, newTroops, readyField);
}

enum ArmyNeedKind {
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

  const ArmyNeed(this.kind, this.title, this.detail, this.focus, this.focusType, this.unitIds, {this.group});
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

  /// Without a task in the field, by place; ships and aircraft last.
  final List<ArmyPlace> ready;

  /// Whether [ready] is told as a need (the player asked to be reminded).
  final bool readyIsNeed;

  /// All own units counted (units on board a ship are counted with it).
  final int total;

  /// Whether the player is at war with anyone.
  final bool atWar;

  const ArmyOverview({
    required this.needs,
    required this.garrison,
    required this.garrisonNew,
    required this.garrisonShips,
    required this.harvesting,
    required this.marching,
    required this.building,
    required this.ready,
    required this.readyIsNeed,
    required this.total,
    required this.atWar,
  });

  int get busy => harvesting + marching + building;
  int get readyCount => ready.fold(0, (n, p) => n + p.units.length);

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
    var garrisonNew = 0, garrisonShips = 0;
    final hitCache = <Position, bool>{};
    bool hit(Position p) => hitCache[p] ??= enemies.any((e) => MarchService.canHit(e, p));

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
      if (reminders.idleWorkers && !u.isCombatUnit && u.canAct && u.actionsLeft >= u.maxActions) {
        idle.add(u);
        continue;
      }
      final isNew = known != null && !known.contains(u.id);
      if (isNew && reminders.newTroops) {
        fresh.add(u);
        continue;
      }
      if (cities.any((c) => _near(c, u.position, garrisonRange))) {
        garrison.add(u);
        if (isNew) garrisonNew++;
        if (u.isNaval) garrisonShips++;
      } else {
        field.add(u);
      }
    }

    final needs = <ArmyNeed>[
      ..._fronts(danger, enemies),
      for (final e in stops.entries)
        if (_march(state, e.key, marches[e.key] ?? const [], e.value) case final need?) need,
      if (idle.isNotEmpty) _group(ArmyNeedKind.idleWorkers, idle, _idleTitle(idle), '${armyName(idle)} · no order'),
      if (fresh.isNotEmpty)
        _group(
            ArmyNeedKind.newTroops, fresh, '${fresh.length} new this round', '${armyName(fresh)} · trained this round'),
    ];
    final ready = _places(field);
    if (reminders.readyField && field.isNotEmpty) {
      needs.add(_group(ArmyNeedKind.readyField, field, '${field.length} ready in the field',
          '${armyName(field)} · no task, no enemy near'));
    }
    return ArmyOverview(
      needs: needs,
      garrison: garrison,
      garrisonNew: garrisonNew,
      garrisonShips: garrisonShips,
      harvesting: harvesting,
      marching: marching,
      building: building,
      ready: ready,
      readyIsNeed: reminders.readyField && field.isNotEmpty,
      total: own.length,
      atWar: atWar,
    );
  }

  static bool _near(Position a, Position b, int range) => (a.x - b.x).abs() <= range && (a.y - b.y).abs() <= range;

  /// Units in danger, one entry per front (largest first).
  static List<ArmyNeed> _fronts(List<Unit> danger, List<Unit> enemies) {
    if (danger.isEmpty) return const [];
    final clusters = _cluster(danger, frontRange);
    final out = <ArmyNeed>[];
    for (final c in clusters) {
      final tiles = {for (final u in c) u.position};
      final stacks = {
        for (final e in enemies)
          if (tiles.any((p) => MarchService.canHit(e, p))) e.position,
      };
      final (focus, type) = _focus(c);
      out.add(ArmyNeed(
        ArmyNeedKind.front,
        'Front near ${tileText(focus)}: ${c.length} ${c.length == 1 ? 'unit' : 'units'} in danger',
        '${armyName(c)} · ${stacks.length} enemy ${stacks.length == 1 ? 'stack can' : 'stacks can'} hit them next turn',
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
        if (GameState.unitById(state.units, id) case final u?) u,
    ];
    if (units.isEmpty) return null;
    final (focus, type) = _focus(units);
    return ArmyNeed(ArmyNeedKind.march, 'March stopped: ${armyName(units)}', stop.reason, focus, type,
        [for (final u in units) u.id],
        group: group);
  }

  static String _idleTitle(List<Unit> idle) {
    final kinds = {for (final u in idle) u.type};
    return kinds.length == 1
        ? '${idle.length} ${troopName(kinds.first, idle.length)} idle'
        : '${idle.length} workers idle';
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
  /// aircraft together.
  static List<ArmyPlace> _places(List<Unit> field) {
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
      out.add(ArmyPlace('Near ${tileText(focus)}', focus, c));
    }
    if (other.isNotEmpty) {
      final (focus, _) = _focus(other);
      out.add(ArmyPlace('At sea and in the air', focus, other));
    }
    return out;
  }
}
