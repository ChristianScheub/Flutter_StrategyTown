import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../settings_service.dart';
import '../../l10n/app_texts.dart';

/// The goals of a new player, in the order they are suggested.
enum FirstStep {
  foundCity('Found your city', 'Tap your settler, then "Found city"'),
  trainFarmer('Train a Farmer', '50 food · in your city panel'),
  workField('Put the farmer to work', 'tap a field, then Harvest'),
  chooseResearch('Choose research', 'the flask button'),
  trainLumberjack('Train a Lumberjack', 'wood for buildings'),
  buildTower('Build a defensive tower', 'protects the city'),
  tryAutopilot('Try the Autopilot', 'Manual · Selective · Full');

  final String _title, _hint;
  const FirstStep(this._title, this._hint);

  String get title => tr('firstSteps:$name.title', fallback: _title);
  String get hint => tr('firstSteps:$name.hint', fallback: _hint);
}

/// How the list shows on the map.
enum FirstStepsButton {
  /// Not at all (the list is still in the menu).
  none,

  /// The round button with the count.
  full,

  /// A small dot without a count (the player never opened the list).
  dot,
}

/// The first steps: which ones are done (worked out from the game, so a
/// player who has done something already sees it ticked at once), and when
/// the list shows on the map. It changes no game rule.
class FirstStepsController extends ChangeNotifier {
  /// The round from which the button leaves the map (the list stays in the menu).
  static const int hideFromRound = 12;

  /// The round by which a list that was never opened shrinks to a dot.
  static const int dotFromRound = 4;

  bool _loaded = false;
  bool hidden = false;
  bool always = false;
  bool openedEver = false;
  int games = 0;

  /// This game shows the button (decided when the game starts; a loaded game does not).
  bool enabledThisGame = false;

  /// The player switched on an autopilot mode or opened the autopilot.
  bool autopilotTried = false;

  /// Steps seen done in this game: they stay ticked.
  final Set<FirstStep> _seen = {};

  /// The list was complete (the note "All done" is shown once).
  bool completeNoted = false;

  FirstStepsController();

  Future<void> load() async {
    if (_loaded) return;
    hidden = await SettingsService.loadFirstStepsHidden();
    always = await SettingsService.loadFirstStepsAlways();
    openedEver = await SettingsService.loadFirstStepsOpened();
    games = await SettingsService.loadFirstStepsGames();
    _loaded = true;
    notifyListeners();
  }

  /// A new game starts: the button is on the map in the first game (or in
  /// every game, with the option), unless it was hidden for good.
  Future<void> startNewGame() async {
    await load();
    _seen.clear();
    autopilotTried = false;
    completeNoted = false;
    enabledThisGame = !hidden && (always || games == 0);
    if (enabledThisGame) {
      games++;
      await SettingsService.saveFirstStepsGames(games);
    }
    notifyListeners();
  }

  /// A game that was loaded or continued: no button (the menu still has the list).
  void loadedGame() {
    _seen.clear();
    enabledThisGame = false;
    notifyListeners();
  }

  /// What [state] says about [me]; a step once seen done stays done.
  Set<FirstStep> done(GameState state, String me) {
    final buildings = state.buildings.where((b) => b.ownerID == me).toList();
    bool has(BuildingType t) => buildings.any((b) => b.type == t);
    bool unit(UnitType t) => state.units.any((u) => u.ownerID == me && u.type == t);
    final research = state.researchOf(me);
    final now = <FirstStep>{
      if (has(BuildingType.cityCenter)) FirstStep.foundCity,
      if (unit(UnitType.farmer) || has(BuildingType.farm)) FirstStep.trainFarmer,
      if (has(BuildingType.farm)) FirstStep.workField,
      if (research.active.isNotEmpty || research.completed.isNotEmpty) FirstStep.chooseResearch,
      if (unit(UnitType.lumberjack) || has(BuildingType.lumberCamp)) FirstStep.trainLumberjack,
      if (has(BuildingType.defensiveTower)) FirstStep.buildTower,
      if (autopilotTried) FirstStep.tryAutopilot,
    };
    _seen.addAll(now);
    return {..._seen};
  }

  /// The first step not done yet, or null.
  FirstStep? next(Set<FirstStep> done) => FirstStep.values.where((s) => !done.contains(s)).firstOrNull;

  /// How the list shows on the map in [state].
  FirstStepsButton button(GameState state, String me) {
    if (!enabledThisGame || hidden) return FirstStepsButton.none;
    if (done(state, me).length == FirstStep.values.length) return FirstStepsButton.none;
    if (state.turn >= hideFromRound) return FirstStepsButton.none;
    if (state.turn >= dotFromRound && !openedEver) return FirstStepsButton.dot;
    return FirstStepsButton.full;
  }

  /// The small note "New: your first steps" (round 1, until the list was opened).
  bool showCallout(GameState state, String me) =>
      button(state, me) == FirstStepsButton.full && state.turn <= 1 && !openedEver;

  /// The player opened the list.
  Future<void> opened() async {
    if (openedEver) return;
    openedEver = true;
    notifyListeners();
    await SettingsService.saveFirstStepsOpened();
  }

  /// "Hide goals": gone from the map in every game from now on.
  Future<void> hide() async {
    hidden = true;
    notifyListeners();
    await SettingsService.saveFirstStepsHidden(true);
  }

  /// The option "Show first steps in new games" (switching it on also takes back "Hide goals").
  Future<void> setAlways(bool on) async {
    await load();
    always = on;
    if (on) hidden = false;
    notifyListeners();
    await SettingsService.saveFirstStepsAlways(on);
    if (on) await SettingsService.saveFirstStepsHidden(false);
  }

  void triedAutopilot() {
    if (autopilotTried) return;
    autopilotTried = true;
    notifyListeners();
  }
}

/// The one controller of the app (the options on the start screen reach it too).
final firstStepsProvider = ChangeNotifierProvider<FirstStepsController>((ref) {
  final c = FirstStepsController();
  c.load();
  return c;
});
