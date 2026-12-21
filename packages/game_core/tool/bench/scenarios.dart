import 'package:game_core/game_core.dart';

import 'fixed_calls.dart' as fixed;
import 'sim.dart';

/// The fixed scenarios. Never change one in place (its name would then stand
/// for something else): give a changed one a new name, so old results stay
/// comparable. The spec hash in every result catches an accidental change.

enum Kind {
  /// A whole game (or a stretch of one) played by the computer players.
  game,

  /// Single engine operations on a saved game, without computer players.
  engine,

  /// The fixed calls of the performance gate on a saved game (`fixed_calls.dart`): the work of the engine in a fixed
  /// set of path and reach queries and moves, counted exactly, with no computer player.
  calls,
}

class Scenario {
  final String name;
  final Kind kind;
  final GameSpec? spec;

  /// For [Kind.engine] and [Kind.calls]: the save the operations run on.
  final String? save;
  final String? stripTech;

  /// Part of the quick suite (the default); everything is in the full one.
  final bool quick;

  /// What the scenario tells about, in a line (shown by `list`).
  final String about;

  const Scenario(this.name, this.kind, this.about, {this.spec, this.save, this.stripTech, this.quick = false});

  String get hash => spec?.hash ?? Hash64.of('${kind == Kind.calls ? '${kind.name} ${fixed.version}' : 'engine'} $save ${saveHash(save!)}'
      '${stripTech == null ? '' : ' stripTech=$stripTech'}');
}

/// The saves the scenarios start from: states of a 4-player game (seed 7,
/// levels medium, medium, hard (adaptive), medium) at the given round. They
/// are fixed files, so the engine is measured on the same data whatever the
/// computer players do today.
const midSave = 'mid_r125';
const lateSave = 'late_r300';
const strideSave = 'stride_r30';

/// The round-125 save with submarines and destroyers on two sides (`make_stealth_save.dart`; arsenal concept N-02b, stage 2): the input of
/// the stealth scenarios, so the concealed set has work to do on every command.
const stealthSave = 'stealth_r125';

const _fourLevels = ['medium', 'medium', 'hard', 'medium'];

const scenarios = <Scenario>[
  Scenario('duel-medium', Kind.game, '2 players, Medium, 120 rounds from the start',
      quick: true,
      spec: GameSpec('duel-medium', seed: 21, players: 2, distance: StartDistance.near, levels: ['medium'], turns: 120)),
  Scenario('ffa4-mixed', Kind.game, '4 players (Medium x3, Adaptive), 110 rounds: the old tool/ai_prof.dart game',
      quick: true,
      spec: GameSpec('ffa4-mixed', seed: 7, players: 4, levels: _fourLevels, turns: 110)),
  Scenario('lvl-easy', Kind.game, '3 players all Easy, 100 rounds: cost of one level',
      quick: true, spec: GameSpec('lvl-easy', seed: 5, players: 3, levels: ['easy'], turns: 100)),
  Scenario('lvl-medium', Kind.game, '3 players all Medium, 100 rounds',
      quick: true, spec: GameSpec('lvl-medium', seed: 5, players: 3, levels: ['medium'], turns: 100)),
  Scenario('lvl-hardRules', Kind.game, '3 players all Hard (rules), 100 rounds',
      quick: true, spec: GameSpec('lvl-hardRules', seed: 5, players: 3, levels: ['hardRules'], turns: 100)),
  Scenario('lvl-hard', Kind.game, '3 players all Adaptive AI (network), 60 rounds (100 took 160 s)',
      quick: true, spec: GameSpec('lvl-hard', seed: 5, players: 3, levels: ['hard'], turns: 60)),
  Scenario('save-mid', Kind.game, 'from the round-125 save, 15 rounds with 4 computer players',
      quick: true,
      spec: GameSpec('save-mid', seed: 7, players: 4, levels: _fourLevels, turns: 15, save: midSave)),
  Scenario('engine-mid', Kind.engine, 'single engine operations on the round-125 save (no computer players)',
      quick: true, save: midSave),
  // ---- the rest of the full suite
  // The performance gate (concept N-02 (2)): fixed calls on the two stealth-free saves, no computer player.
  Scenario('calls-mid', Kind.calls, 'the fixed calls (reach and path of 200 units, 100 moves) on the round-125 save', save: midSave),
  Scenario('calls-late', Kind.calls, 'the fixed calls (reach and path of 200 units, 100 moves) on the round-300 save', save: lateSave),
  Scenario('calls-stride', Kind.calls, 'fixed calls with exoskeletons', save: strideSave),
  Scenario('calls-stride-off', Kind.calls, 'fixed calls on the same save with exoskeletons removed',
      save: strideSave, stripTech: 'exoskeletons'),
  Scenario('save-stride', Kind.game, '10 rounds with exoskeletons',
      spec: GameSpec('save-stride', seed: 7, players: 4, levels: ['medium'], turns: 10, save: strideSave)),
  Scenario('save-stride-off', Kind.game, '10 rounds on the same save with exoskeletons removed',
      spec: GameSpec('save-stride-off', seed: 7, players: 4, levels: ['medium'], turns: 10,
          save: strideSave, stripTech: 'exoskeletons')),
  // The stealth scenarios (stage 2, concept N-02b): the same programs on the save with submarines on two sides.
  Scenario('calls-stealth', Kind.calls, 'the fixed calls on the round-125 save with submarines and destroyers of two players (the concealed set at work)', save: stealthSave),
  Scenario('save-stealth', Kind.game, 'from the stealth save, 15 rounds with 4 computer players',
      spec: GameSpec('save-stealth', seed: 7, players: 4, levels: _fourLevels, turns: 15, save: stealthSave)),
  Scenario('calls-stealth-air', Kind.calls, 'fixed calls with stealth aircraft on two sides', save: 'stealth_air_r125'),
  Scenario('save-stealth-air', Kind.game, '15 rounds with two stealth wings and AWACS',
      spec: GameSpec('save-stealth-air', seed: 7, players: 4, levels: _fourLevels, turns: 15, save: 'stealth_air_r125')),
  Scenario('ffa3-late', Kind.game, '3 players (Medium, Hard, Easy), 250 rounds: long game, many units',
      spec: GameSpec('ffa3-late', seed: 21, players: 3, levels: ['medium', 'hardRules', 'easy'], turns: 250)),
  Scenario('ffa4-evlog', Kind.game, 'like ffa4-mixed with the event log on (as in the app), 60 rounds',
      spec: GameSpec('ffa4-evlog', seed: 7, players: 4, levels: _fourLevels, turns: 60, eventLog: true)),
  Scenario('huge-4p', Kind.game, '4 players on a huge start distance, 80 rounds: long paths, big map',
      spec: GameSpec('huge-4p',
          seed: 3, players: 4, distance: StartDistance.huge, levels: ['medium'], turns: 80)),
  Scenario('fog-deep-events', Kind.game, '3 players, fog of war, deep diplomacy, wild events and sky, 150 rounds',
      spec: GameSpec('fog-deep-events',
          seed: 11,
          players: 3,
          levels: ['hardRules', 'medium', 'easy'],
          turns: 150,
          fog: true,
          deepDiplomacy: true,
          events: EventFrequency.wild,
          sky: EventFrequency.wild)),
  // ---- the modes of a full game: deep diplomacy, fog of war, big maps
  Scenario('deep-4p', Kind.game, '4 players with deep diplomacy (deals, opinions), 200 rounds',
      spec: GameSpec('deep-4p',
          seed: 31, players: 4, levels: ['hardRules', 'medium', 'mediumEnhanced', 'easy'], turns: 200, deepDiplomacy: true)),
  Scenario('fog-4p', Kind.game, '4 players with fog of war, 200 rounds',
      spec: GameSpec('fog-4p',
          seed: 32, players: 4, levels: ['hardRules', 'medium', 'mediumEnhanced', 'easy'], turns: 200, fog: true)),
  Scenario('fog-deep-4p', Kind.game, '4 players with fog of war and deep diplomacy, 200 rounds',
      spec: GameSpec('fog-deep-4p',
          seed: 33,
          players: 4,
          levels: ['hardRules', 'medium', 'mediumEnhanced', 'easy'],
          turns: 200,
          fog: true,
          deepDiplomacy: true)),
  Scenario('huge-fog-deep-4p', Kind.game, '4 players on a huge start distance with fog and deep diplomacy, 150 rounds',
      spec: GameSpec('huge-fog-deep-4p',
          seed: 34,
          players: 4,
          distance: StartDistance.huge,
          levels: ['hardRules', 'medium', 'mediumEnhanced', 'easy'],
          turns: 150,
          fog: true,
          deepDiplomacy: true)),
  Scenario('huge-6p', Kind.game, '6 players on a huge start distance, 120 rounds: a big crowded map',
      spec: GameSpec('huge-6p',
          seed: 35,
          players: 6,
          distance: StartDistance.huge,
          levels: ['hardRules', 'medium', 'mediumEnhanced', 'easy', 'medium', 'hardRules'],
          turns: 120)),
  Scenario('save-late', Kind.game, 'from the round-300 save, 10 rounds with 4 computer players: a big late game',
      spec: GameSpec('save-late', seed: 7, players: 4, levels: _fourLevels, turns: 10, save: lateSave)),
];

/// Games that only the behaviour lock plays (they cost time but say a lot
/// about what a change must not touch). The benchmark scenarios are part of
/// the lock too.
const lockExtras = <GameSpec>[
  // Levels that the timing suite does not need (they add little to the timings).
  GameSpec('lvl-veryEasy', seed: 5, players: 3, levels: ['veryEasy'], turns: 100),
  GameSpec('lvl-mediumEnhanced', seed: 5, players: 3, levels: ['mediumEnhanced'], turns: 100),
  // A human opponent (the seat only ends its turn): the AI reacts differently to one.
  GameSpec('save-mid-human', seed: 7, players: 4, levels: _fourLevels, turns: 20, save: midSave, humanSeat: true),
  // The sets of the speed-up guard (tool/speedup_check.sh, sets a and b), so the lines
  // can be compared with tool/determinism_check.dart.
  GameSpec('ci-a-p2-s21', seed: 21, players: 2, levels: ['medium', 'hard', 'easy', 'veryEasy'], turns: 250),
  GameSpec('ci-a-p3-s21', seed: 21, players: 3, levels: ['medium', 'hard', 'easy', 'veryEasy'], turns: 250),
  GameSpec('ci-a-p4-s21', seed: 21, players: 4, levels: ['medium', 'hard', 'easy', 'veryEasy'], turns: 250),
  GameSpec('ci-a-p4-s33', seed: 33, players: 4, levels: ['medium', 'hard', 'easy', 'veryEasy'], turns: 250),
  GameSpec('ci-b-p3-s5',
      seed: 5, players: 3, distance: StartDistance.far, levels: ['hard', 'medium', 'medium', 'easy'], turns: 300),
  GameSpec('ci-b-p4-s13',
      seed: 13, players: 4, distance: StartDistance.far, levels: ['hard', 'medium', 'medium', 'easy'], turns: 300),
  GameSpec('classic-world',
      seed: 3, players: 3, classic: true, distance: StartDistance.near, levels: ['medium', 'easy', 'veryEasy'], turns: 150),
  GameSpec('mix-levels',
      seed: 9, players: 4, eventLog: true, levels: ['mediumEnhanced', 'mediumNext', 'hardRules', 'hard'], turns: 200),
  GameSpec('fog-near',
      seed: 17,
      players: 3,
      distance: StartDistance.near,
      fog: true,
      eventLog: true,
      levels: ['hardRules', 'medium', 'medium'],
      turns: 200),
  GameSpec('events-wild-4p',
      seed: 23,
      players: 4,
      levels: ['medium', 'hardRules', 'medium', 'easy'],
      turns: 200,
      eventLog: true,
      events: EventFrequency.wild,
      sky: EventFrequency.wild),
  GameSpec('save-air', seed: 1, players: 2, levels: ['mediumEnhanced'], turns: 60, save: 'air_demo'),
  GameSpec('save-overseas', seed: 7, players: 2, levels: ['mediumEnhanced'], turns: 60, save: 'overseas_demo'),
];

Scenario? scenarioByName(String name) {
  for (final s in scenarios) {
    if (s.name == name) return s;
  }
  return null;
}

/// All games of the behaviour lock: the benchmark games and the extras.
List<GameSpec> lockSpecs({required bool quick}) => [
      for (final s in scenarios)
        if (s.spec != null && (!quick || s.quick)) s.spec!,
      if (!quick) ...lockExtras else ...lockExtras.where((e) => const {'ci-a-p2-s21', 'ci-a-p3-s21', 'classic-world', 'save-air', 'save-mid-human', 'fog-near'}.contains(e.name)),
    ];
