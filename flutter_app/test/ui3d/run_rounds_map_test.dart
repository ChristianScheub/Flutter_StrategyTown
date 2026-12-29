// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_city_frontend/ui3d/render/profile.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/map_still.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_ai/internals.dart';

/// While rounds run on their own the map is drawn once per round, or once for all rounds that follow each other closely;
/// before, after and when the player does something it is as ever.
void main() {
  for (final (name, stands) in [
    ('rounds that run draw the map once each', Duration.zero),
    ('rounds that run close together share a picture of the map', const Duration(seconds: 1)),
  ]) {
    testWidgets('$name, and the end shows the game as it is', (tester) async {
      CentralPlayers.verbose = false;
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1600, 1000);
      addTearDown(tester.view.reset);
      final onError = FlutterError.onError;
      // (the test font is wider than the game's: a few rows of the panels do not fit)
      FlutterError.onError = (d) {
        if (!'${d.exception}'.contains('overflowed')) onError!(d);
      };
      GameRng.seed(3);
      final c = ProviderContainer(overrides: [mapRedrawInRunsProvider.overrideWithValue(stands)]);
      addTearDown(c.dispose);
      c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: 'DEU');
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      GameMap3D map() => tester.widget(find.byType(GameMap3D));
      bool still() => tester.widget<MapStill>(find.byType(MapStill)).still;
      List<String> mine(Iterable<Unit> units) => [for (final u in units) '${u.id} ${u.position.x},${u.position.y}'];
      void expectCurrent() {
        final s = c.read(gameStateProvider);
        expect(mine(map().units), mine(s.units.where((u) => u.ownerID == s.currentPlayerId)));
        expect(map().buildings, s.buildings.where((b) => b.ownerID == s.currentPlayerId).toList());
      }

      final runner = c.read(modeRunnerProvider);
      runner.handOver(const FullSettings(level: 'hard'));
      await tester.pump(const Duration(seconds: 2));
      expect(still(), isFalse, reason: 'a round to confirm is drawn as ever');
      expectCurrent();

      const rounds = 5;
      final start = c.read(gameStateProvider).turn;
      final paints = Ui3dProfile.scenePaints;
      runner.confirm(runRounds: rounds);
      var frames = 0;
      // Until the last round's turn, which is drawn as ever again.
      while (runner.running && frames < 200) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
        if (!runner.running) break;
        expect(still(), isTrue);
        expect(map().selectedUnitId, isNull);
        if (c.read(gameStateProvider).turn > start && !c.read(turnRunningProvider)) {
          // What the player does meanwhile shows at once.
          final s = c.read(gameStateProvider);
          final unit = s.units.firstWhere((u) => u.ownerID == s.currentPlayerId);
          c.read(gameControllerProvider).selectUnit(unit.id);
          await tester.pump();
          expect(map().selectedUnitId, unit.id);
          c.read(gameControllerProvider).clearSelection();
          await tester.pump();
          runner.stopAfterRound();
          await tester.pump();
          expect(still(), isFalse, reason: 'a stop shows the game as it is at once');
          expectCurrent();
          break;
        }
      }
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // A whole run: one paint a round (and one as the run begins), though the screen draws more often than that. The pumps
      // are shorter than the pause a round ends with (TurnService.firstBreath), so there are frames within a round.
      expect(still(), isFalse);
      final from = c.read(gameStateProvider).turn;
      final before = Ui3dProfile.scenePaints;
      runner.confirm(runRounds: rounds);
      var during = 0, drawn = 0;
      while (runner.running && during < 200) {
        await tester.pump(const Duration(milliseconds: 4));
        during++;
        if (runner.running) drawn = Ui3dProfile.scenePaints - before;
      }
      final turned = c.read(gameStateProvider).turn - from;
      expect(turned, greaterThanOrEqualTo(rounds - 2));
      if (stands == Duration.zero) {
        expect(drawn, inInclusiveRange(turned - 1, turned + 1), reason: '$during frames, $turned rounds');
      } else {
        // The whole run is shorter than a picture stands: the one it began with, and no other.
        expect(drawn, inInclusiveRange(1, 2), reason: '$during frames, $turned rounds');
      }
      expect(during, greaterThan(drawn + 2), reason: 'there were frames that left the map alone');
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(still(), isFalse);
      expectCurrent();
      expect(Ui3dProfile.scenePaints, greaterThan(paints));
      FlutterError.onError = onError;
    });
  }
}
