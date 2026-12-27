import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/air_flights_overlay.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screenshots/shot_tools.dart' show settle;

/// Ends the round with [next] instead of letting the others play it.
class _Round extends GameController {
  final Ref ref;
  final GameState next;
  _Round(this.ref, this.next) : super(ref);

  @override
  Future<void> endTurnAsync() async => ref.read(gameStateProvider.notifier).updateState(next);
}

const _home = Position(x: 0, y: 0), _near = Position(x: 2, y: 0);

void main() {
  testWidgets('with fog, a foreign aircraft flies in the colour its owner has on the map', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.saveEraCoachSeen(true);
    await SettingsService.saveCoachSeen('air');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Two opponents: the first by id was never met, the second stands next to the player's city.
    final state = GameState(
        map: TileMap(),
        buildings: [
          Building.create(BuildingType.cityCenter, _home, ownerID: 'player'),
          Building.create(BuildingType.cityCenter, const Position(x: 30, y: 30), ownerID: 'ai_player'),
        ],
        units: [UnitFactory.createUnit(UnitType.fighter, _near, ownerID: 'zz_met')],
        resources: ResourcesCollection.initial(),
        cameraPosition: _home,
        turn: 3,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        fogOfWar: true);
    const flight = AirFlightRecord(
        round: 3,
        owner: 'zz_met',
        order: AirOrder.scout,
        unitType: UnitType.fighter,
        count: 1,
        from: _near,
        to: _home,
        sawFrom: ['player'],
        sawTo: ['player']);
    final next = state.copyWith(turn: 4, events: state.events.withAirFlight(flight));
    final container = ProviderContainer(overrides: [gameControllerProvider.overrideWith((ref) => _Round(ref, next))]);
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    await settle(tester, frames: 30, realMs: 40);

    tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
    await settle(tester, frames: 3, realMs: 40);
    // The flights of the others wait until the report is closed.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, frames: 3, realMs: 40);

    final overlay = tester.widget<AirFlightsOverlay>(find.byType(AirFlightsOverlay));
    expect(overlay.colorOf('zz_met'), Ui3dTheme.enemyColors.first);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
