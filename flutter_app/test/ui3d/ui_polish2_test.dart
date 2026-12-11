// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/edge_fade.dart';
import 'package:flutter_city_frontend/ui3d/hud/tile_strip_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  ActionPanel3D panel(GameState s) => ActionPanel3D(
        gameState: s,
        selection: ResolvedSelection(Selection.none, s),
        details: const SizedBox(),
        onFoundCity: () {},
        onHarvest: () {},
        onBuild: (_) {},
        onTrain: (_) {},
        onUpgrade: () {},
        onRepairWall: () {},
        onLayMine: () {},
        onClose: () {},
      );
  List<PanelAction> unitActions(GameState s, String id) =>
      ActionPanel3D.actionsFor(s, ResolvedSelection(Selection(unitId: id), s), panel(s));

  group('build reasons', () {
    test('too few actions is said as such, with when it can build', () {
      final commander = unitAt(UnitType.commander, 3, 3, id: 'c');
      final s = world(testMap(), [commander.copyWith(actionsLeft: 1)]);
      final barracks = unitActions(s, 'c').firstWhere((a) => a.builds == BuildingType.barracks);
      expect(barracks.blocked, 'Needs 2 actions');
      expect(ActionPanel3D.buildHint(unitActions(s, 'c')), 'Barracks need 2 actions. It can build next round.');
    });

    test('the tile hint names the building', () {
      // A building already stands there.
      final s = world(
          testMap(tiles: [const Tile(position: Position(x: 3, y: 3), type: TileType.grass, hasBuilding: true)]),
          [unitAt(UnitType.commander, 3, 3, id: 'c')]);
      expect(ActionPanel3D.buildHint(unitActions(s, 'c')), startsWith('Barracks need free land'));
    });
  });

  group('saves', () {
    test('the default name says the round and the time; the kind of each save', () {
      final s = world(testMap(), const []);
      expect(SaveGameService.defaultName(s, DateTime(2026, 1, 2, 9, 5)), 'Round 3 · 9:05');
      expect(SaveGameService.kindOf('Quick Save'), 'Quick save');
      expect(SaveGameService.kindOf('${SaveGameService.autoSaveName} 3'), 'Autosave');
      expect(SaveGameService.kindOf('My base'), 'Saved');
    });
  });

  testWidgets('how to play: four steps under a gold header with a close button', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HowToPlayDialog())));
    expect(find.text('How to play'), findsOneWidget);
    for (final (_, title, _) in HowToPlayDialog.steps) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.byTooltip('Close'), findsOneWidget);
  });

  testWidgets('the chip strip fades out when there is more than fits', (tester) async {
    tester.view.physicalSize = const Size(300, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TileStrip3D(items: [
      for (var i = 0; i < 6; i++)
        TileStripItem(key: ValueKey('chip$i'), icon: const SizedBox(), label: 'Lumberjack $i', onTap: () {}),
    ]))));
    await tester.pump();
    expect(find.byType(EdgeFadeRow), findsOneWidget);
    expect(find.byKey(const ValueKey('edgeFadeMore')), findsOneWidget);
  });
}
