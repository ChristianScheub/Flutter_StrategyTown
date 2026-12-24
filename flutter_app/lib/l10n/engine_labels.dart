/// The engine's labels (army groups, fight preview lines, stealth, air bases, city ranks, AI levels, mastery) in the
/// language of the app. The engine keeps its English (saves, logs and the computer players use it); each helper here
/// rebuilds a label from the enum value or the numbers behind it and gives the engine's English, byte for byte, in
/// English and where the file lacks a key. The name of a rank is `rankLabel` (ui3d/hud/rank_widgets.dart).
library;

import 'package:game_core/game_core.dart';

import 'app_texts.dart';

/// [ArmyGroup.label].
String armyGroupName(ArmyGroup group) => tr('engineArmyGroup:${group.name}', fallback: group.label);

/// [BreakdownLine.label] of [line], a line of the fight preview [b].
String breakdownLabel(AttackBreakdown b, BreakdownLine line) {
  if (line.key == 'splash') return tr('combatVerdictText:alsoHits', count: b.splash.length, fallback: line.label);
  final id = switch (line.key) {
    'base' || 'defence' || 'era' || 'cap' || 'tech' || 'kind' || 'stealth' || 'sword' || 'laser' || 'interception' => line.key,
    'garrison' => switch (b.garrisonBuilding) {
        BuildingType.defensiveTower => 'garrisonTower',
        BuildingType.barracks => 'garrisonBarracks',
        BuildingType.wall => 'garrisonWall',
        _ => 'garrison',
      },
    'rank' => 'attackerRank.${b.attackerRank.name}',
    'defender_rank' => 'defenderRank.${b.defenderRank.name}',
    'defender_tech' => 'defenderTech',
    _ => null,
  };
  return id == null ? line.label : tr('engineBreakdown:$id', fallback: line.label);
}

/// [StealthInfo.mediumLabel].
String stealthMediumName(StealthMedium medium) =>
    tr('engineStealthMedium:${medium.name}', fallback: StealthInfo.mediumLabel(medium));

/// "submerged units within 3 tiles": what a detector finds of one medium, as a whole phrase per medium.
String stealthDetectText(StealthMedium medium, int range) => tr('engineStealthDetect:${medium.name}',
    args: {'range': range}, fallback: '${StealthInfo.mediumLabel(medium)} units within $range tiles');

/// [AirBase.text].
String airBaseText(AirBase base) => base.isCarrier
    ? tr('engineAirBase:carrier', count: base.distance, args: {'seat': '${base.seat}', 'seats': '${base.seats}'}, fallback: base.text)
    : tr('engineAirBase:airfield', count: base.distance, fallback: base.text);

/// A city's rank, [english] as [CityArea.rankOf] or [CityArea.rankIn] words it.
String cityRankText(String english) {
  final id = switch (english) {
    'Village' => 'village',
    'Town' => 'town',
    'City' => 'city',
    'Capital' => 'capital',
    'Village · Capital' => 'villageCapital',
    'Town · Capital' => 'townCapital',
    'City · Capital' => 'cityCapital',
    _ => null,
  };
  return id == null ? english : tr('engineCityRank:$id', fallback: english);
}

/// [AiDifficulty.description] (the name is `difficulty.nameIn(context)`, l10n/engine_texts.dart).
String aiDifficultyDescription(AiDifficulty level) => tr('engineAiDescription:${level.name}', fallback: level.description);

/// The level as a kind of player: "Hard AI", and "Adaptive AI" (whose label says it already) as it is.
String aiKindText(AiDifficulty level) =>
    tr('engineAiKind:${level.name}', fallback: level.label.endsWith('AI') ? level.label : '${level.label} AI');

/// The level on a chip: "AI: Medium", and "Adaptive AI" as it is.
String aiChipText(AiDifficulty level) =>
    tr('engineAiChip:${level.name}', fallback: level.label.endsWith('AI') ? level.label : 'AI: ${level.label}');

/// [MasteryLineInfo.name].
String masteryLineName(MasteryLine line) => tr('engineMasteryLine:${line.name}', fallback: MasteryRules.info(line).name);

/// [MasteryRules.effectText]: what [level] of [line] adds.
String masteryEffectText(MasteryLine line, int level) {
  final share = level > MasteryRules.mainLevels ? MasteryRules.perTailLevel : MasteryRules.perLevel;
  final id = line == MasteryLine.navy && level.isEven ? 'navyHangar' : line.name;
  return tr('engineMasteryEffect:$id', args: {'pc': '+${(share * 100).round()}%'}, fallback: MasteryRules.effectText(line, level));
}

/// "You have no infantry units yet ...": a whole sentence per line.
String masteryNoUnits(MasteryLine line) => tr('engineMasteryNoUnits:${line.name}',
    fallback: 'You have no ${MasteryRules.info(line).name.toLowerCase()} units yet: no effect until you train some.');

/// Why a command was refused, as a sentence for the player. The engine only has the identifier; every value of
/// [ActionError] has its text in the file (checked by test/l10n).
String actionErrorText(ActionError error) => tr('engineActionError:${error.name}', fallback: error.name);

/// [MasteryRules.reasonText]: why a level of [line] cannot be bought ([next] and [wait] as there).
String masteryReasonText(ActionError error, MasteryLine line, int? next, int wait) {
  final english = MasteryRules.reasonText(error, line, next, wait);
  String text(String id, {int? count, Map<String, Object> args = const {}}) =>
      tr('engineMasteryReason:$id', count: count, args: args, fallback: english);
  return switch (error) {
    // A line with a reason of its own (none at the moment) keeps the engine's words.
    ActionError.masteryLocked => MasteryRules.info(line).lockedReason == null ? text('notAvailable') : english,
    ActionError.masteryMaxLevel => text('highestLevel'),
    ActionError.masteryCapReached => text('capReached', args: {'era': EraRules.romanOf(MasteryRules.tierOf(next ?? MasteryRules.mainLevels))}),
    ActionError.masteryTailNeedsTen => text('tailNeedsTen', args: {'level': MasteryRules.mainLevels}),
    ActionError.masteryRunning => text('running'),
    ActionError.noLibrary => text('noLibrary'),
    ActionError.noUniversity => text('noUniversity'),
    ActionError.universityBusy => wait > 0 ? text('universityBusyWait', count: wait) : text('universityBusy'),
    ActionError.notEnoughResources => text('notEnoughResources'),
    _ => actionErrorText(error),
  };
}

/// [MasteryStatus.reason].
String? masteryReason(MasteryStatus status) {
  final blocker = status.blocker;
  return blocker == null ? null : masteryReasonText(blocker, status.line, status.nextLevel, status.waitRounds);
}
