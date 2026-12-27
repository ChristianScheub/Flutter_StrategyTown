// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart' show ControlMode;
import 'package:flutter_city_frontend/services/recording/recording_session.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/capital_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/give_up.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

/// Giving up, as the player sees it: the ways out of the countdown, the question, the end and taking it back.
void main() {
  Building city(int x, int y, {String owner = 'player'}) =>
      Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  /// Two players with two cities each, in round 20; the first city of each is its capital.
  GameState start() {
    final buildings = [city(4, 4), city(4, 14), city(18, 4, owner: 'ai_player'), city(18, 14, owner: 'ai_player')];
    return world(testMap(), [unitAt(UnitType.farmer, 3, 3, id: 'f')], buildings: buildings, war: true)
        .copyWith(turn: 20, capitals: {'player': buildings[0].id, 'ai_player': buildings[2].id});
  }

  /// [start] with the capital of the player taken: the countdown runs.
  GameState lost() {
    final s = start();
    return CombatRules.captureBuilding(s, s.buildings[0], 'ai_player');
  }

  Future<void> wait(WidgetTester tester, [int times = 6]) async {
    for (var i = 0; i < times; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    expect(f, findsOneWidget, reason: key);
    await tester.ensureVisible(f);
    await wait(tester, 1);
    await tester.tap(f);
    await wait(tester);
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => DeveloperMode.instance = DeveloperMode());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    await wait(tester);
    for (var i = 0; i < 4 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first);
      await wait(tester, 2);
    }
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
    return c;
  }

  for (final developer in [true, false]) {
  testWidgets('from the countdown: the ways out, the question, the end, and back again (developer mode: $developer)', (tester) async {
    DeveloperMode.instance = DeveloperMode(developer);
    final c = await open(tester, lost());
    final before = c.read(gameStateProvider);
    expect(RecordingSession.current, developer ? isNotNull : isNull);
    final lines = RecordingSession.current?.lines.length;

    await tap(tester, 'capital-options');
    expect(find.text('16 rounds left'), findsOneWidget);
    expect(find.textContaining('Then your realm goes to'), findsOneWidget);
    expect(find.textContaining('You can see 0 fighters there.'), findsOneWidget);
    expect(find.byKey(const ValueKey('give-up-choose')), findsNothing);
    await tap(tester, 'give-up-options-yes');
    expect(find.text('Give up this game?'), findsOneWidget);
    await tap(tester, 'give-up-yes');
    await wait(tester, 16);

    expect(c.read(gameStateProvider).isGameOver, isTrue);
    expect(find.text('Your reign ends here, in round 20.'), findsOneWidget);
    await tap(tester, 'gameEndUndo');

    expect(find.byKey(const Key('gameOverTitle')), findsNothing);
    expect(c.read(gameStateProvider), before);
    expect(c.read(giveUpUndoProvider), isNull);
    expect(RecordingSession.current?.lines.length, lines);
    expect(find.byType(CapitalPanel), findsOneWidget);
  });
  }

  testWidgets('"Keep playing" changes nothing', (tester) async {
    final c = await open(tester, lost());
    final before = c.read(gameStateProvider);
    await tap(tester, 'capital-options');
    await tap(tester, 'give-up-options-yes');
    await tap(tester, 'give-up-keep');
    expect(c.read(gameStateProvider), before);
    expect(find.byKey(const ValueKey('give-up-confirm')), findsNothing);
  });

  testWidgets('from More: Game, Give up; looking at the map keeps the way back', (tester) async {
    final c = await open(tester, start());
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    expect(find.text('save, load, give up'), findsOneWidget);
    await tap(tester, 'more-saveload');
    expect(find.text('counts as defeat'), findsOneWidget);
    await tap(tester, 'more-give_up');
    await tap(tester, 'give-up-yes');
    await wait(tester, 16);
    expect(c.read(gameStateProvider).isGameOver, isTrue);

    await tap(tester, 'gameEndMap');
    await tap(tester, 'resultsButton');
    await tap(tester, 'gameEndUndo');
    expect(c.read(gameStateProvider).isGameOver, isFalse);
  });

  testWidgets('the search of More finds it by other words', (tester) async {
    await open(tester, start());
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'surrender');
    await wait(tester);
    expect(find.byKey(const ValueKey('found-more-give_up')), findsOneWidget);
  });

  testWidgets('there is nothing to give up in the first round', (tester) async {
    await open(tester, start().copyWith(turn: 1));
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    await tap(tester, 'more-saveload');
    expect(find.byKey(const ValueKey('more-give_up')), findsNothing);
  });

  testWidgets('with another person at the screen: that one plays on, and there is no way back', (tester) async {
    var s = start();
    s = s.copyWith(playerManager: s.playerManager.addPlayer(Player.human(id: 'friend', name: 'Friend')));
    s = s.copyWith(units: [...s.units, unitAt(UnitType.settler, 12, 12, owner: 'friend', id: 'friend-settler')]);
    final c = await open(tester, s);
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    await tap(tester, 'more-saveload');
    await tap(tester, 'more-give_up');
    final me = s.playerManager.getPlayer('player')!.name;
    expect(find.text('Give up as $me?'), findsOneWidget);
    expect(find.textContaining('The computer takes over the country'), findsOneWidget);
    await tap(tester, 'give-up-yes');
    final after = c.read(gameStateProvider);
    expect(after.isGameOver, isFalse);
    expect(after.currentPlayerId, 'friend');
    expect(after.isHumanPlayer('player'), isFalse);
    expect(c.read(giveUpUndoProvider), isNull);
    expect(find.byKey(const Key('gameOverTitle')), findsNothing);
    expect(find.textContaining('gave up'), findsOneWidget);
  });

  testWidgets('a round that is under way is let finish first, and the computer stops playing on its own', (tester) async {
    final c = await open(tester, start());
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withMode(ControlMode.full));
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    await tap(tester, 'more-saveload');
    await tap(tester, 'more-give_up');
    c.read(turnRunningProvider.notifier).state = true;
    await tap(tester, 'give-up-yes');
    expect(c.read(gameStateProvider).isGameOver, isFalse);
    expect(hub.settings.mode, ControlMode.manual);

    c.read(turnRunningProvider.notifier).state = false;
    await wait(tester, 16);
    expect(c.read(gameStateProvider).isGameOver, isTrue);
    expect(find.byKey(const ValueKey('gameEndUndo')), findsOneWidget);
  });

  testWidgets('giving up saves nothing by itself: what is resumed later is what was saved before', (tester) async {
    await open(tester, start());
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await wait(tester);
    await tap(tester, 'more-saveload');
    await tap(tester, 'more-give_up');
    await tap(tester, 'give-up-yes');
    await wait(tester, 16);
    expect(await SaveGameService.getSaveList(), isEmpty);
  });

  testWidgets('with full stores the sheet names a new capital', (tester) async {
    var s = lost();
    var rich = s.getPlayerResources('player');
    for (final t in CapitalRules.priceResources) {
      rich = rich.add(t, 1000);
    }
    s = s.updatePlayerResources('player', rich);
    final c = await open(tester, s);
    await tap(tester, 'capital-options');
    expect(find.text('Your stores pay for it.'), findsOneWidget);
    await tap(tester, 'give-up-choose');
    final other = s.buildings.firstWhere((b) => b.position == const Position(x: 4, y: 14));
    await tap(tester, 'give-up-city-${other.id}');
    await tap(tester, 'capital-confirm');
    expect(c.read(gameStateProvider).capitals['player'], other.id);
    expect(c.read(gameStateProvider).capitalClaims, isEmpty);
  });
}
