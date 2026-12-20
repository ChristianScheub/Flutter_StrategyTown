import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/territory_layer.dart';
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/claim_preview.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The border display of design A (concept ConceptBorder.md, 6.4): the signs on the pieces of land, what a tower would do to the
/// land, the window of the flag button and the war question hanging at a tile.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player';

/// Grass from -20 to 30 (x) and -12 to 12 (y). My city at (0,0), the rival's at (9,0): their lands meet at x 4/5. [water] is water.
GameState world({
  DiplomaticStatus status = DiplomaticStatus.peace,
  Set<Position> water = const {},
  List<Building> extra = const [],
  bool passage = false,
}) {
  final map = TileMap(seed: 1).withTiles([
    for (var x = -20; x <= 30; x++)
      for (var y = -12; y <= 12; y++) Tile(position: pos(x, y), type: water.contains(pos(x, y)) ? TileType.water : TileType.grass),
  ]);
  final s = GameState.empty().copyWith(
    map: map,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      Building.create(BuildingType.cityCenter, pos(9, 0), ownerID: rival),
      ...extra,
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 10,
  );
  final related = s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
  return passage
      ? related.copyWith(diplomacy: related.diplomacy.copyWith(deals: [Deal(me, rival, const DealTerms(passage: true, rounds: 10), 5, 15)]))
      : related;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('the signs on the pieces of land', () {
    test('one sign for each big piece of land: the name, the status towards me and whether my troops may enter', () {
      final s = world();
      final v = TerritoryView.of(s, me)!;
      final mine = v.signs.singleWhere((g) => g.owner == me);
      expect(mine.status, isNull);
      expect(mine.open, isTrue);
      final theirs = v.signs.singleWhere((g) => g.owner == rival);
      expect(theirs.name, s.playerManager.getPlayer(rival)!.name);
      expect(theirs.status, DiplomaticStatus.peace);
      expect(theirs.open, isFalse);
      expect(theirs.passage, isFalse);
      expect(Territory.of(s).ownerAt(theirs.at), rival, reason: 'the sign hangs on their land');
      expect(theirs.tiles, greaterThanOrEqualTo(14));
    });

    test('war and an alliance are open land, a pact is closed, a right of passage opens closed land and says so', () {
      bool? open(DiplomaticStatus st, {bool passage = false}) =>
          TerritoryView.of(world(status: st, passage: passage), me)!.signs.singleWhere((g) => g.owner == rival).open;
      expect(open(DiplomaticStatus.war), isTrue);
      expect(open(DiplomaticStatus.alliance), isTrue);
      expect(open(DiplomaticStatus.pact), isFalse);
      expect(open(DiplomaticStatus.pact, passage: true), isTrue);
      final passed = TerritoryView.of(world(passage: true), me)!.signs.singleWhere((g) => g.owner == rival);
      expect(passed.passage, isTrue);
      expect(passed.status, DiplomaticStatus.peace, reason: 'the status stays what it is');
    });

    test('a small piece of land (a lone farm) has no sign; the whole land is listed for the tint', () {
      final s = world(extra: [Building.create(BuildingType.farm, pos(20, 8), ownerID: rival)]);
      final v = TerritoryView.of(s, me)!;
      expect(v.signs.where((g) => g.owner == rival), hasLength(1), reason: 'the city, not the farm');
      expect(v.land.where((t) => t.$2 == rival).length, greaterThan(v.signs.singleWhere((g) => g.owner == rival).tiles - 1));
      final claimed = <Position>{};
      Territory.of(s).forEachClaimed((x, y, o) => claimed.add(pos(x, y)));
      expect(v.land.map((t) => t.$1).toSet(), claimed);
    });

    test('only what the player has explored: no sign on unexplored land, no tint there', () {
      final s = world();
      final masked = TerritoryView.of(s, me, seen: (x, y) => x <= 0, seenStamp: 'west')!;
      expect(masked.signs.every((g) => g.at.x <= 0), isTrue);
      expect(masked.land.every((t) => t.$1.x <= 0), isTrue);
    });
  });

  group('what a tower would do to the land', () {
    final reach = TerritorySource.claimFor(BuildingType.defensiveTower).$2;

    test('on free land it takes every tile of its reach; where another holds land it leaves it to them', () {
      final s = world();
      final free = ClaimPreview.of(s, BuildingType.defensiveTower, pos(0, 10), me)!;
      expect(free.kept, isEmpty);
      expect(free.mine, isEmpty);
      expect(free.fresh, hasLength(1 + 2 * reach * (reach + 1)), reason: 'the diamond of its reach');
      // Next to the rival's land: the tiles of their land stay with them.
      final next = ClaimPreview.of(s, BuildingType.defensiveTower, pos(9, -7), me)!;
      expect(next.kept, isNotEmpty);
      expect(next.kept.every((k) => Territory.of(s).ownerAt(k.$1) == rival && k.$2 == rival), isTrue);
      expect(next.fresh.every((p) => Territory.of(s).ownerAt(p) == null), isTrue);
      expect(next.fresh.length + next.mine.length + next.kept.length, 1 + 2 * reach * (reach + 1));
      expect(next.keeperName, s.playerManager.getPlayer(rival)!.name);
      expect(next.gain, '+${next.fresh.length} tiles');
      expect(next.keptNote, contains('${next.kept.length} stay with ${next.keeperName}'));
      expect(next.line, startsWith('Takes ${next.fresh.length} new tiles'));
    });

    test('my own land is no gain, water is left out, and what is not a tower claims nothing', () {
      final inside = ClaimPreview.of(world(), BuildingType.defensiveTower, pos(1, 1), me)!;
      expect(inside.mine, isNotEmpty);
      expect(inside.fresh.length + inside.mine.length + inside.kept.length, lessThan(1 + 2 * reach * (reach + 1) + 1));
      final lake = {for (var x = -1; x <= 1; x++) pos(x, 11)};
      final wet = ClaimPreview.of(world(water: lake), BuildingType.defensiveTower, pos(0, 10), me)!;
      expect(wet.fresh.any(lake.contains), isFalse);
      expect(ClaimPreview.of(world(), BuildingType.farm, pos(0, 10), me), isNull);
    });

    test('the answer for the same question is made once', () {
      final s = world();
      final a = ClaimPreview.cached(s, BuildingType.defensiveTower, pos(0, 10), me);
      expect(identical(ClaimPreview.cached(s, BuildingType.defensiveTower, pos(0, 10), me), a), isTrue);
      expect(identical(ClaimPreview.cached(s, BuildingType.defensiveTower, pos(1, 10), me), a), isFalse);
    });
  });

  group('what the map draws', () {
    const size = Size(640, 480);

    /// The pixels of one frame of the map round tile (6, 0); [ghost] is the building shown before it is built.
    Future<List<int>> frame({bool tint = false, bool names = false, PlacementGhost? ghost}) async {
      final state = world();
      final recorder = ui.PictureRecorder();
      final models = ModelPainter();
      final clock = AmbientClock();
      final notifier = ghost == null ? null : ValueNotifier<PlacementGhost?>(ghost);
      ScenePainter(
        camera: IsoCamera.atTile(6, 0, zoom: 1.0, viewport: size),
        scene: const [],
        field: FakeMap().field,
        overlay: SceneOverlay(territory: TerritoryView.of(state, me), landTint: tint, landNames: names),
        colors: OwnerColors.of(const [rival]),
        models: models,
        clock: clock,
        ghost: notifier,
        onError: (e, s) => throw e,
      ).paint(Canvas(recorder), size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      picture.dispose();
      image.dispose();
      models.dispose();
      clock.dispose();
      notifier?.dispose();
      return bytes!.buffer.asUint8List();
    }

    int differing(List<int> a, List<int> b) {
      var n = 0;
      for (var i = 0; i < a.length; i++) {
        if ((a[i] - b[i]).abs() > 2) n++;
      }
      return n;
    }

    test('the tint of the whole land and the name signs add to the borders, and each is drawn on its own switch', () async {
      final base = await frame();
      expect(base.any((b) => b != 0), isTrue, reason: 'the borders show');
      final tinted = await frame(tint: true);
      final named = await frame(names: true);
      expect(differing(base, tinted), greaterThan(1000), reason: 'the land is tinted, not only its edge');
      expect(differing(base, named), greaterThan(200), reason: 'the signs hang on the land');
      expect(differing(tinted, named), greaterThan(0));
      expect(differing(base, await frame()), 0, reason: 'nothing changes by itself');
    });

    test('a tower preview shows the tiles it takes and the count; without the numbers it is the plain ring', () async {
      final s = world();
      final at = pos(9, -7);
      final claim = ClaimPreview.of(s, BuildingType.defensiveTower, at, me)!;
      final plain = await frame(ghost: PlacementGhost(BuildingType.defensiveTower, at, ok: true));
      final counted = await frame(ghost: PlacementGhost(BuildingType.defensiveTower, at, ok: true, claim: claim));
      expect(differing(plain, counted), greaterThan(300));
      expect(PlacementGhost(BuildingType.defensiveTower, at, ok: true, claim: claim), PlacementGhost(BuildingType.defensiveTower, at, ok: true, claim: claim));
    });
  });

  group('the window of the flag button', () {
    testWidgets('three switches and the meaning of the signs; every switch calls its own function', (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BordersPopover(
            borders: true,
            tint: false,
            names: true,
            onBorders: () => calls.add('borders'),
            onTint: () => calls.add('tint'),
            onNames: () => calls.add('names'),
            onClose: () => calls.add('close'),
          ),
        ),
      ));
      for (final text in ['At peace', 'Pact', 'Alliance', 'At war', 'Right of passage']) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.text('Land closed to your troops'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('borders-switch')));
      await tester.tap(find.byKey(const ValueKey('borders-tint')));
      await tester.tap(find.byKey(const ValueKey('borders-names')));
      await tester.tap(find.byKey(const ValueKey('borders-close')));
      expect(calls, ['borders', 'tint', 'names', 'close']);
    });
  });

  group('the war question hanging at a tile', () {
    // The card itself (the dialog widget spans the whole screen).
    Finder surface() => find.descendant(of: find.byKey(const ValueKey('war-dialog')), matching: find.byType(Material)).first;

    Future<void> open(WidgetTester tester, {Offset? anchor, Size size = const Size(1280, 720)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Diplomacy3D.confirmWar(context, 'Rivals',
                  intro: 'Their land is closed to you.', facts: const [('Their allies', 'none', false)], anchor: anchor),
              child: const Text('ask'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
    }

    testWidgets('with an anchor it is a compact bubble beside the tile, inside the screen', (tester) async {
      await open(tester, anchor: const Offset(400, 300));
      final box = tester.getRect(surface());
      expect(box.left, closeTo(446, 1), reason: 'a little right of the tile');
      expect(box.top, closeTo(236, 1), reason: 'the tile near its upper edge');
      expect(box.width, lessThanOrEqualTo(540));
      expect(find.text('Land closed: war on Rivals?'), findsOneWidget);
      expect(find.byKey(const ValueKey('war-confirm')), findsOneWidget);
    });

    testWidgets('near the edge of the screen it moves in, and without an anchor it is the usual dialog', (tester) async {
      await open(tester, anchor: const Offset(1270, 700));
      final box = tester.getRect(surface());
      expect(box.right, lessThanOrEqualTo(1280));
      expect(box.bottom, lessThanOrEqualTo(720));
      await tester.tap(find.byKey(const ValueKey('war-cancel')));
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.text('Declare war on Rivals?'), findsOneWidget);
      expect(tester.getCenter(surface()).dx, closeTo(640, 1));
    });
  });
}
