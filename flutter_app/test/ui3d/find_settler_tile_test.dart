// "Find settler" in More is there only while the player at the screen has a settler it can take them to.
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const settlerAt = Position(x: 8, y: 28);
const cityAt = Position(x: 14, y: 14);
const sea = Position(x: 8, y: 29);
const elsewhere = Position(x: 30, y: 30);
const chip = ValueKey('quick-settler');

void main() {
  /// Two humans and an AI; only 'player' has a settler.
  GameState start({bool aboard = false}) {
    final at = aboard ? sea : settlerAt;
    return GameState(
      map: testMap(size: 40, tiles: [water(sea.x, sea.y)]),
      units: [
        unitAt(UnitType.settler, at.x, at.y, id: 'me'),
        if (aboard) unitAt(UnitType.galley, sea.x, sea.y, id: 'boat'),
        unitAt(UnitType.soldierTroop, 20, 20, owner: 'friend', id: 'friend-soldier'),
        unitAt(UnitType.settler, 33, 12, owner: 'ai_player', id: 'ai-settler'),
      ],
      cargo: aboard
          ? const {
              'boat': ['me']
            }
          : const {},
      buildings: [Building.create(BuildingType.cityCenter, cityAt, ownerID: 'player')],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager(players: {
        ...PlayerManager.withDefaultPlayersAndAI().players,
        'friend': Player.human(id: 'friend', name: 'Friend', resources: ResourcesCollection.initial()),
      }),
      currentPlayerId: 'player',
    );
  }

  Future<void> frames(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (label, size) in const [('upright', Size(390, 844)), ('sideways', Size(844, 390))]) {
    Future<ProviderContainer> open(WidgetTester tester, GameState state) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues({'setting_coach_slot': true, 'setting_coach_rank': true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(state);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c, child: MaterialApp(theme: AppTheme.lightTheme, home: const GameScreen())));
      await frames(tester, 20);
      for (var i = 0; i < 3 && find.text('Understood').evaluate().isNotEmpty; i++) {
        await tester.tap(find.text('Understood').first);
        await frames(tester, 5);
      }
      return c;
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      debugDefaultTargetPlatformOverride = null;
    }

    Future<void> more(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('barMore')).first);
      await frames(tester, 5);
      expect(find.byKey(const ValueKey('moreSearch')), findsOneWidget);
    }

    Future<void> closeMore(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('hudWindowClose')));
      await frames(tester, 5);
    }

    /// Whether More offers it, at its start and through its search.
    Future<void> expectOffered(WidgetTester tester, bool offered, String why) async {
      await more(tester);
      expect(find.byKey(chip), offered ? findsOneWidget : findsNothing, reason: why);
      await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'settler');
      await frames(tester, 3);
      expect(find.byKey(chip), offered ? findsOneWidget : findsNothing, reason: 'searched, $why');
      await closeMore(tester);
    }

    testWidgets('gone with the last settler, back with a new one ($label)', (tester) async {
      final c = await open(tester, start());
      await expectOffered(tester, true, 'a settler');

      c.read(gameControllerProvider).selectUnit('me');
      await frames(tester);
      c.read(gameControllerProvider).foundCity();
      await frames(tester);
      expect(c.read(gameStateProvider).units.any((u) => u.id == 'me'), isFalse);
      await expectOffered(tester, false, 'the settler has founded a city');

      final s = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).loadGameState(
          s.copyWith(units: [...s.units, unitAt(UnitType.settler, settlerAt.x, settlerAt.y, id: 'new')]));
      await frames(tester);
      await expectOffered(tester, true, 'a new settler');
      await close(tester);
    });

    testWidgets('leads to a settler aboard a ship, which comes into view ($label)', (tester) async {
      final c = await open(tester, start(aboard: true));
      c.read(gameControllerProvider).clearSelection();
      c.read(gameMapControllerProvider)!.jumpToPosition!(elsewhere);
      await frames(tester);
      expect((Offset.zero & size).contains(c.read(gameMapControllerProvider)!.screenOf!(sea)!), isFalse);
      await more(tester);
      await tester.tap(find.byKey(chip));
      await frames(tester, 15);
      expect(c.read(selectionProvider).unitId, 'me');
      final at = c.read(gameMapControllerProvider)!.screenOf!(sea)!;
      expect((Offset.zero & size).contains(at), isTrue, reason: '$at');
      for (final panel in find.byType(ActionPanel3D).evaluate()) {
        final box = panel.renderObject! as RenderBox;
        if (box.size.isEmpty) continue;
        expect((box.localToGlobal(Offset.zero) & box.size).contains(at), isFalse, reason: 'under the panel: $at');
      }
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('only for the player to move ($label)', (tester) async {
      final c = await open(tester, start());
      final s = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).loadGameState(s.copyWith(currentPlayerId: 'friend'));
      await frames(tester);
      await expectOffered(tester, false, 'the other player has no settler');
      c.read(gameStateProvider.notifier).loadGameState(s);
      await frames(tester);
      await expectOffered(tester, true, 'the first player again');
      await close(tester);
    });

    testWidgets('never for the computer player\'s settler ($label)', (tester) async {
      final c = await open(tester, start());
      final s = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).loadGameState(s.copyWith(currentPlayerId: 'ai_player'));
      await frames(tester);
      await expectOffered(tester, false, "the computer player's turn");
      await close(tester);
    });
  }
}
