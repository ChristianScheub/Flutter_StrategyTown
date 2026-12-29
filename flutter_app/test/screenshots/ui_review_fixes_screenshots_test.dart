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
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/rival_era.dart';
import 'package:flutter_city_frontend/ui3d/hud/tech_tree_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_ui_scenario.dart';
import 'scenario.dart';
import 'shot_tools.dart';
import 'package:game_ai/internals.dart';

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

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {required Size size, double textScale = 1.0, bool stampSeen = true, bool coachSeen = true}) async {
    SharedPreferences.setMockInitialValues(
        {'setting_era_stamp_seen': stampSeen, 'setting_era_coach_seen': coachSeen,
      'setting_coach_slot': coachSeen, 'setting_coach_rank': coachSeen});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    for (final id in [EraScenario.rival1, EraScenario.rival2, EraScenario.rival3]) {
      c.read(gameStateProvider.notifier).setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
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

  String buyable() {
    for (final s in MasteryRules.overview(game, me)) {
      if (s.canBuy) return 'buy-${s.line.name}';
    }
    return 'buy-infantry';
  }

  // --- the four verdicts: a lonely pair of soldiers in an empty place ------------------------------------------
  /// Two soldiers (mine and an enemy's) on empty tiles, the enemy with [targetHealth].
  Future<ProviderContainer> duel(WidgetTester tester, Size size,
      {int? targetHealth, int? myHealth, double scale = 1.0, bool second = false, GameState? from}) async {
    var s = from ?? game;
    s = s.copyWith(diplomacy: s.diplomacy.withRelation(me, EraScenario.rival2, const Relation(DiplomaticStatus.war, since: 1)));
    final city = s.buildings.firstWhere((b) => b.ownerID == me && b.type == BuildingType.cityCenter).position;
    final taken = {for (final u in s.units) u.position, for (final b in s.buildings) b.position};
    // The nearest square of empty tiles, 4 x 3, around the city.
    Position? spot;
    for (var r = 3; r < 14 && spot == null; r++) {
      for (var dx = -r; dx <= r && spot == null; dx++) {
        for (var dy = -r; dy <= r && spot == null; dy++) {
          final p = Position(x: city.x + dx, y: city.y + dy);
          final cells = [for (var x = -2; x <= 3; x++) for (var y = -2; y <= 2; y++) Position(x: p.x + x, y: p.y + y)];
          if (cells.every((c) => !taken.contains(c))) spot = p;
        }
      }
    }
    spot ??= city;
    final hereMine = spot;
    final hereTheirs = Position(x: spot.x + 1, y: spot.y);
    var mine = UnitFactory.createUnit(UnitType.soldierTroop, hereMine, ownerID: me);
    if (myHealth != null) mine = mine.copyWith(combatCapability: mine.combatCapability!.copyWith(currentHealth: myHealth));
    var enemy = UnitFactory.createUnit(UnitType.soldierTroop, hereTheirs, ownerID: EraScenario.rival2);
    var health = targetHealth ?? enemy.combatCapability!.currentHealth;
    // "Probable win": the damage is between 100 % and 120 % of the health.
    if (targetHealth == -1) {
      final probe = enemy;
      final dmg = CombatSystem.breakdown(s, mine, probe).damage;
      health = (dmg / 1.1).floor();
    }
    enemy = enemy.copyWith(combatCapability: enemy.combatCapability!.copyWith(currentHealth: health));
    final extra = second
        ? [UnitFactory.createUnit(UnitType.soldierTroop, Position(x: spot.x, y: spot.y + 1), ownerID: EraScenario.rival2)]
        : <Unit>[];
    s = s.copyWith(units: [...s.units, mine, enemy, ...extra]);
    final c = await open(tester, s, size: size, textScale: scale);
    c.read(gameMapControllerProvider)!.jumpToPosition?.call(hereMine);
    await settle(tester, frames: 6);
    c.read(gameControllerProvider).selectUnit(mine.id);
    await settle(tester, frames: 8);
    return c;
  }

  for (final (name, health, mine) in [('1-sure-win', 1, null), ('2-probable-win', -1, null), ('3-risky', 80, null), ('4-loss-threatens', 80, 1)]) {
    shotTest('verdict $name', (tester) async {
      await duel(tester, landscape, targetHealth: health, myHealth: mine);
      expect(find.byKey(const ValueKey('combatVerdict')), findsOneWidget);
      final want = {'1-sure-win': 'Sure win', '2-probable-win': 'Probable win', '3-risky': 'Risky', '4-loss-threatens': 'Loss threatens'}[name];
      expect(tester.widget<Text>(find.byKey(const ValueKey('verdictHeadline'))).data, want);
      await shoot(tester, 'ui-review-fixes/01-verdict-$name-phone-landscape');
    });
  }

  shotTest('verdict with two targets, menu and calculation dialog', (tester) async {
    await duel(tester, landscape, targetHealth: 80, second: true);
    expect(find.byKey(const ValueKey('targetMenu')), findsOneWidget);
    await shoot(tester, 'ui-review-fixes/01b-verdict-two-targets-ring-phone-landscape');
    await tapKey(tester, 'whyButton', frames: 6);
    await shoot(tester, 'ui-review-fixes/01c-verdict-calculation-dialog-phone-landscape');
  });

  for (final (label, size) in [('phone-portrait', portrait), ('desktop', wide)]) {
    for (final scale in [1.0, 1.3]) {
      shotTest('verdict $label $scale', (tester) async {
        await duel(tester, size, targetHealth: 80, scale: scale, second: true);
        await tapKey(tester, 'whyButton', frames: 6);
        await shoot(tester, 'ui-review-fixes/02-verdict-calculation-${scale == 1.0 ? '' : 'text-1.3-'}$label');
      });
    }
  }

  shotTest('verdict text 1.3 landscape', (tester) async {
    await duel(tester, landscape, targetHealth: 80, scale: 1.3);
    await shoot(tester, 'ui-review-fixes/02-verdict-text-1.3-phone-landscape');
  });

  // --- header, comparison, hints ------------------------------------------------------------------------------------
  for (final (label, size) in [('phone-landscape', landscape), ('phone-portrait', portrait), ('desktop', wide)]) {
    shotTest('comparison $label', (tester) async {
      await open(tester, withGift(game, 1), size: size);
      await tapKey(tester, 'eraCompare');
      expect(find.byKey(const ValueKey('eraOpenMastery')), findsOneWidget);
      await shoot(tester, 'ui-review-fixes/03-comparison-military-mastery-$label');
    });
  }

  shotTest('first hint', (tester) async {
    await open(tester, game, size: landscape, coachSeen: false);
    await tapKey(tester, 'barEmpire', frames: 2).catchError((_) {});
    await shoot(tester, 'ui-review-fixes/04-first-hint-over-the-list-phone-landscape');
  });

  // --- text scale 1.3 on every screen, upright and on the desktop ------------------------------------------------
  for (final (label, size) in [('phone-portrait', portrait), ('desktop', wide)]) {
    shotTest('header 1.3 $label', (tester) async {
      await open(tester, withGift(game, 1), size: size, textScale: 1.3);
      await shoot(tester, 'ui-review-fixes/05-header-text-1.3-$label');
    });
    shotTest('tree 1.3 $label', (tester) async {
      await open(tester, game, size: size, textScale: 1.3);
      TechTree3D.show(screen(tester));
      await settle(tester, frames: 8);
      await shoot(tester, 'ui-review-fixes/05-tree-text-1.3-$label');
    });
    shotTest('mastery 1.3 $label', (tester) async {
      await open(tester, game, size: size, textScale: 1.3);
      TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
      await settle(tester, frames: 8);
      await shoot(tester, 'ui-review-fixes/05-mastery-text-1.3-$label');
      await tapKey(tester, buyable(), frames: 8);
      await shoot(tester, 'ui-review-fixes/05-buy-dialog-text-1.3-$label');
    });
    shotTest('gift 1.3 $label', (tester) async {
      await open(tester, withGift(game, 1), size: size, textScale: 1.3);
      EraGiftDialog.show(screen(tester));
      await settle(tester, frames: 8);
      await shoot(tester, 'ui-review-fixes/05-era-gift-text-1.3-$label');
    });
    shotTest('offer 1.3 $label', (tester) async {
      final c = await open(tester, game, size: size, textScale: 1.3);
      final s = c.read(gameStateProvider);
      final tech = RivalEraBlock.missing(s, me, EraScenario.rival3)
          .firstWhere((t) => TechTradeRules.problem(s, me, EraScenario.rival3, DealTerms(techGet: t.id)) == null);
      // One round, so that the computer players have their plans (they need them to answer).
      c.read(gameControllerProvider).endTurn();
      await settle(tester, frames: 6);
      DealBuilder.show(screen(tester), me: me, other: EraScenario.rival3, otherName: 'Rival 3', initial: DealTerms(techGet: tech.id));
      await settle(tester, frames: 8);
      await shoot(tester, 'ui-review-fixes/05-offer-text-1.3-$label');
    });
  }

  shotTest('tree 1.3 landscape with named universities', (tester) async {
    await open(tester, game, size: landscape, textScale: 1.3);
    TechTree3D.show(screen(tester));
    await settle(tester, frames: 8);
    await shoot(tester, 'ui-review-fixes/05-tree-text-1.3-phone-landscape');
  });

  shotTest('tree with named universities', (tester) async {
    await open(tester, game, size: landscape);
    TechTree3D.show(screen(tester));
    await settle(tester, frames: 8);
    await shoot(tester, 'ui-review-fixes/06-tree-research-buttons-named-phone-landscape');
  });

  shotTest('the offer with a computer player of Medium level', (tester) async {
    final c = await open(tester, game, size: landscape);
    final s = c.read(gameStateProvider);
    final tech = RivalEraBlock.missing(s, me, EraScenario.rival3)
        .firstWhere((t) => TechTradeRules.problem(s, me, EraScenario.rival3, DealTerms(techGet: t.id)) == null);
    c.read(gameControllerProvider).endTurn();
    await settle(tester, frames: 6);
    DealBuilder.show(screen(tester), me: me, other: EraScenario.rival3, otherName: 'Rival 3', initial: DealTerms(techGet: tech.id));
    await settle(tester, frames: 8);
    await shoot(tester, 'ui-review-fixes/06-offer-medium-computer-player-phone-landscape');
  });

  // --- report with the gift, army overview, banners -----------------------------------------------------------------------
  shotTest('round report with the era gift', (tester) async {
    // The key technology of era III finishes while the others play: era IV and its free level.
    final s = EraScenario.researching(EraScenario.beforeGate(game), 'engineering', 1);
    final c = await open(tester, s, size: landscape);
    await tester.tap(find.text('END TURN'));
    final turn = s.turn;
    for (var i = 0; i < 150 && c.read(gameStateProvider).turn == turn; i++) {
      await settle(tester, frames: 2, realMs: 120);
    }
    await settle(tester, frames: 10);
    final r = c.read(gameStateProvider).researchOf(me);
    expect(r.giftsPending, greaterThan(0));
    if (find.textContaining('Era gift waiting').evaluate().isEmpty) {
      await tapKey(tester, 'reportChip', frames: 6);
      await settle(tester, frames: 4);
    }
    if (find.textContaining('Era gift waiting').evaluate().isEmpty) await shoot(tester, 'ui-review-fixes/debug-report');
    expect(find.textContaining('Era gift waiting'), findsOneWidget);
    await shoot(tester, 'ui-review-fixes/07-round-report-needs-you-era-gift-phone-landscape');
  });

  shotTest('army overview with ranks', (tester) async {
    final c = await open(tester, game, size: landscape);
    final tip = find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').contains('need'));
    if (tip.evaluate().isNotEmpty) {
      await tester.tap(tip.first);
      await settle(tester, frames: 8);
    }
    expect(c, isNotNull);
    expect(find.byKey(const Key('armyOverview')), findsOneWidget);
    Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('rankSummary'))), alignment: 0.1, duration: Duration.zero);
    await settle(tester, frames: 3);
    await settle(tester, frames: 4);
    await shoot(tester, 'ui-review-fixes/08-army-overview-ranks-phone-landscape');
  });

  for (final (label, size) in [('phone-landscape', landscape), ('phone-portrait', portrait)]) {
    shotTest('banners $label', (tester) async {
      final c = await open(tester, game, size: size);
      final fighters = [for (final u in game.units) if (u.ownerID == me && VeteranRules.canRank(u)) u];
      final after = game.copyWith(
          turn: game.turn + 1,
          events: game.events.withPromotions([
            for (final (i, u) in fighters.take(3).indexed)
              Promotion(round: game.turn, unitId: u.id, unitType: u.type, owner: me, rank: i == 0 ? UnitRank.elite : UnitRank.veteran, x: u.position.x, y: u.position.y),
          ]));
      c.read(gameStateProvider.notifier).loadGameState(after);
      await settle(tester, frames: 3);
      await shoot(tester, 'ui-review-fixes/09-promotion-banner-pop-show-$label');
      await settle(tester, frames: 10);
      expect(find.byKey(const ValueKey('noticeBannerShow')), findsOneWidget);
      await shoot(tester, 'ui-review-fixes/09-promotion-banner-show-$label');
    });
  }

  shotTest('research done banner', (tester) async {
    final r = game.researchOf(me);
    final c = await open(tester, game, size: landscape);
    final id = TechTree.standard.technologies.firstWhere((t) => t.implemented && !r.completed.contains(t.id)).id;
    final after = ResearchRules.grant(game, me, id).copyWith(turn: game.turn + 1);
    c.read(gameStateProvider.notifier).loadGameState(after);
    await settle(tester, frames: 10);
    expect(find.text('Research complete'), findsOneWidget);
    await shoot(tester, 'ui-review-fixes/09-research-complete-banner-phone-landscape');
  });

  shotTest('a bought level glows', (tester) async {
    final c = await open(tester, game, size: landscape);
    TechTree3D.show(screen(tester), tab: TechTreeTab.mastery);
    await settle(tester, frames: 8);
    final line = buyable().replaceFirst('buy-', '');
    final before = game.researchOf(me).levelOf(MasteryLine.values.firstWhere((l) => l.name == line));
    final r = game.researchOf(me);
    c.read(gameStateProvider.notifier).loadGameState(game.copyWith(research: {
      ...game.research,
      me: r.copyWith(mastery: {...r.mastery, MasteryLine.values.firstWhere((l) => l.name == line): before + 1}),
    }));
    await tester.pump(const Duration(milliseconds: 200));
    await shoot(tester, 'ui-review-fixes/10-mastery-level-bought-glow-phone-landscape');
    await tester.pump(const Duration(seconds: 2));
  });

  shotTest('verdict upright: nothing on the buttons', (tester) async {
    await duel(tester, portrait, targetHealth: 80);
    await shoot(tester, 'ui-review-fixes/02-verdict-upright-no-overlap-phone-portrait');
  });
}
