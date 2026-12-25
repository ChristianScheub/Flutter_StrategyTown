// The mission Waterloo, which is not in the campaign list yet, at its end.
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/napoleon/n10.dart';

void registerWaterloo() {
  ObjectiveLibrary.register(napoleonWaterloo.id, napoleonWaterloo.objectives!);
  final start = napoleonWaterloo.start as PlacedStart;
  Maps.register(start.mapId, SketchWorld(start.rows));
}

/// The Emperor is at the inn in round 31: the army is saved.
GameState waterlooSaved() {
  registerWaterloo();
  final s = ScenarioStart.build(napoleonWaterloo.resolve(const GameSetup()), worldSeed: 1).state;
  final progress = s.scenario!.objectives!;
  // The Emperor and the fighters of the army stand on the road at the inn.
  final army = {...?progress.tags['army'], ...?progress.tags['emperor']};
  var i = 0;
  return s.copyWith(
      units: [
        for (final u in s.units)
          if (army.contains(u.id)) u.copyWith(position: Position(x: 1 + i % 6, y: 13 + i++ ~/ 6)) else u,
      ],
      turn: 31,
      scenario: s.scenario!.withObjectives(progress.copyWith(stage: 'home', verdict: const Verdict(won: true, stars: 3, round: 31))));
}
