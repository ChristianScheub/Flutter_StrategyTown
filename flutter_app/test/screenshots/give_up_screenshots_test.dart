// Pictures of giving up (docs/concept/capital 6.10): the button in the countdown box, the ways out, the question, the
// end with its way back, and the entry in the More window.
//
//   flutter test test/screenshots/give_up_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/concept/capital/screenshots
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

const me = 'ai_player_1', rival = 'ai_player_2';

void main() {
  late GameState hopeless;
  late CityCenter old;

  setUpAll(() async {
    if (!enabled) return;
    await loadFonts();
    GameRng.seed(5);
    var base = withHuman(playedGame(), me);
    old = base.buildings.whereType<CityCenter>().firstWhere((b) => b.id == base.capitals[me]);
    base = base.copyWith(diplomacy: base.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.war, since: base.turn)));
    final s = CombatRules.captureBuilding(base, old, rival);
    // A hopeless spot: two soldiers left, the workshops gone, the stores nearly empty, an army at the old capital.
    final home = s.buildings.whereType<CityCenter>().firstWhere((b) => b.ownerID == me);
    final mine = s.units.where((u) => u.ownerID == me && u.isCombatUnit).toList()
      ..sort((a, b) => a.position.distanceTo(home.position).compareTo(b.position.distanceTo(home.position)));
    final keep = {for (final u in mine.take(2)) u.id};
    final taken = {
      for (final u in s.units) '${u.position.x},${u.position.y}',
      for (final b in s.buildings) '${b.position.x},${b.position.y}',
    };
    final army = <Unit>[];
    for (var d = 1; d <= 3 && army.length < 7; d++) {
      for (var dx = -d; dx <= d && army.length < 7; dx++) {
        for (var dy = -d; dy <= d && army.length < 7; dy++) {
          final p = Position(x: old.position.x + dx, y: old.position.y + dy);
          final tile = s.map.getTile(p);
          if (p.manhattanDistance(old.position) > 3 ||
              taken.contains('${p.x},${p.y}') ||
              tile.type == TileType.water ||
              tile.type == TileType.mountain) {
            continue;
          }
          taken.add('${p.x},${p.y}');
          army.add(UnitFactory.createUnit(UnitType.commander, p, ownerID: rival));
        }
      }
    }
    hopeless = s
        .copyWith(
          units: [
            for (final u in s.units)
              if (u.ownerID != me || !u.isCombatUnit || keep.contains(u.id)) u,
            ...army,
          ],
          buildings: [
            for (final b in s.buildings)
              if (b.ownerID != me || b.type == BuildingType.cityCenter || b.type == BuildingType.farm) b,
          ],
          turn: s.turn + 1,
          cameraPosition: old.position,
        )
        .updatePlayerResources(
            me,
            ResourcesCollection.empty()
                .add(ResourceType.wood, 60)
                .add(ResourceType.stone, 40)
                .add(ResourceType.food, 120));
  });

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(hopeless);
    useSize(tester, phone);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    c.read(gameMapControllerProvider)!.setZoom?.call(0.3);
    await settle(tester, frames: 40);
    for (var i = 0; i < 4 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await settle(tester, frames: 3);
    }
    // The hint of a new game has nothing to do with this.
    final hint = find.text('How to win? Open Empire');
    if (hint.evaluate().isNotEmpty) {
      final row = find.ancestor(of: hint, matching: find.byType(Row)).first;
      await tester.tap(find.descendant(of: row, matching: find.byIcon(Icons.close)).first);
      await settle(tester, frames: 3);
    }
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await settle(tester, frames: 8);
  }

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (!details.exceptionAsString().contains('overflowed')) onError?.call(details);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
      }
    }, skip: !enabled);
  }

  shotTest('from the countdown', (tester) async {
    await open(tester);
    await shoot(tester, 'give-up-countdown');
    await tap(tester, 'capital-options');
    await shoot(tester, 'give-up-options');
    await tap(tester, 'give-up-options-yes');
    await shoot(tester, 'give-up-question');
    await tap(tester, 'give-up-yes');
    await settle(tester, frames: 60);
    await shoot(tester, 'give-up-end');
  });

  shotTest('from More', (tester) async {
    await open(tester);
    await tap(tester, 'barMore');
    await tap(tester, 'more-saveload');
    await shoot(tester, 'give-up-menu');
  });
}
