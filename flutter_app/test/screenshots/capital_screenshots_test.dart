// Pictures of the capital rule (docs/concept/capital): the countdown on the map,
// the preview of a new capital, the diplomacy banner and the encyclopedia.
//
//   flutter test test/screenshots/capital_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=../docs/concept/capital/screenshots
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_section.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_city_frontend/widgets/capital_confirm.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

const me = 'ai_player_1', rival = 'ai_player_2';

void main() {
  late GameState lost;
  late CityCenter old;

  setUpAll(() async {
    if (!enabled) return;
    await loadFonts();
    GameRng.seed(5);
    var base = withHuman(playedGame(), me);
    old = base.buildings.whereType<CityCenter>().firstWhere((b) => b.id == base.capitals[me]);
    base = base.copyWith(diplomacy: base.diplomacy.withRelation(me, rival, Relation(DiplomaticStatus.war, since: base.turn)));
    lost = CombatRules.captureBuilding(base, old, rival).copyWith(cameraPosition: old.position);
  });

  void shotTest(String name, Future<void> Function(WidgetTester tester) body) {
    testWidgets(name, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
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

  Future<ProviderContainer> open(WidgetTester tester, Size size) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(lost);
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen(), debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    c.read(gameMapControllerProvider)!.setZoom?.call(size == phone ? 0.3 : 0.5);
    await settle(tester);
    for (var i = 0; i < 4 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await settle(tester, frames: 3);
    }
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
    return c;
  }

  for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
    shotTest('countdown on the map ($name)', (tester) async {
      await open(tester, size);
      await shoot(tester, 'countdown-$name');
    });

    shotTest('encyclopedia ($name)', (tester) async {
      useSize(tester, size);
      await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: HudStyle.theme(ThemeData(fontFamily: 'Roboto')),
        home: const ColoredBox(color: Color(0xFF34482F), child: CodexWindow(initial: CodexRef.rule('capital'))),
      )));
      await settle(tester, frames: 3);
      await shoot(tester, 'codex-$name');
    });
  }

  shotTest('diplomacy', (tester) async {
    await open(tester, tall);
    Diplomacy3D.show(tester.element(find.byType(GameScreen)));
    await settle(tester, frames: 6);
    await shoot(tester, 'diplomacy-desktop');
  });

  shotTest('the Victory tab', (tester) async {
    await open(tester, phone);
    Stats3D.show(tester.element(find.byType(GameScreen)));
    await settle(tester, frames: 6);
    await shoot(tester, 'victory-phone');
  });

  shotTest('a new capital', (tester) async {
    useSize(tester, phone);
    final city = lost.buildings.whereType<CityCenter>().firstWhere((b) => b.ownerID == me);
    await tester.pumpWidget(shootable(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: HudStyle.theme(ThemeData(fontFamily: 'Roboto')),
      home: Builder(
          builder: (context) => Scaffold(
              backgroundColor: const Color(0xFF34482F),
              body: Center(child: TextButton(onPressed: () => CapitalConfirm.ask(context, lost, city), child: const Text('open'))))),
    )));
    await tester.tap(find.text('open'));
    await settle(tester, frames: 4);
    await shoot(tester, 'new-capital-phone');
  });
}
