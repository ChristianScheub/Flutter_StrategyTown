// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'app_texts.dart';

/// [key] in the language of [context], without one in the app's current language ([tr]); [fallback] where the file
/// has no entry.
String namedText(BuildContext? context, String key, String fallback, {int? count}) => context != null
    ? context.t(key, count: count, fallback: fallback)
    : tr(key, count: count, fallback: fallback);

/// [name] inside a sentence or behind a number: English writes it small ("500 wood"), German does not. The file says
/// which: "common:namesInSentence" is "lower" or anything else.
String inSentence(BuildContext? context, String name) =>
    namedText(context, 'common:namesInSentence', 'lower') == 'lower' ? name.toLowerCase() : name;

/// The name of era [number] ("Bronze Age").
String eraNameIn(BuildContext? context, int number) => namedText(context, 'era:$number', EraRules.nameOf(number));

/// The name of the technology with [id], the id itself for one the tree does not have.
String techNameIn(BuildContext? context, String id) => TechTree.standard.byId(id)?.nameIn(context) ?? id;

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

/// What a computer player of the free game is called, in the language of the app. The name is saved with the game, so
/// it keeps the language the game was started in.
String leaderNameOf(Leader leader) => namedText(null, 'leader:${leader.id}', leader.name);

/// The names of units, buildings, resources and technologies: the key is in the spec
/// (`textKey`), for a resource it is its name, for a technology the id. The test
/// `test/l10n/game_names_test.dart` fails for one without its entry.
///
/// A [count] other than one picks the plural ("name_plural": "Knights").
extension UnitTypeTexts on UnitType {
  String nameIn(BuildContext? context, {int? count}) {
    final spec = UnitSpecs.of(this);
    return namedText(context, 'unit:${spec.textKey}.name', spec.name, count: count);
  }

  /// A sentence about the unit ('' while the file has none).
  String descriptionIn(BuildContext context) => context.t('unit:${UnitSpecs.of(this).textKey}.description', fallback: '');
}

extension BuildingTypeTexts on BuildingType {
  String nameIn(BuildContext? context, {int? count}) {
    final spec = BuildingSpecs.of(this);
    return namedText(context, 'building:${spec.textKey}.name', spec.name, count: count);
  }

  /// What the building does, in a few words.
  String descriptionIn(BuildContext context) =>
      context.t('building:${BuildingSpecs.of(this).textKey}.description', fallback: '');
}

extension ResourceTypeTexts on ResourceType {
  /// "Wood".
  String nameIn(BuildContext? context) =>
      namedText(context, 'resource:$name.name', '${name[0].toUpperCase()}${name.substring(1)}');

  /// The name inside a sentence or behind a number ("wood").
  String wordIn(BuildContext? context) => inSentence(context, nameIn(context));
}

extension TechnologyTexts on Technology {
  String nameIn(BuildContext? context) => namedText(context, 'tech:$id.name', name);
  String descriptionIn(BuildContext context) => context.t('tech:$id.description', fallback: description);
}

extension CombatRoleTexts on CombatRole {
  String nameIn(BuildContext context) => context.t('role:$name', fallback: label);
}

extension EraTexts on EraInfo {
  String nameIn(BuildContext context) => context.t('era:$number', fallback: name);
}
