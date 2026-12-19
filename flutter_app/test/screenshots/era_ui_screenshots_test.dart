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
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/rival_era.dart';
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

/// The pictures go to `docs/pr-screenshots/era-ui/`: [outDir]/era-ui.
void main() {
  late GameState base;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    base = EraScenario.of(diplomacyGame(seed: 5, rounds: 100));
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
      {required Size size, double textScale = 1.0, bool stampSeen = false, bool coachSeen = true}) async {
    SharedPreferences.setMockInitialValues(
        {'setting_era_stamp_seen': stampSeen, 'setting_era_coach_seen': coachSeen});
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

  /// A chip of the rival card: the window reaches under the bottom bar, so the
  /// chip is scrolled up into the upper part of the window first.
  Future<void> tapChip(WidgetTester tester, String tech) async {
    final chip = find.byKey(ValueKey('catch-up-chip-$tech'));
    Scrollable.ensureVisible(tester.element(chip), alignment: 0.2, duration: Duration.zero);
    await settle(tester, frames: 3);
    await tester.tap(chip);
    await settle(tester, frames: 8);
  }

  // 01 The research tree ------------------------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('research tree $label', (tester) async {
      await open(tester, base, size: size);
      TechTree3D.show(screen(tester));
      await settle(tester, frames: 8);
      expect(find.byKey(const ValueKey('eraGate')), findsOneWidget);
      await shoot(tester, 'era-ui/01-research-tree-$label');
    });
  }

  shotTest('research tree, a rival knows a technology (catch-up), side column folded', (tester) async {
    await open(tester, base, size: landscape);
    TechTree3D.show(screen(tester));
    await settle(tester, frames: 8);
    await tapKey(tester, 'techClose');
    await shoot(tester, 'era-ui/01b-research-tree-folded-phone-landscape');
  });

  shotTest('research tree at text scale 1.3', (tester) async {
    await open(tester, base, size: landscape, textScale: 1.3);
    TechTree3D.show(screen(tester));
    await settle(tester, frames: 8);
    await shoot(tester, 'era-ui/01c-research-tree-text-1.3-phone-landscape');
  });

  shotTest('research tree, other era with filter', (tester) async {
    await open(tester, base, size: landscape);
    TechTree3D.show(screen(tester));
    await settle(tester, frames: 8);
    await tapKey(tester, 'eraTab-IV');
    await tester.tap(find.byKey(const ValueKey('techFilter')));
    await settle(tester, frames: 4);
    await tester.tap(find.byKey(const ValueKey('filter-military')));
    await settle(tester, frames: 4);
    await shoot(tester, 'era-ui/01d-research-tree-era-iv-military-filter-phone-landscape');
  });

  // 02 The header chip and the comparison ---------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('header chip $label', (tester) async {
      await open(tester, base, size: size);
      await shoot(tester, 'era-ui/02-header-era-chip-$label');
    });
    shotTest('comparison of eras $label', (tester) async {
      await open(tester, base, size: size);
      if (size == portrait) {
        await tester.longPress(find.byKey(const ValueKey('researchButton')));
        await settle(tester, frames: 6);
      } else {
        await tapKey(tester, 'eraCompare');
      }
      expect(find.byKey(const ValueKey('eraComparison')), findsOneWidget);
      await shoot(tester, 'era-ui/03-era-comparison-$label');
    });
  }

  shotTest('first hint under the chip', (tester) async {
    await open(tester, base, size: landscape, coachSeen: false);
    expect(find.byKey(const ValueKey('eraCoach')), findsOneWidget);
    await shoot(tester, 'era-ui/04b-first-hint-phone-landscape');
  });

  shotTest('players list with era marks, phone portrait', (tester) async {
    await open(tester, base, size: portrait);
    await tapKey(tester, 'barEmpire');
    await shoot(tester, 'era-ui/04-players-list-era-marks-phone-portrait');
  });

  // 05 The moment of a new era ----------------------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('era stamp $label', (tester) async {
      final before = EraScenario.beforeGate(base);
      final c = await open(tester, before, size: size);
      c.read(gameStateProvider.notifier).loadGameState(EraScenario.crossGate(before));
      await settle(tester, frames: 12);
      expect(find.byKey(const ValueKey('eraStamp')), findsOneWidget);
      await shoot(tester, 'era-ui/05a-era-stamp-first-time-$label');
      await tester.tap(find.byKey(const ValueKey('eraStamp')));
      await settle(tester, frames: 6);
    });
  }

  /// Ends the player's turn and waits until the next round of the player begins.
  Future<void> playRound(WidgetTester tester, ProviderContainer c) async {
    final turn = c.read(gameStateProvider).turn;
    await tester.tap(find.text('END TURN'));
    for (var i = 0; i < 150 && c.read(gameStateProvider).turn == turn; i++) {
      await settle(tester, frames: 2, realMs: 120);
    }
    await settle(tester, frames: 8);
  }

  for (final (label, size) in sizes) {
    shotTest('era banner and round report $label', (tester) async {
      // The engineering (key technology of era III) finishes while the computer players play.
      final s = EraScenario.researching(EraScenario.beforeGate(base), 'engineering', 1);
      final c = await open(tester, s, size: size, stampSeen: true);
      await playRound(tester, c);
      expect(c.read(gameStateProvider).researchOf(EraScenario.me).completed, contains('engineering'));
      expect(find.byKey(const ValueKey('eraBanner')), findsOneWidget);
      await shoot(tester, 'era-ui/05b-era-banner-later-eras-$label');
      // A first-time tip card may cover the report: tap it away.
      final tip = find.text('Understood');
      if (tip.evaluate().isNotEmpty) {
        await tester.tap(tip.first);
        await settle(tester, frames: 6);
      }
      // An urgent report opens by itself (then the banner has no link to it).
      if (find.byKey(const ValueKey('eraBannerReport')).evaluate().isNotEmpty) {
        await tapKey(tester, 'eraBannerReport');
      }
      expect(find.byKey(ValueKey(size == portrait ? 'roundReportSheet' : 'roundReport')), findsOneWidget);
      // "Done" is folded: open it (it may be open already).
      final done = find.textContaining('DONE');
      if (find.textContaining('Era reached').evaluate().isEmpty && done.evaluate().isNotEmpty) {
        // The list of the report scrolls: bring the line in view first.
        await tester.ensureVisible(done.first);
        await settle(tester, frames: 2);
        // On a low screen the report reaches under the bottom bar: the header
        // is then not tappable by position, so its own handler is called.
        final header = tester.widget<InkWell>(find.ancestor(of: done.first, matching: find.byType(InkWell)).first);
        header.onTap!();
        await settle(tester, frames: 4);
        // And the lines of "Done" are scrolled above the bar.
        final list = find.descendant(
            of: find.byKey(ValueKey(size == portrait ? 'roundReportSheet' : 'roundReport')), matching: find.byType(Scrollable));
        await tester.drag(list.first, const Offset(0, -2000));
        await settle(tester, frames: 3);
      }
      await settle(tester, frames: 4);
      expect(find.textContaining('Era reached'), findsOneWidget);
      await shoot(tester, 'era-ui/06-round-report-era-research-$label');
    });
  }

  // The report with a technology that changed hands, drawn over the game (the
  // report is made from two real states with the app's own comparison).
  shotTest('round report with a traded technology', (tester) async {
    final me = EraScenario.me;
    final before = EraScenario.beforeGate(base);
    final traded = TechTree.standard.byId('engineering')!;
    var after = before.copyWith(turn: before.turn + 1);
    after = ResearchRules.grant(after, me, traded.id);
    after = after.copyWith(
        diplomacy: after.diplomacy.copyWith(techTransfers: [
      ...after.diplomacy.techTransfers,
      TechTransfer(before.turn, EraScenario.rival3, me, traded.id),
    ]));
    final report = RoundReport(after.turn, me, RoundReport.researchNews(before, after, me));
    await open(tester, after, size: landscape);
    final theme = HudStyle.theme(Theme.of(screen(tester)));
    // The same panel the game screen puts the report in.
    final overlay = OverlayEntry(
      builder: (_) => Theme(
        data: theme,
        child: Positioned(
          top: 70,
          right: 10,
          child: Material(
            color: Colors.transparent,
            child: HudPanel(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              color: const Color(0xFA131A24),
              child: SizedBox(
                  width: 420,
                  child: RoundReportView(report: report, onLookAt: (_) {}, onClose: () {}, big: false)),
            ),
          ),
        ),
      ),
    );
    Overlay.of(screen(tester)).insert(overlay);
    await settle(tester, frames: 4);
    await tester.tap(find.textContaining('DONE'));
    await settle(tester, frames: 4);
    expect(find.textContaining('Technology traded'), findsOneWidget);
    await shoot(tester, 'era-ui/06b-round-report-technology-traded-phone-landscape');
    overlay.remove();
  });

  // 07 The rival card ----------------------------------------------------------------------------
  /// The diplomacy window over the game, scrolled to the era block of Rival 3.
  /// The computer players play one round first (they need their plans to
  /// answer); [change] then changes the state of that round.
  Future<ProviderContainer> rivalCard(WidgetTester tester, GameState state, Size size,
      {GameState Function(GameState)? change, bool show = true}) async {
    final c = await open(tester, state, size: size);
    for (final id in [EraScenario.rival1, EraScenario.rival2, EraScenario.rival3]) {
      c.read(gameStateProvider.notifier).setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
    c.read(gameControllerProvider).endTurn();
    await settle(tester, frames: 6);
    ScaffoldMessenger.of(screen(tester)).clearSnackBars();
    // The rivals of the scenario have no library, so the end of the round made
    // them forget what they know: put their research back (it is the point of
    // the cards).
    final after = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).loadGameState(after.copyWith(research: {
      ...after.research,
      for (final id in [EraScenario.rival1, EraScenario.rival2, EraScenario.rival3]) id: state.researchOf(id),
    }));
    await settle(tester, frames: 4);
    if (change != null) {
      c.read(gameStateProvider.notifier).loadGameState(change(c.read(gameStateProvider)));
      await settle(tester, frames: 4);
    }
    if (!show) return c;
    Diplomacy3D.show(screen(tester));
    await settle(tester, frames: 8);
    final f = find.byKey(ValueKey('rival-era-${EraScenario.rival3}'));
    await tester.scrollUntilVisible(f, 150,
        scrollable: find.descendant(of: find.byType(Diplomacy3D), matching: find.byType(Scrollable)).first);
    Scrollable.ensureVisible(tester.element(f), alignment: 0.0, duration: Duration.zero);
    await settle(tester, frames: 4);
    return c;
  }

  for (final (label, size) in sizes) {
    shotTest('rival card $label', (tester) async {
      await rivalCard(tester, base, size);
      await shoot(tester, 'era-ui/07-rival-card-era-catch-up-$label');
    });
  }

  Technology tradable(GameState s) => RivalEraBlock.missing(s, EraScenario.me, EraScenario.rival3)
      .firstWhere((t) => TechTradeRules.problem(s, EraScenario.me, EraScenario.rival3, DealTerms(techGet: t.id)) == null);

  // 08 The deal builder with a technology --------------------------------------------------------
  for (final (label, size) in sizes) {
    shotTest('deal builder with a technology $label', (tester) async {
      final c = await rivalCard(tester, base, size);
      final tech = tradable(c.read(gameStateProvider));
      await tapChip(tester, tech.id);
      expect(find.byKey(const ValueKey('deal-builder')), findsOneWidget);
      expect(find.byKey(const ValueKey('deal-tech-take')), findsOneWidget);
      await tapKey(tester, 'deal-quick-100', frames: 6);
      Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('deal-tech-take'))), alignment: 0.0, duration: Duration.zero);
      await settle(tester, frames: 3);
      await shoot(tester, 'era-ui/08-deal-builder-technology-preselected-$label');
    });
  }

  // The time window: a technology came from this rival one round ago.
  GameState windowed(GameState s) => s.copyWith(
          diplomacy: s.diplomacy.copyWith(techTransfers: [
        TechTransfer(s.turn - 1, EraScenario.rival3, EraScenario.me, EraScenario.era(2).first),
      ]));

  for (final (label, size) in sizes) {
    shotTest('deal builder blocked by the time window $label', (tester) async {
      final c = await rivalCard(tester, base, size, change: windowed);
      final tech = RivalEraBlock.missing(c.read(gameStateProvider), EraScenario.me, EraScenario.rival3).first;
      await tapChip(tester, tech.id);
      expect(find.byKey(const ValueKey('deal-block-reason')), findsOneWidget);
      expect(find.textContaining('Time window: next trade in 2 rounds'), findsOneWidget);
      Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('deal-block-reason'))), alignment: 0.3, duration: Duration.zero);
      await settle(tester, frames: 3);
      await shoot(tester, 'era-ui/09-deal-builder-time-window-$label');
    });
  }

  shotTest('technology to give: era too high, bought lately', (tester) async {
    // Rival 1 (a pact) stands in era II; one of my technologies was bought lately.
    final me = EraScenario.me;
    final bought = EraScenario.era(2).last;
    final s = base.copyWith(
        diplomacy: base.diplomacy.copyWith(techTransfers: [TechTransfer(base.turn - 6, EraScenario.rival2, me, bought)]));
    await open(tester, s, size: landscape);
    DealBuilder.show(screen(tester), me: me, other: EraScenario.rival1, otherName: 'Rival 1');
    await settle(tester, frames: 6);
    await tapKey(tester, 'deal-tech-give', frames: 6);
    expect(find.byKey(const ValueKey('tech-picker')), findsOneWidget);
    await tester.drag(find.descendant(of: find.byKey(const ValueKey('tech-picker')), matching: find.byType(ListView)), const Offset(0, -2000));
    await settle(tester, frames: 3);
    await shoot(tester, 'era-ui/10-technology-picker-reasons-phone-landscape');
  });

  shotTest('deal builder at text scale 1.3', (tester) async {
    await open(tester, base, size: landscape, textScale: 1.3);
    final tech = RivalEraBlock.missing(base, EraScenario.me, EraScenario.rival3)
        .firstWhere((t) => TechTradeRules.problem(base, EraScenario.me, EraScenario.rival3, DealTerms(techGet: t.id)) == null);
    DealBuilder.show(screen(tester),
        me: EraScenario.me, other: EraScenario.rival3, otherName: 'Rival 3', initial: DealTerms(techGet: tech.id));
    await settle(tester, frames: 8);
    await shoot(tester, 'era-ui/08c-deal-builder-text-1.3-phone-landscape');
  });
}
