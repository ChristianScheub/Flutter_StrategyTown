import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/l10n/engine_texts.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/codex/sections/places_map.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import 'era_world.dart';

const _phone = Size(390, 844), _desk = Size(1440, 900);

/// The building, research and scenario pages of the encyclopedia.
void main() {
  final state = eraWorld();

  Future<void> pumpAt(WidgetTester tester, Size size, CodexRef ref) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData()), home: CodexWindow(key: ValueKey('$size $ref'), state: state, initial: ref)));
    await tester.pumpAndSettle();
  }

  Finder page(CodexRef ref) => find.byKey(ValueKey('codex-page-$ref'));

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('a building page shows what it trains and leads to the unit', (tester) async {
    await pumpAt(tester, _phone, CodexRef.building(BuildingType.barracks));
    expect(find.text('Up to level ${maxBuildingLevels[BuildingType.barracks]}'), findsOneWidget);
    expect(find.text('Level 3'), findsWidgets, reason: 'the levels and the knight');
    await tapKey(tester, 'codex-show-all');
    expect(find.byKey(const ValueKey('codex-trains-knight')), findsOneWidget);
    await tapKey(tester, 'codex-trains-knight');
    expect(page(CodexRef.unit(UnitType.knight)), findsOneWidget);
  });

  testWidgets('a city trains the later infantry only with the technology of the mercenaries', (tester) async {
    Future<String> count(Set<String> techs) async {
      tester.view.physicalSize = _phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final me = state.currentPlayerId;
      await tester.pumpWidget(MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: CodexWindow(
              key: ValueKey(techs.length),
              state: state.copyWith(research: {...state.research, me: PlayerResearch(completed: techs)}),
              initial: CodexRef.building(BuildingType.cityCenter))));
      await tester.pumpAndSettle();
      return tester.widget<Text>(find.textContaining(RegExp(r'^\d+ of \d+ unlocked$', caseSensitive: false)).first).data!;
    }

    final none = await count({}), powder = await count({'gunpowder'}), both = await count({'gunpowder', 'mercenaries'});
    expect(powder, none, reason: 'gunpowder alone opens nothing in the city');
    expect(both, isNot(none));
  });

  testWidgets('a unit page says which technology the city needs', (tester) async {
    await pumpAt(tester, _phone, CodexRef.unit(UnitType.musketeer));
    final city = BuildingType.cityCenter.nameIn(null), tech = techNameIn(null, 'mercenaries');
    expect(find.text('$city (with $tech)'), findsOneWidget);
  });

  testWidgets('a building no unit can build does not say the player can build it', (tester) async {
    expect(CodexBuildings.builderOf(BuildingType.warehouse), isNull);
    await pumpAt(tester, _phone, CodexRef.building(BuildingType.warehouse));
    expect(find.text('You can build it'), findsNothing);
  });

  testWidgets('a building page links its research and its builder', (tester) async {
    await pumpAt(tester, _desk, CodexRef.building(BuildingType.sawmill));
    await tapKey(tester, 'codex-needs-tech');
    expect(page(const CodexRef.tech('sawmilling')), findsOneWidget);
    await tapKey(tester, 'codex-unlocks-sawmill');
    await tapKey(tester, 'codex-builder');
    expect(page(CodexRef.unit(UnitType.architect)), findsOneWidget);
  });

  testWidgets('a research page shows cost and time and leads on', (tester) async {
    final tech = TechTree.standard.byId('artillery')!;
    await pumpAt(tester, _phone, CodexRef.tech(tech.id));
    expect(find.text('${tech.turns} rounds'), findsOneWidget);
    await tapKey(tester, 'codex-tech-${tech.requires.first}');
    expect(page(CodexRef.tech(tech.requires.first)), findsOneWidget);
  });

  testWidgets('a scenario page draws its map and lists every side', (tester) async {
    for (final scenario in ScenarioCatalog.all) {
      final start = scenario.start as SiteStart;
      final sides = CodexScenarios.factionsOf(start, Maps.layerOf(start.regions));
      for (final size in [_phone, _desk]) {
        await pumpAt(tester, size, CodexRef.scenario(scenario.id));
        expect(find.byKey(const ValueKey('codex-scenario-map')), findsOneWidget);
        expect(find.byType(ScenarioMap), findsOneWidget);
        final capital = sides.last;
        final context = tester.element(find.byType(ScenarioMap));
        expect(find.text(context.t('faction:${scenario.id}.${capital.faction.id}')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('every number of a level and every branch has its words', (tester) async {
    await pumpAt(tester, _phone, CodexRef.building(BuildingType.farm));
    final context = tester.element(find.byType(CodexWindow));
    for (final stat in LevelStat.values) {
      expect(context.t('codexBuildings:stat.${stat.name}', count: 2, args: {'value': 2}), contains('2'),
          reason: stat.name);
    }
    for (final branch in TechBranch.values) {
      expect(context.t('codexResearch:branch.${branch.name}'), isNot(contains('branch')), reason: branch.name);
    }
    final texts = (jsonDecode(File(AppTexts.asset).readAsStringSync()) as Map<String, dynamic>)['en']
        ['building'] as Map<String, dynamic>;
    for (final type in BuildingType.values) {
      expect((texts[BuildingSpecs.of(type).textKey] as Map)['details'], isNotEmpty, reason: type.name);
    }
  });

  testWidgets('no placeholder or key is left open on any building page', (tester) async {
    for (final type in BuildingType.values) {
      await pumpAt(tester, _phone, CodexRef.building(type));
      expect(find.textContaining('{{'), findsNothing, reason: type.name);
      expect(find.textContaining('building:'), findsNothing, reason: type.name);
      expect(tester.takeException(), isNull, reason: type.name);
    }
  });

  testWidgets('without a running game every page works and says nothing about the player', (tester) async {
    final refs = [
      for (final type in BuildingType.values) CodexRef.building(type),
      for (final tech in TechTree.standard.technologies) CodexRef.tech(tech.id),
      for (final scenario in ScenarioCatalog.all) CodexRef.scenario(scenario.id),
    ];
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in [_phone, _desk]) {
      tester.view.physicalSize = size;
      for (final ref in refs) {
        await tester.pumpWidget(
            MaterialApp(theme: HudStyle.theme(ThemeData()), home: CodexWindow(key: ValueKey('$size $ref'), initial: ref)));
        await tester.pumpAndSettle();
        expect(page(ref), findsOneWidget, reason: '$ref at $size');
        expect(tester.takeException(), isNull, reason: '$ref at $size');
        for (final words in ['You can', 'unlocked', 'for you', 'Researched', 'Needs research:', 'first', 'open yet']) {
          expect(find.descendant(of: page(ref), matching: find.textContaining(RegExp('^$words|$words\$'))), findsNothing,
              reason: '$ref: "$words"');
        }
        expect(find.byIcon(Icons.lock_outline), findsNothing, reason: '$ref');
      }
    }
  });
}
