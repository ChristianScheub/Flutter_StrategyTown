import 'package:game_core/game_core.dart';

/// Which units can get one order together although they stand on different
/// tiles or are of different kinds ("Add all"). Like troops, such a group
/// exists only in the interface: its orders are given as the game's own
/// single-unit commands.
abstract final class Gather {
  /// How far the next unit of a chain may stand, in steps along the grid.
  static const reach = 2;

  /// Whether [unit] can be part of a group of [player]: a fighter on the
  /// ground or on the water that can still do something this turn. A group is
  /// of one of the two ([naval]; null: either): they share no tiles, and a
  /// tap on a ship of one's own boards it.
  static bool canJoin(GameState state, Unit unit, String player, {bool? naval}) =>
      unit.ownerID == player &&
      (naval == null || unit.isNaval == naval) &&
      unit.isCombatUnit &&
      !unit.spec.nuclearBlast &&
      !unit.spec.expendable &&
      !AirBases.isBased(unit) &&
      !state.isEmbarked(unit.id) &&
      (unit.canAct || unit.canMove);

  /// The units on [at] that can be part of a group, in a fixed order.
  static List<Unit> at(GameState state, Position at, String player, {bool naval = false}) => [
        for (final i in CombatRules.unitPlacesAt(state.units, at.x, at.y) ?? const <int>[])
          if (canJoin(state, state.units[i], player, naval: naval)) state.units[i],
      ]..sort((a, b) => a.id.compareTo(b.id));

  /// The tiles with units that can join which stand together with [start]:
  /// each at most [reach] steps from the next one. [start] is always one of
  /// them.
  static Set<Position> together(GameState state, Position start, String player, {bool naval = false}) {
    final open = <Position>{
      for (final u in state.units)
        if (canJoin(state, u, player, naval: naval)) u.position,
    }..remove(start);
    final found = <Position>{start};
    var edge = [start];
    while (edge.isNotEmpty) {
      final next = [
        for (final p in open)
          if (edge.any((q) => p.manhattanDistance(q) <= reach)) p,
      ];
      open.removeAll(next);
      found.addAll(next);
      edge = next;
    }
    return found;
  }

  /// What "Add all" takes from [tiles]: every unit that can join, except those
  /// with an order of their own ([busy]) and those that hold one of my cities
  /// (both can still be added by hand).
  static List<Unit> all(GameState state, Set<Position> tiles, String player, bool Function(String id) busy,
      {bool naval = false}) {
    final cities = _myCities(state, player);
    return [
      for (final p in tiles)
        if (!cities.contains(p))
          for (final u in at(state, p, player, naval: naval))
            if (!busy(u.id)) u,
    ];
  }

  /// My cities that [before] had a fighter of mine in and [after] has none.
  static List<Building> citiesLeft(GameState before, GameState after, String player) {
    bool held(GameState s, Position p) =>
        s.units.any((u) => u.position == p && u.ownerID == player && u.isCombatUnit && !s.isEmbarked(u.id));
    return [
      for (final b in before.buildings)
        if (b.type == BuildingType.cityCenter &&
            b.ownerID == player &&
            held(before, b.position) &&
            !held(after, b.position))
          b,
    ];
  }

  static Set<Position> _myCities(GameState state, String player) => {
        for (final b in state.buildings)
          if (b.type == BuildingType.cityCenter && b.ownerID == player) b.position,
      };
}

/// A group's move to one tile: each unit that can get there this turn goes,
/// one after the other, onto a ship of its owner where one waits there.
class GroupMove {
  /// The units that arrive (or board), in order.
  final List<Unit> movers;

  /// The orders that take them there, one for each of [movers].
  final List<GameCommand> commands;

  /// The game after those orders.
  final GameState result;

  const GroupMove._(this.movers, this.commands, this.result);

  static GroupMove plan(GameState state, List<Unit> units, Position to) {
    var s = state;
    final movers = <Unit>[];
    final commands = <GameCommand>[];
    for (final unit in units) {
      final now = GameState.unitById(s.units, unit.id);
      if (now == null || now.position == to) continue;
      final boat = MovementRules.boardableBoat(s, now, to);
      final GameCommand command;
      if (boat != null) {
        command = Embark(now.ownerID, now.id, boat.id);
      } else if (MovementRules.isValidMove(s, now, to)) {
        command = MoveUnit(now.ownerID, now.id, to, covert: MovementRules.continuesCovertly(s, now));
      } else {
        continue;
      }
      final r = executeCommand(s, command);
      if (!r.ok) continue;
      s = r.state;
      movers.add(unit);
      commands.add(command);
    }
    return GroupMove._(movers, commands, s);
  }
}
