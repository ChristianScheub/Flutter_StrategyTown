import 'dart:convert';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Every unit, building, resource and technology has its texts in the translations file,
/// with the English name the game itself uses. A new one fails here until its
/// entry is there.
void main() {
  final en = (jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>)['en'] as Map<String, dynamic>;

  Object? text(String section, String key, [String? part]) {
    final entry = (en[section] as Map<String, dynamic>)[key];
    return part == null ? entry : (entry as Map<String, dynamic>?)?[part];
  }

  String add(String section, String key, String part) => 'add en.$section.$key.$part to ${AppTexts.asset}';

  test('every unit has its name', () {
    final keys = <String>{};
    for (final type in UnitType.values) {
      final spec = UnitSpecs.of(type);
      expect(text('unit', spec.textKey, 'name'), spec.name, reason: add('unit', spec.textKey, 'name'));
      expect(keys.add(spec.textKey), isTrue, reason: 'two units share the key ${spec.textKey}');
      expect(text('unit', spec.textKey, 'name_plural'), isNotEmpty, reason: add('unit', spec.textKey, 'name_plural'));
    }
  });

  test('every unit a player can have has its description', () {
    for (final type in UnitCatalog.units) {
      final key = UnitSpecs.of(type).textKey;
      expect(text('unit', key, 'description'), isNotEmpty, reason: add('unit', key, 'description'));
    }
  });

  test('every building has its name and description', () {
    final keys = <String>{};
    for (final type in BuildingType.values) {
      final spec = BuildingSpecs.of(type);
      expect(text('building', spec.textKey, 'name'), spec.name, reason: add('building', spec.textKey, 'name'));
      expect(text('building', spec.textKey, 'description'), isNotEmpty,
          reason: add('building', spec.textKey, 'description'));
      expect(keys.add(spec.textKey), isTrue, reason: 'two buildings share the key ${spec.textKey}');
      expect(text('building', spec.textKey, 'name_plural'), isNotEmpty,
          reason: add('building', spec.textKey, 'name_plural'));
    }
  });

  test('every resource has its name', () {
    for (final type in ResourceType.values) {
      expect(text('resource', type.name, 'name'), isNotEmpty, reason: add('resource', type.name, 'name'));
    }
  });

  test('every technology has its name and description', () {
    for (final tech in TechTree.standard.technologies) {
      expect(text('tech', tech.id, 'name'), tech.name, reason: add('tech', tech.id, 'name'));
      expect(text('tech', tech.id, 'description'), tech.description, reason: add('tech', tech.id, 'description'));
    }
  });

  test('every era, role, unit group and tab has its word', () {
    for (final era in EraRules.eras) {
      expect(text('era', '${era.number}'), era.name);
    }
    for (final role in CombatRole.values) {
      expect(text('role', role.name), role.label);
    }
    for (final group in UnitGroup.values) {
      expect(text('codexUnits', 'group', group.name), isNotEmpty, reason: group.name);
    }
    for (final tab in CodexTab.values) {
      final section = 'codex${tab.name[0].toUpperCase()}${tab.name.substring(1)}';
      expect(text(section, 'tab'), isNotEmpty, reason: section);
    }
  });
}
