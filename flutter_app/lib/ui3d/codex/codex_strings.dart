// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/building_info.dart';
import 'codex_section.dart';

/// Every text the encyclopedia shows, in this one file, so that the translation
/// of the game changes the bodies here and nothing else of the encyclopedia.
/// Read it with [of], never as a constant: the language is that of a context.
class CodexStrings {
  const CodexStrings();

  static CodexStrings of(BuildContext context) => const CodexStrings();

  // The window.
  String get title => 'Encyclopedia';
  String get searchHint => 'Search everything…';
  String get all => 'All';
  String get nothingFound => 'Nothing found.';
  String get available => 'Available to you';
  String get locked => 'Not researched yet';
  String needsResearch(String tech) => 'Needs research: $tech';
  String roleWithRange(String role, int tiles) => '$role · range $tiles';

  String tab(CodexTab tab) => switch (tab) {
        CodexTab.units => 'Units',
        CodexTab.buildings => 'Buildings',
        CodexTab.research => 'Research',
        CodexTab.scenarios => 'Scenarios',
        CodexTab.rules => 'Rules',
      };

  String unitGroup(UnitGroup group) => switch (group) {
        UnitGroup.civilian => 'Civilian',
        UnitGroup.infantry => 'Infantry',
        UnitGroup.ranged => 'Ranged',
        UnitGroup.cavalry => 'Cavalry',
        UnitGroup.siege => 'Siege',
        UnitGroup.armour => 'Armour',
        UnitGroup.navy => 'Navy',
        UnitGroup.air => 'Air',
        UnitGroup.missiles => 'Missiles',
        UnitGroup.covert => 'Covert',
      };

  // Names and texts that the game's data already has.
  String era(int era) => '${EraRules.romanOf(era)} ${EraRules.nameOf(era)}';
  String unitName(UnitType type) => UnitSpecs.of(type).name;
  String roleName(CombatRole role) => role.label;
  String buildingName(BuildingType type) => BuildingSpecs.of(type).name;
  String buildingText(BuildingType type) => BuildingInfo.role(type);
  String techName(Technology tech) => tech.name;
  String techText(Technology tech) => tech.description;
  String scenarioName(Scenario scenario) => scenario.title;
  String scenarioText(Scenario scenario) => scenario.blurb;
}
