import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/air/air_draft.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screenshots/shot_tools.dart' show settle;

const _base = Position(x: 0, y: 0);

GameState _world() => GameState(
      map: TileMap(),
      buildings: [
        Building.create(BuildingType.airfield, _base, ownerID: 'player'),
        Building.create(BuildingType.airfield, const Position(x: 4, y: 0), ownerID: 'player'),
        // (with nothing left of the opponent the game would be over)
        Building.create(BuildingType.cityCenter, const Position(x: 30, y: 30), ownerID: 'ai_player'),
        Building.create(BuildingType.cityCenter, const Position(x: -9, y: 0), ownerID: 'player'),
      ],
      units: [UnitFactory.createUnit(UnitType.fighter, _base, ownerID: 'player')],
      resources: ResourcesCollection.initial(),
      cameraPosition: _base,
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );

void main() {
  Future<ProviderContainer> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.saveEraCoachSeen(true);
    await SettingsService.saveCoachSeen('air');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final state = _world();
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    await settle(tester, frames: 30, realMs: 40);
    container.read(airDraftProvider.notifier).state = AirDraft(
        playerId: 'player', order: AirOrder.relocate, unitIds: [state.units.single.id], base: _base);
    await settle(tester, frames: 5, realMs: 40);
    expect(find.byKey(const ValueKey('mapPickBar')), findsOneWidget);
    return container;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('Esc ends an order of aircraft', (tester) async {
    final container = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(container.read(airDraftProvider), isNull);
    await close(tester);
  });

  testWidgets('the next round ends an order of aircraft', (tester) async {
    final container = await open(tester);
    final state = container.read(gameStateProvider);
    container.read(gameStateProvider.notifier).loadGameState(state.copyWith(turn: state.turn + 1));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(airDraftProvider), isNull);
    await close(tester);
  });
}
