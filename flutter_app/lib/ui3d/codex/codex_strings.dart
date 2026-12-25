// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import 'codex_section.dart';

/// The words of the encyclopedia's window and of its lists, from the
/// translations file. A page asks `context.t` for its own words, in the
/// section of its tab (`codexUnits`, `codexBuildings`, …).
class CodexStrings {
  final BuildContext context;
  const CodexStrings(this.context);

  static CodexStrings of(BuildContext context) => CodexStrings(context);

  // The window.
  String get title => context.t('encyclopedia:title');
  String get searchHint => context.t('encyclopedia:searchHint');
  String get all => context.t('encyclopedia:all');
  String get nothingFound => context.t('encyclopedia:nothingFound');
  String get available => context.t('encyclopedia:available');
  String get locked => context.t('encyclopedia:locked');
  String get closedInMission => context.t('engineActionError:missionLocked');
  String needsResearch(String tech) => context.t('encyclopedia:needsResearch', args: {'tech': tech});
  String roleWithRange(String role, int tiles) =>
      context.t('encyclopedia:roleWithRange', args: {'role': role, 'range': tiles});

  String tab(CodexTab tab) => context.t(switch (tab) {
        CodexTab.start => 'codexStart:tab',
        CodexTab.units => 'codexUnits:tab',
        CodexTab.buildings => 'codexBuildings:tab',
        CodexTab.research => 'codexResearch:tab',
        CodexTab.scenarios => 'codexScenarios:tab',
        CodexTab.rules => 'codexRules:tab',
      });

  String unitGroup(UnitGroup group) => context.t('codexUnits:group.${group.name}');

  // What the engine and the scenarios name.
  String era(int era) => context.t('encyclopedia:era',
      args: {'roman': EraRules.romanOf(era), 'name': EraRules.info(era).nameIn(context)});
  String unitName(UnitType type) => type.nameIn(context);
  String unitText(UnitType type) => type.descriptionIn(context);
  String roleName(CombatRole role) => role.nameIn(context);
  String buildingName(BuildingType type) => type.nameIn(context);
  String buildingText(BuildingType type) => type.descriptionIn(context);
  String techName(Technology tech) => tech.nameIn(context);
  String techText(Technology tech) => tech.descriptionIn(context);
  String scenarioName(Scenario scenario) => scenario.titleIn(context);
  String scenarioText(Scenario scenario) => scenario.blurbIn(context);
}
