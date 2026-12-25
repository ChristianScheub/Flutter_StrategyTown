// Why a tile cannot be tapped: at least 12 sp, at most two lines, never scaled down, cut off or broken in a word. A
// reason without room for that has a short form, and a tap then shows the whole of it.
import 'dart:convert';
import 'dart:io';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  setUpAll(() async {
    final loader = FontLoader('Roboto');
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    for (final file in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      loader.addFont(Future.value(ByteData.sublistView(File('$fonts/$file').readAsBytesSync())));
    }
    await loader.load();
  });

  /// Whether [text] stands whole on the widest tile (140) at twice the text size.
  bool fits(String text) {
    const style = TextStyle(fontFamily: 'Roboto', fontSize: 12, height: 1.15);
    TextPainter lay(String t, [double width = double.infinity]) => TextPainter(
        textDirection: TextDirection.ltr, textScaler: const TextScaler.linear(2), maxLines: 2, text: TextSpan(text: t, style: style))
      ..layout(maxWidth: width);
    return !lay(text, 132).didExceedMaxLines && text.split(' ').every((w) => lay(w).width <= 132);
  }

  test('each short form, and each reason without one, fits at twice the text size', () {
    final languages = jsonDecode(File('assets/i18n/translations.json').readAsStringSync()) as Map<String, dynamic>;
    String filled(String s) => s.replaceAll('{{have}}', '12').replaceAll('{{need}}', '20').replaceAll(RegExp(r'\{\{\w+\}\}'), '2');
    for (final MapEntry(key: code, value: sections as Map<String, dynamic>) in languages.entries) {
      final short = sections['tileReason'] as Map<String, dynamic>;
      for (final MapEntry(:key, :value as String) in short.entries) {
        expect(fits(filled(value)), isTrue, reason: '$code tileReason:$key "$value"');
      }
      final long = sections['actionCards'] as Map<String, dynamic>;
      for (final key in [
        'halfActionLeft', 'noActionsLeft', 'notOnTile', 'needsOpenWater', 'limitReached', 'researchNeeded', 'notInMission',
        'noFreeTile', 'undamaged', 'repairedThisRound', 'nothingHere', 'cannotHarvestThis', 'tileTaken', 'onBoard',
        'unloadFirst', 'needsRunway', 'highestLevel', 'storeFull', 'cityCentreStays', 'onlyInCity', 'notOnCityTiles',
        'anotherPlayersCity', 'landOfAnother', 'mustTouchLand', 'onlyOnYourLand', 'onCityTiles', 'tooCloseToCity',
        'missileStockFull', 'needsManhattan', 'cityFullUpgrade', 'needsMorePeople', 'needsCityLevel5', 'onlyTheCapital',
        'yourCapital', 'countdownRunning', 'capitalStays', 'noGrowthPlague', 'notPossible', 'needsPeopleCount',
        'needsBarracksBase', 'needsHarbourBase', 'needsAirfieldBase', 'onlyInCityPickSpot', 'maxServed', 'maxLimit',
        'noFreeWater', 'needsActions', 'needsAllActions', 'capitalAgain', 'capitalAgain_plural',
      ]) {
        final text = filled(long[key] as String);
        expect(fits(text) || short.containsKey(key), isTrue, reason: '$code actionCards:$key "$text" needs a short form');
      }
    }
  });

  testWidgets('a tile without room shows the short form; a tap shows the whole reason until a tap elsewhere', (tester) async {
    var map = TileMap();
    for (var x = 0; x < 6; x++) {
      for (var y = 0; y < 6; y++) {
        map = map.withTile(Tile(position: Position(x: x, y: y), type: TileType.grass));
      }
    }
    final settler = UnitFactory.createUnit(UnitType.settler, const Position(x: 4, y: 4), ownerID: 'player');
    final state = GameState(
      map: map,
      units: [settler],
      buildings: [Building.create(BuildingType.cityCenter, const Position(x: 1, y: 1), ownerID: 'player')],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    ).copyWith(cityGap: 12);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: ActionPanel3D(
            gameState: state,
            selection: ResolvedSelection(Selection(unitId: settler.id), state),
            details: const SizedBox(),
            onFoundCity: () {},
            onHarvest: () {},
            onBuild: (_) {},
            onTrain: (_) {},
            onUpgrade: () {},
            onUpgradeUnit: (_) {},
            onRepairWall: () {},
            onLayMine: () {},
            onClose: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('action:city'));
    final short = find.descendant(of: tile, matching: find.text('Too close'));
    expect(short, findsOneWidget);
    expect(tester.widget<Text>(short).style!.fontSize, 12);
    final whole = find.textContaining(', needed 12');
    expect(whole, findsNothing);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(whole, findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(whole, findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(whole, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
