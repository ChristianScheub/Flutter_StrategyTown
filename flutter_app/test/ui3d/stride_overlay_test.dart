import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('the full stride-2 reach uses one scene painter', (tester) async {
    final state = GameState.empty();
    var map = state.map;
    for (var x = -18; x <= 18; x++) {
      for (var y = -18; y <= 18; y++) {
        final position = Position(x: x, y: y);
        map = map.withTile(Tile(position: position, type: TileType.grass));
      }
    }
    const owner = 'player';
    const origin = Position(x: 0, y: 0);
    final tank = UnitFactory.createUnit(
      UnitType.lightTank,
      origin,
      ownerID: owner,
    );
    final normal = state.copyWith(
      map: map,
      units: [tank],
      currentPlayerId: owner,
    );
    final modern = normal.copyWith(
      research: {
        owner: const PlayerResearch(completed: {'exoskeletons'}),
      },
    );
    final ordinaryReach = MovementRules.validMoves(normal, tank);
    final modernReach = MovementRules.validMoves(modern, tank);
    expect(ordinaryReach, hasLength(180));
    expect(modernReach, hasLength(684));

    final controller = GameMapController();
    Widget host(List<Position> moves) => MaterialApp(
      home: GameMap3D(
        controller: controller,
        map: map,
        units: [tank],
        buildings: const [],
        cameraPosition: origin,
        selectedUnitId: tank.id,
        validMovePositions: moves,
        onTileTap: (_) {},
        onUnitTap: (_) {},
        onBuildingTap: (_) {},
      ),
    );
    final painter = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is ScenePainter,
    );
    await tester.pumpWidget(host(ordinaryReach));
    // Once the camera rests the map is split into its still and moving layers: count from then on.
    await tester.pump(const Duration(milliseconds: 300));
    expect(painter, findsOneWidget);
    final ordinaryWidgets = find.byType(CustomPaint).evaluate().length;
    await tester.pumpWidget(host(modernReach));
    expect(painter, findsOneWidget);
    expect(find.byType(CustomPaint).evaluate().length, ordinaryWidgets);
    expect(
      (tester.widget<CustomPaint>(painter).painter! as ScenePainter)
          .overlay
          .moves,
      modernReach,
    );
  });
}
