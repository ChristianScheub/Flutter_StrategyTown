@Tags(['screenshots'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_city_frontend/widgets/map_controller.dart';

import 'map_editor_mock.dart';
import 'shot_tools.dart';

const portrait = Size(390, 844);
const landscape = Size(844, 390);
const small = Size(800, 330);
const tiny = Size(360, 640);

/// Two settlers on the drawn map, as a new game starts.
GameState played(List<String> rows, [List<(int, int)> at = starts, String id = 'mockmap']) {
  final scenario = Scenario(
      id: id,
      title: 'Mock',
      start: PlacedStart(mapId: id, rows: rows, sides: [
        Side(const Seat.human('You', id: 'you'), [Piece.unit(UnitType.settler, at[0].$1, at[0].$2)]),
        Side(const Seat.ai('Computer', id: 'ai'), [Piece.unit(UnitType.settler, at[1].$1, at[1].$2)]),
      ]));
  Maps.register(id, SketchWorld([for (final r in rows) r.replaceAll('h', '~')]));
  final c = ProviderContainer();
  final started = ScenarioStart.build(scenario.resolve(const GameSetup()), worldSeed: 1);
  c.dispose();
  return started.state;
}

/// The mock maps keep the concept's rules (6.2): grass to start on, apart, connected on foot, resources near by.
void checkRules(List<String> rows, List<(int, int)> at) {
  bool walk(int x, int y) => y >= 0 && y < rows.length && x >= 0 && x < rows[y].length && !'~^h'.contains(rows[y][x]);
  final seen = <(int, int)>{at.first}, todo = [at.first];
  while (todo.isNotEmpty) {
    final (x, y) = todo.removeLast();
    for (final n in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
      if (walk(n.$1, n.$2) && seen.add(n)) todo.add(n);
    }
  }
  for (final (x, y) in at) {
    expect(rows[y][x], '.', reason: 'start $x,$y is not free grass');
    expect(seen.contains((x, y)), isTrue, reason: 'start $x,$y is cut off');
    for (final (kind, reach) in [('f', 10), ('s', 10), ('w', 10), ('I', 15)]) {
      var near = false;
      for (var j = 0; j < rows.length; j++) {
        for (var i = 0; i < rows[j].length; i++) {
          if (rows[j][i] == kind && (i - x).abs() + (j - y).abs() <= reach) near = true;
        }
      }
      expect(near, isTrue, reason: 'no $kind near $x,$y');
    }
  }
  expect((at[0].$1 - at[1].$1).abs() + (at[0].$2 - at[1].$2).abs() >= 10, isTrue);
}

void main() {
  late List<String> rows;
  late GameState game;

  setUpAll(() async {
    await loadFonts();
    rows = twoValleys();
    game = played(rows);
    checkRules(rows, starts);
    checkRules(island(), islandStarts);
  });

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(textTheme: t.textTheme.apply(fontFamilyFallback: emoji), primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji));
  }

  Future<void> show(WidgetTester tester, Widget home, Size size, String name, {bool settleMap = false, Future<void> Function()? before, ProviderContainer? container, double textScale = 1}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      else debugPrint('OVERFLOW $name: ${d.exceptionAsString().split('\n').first}');
    };
    try {
      useSize(tester, size);
      final insets = size == portrait
          ? const EdgeInsets.only(top: 47, bottom: 34)
          : size == tiny
              ? const EdgeInsets.only(top: 24)
              : const EdgeInsets.only(left: 47, right: 47, bottom: 21);
      final app = MaterialApp(
        theme: theme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets, textScaler: TextScaler.linear(textScale)),
            child: Stack(children: [child!, Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: DeviceFrame(insets))))])),
        home: home,
      );
      await tester.pumpWidget(shootable(container == null ? ProviderScope(child: app) : UncontrolledProviderScope(container: container, child: app)));
      await settle(tester, frames: settleMap ? 20 : 4, realMs: settleMap ? 60 : 10);
      if (before != null) await before();
      await shoot(tester, name, ratio: 2);
      await tester.pumpWidget(const SizedBox());
    } finally {
      FlutterError.onError = onError;
      debugDefaultTargetPlatformOverride = null;
    }
  }

  var cardRows = <String>[];
  var cardName = 'Two valleys';
  var cardStarts = starts.toList();

  Future<void> dismissTips(WidgetTester tester) async {
    for (var i = 0; i < 6 && find.text('Understood').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Understood').first, warnIfMissed: false);
      await settle(tester, frames: 3);
    }
  }

  bool? endless;

  Widget worldToggle(BuildContext context) {
    final on = GameSetupScreen.mockMyMap;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      const Text('WORLD', style: TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      const SizedBox(height: 6),
      segment(['Random', 'My map'], on ? 1 : 0),
      if (on) ...[
        if (endless != null) endlessRow(endless!),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: HudStyle.box(),
          child: Row(children: [
            thumb(cardRows, cardStarts, 64),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cardName, style: const TextStyle(fontSize: 16, color: HudStyle.gold)),
              const Text('48 × 48 · 2 starts', style: TextStyle(fontSize: 13, color: HudStyle.muted)),
            ])),
            secondary('Change'),
          ]),
        ),
        const SizedBox(height: 4),
        const Text('Start places come from the map (1 rival).', style: TextStyle(fontSize: 13, color: HudStyle.muted)),
      ],
    ]);
  }

  testWidgets('start and set-up', (tester) async {
    SharedPreferences.setMockInitialValues({});
    for (final (size, o) in [(portrait, 'p'), (landscape, 'l')]) {
      await show(tester, const StartScreen(), size, 'start-$o');
    }
    GameSetupScreen.mockWorld = worldToggle;
    cardRows = rows;
    for (final (my, state) in [(false, 'random'), (true, 'mymap')]) {
      GameSetupScreen.mockMyMap = my;
      for (final (size, o) in [(portrait, 'p'), (landscape, 'l')]) {
        await show(tester, GameSetupScreen(initial: GameSetup(levels: my ? const ['medium'] : const ['easy', 'easy', 'easy'])), size, 'setup-$state-$o');
      }
    }
  });

  testWidgets('flow 2 set-up and play', (tester) async {
    GameSetupScreen.mockWorld = worldToggle;
    GameSetupScreen.mockMyMap = true;
    cardRows = island();
    cardName = 'Island';
    cardStarts = islandStarts;
    SharedPreferences.setMockInitialValues({});
    await show(tester, const GameSetupScreen(initial: GameSetup(levels: ['medium'])), portrait, 'setup-island-p');
    final g = played(island(), cardStarts, 'mockisland');
    final c = ProviderContainer();
    c.read(gameStateProvider.notifier).loadGameState(g);
    await show(tester, const GameScreen(), portrait, 'play-island-p', settleMap: true, container: c, before: () async {
      c.read(gameMapControllerProvider)!.setZoom?.call(0.45);
      await settle(tester);
      await dismissTips(tester);
    });
    c.dispose();
  });

  testWidgets('flow 1', (tester) async {
    await show(tester, MyMaps(rows: rows), portrait, 'f1-mymaps-p');
    await show(tester, NewMapDialog(rows: rows), portrait, 'f1-new-p');
    await show(tester, PaintEditor(rows: rows), portrait, 'f1-editor-p');
    await show(tester, PaintEditor(rows: rows, error: true), portrait, 'f1-error-p');
    await show(tester, PaintEditor(rows: rows), landscape, 'f1-editor-l');
    await show(tester, PaintEditor(rows: rows), small, 'f1-editor-s');
    await show(tester, PaintEditor(rows: rows), tiny, 'f1-editor-t', textScale: 1.3);
    await show(tester, PaintEditor(rows: rows, error: true), tiny, 'f1-error-t', textScale: 1.3);
  });

  testWidgets('flow 2', (tester) async {
    await show(tester, const ShapeScreen(), portrait, 'f2-shape-p');
    await show(tester, const PlaceStarts(), portrait, 'f2-starts-p');
    await show(tester, const PlaceStarts(error: true), portrait, 'f2-error-p');
    await show(tester, const TouchUp(), portrait, 'f2-touchup-p');
    await show(tester, const TouchUpBack(), portrait, 'f2-confirm-p');
    await show(tester, const PlaceStarts(error: true), tiny, 'f2-error-t', textScale: 1.3);
    await show(tester, const ShapeScreen(), landscape, 'f2-shape-l');
    await show(tester, const PlaceStarts(), small, 'f2-starts-s');
  });

  testWidgets('flow 3 and play', (tester) async {
    for (final (size, o) in [(portrait, 'p'), (landscape, 'l'), (small, 's')]) {
      final ctl = GameMapController();
      await show(tester, WorldEditor(state: game, controller: ctl), size, 'f3-editor-$o', settleMap: true, before: () async {
        ctl.setZoom?.call(.55);
        await settle(tester);
      });
    }
    final tc = GameMapController();
    await show(tester, WorldEditor(state: game, controller: tc), tiny, 'f3-editor-t', settleMap: true, textScale: 1.3, before: () async {
      tc.setZoom?.call(.55);
      await settle(tester);
    });
    final ec = GameMapController();
    await show(tester, WorldEditor(state: game, error: true, controller: ec), portrait, 'f3-error-p', settleMap: true, before: () async {
      ec.setZoom?.call(.55);
      await settle(tester);
    });
    {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      c.read(gameStateProvider.notifier).loadGameState(game);
      await show(tester, Column(children: [
        themed(Material(
            color: const Color(0xFF7A4B12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 50, 12, 4),
              child: Row(children: [
                const Expanded(child: Text('Test game · nothing is saved', style: TextStyle(fontSize: 14, color: Colors.white))),
                secondary('Back to editor', icon: Icons.arrow_back),
              ]),
            ))),
        Expanded(child: Builder(builder: (context) => MediaQuery(data: MediaQuery.of(context).removePadding(removeTop: true), child: const GameScreen()))),
      ]), portrait, 'f3-test-p', settleMap: true, container: c, before: () async {
        c.read(gameMapControllerProvider)!.setZoom?.call(0.45);
        await settle(tester);
        await dismissTips(tester);
      });
      c.dispose();
    }
    for (final (size, o) in [(portrait, 'p'), (landscape, 'l')]) {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      c.read(gameStateProvider.notifier).loadGameState(game);
      await show(tester, const GameScreen(), size, 'play-$o', settleMap: true, container: c, before: () async {
        final ctl = c.read(gameMapControllerProvider)!;
        ctl.setZoom?.call(0.45);
        await settle(tester);
        for (var i = 0; i < 4 && find.text('Understood').evaluate().isNotEmpty; i++) {
          await tester.tap(find.text('Understood').first);
          await settle(tester, frames: 3);
        }
      });
      c.dispose();
    }
  });

  testWidgets('additions', (tester) async {
    GameSetupScreen.mockWorld = worldToggle;
    GameSetupScreen.mockMyMap = true;
    cardRows = rows;
    cardName = 'Two valleys';
    cardStarts = starts.toList();
    for (final (size, o) in [(portrait, 'p'), (landscape, 'l'), (tiny, 't')]) {
      endless = o != 'p';
      SharedPreferences.setMockInitialValues({});
      await show(tester, const GameSetupScreen(initial: GameSetup(levels: ['medium'])), size, 'x-endless-$o', textScale: o == 't' ? 1.3 : 1);
    }
    await show(tester, MyMapsIo(rows: rows), portrait, 'x-maps-p');
    await show(tester, MyMapsIo(rows: rows, menu: true), portrait, 'x-more-p');
    await show(tester, MapTextDialog(rows: rows), portrait, 'x-export-p');
    await show(tester, MapTextDialog(rows: rows, import: true), portrait, 'x-import-p');
    await show(tester, MapTextDialog(rows: rows, import: true, error: true), portrait, 'x-importerror-p');
    await show(tester, MapTextDialog(rows: rows, import: true, error: true), landscape, 'x-importerror-l');
  });
}

/// Status bar, notch and home indicator, so the safe areas show in the pictures.
class DeviceFrame extends CustomPainter {
  DeviceFrame(this.insets);
  final EdgeInsets insets;
  @override
  void paint(Canvas c, Size s) {
    final dark = Paint()..color = Colors.black;
    final line = Paint()..color = const Color(0xCCFFFFFF);
    if (insets.top > 0) {
      if (insets.top > 30) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, 17), width: 120, height: 30), const Radius.circular(15)), dark);
      final y = insets.top > 30 ? 17.0 : 12.0;
      final t = TextPainter(text: const TextSpan(text: '9:41', style: TextStyle(fontFamily: 'Roboto', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
      t.paint(c, Offset(20, y - t.height / 2));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width - 44, y - 6, 24, 12), const Radius.circular(3)), line);
    }
    if (insets.left > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(17, s.height / 2), width: 30, height: 120), const Radius.circular(15)), dark);
    if (insets.bottom > 0) c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, s.height - 8), width: 134, height: 5), const Radius.circular(3)), line);
  }

  @override
  bool shouldRepaint(DeviceFrame old) => false;
}
