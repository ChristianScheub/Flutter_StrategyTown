import 'package:game_core/game_core.dart';

/// What is wrong with the orders and briefs of [mission]; empty when nothing is.
List<String> orderProblems(Scenario mission) {
  final objectives = mission.objectives!;
  final problems = <String>[];
  final ids = <String>{};
  for (final order in objectives.orders) {
    final id = order.id;
    if (id != null && !ids.add(id)) problems.add('two orders with the id "$id"');
  }
  // (the engine gives the triggers it makes these names)
  for (final trigger in objectives.allTriggers) {
    if (trigger.id.startsWith('until:') || trigger.id.startsWith('quiet:')) {
      problems.add('the trigger "${trigger.id}" has a name of the implied triggers');
    }
  }
  final known = {
    for (final trigger in [...objectives.allTriggers, ...ImpliedTriggers.of(objectives)]) trigger.id,
  };
  for (final name in {for (final c in _conditions(objectives)) ..._named(c)}) {
    if (!known.contains(name)) problems.add('a condition names the trigger "$name", which the mission does not have');
  }
  if (problems.isNotEmpty) return problems;

  final sides = {for (final s in (mission.start as PlacedStart).sides) s.seat.id: s};
  for (final id in objectives.briefs.keys) {
    if (sides[id]?.role != SeatRole.directed) problems.add('a brief for "$id", which is no directed side');
  }
  for (final MapEntry(key: id, value: side) in sides.entries) {
    if (side.role != SeatRole.directed) continue;
    final brief = objectives.briefs[id];
    if (brief == null) {
      problems.add('"$id" is directed and has no brief');
      continue;
    }
    // Not the network ("Adaptive AI"), and written down: without a level the side would play the menu's last choice.
    final level = AiDifficulty.byName(side.seat.level ?? '');
    if (level == null || !level.available || level == AiDifficulty.hard) {
      problems.add('"$id" has the level ${side.seat.level}, which no directed side may have');
    }
    final food = side.stock?[ResourceType.food];
    if (brief.economy && (food == null || food == 99999)) {
      problems.add('"$id" has an economy and no stock of its own');
    }
  }
  if (problems.isNotEmpty) return problems;

  ObjectiveLibrary.register(mission.id, objectives);
  final state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
  final view = ObjectiveView(state, state.scenario!.objectives!, state.turn);
  for (final trigger in ObjectiveLibrary.impliedOf(mission.id)) {
    if (!trigger.when.holds(view)) continue;
    final side = trigger.id.substring(trigger.id.indexOf(':') + 1);
    final brief = objectives.briefs[side];
    problems.add('"${trigger.id}" already holds in the first state'
        '${brief == null ? '' : ' (the nearest enemy is ${_nearestEnemy(state, side)} tiles away, near is ${brief.near})'}');
  }
  for (final MapEntry(key: id, value: brief) in objectives.briefs.entries) {
    problems.addAll(_unusable(mission, objectives, state, id, brief));
  }
  return problems;
}

/// Orders of the directed side [side] that its units cannot carry out: a ship told to go where there is no water, and a
/// missile (it waits in its silo and is fired by a free side only) that is under an order.
Iterable<String> _unusable(Scenario mission, Objectives objectives, GameState state, String side, SideBrief brief) sync* {
  final units = _unitsOf(mission, objectives, side);
  final orders = [for (final o in objectives.orders) if (o.side == side) o];
  bool names(Order o, String? tag) => o.groups == null || o.groups!.contains(tag);
  bool water(Area a) => [
        for (var x = a.left; x <= a.right; x++)
          for (var y = a.top; y <= a.bottom; y++) state.map.isWater(x, y),
      ].any((w) => w);
  Area? goal(Behaviour b) => switch (b) { Hold(:final area) || Advance(:final area) || Flee(:final area) => area, _ => null };

  for (final (type, tag) in units) {
    final spec = UnitSpecs.of(type);
    final mine = [for (final o in orders) if (names(o, tag)) o];
    // What applies to the unit whatever happens ends the list: nothing after it, and not the brief, is reached.
    final certain = mine.indexWhere((o) => o.when == null && o.until == null);
    final reached = certain < 0 ? mine : mine.sublist(0, certain + 1);
    final behaviours = [for (final o in reached) o.behaviour, if (certain < 0) brief.otherwise];
    if (spec.domain == UnitDomain.water) {
      for (final area in behaviours.map(goal).nonNulls) {
        if (!water(area)) {
          yield '"$side": a ${type.name} is sent to ${area.left},${area.top} to ${area.right},${area.bottom}, where is no water';
        }
      }
    }
    if (spec.expendable && behaviours.any((b) => b is! Free)) {
      yield '"$side": a ${type.name} is under an order and would never be fired';
    }
  }
}

/// The kinds of units the side [side] ever has, each with its group: those placed and those a trigger brings.
Set<(UnitType, String?)> _unitsOf(Scenario mission, Objectives objectives, String side) => {
      for (final s in (mission.start as PlacedStart).sides)
        if (s.seat.id == side)
          for (final piece in s.pieces)
            if (piece.unit case final type?) (type, piece.tag),
      for (final trigger in objectives.allTriggers)
        for (final effect in trigger.then)
          if (effect is Brings && effect.side == side)
            for (final (type, _, _) in effect.units)
              (type, switch (effect) { Spawn(:final tag) => tag, SpawnAboard(:final boatTag) => boatTag, _ => null }),
      for (final trigger in objectives.allTriggers)
        for (final effect in trigger.then)
          if (effect is SpawnAboard && effect.side == side)
            for (final type in effect.cargo) (type, effect.tag),
    };

/// Every condition the mission writes down.
Iterable<Condition> _conditions(Objectives mission) => [
      for (final stage in mission.stages)
        for (final goal in stage.goals) goal.when,
      for (final trigger in mission.allTriggers) trigger.when,
      for (final order in mission.orders) ...[if (order.when != null) order.when!, if (order.until != null) order.until!],
      ...mission.defeat,
      for (final star in mission.stars) star.when,
      for (final hint in mission.hints) ...[hint.when, if (hint.done != null) hint.done!],
      for (final notice in mission.notices) notice.when,
    ];

/// The ids of the triggers [condition] asks about.
Iterable<String> _named(Condition condition) => switch (condition) {
      Fired(:final trigger) || Announced(:final trigger) => [trigger],
      Not(:final of) => _named(of),
      AllOf(:final of) || AnyOf(:final of) => of.expand(_named),
      Lasting(when: final held, :final paused) => [..._named(held), if (paused != null) ..._named(paused)],
      _ => const [],
    };

/// The tiles from the side [faction] to the nearest unit at war with it, or null.
int? _nearestEnemy(GameState state, String faction) {
  final me = state.scenario!.factionOf.entries.firstWhere((e) => e.value == faction).key;
  int? nearest;
  for (final enemy in state.units) {
    if (enemy.ownerID == me || !DiplomacyRules.atWar(state, me, enemy.ownerID)) continue;
    for (final own in state.units) {
      if (own.ownerID != me) continue;
      final d = own.position.manhattanDistance(enemy.position);
      if (nearest == null || d < nearest) nearest = d;
    }
  }
  return nearest;
}
