// The line that says whose tile or troops these are, on the card of a plain tile and of a foreign building or unit,
// and its way into diplomacy.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const me = 'player';
const poland = 'c19';
const third = 'c03';

Position pos(int x, int y) => Position(x: x, y: y);

/// My city at (0, 0) and twenty countries with a city each, far enough apart to have land of their own; the last one
/// of the list is Poland-Lithuania. A farm and a unit of theirs stand on their land, a unit of a third one too.
GameState world() {
  final ids = [for (var i = 0; i < 20; i++) 'c${'$i'.padLeft(2, '0')}'];
  final cities = {for (var i = 0; i < ids.length; i++) ids[i]: pos(10 * (i % 5) + 10, 10 * (i ~/ 5))};
  var map = TileMap();
  for (var x = -6; x <= 60; x++) {
    for (var y = -6; y <= 36; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  final home = cities[poland]!;
  return GameState.empty().copyWith(
    map: map,
    turn: 10,
    currentPlayerId: me,
    playerManager: PlayerManager(players: {
      me: Player.human(id: me, name: 'Me', resources: ResourcesCollection.initial()),
      for (final id in ids)
        id: Player.ai(id: id, name: id == poland ? 'Polen-Litauen' : 'Country $id', resources: ResourcesCollection.initial()),
    }),
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
      for (final e in cities.entries) Building.create(BuildingType.cityCenter, e.value, ownerID: e.key),
      Building.create(BuildingType.farm, pos(home.x + 1, home.y), ownerID: poland),
    ],
    units: [
      UnitFactory.createUnit(UnitType.knight, pos(home.x, home.y + 1), ownerID: poland),
      UnitFactory.createUnit(UnitType.knight, pos(home.x - 1, home.y), ownerID: third),
    ],
  );
}

final home = pos(50, 30);
Position get plain => pos(home.x, home.y - 1);
Position get farm => pos(home.x + 1, home.y);
Position get soldiers => pos(home.x, home.y + 1);
Position get thirdTroops => pos(home.x - 1, home.y);

void main() {
  Future<void> show(
    WidgetTester tester,
    GameState state,
    Position at, {
    Size size = const Size(390, 844),
    double scale = 1,
    Locale locale = const Locale('en'),
    bool Function(int x, int y)? seen,
    List<String>? closed,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        locale: locale,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Align(
              alignment: Alignment.bottomCenter,
              child: ActionPanel3D(
                gameState: state,
                selection: ResolvedSelection(Selection(tile: at), state),
                details: const Text('CLASSIC'),
                onFoundCity: () {},
                onHarvest: () {},
                onBuild: (_) {},
                onTrain: (_) {},
                onUpgrade: () {},
                onRepairWall: () {},
                onLayMine: () {},
                onClose: () => closed?.add('close'),
                onDiplomacy: (id) => Diplomacy3D.show(context, country: id),
                landSeen: seen,
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder line(String id) => find.byKey(ValueKey('ownerLine-$id'));
  final anyLine = find.byWidgetPredicate((w) => w.key is ValueKey<String> && '${(w.key! as ValueKey).value}'.startsWith('ownerLine-'));

  for (final (what, at) in [
    ('a plain tile', plain),
    ('a farm', farm),
    ('a city', home),
    ('a unit', soldiers),
  ]) {
    testWidgets('$what of another country: its line, high enough for a finger, opens diplomacy with it', (tester) async {
      final closed = <String>[];
      await show(tester, world(), at, closed: closed);
      expect(line(poland), findsOneWidget);
      expect(anyLine, findsOneWidget);
      expect(find.descendant(of: line(poland), matching: find.text('Polen-Litauen')), findsOneWidget);
      expect(find.descendant(of: line(poland), matching: find.text('At peace')), findsOneWidget);
      expect(find.descendant(of: line(poland), matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
      expect(tester.getSize(line(poland)).height, greaterThanOrEqualTo(48));

      await tester.tap(line(poland));
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('country-card-$poland'));
      expect(card, findsOneWidget);
      // The last country of a long list: scrolled into view.
      expect(tester.getTopLeft(card).dy, inInclusiveRange(0, 844 - 100));
      expect(find.byKey(const ValueKey('declare-war-$poland')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(line(poland), findsOneWidget, reason: 'back on the tile');
      expect(closed, isEmpty);
    });
  }

  testWidgets('the grey text no longer names the country and invites nobody to build', (tester) async {
    await show(tester, world(), plain);
    expect(find.text('Polen-Litauen'), findsOneWidget);
    expect(find.textContaining('Foreign land, closed to your troops'), findsOneWidget);
    expect(find.textContaining('Free land'), findsNothing);
  });

  testWidgets('troops of one country on the land of another: both lines, the land on top', (tester) async {
    await show(tester, world(), thirdTroops);
    expect(line(poland), findsOneWidget);
    expect(line(third), findsOneWidget);
    expect(tester.getTopLeft(line(poland)).dy, lessThan(tester.getTopLeft(line(third)).dy));
  });

  testWidgets('no line for my own land or free land', (tester) async {
    for (final at in [pos(1, 1), pos(0, 30)]) {
      await show(tester, world(), at);
      expect(find.byKey(const ValueKey('tileCard')), findsOneWidget);
      expect(anyLine, findsNothing);
    }
  });

  testWidgets('land the map does not show yet: no owner', (tester) async {
    await show(tester, world(), plain, seen: (x, y) => false);
    expect(anyLine, findsNothing);
    expect(find.text('Polen-Litauen'), findsNothing);
  });

  testWidgets('a country the window does not list: the line, but nothing to tap', (tester) async {
    // Troops of a side that is not among the players.
    final s = world();
    final with_ = s.copyWith(units: [...s.units, UnitFactory.createUnit(UnitType.knight, pos(0, 30), ownerID: 'raiders')]);
    await show(tester, with_, pos(0, 30));
    expect(line('raiders'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    await tester.tap(line('raiders'));
    await tester.pumpAndSettle();
    expect(find.byType(Diplomacy3D), findsNothing);
  });

  for (final language in ['en', 'de']) {
    for (final scale in [1.3, 2.0]) {
      for (final size in [const Size(390, 844), const Size(360, 640), const Size(844, 390), const Size(800, 330)]) {
        testWidgets('no overflow, the line and the close button in view: $language, text $scale, $size', (tester) async {
          for (final at in [plain, farm, thirdTroops]) {
            await show(tester, world(), at, size: size, scale: scale, locale: Locale(language));
            expect(tester.takeException(), isNull);
            for (final f in [line(poland), find.byIcon(Icons.close)]) {
              expect(tester.getRect(f).bottom, lessThanOrEqualTo(size.height));
              expect(tester.getRect(f).top, greaterThanOrEqualTo(0));
            }
          }
        });
      }
    }
  }
}
