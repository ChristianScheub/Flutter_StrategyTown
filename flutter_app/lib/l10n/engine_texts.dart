// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'app_texts.dart';

/// What the engine and the scenarios name, in the language of the app. The engine is pure Dart and keeps its English
/// names (saves, logs and the backend use them); the app looks each value up by its id in the translations file.
extension AiDifficultyTexts on AiDifficulty {
  String nameIn(BuildContext context) => context.t('difficulty:$name.name');
}

extension CitySpacingTexts on CitySpacing {
  String nameIn(BuildContext context) => context.t('citySpacing:$name');
}

extension StartDistanceTexts on StartDistance {
  String nameIn(BuildContext context) => context.t('startDistance:$name');
}

extension WorldStyleTexts on WorldStyle {
  String nameIn(BuildContext context) => context.t('worldStyle:$name');
}

extension EventFrequencyTexts on EventFrequency {
  String nameIn(BuildContext context) => context.t('eventFrequency:$name.name');
  String descriptionIn(BuildContext context) => context.t('eventFrequency:$name.description');
}

extension ScenarioTexts on Scenario {
  String titleIn(BuildContext context) => context.t('scenario:$id.title', fallback: title);
  String blurbIn(BuildContext context) => context.t('scenario:$id.blurb', fallback: blurb);
  String groupIn(BuildContext context) => context.t('scenario:$id.group', fallback: group);
  String factionNameIn(BuildContext context, Faction faction) => context.t('faction:$id.${faction.id}', fallback: faction.name);

  /// The word for [count] of the scenario's factions ("country", "countries").
  String factionNounIn(BuildContext context, int count) =>
      context.t('noun:$factionNoun', count: count, fallback: count == 1 ? factionNoun : factionNounPlural);
}
