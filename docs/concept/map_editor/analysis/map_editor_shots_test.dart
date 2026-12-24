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

void main() {
  late List<String> rows;
  late GameState game;

  setUpAll(() async {
    await loadFonts();
    rows = twoValleys();
    game = played(rows);
  });

  ThemeData theme() {
    final t = AppTheme.lightTheme;
    const emoji = ['NotoColorEmoji', 'DejaVuSans'];
    return t.copyWith(textTheme: t.textTheme.apply(fontFamilyFallback: emoji), primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: emoji));
  }

  Future<void> show(WidgetTester tester, Widget home, Size size, String name, {bool settleMap = false, Future<void> Function()? before, ProviderContainer? container}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      else debugPrint('OVERFLOW $name: ${d.exceptionAsString().split('\n').first}');
    };
    try {
      useSize(tester, size);
      final insets = size == portrait ? const EdgeInsets.only(top: 47, bottom: 34) : size == small ? const EdgeInsets.only(left: 47, right: 47, bottom: 21) : const EdgeInsets.only(left: 47, right: 47, bottom: 21);
      final app = MaterialApp(
        theme: theme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets), child: child!),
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

  Widget worldToggle(BuildContext context) {
    final on = GameSetupScreen.mockMyMap;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      const Text('WORLD', style: TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      const SizedBox(height: 6),
      segment(['Random', 'My map'], on ? 1 : 0),
      if (on) ...[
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
        await show(tester, GameSetupScreen(initial: GameSetup(levels: my ? const ['medium'] : const ['easy', 'easy', 'easy'])), size, 'setup-$state-$o', before: () async {
          await Scrollable.ensureVisible(tester.element(find.text('WORLD')), alignment: o == 'p' ? .3 : .15);
          await settle(tester, frames: 3, realMs: 5);
        });
      }
    }
  });

  testWidgets('flow 2 set-up and play', (tester) async {
    GameSetupScreen.mockWorld = worldToggle;
    GameSetupScreen.mockMyMap = true;
    cardRows = island();
    cardName = 'Island';
    cardStarts = const [(14, 14), (32, 33)];
    SharedPreferences.setMockInitialValues({});
    await show(tester, const GameSetupScreen(initial: GameSetup(levels: ['medium'])), portrait, 'setup-island-p', before: () async {
      await Scrollable.ensureVisible(tester.element(find.text('WORLD')), alignment: .3);
      await settle(tester, frames: 3, realMs: 5);
    });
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
  });

  testWidgets('flow 2', (tester) async {
    await show(tester, const ShapeScreen(), portrait, 'f2-shape-p');
    await show(tester, const PlaceStarts(), portrait, 'f2-starts-p');
    await show(tester, const PlaceStarts(error: true), portrait, 'f2-error-p');
    await show(tester, const TouchUp(), portrait, 'f2-touchup-p');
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
    final ec = GameMapController();
    await show(tester, WorldEditor(state: game, error: true, controller: ec), portrait, 'f3-error-p', settleMap: true, before: () async {
      ec.setZoom?.call(.55);
      await settle(tester);
    });
    {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      c.read(gameStateProvider.notifier).loadGameState(game);
      await show(tester, Stack(children: [
        const GameScreen(),
        Positioned(left: 0, right: 0, top: 190, child: Center(child: themed(Material(color: Colors.transparent, child: secondary('Back to editor', icon: Icons.arrow_back))))),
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
}
