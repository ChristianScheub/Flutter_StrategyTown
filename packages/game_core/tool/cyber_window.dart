import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';

/// The measurement of the hack (arsenal concept, stage 4, checklist 4, PR 4.3): over the ten rounds of a hack window the research ticks
/// that the victim's universities apply are 70 % of the unhacked sum, within one tick per university, and 85 % within one tick with
/// `cryptography`; and the state "hacked all the time" of 6.2.5 rule 4.
///
///   dart run tool/cyber_window.dart [--games 50] [--seed 1] [--players 3] [--at 60,77,95] [--levels hard,hard,medium]
///       [--start-era 5] [--tech id,id] [--window 10] [--all-the-time 14,16,18] [--quiet]
///
/// Every game is played by computer players (seeded, as `determinism_check.dart` does, with `--start-era 6` by default) and its state
/// is **saved** (written to JSON and read back) at each of the rounds of `--at`, each moved on by `seed % 7` rounds so that the windows
/// start at every phase of the tick pattern; everything below is played from such a state with the
/// computer players off: only the commands of the measurement are given (`Hack`), and the rounds are the rounds of the game
/// (`GameState.nextTurn`).
///
///  * **The window.** Every player with a library and a research that runs through the window becomes the victim in turn (one
///    measurement each); another player (not its ally: an alliance between them is ended in the copy) gets what a hack needs (a data
///    centre, `computers` and `cyber_warfare`, the price in the stores) and the victim `networks`, and the window is played twice from
///    the saved state, unhacked and hacked (the hack is the command `Hack`), for the victim as it is and with `cryptography`. For every
///    university whose research does not finish inside the window (the ticks of one that finishes stop, hacked or not) the ticks are
///    counted: the hacked sum must be 70 % of the unhacked one within one tick (drag 300), 85 % within one tick with `cryptography`
///    (drag 150). The completed technologies of the runs are reported and not gated (an era VI technology takes 14 to 18 rounds, so a
///    victim completes 0 to 3 in ten rounds, and they depend on the phase of each running research).
///  * **Hacked all the time.** The victim is hacked again at every cooldown (round 0, 8, 16 ...) for 14, 16 and 18 rounds (the time of a
///    technology of era VI): the share of research ticks it loses, with and without `cryptography`, and `firewalls` on top.
///  * **The price.** What one hack costs as a share of the hacker's income of that resource per round (`StatsService` production at the
///    saved state).
///
/// Exits 1 when a window of the criterion fails (and prints it), else 0.
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final games = int.parse(opt('games', '50'));
  final seed0 = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '3'));
  final at = opt('at', '60,77,95').split(',').map(int.parse).toList()..sort();
  final window = int.parse(opt('window', '10'));
  final levels = opt('levels', 'hard,hard,medium').split(',');
  final longRuns = opt('all-the-time', '14,16,18').split(',').map(int.parse).toList();
  final quiet = args.contains('--quiet');
  SeededResearch? seeded;
  try {
    seeded = SeededResearch.fromArgs(args) ?? SeededResearch.fromArgs(['--start-era', '6']);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }

  CentralPlayers.verbose = false;
  final watch = Stopwatch()..start();
  final tally = _Tally();
  final failures = <String>[];
  print('# The hack window: ${seeded!.description}, $players players (${levels.join(', ')}), saved at rounds ${at.join(', ')}, $games games from seed $seed0');
  print('');
  for (var g = 0; g < games; g++) {
    final seed = seed0 + g;
    for (final saved in _play(seed, players, [for (final r in at) r + seed % 7], levels, seeded)) {
      final plans = _Plan.allOf(saved);
      if (plans.isEmpty) {
        if (!quiet) print('seed $seed, round ${saved.turn}: no victim (no player with a library and a university)');
        tally.skipped++;
        continue;
      }
      for (final plan in plans) {
        final line = _measure(saved, plan, window, longRuns, tally, failures, seed);
        if (!quiet) print(line);
      }
    }
  }

  print('');
  print('## Result');
  print('');
  tally.print(window);
  print('');
  print('${tally.games} windows measured in $games games, ${tally.skipped} saved states without a victim, ${watch.elapsed.inSeconds} s');
  if (failures.isEmpty) {
    print('RESULT PASS: every window is within one tick per university of 70 % (drag 300) and 85 % (drag 150, cryptography)');
    exit(0);
  }
  print('RESULT FAIL: ${failures.length} windows');
  for (final f in failures) {
    print('  $f');
  }
  exit(1);
}

/// Plays one seeded game of computer players and returns its state at each round of [at] **saved and loaded again** (JSON text and back).
List<GameState> _play(int seed, int players, List<int> at, List<String> levels, SeededResearch seeded) {
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.near);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  for (var i = 0; i < ids.length; i++) {
    final level = AiDifficulty.byName(levels[i < levels.length ? i : levels.length - 1]) ?? AiDifficulty.medium;
    // The way a game takes: the state names the level. A level that is not built yet has no such way.
    if (!ctl.setAiDifficultyFor(ids[i], level.name)) notifier.setAiPlayerProfile(ids[i], level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  final saved = <GameState>[];
  for (var t = 0; t <= at.last; t++) {
    if (c.read(gameStateProvider).isGameOver) break;
    if (at.contains(t)) {
      saved.add(GameState.fromJson(jsonDecode(jsonEncode(c.read(gameStateProvider).toJson())) as Map<String, dynamic>));
    }
    // Every round again: a player without a library forgets its technologies at the end of the round.
    notifier.updateState(seeded.seed(c.read(gameStateProvider)));
    ctl.endTurn();
  }
  c.dispose();
  return saved;
}

/// Who is hacked by whom in a saved state.
class _Plan {
  final String victim, hacker;
  _Plan(this.victim, this.hacker);

  /// One plan for every player with a library and at least one university: the victim; the hacker is the first other player that still
  /// plays, by id (so the choice is the same on every run).
  static List<_Plan> allOf(GameState s) {
    final out = <_Plan>[];
    final ids = [...s.activePlayerIds]..sort();
    for (final id in ids) {
      if (!ResearchRules.hasLibrary(s, id)) continue;
      if (!s.buildings.any((b) => b.ownerID == id && b.type == BuildingType.university)) continue;
      final others = [for (final o in ids) if (o != id) o];
      if (others.isNotEmpty) out.add(_Plan(id, others.first));
    }
    return out;
  }
}

/// [s] with what the measurement needs: the hacker has a data centre, `computers`, `cyber_warfare`, the price and more; the victim has
/// `networks` (not hacked, with [extra] technologies, and neither `cryptography` nor `firewalls` unless they are in [extra]: the figure of the window
/// is for a victim with no resistance and for one with `cryptography`), plenty of everything and a research at every university that is not at work (the longest one
/// it can start: a university that is idle in a saved state has nothing to slow, so the command `StartResearch` is the first command of
/// the measurement).
GameState _prepared(GameState s, _Plan plan, Set<String> extra) {
  final hackerResearch = s.researchOf(plan.hacker);
  final victimResearch = s.researchOf(plan.victim);
  final city = s.buildings.firstWhere((b) => b.ownerID == plan.hacker && b.type == BuildingType.cityCenter);
  var next = s.copyWith(
    // An alliance of the two is ended in the copy: an ally cannot be hacked.
    diplomacy: s.diplomacy.alliesOf(plan.hacker).contains(plan.victim)
        ? s.diplomacy.withRelation(plan.hacker, plan.victim, const Relation(DiplomaticStatus.peace, since: 0))
        : s.diplomacy,
    buildings: [
      ...s.buildings,
      Building.create(BuildingType.dataCentre, Position(x: city.position.x + 1, y: city.position.y), ownerID: plan.hacker),
    ],
    research: {
      ...s.research,
      plan.hacker: hackerResearch.copyWith(completed: {...hackerResearch.completed, 'computers', 'networks', 'cyber_warfare'}),
      plan.victim: victimResearch.copyWith(
        // A hack that the computer players of the game made is over in the copy: the window starts from a victim that is not hacked.
        hackedUntil: 0,
        completed: {...victimResearch.completed.difference(const {'cryptography', 'firewalls'}), 'networks', ...extra},
      ),
    },
  );
  var res = next.getPlayerResources(plan.hacker);
  for (final e in CyberRules.priceOf().entries) {
    res = res.add(e.key, 100 * e.value);
  }
  next = next.updatePlayerResources(plan.hacker, res);
  var rich = next.getPlayerResources(plan.victim);
  for (final t in ResourceType.values) {
    rich = rich.add(t, 50 * 1000 * 1000);
  }
  next = next.updatePlayerResources(plan.victim, rich);
  for (final u in next.buildings.where((b) => b.ownerID == plan.victim && b.type == BuildingType.university).toList()) {
    if (next.researchOf(plan.victim).busy(u.id)) continue;
    final options = ResearchRules.available(next, plan.victim)
      ..sort((a, b) {
        final byTime = ResearchRules.turnsFor(next, plan.victim, b, university: u).compareTo(ResearchRules.turnsFor(next, plan.victim, a, university: u));
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
    if (options.isEmpty) continue;
    final started = executeCommand(next, StartResearch(plan.victim, u.id, options.first.id));
    if (started.ok) next = started.state;
  }
  return next;
}

/// What [rounds] rounds do to the research of [victim] from [start]: the ticks of every university at work at the start (by id), the
/// technologies finished. With [hack] the command is given in round 0, and with [every] again whenever the cooldown allows (the hack
/// "all the time").
({Map<String, int> ticks, Set<String> finished, int hacks, Map<String, int> doneAt}) _run(GameState start, _Plan plan, int rounds,
    {required bool hack, bool every = false}) {
  var s = start;
  final victim = plan.victim;
  final ticks = {for (final e in start.researchOf(victim).active.entries) e.key: 0};
  final doneAt = <String, int>{};
  final known = start.researchOf(victim).completed;
  var hacks = 0;
  for (var r = 0; r < rounds; r++) {
    if (hack && (r == 0 || every)) {
      final result = executeCommand(s, Hack(plan.hacker, victim));
      if (result.ok) {
        s = result.state;
        hacks++;
      } else if (r == 0) {
        throw StateError('the hack of the window was refused: ${result.error}');
      }
    }
    final before = s.researchOf(victim).active;
    s = s.nextTurn();
    final after = s.researchOf(victim);
    for (final e in before.entries) {
      final now = after.active[e.key];
      if (now == null ? after.completed.contains(e.value.techId) : now.turnsLeft < e.value.turnsLeft) ticks[e.key] = ticks[e.key]! + 1;
      if (now == null && after.completed.contains(e.value.techId)) doneAt[e.key] = r + 1;
    }
  }
  return (ticks: ticks, finished: s.researchOf(victim).completed.difference(known), hacks: hacks, doneAt: doneAt);
}

final class _Tally {
  int games = 0, skipped = 0;
  // Universities that run through the window, and the ticks over them (unhacked, drag 300, drag 150).
  int universities = 0, free = 0, hacked = 0, crypto = 0;
  int finishedFree = 0, finishedHacked = 0, finishedCrypto = 0;
  int outsideWindow = 0;
  // Hacked all the time: per length n of a research, the rounds that the researches took (sum of the unhacked n, of the hacked rounds,
  // with cryptography, with firewalls too) and how many there were.
  final Map<int, List<int>> allTime = {};
  // The price of one hack as a share of the income of a round, per resource: sum and count.
  final Map<ResourceType, List<double>> priceShare = {for (final r in const [ResourceType.wood, ResourceType.stone, ResourceType.iron]) r: []};

  void print(int window) {
    String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)} %';
    final out = StringBuffer()
      ..writeln('| measure | value |')
      ..writeln('|---|---|')
      ..writeln('| windows measured | $games |')
      ..writeln('| universities whose research runs through the window | $universities |')
      ..writeln('| universities whose research ends inside it (not counted) | $outsideWindow |')
      ..writeln('| ticks in $window rounds, unhacked | $free |')
      ..writeln('| ticks hacked (drag 300) | $hacked = ${pct(hacked, free)} of the unhacked sum (criterion: 70 % within one tick per university) |')
      ..writeln('| ticks hacked with cryptography (drag 150) | $crypto = ${pct(crypto, free)} (criterion: 85 % within one tick per university) |')
      ..writeln('| technologies finished in the window (reported, not gated) | unhacked $finishedFree, hacked $finishedHacked, with cryptography $finishedCrypto |');
    for (final e in allTime.entries) {
      final v = e.value; // [researches, n x researches, rounds hacked, rounds with cryptography, rounds with both]
      String lost(int rounds) => '${(100 * (rounds - v[1]) / rounds).toStringAsFixed(1)} % (${(rounds / v[0]).toStringAsFixed(1)} rounds)';
      out.writeln('| hacked again at every cooldown, a research of ${e.key} rounds: share of the ticks lost (rounds it takes) | '
          'no resistance ${lost(v[2])}, cryptography ${lost(v[3])}, cryptography and firewalls ${lost(v[4])} (${v[0]} researches) |');
    }
    for (final e in priceShare.entries) {
      final v = e.value;
      if (v.isEmpty) continue;
      final sorted = [...v]..sort();
      final mean = v.fold(0.0, (a, b) => a + b) / v.length;
      out.writeln('| one hack, ${e.key.name}, as a share of the hacker\'s income of a round | mean ${(100 * mean).toStringAsFixed(1)} %, '
          'median ${(100 * sorted[sorted.length ~/ 2]).toStringAsFixed(1)} %, from ${(100 * sorted.first).toStringAsFixed(1)} % to ${(100 * sorted.last).toStringAsFixed(1)} % (${v.length} games) |');
    }
    stdout.write(out);
  }
}

/// Measures one saved state; returns the line of the game and adds to [tally] (and to [failures] when a university is off the criterion).
String _measure(GameState saved, _Plan plan, int window, List<int> longRuns, _Tally tally, List<String> failures, int seed) {
  tally.games++;
  final plain = _prepared(saved, plan, const {});
  final crypto = _prepared(saved, plan, const {'cryptography'});
  final wall = _prepared(saved, plan, const {'cryptography', 'firewalls'});

  final free = _run(plain, plan, window, hack: false);
  final slowed = _run(plain, plan, window, hack: true);
  final guarded = _run(crypto, plan, window, hack: true);
  final freeGuarded = _run(crypto, plan, window, hack: false);

  var universities = 0, ticksFree = 0, ticksSlowed = 0, ticksGuarded = 0;
  for (final u in free.ticks.keys) {
    // Only a research that runs through the whole window counts: the ticks of one that finishes stop, hacked or not.
    // The victim as it is and with cryptography start different researches (the technologies it has decide what it can start), so a
    // university counts only when its research runs through the window in both.
    final left = plain.researchOf(plan.victim).active[u]!.turnsLeft;
    if (left <= window || free.ticks[u] != window || freeGuarded.ticks[u] != window || !slowed.ticks.containsKey(u) || !guarded.ticks.containsKey(u)) {
      tally.outsideWindow++;
      continue;
    }
    universities++;
    ticksFree += free.ticks[u]!;
    ticksSlowed += slowed.ticks[u]!;
    ticksGuarded += guarded.ticks[u]!;
    if ((slowed.ticks[u]! - 0.7 * free.ticks[u]!).abs() > 1) {
      failures.add('seed $seed, university $u: ${slowed.ticks[u]} ticks hacked of ${free.ticks[u]} (70 %, drag 300) from round ${saved.turn}');
    }
    if ((guarded.ticks[u]! - 0.85 * freeGuarded.ticks[u]!).abs() > 1) {
      failures.add('seed $seed, university $u: ${guarded.ticks[u]} ticks hacked with cryptography of ${freeGuarded.ticks[u]} (85 %, drag 150) from round ${saved.turn}');
    }
  }
  tally.universities += universities;
  tally.free += ticksFree;
  tally.hacked += ticksSlowed;
  tally.crypto += ticksGuarded;
  tally.finishedFree += free.finished.length;
  tally.finishedHacked += slowed.finished.length;
  tally.finishedCrypto += guarded.finished.length;

  // Hacked all the time: every university of the victim researches a technology of exactly n rounds (n = 14, 16, 18: the time of one
  // of era VI), the victim is hacked in round 0 and again at every cooldown, and the rounds until each is done are counted.
  for (final n in longRuns) {
    GameState exactly(GameState s) {
      final r = s.researchOf(plan.victim);
      return s.copyWith(research: {
        ...s.research,
        plan.victim: r.copyWith(active: {for (final e in r.active.entries) e.key: ActiveResearch(e.value.techId, n)}),
      });
    }

    final totals = tally.allTime.putIfAbsent(n, () => [0, 0, 0, 0, 0]);
    final variants = [exactly(plain), exactly(crypto), exactly(wall)];
    final runs = [for (final v in variants) _run(v, plan, 4 * n, hack: true, every: true)];
    final count = runs.first.doneAt.length;
    if (count == 0 || runs.any((r) => r.doneAt.length != count)) continue;
    totals[0] += count;
    totals[1] += count * n;
    for (var i = 0; i < runs.length; i++) {
      totals[2 + i] += runs[i].doneAt.values.fold(0, (a, b) => a + b);
    }
  }

  // The price against the income of the hacker in the saved state.
  final production = StatsService.of(saved, plan.hacker).production;
  for (final e in CyberRules.priceOf().entries) {
    final income = production[e.key] ?? 0;
    if (income > 0 && tally.priceShare.containsKey(e.key)) tally.priceShare[e.key]!.add(e.value / income);
  }

  String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).round()} %';
  return 'seed $seed: round ${saved.turn}, victim ${plan.victim} ($universities universities through the window), hacker ${plan.hacker}: '
      'ticks $ticksFree free, $ticksSlowed hacked (${pct(ticksSlowed, ticksFree)}), $ticksGuarded with cryptography (${pct(ticksGuarded, ticksFree)}); '
      'technologies finished ${free.finished.length} / ${slowed.finished.length} / ${guarded.finished.length}';
}
