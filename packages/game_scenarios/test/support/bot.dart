import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Plays a mission as a player would, command by command: the proof that it can be won.
class Bot {
  Bot(String id, {int worldSeed = 1}) : this.of(Campaign.byId(id)!, worldSeed: worldSeed);

  /// Plays [mission], which need not be in the campaign's list.
  Bot.of(Scenario mission, {int worldSeed = 1})
      : state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: worldSeed).state;

  /// For a mission that is not in the campaign list yet.
  Bot.of(Scenario mission, {int worldSeed = 1})
      : state = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: worldSeed).state;

  GameState state;
  final orchestrator = TurnOrchestrator();
  String get me => ScenarioStart.humanId;
  Verdict? get verdict => state.scenario!.objectives!.verdict;

  bool run(GameCommand command) {
    final result = executeCommand(state, command);
    if (result.ok) state = result.state;
    return result.ok;
  }

  List<Unit> mine([UnitType? type]) => [for (final u in state.units) if (u.ownerID == me && (type == null || u.type == type)) u];
  List<Building> built(BuildingType type) => [for (final b in state.buildings) if (b.ownerID == me && b.type == type) b];
  Unit? unit(String id) => state.units.where((u) => u.id == id).firstOrNull;

  static int distance(Position a, Position b) => (a.x - b.x).abs() + (a.y - b.y).abs();

  /// Moves [id] as far towards [target] (or a tile beside it) as this turn reaches.
  void march(String id, Position target) {
    final u = unit(id);
    if (u == null || u.position == target) return;
    var path = PathFinder.path(state, u, target);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)]) {
      path ??= PathFinder.path(state, u, Position(x: target.x + dx, y: target.y + dy));
    }
    if (path == null) return;
    for (var i = path.length - 1; i >= 0; i--) {
      if (run(MoveUnit(me, id, path[i]))) return;
    }
  }

  /// Every fighter of [group] attacks what it can reach, weakest first.
  void strike([Iterable<String>? group]) {
    for (final id in group ?? [for (final u in mine()) if (u.isCombatUnit) u.id]) {
      for (var shot = 0; shot < 4; shot++) {
        final u = unit(id);
        if (u == null) break;
        final targets = [
          for (final o in state.units) if (o.ownerID != me && distance(o.position, u.position) <= 4) (o.position, o.currentHealth),
          for (final b in state.buildings) if (b.ownerID != me && distance(b.position, u.position) <= 4) (b.position, 1000 + b.currentHealth),
        ]..sort((a, b) => a.$2.compareTo(b.$2));
        if (!targets.any((t) => run(Attack(me, id, t.$1)))) break;
      }
    }
  }

  /// Sends [group] to the place and lets it fight on the way.
  void assault(Iterable<String> group, Position place) {
    strike(group);
    for (final id in group) {
      march(id, place);
    }
    strike(group);
  }

  void train(UnitType type) {
    for (final b in [...built(BuildingType.barracks), ...built(BuildingType.cityCenter)]) {
      if (run(TrainUnit(me, b.id, type))) return;
    }
  }

  /// Plays round after round until the mission is decided or [rounds] have passed.
  Verdict? play(void Function(Bot bot) policy, {int rounds = 80}) {
    for (var i = 0; i < rounds && !state.isGameOver; i++) {
      policy(this);
      if (state.isGameOver) break;
      state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    }
    return verdict;
  }
}
