// Pictures of the city templates (choice, preview map, lines): runs only with
// --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/pr-screenshots/city-templates
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/city_template.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/city_template_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/plan_panel.dart';
import 'package:flutter_city_frontend/widgets/architect_autopilot_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');
const me = 'ai_player_1';

/// A tall phone, for the whole list of a template.
const phoneTall = Size(390, 1500);

/// A city founded for a picture on a free site of the played game.
class Town {
  final GameState state;
  final String cityId;
  Town(this.state, this.cityId);
}

Town found(GameState base, CityTemplate template, {int level = 5}) {
  final home = [for (final c in CityArea.of(base).cities) if (c.ownerID == me) c.position];
  Town? best;
  var bestScore = -1 << 30;
  for (var dx = -40; dx <= 40; dx++) {
    for (var dy = -40; dy <= 40; dy++) {
      final at = Position(x: home.first.x + dx, y: home.first.y + dy);
      if (!base.map.isValidPosition(at) || BuildRules.citySiteError(base, me, at) != null) continue;
      if (home.any((p) => p.manhattanDistance(at) < 9)) continue;
      if (CityArea.of(base).cities.any((c) => c.position.manhattanDistance(at) < 9)) continue;
      // Cheap look at the ground before the city is made.
      var wheat = 0, wood = 0, stones = 0, coast = 0, free = 0;
      for (var x = -4; x <= 4; x++) {
        for (var y = -4; y <= 4; y++) {
          final d = x.abs() + y.abs();
          final p = Position(x: at.x + x, y: at.y + y);
          if (d > 4 || !base.map.isValidPosition(p)) continue;
          final t = base.map.getTile(p);
          if (t.resourceType == ResourceType.food) wheat++;
          if (t.resourceType == ResourceType.wood) wood++;
          if (t.resourceType == ResourceType.stone) stones++;
          if (d <= 3 && t.canBuildOn) free++;
          if (d <= 3 && t.canBuildOn && BuildRules.touchesWater(base, p)) coast++;
        }
      }
      final score = template == CityTemplate.harbour
          ? (coast == 0 ? -1000 : 100 + (coast > 6 ? 6 : coast) * 5 + free)
          : free + (wheat > 0 ? 8 : 0) + (wood > 0 ? 8 : 0) + (stones > 0 ? 8 : 0);
      if (score <= bestScore) continue;
      var city = Building.create(BuildingType.cityCenter, at, ownerID: me);
      city = city.copyWith(level: level);
      final s = base.copyWith(
          map: base.map.withTile(base.map.getTile(at).copyWith(hasBuilding: true)),
          buildings: [...base.buildings, city]);
      bestScore = score;
      best = Town(s, city.id);
    }
  }
  return best!;
}

/// What the workers of a city would have built: a farm, a camp and a mine in
/// its countryside.
Town withProducers(Town town) {
  var s = town.state;
  final area = CityArea.of(s);
  final city = area.cities.firstWhere((c) => c.id == town.cityId);
  for (final (type, resource) in const [
    (BuildingType.farm, ResourceType.food),
    (BuildingType.lumberCamp, ResourceType.wood),
    (BuildingType.mine, ResourceType.stone),
  ]) {
    Position? best;
    for (var d = 1; d <= 5 && best == null; d++) {
      for (var x = -d; x <= d && best == null; x++) {
        for (final y in {d - x.abs(), x.abs() - d}) {
          final p = Position(x: city.position.x + x, y: city.position.y + y);
          if (!s.map.isValidPosition(p)) continue;
          final t = s.map.getTile(p);
          if (t.resourceType == resource && !t.hasBuilding && s.getBuildingAt(p) == null && area.cityAt(p) == null) {
            best = p;
            break;
          }
        }
      }
    }
    if (best == null) continue;
    s = s.copyWith(
        map: s.map.withTile(s.map.getTile(best).copyWith(hasBuilding: true)),
        buildings: [...s.buildings, Building.create(type, best, ownerID: me)]);
  }
  return Town(s, town.cityId);
}

/// Only what the templates need is researched, so the city is drawn in an
/// early era.
const needed = {'milling', 'sawmilling', 'quarrying', 'trade', 'seafaring', 'fortification'};

GameState researched(GameState s, {Set<String> missing = const {}}) {
  final r = s.researchOf(me);
  return s.copyWith(research: {
    ...s.research,
    me: r.copyWith(completed: needed.difference(missing), active: const {}),
  });
}

void main() {
  late GameState base;
  late Map<CityTemplate, Town> towns;

  setUpAll(() async {
    if (!enabled) return;
    await loadFonts();
    base = withHuman(playedGame(seed: 5, rounds: 45), me);
    base = base.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 30000)}));
    // Only what the player owns matters to the plans; the landmarks of the played game would take the places.
    base = base.copyWith(
        buildings: [for (final b in base.buildings) if (b.ownerID != me || !landmarkTypes.contains(b.type)) b]);
    final clean = base.copyWith(buildings: [
      for (final b in base.buildings)
        if (b.ownerID != me ||
            b.type == BuildingType.cityCenter ||
            b.type == BuildingType.farm ||
            b.type == BuildingType.lumberCamp ||
            b.type == BuildingType.mine)
          b,
    ]);
    towns = {
      CityTemplate.economy: withProducers(found(researched(clean), CityTemplate.economy)),
      CityTemplate.research: found(researched(clean), CityTemplate.research),
      // Anti-air is not researched: the flak tower waits.
      CityTemplate.frontier: found(researched(clean), CityTemplate.frontier),
      CityTemplate.harbour: found(researched(clean), CityTemplate.harbour),
    };
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state, Widget window,
      {Size size = phone, double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    useSize(tester, size);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final theme = AppTheme.lightTheme;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(
        theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamilyFallback: const ['NotoColorEmoji', 'DejaVuSans'])),
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
                child: TextButton(onPressed: () => HudWindow.show(context, window), child: const Text('open'))),
          ),
        ),
      )),
    ));
    await tester.tap(find.text('open'));
    await settle(tester, frames: 6);
    return c;
  }

  Future<void> close(WidgetTester tester) async => tester.pumpWidget(const SizedBox());

  for (final (i, template) in CityTemplate.values.indexed) {
    shotTest('template ${template.name}', (tester) async {
      final town = towns[template]!;
      final c = await open(tester, town.state, CityTemplateWindow(cityId: town.cityId));
      await tester.ensureVisible(find.byKey(ValueKey('template-${template.name}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('template-${template.name}')));
      await settle(tester, frames: 30);
      // Looking does not choose.
      expect(c.read(architectAutopilotProvider).settings.templates, isEmpty);
      await shoot(tester, '0${i + 1}-${template.name}-phone');
      useSize(tester, phoneTall);
      await settle(tester, frames: 30);
      await shoot(tester, '0${i + 1}-${template.name}-phone-full');
      useSize(tester, phone);
      await settle(tester, frames: 10);
      await tester.tap(find.byKey(const ValueKey('templateModeNow')));
      await settle(tester, frames: 30);
      if (template == CityTemplate.research) await shoot(tester, '0${i + 1}-${template.name}-now-phone');
      await tester.tap(find.byKey(const ValueKey('templateModeWith')));
      await settle(tester, frames: 30);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('templateLine-3')), 80,
          scrollable: find.descendant(of: find.byKey(const ValueKey('templateList')), matching: find.byType(Scrollable)).first);
      await settle(tester, frames: 4);
      await tester.tap(find.byKey(const ValueKey('templateLine-3')));
      await settle(tester, frames: 30);
      if (template == CityTemplate.research) await shoot(tester, '0${i + 1}-${template.name}-line-phone');
      await tester.tap(find.byKey(const ValueKey('templateUse')));
      await settle(tester, frames: 6);
      expect(c.read(architectAutopilotProvider).settings.templates[town.cityId], template);
      await close(tester);
    });
  }

  shotTest('waiting city', (tester) async {
    final town = found(researched(base, missing: {'milling', 'sawmilling', 'quarrying', 'trade'}), CityTemplate.economy,
        level: 2);
    final c = await open(tester, town.state, CityTemplateWindow(cityId: town.cityId), size: phoneTall);
    c.read(architectAutopilotProvider).update(
        c.read(architectAutopilotProvider).settings.withTemplate(town.cityId, CityTemplate.economy));
    await settle(tester, frames: 30);
    await shoot(tester, '05-waiting-economy-phone-full');
    await close(tester);
  });

  shotTest('there, planned and not possible', (tester) async {
    var town = found(researched(base), CityTemplate.economy);
    var s = town.state;
    final city = CityArea.of(s).cities.firstWhere((c) => c.id == town.cityId);
    // A granary elsewhere, a housing that stands here already and a market the player planned.
    final other = CityArea.of(s).cities.firstWhere((c) => c.ownerID == me && c.id != town.cityId);
    final free = CityArea.of(s).freeSitesOf(s, other.id).first;
    final here = CityArea.of(s).freeSitesOf(s, town.cityId)
        .firstWhere((p) => p.manhattanDistance(city.position) == 1);
    for (final (type, at) in [(BuildingType.granary, free), (BuildingType.housing, here)]) {
      s = s.copyWith(
          map: s.map.withTile(s.map.getTile(at).copyWith(hasBuilding: true)),
          buildings: [...s.buildings, Building.create(type, at, ownerID: me)]);
    }
    final c = await open(tester, s, CityTemplateWindow(cityId: town.cityId), size: phoneTall);
    final runner = c.read(architectAutopilotProvider);
    runner.add(town.cityId, BuildingType.market);
    runner.update(runner.settings.withTemplate(town.cityId, CityTemplate.economy));
    await settle(tester, frames: 30);
    await shoot(tester, '10-there-planned-not-possible-phone-full');
    await close(tester);
  });

  shotTest('no template and large text', (tester) async {
    final town = towns[CityTemplate.research]!;
    await open(tester, town.state, CityTemplateWindow(cityId: town.cityId));
    await shoot(tester, '06-no-template-phone');
    await tester.tap(find.byKey(const ValueKey('template-research')));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    useSize(tester, const Size(360, 780));
    await settle(tester, frames: 30);
    await shoot(tester, '07-research-narrow-large-text');
    await close(tester);
  });

  shotTest('architect sheet and plan', (tester) async {
    final town = towns[CityTemplate.frontier]!;
    final c = await open(tester, town.state, const ArchitectAutopilotSheet(), size: const Size(390, 1100));
    final runner = c.read(architectAutopilotProvider);
    runner.update(runner.settings
        .withTemplate(town.cityId, CityTemplate.frontier)
        .copyWith(newCityTemplate: CityTemplate.economy));
    await settle(tester, frames: 6);
    await tester.scrollUntilVisible(find.byKey(ValueKey('architectTemplate-${town.cityId}')), 120,
        scrollable: find.byType(Scrollable).last);
    await settle(tester, frames: 6);
    await shoot(tester, '08-architects-sheet-phone');
    await close(tester);
    final p = await open(tester, town.state, PlanWindow(cityId: town.cityId));
    final r = p.read(architectAutopilotProvider);
    r.update(r.settings.withTemplate(town.cityId, CityTemplate.frontier));
    await settle(tester, frames: 6);
    await shoot(tester, '09-plan-window-phone');
    await close(tester);
  });
}
