import 'package:game_core/game_core.dart';

/// What the screens read of a great battle (a mission with a [Battle]): the act, the enemy army and why it fled.
class BattleView {
  BattleView._(this.state, this.mission, this.battle, this.progress);

  final GameState state;
  final Objectives mission;
  final Battle battle;
  final ObjectiveState progress;

  /// The acts are named in this order (`campaign:act.<name>`).
  static const List<String> actNames = ['deploy', 'battle', 'decision'];

  /// The view of [state]; null for every game that is no great battle.
  static BattleView? of(GameState? state) {
    final scenario = state?.scenario;
    final progress = scenario?.objectives;
    if (state == null || progress == null) return null;
    final mission = ObjectiveLibrary.of(scenario!.id);
    final battle = mission.battle;
    return battle == null ? null : BattleView._(state, mission, battle, progress);
  }

  String get id => state.scenario!.id;

  Stage get stage => mission.stages.firstWhere((s) => s.id == progress.stage);

  /// 1 for the first act.
  int get act => mission.stages.indexOf(stage) + 1;

  String get actName => actNames[(act - 1).clamp(0, actNames.length - 1)];

  /// The enemy's units as the army was placed, and those still there.
  int get total => [for (final g in battle.army) ...?progress.tags[g]].length;

  int get left {
    final ids = {for (final g in battle.army) ...?progress.tags[g]};
    return state.units.where((u) => ids.contains(u.id)).length;
  }

  bool get broken => battle.breaks != null && progress.fired.contains(battle.breaks);

  /// The army fled because its general fell (else: too few were left).
  bool get generalFell {
    final enemy = playerOfSide(ObjectiveView(state, progress, state.turn), battle.side);
    return (progress.lost[enemy]?[UnitType.commander.name] ?? 0) > 0;
  }

  /// The places of [goal] on the map. The goal to break the army points at its general where the player may see them
  /// (no fog of war).
  List<Position> placesOf(Goal goal) {
    if (!state.fogOfWar && battle.breaks != null && goal.when is Fired && (goal.when as Fired).trigger == battle.breaks) {
      final general = progress.tags[battle.general]?.toSet() ?? const <String>{};
      for (final u in state.units) {
        if (general.contains(u.id)) return [u.position];
      }
    }
    return battle.places[goal.id] ?? const [];
  }
}
