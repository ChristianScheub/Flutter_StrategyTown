import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:riverpod/riverpod.dart';

import 'early_call.dart';
import 'player_spec.dart';
import 'start_era.dart';

/// Lets AI players play many games against each other and prints what came out:
/// who won and when, how far the research got, what aircraft, ships and landings
/// were used, how long a round takes, and whether an agent ever failed.
///
///   dart run tool/tournament.dart [--games 6] [--seed 1] [--players 3] [--turns 250]
///       [--distance near|medium|far] [--levels hard,hardRules@turtle,hardRules~1.0+head,hardRules^none,...] [--handicap "1:res=2,vision=6,settlers=1;2:..."]
///       [--covert-opening] (one special forces unit per seat, after normal setup, for stage 5 only)
///       [--alltech] [--quiet] [--census 50]   (every N rounds a list of what each player has)
///       [--start-era N] [--tech id,id]  (every player starts with `EraPresets.techsFor(N)` and/or those technologies with what
///                        they require, and research goes on: see start_era.dart; `--alltech` gives the whole tree instead)
///       [--fog]   (fog of war: every player knows only what it sees and has seen)
///       [--classic]  (the classic world instead of the realistic one: see WorldStyle)
///       [--ranks 100,150,300]  (at these rounds: the share of Veteran and Elite among the units of each slot)
///       [--swap]  (every second game the levels are given in reverse order, so each level plays both seats)
///       [--shard i/n]  (plays only the games g with g % n == i: one part of a run spread over several machines)
///       [--jsonl file]  (appends one line per game: seed, level of each slot, winners, rounds, fog, standing,
///                        share of water around the starts, play styles at the end, agent errors, seconds)
///       [--events off|rare|normal|frequent]  (random events; off by default)
///       [--tag text]  (copied into the line of --jsonl, to tell the games of a measurement apart)
///       [--call]      (notes when a side is so far ahead that the game is decided, see [EarlyCall])
///       [--call-stop] (the same, and ends the game there with that side as the winner)
///
/// `--levels` names the player of each slot (the last is repeated; see
/// [parsePlayerSpec]). `--handicap`
/// gives slots extra: `res` times the start resources, `vision` more tiles of
/// sight, `settlers` extra start settlers. `--alltech` hands every AI that has a
/// library the whole tree (to look at air, sea and landings early).
/// Civilians, soldiers, aircraft, navy, buildings and cities of one player.
String census(GameState s, String id, {bool detail = false}) {
  final units = s.units.where((u) => u.ownerID == id).toList();
  const civilTypes = {UnitType.settler, UnitType.farmer, UnitType.lumberjack, UnitType.miner, UnitType.architect};
  final civ = units.where((u) => civilTypes.contains(u.type)).toList();
  final air = units.where((u) => u.isAir).toList();
  final navy = units.where((u) => u.isNaval).toList();
  final soldiers = units.where((u) => !civilTypes.contains(u.type) && !u.isAir && !u.isNaval).toList();
  final buildings = s.buildings.where((b) => b.ownerID == id).toList();
  final cities = buildings.where((b) => b.type == BuildingType.cityCenter).length;
  String types<T>(Iterable<T> items, String Function(T) name) {
    final m = <String, int>{};
    for (final i in items) {
      m[name(i)] = (m[name(i)] ?? 0) + 1;
    }
    final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return e.map((x) => '${x.key} ${x.value}').join(', ');
  }

  final head = 'civ ${civ.length} soldiers ${soldiers.length} air ${air.length} navy ${navy.length} '
      'buildings ${buildings.length - cities} cities $cities';
  if (!detail) return head;
  return '$head\n        civ: ${types(civ, (u) => u.type.name)}\n        soldiers: ${types(soldiers, (u) => u.type.name)}'
      '\n        air: ${types(air, (u) => u.type.name)}\n        navy: ${types(navy, (u) => u.type.name)}'
      '\n        buildings: ${types(buildings.where((b) => b.type != BuildingType.cityCenter), (b) => b.type.name)}'
      '\n        levels: ${_levels(buildings)}';
}

/// Average and highest level of what produces, and of towers and walls.
String _levels(List<Building> buildings) {
  String of(BuildingType t) {
    final l = buildings.where((b) => b.type == t).map((b) => b.level).toList();
    if (l.isEmpty) return '${t.name} -';
    return '${t.name} avg ${(l.reduce((a, b) => a + b) / l.length).toStringAsFixed(1)} max ${l.reduce((a, b) => a > b ? a : b)}';
  }

  return [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine, BuildingType.defensiveTower, BuildingType.wall]
      .map(of)
      .join(', ');
}

/// What it took to raise a tower to [level] (build and upgrade costs, no discount), by level.
final Map<int, int> _towerCostByLevel = {};
int _towerCost(int level) => _towerCostByLevel.putIfAbsent(level, () {
      var b = Building.create(BuildingType.defensiveTower, Position(x: 0, y: 0), ownerID: 'x');
      var sum = baseBuildingCosts[BuildingType.defensiveTower]!.values.fold(0, (a, c) => a + c);
      while (b.level < level) {
        sum += b.getUpgradeCost().values.fold(0, (a, c) => a + c);
        b = b.upgrade();
      }
      return sum;
    });

/// Towers of one seat at the end: count, mean and highest level, and what they cost in all.
String towerLine(GameState s, String id) {
  final levels = [for (final b in s.buildings) if (b.ownerID == id && b.type == BuildingType.defensiveTower) b.level];
  if (levels.isEmpty) return 'none';
  final spent = levels.fold(0, (a, l) => a + _towerCost(l));
  return '${levels.length} towers, mean L${(levels.reduce((a, b) => a + b) / levels.length).toStringAsFixed(1)} '
      'max L${levels.reduce((a, b) => a > b ? a : b)}, spent $spent';
}

void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final games = int.parse(opt('games', '6'));
  final seed0 = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '3'));
  final turns = int.parse(opt('turns', '250'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'medium'));
  // `--gap N`: the least distance between two city centres (0: only the land rule).
  final cityGap = int.parse(opt('gap', '0'));
  final levelsGiven = opt('levels', 'easy').split(',');
  final swap = args.contains('--swap');
  final shardSpec = opt('shard', '0/1').split('/');
  final shard = int.parse(shardSpec.first), shards = int.parse(shardSpec.last);
  final jsonl = opt('jsonl', '');
  final fog = args.contains('--fog');
  final allTech = args.contains('--alltech');
  // Fail before the first game, not in the middle of a long run.
  final SeededResearch? seeded;
  try {
    seeded = SeededResearch.fromArgs(args);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }
  final tag = opt('tag', '');
  final events = EventFrequency.values.firstWhere((e) => e.name == opt('events', 'off'));
  final callStop = args.contains('--call-stop');
  final callOn = callStop || args.contains('--call');
  // Fail before the first game, not in the middle of a long run.
  levelsGiven.forEach(parsePlayerSpec);
  final quiet = args.contains('--quiet');
  final censusEvery = int.parse(opt('census', '0'));
  // Parts of the improved logic to switch off (see AiExperiment).
  final rankRounds = {
    for (final r in opt('ranks', '').split(',')) if (r.isNotEmpty) int.parse(r),
  };
  // round -> slot -> the ranks of the army of that slot, summed over the games
  final rankSums = <int, List<RankCounts>>{};
  final off = opt('off', '');
  if (off.isNotEmpty) AiExperiment.off.addAll(off.split(','));
  AiExperiment.maxExtraRecruits = int.parse(opt('levy', '${AiExperiment.maxExtraRecruits}'));

  // slot (0-based) -> handicap
  final handicaps = <int, AiHandicap>{};
  final spec = opt('handicap', '');
  if (spec.isNotEmpty) {
    for (final part in spec.split(';')) {
      final slot = int.parse(part.split(':').first) - 1;
      var res = 1.0, vision = 0, settlers = 0;
      for (final kv in part.split(':').last.split(',')) {
        final k = kv.split('=').first, v = kv.split('=').last;
        if (k == 'res') res = double.parse(v);
        if (k == 'vision') vision = int.parse(v);
        if (k == 'settlers') settlers = int.parse(v);
      }
      handicaps[slot] = AiHandicap(resourceFactor: res, visionBonus: vision, extraSettlers: settlers);
    }
  }

  TurnOrchestrator.verbose = false;
  RuleBasedAgent.measure = true;
  PathFinder.measure = true;
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;

  final wins = List.filled(players, 0);
  final techSum = List.filled(players, 0);
  final eraSum = List.filled(players, 0);
  var techDeals = 0;
  final techAt = <int, List<int>>{}; // turn -> techs of slot 1 over the games
  var endTurns = 0, finished = 0, draws = 0;
  var maxPlanes = 0, maxShips = 0, maxParas = 0, landings = 0, boardings = 0;
  var gamesWithAir = 0, gamesWithSea = 0;
  final roundMs = <double>[];
  final doctrineUse = <String, int>{};
  // What changed hands or fell, summed over the games (see [_BuildingChanges]).
  final totals = _BuildingChanges();
  final decisionRounds = <int>[];
  final startErrors = TurnOrchestrator.agentErrors;

  print('Tournament: $games games, $players players, up to $turns turns, distance ${distance.name}, '
      'levels $levelsGiven${swap ? ' (swapped every second game)' : ''}${shards > 1 ? ', shard $shard/$shards' : ''}${handicaps.isEmpty ? '' : ', handicaps $spec'}${allTech ? ', all technologies' : ''}${seeded == null ? '' : ', ${seeded.description}'}');

  for (var g = 0; g < games; g++) {
    if (g % shards != shard) continue;
    final seed = seed0 + g;
    final levels = swap && g.isOdd ? levelsGiven.reversed.toList() : levelsGiven;
    GameRng.seed(seed);
    GameEventLog.entries.clear();
    final c = ProviderContainer();
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: distance, cityGap: cityGap, worldStyle: args.contains('--classic') ? WorldStyle.classic : WorldStyle.realistic);
    final notifier = c.read(gameStateProvider.notifier);
    final ctl = c.read(gameControllerProvider);
    final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
    for (var i = 0; i < ids.length; i++) {
      final name = levels[i < levels.length ? i : levels.length - 1];
      final base = parsePlayerSpec(name);
      final h = handicaps[i] ?? AiHandicap.none;
      // A handicap on the command line replaces the one of the level.
      final profile = h.isNone ? base : base.copyWith(handicap: h);
      notifier.setAiPlayerProfile(ids[i], profile);
      // `--each-round 1,3`: these seats work out the war target anew every round (AiExperiment.eachRound).
      if (opt('each-round', '').split(',').contains('${i + 1}')) AiExperiment.eachRound.add(ids[i]);
      // `--step-back 1,3`: these seats may step back by land (AiExperiment.stepBack).
      if (opt('step-back', '').split(',').contains('${i + 1}')) AiExperiment.stepBack.add(ids[i]);
      // `--each-unit 1,3`: these seats decide for every unit on its own (AiExperiment.eachUnit).
      if (opt('each-unit', '').split(',').contains('${i + 1}')) AiExperiment.eachUnit.add(ids[i]);
      // `--old-war 2`: this seat plays without the parts of AiExperiment.oldWar.
      if (opt('old-war', '').split(',').contains('${i + 1}')) AiExperiment.oldWar.add(ids[i]);
      if (!profile.handicap.isNone) {
        notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], profile.handicap));
      }
    }
    if (fog) notifier.setFogOfWar(true);
    notifier.setEventFrequency(events);
    if (args.contains('--covert-opening')) {
      final start = c.read(gameStateProvider);
      notifier.updateState(start.copyWith(units: [
        ...start.units,
        for (final id in ids)
          UnitFactory.createUnit(UnitType.specialForces,
              start.units.firstWhere((u) => u.ownerID == id && u.type == UnitType.settler).position,
              ownerID: id),
      ]));
    }
    final water = waterShare(c.read(gameStateProvider));
    final errorsBefore = TurnOrchestrator.agentErrors;
    final gameClock = Stopwatch()..start();

    var planes = 0, ships = 0, paras = 0;
    final watch = Stopwatch();
    var turn = 0;
    var lastRelations = <String, String>{};
    final seenTransfers = <TechTransfer>{};
    final changes = _BuildingChanges();
    final call = EarlyCall();
    List<int>? called;
    var calledRound = 0;
    for (; turn < turns; turn++) {
      var s = c.read(gameStateProvider);
      if (s.isGameOver) break;
      final before = s;
      if (seeded != null) {
        // Every round again: a player without a library forgets its technologies at the end of the round.
        notifier.updateState(seeded.seed(s));
        s = c.read(gameStateProvider);
      }
      if (allTech) {
        final all = TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet();
        notifier.updateState(s.copyWith(research: {
          ...s.research,
          for (final id in ids)
            if (s.buildings.any((b) => b.ownerID == id && b.type == BuildingType.library))
              id: PlayerResearch(completed: all, active: s.researchOf(id).active),
        }));
      }
      watch
        ..reset()
        ..start();
      ctl.endTurn();
      watch.stop();
      roundMs.add(watch.elapsedMicroseconds / 1000);
      s = c.read(gameStateProvider);
      changes.add(before, s);
      if (callOn && called == null && s.turn % 5 == 0) {
        called = call.look(
          s.turn,
          [for (final id in ids) s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length],
          [
            for (final id in ids)
              s.units
                  .where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander)
                  .fold(0.0, (a, u) => a + AiView.strengthOf(u))
          ],
          [
            for (final id in ids)
              s.isEliminated(id)
                  ? const <int>[]
                  : [
                      ids.indexOf(id),
                      for (final ally in s.diplomacy.alliesOf(id))
                        if (ids.contains(ally) && !s.isEliminated(ally)) ids.indexOf(ally),
                    ]
          ],
        );
        if (called != null) calledRound = s.turn;
      }
      // Technologies that changed hands in deals.
      for (final t in s.diplomacy.techTransfers) {
        if (seenTransfers.add(t)) {
          techDeals++;
          if (censusEvery > 0) {
            print('    r${t.round} technology ${t.techId}: ${t.from.replaceFirst('ai_player_', '#')} -> ${t.to.replaceFirst('ai_player_', '#')}');
          }
        }
      }
      // With a census: every change of war and peace, and the offers of peace.
      if (censusEvery > 0) {
        String cities(String id) =>
            '${id.replaceFirst('ai_player_', '#')}:${s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length}c/'
            '${s.units.where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander).fold(0.0, (a, u) => a + AiView.strengthOf(u)).toStringAsFixed(0)}s';
        for (final p in s.diplomacy.proposals) {
          if (p.kind == ProposalKind.peace && p.turn == s.turn - 1) {
            print('    r${s.turn} peace offer ${p.from.replaceFirst('ai_player_', '#')} -> ${p.to.replaceFirst('ai_player_', '#')} (${ids.map(cities).join(' ')})');
          }
        }
        final now = {for (final e in s.diplomacy.relations.entries) e.key: e.value.status.name};
        for (final e in now.entries) {
          if (lastRelations[e.key] != null && lastRelations[e.key] != e.value) {
            print('    r${s.turn} ${e.key.replaceAll('ai_player_', '#')} ${lastRelations[e.key]} -> ${e.value} (${ids.map(cities).join(' ')})');
          }
        }
        lastRelations = now;
      }
      if (censusEvery > 0 && (turn + 1) % censusEvery == 0) {
        final phases = notifier.aiPhases;
        final doctrines = notifier.aiDoctrines;
        print('  --- seed $seed, turn ${s.turn}');
        final d = s.diplomacy;
        final rel = d.relations.entries.where((e) => e.value.status != DiplomaticStatus.peace).map((e) => '${e.key.replaceAll('ai_player_', '#')}=${e.value.status.name}(since ${e.value.since})').join(' ');
        print('    diplomacy: ${rel.isEmpty ? 'all at peace' : rel}${d.traitors.isEmpty ? '' : ', traitors ${d.traitors.map((t) => t.replaceFirst('ai_player_', '#')).join(',')}'}');
        for (final id in ids) {
          print('    ${id.replaceFirst('ai_player_', '#')} [${phases[id] ?? '-'}${doctrines[id] == null ? '' : '/${doctrines[id]}'}] techs ${s.researchOf(id).completed.length}: ${census(s, id, detail: true)}');
          final plan = notifier.ruleAgents[id]?.lastPlan;
          if (plan != null) {
            final v = AiView(s, id);
            final th = v.threatsNear(radius: 7);
            final ts = th.fold(0.0, (a, u) => a + AiView.strengthOf(u));
            final t = plan.targetOwner;
            print('      plan: threats ${th.length} (${ts.toStringAsFixed(0)}) army ${v.armyStrength.toStringAsFixed(0)} '
                'target ${t?.replaceFirst('ai_player_', '#')} defence ${t == null ? '-' : v.defenceOf(t).toStringAsFixed(0)} '
                'ready ${plan.attackReady} campaign ${plan.campaignTarget} armyTarget ${plan.armyTarget} doorstep ${plan.doorstep}');
            final towers = [for (final b in s.buildings) if (b.ownerID == id && b.type == BuildingType.defensiveTower) b.level]..sort();
            final walls = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.wall).length;
            final enemyTowers = [for (final b in s.buildings) if (b.ownerID != id && b.type == BuildingType.defensiveTower) b.position];
            final forward = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower &&
                enemyTowers.any((p) => p.manhattanDistance(b.position) <= 7)).length;
            print('      forward towers $forward, architects ${s.units.where((u) => u.ownerID == id && u.type == UnitType.architect).length}');
            print('      towers ${towers.length} levels ${towers.isEmpty ? '-' : '${towers.first}..${towers[towers.length ~/ 2]}..${towers.last}'} walls $walls '
                'food ${s.getPlayerResources(id).getAmount(ResourceType.food)}');
          }
        }
      }
      if ((turn + 1) % 10 == 0 && !quiet) {
        final line = [
          for (final id in ids)
            '${id.replaceFirst('ai_player_', '#')}:${s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length}c/'
                '${s.units.where((u) => u.ownerID == id && u.isCombatUnit).length}a/'
                '${s.researchOf(id).completed.length}t',
        ].join(' ');
        print('    seed $seed turn ${s.turn}: $line  (cities/army/techs, ${watch.elapsedMilliseconds} ms)');
      }
      if (turn % 10 == 0) {
        for (final e in notifier.aiDoctrines.entries) {
          final key = '${e.key.replaceFirst('ai_player_', '#')}:${e.value}';
          doctrineUse[key] = (doctrineUse[key] ?? 0) + 1;
        }
      }
      if (turn % 5 == 0) {
        final p = s.units.where((u) => u.isAir && u.isCombatUnit).length;
        final sh = s.units.where((u) => u.isNaval && u.isCombatUnit).length;
        final pa = s.units.where((u) => u.type == UnitType.paratrooper).length;
        if (p > planes) planes = p;
        if (sh > ships) ships = sh;
        if (pa > paras) paras = pa;
      }
      if (callStop && called != null) break;
      if (rankRounds.contains(s.turn)) {
        final sums = rankSums.putIfAbsent(s.turn, () => List.filled(players, const RankCounts()));
        for (var i = 0; i < ids.length; i++) {
          final r = VeteranRules.armyRanks(s, ids[i]).total;
          sums[i] = RankCounts(sums[i].recruits + r.recruits, sums[i].veterans + r.veterans, sums[i].elites + r.elites);
        }
      }
      if ([100, 200, 300, 400, 500].contains(s.turn)) {
        techAt.putIfAbsent(s.turn, () => []).add(s.researchOf(ids.first).completed.length);
      }
    }
    final end = c.read(gameStateProvider);
    // An alliance can win together: every member counts as a winner.
    final winners = end.isGameOver
        ? end.winnerIds
        : callStop && called != null
            ? [for (final i in called) ids[i]]
            : <String>[];
    final winner = winners.isEmpty ? null : winners.join('+');
    totals.addAll(changes);
    if (jsonl.isNotEmpty) {
      final slotLevels = [for (var i = 0; i < ids.length; i++) levels[i < levels.length ? i : levels.length - 1]];
      final line = jsonEncode({
        'seed': seed,
        'levels': slotLevels,
        'winners': [for (final w in winners) if (ids.contains(w)) ids.indexOf(w)],
        'rounds': end.turn,
        if (called != null) 'called': {'seats': called, 'round': calledRound, 'stopped': callStop && !end.isGameOver},
        'fog': fog,
        'events': events.name,
        'distance': distance.name,
        if (tag.isNotEmpty) 'tag': tag,
        if (seeded != null) 'seeded': seeded.description,
        'water': double.parse(water.toStringAsFixed(3)),
        'styles': [for (final id in ids) notifier.aiDoctrines[id]],
        'errors': TurnOrchestrator.agentErrors - errorsBefore,
        if (args.contains('--covert-opening')) ...{
          'opening': 'specialForces',
          'firstStrikes': GameEventLog.entries.where((e) => e.contains('[stealth strike]')).toList(),
        },
        'seconds': gameClock.elapsed.inSeconds,
        'standing': [for (final id in ids) double.parse(standing(end, id, ids).toStringAsFixed(3))],
      });
      File(jsonl).writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
    }
    if (winner != null) {
      decisionRounds.add(end.turn);
      for (final w in winners) {
        if (ids.contains(w)) wins[ids.indexOf(w)]++;
      }
      finished++;
      endTurns += end.turn;
    } else {
      draws++;
    }
    for (var i = 0; i < ids.length; i++) {
      techSum[i] += end.researchOf(ids[i]).completed.length;
      eraSum[i] += EraRules.eraOf(end, ids[i]);
    }
    // Who stands better at the end (to tell undecided games apart): cities
    // and land/sea army per slot.
    print('end state: ${[
      for (var i = 0; i < ids.length; i++)
        '#${i + 1}=${end.buildings.where((b) => b.ownerID == ids[i] && b.type == BuildingType.cityCenter).length}c/'
            '${end.units.where((u) => u.ownerID == ids[i] && u.isCombatUnit && !u.isAir).length}a'
    ].join(' ')}');
    // Mastery levels, the highest tower and the biggest store at the end of each seat.
    print('mastery: ${[
      for (var i = 0; i < ids.length; i++)
        '#${i + 1}=${[
          for (final e in end.researchOf(ids[i]).mastery.entries) '${e.key.name.substring(0, 3)}${e.value}'
        ].join('/')}${end.researchOf(ids[i]).giftsPending > 0 ? '+${end.researchOf(ids[i]).giftsPending}gift' : ''}'
    ].join(' ')} | towers max L${end.buildings.where((b) => b.type == BuildingType.defensiveTower).fold(0, (m, b) => b.level > m ? b.level : m)} '
        '| biggest store ${[
      for (final id in ids) for (final t in ResourceType.values) end.getPlayerResources(id).getAmount(t)
    ].reduce((a, b) => a > b ? a : b)}');
    print('towers: ${[for (var i = 0; i < ids.length; i++) '#${i + 1}=${towerLine(end, ids[i])}'].join(' | ')}');
    print('changes: ${changes.summary}');
    int count(String word) => GameEventLog.entries.where((e) => e.toLowerCase().contains(word)).length;
    final dis = count('disembark');
    final emb = count('embark') - dis;
    landings += dis;
    boardings += emb;
    if (planes > maxPlanes) maxPlanes = planes;
    if (ships > maxShips) maxShips = ships;
    if (paras > maxParas) maxParas = paras;
    if (planes > 0) gamesWithAir++;
    if (ships > 0) gamesWithSea++;
    if (!quiet) {
      final techs = ids.map((id) => end.researchOf(id).completed.length).join('/');
      if (censusEvery > 0) {
        print('  --- final, seed $seed');
        for (final id in ids) {
          print('    ${id.replaceFirst('ai_player_', '#')}: ${census(end, id, detail: true)}');
        }
      }
      print('  seed $seed: ${winner ?? 'no winner'} after ${end.turn} turns, techs $techs, '
          'planes $planes ships $ships paratroopers $paras, embark $emb landings $dis');
    }
    c.dispose();
  }

  roundMs.sort();
  double pct(double q) => roundMs.isEmpty ? 0 : roundMs[((roundMs.length - 1) * q).round()];
  print('--- result');
  print('wins by slot: ${[for (var i = 0; i < players; i++) '#${i + 1}=${wins[i]}'].join(' ')}  (no winner in $draws)');
  if (finished > 0) print('average game length (finished games): ${(endTurns / finished).round()} turns');
  if (decisionRounds.isNotEmpty) {
    decisionRounds.sort();
    print('rounds to the decision: median ${decisionRounds[decisionRounds.length ~/ 2]}, ${decisionRounds.join(',')}');
  }
  print('captures and demolitions in all games: ${totals.summary}');
  print('average techs at the end per slot: ${[for (var i = 0; i < players; i++) (techSum[i] / games).toStringAsFixed(1)].join(' ')}');
  print('average era at the end per slot: ${[for (var i = 0; i < players; i++) (eraSum[i] / games).toStringAsFixed(1)].join(' ')}'
      '${techDeals > 0 ? ', technologies traded in deals: $techDeals' : ''}');
  if (techAt.isNotEmpty) {
    print('techs of slot 1 at: ${techAt.entries.map((e) => 'turn ${e.key}: ${(e.value.reduce((a, b) => a + b) / e.value.length).toStringAsFixed(1)} (${e.value.length} games)').join(', ')}');
  }
  print('air in $gamesWithAir games (max $maxPlanes), sea in $gamesWithSea (max $maxShips), '
      'paratroopers max $maxParas, boardings $boardings, landings $landings');
  print('round time ms: median ${pct(0.5).toStringAsFixed(0)}, p90 ${pct(0.9).toStringAsFixed(0)}, max ${pct(1).toStringAsFixed(0)}');
  final total = RuleBasedAgent.timings.values.fold(0, (a, b) => a + b);
  print('AI time by part: ${(RuleBasedAgent.timings.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${(100 * e.value / (total == 0 ? 1 : total)).round()}%').join(', ')}  (all AI turns: ${(total / 1000000).toStringAsFixed(1)} s of ${(roundMs.fold(0.0, (a, b) => a + b) / 1000).toStringAsFixed(1)} s in all rounds)');
  print('path searches: ${PathFinder.pathCalls} calls, ${(PathFinder.pathMicros / 1000000).toStringAsFixed(1)} s; reach searches: ${PathFinder.reachCalls} calls, ${(PathFinder.reachMicros / 1000000).toStringAsFixed(1)} s');
  if (doctrineUse.isNotEmpty) {
    final list = doctrineUse.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    print('doctrines used (samples every 10 rounds): ${list.map((e) => '${e.key} ${e.value}').join(', ')}');
  }
  for (final r in rankSums.keys.toList()..sort()) {
    final sums = rankSums[r]!;
    String pc(double x) => '${(100 * x).toStringAsFixed(1)}%';
    final all = sums.fold(const RankCounts(), (a, b) => RankCounts(a.recruits + b.recruits, a.veterans + b.veterans, a.elites + b.elites));
    print('ranks at round $r: units ${all.total}, Veteran ${pc(all.share(UnitRank.veteran))}, Elite ${pc(all.share(UnitRank.elite))}; by slot '
        '${[for (var i = 0; i < players; i++) '#${i + 1} ${sums[i].total} units V ${pc(sums[i].share(UnitRank.veteran))} E ${pc(sums[i].share(UnitRank.elite))}'].join(' | ')}');
  }
  print('agent errors: ${TurnOrchestrator.agentErrors - startErrors}');
  exit(0);
}


/// What changed hands or fell between two states, counted over a game: cities,
/// towers (tower, fortress, flak tower) taken by a player, towers gone (demolished
/// by units or shot down by towers), and other buildings taken.
class _BuildingChanges {
  var cityCaptures = 0, towerCaptures = 0, towersGone = 0, otherCaptures = 0, towerBreaches = 0;

  void add(GameState before, GameState after) {
    final now = {for (final b in after.buildings) b.id: b};
    for (final b in before.buildings) {
      final a = now[b.id];
      final tower = CombatRules.fallsByDamageType(b.type);
      if (a == null) {
        if (tower) towersGone++;
      } else if (a.ownerID != b.ownerID) {
        if (b.type == BuildingType.cityCenter) {
          cityCaptures++;
        } else if (tower) {
          towerCaptures++;
        } else {
          otherCaptures++;
        }
      } else if (tower && !CombatRules.inBreach(b) && CombatRules.inBreach(a)) {
        towerBreaches++;
      }
    }
  }

  void addAll(_BuildingChanges o) {
    cityCaptures += o.cityCaptures;
    towerCaptures += o.towerCaptures;
    towersGone += o.towersGone;
    otherCaptures += o.otherCaptures;
    towerBreaches += o.towerBreaches;
  }

  String get summary => 'cities taken $cityCaptures, towers taken $towerCaptures, towers gone $towersGone, '
      'towers breached $towerBreaches, other buildings taken $otherCaptures';
}
