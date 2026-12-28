import 'dart:async';
// The new-game detection of the game screens (written in PR 1 of the scenario-engine refactoring as a safety net for the
// state-sequence heuristic, kept in PR 4b for the game generation that replaced it).
//
// A game screen is told "a new game entered" by the game generation (`gameGenerationProvider`, raised by `adoptGame`
// for every start and every load, D-66); it no longer guesses it from the sequence of states. `_onNewGame` in
// `lib/screens/game_screen.dart` and in `lib/ui3d/widgets/game_3d_screen.dart` begins the picture, the recording (in
// `GameScreen` only, together with the static hand-over fields `SaveGameService.pendingExplored` and
// `RecordingSave.pending` that a load leaves behind) and the autosaver again. A start through the facade
// (`initGameForGuiServiceProvider`) still emits `GameState.empty()` first (the autopilot hub tells a restart by the
// number of players), which the screens now ignore. This file says what the player gets out of it.
//
// What is covered (the REAL screens are pumped, nothing is faked on the production side):
//  * `GameScreen`: a start before the screen opens, a second start with the same players while the
//    screen is open, a start with another number of players, an AI-only game, a load (hand-over
//    fields) while the screen is open and before it opens, an ordinary round, a change of the
//    current player. Observed: `RecordingSession` (the recorder object, the parts, the entries and
//    the start line, i.e. the state the recording begins at), the screen's `ExploredArea` (reachable
//    through `SaveGameService.exploredToSave`, which the screen sets) and the `AutoSaver`.
//  * `Game3DScreen` (only used by `main_3d.dart`): the explored area (the only thing its detection
//    drives; it has no recording, no autosaver and no hand-over fields). The area is read from the
//    `explored` field of its `GameMap3D`.
//
// How the AutoSaver is observed: it is private to the screen, so the test lets the screen's own
// 15-minute timer fire (`tester.pump(15 min)`, the fake clock) and counts the autosaves that appear
// in the save list. An autosaver that was not reset saves nothing: it saved this round already, and
// its two-minute gap (real clock) has not passed. A reset one saves again at once.
//
// What is NOT covered: the taps of the real start screen / new-game dialog (`leave_game_test.dart`
// and `start_flow_test.dart` do that), the zoom jump of a start (it is not part of the detection),
// the other `_track*` reactions of `GameScreen` (round report, era, events, ...), the app-lifecycle
// route to the autosaver (`paused` / `hidden`; only the 15-minute timer is used), anything on
// Android or iOS, and the GPU renderer (the web/test build falls back to the classic map, as in the
// other widget tests). It runs on the Dart VM (`flutter test`), not in a browser.
//
// A game started WHILE the screen is open is recorded from its complete start (the players, their units, the current
// player): the generation arrives after the state of the start, so the recorder never sees the empty or half-built one.
// The last test turns the old "known gap" around: a state replaced in ONE step by a game with the same players and a
// round that does not go down is a new game now.
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/recording/recording_save.dart';
import 'package:flutter_city_frontend/services/recording/recording_session.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_3d_screen.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One human and one computer player ("human_player_1", "ai_player_1").
const duel = GameSetup(levels: ['easy']);

/// One human and two computer players: another number of players.
const trio = GameSetup(levels: ['easy', 'easy']);

/// Puts everything the screens and the tests touch statically back to its start.
void resetGlobals() {
  GameRng.unseed();
  RecordingSession.current?.stop();
  RecordingSession.current = null;
  RecordingSession.closed = [];
  GameRecorder.active = null;
  RecordingSave.pending = null;
  RecordingSave.textToSave = null;
  SaveGameService.pendingExplored = null;
  SaveGameService.exploredToSave = null;
  SaveGameService.levelSummary = null;
  SaveGameService.lastProblem = null;
  // What a load hands over to the other parts of the game screen, and what the screen registers.
  AutoHarvestSave.pendingUpgrade = null;
  AutoHarvestSave.pendingWorkers = null;
  AutoHarvestSave.pendingHub = null;
  AutoHarvestSave.pendingAreas = null;
  AutoHarvestSave.pendingOrders = null;
  AutoHarvestSave.upgradeToSave = null;
  AutoHarvestSave.workersToSave = null;
  AutoHarvestSave.hubToSave = null;
  AutoHarvestSave.ordersToSave = null;
  AutoHarvestSave.areaToSave.clear();
}

/// A game screen on a game, and the handles the checks need.
class Rig {
  Rig(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  GameState get state => container.read(gameStateProvider);
  GameController get controller => container.read(gameControllerProvider);
  InitGameForGuiService get starter => container.read(initGameForGuiServiceProvider);

  /// Lets the screen run its post-frame callbacks and the async work after a change.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Starts a game of [setup] on the world [seed] (the facade, as the screens' "new game" does).
  void start(int seed, GameSetup setup) {
    GameRng.seed(seed);
    expect(starter.initSinglePlayerGame(setup: setup), isTrue);
  }

  /// Starts a game of two humans at one device (the player changes without a new game).
  void startHotSeat(int seed) {
    GameRng.seed(seed);
    expect(starter.initCustomGame(playerConfigs: [PlayerConfig.human('Anna'), PlayerConfig.human('Ben')]), isTrue);
  }

  /// Starts a game of computer players only (as `main_3d.dart` can).
  void startAiGame(int seed, {int players = 2}) {
    GameRng.seed(seed);
    expect(starter.initAITestGame(aiPlayerCount: players), isTrue);
  }

  /// An ordinary round: the round goes up by one, the players stay.
  Future<void> playRound() async {
    final before = state;
    controller.endTurn();
    await settle();
    expect(state.turn, before.turn + 1, reason: 'the round ended');
    expect(state.playerManager.playerIds, before.playerManager.playerIds);
    expect(state.currentPlayerId, before.currentPlayerId);
  }

  /// Walks the current player's first settler as far as one move goes, so that the player has seen
  /// more than the start shows (the explored area gets one more place it was seen from).
  Future<void> explore() async {
    final me = state.currentPlayerId;
    final settler = state.units.firstWhere((u) => u.ownerID == me && u.type == UnitType.settler);
    final start = settler.position;
    int away(Position p) => (p.x - start.x).abs() + (p.y - start.y).abs();
    final goals = MovementRules.validMoves(state, settler).toList()..sort((a, b) => away(b).compareTo(away(a)));
    expect(goals, isNotEmpty, reason: 'the settler can move');
    expect(controller.moveUnit(settler.id, goals.first), isTrue);
    await settle();
  }

  /// What the player's autosaves look like now (oldest first).
  Future<List<Map<String, dynamic>>> autosaves() async {
    final list = await tester.runAsync(SaveGameService.getSaveList);
    return [
      for (final s in list!)
        if ((s['name'] as String).startsWith(SaveGameService.autoSaveName)) s,
    ];
  }

  /// Lets the screen's 15-minute autosave timer fire once and returns the autosaves there are
  /// then. A save is asynchronous: this waits at least a moment (so that a save that must NOT
  /// happen would show) and, when [until] saves are expected, until they are there.
  Future<List<Map<String, dynamic>>> autosaveTick({required int until}) async {
    await tester.pump(const Duration(minutes: 15));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    final giveUp = DateTime.now().add(const Duration(seconds: 10));
    var saves = await autosaves();
    while (saves.length < until && DateTime.now().isBefore(giveUp)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      saves = await autosaves();
    }
    await tester.pump();
    return saves;
  }

  /// A save made by the player (not by the autosaver) of the game as it is now, as the save menu
  /// does it: with the explored area and the recording of the screen.
  Future<String> saveByHand() async {
    expect(await tester.runAsync(() => SaveGameService.saveGame(state, name: 'by hand')), isTrue);
    final list = await tester.runAsync(SaveGameService.getSaveList);
    return list!.firstWhere((s) => s['name'] == 'by hand')['key'] as String;
  }

  /// Loads a save into the running game the way the load list does: the hand-over fields are set,
  /// then the state is replaced (no empty state in between).
  Future<void> load(String key) async {
    final loaded = await tester.runAsync(() => SaveGameService.loadGame(key));
    expect(loaded, isNotNull);
    container.read(gameStateProvider.notifier).loadGameState(loaded!);
    await settle();
  }
}

/// The explored area of `GameScreen`: the screen hands it to the save service (to save it).
ExploredArea gameScreenExplored() {
  final area = SaveGameService.exploredToSave;
  expect(area, isNotNull, reason: 'GameScreen registers its explored area for saving');
  return area!;
}

/// What the current player of [state] has seen if it has only stood where its units and buildings
/// stand now (the explored area as a new game, or a first look at a loaded one, would show it).
List<int> seenAtStartOf(GameState state) =>
    (ExploredArea()..see(state, state.currentPlayerId)).toJson()..sort();

List<int> anchorsOf(ExploredArea area) => area.toJson()..sort();

/// The first line of the running recording: where the recording begins.
Map<String, dynamic> recordingStart() {
  final first = RecordingSession.current!.lines.first;
  return jsonDecode(first) as Map<String, dynamic>;
}

/// The players a recording begins with.
List<String> recordedPlayers(Map<String, dynamic> start) {
  final state = start['state'] as Map<String, dynamic>;
  return ((state['playerManager'] as Map<String, dynamic>)['players'] as Map<String, dynamic>).keys.toList();
}

/// How many round marks the running recording holds.
int recordedRounds() => RecordingSession.current!.lines.where((l) => l.contains('"e":"round"')).length;

void main() {
  // The recording runs in the developer mode only.
  setUp(() => DeveloperMode.instance = DeveloperMode(true));
  tearDown(() => DeveloperMode.instance = DeveloperMode());
  setUp(() {
    resetGlobals();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(resetGlobals);

  /// Opens [screen] on a container that already holds the game started by [prepare].
  Future<Rig> open(WidgetTester tester, Widget screen, {void Function(Rig rig)? prepare}) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The test font is much wider than the real one: the panels may report an overflow, which is
    // not what this test is about.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) report(details);
    };
    addTearDown(() => FlutterError.onError = report);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final rig = Rig(tester, container);
    prepare?.call(rig);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: screen)));
    // (registered after the container, so it runs first: the screen is gone before its providers)
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
    await rig.settle();
    return rig;
  }

  /// Plays on in the running game, starts [next] through the facade while the screen is open, and
  /// checks that the recording, the explored area and the autosaver began again.
  Future<void> expectRestartBy(Rig rig, void Function() next, {required bool samePlayers}) async {
    final oldRecorder = RecordingSession.current!;
    final oldPlayers = rig.state.playerManager.playerIds.toList();
    final startAnchors = anchorsOf(gameScreenExplored());

    // Play on: a step that shows more of the world, then a round.
    await rig.explore();
    await rig.playRound();
    final oldRound = rig.state.turn;
    final oldEntries = RecordingSession.entries;
    expect(oldRound, 2);
    expect(oldEntries, greaterThan(1), reason: 'the commands and the round are recorded');
    expect(recordedRounds(), 1);
    expect(anchorsOf(gameScreenExplored()).length, greaterThan(startAnchors.length), reason: 'the player has seen more now');
    // The autosaver saves this round (and does not save it a second time).
    var saves = await rig.autosaveTick(until: 1);
    expect(saves.map((s) => s['round']), [oldRound]);
    saves = await rig.autosaveTick(until: 1);
    expect(saves, hasLength(1), reason: 'nothing new to save for a running autosaver');

    next();
    await rig.settle();

    final players = rig.state.playerManager.playerIds.toList();
    expect(players.length == oldPlayers.length && players.toSet().containsAll(oldPlayers), samePlayers,
        reason: 'the premise of this case: the same players, or not');
    expect(rig.state.turn, lessThan(oldRound), reason: 'a new game, not the old one played on');

    // The recording began again at the new game.
    expect(identical(RecordingSession.current, oldRecorder), isFalse);
    expect(identical(GameRecorder.active, RecordingSession.current), isTrue, reason: 'the new recording is the one commands report to');
    expect(RecordingSession.parts, 1, reason: 'a new game keeps no part of the old one');
    expect(RecordingSession.closed, isEmpty);
    expect(recordedRounds(), 0, reason: 'no round of the old game is in it');
    expect(RecordingSession.entries, lessThan(oldEntries), reason: 'the counters of the new game, not those of the old');
    expect(recordingStart()['state']['turn'], rig.state.turn, reason: 'it begins in the round of the new game');
    expect(recordedPlayers(recordingStart()), unorderedEquals(players));
    expect(recordingStart()['state']['currentPlayerId'], rig.state.currentPlayerId, reason: 'from the complete start, not a half-built one');
    expect((recordingStart()['state']['units'] as List), hasLength(rig.state.units.length), reason: 'with the units of the start');
    // The explored area is what the new game's current player has seen: nothing of the old game.
    expect(anchorsOf(gameScreenExplored()), seenAtStartOf(rig.state));
    // The autosaver forgot its last save: it saves the new game at once.
    saves = await rig.autosaveTick(until: 2);
    expect(saves.map((s) => s['round']), [oldRound, rig.state.turn]);
    expect(saves.last['players'], players.length);
  }

  group('GameScreen', () {
    testWidgets('a first start: the recording begins at the new game, the explored area is what the player sees, the autosaver is armed',
        (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));

      expect(RecordingSession.parts, 1);
      expect(RecordingSession.entries, 0, reason: 'nothing has been played yet');
      expect(identical(GameRecorder.active, RecordingSession.current), isTrue);
      expect(recordingStart()['state']['turn'], rig.state.turn);
      expect(recordedPlayers(recordingStart()), ['human_player_1', 'ai_player_1']);
      expect(anchorsOf(gameScreenExplored()), seenAtStartOf(rig.state));
      expect(await rig.autosaves(), isEmpty);
      final saves = await rig.autosaveTick(until: 1);
      expect(saves, hasLength(1), reason: 'a fresh autosaver saves the game');
      expect(saves.single['round'], rig.state.turn);
    });

    testWidgets('a second start with the SAME players restarts the recording, clears the explored area and re-arms the autosaver',
        (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
      await expectRestartBy(rig, () => rig.start(8, duel), samePlayers: true);
    });

    testWidgets('a start with MORE players does the same', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
      await expectRestartBy(rig, () => rig.start(8, trio), samePlayers: false);
    });

    testWidgets('a start with FEWER players does the same', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, trio));
      await expectRestartBy(rig, () => rig.start(8, duel), samePlayers: false);
    });

    testWidgets('a game of computer players only, started again with the same ids, does the same', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.startAiGame(7));
      await expectRestartBy(rig, () => rig.startAiGame(8), samePlayers: true);
    });

    testWidgets('a start, then the SAME seed again (an identical new game) still starts everything again', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
      await expectRestartBy(rig, () => rig.start(7, duel), samePlayers: true);
    });

    testWidgets('an ordinary round (the round +1, the same players) restarts nothing', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
      final recorder = RecordingSession.current!;
      final atStart = anchorsOf(gameScreenExplored());
      await rig.explore();
      final seen = anchorsOf(gameScreenExplored());
      expect(seen.length, greaterThan(atStart.length));
      expect(await rig.autosaveTick(until: 1), hasLength(1));

      for (var round = 0; round < 2; round++) {
        await rig.playRound();
      }
      expect(rig.state.turn, 3);

      expect(identical(RecordingSession.current, recorder), isTrue, reason: 'the same recording runs on');
      expect(identical(GameRecorder.active, recorder), isTrue);
      expect(RecordingSession.parts, 1);
      expect(RecordingSession.entries, greaterThanOrEqualTo(3), reason: 'the step and two round marks are in it');
      expect(recordingStart()['state']['turn'], 1, reason: 'it still begins at the start of this game');
      final explored = gameScreenExplored();
      expect(anchorsOf(explored), containsAll(seen), reason: 'what was seen stays seen (the start and the step)');
      // The autosaver is not reset: a later round is inside its two-minute gap, so it saves nothing.
      expect(await rig.autosaveTick(until: 1), hasLength(1));
    });

    testWidgets('another current player (same game): the picture starts again, the recording and the autosaver run on', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.startHotSeat(7));
      final recorder = RecordingSession.current!;
      expect(await rig.autosaveTick(until: 1), hasLength(1));
      final first = rig.state.currentPlayerId;
      expect(anchorsOf(gameScreenExplored()), seenAtStartOf(rig.state));

      rig.controller.switchToPlayer('human_player_2');
      await rig.settle();

      expect(rig.state.currentPlayerId, isNot(first));
      expect(anchorsOf(gameScreenExplored()), seenAtStartOf(rig.state), reason: 'only what the new current player has seen');
      expect(identical(RecordingSession.current, recorder), isTrue, reason: 'it is the same game');
      expect(RecordingSession.parts, 1);
      expect(await rig.autosaveTick(until: 1), hasLength(1), reason: 'the autosaver was not reset');
    });

    group('a loaded game (the hand-over fields of the save service)', () {
      testWidgets('while the screen is open: the saved explored area comes back, the saved recording is kept as a part, the autosaver restarts',
          (tester) async {
        final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
        await rig.playRound();
        await rig.explore();
        final savedAnchors = anchorsOf(gameScreenExplored());
        final savedRound = rig.state.turn;
        final key = await rig.saveByHand();

        // Play on past the save: one more round, more explored, an autosave.
        await rig.playRound();
        await rig.explore();
        expect(anchorsOf(gameScreenExplored()), isNot(savedAnchors), reason: 'more has been seen since the save');
        final recorder = RecordingSession.current!;
        final autosavedRound = rig.state.turn;
        expect((await rig.autosaveTick(until: 1)).map((s) => s['round']), [autosavedRound]);

        await rig.load(key);

        expect(rig.state.turn, savedRound);
        expect(SaveGameService.pendingExplored, isNull, reason: 'the screen took the explored area over');
        expect(RecordingSave.pending, isNull, reason: 'the screen took the recording over');
        // Explored: what the save had seen, not what came after it.
        expect(anchorsOf(gameScreenExplored()), savedAnchors);
        // Recording: the saved recording is the part before, a new part runs now.
        expect(identical(RecordingSession.current, recorder), isFalse);
        expect(identical(GameRecorder.active, RecordingSession.current), isTrue);
        expect(RecordingSession.parts, 2);
        expect(RecordingSession.closed, hasLength(1));
        expect(RecordingSession.entries, greaterThan(0), reason: 'the saved part holds what had been played');
        expect(RecordingSession.current!.lines, hasLength(1), reason: 'the new part holds its start only');
        expect(recordingStart()['state']['turn'], savedRound);
        // Autosaver: forgot its last save (a later round, inside the gap), so it saves the loaded game.
        final saves = await rig.autosaveTick(until: 2);
        expect(saves.map((s) => s['round']), [autosavedRound, savedRound]);
      });

      testWidgets('before the screen opens (the main menu "continue"): the same happens when it opens', (tester) async {
        final first = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
        await first.playRound();
        await first.explore();
        final savedAnchors = anchorsOf(gameScreenExplored());
        final savedRound = first.state.turn;
        final key = await first.saveByHand();
        // Back at the main menu: the screen is gone, its game is still there.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        final recorder = RecordingSession.current!;

        // "Continue": the save is loaded into a game that is not shown, then the screen opens.
        final loaded = await tester.runAsync(() => SaveGameService.loadGame(key));
        first.container.read(gameStateProvider.notifier).loadGameState(loaded!);
        expect(SaveGameService.pendingExplored, isNotNull);
        expect(RecordingSave.pending, isNotNull);
        await tester.pumpWidget(UncontrolledProviderScope(container: first.container, child: const MaterialApp(home: GameScreen())));
        await first.settle();

        expect(SaveGameService.pendingExplored, isNull);
        expect(RecordingSave.pending, isNull);
        expect(anchorsOf(gameScreenExplored()), savedAnchors);
        expect(identical(RecordingSession.current, recorder), isFalse);
        expect(RecordingSession.parts, 2, reason: 'the saved part and the new one');
        expect(recordingStart()['state']['turn'], savedRound);
        expect(RecordingSession.current!.lines, hasLength(1));
        final saves = await first.autosaveTick(until: 1);
        expect(saves, hasLength(1), reason: 'a fresh autosaver saves the loaded game');
        expect(saves.single['round'], savedRound);
      });
    });
  });

  testWidgets('a round that ended is autosaved at once, without a word', (tester) async {
    final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
    final turn = rig.state.turn;
    unawaited(rig.controller.endTurnAsync());
    await rig.settle();
    await rig.settle();
    expect(rig.state.turn, turn + 1);
    expect((await rig.autosaves()).map((s) => s['round']), [turn + 1]);
    expect(find.textContaining('utosaved'), findsNothing);
  });

  testWidgets('going to the background saves what changed beside the game since the round, once', (tester) async {
    final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
    unawaited(rig.controller.endTurnAsync());
    await rig.settle();
    await rig.settle();
    Future<void> leave() async {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await rig.settle();
      await rig.settle();
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await rig.settle();
    }

    final state = rig.state;
    await leave();
    expect(await rig.autosaves(), hasLength(1), reason: 'nothing changed since the round');
    // A setting of an autopilot: no command, the game state stays as it is.
    AutoHarvestSave.areaToSave['research'] = () => {'changed': true};
    await leave();
    expect(identical(rig.state, state), isTrue);
    expect(await rig.autosaves(), hasLength(2));
  });

  group('Game3DScreen (explored area only)', () {
    /// The explored area of the 3D screen (it hands it to its map).
    ExploredArea exploredOf(WidgetTester tester) {
      final area = tester.widget<GameMap3D>(find.byType(GameMap3D)).explored;
      expect(area, isNotNull);
      return area!;
    }

    testWidgets('a first start: the explored area is what the player sees', (tester) async {
      final rig = await open(tester, const Game3DScreen(), prepare: (rig) => rig.start(7, duel));
      expect(anchorsOf(exploredOf(tester)), seenAtStartOf(rig.state));
    });

    for (final (name, first, second) in [
      ('the same players', duel, duel),
      ('more players', duel, trio),
      ('fewer players', trio, duel),
    ]) {
      testWidgets('a second start with $name clears the explored area', (tester) async {
        final rig = await open(tester, const Game3DScreen(), prepare: (rig) => rig.start(7, first));
        final startAnchors = anchorsOf(exploredOf(tester));
        await rig.explore();
        await rig.playRound();
        expect(anchorsOf(exploredOf(tester)).length, greaterThan(startAnchors.length));

        rig.start(8, second);
        await rig.settle();

        expect(rig.state.turn, 1);
        expect(anchorsOf(exploredOf(tester)), seenAtStartOf(rig.state), reason: 'nothing of the old game');
      });
    }

    testWidgets('a game that replaces the old one in one step (same players, same round) clears it too', (tester) async {
      final rig = await open(tester, const Game3DScreen(), prepare: (rig) => rig.start(7, duel));
      await rig.explore();
      final oldSeen = anchorsOf(exploredOf(tester));

      GameRng.seed(8);
      final other = ProviderContainer();
      addTearDown(other.dispose);
      expect(other.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: duel), isTrue);
      final replacement = other.read(gameStateProvider);
      expect(replacement.turn, rig.state.turn);
      expect(replacement.playerManager.playerIds, rig.state.playerManager.playerIds);

      // No empty state in between: only the game generation tells the screen.
      rig.container.read(gameStateProvider.notifier).loadGameState(replacement);
      await rig.settle();

      expect(anchorsOf(exploredOf(tester)), seenAtStartOf(replacement));
      expect(anchorsOf(exploredOf(tester)), isNot(containsAll(oldSeen)));
    });

    testWidgets('an ordinary round (the round +1, the same players) keeps what was seen', (tester) async {
      final rig = await open(tester, const Game3DScreen(), prepare: (rig) => rig.start(7, duel));
      final atStart = anchorsOf(exploredOf(tester));
      await rig.explore();
      final seen = anchorsOf(exploredOf(tester));
      expect(seen.length, greaterThan(atStart.length));
      await rig.playRound();
      await rig.playRound();
      expect(anchorsOf(exploredOf(tester)), containsAll(seen));
    });
  });

  group('a game that replaces the old one in one step', () {
    // Before the game generation such a replacement (no empty state before it, the same players, a round that does not go
    // down) was not recognised: the old recording kept running, the explored area kept the old game's tiles and the
    // autosaver was not reset. It is a new game now.
    testWidgets('with the same players, not in an earlier round, begins everything again', (tester) async {
      final rig = await open(tester, const GameScreen(), prepare: (rig) => rig.start(7, duel));
      final recorder = RecordingSession.current!;
      await rig.explore();
      final oldSeen = anchorsOf(gameScreenExplored());
      expect(await rig.autosaveTick(until: 1), hasLength(1));
      // A unit of the old game is selected (the selection lives apart from the game).
      final settler = rig.state.units.firstWhere((u) => u.ownerID == rig.state.currentPlayerId && u.type == UnitType.settler);
      rig.controller.selectUnit(settler.id);
      expect(rig.container.read(selectionProvider).unitId, settler.id);

      // The other game, built apart from the screen (its own providers, a fresh world).
      GameRng.seed(8);
      final other = ProviderContainer();
      addTearDown(other.dispose);
      expect(other.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: duel), isTrue);
      final replacement = other.read(gameStateProvider);
      expect(replacement.turn, rig.state.turn);
      expect(replacement.playerManager.playerIds, rig.state.playerManager.playerIds);

      // (`adoptGame` drops the selection of the old game, K-33.)
      rig.container.read(gameStateProvider.notifier).loadGameState(replacement);
      // At once, before the screen can select the settler of the new game itself.
      expect(rig.container.read(selectionProvider).unitId, isNull, reason: 'adoptGame dropped the selection of the old game');
      await rig.settle();

      final selected = rig.container.read(selectionProvider).unitId;
      expect(selected, isNot(settler.id), reason: 'the selection of the old game is gone');
      expect(selected == null || rig.state.units.any((u) => u.id == selected), isTrue,
          reason: 'what is selected now is a unit of the new game (the screen selects its first settler)');
      expect(identical(RecordingSession.current, recorder), isFalse, reason: 'a new recording');
      expect(RecordingSession.entries, 0);
      expect(recordingStart()['state']['turn'], replacement.turn);
      expect(anchorsOf(gameScreenExplored()), seenAtStartOf(replacement));
      expect(anchorsOf(gameScreenExplored()), isNot(containsAll(oldSeen)), reason: 'nothing of the old game stays');
      expect((await rig.autosaveTick(until: 2)), hasLength(2), reason: 'the autosaver was reset: it saves the new game');
    });
  });
}
