// Prototype behind the numbers of ConceptUiCrawler.md. Not production code (section 11 has the intended structure).
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/main.dart';
import 'package:flutter_city_frontend/services/map_assets.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'checks.dart';

const seed = int.fromEnvironment('SEED', defaultValue: 1);
const textScale = String.fromEnvironment('SCALE', defaultValue: '1.0');
const stepsOverride = int.fromEnvironment('STEPS');

const keys = [
  LogicalKeyboardKey.enter, LogicalKeyboardKey.enter, LogicalKeyboardKey.escape, LogicalKeyboardKey.tab, LogicalKeyboardKey.space, //
  LogicalKeyboardKey.keyB, LogicalKeyboardKey.keyC, LogicalKeyboardKey.keyF, LogicalKeyboardKey.keyH, LogicalKeyboardKey.keyM, //
  LogicalKeyboardKey.keyN, LogicalKeyboardKey.keyR, LogicalKeyboardKey.keyT, LogicalKeyboardKey.keyU,
];

String? keyOf(Key? k) => k is ValueKey ? '${k.value}' : null;

/// A name for what would be tapped: its key, else its tooltip, text or icon. Ids and numbers fold.
String signature(Element e) {
  var name = keyOf(e.widget.key);
  var hops = 0;
  e.visitAncestorElements((a) {
    if (name != null) return false;
    final w = a.widget;
    name = keyOf(w.key) ?? (w is Tooltip ? w.message : null);
    return ++hops < 6;
  });
  void walk(Element c) {
    if (name != null) return;
    final w = c.widget;
    if (w is Text) name = w.data;
    if (w is Icon && w.icon != null) name = 'icon:${String.fromCharCode(w.icon!.codePoint)}';
    c.visitChildren(walk);
  }

  if (name == null) walk(e);
  return (name ?? e.widget.runtimeType.toString())
      .replaceAll(RegExp(r'[0-9a-f]{8}-[0-9a-f-]{27}'), 'id')
      .replaceAll(RegExp(r'\d+'), '#');
}

/// A free game the engine has played for up to [rounds] rounds (never a finished one): no fixture file to go stale.
GameState playedGame(int rounds) {
  GameRng.seed(1);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['medium', 'medium', 'medium'], distance: StartDistance.near));
  final side = TurnOrchestrator(profile: AiDifficulty.medium.profile);
  var state = c.read(gameStateProvider);
  for (var i = 0; i < rounds; i++) {
    c.read(gameStateProvider.notifier).updateState(side.playPlayer(state, state.currentPlayerId));
    c.read(gameControllerProvider).endTurn();
    final next = c.read(gameStateProvider);
    if (next.isGameOver) break;
    state = next;
  }
  c.dispose();
  return state;
}

GameState scenarioGame(String id) {
  GameRng.seed(1);
  final c = ProviderContainer();
  final scenario = ScenarioCatalog.byId(id) ?? Campaign.byId(id)!;
  final outcome = c.read(gameStarterProvider).startNow(scenario, const GameSetup(levels: ['easy']));
  expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}' : id);
  final state = c.read(gameStateProvider);
  c.dispose();
  return state;
}

/// One run: `fresh`, `after:N` (a free game after N rounds) or `scenario:ID` (a scenario or mission at its start).
/// [notch] gives the window the safe area of an iPhone app; the game in a browser has none.
void crawl(String start, Size size, {required int steps, bool notch = false}) {
  testWidgets('$start ${size.width.toInt()}x${size.height.toInt()} seed $seed', (tester) async {
    Campaign.install(); // as main() does; the real crawler calls one bootstrap() shared with main()
    TurnOrchestrator.verbose = false;
    final printed = <String>[];
    final watch = Stopwatch()..start();
    final findings = <String, String>{};
    final trail = <String>[];
    final seen = <String>{};
    final harmless = <String>{};

    await runZoned(() async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      if (notch) {
        // The safe area of the iPhones: the island above and the home bar below take room from the app.
        const safe = FakeViewPadding(top: 62, bottom: 34);
        tester.view.padding = safe;
        tester.view.viewPadding = safe;
      }
      tester.platformDispatcher.textScaleFactorTestValue = double.parse(textScale);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({});
      final random = Random(seed);
      final agentErrors = TurnOrchestrator.agentErrors;

      // Saved before the app is ever booted: the save service keeps static hooks into the app that ran last.
      GameState? saved;
      if (start.startsWith('after:')) saved = playedGame(int.parse(start.substring(6)));
      if (start.startsWith('scenario:')) saved = scenarioGame(start.substring(9));
      GameRng.seed(seed);
      if (saved != null) expect(await tester.runAsync(() => SaveGameService.autoSave(saved!)), isTrue);

      String path() => trail.skip(max(0, trail.length - 8)).join(' > ');
      void found(String what) => findings.putIfAbsent(what, () => path());

      // Where each overflowing box was written; whether it matters is measured after the action (checks.dart).
      final lines = <Object, String>{};
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final at = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0) ?? '?';
        final message = d.exceptionAsString().split('\n').first;
        final box = d.informationCollector?.call().map((n) => n.value).whereType<RenderFlex>().firstOrNull;
        if (box != null && message.contains('overflowed')) {
          lines[box] = at;
        } else {
          found('$message  [$at]');
        }
      };

      void measure() {
        for (final loss in overflows(tester, size)) {
          final at = lines[loss.flex] ?? 'a box already reported';
          if (loss.what.isEmpty) {
            harmless.add(at);
          } else {
            found('overflow of ${loss.pixels.round()} px [$at]: ${loss.what.join('; ')}');
          }
        }
      }

      // A picture of the screen for every new finding, under build/crawler/.
      final screen = GlobalKey();
      var pictured = 0;
      Future<void> picture() async {
        if (findings.length == pictured) return;
        pictured = findings.length;
        await tester.runAsync(() async {
          final image = await (screen.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final name = '${start.replaceAll(RegExp(r'[^A-Za-z0-9]'), '_')}_${size.width.toInt()}_$seed-$pictured.png';
          File('build/crawler/$name')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }

      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      /// From the title into the saved game, the way a player does it.
      Future<void> enter() async {
        final go = find.byKey(const ValueKey('continue'));
        if (saved != null && go.evaluate().isNotEmpty) {
          await tester.tap(go);
          await settle();
        }
      }

      await tester.pumpWidget(RepaintBoundary(key: screen, child: ProviderScope(overrides: appOverrides, child: const MyApp())));
      await settle();
      measure();
      await picture();
      await enter();
      if (saved != null) {
        final shown = ProviderScope.containerOf(tester.element(find.byType(MaterialApp))).read(gameStateProvider).turn;
        expect(shown, saved.turn, reason: 'the start state $start is not on the screen');
      }

      Offset anywhere() => Offset(random.nextDouble() * (size.width - 2) + 1, random.nextDouble() * (size.height - 2) + 1);

      var stale = 0;
      for (var step = 0; step < (stepsOverride > 0 ? stepsOverride : steps); step++) {
        final all = <String, List<Element>>{};
        for (final e in tappable.hitTestable().evaluate()) {
          all.putIfAbsent(signature(e), () => []).add(e);
        }
        final fresh = all.keys.where((k) => !seen.contains(k)).toList();
        stale = fresh.isEmpty ? stale + 1 : 0;
        if (all.isEmpty || stale > 30) {
          // Nothing new for a while: back to the title, in the same app.
          stale = 0;
          trail.add('title');
          tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
          await settle();
          await enter();
          continue;
        }
        Offset centre(String k) {
          final box = all[k]![random.nextInt(all[k]!.length)].renderObject! as RenderBox;
          return box.localToGlobal(box.size.center(Offset.zero));
        }

        final roll = random.nextInt(100);
        if (roll < 10) {
          final p = anywhere(); // the map and anything that is not a button
          trail.add('point ${p.dx.round()},${p.dy.round()}');
          await tester.tapAt(p);
        } else if (roll < 18) {
          final lists = find.byType(Scrollable).hitTestable().evaluate().toList();
          if (lists.isEmpty) continue;
          final list = (lists[random.nextInt(lists.length)] as StatefulElement).state as ScrollableState;
          final box = list.context.findRenderObject()! as RenderBox;
          final by = (random.nextBool() ? 1.0 : -0.4) * 300;
          trail.add('scroll');
          await tester.dragFrom(box.localToGlobal(box.size.center(Offset.zero)), list.position.axis == Axis.vertical ? Offset(0, -by) : Offset(-by, 0));
        } else if (roll < 22) {
          final p = random.nextBool() ? anywhere() : centre(all.keys.elementAt(random.nextInt(all.length)));
          trail.add('long ${p.dx.round()},${p.dy.round()}');
          await tester.longPressAt(p);
        } else if (roll < 27) {
          final k = keys[random.nextInt(keys.length)];
          trail.add('key ${k.keyLabel}');
          await tester.sendKeyEvent(k);
        } else if (fresh.isEmpty && random.nextInt(3) == 0) {
          trail.add('back');
          await tester.binding.handlePopRoute();
        } else {
          final from = fresh.isNotEmpty ? fresh : all.keys.toList();
          final pick = from[random.nextInt(from.length)];
          seen.add(pick);
          trail.add(pick);
          await tester.tapAt(centre(pick));
        }
        await settle();
        for (final t in tester.widgetList<Text>(find.byType(Text))) {
          if (t.data != null && RegExp(r'^[a-z][A-Za-z0-9]*:[A-Za-z][A-Za-z0-9_.\-]*$').hasMatch(t.data!)) found('missing text ${t.data}');
        }
        final error = tester.takeException();
        if (error != null) found('$error'.split('\n').first);
        measure();
        await picture();
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      final left = tester.takeException();
      if (left != null) found('$left'.split('\n').first);
      FlutterError.onError = onError;
      for (final line in printed.where((l) => l.startsWith('Error') || l.contains(' failed: '))) {
        found('the app printed: $line');
      }
      if (TurnOrchestrator.agentErrors != agentErrors) found('a computer player threw during its turn');
    }, zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) => printed.add(line)));

    Zone.current.print('CRAWL $start ${size.width.toInt()} seed $seed: ${seen.length} controls, ${watch.elapsed.inSeconds} s, ${findings.length} findings, ${harmless.length} harmless overflows');
    for (final f in findings.entries) {
      Zone.current.print('FINDING ${start} ${size.width.toInt()}x${size.height.toInt()} | ${f.key} | after: ${f.value}');
    }
    expect(findings, isEmpty, reason: [for (final f in findings.entries) '${f.key}\n    after: ${f.value}'].join('\n'));
  }, timeout: const Timeout(Duration(minutes: 10)));
}
