// Pictures for the "Polish 1" pull request: runs only with
// --dart-define=SCREENSHOTS=true (see docs/pr-screenshots/README.md).
@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'scenario.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  const me = 'ai_player_1';
  late GameState game;

  setUpAll(() async {
    await loadFonts();
    GameRng.seed(5);
    game = withHuman(diplomacyGame(seed: 5, rounds: 40), me).copyWith(aiLevels: {
      'ai_player_2': AiDifficulty.hard.name, // the Adaptive AI
      'ai_player_3': AiDifficulty.hardRules.name,
      'ai_player_4': AiDifficulty.mediumEnhanced.name,
    });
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
    final t = HudStyle.theme(ThemeData.dark());
    // Arrows come from the system font on a device.
    const fallback = ['DejaVuSans'];
    return t.copyWith(textTheme: t.textTheme.apply(fontFamilyFallback: fallback));
  }

  Future<ProviderContainer> show(WidgetTester tester, GameState state, Widget home, {Size size = desktop}) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    useSize(tester, size);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: shootable(MaterialApp(theme: theme(), home: home, debugShowCheckedModeBanner: false)),
    ));
    await settle(tester, frames: 6);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
    });
    return c;
  }

  shotTest('statistics: the level of each computer player', (tester) async {
    await show(tester, game, const Stats3D());
    expect(find.text('Adaptive AI'), findsWidgets);
    expect(find.textContaining('AI AI'), findsNothing);
    await shoot(tester, '01-statistics-level-names');
  });

  shotTest('round report: the pact has ended', (tester) async {
    final other = game.playerManager.playerIds.firstWhere((id) => id != me);
    final before = game.copyWith(
        turn: 40,
        diplomacy: game.diplomacy.withRelation(me, other, const Relation(DiplomaticStatus.pact, since: 30)));
    final after = DiplomacyRules.endOfRound(before.copyWith(turn: 41));
    final report = RoundReport.between(before, after, me);
    expect(report.entries.map((e) => e.text).any((t) => t.startsWith('The pact with')), isTrue);
    await show(
        tester,
        game,
        Scaffold(
            body: Center(
                child: SizedBox(
                    width: 460,
                    height: 360,
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: RoundReportView(report: report, onLookAt: (_) {}, onClose: () {}, big: true))))),
        size: const Size(640, 480));
    await shoot(tester, '02-round-report-pact-ended');
  });

  shotTest('deal builder: the cap follows a big store', (tester) async {
    final other = game.playerManager.playerIds.firstWhere((id) => id != me);
    var s = game.copyWith(currentPlayerId: me);
    s = s.updatePlayerResources(
        me, ResourcesCollection.empty().add(ResourceType.iron, 2500000).add(ResourceType.wood, 1200).add(ResourceType.food, 900000));
    s = s.updatePlayerResources(
        other, ResourcesCollection.empty().add(ResourceType.iron, 400000).add(ResourceType.wood, 90000).add(ResourceType.food, 700000));
    await show(
        tester,
        s,
        Scaffold(
            body: Center(
                child: Dialog(
                    backgroundColor: HudStyle.panelSolid,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
                        child: DealBuilder(me: me, other: other, otherName: 'Rival 1'))))),
        size: const Size(760, 800));
    expect(find.text('Up to 250000 iron at once'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(const ValueKey('give-plus')));
      await tester.pump();
    }
    await settle(tester, frames: 3);
    await shoot(tester, '03-deal-builder-relative-cap');
  });
}
