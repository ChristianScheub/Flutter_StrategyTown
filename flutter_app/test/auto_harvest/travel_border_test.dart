// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/ui3d/army/march_cards.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_world.dart';

/// The war question for trips and marches (concept ConceptBorder.md, 6.4): a "Send to…" order or a march whose way leads over the land
/// of a player at peace asks whether to declare war on them first, and goes on only with a yes. Nothing is declared by itself.
const me = 'player';
const rival = 'ai_player';

/// The 24 x 24 field of the auto-harvest tests; the rival's city at (12, 6) (its land reaches x 7 to 17), at peace with the player.
GameState field({DiplomaticStatus status = DiplomaticStatus.peace, List<Unit> units = const []}) {
  final s = world(testMap(), units, buildings: [Building.create(BuildingType.cityCenter, const Position(x: 12, y: 6), ownerID: rival)]);
  return s.copyWith(diplomacy: s.diplomacy.withRelation(me, rival, Relation(status, since: 1)));
}

void main() {
  setUp(() => GameRng.seed(1));

  group('what a trip needs', () {
    test('a destination on the land of a player at peace needs a war on them; a free one, a war, a pact or an alliance does not', () {
      final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
      final s = field(units: [soldier]);
      expect(AutoTravelService.warOwners(s, [soldier], const Position(x: 12, y: 8)), {rival});
      expect(AutoTravelService.check(s, soldier, const Position(x: 12, y: 8)), TravelRefusal.closedLand, reason: 'the order itself is refused');
      expect(AutoTravelService.warOwners(s, [soldier], const Position(x: 4, y: 12)), isEmpty, reason: 'free land');
      for (final status in [DiplomaticStatus.war, DiplomaticStatus.alliance, DiplomaticStatus.pact]) {
        expect(AutoTravelService.warOwners(field(status: status, units: [soldier]), [soldier], const Position(x: 12, y: 8)), isEmpty,
            reason: '$status: open, or no war to declare');
      }
    });

    test('a way that goes round the land of the others needs nothing; one that cannot, does; aircraft and units on board are left out', () {
      final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
      final s = field(units: [soldier]);
      // North of the rival's land (y < 1 is free): the unit goes round.
      expect(AutoTravelService.warOwners(s, [soldier], const Position(x: 20, y: 0)), isEmpty);
      // A wall of water on the free side of the rival's land (y 0 and 1): the only way over leads through their land.
      final walled = s.copyWith(
          map: s.map.withTiles([
        for (var x = 0; x < 24; x++) ...[for (final y in [0, 1, 12, 13, 14]) Tile(position: Position(x: x, y: y), type: TileType.water)],
      ]));
      expect(AutoTravelService.warOwners(walled, [soldier], const Position(x: 20, y: 6)), {rival});
      final settler = unitAt(UnitType.settler, 4, 6, id: 'any');
      expect(AutoTravelService.warOwners(s, [settler], const Position(x: 12, y: 8)), {rival}, reason: 'a settler can be sent like a soldier');
      final plane = unitAt(UnitType.fighter, 4, 6, id: 'air');
      expect(AutoTravelService.warOwners(s, [plane], const Position(x: 12, y: 8)), isEmpty, reason: 'aircraft cannot be sent');
    });

    test('only a free or a closed destination is a question of war; every other refusal stays one; a troop searches its way once', () {
      final soldiers = [for (var i = 0; i < 6; i++) unitAt(UnitType.soldierTroop, 4, 6, id: 's$i')];
      final s = field(units: soldiers);
      const closed = Position(x: 12, y: 8);
      expect(AutoTravelService.warOwnersAfter(null, s, soldiers, closed), {rival});
      expect(AutoTravelService.warOwnersAfter(TravelRefusal.closedLand, s, soldiers, closed), {rival});
      expect(AutoTravelService.warOwnersAfter(TravelRefusal.tooFar, s, soldiers, closed), isEmpty);
      expect(AutoTravelService.warOwnersAfter(TravelRefusal.cannotEnter, s, soldiers, closed), isEmpty);
      expect(AutoTravelService.warOwners(s, soldiers, closed), {rival}, reason: 'six units of one kind on one tile: one search, one answer');
    });
  });

  group('the card of a march', () {
    testWidgets('says that the way leads over land at peace, by name, only then', (tester) async {
      Widget card(String? borders) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MarchCard(
                  name: '3 Soldiers',
                  type: UnitType.soldierTroop,
                  units: 3,
                  goal: const Position(x: 12, y: 8),
                  staging: false,
                  turns: null,
                  arrives: null,
                  borders: borders,
                  onMarch: () {},
                  onCancel: () {},
                ),
              ),
            ),
          );
      await tester.pumpWidget(card(null));
      expect(find.textContaining('question of a war'), findsNothing);
      await tester.pumpWidget(card('Rival 1 and Rival 2'));
      expect(find.textContaining('Rival 1 and Rival 2'), findsOneWidget);
      expect(find.textContaining('question of a war'), findsOneWidget);
    });
  });

  group('on the game screen', () {
    Future<(ProviderContainer, GameMap3D)> open(WidgetTester tester, GameState state) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStateProvider.notifier).loadGameState(state);
      final runner = c.read(autoHarvestProvider);
      c.listen<GameState>(gameStateProvider, (b, n) => autoHarvestOnGameChanged(runner, b, n));
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(home: GameScreen(), debugShowCheckedModeBanner: false),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final tip = find.text('Understood');
      if (tip.evaluate().isNotEmpty) {
        await tester.tap(tip);
        await tester.pump(const Duration(milliseconds: 300));
      }
      addTearDown(() async => tester.pumpWidget(const SizedBox()));
      return (c, tester.widget<GameMap3D>(find.byType(GameMap3D)));
    }

    DiplomaticStatus status(ProviderContainer c) => DiplomacyRules.statusOf(c.read(gameStateProvider), me, rival);

    for (final stride in [1, 2]) {
      testWidgets('Stride $stride "Send to…" onto the land of a player at peace asks; no: nothing happens, the unit still waits; yes: war, and it goes',
          (tester) async {
        final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
        final start = field(units: [soldier]).copyWith(research: {
          if (stride == 2) me: const PlayerResearch(completed: {'exoskeletons'}),
        });
        expect(MovementRules.strideOf(start, soldier), stride);
        final (c, map) = await open(tester, start);
        c.read(travelPickProvider.notifier).state = 'sol';
        map.onTileTap(const Position(x: 12, y: 8));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget, reason: 'the question, not a refusal');
        await tester.tap(find.byKey(const ValueKey('war-cancel')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(status(c), DiplomaticStatus.peace);
        expect(c.read(autoHarvestProvider).hasOrder('sol'), isFalse);
        expect(c.read(travelPickProvider), 'sol', reason: 'it still waits for a destination');
        expect(find.textContaining('No war declared'), findsOneWidget, reason: 'the player is told what the no means');

        map.onTileTap(const Position(x: 12, y: 8));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byKey(const ValueKey('war-confirm')));
        await tester.pump(const Duration(milliseconds: 400));
        expect(status(c), DiplomaticStatus.war);
        expect(c.read(autoHarvestProvider).orderOf('sol')?.destination, const Position(x: 12, y: 8), reason: 'the trip starts at once');
        expect(c.read(travelPickProvider), isNull);
      });
    }

    for (final status in [DiplomaticStatus.peace, DiplomaticStatus.pact]) {
      testWidgets('a wall on the edge of the land at $status: the card is an ordinary march, as what follows is', (tester) async {
        const wall = Position(x: 7, y: 6);
        final soldiers = [for (var i = 0; i < 3; i++) unitAt(UnitType.soldierTroop, 1, 6, id: 'sol$i')];
        final base = field(status: status, units: soldiers);
        final state = base.copyWith(buildings: [...base.buildings, Building.create(BuildingType.wall, wall, ownerID: rival)]);
        final (c, map) = await open(tester, state);
        map.onTroopTap!(const Position(x: 1, y: 6), UnitType.soldierTroop);
        await tester.pump(const Duration(milliseconds: 300));
        map.onTileTap(wall);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('marchCard')), findsOneWidget);
        expect(find.textContaining('Attack'), findsNothing);
      });
    }

    testWidgets('a march over the land of a player at peace: the card says so, the march asks; no keeps the card, yes: war and the march',
        (tester) async {
      final soldiers = [for (var i = 0; i < 3; i++) unitAt(UnitType.soldierTroop, 4, 6, id: 'sol$i')];
      final (c, map) = await open(tester, field(units: soldiers));
      map.onTroopTap!(const Position(x: 4, y: 6), UnitType.soldierTroop);
      await tester.pump(const Duration(milliseconds: 300));
      map.onTileTap(const Position(x: 12, y: 10));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('marchCard')), findsOneWidget, reason: 'the march is offered although the land is closed');
      expect(find.textContaining('question of a war'), findsOneWidget);
      expect(status(c), DiplomaticStatus.peace, reason: 'offering a march declares nothing');

      await tester.tap(find.byKey(const Key('marchGo')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-cancel')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(status(c), DiplomaticStatus.peace);
      expect(find.byKey(const Key('marchCard')), findsOneWidget, reason: 'the card stays: the player may still choose');
      expect(c.read(autoHarvestProvider).marches, isEmpty);

      await tester.tap(find.byKey(const Key('marchGo')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('war-confirm')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(status(c), DiplomaticStatus.war);
      expect(c.read(autoHarvestProvider).marches, isNotEmpty, reason: 'the march is on');
      expect(find.byKey(const Key('marchCard')), findsNothing);
    });

    testWidgets('a pact partner: no question (no war can be declared), the refusal says so', (tester) async {
      final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
      final (c, map) = await open(tester, field(status: DiplomaticStatus.pact, units: [soldier]));
      c.read(travelPickProvider.notifier).state = 'sol';
      map.onTileTap(const Position(x: 12, y: 8));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('war-dialog')), findsNothing);
      expect(find.textContaining('closed to you'), findsOneWidget);
      expect(status(c), DiplomaticStatus.pact);
    });

    testWidgets('a unit that builds: the yes declares the war and opens the build sheet, nothing is sent yet', (tester) async {
      final architect = unitAt(UnitType.architect, 4, 6, id: 'arch');
      final (c, map) = await open(tester, field(units: [architect]));
      c.read(travelPickProvider.notifier).state = 'arch';
      map.onTileTap(const Position(x: 12, y: 8));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('war-confirm')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(status(c), DiplomaticStatus.war);
      expect(c.read(sendBuildDraftProvider)?.destination, const Position(x: 12, y: 8), reason: 'the player chooses what it builds there');
      expect(c.read(autoHarvestProvider).hasOrder('arch'), isFalse);
    });

    testWidgets('two taps before the dialog opens ask once; a war declared meanwhile by another way is not declared again',
        (tester) async {
      final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
      final (c, map) = await open(tester, field(units: [soldier]));
      c.read(travelPickProvider.notifier).state = 'sol';
      map.onTileTap(const Position(x: 12, y: 8));
      map.onTileTap(const Position(x: 12, y: 8));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget, reason: 'one question, not two');
      // The game moves on while the question is open: the war is declared elsewhere (the diplomacy window).
      expect(c.read(gameControllerProvider).dispatch(const DeclareWar(me, rival)).ok, isTrue);
      await tester.tap(find.byKey(const ValueKey('war-confirm')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('The situation changed'), findsOneWidget);
      expect(c.read(autoHarvestProvider).hasOrder('sol'), isFalse, reason: 'the yes belonged to another situation');
    });

    testWidgets('a destination in free land is an ordinary order: no question', (tester) async {
      final soldier = unitAt(UnitType.soldierTroop, 4, 6, id: 'sol');
      final (c, map) = await open(tester, field(units: [soldier]));
      c.read(travelPickProvider.notifier).state = 'sol';
      map.onTileTap(const Position(x: 4, y: 16));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('war-dialog')), findsNothing);
      expect(status(c), DiplomaticStatus.peace);
      expect(c.read(travelPickProvider), isNull);
    });
  });
}
