import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:riverpod/riverpod.dart';

/// A passive rival behind a tower ring, against one Very hard computer player:
/// three cities ringed by level-12 towers and level-8 walls, a moat all round,
/// and from the moat a dam bridge to a far, lightly defended city on an island
/// (by land only reachable over the bridge, through the fortress). The rival
/// has no commander (one in sight changes what the AI knows) unless
/// `--commander` asks for one.
///
/// Reports the paratroopers the AI trains, drops and loses and where they
/// land, the cities it takes and when, where its army stands over the game,
/// and how often it offers peace.
///
///   dart run tool/airborne_sim.dart [--seed 85] [--turns 500] [--fog] [--commander]
///       [--distance far|medium|near] [--moat full|front|none|river]
///       [--trial] [--only name,...] [--quiet] [--island a,b]
///
/// `--trial` lets the AI play the improvements on trial (see AiExperiment.trial).
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '85'));
  final turns = int.parse(opt('turns', '500'));
  final fog = args.contains('--fog');
  final commander = args.contains('--commander');
  final quiet = args.contains('--quiet');
  final moat = opt('moat', 'full');
  const human = 'human_player_1', ai = 'ai_player_1';

  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;
  GameEventLog.entries.clear();
  AiExperiment.fogTrial
    ..clear()
    ..addAll(args.contains('--trial') ? [ai] : const <String>[]);
  AiExperiment.trialOnly
    ..clear()
    ..addAll([for (final s in opt('only', '').split(',')) if (s.isNotEmpty) s]);

  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame(
      setup: GameSetup(levels: const ['mediumEnhanced'], distance: StartDistance.values.byName(opt('distance', 'far')), fogOfWar: fog));
  final ctl = c.read(gameControllerProvider);
  final notifier = c.read(gameStateProvider.notifier);

  var st = c.read(gameStateProvider);
  final settler = st.units.firstWhere((u) => u.ownerID == human && u.type == UnitType.settler);
  final aiStart = st.units.firstWhere((u) => u.ownerID == ai).position;
  final home = settler.position;
  // Local axes: `a` points away from the AI, `b` across.
  final dx = home.x - aiStart.x, dy = home.y - aiStart.y;
  final (ax, ay) = dx.abs() >= dy.abs() ? (dx.sign, 0) : (0, dy.sign);
  final (bx, by) = (-ay, ax);
  Position at(int a, int b) => Position(x: home.x + a * ax + b * bx, y: home.y + a * ay + b * by);

  // The cities of the fortress (as in the game: two side by side, one a bit
  // further along and toward the AI) and the far one on its island.
  final fortress = [(0, 0), (0, 6), (-3, 19)];
  // `--island a,b`: where the far city lies (a toward the AI's far side, b across);
  // only on the line of the fortress (a = 0) a dam bridge leads to it.
  final islandAt = opt('island', '0,59').split(',').map(int.parse).toList();
  final island = (islandAt[0], islandAt[1]);
  int margin(int a, int b) {
    final da = a < -3 ? -3 - a : (a > 0 ? a : 0);
    final db = b < 0 ? -b : (b > 19 ? b - 19 : 0);
    return da > db ? da : db;
  }

  int islandRing(int a, int b) {
    final da = (a - island.$1).abs(), db = (b - island.$2).abs();
    return da > db ? da : db;
  }

  final tiles = <Tile>[];
  final buildings = <Building>[...st.buildings];
  final units = <Unit>[for (final u in st.units) if (u.ownerID != human) u];
  void tile(int a, int b, TileType type) {
    final p = at(a, b);
    tiles.add(Tile(position: p, type: type));
  }

  for (var a = -12 + (island.$1 < 0 ? island.$1 : 0); a <= 12 + (island.$1 > 0 ? island.$1 : 0); a++) {
    for (var b = -12; b <= 12 + island.$2; b++) {
      final m = margin(a, b), r = islandRing(a, b);
      if (m <= 7) {
        tile(a, b, TileType.grass);
      } else if (m <= 9) {
        // The moat: all round, or (`--moat front`) only on the side facing the AI.
        if (moat == 'full' || (moat == 'front' && a < -3 - 7)) tile(a, b, TileType.water);
      } else if (r <= 5) {
        tile(a, b, TileType.grass);
      } else if (r <= 7) {
        tile(a, b, TileType.water);
      } else if (island.$1 == 0 && a.abs() <= 3 && b > 19 + 9 && b < island.$2 - 7) {
        tile(a, b, TileType.water); // the strait the bridge crosses
      }
    }
  }
  // `--moat river`: a long river in front of the fortress, with one ford far
  // off to the side (the way round is longer than a route search looks).
  if (moat == 'river') {
    for (var b = -90; b <= 90; b++) {
      if (b >= 80) continue; // the ford
      for (final a in const [-12, -13]) {
        if (!tiles.any((t) => t.position == at(a, b))) tile(a, b, TileType.water);
      }
    }
  }
  var map = st.map.withTiles(tiles);
  void place(BuildingType t, Position p, int level) {
    if (buildings.any((b) => b.position == p)) return;
    var b = Building.create(t, p, ownerID: human);
    for (var l = 1; l < level; l++) {
      b = b.upgrade();
    }
    buildings.add(b);
    map = map.withTile(map.getTile(p).copyWith(hasBuilding: true));
  }

  for (final (a, b) in fortress) {
    place(BuildingType.cityCenter, at(a, b), 1);
  }
  place(BuildingType.cityCenter, at(island.$1, island.$2), 1);
  // The dam bridge, over the moat and the strait to the island.
  for (var b = 19 + 8; island.$1 == 0 && b <= island.$2 - 6; b++) {
    place(BuildingType.dam, at(0, b), 1);
  }
  for (final (a, b) in fortress) {
    for (final d in const [(3, 0), (-3, 0), (0, 3), (0, -3), (2, 2), (-2, -2), (2, -2), (-2, 2)]) {
      if (margin(a + d.$1, b + d.$2) < 5) place(BuildingType.defensiveTower, at(a + d.$1, b + d.$2), 12);
    }
  }
  for (var a = -12; a <= 12; a++) {
    for (var b = -12; b <= 31; b++) {
      if (margin(a, b) == 5) place(BuildingType.wall, at(a, b), 8);
    }
  }
  var n = 0;
  Unit unit(UnitType t, Position p) =>
      UnitFactory.createUnit(t, p, ownerID: human, currentTurn: st.turn).copyWith(id: 'scenario_${n++}');
  for (final (a, b) in fortress) {
    units.add(unit(UnitType.soldierTroop, at(a, b)));
    units.add(unit(UnitType.soldierTroop, at(a, b + 1)));
    units.add(unit(UnitType.archer, at(a + 1, b)));
  }
  units.add(unit(UnitType.soldierTroop, at(island.$1, island.$2)));
  if (commander) units.add(unit(UnitType.commander, at(0, 1)));
  st = st.copyWith(map: map, buildings: buildings, units: units);
  notifier.updateState(st);

  final cities = [for (final (a, b) in fortress) at(a, b)];
  final far = at(island.$1, island.$2);
  if (!quiet) {
    print('seed $seed fog $fog commander $commander trial ${args.contains('--trial')}: '
        'AI starts at (${aiStart.x},${aiStart.y}), fortress cities $cities, far city $far');
  }

  // Every technology once the AI has a library (paratroopers in a few hundred rounds).
  void grantAllTech() {
    final g = c.read(gameStateProvider);
    if (g.researchOf(ai).completed.length >= TechTree.standard.technologies.length) return;
    if (!g.buildings.any((b) => b.ownerID == ai && b.type == BuildingType.library)) return;
    final ids = TechTree.standard.technologies.map((t) => t.id).toSet();
    notifier.updateState(g.copyWith(research: {
      ...g.research,
      ai: PlayerResearch(completed: ids, active: g.researchOf(ai).active),
    }));
  }

  final parasSeen = <String>{};
  final landed = <String>{};
  final landings = <String, int>{};
  var drops = 0, paraKills = 0, peace = 0, war = -1;
  final captured = <String, int>{};
  final armyAt = <String>[];
  for (var i = 0; i < turns; i++) {
    final g = c.read(gameStateProvider);
    if (g.isGameOver) break;
    grantAllTech();
    ctl.endTurn();
    final s = c.read(gameStateProvider);
    for (final e in GameEventLog.entries) {
      if (e.contains('$ai propose peace')) peace++;
      if (e.contains('$ai declareWar') && war < 0) war = s.turn;
      if (e.contains('$ai disembark')) drops++;
      if (e.contains('KILLED paratrooper') && e.contains('of $ai')) paraKills++;
      final cap = e.indexOf('CAPTURED cityCenter');
      if (cap >= 0 && e.contains('$human -> $ai')) {
        final m = RegExp(r'\((-?\d+),(-?\d+)\)').firstMatch(e.substring(cap))!;
        captured.putIfAbsent('${m.group(1)},${m.group(2)}', () => s.turn);
      }
    }
    GameEventLog.entries.clear();
    for (final u in s.units) {
      if (u.ownerID != ai || u.type != UnitType.paratrooper) continue;
      parasSeen.add(u.id);
      if (s.isEmbarked(u.id) || landed.contains(u.id)) continue;
      // Landed: the first round it stands far from every airfield of the AI.
      final fields = s.buildings.where((b) => b.ownerID == ai && b.type == BuildingType.airfield);
      if (fields.any((f) => f.position.manhattanDistance(u.position) <= 3)) continue;
      landed.add(u.id);
      final dFort = cities.map((p) => p.manhattanDistance(u.position)).reduce((a, b) => a < b ? a : b);
      final key = far.manhattanDistance(u.position) < dFort ? 'far' : 'fortress';
      landings[key] = (landings[key] ?? 0) + 1;
    }
    if (s.turn % 50 == 0) {
      final army = s.units.where((u) => u.ownerID == ai && u.isCombatUnit && !u.isAir && !u.isNaval && u.type != UnitType.commander).toList();
      final near = army.where((u) => cities.any((p) => p.manhattanDistance(u.position) <= 12)).length;
      final nearFar = army.where((u) => far.manhattanDistance(u.position) <= 10).length;
      final cx = army.isEmpty ? 0 : army.fold(0, (a, u) => a + u.position.x) ~/ army.length;
      final cy = army.isEmpty ? 0 : army.fold(0, (a, u) => a + u.position.y) ~/ army.length;
      armyAt.add('t${s.turn}: army ${army.length} centre ($cx,$cy) atFortress $near atFar $nearFar '
          'paras ${s.units.where((u) => u.ownerID == ai && u.type == UnitType.paratrooper).length}');
    }
  }
  final s = c.read(gameStateProvider);
  if (!quiet) armyAt.forEach(print);
  final farTaken = captured['${far.x},${far.y}'];
  final fortTaken = [for (final p in cities) captured['${p.x},${p.y}']].whereType<int>().toList()..sort();
  print('RESULT seed $seed fog $fog cmd $commander trial ${args.contains('--trial')} turn ${s.turn} war $war '
      'paras $paraKills/${parasSeen.length} lost/trained drops $drops landings $landings '
      'farTaken ${farTaken ?? '-'} fortressTaken ${fortTaken.isEmpty ? '-' : fortTaken.join('/')} peaceOffers $peace');
}
