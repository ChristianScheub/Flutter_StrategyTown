import 'dart:convert';
import 'dart:io';

import 'package:riverpod/riverpod.dart';
import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';

import 'start_era.dart';

/// What the AIs ended up with: techs and unit types.
///
///   dart run tool/ai_units.dart [turns] [seed] [players] [level]
///
/// And, new in the arsenal concept (stage 0, PR 0.3d, section 6.5): **the unit mix** of Very easy and Easy, a tool run
/// (not a frozen record: stage 1 changes how these levels play on purpose):
///
///   dart run tool/ai_units.dart --mix [--games 20] [--turns 150] [--levels veryEasy,easy] [--players 2]
///       [--out file.json] [--compare docs/concept/arsenal/analysis/ai-unit-mix-base.json]
///
/// And, new in stage 1 (PR 1.4): **what each level trains against a given enemy army**, the counter picker made visible:
///
///   dart run tool/ai_units.dart --versus cavalry|armour|air|infantry [--rounds 3] [--levels veryEasy,easy,medium,hardRules,mediumEnhanced]
///
/// builds a fixed state (two barracks and the research of the land units, a small own army, rich stores, six enemy units of the named
/// kind in sight) and lets `TrainingModule` train for `--rounds` rounds; it prints the units trained per level. Against cavalry Medium
/// and up train pikemen, against armour anti-armour units, against aircraft the mobile flak; Very easy and Easy train what they always
/// train (`ArsenalSkill.none`: the list strongest first).
///
/// `--mix` plays `--games` seeded AI-only games per level (seeds 1 to `--games`, all players at that level), counts
/// the `TrainUnit` commands of the AI by the type they train and prints the share of each of the 19 combat roles among
/// all trained units, as a table and as JSON (`--out` writes the JSON). `--compare` prints the stored mix beside this
/// one and exits 1 **only if** the share of a role that one of the 31 legacy types has is more than 10 points away
/// from the stored one, or if a player trained a ship or an aircraft of a type outside the 31 legacy types. Roles that
/// only new types have are printed and not gated. The comparison is always with the stage 0 file, never with the
/// previous stage, so the drift of many stages cannot hide.

/// The 31 unit types of the game before the arsenal concept (new types are appended to [UnitType]).
final legacyTypes = UnitType.values.take(31).toSet();

/// The roles that a legacy type has: only their shares are gated.
final legacyRoles = {for (final t in legacyTypes) UnitSpecs.of(t).role};

/// How far a gated share may move, in points (proposal of the concept).
const double band = 10.0;

void main(List<String> args) {
  CentralAi.install();
  if (args.contains('--mix')) {
    exit(mix(args));
  }
  if (args.contains('--versus')) {
    exit(versusCommand(args));
  }
  units(args);
}

String _opt(List<String> args, String name, String fallback) {
  final i = args.indexOf('--$name');
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
}

// ---------------------------------------------------------------- the unit mix

/// One level: how many units of each type the AI trained over [games] games.
Map<String, dynamic> _trainedBy(AiDifficulty level, {required int games, required int turns, required int players}) {
  final trained = <String, int>{};
  final intrusionSeeds = <int>{};
  var covertMoves = 0;
  for (var seed = 1; seed <= games; seed++) {
    GameRng.seed(seed);
    final c = ProviderContainer();
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
    if (!c.read(gameControllerProvider).setAiDifficulty(level.name)) {
      c.read(gameStateProvider.notifier).setAiProfile(level.profile);
    }
    final ctl = c.read(gameControllerProvider);
    final rec = GameRecorder.start(c.read(gameStateProvider));
    rec.lines.clear(); // the start line holds the whole state: not needed
    for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
      ctl.endTurn();
      if (c.read(gameStateProvider).diplomacy.incidents.any((i) => i.kind == IncidentKind.covertIntrusion)) {
        intrusionSeeds.add(seed);
      }
      for (final line in rec.lines) {
        if (!line.startsWith('{"e":"cmd"')) continue;
        final cmd = (jsonDecode(line) as Map<String, dynamic>)['c'] as Map<String, dynamic>;
        if (cmd['covert'] == true) covertMoves++;
        if (cmd['type'] == 'trainUnit') {
          final type = cmd['unitType'] as String;
          trained[type] = (trained[type] ?? 0) + 1;
        }
      }
      rec.lines.clear();
    }
    rec.stop();
    c.dispose();
  }
  return {..._mixOf(trained), 'covertMoves': covertMoves, 'intrusionSeeds': intrusionSeeds.toList()};
}

UnitType _typeNamed(String name) => UnitType.values.firstWhere((t) => t.name == name);

/// The mix of one level as JSON: counts by type, shares by role (percent, all 19 roles).
Map<String, dynamic> _mixOf(Map<String, int> trained) {
  final total = trained.values.fold<int>(0, (a, b) => a + b);
  final byRole = <String, int>{for (final r in CombatRole.values) r.name: 0};
  for (final e in trained.entries) {
    final role = UnitSpecs.of(_typeNamed(e.key)).role.name;
    byRole[role] = byRole[role]! + e.value;
  }
  // A ship or an aircraft of a type outside the 31 legacy types.
  final outside = [
    for (final e in trained.entries)
      if (!legacyTypes.contains(_typeNamed(e.key)) && UnitSpecs.of(_typeNamed(e.key)).domain != UnitDomain.land) e.key,
  ]..sort();
  return {
    'total': total,
    'trained': {for (final k in (trained.keys.toList()..sort())) k: trained[k]},
    'roleShare': {for (final r in CombatRole.values) r.name: total == 0 ? 0.0 : double.parse((100 * byRole[r.name]! / total).toStringAsFixed(3))},
    'outsideLegacyShipsAndAircraft': outside,
  };
}

int mix(List<String> args) {
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  final games = int.parse(_opt(args, 'games', '20'));
  final turns = int.parse(_opt(args, 'turns', '150'));
  final players = int.parse(_opt(args, 'players', '2'));
  final names = _opt(args, 'levels', 'veryEasy,easy').split(',');
  final result = <String, dynamic>{
    'what': 'unit mix of the AI by role (arsenal concept 6.5)',
    'games': games,
    'turns': turns,
    'players': players,
    'seeds': '1..$games',
    'levels': <String, dynamic>{},
  };
  for (final name in names) {
    final level = AiDifficulty.byName(name);
    if (level == null) {
      stderr.writeln('unknown level "$name"');
      return 64;
    }
    stderr.writeln('level $name: $games games of $turns turns ...');
    (result['levels'] as Map<String, dynamic>)[name] = _trainedBy(level, games: games, turns: turns, players: players);
  }
  final json = const JsonEncoder.withIndent(' ').convert(result);
  final out = _opt(args, 'out', '');
  if (out.isNotEmpty) {
    File(out).writeAsStringSync('$json\n');
    stderr.writeln('wrote $out');
  }
  print(_table(result, null));
  final compare = _opt(args, 'compare', '');
  if (compare.isEmpty) {
    if (out.isEmpty) print(json);
    return 0;
  }
  final base = jsonDecode(File(compare).readAsStringSync()) as Map<String, dynamic>;
  print('Compared with $compare (${base['games']} games of ${base['turns']} turns):\n');
  print(_table(result, base));
  final problems = problemsOf(result, base);
  for (final p in problems) {
    print('!! $p');
  }
  print(problems.isEmpty ? 'unit mix: within the band of $band points' : 'unit mix: OUTSIDE THE BAND (${problems.length} problem(s))');
  return problems.isEmpty ? 0 : 1;
}

/// What is wrong with [now] against [base]: a legacy role whose share moved by more than [band] points, and a ship or an
/// aircraft of a new type. Empty when all is well.
List<String> problemsOf(Map<String, dynamic> now, Map<String, dynamic> base) {
  final problems = <String>[];
  final baseLevels = base['levels'] as Map<String, dynamic>;
  for (final e in (now['levels'] as Map<String, dynamic>).entries) {
    final cur = e.value as Map<String, dynamic>;
    final old = baseLevels[e.key] as Map<String, dynamic>?;
    if (old == null) {
      problems.add('${e.key}: the stored mix has no such level');
      continue;
    }
    final outside = cur['outsideLegacyShipsAndAircraft'] as List;
    if (outside.isNotEmpty) problems.add('${e.key}: trained a ship or an aircraft of a new type: ${outside.join(', ')}');
    final shares = cur['roleShare'] as Map<String, dynamic>, oldShares = old['roleShare'] as Map<String, dynamic>;
    for (final role in CombatRole.values.where(legacyRoles.contains)) {
      final d = ((shares[role.name] as num) - (oldShares[role.name] as num)).abs().toDouble();
      if (d > band) {
        problems.add('${e.key}: role ${role.name} is at ${shares[role.name]} % against ${oldShares[role.name]} % stored (${d.toStringAsFixed(1)} points)');
      }
    }
  }
  return problems;
}

String _table(Map<String, dynamic> now, Map<String, dynamic>? base) {
  final out = StringBuffer();
  for (final e in (now['levels'] as Map<String, dynamic>).entries) {
    final cur = e.value as Map<String, dynamic>;
    final old = base == null ? null : (base['levels'] as Map<String, dynamic>)[e.key] as Map<String, dynamic>?;
    out.writeln('${e.key}: ${cur['total']} units trained${old == null ? '' : ' (stored: ${old['total']})'}');
    out.writeln('| role | now % |${old == null ? '' : ' stored % | points |'} gated |');
    out.writeln('|---|---:|${old == null ? '' : '---:|---:|'}---|');
    final shares = cur['roleShare'] as Map<String, dynamic>;
    for (final r in CombatRole.values) {
      final s = (shares[r.name] as num).toDouble();
      final o = old == null ? null : (old['roleShare'] as Map<String, dynamic>)[r.name] as num?;
      if (s == 0 && (o ?? 0) == 0) continue;
      out.writeln('| ${r.name} | ${s.toStringAsFixed(2)} |${o == null ? '' : ' ${o.toStringAsFixed(2)} | ${(s - o).toStringAsFixed(2)} |'} ${legacyRoles.contains(r) ? 'yes' : 'no'} |');
    }
    out.writeln();
  }
  return out.toString();
}

// ---------------------------------------------------------------- what the AIs ended up with

void units(List<String> args) {
  CentralPlayers.verbose = false;
  final turns = args.isNotEmpty ? int.parse(args[0]) : 150;
  GameRng.seed(args.length > 1 ? int.parse(args[1]) : 4);
  final players = args.length > 2 ? int.parse(args[2]) : 2;
  final level = AiDifficulty.byName(args.length > 3 ? args[3] : 'easy') ?? AiDifficulty.easy;
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  if (!c.read(gameControllerProvider).setAiDifficulty(level.name)) {
    c.read(gameStateProvider.notifier).setAiProfile(level.profile);
  }
  final ctl = c.read(gameControllerProvider);
  for (var i = 0; i < turns && !c.read(gameStateProvider).isGameOver; i++) {
    ctl.endTurn();
  }
  final s = c.read(gameStateProvider);
  print('turn ${s.turn} gameOver=${s.isGameOver} winner=${s.winnerId}');
  for (final id in s.playerManager.playerIds) {
    final types = <String, int>{};
    for (final u in s.units.where((u) => u.ownerID == id)) {
      types[u.type.name] = (types[u.type.name] ?? 0) + 1;
    }
    final b = <String, int>{};
    for (final x in s.buildings.where((x) => x.ownerID == id)) {
      b[x.type.name] = (b[x.type.name] ?? 0) + 1;
    }
    print('$id techs=${s.researchOf(id).completed.toList()..sort()}');
    print('   units=$types');
    print('   buildings=$b food=${s.getPlayerResources(id).getAmount(ResourceType.food)} net=${UpkeepRules.netFood(s, id)}');
  }
}


// ---------------------------------------------------------------- what the levels train against an enemy army

/// The enemy armies of `--versus`: the unit types that stand in sight of the AI.
const versusArmies = <String, List<UnitType>>{
  'cavalry': [UnitType.rider, UnitType.knight, UnitType.dragoon, UnitType.rider, UnitType.knight, UnitType.dragoon],
  'armour': [UnitType.tank, UnitType.tank, UnitType.tank, UnitType.tank, UnitType.tank, UnitType.tank],
  'air': [UnitType.fighter, UnitType.bomber, UnitType.fighter, UnitType.bomber, UnitType.fighter, UnitType.bomber],
  'infantry': [UnitType.soldierTroop, UnitType.mercenary, UnitType.musketeer, UnitType.soldierTroop, UnitType.mercenary, UnitType.musketeer],
};

/// The technologies the AI of [versus] has, when nothing else is asked for.
const versusTechs = ['pike_formations', 'machine_guns', 'anti_tank_weapons', 'anti_air', 'cavalry_doctrine', 'artillery'];

/// The land units that [level] trains in [rounds] rounds against the army [enemy] (a key of [versusArmies]), by type name.
Map<String, int> versus(String enemy, AiDifficulty level, {int rounds = 3, List<String> techs = versusTechs}) {
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(1);
  const me = 'ai_player', foe = 'player';
  Position pos(int x, int y) => Position(x: x, y: y);
  final tiles = [
    for (var x = -20; x <= 14; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: [
          for (var i = 0; i < 10; i++) UnitFactory.createUnit(UnitType.soldierTroop, pos(-12 - i % 3, -4 + i ~/ 3), ownerID: me),
          for (final (i, t) in versusArmies[enemy]!.indexed) UnitFactory.createUnit(t, pos(-4 - i % 3, i ~/ 3), ownerID: foe),
        ],
        buildings: [
          Building.create(BuildingType.barracks, pos(-8, 3), ownerID: me),
          Building.create(BuildingType.barracks, pos(-8, -3), ownerID: me),
          Building.create(BuildingType.farm, pos(-14, 6), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-14, 8), ownerID: me),
          Building.create(BuildingType.mine, pos(-14, 4), ownerID: me),
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
        research: {me: PlayerResearch(completed: SeededResearch.closureOf(techs))},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 50000);
  }
  s = s.updatePlayerResources(me, res);
  final trained = <String, int>{};
  final session = PlayerSession(s, me);
  for (var r = 0; r < rounds; r++) {
    final before = {for (final u in session.state.units) u.id};
    final plan = AiPlan.decide(AiView(session.state, me), AiMemory(), level.profile);
    TrainingModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    for (final u in session.state.units) {
      if (!before.contains(u.id) && u.ownerID == me && u.isCombatUnit) trained[u.type.name] = (trained[u.type.name] ?? 0) + 1;
    }
  }
  return trained;
}

int versusCommand(List<String> args) {
  final enemy = _opt(args, 'versus', 'cavalry');
  if (!versusArmies.containsKey(enemy)) {
    stderr.writeln('unknown army "$enemy" (${versusArmies.keys.join(', ')})');
    return 64;
  }
  final rounds = int.parse(_opt(args, 'rounds', '3'));
  final names = _opt(args, 'levels', 'veryEasy,easy,medium,hardRules,mediumEnhanced').split(',');
  print('Units trained in $rounds rounds against ${versusArmies[enemy]!.length} enemy units in sight (${versusArmies[enemy]!.map((t) => t.name).toSet().join(', ')}):');
  for (final name in names) {
    final level = AiDifficulty.byName(name);
    if (level == null) {
      stderr.writeln('unknown level "$name"');
      return 64;
    }
    final trained = versus(enemy, level, rounds: rounds);
    print('  ${level.name.padRight(10)} ${trained.isEmpty ? '(nothing)' : (trained.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${e.value}').join(', ')}');
  }
  return 0;
}
