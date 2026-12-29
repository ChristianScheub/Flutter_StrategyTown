import 'package:game_core/ai_support.dart';

/// A ring of walls round a group of cities that was found closed.
class ClosedRing {
  /// The cities inside, by id.
  final List<String> cities;

  /// The radius kept inside for each of them when the ring was planned
  /// (see `RingPlan.interiors`).
  final Map<String, int> interiors;

  const ClosedRing(this.cities, this.interiors);
}

/// What the turtle remembers about its walls between turns. It can be rebuilt
/// from the game (the walls stand in the state), so losing it only costs
/// a little time.
class FortMemory {
  /// The cities a ring is being built for (by id), empty without a job.
  List<String> job = const [];

  /// The tiles of that ring and the round it was planned.
  List<Position> plan = const [];
  Map<String, int> interiors = const {};
  int planTurn = -1000;

  /// The rings known to be closed, by the id of their first city.
  final Map<String, ClosedRing> closed = {};

  /// A city that could not be walled in (no ring, or a dear one) is left
  /// alone until this round.
  final Map<String, int> failedUntil = {};

  /// A tile an architect could not build on is left out of the plan until this round.
  final Map<Position, int> blockedUntil = {};

  /// The architects that work on the walls and the tile each one heads for;
  /// they keep their job from round to round.
  final Set<String> crew = {};
  final Map<String, Position> site = {};

  /// How far each architect was from its tile and how many rounds in a row
  /// it has got no nearer.
  final Map<String, int> lastDistance = {};
  final Map<String, int> noProgress = {};

  /// The round the closed rings were last looked at, and the towers behind them.
  int checkTurn = -1000;
  int towerTurn = -1000;
}
