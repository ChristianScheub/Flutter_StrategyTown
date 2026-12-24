import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/territory_layer.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show OwnerColors;
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/render/world_picture.dart' show WorldLand;
import 'package:flutter_city_frontend/ui_scene/overlays/ground_shapes.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/territory_plan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Grass from -20 to 30 (x) and -12 to 12 (y); [water] is water. My city at (0,0) (land: diamond of radius 5), the rival's at (9,0)
/// (land x 4 to 14: the two lands meet at x 4/5).
GameState world({Set<Position> water = const {}, List<Building> extra = const []}) {
  final map = TileMap(seed: 1).withTiles([
    for (var x = -20; x <= 30; x++)
      for (var y = -12; y <= 12; y++) Tile(position: pos(x, y), type: water.contains(pos(x, y)) ? TileType.water : TileType.grass),
  ]);
  return GameState.empty().copyWith(
    map: map,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'player'),
      Building.create(BuildingType.cityCenter, pos(9, 0), ownerID: 'ai_player'),
      ...extra,
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    turn: 10,
  );
}

void main() {
  setUp(() => GameRng.seed(1));

  test('a line along the edge of every land; where two lands meet it is told once, with both owners', () {
    final v = TerritoryView.of(world(), 'player')!;
    expect(v.me, 'player');
    expect(v.edges.every((e) => e.owner == 'player' || e.owner == 'ai_player'), isTrue);
    // Free land on the far side of my land: a line from my side.
    expect(v.edges.any((e) => e.owner == 'player' && e.other == null && e.x == -5 && e.y == 0 && e.dx == -1), isTrue);
    // My land and the rival's meet: the edge is told from the side of the smaller id ('ai_player' < 'player').
    final shared = v.edges.where((e) => e.other != null).toList();
    expect(shared, isNotEmpty);
    expect(shared.every((e) => e.owner == 'ai_player' && e.other == 'player'), isTrue);
    expect(v.others, {'ai_player'});
    expect(v.band.map((b) => b.$2).toSet(), {'player', 'ai_player'});
  });

  test('says whose land a tile is, as the player knows it: one question for the picture of the world, no list', () {
    final s = world();
    final v = TerritoryView.of(s, 'player')!;
    expect(v.ownerAt(0, 0), 'player');
    expect(v.ownerAt(3, 0), 'player');
    expect(v.ownerAt(12, 0), 'ai_player');
    expect(v.ownerAt(0, 9), isNull, reason: 'free land');
    expect(v.ownerAt(100, 100), isNull, reason: 'outside the map');
    // Only what the player has explored: a tile the mask hides has no owner.
    final masked = TerritoryView.of(s, 'player', seen: (x, y) => x < 6, seenStamp: 'half')!;
    expect(masked.ownerAt(0, 0), 'player');
    expect(masked.ownerAt(12, 0), isNull, reason: 'not explored: not known');
    // The question is the answer of the territory: the same as the lists of the view say.
    for (final (p, owner) in v.land.take(200)) {
      expect(v.ownerAt(p.x, p.y), owner);
    }
  });

  test('the land of the picture of the world is painted again when the colours of the opponents change, and not when they do not', () {
    final v = TerritoryView.of(world(), 'player')!;
    WorldLand land(List<String> opponents) => WorldLand.of(v, colors: OwnerColors.of(opponents));
    // The opponent 'ai_player' is the first of the opponents the map knows of: its colour is the first one.
    expect(land(['ai_player']).colorsKey, land(['ai_player']).colorsKey);
    // An opponent with a smaller id is seen later (fog of war): 'ai_player' is the second one now and has another colour, so the picture is
    // another one (though the land and the opponents with land in the view are the same).
    expect(land(['ai_player']).colorOf('ai_player'), isNot(land(['a_other', 'ai_player']).colorOf('ai_player')));
    expect(land(['ai_player']).colorsKey, isNot(land(['a_other', 'ai_player']).colorsKey));
    // An opponent whose land is not in the view and who does not move the colour of the others does not change the picture.
    expect(land(['ai_player']).colorsKey, land(['ai_player', 'zz_far']).colorsKey);
  });

  test('no line along a coast: land next to water is not bordered, land next to land is', () {
    final sea = {for (var x = -8; x <= -6; x++) for (var y = -12; y <= 12; y++) pos(x, y)};
    final v = TerritoryView.of(world(water: sea), 'player')!;
    expect(v.edges.any((e) => e.owner == 'player' && e.dx == -1 && e.x == -5), isFalse, reason: 'the sea at x -6 is no border');
    expect(v.edges.any((e) => e.owner == 'player' && e.dx == 0 && e.dy == -1 && e.y == -5 && e.x == 0), isTrue,
        reason: 'the land to the north is bordered');
  });

  test('only what the player has explored; and the same view for the same land', () {
    final s = world();
    final all = TerritoryView.of(s, 'player', seenStamp: 1)!;
    final some = TerritoryView.of(s, 'player', seen: (x, y) => x < 0, seenStamp: 2)!;
    expect(some.edges.length, lessThan(all.edges.length));
    expect(some.edges.every((e) => e.x < 0 || e.x + e.dx < 0), isTrue);
    final again = TerritoryView.of(s, 'player', seen: (x, y) => x < 0, seenStamp: 2)!;
    expect(identical(again, some), isTrue, reason: 'made once');
    expect(TerritoryView.of(GameState.empty().copyWith(map: s.map), 'player'), isNull, reason: 'no land, no view');
  });

  test('no fog: without a mask the whole land is drawn; with one, only what is explored, and the band stays inside it', () {
    final s = world();
    final all = TerritoryView.of(s, 'player')!;
    final masked = TerritoryView.of(s, 'player', seen: (x, y) => x <= 0, seenStamp: 'half')!;
    expect(masked.edges.length, lessThan(all.edges.length));
    expect(masked.band.every((b) => b.$1.x <= 0), isTrue, reason: 'no tint on ground that is not explored');
    expect(identical(TerritoryView.of(s, 'player'), all), isTrue, reason: 'the unmasked view is made once');
    // Exploring a little more that adds no border keeps the very same view (the mesh of the realistic map is not made again).
    final more = TerritoryView.of(s, 'player', seen: (x, y) => x <= 0, seenStamp: 'half, one more tile');
    expect(identical(more, masked), isTrue);
  });

  test('two players across a strait: no line along the shore, a line across open water between them', () {
    // A strait: water at x 3 to 5 between my land (to x 4 at y 0, but the sea tiles are claimed too) and the rival's.
    final strait = {for (var x = 3; x <= 5; x++) for (var y = -12; y <= 12; y++) pos(x, y)};
    final v = TerritoryView.of(world(water: strait), 'player')!;
    for (final e in v.edges.where((e) => e.other != null)) {
      final wet = (int x, int y) => strait.contains(pos(x, y));
      expect(wet(e.x, e.y), wet(e.x + e.dx, e.y + e.dy), reason: 'the shore between land and sea has no line (${e.x},${e.y})');
    }
  });

  test('a wall of a rival in my land is a one-tile enclave with a line round it', () {
    final wall = Building.create(BuildingType.wall, pos(0, 3), ownerID: 'ai_player');
    final v = TerritoryView.of(world(extra: [wall]), 'player')!;
    expect(v.edges.where((e) => e.x == 0 && e.y == 3).length, 4, reason: 'four sides, each a border with the owner of the land around');
  });

  test('the tile card says whose land it is and what applies there', () {
    var s = world();
    expect(ActionPanel3D.landLine(s, pos(0, 1)), 'Your land');
    expect(ActionPanel3D.landLine(s, pos(25, 0)), isNull, reason: 'land nobody holds');
    expect(ActionPanel3D.landLine(s, pos(12, 0)), contains('closed to your troops'));
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war)));
    expect(ActionPanel3D.landLine(s, pos(12, 0)), contains('at war: open to your troops'));
    s = s.copyWith(diplomacy: s.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.alliance)));
    expect(ActionPanel3D.landLine(s, pos(12, 0)), contains('allied'));
    final peace = world();
    final passage = Deal('player', 'ai_player', const DealTerms(passage: true, rounds: 10), 5, 15);
    expect(ActionPanel3D.landLine(peace.copyWith(diplomacy: peace.diplomacy.copyWith(deals: [passage])), pos(12, 0)), contains('right of passage'));
  });

  test('the round report tells of land won and lost', () {
    final before = world();
    final grown = before.copyWith(buildings: [
      for (final b in before.buildings)
        if (b.ownerID == 'player') b.upgrade().upgrade().upgrade() else b,
    ]);
    final won = RoundReport.landNews(before, grown, 'player');
    expect(won.single.text, startsWith('Your land grew by '));
    final lostBuildings = before.copyWith(buildings: [for (final b in before.buildings) if (b.ownerID != 'player') b]);
    final lost = RoundReport.landNews(before, lostBuildings, 'player');
    expect(lost.single.text, startsWith('Your land shrank by '));
    expect(RoundReport.landNews(before, before, 'player'), isEmpty);
    // Land of the rival that grows is no news of mine.
    expect(RoundReport.landNews(lostBuildings, lostBuildings, 'player'), isEmpty);
  });

  testWidgets('the switch under the globe button flips the layer and says what it does', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(territoryLayerProvider), isTrue, reason: 'on by default');
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TerritoryLayerButton(
                on: ref.watch(territoryLayerProvider), onPressed: () => ref.read(territoryLayerProvider.notifier).update((v) => !v)),
          ),
        ),
      ),
    ));
    expect(find.byTooltip('Hide borders'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('territory-layer')));
    await tester.pump();
    expect(container.read(territoryLayerProvider), isFalse);
    expect(find.byTooltip('Show borders'), findsOneWidget);
  });

  group('the plan of the realistic map', () {
    test('draws the band and the lines, equal for the same view', () {
      final v = TerritoryView.of(world(), 'player')!;
      final plan = TerritoryPlan.of(v, OwnerColors.of({'ai_player'}))!;
      final out = ShapeBuffer();
      for (final _ in plan.build(out, (x, z) => 0)) {}
      expect(out.isEmpty, isFalse);
      expect(TerritoryPlan.of(v, OwnerColors.of({'ai_player'})), plan);
      expect(TerritoryPlan.of(v, OwnerColors.of({'ai_player', 'aaa'})), isNot(plan), reason: 'another palette is another plan');
      expect(plan.colors.keys.toSet(), {'player', 'ai_player'});
      expect(TerritoryPlan.of(null, OwnerColors.of(const {})), isNull);
      expect(TerritoryPlan.of(v, OwnerColors.of({'ai_player'}), far: true), isNot(plan), reason: 'zoomed far out: wider lines');
      expect(TerritoryPlan.farAt(0.8, was: false), isFalse);
      expect(TerritoryPlan.farAt(0.8, was: true), isTrue, reason: 'a margin, so that the lines do not flip');
    });
  });
}
