// Pictures for the "research eras UI" pull request: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_gift.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_ui_scenario.dart';
import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

/// The pictures go to `docs/pr-screenshots/era-ui/`: [outDir]/era-ui.
void main() {
  late GameState base;
  late GameState game;
  const me = EraScenario.me;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    base = EraScenario.of(diplomacyGame(seed: 5, rounds: 100));
    // A game with mastery bought, ranks earned and a free era gift waiting.
    final r = base.researchOf(me);
    var s = base.copyWith(research: {
      ...base.research,
      me: r.copyWith(
        mastery: {
          MasteryLine.infantry: 4,
          MasteryLine.ranged: 3,
          MasteryLine.cavalry: 2,
          MasteryLine.siege: 4,
          MasteryLine.fortification: 1,
        },
      ),
    });
    // Ranks: every third fighter of the player has some experience.
    var n = 0;
    s = s.copyWith(units: [
      for (final u in s.units)
        if (u.ownerID == me && VeteranRules.canRank(u))
          u.copyWith(combatCapability: u.combatCapability!.copyWith(xp: const [0, 9, 14, 40, 0, 20][n++ % 6]))
        else
          u,
    ]);
    // Two universities and a library, so that a level can be researched.
    final city = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;
    final extra = [
      if (!s.buildings.any((b) => b.ownerID == me && b.type == BuildingType.library))
        Building.create(BuildingType.library, Position(x: city.x + 2, y: city.y + 2), ownerID: me),
      for (var i = s.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).length; i < 2; i++)
        Building.create(BuildingType.university, Position(x: city.x + 3 + i, y: city.y + 2), ownerID: me),
    ];
    s = s.copyWith(buildings: [...s.buildings, ...extra]);
    // Stores for a few levels.
    s = s.updatePlayerResources(
        me, ResourcesCollection(resources: {for (final t in ResourceType.values) t: Resource(type: t, amount: 12000)}));
    game = s;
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

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: emoji),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji),
    );
  }

  const landscape = Size(844, 390);
  const portrait = Size(390, 844);
  const wide = Size(1440, 900);
  final sizes = [('phone-landscape', landscape), ('phone-portrait', portrait), ('desktop', wide)];

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {required Size size, double textScale = 1.0, bool stampSeen = true, bool coachSeen = true}) async {
    SharedPreferences.setMockInitialValues(
        {'setting_3d_map': true, 'setting_era_stamp_seen': stampSeen, 'setting_era_coach_seen': coachSeen,
      'setting_coach_slot': coachSeen, 'setting_coach_rank': coachSeen});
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
    return c;
  }

  BuildContext screen(WidgetTester tester) => tester.element(find.byType(GameScreen));

  Future<void> tapKey(WidgetTester tester, String key, {int frames = 6}) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle(tester, frames: frames);
  }

  GameState withGift(GameState s, int n) =>
      s.copyWith(research: {...s.research, me: s.researchOf(me).copyWith(giftsPending: n, giftEra: 3)});

  /// The key of a buy button that can be pressed (which lines the stock pays for depends on the game).
  String buyable() {
    for (final s in MasteryRules.overview(game, me)) {
      if (s.canBuy) return 'buy-${s.line.name}';
    }
    return 'buy-infantry';
  }

  // 01 The mastery panel ---------------------------------------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('mastery panel $label', (tester) async {
      await open(tester, game, size: size);
      TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
      await settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('masteryPanel')), findsOneWidget);
      await shoot(tester, 'mastery-ui/01-mastery-panel-$label');
    });
  }

  for (final (label, size) in sizes) {
    shotTest('buy dialog $label', (tester) async {
      await open(tester, game, size: size);
      TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
      await settle(tester, frames: 8);
      await tapKey(tester, buyable(), frames: 8);
      if (find.byKey(const ValueKey('masteryBuy')).evaluate().isEmpty) {
        await shoot(tester, 'mastery-ui/debug-$label');
        print('BLOCKERS ${[for (final x in MasteryRules.overview(game, me)) '${x.line.name}:${x.blocker}']}');
        print('NO DIALOG for ${buyable()} ${tester.widget<FilledButton>(find.byKey(ValueKey(buyable()))).onPressed}');
      }
      expect(find.byKey(const ValueKey('masteryBuy')), findsOneWidget);
      await shoot(tester, 'mastery-ui/02-buy-dialog-$label');
    });
  }

  shotTest('mastery states: running level, busy slots', (tester) async {
    final unis = game.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).toList();
    final s = game.copyWith(research: {
      ...game.research,
      me: game.researchOf(me).copyWith(masteryActive: {
        for (final (i, u) in unis.take(2).indexed) u.id: ActiveMastery(i == 0 ? MasteryLine.ranged : MasteryLine.siege, i == 0 ? 4 : 5, 3 + i * 2),
      }),
    });
    await open(tester, s, size: landscape);
    TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
    await settle(tester, frames: 8);
    await shoot(tester, 'mastery-ui/03-mastery-slots-busy-phone-landscape');
  });

  shotTest('mastery text scale 1.3', (tester) async {
    await open(tester, game, size: landscape, textScale: 1.3);
    TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
    await settle(tester, frames: 8);
    await shoot(tester, 'mastery-ui/03b-mastery-panel-text-1.3-phone-landscape');
    await tapKey(tester, buyable(), frames: 8);
    await shoot(tester, 'mastery-ui/03c-buy-dialog-text-1.3-phone-landscape');
  });

  shotTest('first hint: research slot', (tester) async {
    await open(tester, game, size: landscape, coachSeen: false);
    TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
    await settle(tester, frames: 8);
    await shoot(tester, 'mastery-ui/03d-first-hint-research-slot-phone-landscape');
  });

  // 04 The era gift ------------------------------------------------------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('era gift $label', (tester) async {
      await open(tester, withGift(game, 1), size: size);
      EraGiftDialog.show(screen(tester));
      await settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('eraGift')), findsOneWidget);
      await shoot(tester, 'mastery-ui/04-era-gift-$label');
    });
  }

  shotTest('gift waiting: chip mark and comparison', (tester) async {
    await open(tester, withGift(game, 1), size: landscape);
    await tapKey(tester, 'eraCompare');
    await shoot(tester, 'mastery-ui/04b-gift-waiting-comparison-phone-landscape');
  });

  shotTest('gift behind the era stamp', (tester) async {
    final before = EraScenario.beforeGate(game);
    final c = await open(tester, before, size: landscape, stampSeen: false);
    c.read(gameStateProvider.notifier).loadGameState(withGift(EraScenario.crossGate(before), 1));
    await settle(tester, frames: 12);
    expect(find.byKey(const ValueKey('eraStamp')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('eraStamp')));
    await settle(tester, frames: 10);
    expect(find.byKey(const ValueKey('eraGift')), findsOneWidget);
    await shoot(tester, 'mastery-ui/04c-gift-after-era-stamp-phone-landscape');
  });

  // 05 Ranks --------------------------------------------------------------------------------------------------------------
  Future<void> selectTroop(WidgetTester tester, ProviderContainer c, GameState s) async {
    // The biggest troop of fighters of the player with ranks in it.
    final mine = [for (final u in s.units) if (u.ownerID == me && VeteranRules.canRank(u)) u];
    final unit = mine.firstWhere((u) => VeteranRules.xpOf(u) >= 8, orElse: () => mine.first);
    c.read(gameMapControllerProvider)!.jumpToPosition?.call(unit.position);
    await settle(tester, frames: 6);
    c.read(gameControllerProvider).selectUnit(unit.id);
    await settle(tester, frames: 8);
  }

  for (final (label, size) in [('phone-landscape', landscape), ('phone-portrait', portrait), ('desktop', wide)]) {
    shotTest('unit with a rank $label', (tester) async {
      final c = await open(tester, game, size: size);
      await selectTroop(tester, c, game);
      await shoot(tester, 'mastery-ui/05-ranks-unit-and-map-$label');
    });
  }

  shotTest('troop ranks and the mastery link', (tester) async {
    final c = await open(tester, game, size: landscape);
    // A troop of several fighters of one kind: the largest one.
    final groups = <String, List<Unit>>{};
    for (final u in game.units) {
      if (u.ownerID == me && VeteranRules.canRank(u)) (groups['${u.position}|${u.type}'] ??= []).add(u);
    }
    final best = groups.values.reduce((a, b) => a.length >= b.length ? a : b);
    c.read(gameMapControllerProvider)!.jumpToPosition?.call(best.first.position);
    await settle(tester, frames: 6);
    c.read(gameControllerProvider).selectUnit(best.first.id);
    await settle(tester, frames: 6);
    final f = find.byKey(const ValueKey('troopMasteryLink'));
    if (f.evaluate().isNotEmpty) {
      await shoot(tester, 'mastery-ui/05b-troop-ranks-and-mastery-link-phone-landscape');
    }
  });

  // 06 Promotions ----------------------------------------------------------------------------------------------------------
  for (final (label, size) in [('phone-landscape', landscape), ('phone-portrait', portrait)]) {
    shotTest('promotion banner $label', (tester) async {
      final c = await open(tester, game, size: size, coachSeen: false);
      final fighters = [for (final u in game.units) if (u.ownerID == me && VeteranRules.canRank(u)) u];
      final after = game.copyWith(
          turn: game.turn + 1,
          events: game.events.withPromotions([
            for (final (i, u) in fighters.take(3).indexed)
              Promotion(round: game.turn, unitId: u.id, unitType: u.type, owner: me, rank: i == 0 ? UnitRank.elite : UnitRank.veteran, x: u.position.x, y: u.position.y),
          ]));
      c.read(gameStateProvider.notifier).loadGameState(after);
      await settle(tester, frames: 10);
      expect(find.byKey(const ValueKey('noticeBanner')), findsOneWidget);
      await shoot(tester, 'mastery-ui/06-promotion-banner-and-hint-$label');
    });
  }

  // 07 The fight verdict ---------------------------------------------------------------------------------------------------
  Future<ProviderContainer> fight(WidgetTester tester, Size size, {int targetHealth = 80, int? myHealth, double scale = 1.0}) async {
    var s = game.copyWith(diplomacy: game.diplomacy.withRelation(me, EraScenario.rival2, const Relation(DiplomaticStatus.war, since: 1)));
    final mine = [for (final u in s.units) if (u.ownerID == me && VeteranRules.canRank(u) && u.type == UnitType.soldierTroop) u].first;
    // An enemy soldier next to it, on a free tile.
    Position free = mine.position;
    for (final d in const [Position(x: 1, y: 0), Position(x: -1, y: 0), Position(x: 0, y: 1), Position(x: 0, y: -1)]) {
      final p = Position(x: mine.position.x + d.x, y: mine.position.y + d.y);
      if (!s.units.any((u) => u.position == p)) {
        free = p;
        break;
      }
    }
    var enemy = UnitFactory.createUnit(UnitType.soldierTroop, free, ownerID: EraScenario.rival2);
    enemy = enemy.copyWith(combatCapability: enemy.combatCapability!.copyWith(currentHealth: targetHealth));
    final me2 = myHealth == null ? mine : mine.copyWith(combatCapability: mine.combatCapability!.copyWith(currentHealth: myHealth));
    s = s.copyWith(units: [for (final u in s.units) u.id == mine.id ? me2 : u, enemy]);
    final c = await open(tester, s, size: size, textScale: scale);
    c.read(gameMapControllerProvider)!.jumpToPosition?.call(mine.position);
    await settle(tester, frames: 6);
    c.read(gameControllerProvider).selectUnit(mine.id);
    await settle(tester, frames: 8);
    return c;
  }

  for (final (name, health, mine) in [('sure-win', 1, null), ('risky', 80, null), ('loss-threatens', 80, 1)]) {
    shotTest('verdict $name', (tester) async {
      await fight(tester, landscape, targetHealth: health, myHealth: mine);
      expect(find.byKey(const ValueKey('combatVerdict')), findsOneWidget);
      await shoot(tester, 'mastery-ui/07-verdict-$name-phone-landscape');
    });
  }

  for (final (label, size) in [('phone-portrait', portrait), ('desktop', wide)]) {
    shotTest('verdict with the calculation $label', (tester) async {
      await fight(tester, size);
      await tapKey(tester, 'whyButton', frames: 6);
      expect(find.byKey(const ValueKey('calculation')), findsOneWidget);
      await shoot(tester, 'mastery-ui/07b-verdict-calculation-$label');
    });
  }

  shotTest('verdict at text scale 1.3', (tester) async {
    await fight(tester, landscape, scale: 1.3);
    await tapKey(tester, 'whyButton', frames: 6);
    await shoot(tester, 'mastery-ui/07c-verdict-calculation-text-1.3-phone-landscape');
  });
}
