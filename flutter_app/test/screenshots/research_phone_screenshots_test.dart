// Pictures of the research tree on a phone: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_ui_scenario.dart';
import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

/// The pictures go to `docs/pr-screenshots/research-phone/`.
void main() {
  late GameState base;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    base = EraScenario.of(diplomacyGame(seed: 5, rounds: 100));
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

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  const portrait = Size(390, 844);
  const landscape = Size(844, 390);
  const narrow = Size(360, 740);
  const small = Size(360, 640);

  /// Notch, home indicator and (held sideways) the side insets of a phone.
  void safeArea(WidgetTester tester, {double top = 0, double bottom = 0, double side = 0}) {
    final insets = FakeViewPadding(top: top, bottom: bottom, left: side, right: side);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
  }

  /// The player with [count] universities and rich enough for most of the tree.
  GameState prepared({int count = 4, Set<String>? done}) {
    var s = base;
    const me = EraScenario.me;
    final home = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.library);
    final have = s.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).length;
    final added = <Building>[
      for (var i = have; i < count; i++)
        Building.create(BuildingType.university, Position(x: home.position.x + 1 + i, y: home.position.y + 1), ownerID: me),
    ];
    s = s.copyWith(buildings: [...s.buildings, ...added]);
    var money = s.getPlayerResources(me);
    for (final r in [ResourceType.wood, ResourceType.stone, ResourceType.iron, ResourceType.food]) {
      money = money.add(r, 3000000);
    }
    s = s.copyWith(playerManager: s.playerManager.updatePlayerResources(me, money));
    if (done != null) {
      s = s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(completed: done, active: const {})});
    }
    return s;
  }

  Set<String> upTo(int era) => {
        for (final t in TechTree.standard.technologies)
          if (t.era <= era && t.implemented) t.id,
      };

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {Size size = portrait, double textScale = 1.0, bool stampSeen = true}) async {
    SharedPreferences.setMockInitialValues({'setting_era_stamp_seen': stampSeen, 'setting_era_coach_seen': true});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(
        theme: theme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: const GameScreen(),
      )),
    ));
    await settle(tester, frames: 6);
    c.read(gameMapControllerProvider)!.setZoom?.call(0.6);
    await settle(tester);
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
    TechTree3D.show(tester.element(find.byType(GameScreen)));
    await settle(tester, frames: 8);
    return c;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle(tester, frames: 6);
  }

  Future<void> tapName(WidgetTester tester, String id) async {
    final f = find.descendant(of: find.byKey(ValueKey('tech-$id')), matching: find.text(TechTree.standard.byId(id)!.name));
    await tester.ensureVisible(f);
    await settle(tester, frames: 3);
    await tester.tap(f);
    await settle(tester, frames: 6);
  }

  Future<void> shot(WidgetTester tester, String name) => shoot(tester, 'research-phone/$name', ratio: 2);

  Future<void> goToEra(WidgetTester tester, String roman) async {
    await tapKey(tester, 'eraPicker');
    await tapKey(tester, 'eraTab-$roman');
  }

  shotTest('start, details, where, universities', (tester) async {
    final c = await open(tester, prepared());
    await shot(tester, '01-start');
    final first = TechTree.standard.technologies.firstWhere((t) =>
        t.era == 3 && TechTree3D.statusOf(c.read(gameStateProvider), EraScenario.me, t) == TechStatus.available);
    await tapName(tester, first.id);
    await shot(tester, '02-details');
    await tapKey(tester, 'uniPick');
    await shot(tester, '03-where-to-research');
    await tapKey(tester, 'techStart');
    await shot(tester, '04-started');
    await settle(tester, frames: 40);
    await tapKey(tester, 'uniRow');
    await shot(tester, '05-universities');
  });

  shotTest('goal', (tester) async {
    await open(tester, prepared(done: {...upTo(3)}));
    await tapKey(tester, 'searchButton');
    await tester.enterText(find.byKey(const ValueKey('searchField')), 'fighter');
    await settle(tester, frames: 6);
    await shot(tester, '06-search');
    await tapKey(tester, 'found-fighters');
    await shot(tester, '07-locked-details-with-way');
    await tapKey(tester, 'goalSet');
    await shot(tester, '08-goal-set');
    await tapKey(tester, 'goalRow');
    await shot(tester, '09-goal-sheet');
  });

  shotTest('eras', (tester) async {
    await open(tester, prepared(done: {...upTo(3)}));
    await tapKey(tester, 'eraPicker');
    await shot(tester, '10-era-choice');
    await tapKey(tester, 'eraTab-V');
    await shot(tester, '11-locked-large-era');
    await goToEra(tester, 'IV');
    await shot(tester, '12-era-iv');
  });

  shotTest('late game', (tester) async {
    await open(tester, prepared(done: {...upTo(5), 'computers', 'robotics'}));
    await goToEra(tester, 'VI');
    await shot(tester, '13-digital-age-by-branches');
  });

  shotTest('nothing to pay with, all busy', (tester) async {
    var s = prepared(count: 2);
    const me = EraScenario.me;
    s = s.copyWith(playerManager: s.playerManager.updatePlayerResources(me, ResourcesCollection.initial()));
    await open(tester, s);
    await shot(tester, '14-not-enough-resources');
  });

  /// Era III with its key technology one round short of done: the next round brings era IV.
  GameState almost() => EraScenario.researching(prepared(done: {...EraScenario.beforeGate(base).researchOf(EraScenario.me).completed}), 'engineering', 1);

  Future<void> endTurn(WidgetTester tester, ProviderContainer c) async {
    Navigator.of(tester.element(find.byType(TechTree3D))).pop();
    await settle(tester, frames: 6);
    final turn = c.read(gameStateProvider).turn;
    await tester.tap(find.text('END TURN'));
    for (var i = 0; i < 200 && (c.read(gameStateProvider).turn == turn || !c.read(gameStateProvider).isCurrentPlayerHuman); i++) {
      await settle(tester, frames: 2);
    }
    await settle(tester, frames: 12);
  }

  shotTest('the stamp of a new era and what is new after it', (tester) async {
    final c = await open(tester, almost(), stampSeen: false);
    await endTurn(tester, c);
    await shot(tester, '20-new-era');
    await tapKey(tester, 'eraStampSee');
    await shot(tester, '21-research-after-new-era');
  });

  shotTest('the round report leads to the next research', (tester) async {
    final c = await open(tester, almost());
    await endTurn(tester, c);
    final tip = find.text('Understood');
    if (tip.evaluate().isNotEmpty) {
      await tester.tap(tip.first);
      await settle(tester, frames: 6);
    }
    if (find.byKey(const ValueKey('eraBannerReport')).evaluate().isNotEmpty) await tapKey(tester, 'eraBannerReport');
    if (find.byKey(const ValueKey('chooseNextResearch')).evaluate().isEmpty) {
      await tester.tap(find.byType(ReportChips));
      await settle(tester, frames: 6);
    }
    await shot(tester, '22-round-report');
  });

  shotTest('held sideways', (tester) async {
    final c = await open(tester, prepared(), size: landscape);
    await shot(tester, '15-landscape');
    final first = TechTree.standard.technologies.firstWhere((t) =>
        t.era == 3 && TechTree3D.statusOf(c.read(gameStateProvider), EraScenario.me, t) == TechStatus.available);
    await tapName(tester, first.id);
    await shot(tester, '16-landscape-details');
  });

  shotTest('text scale 1.3', (tester) async {
    await open(tester, prepared(), textScale: 1.3);
    await shot(tester, '17-text-1.3');
  });

  shotTest('narrow at text scale 1.3', (tester) async {
    final c = await open(tester, prepared(), size: narrow, textScale: 1.3);
    await shot(tester, '18-narrow-360-text-1.3');
    final first = TechTree.standard.technologies.firstWhere((t) =>
        t.era == 3 && TechTree3D.statusOf(c.read(gameStateProvider), EraScenario.me, t) == TechStatus.available);
    await tapName(tester, first.id);
    await shot(tester, '19-narrow-360-text-1.3-details');
  });

  shotTest('branches in an open and a locked era, inside the safe areas', (tester) async {
    await open(tester, prepared(done: {...upTo(1)}));
    safeArea(tester, top: 47, bottom: 34);
    await goToEra(tester, 'II');
    await shot(tester, '23-era-ii-open-safe-area');
    await goToEra(tester, 'IV');
    await shot(tester, '24-era-iv-locked-safe-area');
  });

  shotTest('branches held sideways, inside the safe areas', (tester) async {
    await open(tester, prepared(done: {...upTo(1)}), size: landscape);
    safeArea(tester, side: 47, bottom: 21);
    await goToEra(tester, 'IV');
    await shot(tester, '25-era-iv-landscape-safe-area');
  });

  shotTest('branches on a small phone at text scale 1.3', (tester) async {
    await open(tester, prepared(done: {...upTo(1)}), size: small, textScale: 1.3);
    safeArea(tester, top: 24, bottom: 16);
    await goToEra(tester, 'II');
    await shot(tester, '26-era-ii-360x640-text-1.3');
    await goToEra(tester, 'IV');
    await shot(tester, '27-era-iv-360x640-text-1.3');
  });
}
