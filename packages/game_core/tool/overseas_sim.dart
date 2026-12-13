import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:riverpod/riverpod.dart';

/// The overseas hunt: can a computer player find, reach and take the last
/// city of a rival that fled far away behind water? One computer player
/// (`ai_player_1`) against a passive seat (`human_player_1`, which never
/// moves) whose only city stands on land that can only be reached over water:
///
///  * `sea`: an island made in the open sea of the map, `--dist` tiles (about)
///    from the computer player's start;
///  * `dam`: the same island tied to the mainland by a line of the rival's
///    dams (land units may walk on dams; a foreign dam only by taking it);
///  * `river`: land on the same continent `--dist` tiles away, ringed by a
///    water moat two tiles wide (a long river without a ford).
///
/// Everybody is at war from the start (`--peace` keeps the normal start).
/// Writes one JSON line per game: the rounds until the computer player first
/// saw the rival's city, first had a fighter on the rival's land (within
/// [_landRadius] of the city), and took the city; null when it never did.
///
///   dart run tool/overseas_sim.dart [--games 4] [--seed 1] [--turns 400]
///       [--scenario sea|dam|river] [--dist 45] [--level mediumEnhanced] [--modes off,on]
///       [--defenders 2] [--off overseas] [--trial] [--only NAME] [--shard 0/1] [--out f.jsonl] [--trace N] [--probe]
///
/// `--off overseas` switches the hunt over the water off (the null run).
/// `--trial` lets the computer player play the improvements on trial (see
/// AiExperiment.trial; `--only` names which). `--probe` only sets the games
/// up and prints where the island is. `--trace N` writes every N rounds what
/// the computer player has (cities, army, ships, harbours, where its units are).
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final games = int.parse(opt('games', '4'));
  final seed0 = int.parse(opt('seed', '1'));
  final turns = int.parse(opt('turns', '400'));
  final scenario = opt('scenario', 'sea');
  final dist = int.parse(opt('dist', '45'));
  final level = opt('level', 'mediumEnhanced');
  final modes = opt('modes', 'off,on').split(',');
  final defenders = int.parse(opt('defenders', '2'));
  final shard = opt('shard', '0/1').split('/').map(int.parse).toList();
  final outPath = opt('out', '');
  final only = {
    for (final s in opt('only', '').split(','))
      if (s.isNotEmpty) s
  };
  final trace = int.tryParse(opt('trace', '')) ?? 0;
  // `--off overseas`: the null run (the hunt is on by default from Medium on).
  AiExperiment.off.addAll([for (final s in opt('off', '').split(',')) if (s.isNotEmpty) s]);
  final out = outPath.isEmpty ? null : File(outPath).openWrite(mode: FileMode.append);

  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;

  var index = 0;
  for (var g = 0; g < games; g++) {
    for (final mode in modes) {
      if (index++ % shard[1] != shard[0]) continue;
      final line = jsonEncode(_play(
        seed: seed0 + g,
        fog: mode == 'on',
        turns: turns,
        scenario: scenario,
        dist: dist,
        level: level,
        defenders: defenders,
        trial: args.contains('--trial'),
        only: only,
        peace: args.contains('--peace'),
        probe: args.contains('--probe'),
        trace: trace,
      ));
      if (out != null) {
        out.writeln(line);
      } else {
        print(line);
      }
    }
  }
  out?.close().then((_) => exit(0));
  if (out == null) exit(0);
}

const _ai = 'ai_player_1', _rival = 'human_player_1';

/// A fighter of the computer player this close to the rival's city has landed.
const _landRadius = 6;

/// The island's radius (land within it) and the open water kept round it.
const _islandRadius = 4, _margin = 12;

/// The water tiles (4-way) reachable from [from], up to [limit] of them.
Set<Position> _waterFrom(TileMap map, Position from, int limit) {
  final seen = <Position>{from};
  final queue = [from];
  for (var i = 0; i < queue.length && seen.length < limit; i++) {
    final p = queue[i];
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final n = Position(x: p.x + d.$1, y: p.y + d.$2);
      if (seen.contains(n) || map.getTileAt(n.x, n.y).type != TileType.water) continue;
      seen.add(n);
      queue.add(n);
    }
  }
  return seen;
}

/// How far the open sea reaches round [c] (the distance to the nearest tile
/// that is not sea), up to [cap].
int _seaRoom(TileMap map, Position c, int cap) {
  for (var r = 1; r <= cap; r++) {
    for (var dx = -r; dx <= r; dx++) {
      for (var dy = -r; dy <= r; dy++) {
        final d2 = dx * dx + dy * dy;
        if (d2 > r * r || d2 <= (r - 1) * (r - 1)) continue;
        if (map.waterKindAt(c.x + dx, c.y + dy) != WorldKind.sea) return r - 1;
      }
    }
  }
  return cap;
}

/// The middle of an island in the open sea between [dist] - 15 and [dist] +
/// 25 tiles from [home]: where the sea round it is widest (at least
/// [_islandRadius] + 3), the nearest to [dist] of those; null when there is none.
(Position, int)? _islandSite(TileMap map, Position home, int dist) {
  (Position, int)? best;
  var bestScore = -1 << 30;
  for (var d = max(20, dist - 15); d <= dist + 25; d += 2) {
    for (var k = 0; k < 90; k++) {
      final a = k * 2 * pi / 90;
      final c = Position(x: home.x + (d * cos(a)).round(), y: home.y + (d * sin(a)).round());
      if (map.waterKindAt(c.x, c.y) != WorldKind.sea) continue;
      final room = _seaRoom(map, c, _islandRadius + _margin);
      if (room < _islandRadius + 3) continue;
      final score = room * 100 - (d - dist).abs();
      if (score > bestScore) {
        bestScore = score;
        best = (c, room - _islandRadius);
      }
    }
  }
  return best;
}

/// Land within [r] of [c] on the same continent as [home] about [dist] away.
Position? _inlandSite(TileMap map, Position home, int dist, int r) {
  for (var extra = 0; extra <= 20; extra += 4) {
    for (var k = 0; k < 72; k++) {
      final a = k * 2 * pi / 72;
      final d = dist + extra;
      final c = Position(x: home.x + (d * cos(a)).round(), y: home.y + (d * sin(a)).round());
      var ok = true;
      for (var dx = -r; dx <= r && ok; dx++) {
        for (var dy = -r; dy <= r && ok; dy++) {
          if (map.waterKindAt(c.x + dx, c.y + dy) != WorldKind.land) ok = false;
        }
      }
      if (ok) return c;
    }
  }
  return null;
}

Map<String, Object?> _play({
  required int seed,
  required bool fog,
  required int turns,
  required String scenario,
  required int dist,
  required String level,
  required int defenders,
  required bool trial,
  required Set<String> only,
  required bool peace,
  required bool probe,
  required int trace,
}) {
  GameRng.seed(seed);
  GameEventLog.entries.clear();
  final c = ProviderContainer();
  final init = c.read(initGameForGuiServiceProvider);
  init.initAITestGame(aiPlayerCount: 0, distance: StartDistance.medium);
  init.initCustomGame(playerConfigs: [
    PlayerConfig.human('Rival', playerId: _rival),
    PlayerConfig.ai('AI', playerId: _ai),
  ]);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final profile = AiDifficulty.byName(level)?.profile ?? Opponent.byName(level)!.profile;
  notifier.setAiPlayerProfile(_ai, profile);
  if (!profile.handicap.isNone) {
    notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), _ai, profile.handicap));
  }

  var s = c.read(gameStateProvider);
  final home = s.units.firstWhere((u) => u.ownerID == _ai && u.type == UnitType.settler).position;
  var map = s.map;
  Position? city;
  var shore = 0;
  final changed = <Tile>[];
  final dams = <Position>[];
  if (scenario == 'river') {
    city = _inlandSite(map, home, dist, 12);
    if (city != null) {
      for (var dx = -12; dx <= 12; dx++) {
        for (var dy = -12; dy <= 12; dy++) {
          final r = sqrt(dx * dx + dy * dy);
          final p = Position(x: city.x + dx, y: city.y + dy);
          if (r >= 9.5 && r < 11.5) {
            changed.add(Tile(position: p, type: TileType.water));
          } else if (r < 9.5 && !map.getTile(p).isWalkable) {
            // The rival's land can be walked (no mountain wall round the city).
            changed.add(Tile(position: p, type: TileType.grass));
          }
        }
      }
    }
  } else {
    final site = _islandSite(map, home, dist);
    city = site?.$1;
    shore = site?.$2 ?? 0;
    if (city != null) {
      final rand = Random(seed);
      for (var dx = -_islandRadius; dx <= _islandRadius; dx++) {
        for (var dy = -_islandRadius; dy <= _islandRadius; dy++) {
          if (dx * dx + dy * dy > _islandRadius * _islandRadius) continue;
          final p = Position(x: city.x + dx, y: city.y + dy);
          final edge = dx * dx + dy * dy > (_islandRadius - 1) * (_islandRadius - 1);
          final type = edge && rand.nextInt(3) == 0 ? TileType.forest : TileType.grass;
          changed.add(Tile(position: p, type: type));
        }
      }
      if (scenario == 'dam') {
        // Straight toward home until land: the rival's dams.
        var p = city;
        for (var guard = 0; guard < 200; guard++) {
          final dx = home.x - p.x, dy = home.y - p.y;
          p = dx.abs() >= dy.abs() ? Position(x: p.x + dx.sign, y: p.y) : Position(x: p.x, y: p.y + dy.sign);
          if (p.manhattanDistance(city) <= _islandRadius) continue;
          if (map.getTileAt(p.x, p.y).type != TileType.water) break;
          dams.add(p);
        }
      }
    }
  }
  if (city == null) {
    c.dispose();
    return {'seed': seed, 'fog': fog, 'scenario': scenario, 'level': level, 'noSite': true};
  }
  map = map.withTiles(changed);
  final cityAt = city;
  final distance = cityAt.manhattanDistance(home);
  // The rival: its start units go, its city stands on the island.
  final buildings = <Building>[
    ...s.buildings,
    Building.create(BuildingType.cityCenter, cityAt, ownerID: _rival),
    for (final d in dams) Building.create(BuildingType.dam, d, ownerID: _rival),
  ];
  for (final p in [cityAt, ...dams]) {
    map = map.withTile(map.getTile(p).copyWith(hasBuilding: true));
  }
  final guards = <Unit>[
    for (var i = 0; i < defenders; i++)
      UnitFactory.createUnit(i.isEven ? UnitType.soldierTroop : UnitType.archer,
          Position(x: cityAt.x + const [1, -1, 0, 0][i % 4], y: cityAt.y + const [0, 0, 1, -1][i % 4]),
          ownerID: _rival),
  ];
  s = s.copyWith(
    map: map,
    buildings: buildings,
    units: [...s.units.where((u) => u.ownerID != _rival), ...guards],
  );
  if (!peace) s = s.withEveryoneAtWar();
  notifier.updateState(s);
  if (fog) notifier.setFogOfWar(true);
  AiExperiment.fogTrial
    ..clear()
    ..addAll(trial ? const [_ai] : const <String>[]);
  AiExperiment.trialOnly
    ..clear()
    ..addAll(only);

  final head = {
    'seed': seed,
    'fog': fog,
    'scenario': scenario,
    'level': level,
    'trial': trial,
    'home': '${home.x},${home.y}',
    'city': '${cityAt.x},${cityAt.y}',
    'distance': distance,
    'dams': dams.length,
    'shore': shore,
  };
  if (probe) {
    c.dispose();
    return head;
  }

  // The water round the rival's land (to tell the cities on its coast).
  final sea = scenario == 'river'
      ? <Position>{}
      : _waterFrom(map, Position(x: cityAt.x + _islandRadius + 1, y: cityAt.y), 60000);
  int? seen, landed, taken, harbour, ship, transport;
  var maxShips = 0, maxArmy = 0;
  final watch = Stopwatch()..start();
  for (var t = 0; t < turns; t++) {
    var g = c.read(gameStateProvider);
    if (g.isGameOver) break;
    ctl.switchToPlayer(_rival);
    ctl.endTurn();
    g = c.read(gameStateProvider);
    final round = g.turn;
    GameEventLog.entries.clear();
    final mine = g.units.where((u) => u.ownerID == _ai).toList();
    final army = mine.where((u) => u.isCombatUnit && !u.isNaval && !u.isAir).length;
    final ships = mine.where((u) => u.isNaval).length;
    if (ships > maxShips) maxShips = ships;
    if (army > maxArmy) maxArmy = army;
    if (harbour == null && g.buildings.any((b) => b.ownerID == _ai && b.type == BuildingType.harbour)) harbour = round;
    if (ship == null && ships > 0) ship = round;
    if (transport == null && mine.any((u) => u.isNaval && NavalRules.capacity(u.type) > 0)) transport = round;
    final known = Perception.of(g, _ai);
    if (seen == null && known.buildings.any((b) => b.ownerID == _rival && b.type == BuildingType.cityCenter)) {
      seen = round;
    }
    if (landed == null &&
        mine.any((u) => !u.isNaval && !u.isAir && u.position.manhattanDistance(cityAt) <= _landRadius)) {
      landed = round;
    }
    final rivalCity = g.buildings.any((b) => b.ownerID == _rival && b.type == BuildingType.cityCenter);
    if (taken == null && !rivalCity) taken = round;
    if (trace > 0 && round % trace == 0) {
      final kinds = <String, int>{};
      for (final u in mine) {
        kinds[u.type.name] = (kinds[u.type.name] ?? 0) + 1;
      }
      final cities = g.buildings.where((b) => b.ownerID == _ai && b.type == BuildingType.cityCenter).length;
      final harbours = g.buildings.where((b) => b.ownerID == _ai && b.type == BuildingType.harbour).length;
      final near = mine.where((u) => u.position.manhattanDistance(cityAt) <= 20).length;
      final strength = mine.where((u) => u.isCombatUnit).fold(0.0, (a, u) => a + AiView.strengthOf(u)).round();
      final done = g.researchOf(_ai).completed;
      final coastal = g.buildings
          .where((b) =>
              b.ownerID == _ai &&
              b.type == BuildingType.cityCenter &&
              sea.any((w) => w.manhattanDistance(b.position) <= 5))
          .length;
      stderr.writeln(
          '  r$round seed $seed fog $fog: cities $cities (on the sea $coastal) harbours $harbours strength $strength near $near '
          'seen $seen landed $landed techs ${done.length} fishing ${done.contains('fishing')} hydraulics ${done.contains('hydraulics')} units $kinds');
    }
    if (taken != null) break;
  }
  final end = c.read(gameStateProvider);
  final result = {
    ...head,
    'end': end.turn,
    'seen': seen,
    'landed': landed,
    'taken': taken,
    'harbour': harbour,
    'ship': ship,
    'transport': transport,
    'maxShips': maxShips,
    'maxArmy': maxArmy,
    'cities': end.buildings.where((b) => b.ownerID == _ai && b.type == BuildingType.cityCenter).length,
    'seconds': (watch.elapsedMilliseconds / 1000).round(),
  };
  c.dispose();
  return result;
}
