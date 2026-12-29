import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:riverpod/riverpod.dart';

import 'overseas_layout.dart';

/// The acceptance test of computer players: plays whole games between the
/// levels, play styles and the network, with and without fog of war, and
/// writes one JSON line per game: who won and when, who was out and when,
/// and for every slot the cities it held at the end, the cities it took and
/// lost, its army and research, when it first saw an enemy unit and city,
/// went to war and attacked, and the rounds it was at war without knowing a
/// city of the enemy. `tool/acceptance_report.dart` sums the lines up and
/// `tool/acceptance.sh` runs the usual set in parallel; judge a player by
/// the hard facts at the end (wins, out, cities), played to round 1000.
///
///   dart run tool/acceptance_sim.dart [--games 4] [--seed 1] [--players 4] [--turns 200]
///       [--distance near|medium|far] [--levels mediumEnhanced,...] [--modes off,on]
///       [--shard 0/1] [--out file.jsonl] [--seesall 2,4] [--trial 1,3] [--radius 70] [--gap 12] [--events normal] [--sky normal] [--only coast]
///
/// `--radius` puts the starts on a circle of that radius instead of the one
/// of `--distance` (for maps larger than the game offers yet). A level may
/// name a play style after a colon: `mediumEnhanced:rusher`; `hard` is the
/// network. `--gap` is the least distance between two city centres (the
/// city spacing of the game; 0, the default, keeps only the land rule).
/// `--events off|rare|normal|wild` the random events (off by default), and
/// `--sky off|rare|normal|wild` the meteors among them.
///
/// `--price-ranked` names slots (1-based) that train by price also when rich,
/// as before 'richArmy' (AiExperiment.priceRanked).
/// `--without 1,3 --parts raceUni,raceFocus`: these slots play without the
/// named parts (AiExperiment.offFor), old against new in one game.
/// `--trial` names slots (1-based) that play with the improvement on trial
/// under fog of war (see AiExperiment.fogTrial); the others play without it.
/// `--seesall` names slots (1-based) whose computer players see the whole
/// game even with fog of war: a strong opponent for the others.
/// `--trace N` writes every N rounds a line per slot to stderr: its cities,
/// army, how it stands to each other slot (W war, P peace, N pact,
/// A alliance) and its economy (stores, yield, building levels, towers), to
/// follow how a game went.
/// `--off a,b` switches parts of the AI off (AiExperiment.off).
/// `--layout ring|damring` parts the players by water (see overseasLayout):
/// slot `--island K` (1-based, the last by default) gets an island of
/// `--inner R` tiles (28) in a ring of water `--water W` tiles wide (20);
/// use a large `--radius`. `--boost 1,..` gives slots a head start (three
/// times the start resources, four more settlers, every resource at least
/// 4000); `--rich 2,..` start with every resource at least 2000.
/// `--modes` plays every seed once per mode (off: no fog of war, on: fog of
/// war). `--shard i/n` plays only every n-th game from the i-th on, so
/// several processes can share the work. `--levels` names the level of each
/// slot (the last is repeated).
void main(List<String> args) {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final games = int.parse(opt('games', '4'));
  final seed0 = int.parse(opt('seed', '1'));
  final players = int.parse(opt('players', '4'));
  final turns = int.parse(opt('turns', '200'));
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'medium'));
  final radius = int.tryParse(opt('radius', ''));
  final gap = int.parse(opt('gap', '0'));
  final events = EventFrequency.values.firstWhere((e) => e.name == opt('events', 'off'));
  sky = EventFrequency.values.firstWhere((e) => e.name == opt('sky', 'off'));
  final levels = opt('levels', 'mediumEnhanced').split(',');
  final modes = opt('modes', 'off,on').split(',');
  final shard = opt('shard', '0/1').split('/').map(int.parse).toList();
  final outPath = opt('out', '');
  final trial = [for (final s in opt('trial', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];
  // `--only a,b`: of the improvements on trial only these (by name; see AiExperiment.trial).
  only = {for (final s in opt('only', '').split(',')) if (s.isNotEmpty) s};
  _trace = int.tryParse(opt('trace', '')) ?? 0;
  final seesAll = [for (final s in opt('seesall', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];
  final out = outPath.isEmpty ? null : File(outPath).openWrite(mode: FileMode.append);
  // `--off a,b`: parts of the AI switched off (see AiExperiment.off), e.g.
  // the null run of an improvement that is on by default.
  AiExperiment.off.addAll([for (final s in opt('off', '').split(',')) if (s.isNotEmpty) s]);
  _layout = opt('layout', '');
  _island = int.tryParse(opt('island', '')) ?? 0;
  _inner = int.parse(opt('inner', '28'));
  _water = int.parse(opt('water', '20'));
  // `--price-ranked 1,3`: these slots play without 'richArmy' (AiExperiment.priceRanked).
  _priceRanked = [for (final s in opt('price-ranked', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];
  // `--without 1,3 --parts a,b`: these slots play without the parts (AiExperiment.offFor).
  _without = [for (final s in opt('without', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];
  _parts = [for (final s in opt('parts', '').split(',')) if (s.isNotEmpty) s];
  _boost = [for (final s in opt('boost', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];
  _rich = [for (final s in opt('rich', '').split(',')) if (s.isNotEmpty) int.parse(s) - 1];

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
        players: players,
        turns: turns,
        distance: distance,
        radius: radius,
        gap: gap,
        events: events,
        levels: levels,
        seesAll: seesAll,
        trial: trial,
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

/// `--layout`, `--island` (1-based, 0: the last slot), `--inner`, `--water`,
/// `--boost` and `--rich` (0-based slots).
var _layout = '';
var _island = 0, _inner = 28, _water = 20;
var _boost = <int>[], _rich = <int>[], _priceRanked = <int>[], _without = <int>[];
var _parts = <String>[];

/// Every how many rounds `--trace` writes (0: never).
var _trace = 0;

class _Slot {
  int? seenUnit, seenCity, war, attack, capture, out;
  int attacks = 0, captures = 0, lost = 0, blindWar = 0, peakCities = 0;
  /// Rounds its settlers were on the map in all, and the longest any lived.
  int settlerRounds = 0, settlerAge = 0;
  /// Diplomacy: offers made and answers given (by kind), wars declared, of
  /// those wars the ones on a player it had made peace, a pact or an alliance
  /// with less than [_quick] rounds before, deals ended early, deals agreed
  /// (either side), and how often its relation to anybody changed.
  final offers = <String, int>{}, yes = <String, int>{}, no = <String, int>{};
  int wars = 0, quickBreaks = 0, dealsEnded = 0, deals = 0, changes = 0;
  /// Random events: ruins of its own that appeared, and those it took.
  int ruins = 0, ruinsTaken = 0;
  /// Random events: what they cost (see [EventLogEntry]): droughts and the food
  /// that spoiled, the droughts it traded for food at the market, plagues and the units they hurt, buildings hurt by floods,
  /// units and buildings hit by meteorites.
  int droughts = 0, spoiled = 0, foodBought = 0, plagues = 0, plagueHurt = 0, floodHurt = 0, meteorHurt = 0, meteorBuildings = 0;
  Map<String, Object?> toJson(GameState end, String id) => {
        'out': out,
        'seenUnit': seenUnit,
        'seenCity': seenCity,
        'war': war,
        'attack': attack,
        'capture': capture,
        'attacks': attacks,
        'captures': captures,
        'lost': lost,
        'blindWar': blindWar,
        'peakCities': peakCities,
        'settlerRounds': settlerRounds,
        'settlerAge': settlerAge,
        'offers': offers,
        'yes': yes,
        'no': no,
        'wars': wars,
        'quickBreaks': quickBreaks,
        'dealsEnded': dealsEnded,
        'deals': deals,
        'changes': changes,
        'ruins': ruins,
        'ruinsTaken': ruinsTaken,
        'events': {
          'droughts': droughts,
          'spoiled': spoiled,
          'foodBought': foodBought,
          'plagues': plagues,
          'plagueHurt': plagueHurt,
          'floodHurt': floodHurt,
          'meteorHurt': meteorHurt,
          'meteorBuildings': meteorBuildings,
        },
        'cities': _cities(end, id),
        'army': end.units
            .where((u) => u.ownerID == id && u.isCombatUnit)
            .fold(0.0, (a, u) => a + AiView.strengthOf(u))
            .round(),
        'techs': end.researchOf(id).completed.length,
        'harbours': end.buildings.where((b) => b.ownerID == id && b.type == BuildingType.harbour).length,
        'ships': end.units.where((u) => u.ownerID == id && u.isNaval).length,
        'fishers': end.units.where((u) => u.ownerID == id && u.type == UnitType.fishingBoat).length,
        'coastCities': end.buildings.whereType<CityCenter>().where((c) => c.ownerID == id && _byOpenWater(end, c)).length,
      };
}

/// Whether a harbour could stand on the land of [c]: open water beside a tile
/// within its core.
bool _byOpenWater(GameState s, CityCenter c) {
  final r = CityArea.radiusFor(c.level) + 1;
  for (var dx = -r; dx <= r; dx++) {
    for (var dy = -r; dy <= r; dy++) {
      if (dx.abs() + dy.abs() <= r && s.map.isOpenWater(c.position.x + dx, c.position.y + dy)) return true;
    }
  }
  return false;
}

/// A war on a player within this many rounds of a treaty with it is a quick break.
const _quick = 20;

/// How often the sky strikes (`--sky`).
var sky = EventFrequency.off;

/// The improvements on trial the trial slots play (`--only`; empty: all).
var only = <String>{};

/// The economy of [id] for `--trace`: its stores, the yield per round of its
/// farms, lumber camps and mines (research and countryside included), their
/// average and highest level, its towers (count, middle and highest level)
/// and its fighting units:
/// 'store f/w/s/i, yield f/w/s/i, level L (top T, N buildings), towers NxM..T, units U'.
String _economy(GameState s, String id) {
  final res = s.getPlayerResources(id);
  const kinds = [ResourceType.food, ResourceType.wood, ResourceType.stone, ResourceType.iron];
  final yields = {for (final k in kinds) k: 0};
  var levels = 0, count = 0, top = 0;
  for (final b in s.buildings) {
    if (b.ownerID != id || !UpgradePayback.pays(b)) continue;
    count++;
    levels += b.level;
    if (b.level > top) top = b.level;
    for (final e in UpgradePayback.yieldPerRound(s, b).entries) {
      yields[e.key] = yields[e.key]! + e.value;
    }
  }
  final store = kinds.map(res.getAmount).join('/');
  final level = count == 0 ? '0' : '${(levels / count).toStringAsFixed(1)} (top $top, $count buildings)';
  final towers = [for (final b in s.buildings) if (b.ownerID == id && b.type == BuildingType.defensiveTower) b.level]..sort();
  final tower = towers.isEmpty ? '-' : '${towers.length}x${towers[towers.length ~/ 2]}..${towers.last}';
  final units = s.units.where((u) => u.ownerID == id && u.isCombatUnit).length;
  return 'store $store, yield ${kinds.map((k) => yields[k]).join('/')}, level $level, towers $tower, units $units';
}

/// What the computer player [a] thinks for `--trace`: doctrine, phase,
/// posture, army target and the main dials (aggression, caution, army size,
/// eagerness, expansion).
String _mind(RuleBasedAgent? a) {
  final plan = a?.lastPlan;
  if (a == null || plan == null) return '';
  final k = a.memory.knobs;
  String f(double x) => x.toStringAsFixed(1);
  return ', ${a.memory.doctrine?.name ?? '-'}/${plan.phase.name}/${plan.posture.name} target ${plan.armyTarget}'
      ' dials agg ${f(k.aggression)} cau ${f(k.caution)} army ${f(k.armySize)} eag ${f(k.eagerness)} exp ${f(k.expansion)}';
}

/// `--trace`: a line for a city taken, with what stood near it and what the
/// loser had in mind: 'r123 LOST (x,y) #1 -> #2: phase/posture, army near
/// mine/theirs (radius 6), towers near (levels), loser's army in all'.
void _lostCity(GameState s, GameStateNotifier notifier, List<String> ids, List<String> names, String at, String from,
    String to) {
  final m = RegExp(r'\((-?\d+),(-?\d+)\)').firstMatch(at);
  if (m == null) return;
  final x = int.parse(m[1]!), y = int.parse(m[2]!);
  bool near(Position p, int r) => (p.x - x).abs() + (p.y - y).abs() <= r;
  final mine = s.units.where((u) => u.ownerID == from && u.isCombatUnit && near(u.position, 6)).length;
  final theirs = s.units.where((u) => u.ownerID == to && u.isCombatUnit && near(u.position, 6)).length;
  final towers = [
    for (final b in s.buildings)
      if (b.ownerID == from && b.type == BuildingType.defensiveTower && near(b.position, 4)) b.level
  ];
  final walls = s.buildings.where((b) => b.ownerID == from && b.type == BuildingType.wall && near(b.position, 3)).length;
  final army = s.units.where((u) => u.ownerID == from && u.isCombatUnit).length;
  final plan = notifier.centralPlayers.allRuleLogic[from]?.lastPlan;
  final i = ids.indexOf(from), j = ids.indexOf(to);
  stderr.writeln('  r${s.turn} LOST ($x,$y) #${i + 1} ${i >= 0 ? names[i] : from} -> #${j + 1}: '
      '${plan?.phase.name}/${plan?.posture.name} target ${plan?.armyTarget}, near mine $mine theirs $theirs, '
      'towers $towers walls $walls, army $army');
}

int _cities(GameState s, String id) =>
    s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;

/// Reads one diplomacy line of the event log ('[EVENT] t12 who propose pact -> other {...}').
void _diplomacy(List<String> words, Map<String, _Slot> slots, Map<(String, String), (String, bool)> pending,
    Map<(String, String), int> agreed, int round) {
  final who = words[2], slot = slots[who];
  if (slot == null) return;
  switch (words[3]) {
    case 'propose':
      final kind = words[4], other = words[6], deal = words.length > 7;
      final key = deal ? '$kind+deal' : kind;
      slot.offers[key] = (slot.offers[key] ?? 0) + 1;
      pending[(who, other)] = (kind, deal);
    case 'respond':
      final from = words[6];
      final (kind, deal) = pending.remove((from, who)) ?? ('?', false);
      final key = deal ? '$kind+deal' : kind;
      final answers = words[4] == 'yes' ? slot.yes : slot.no;
      answers[key] = (answers[key] ?? 0) + 1;
      if (words[4] != 'yes') return;
      if (deal || kind == 'deal') {
        slot.deals++;
        slots[from]?.deals++;
      }
      if (kind == 'peace' || kind == 'pact' || kind == 'alliance') {
        agreed[(who, from)] = round;
        agreed[(from, who)] = round;
      }
    case 'declareWar':
      final other = words[5];
      slot.wars++;
      final last = agreed[(who, other)];
      if (last != null && round - last < _quick) slot.quickBreaks++;
    case 'endDeal':
      slot.dealsEnded++;
  }
}

Map<String, Object?> _play({
  required int seed,
  required bool fog,
  required int players,
  required int turns,
  required StartDistance distance,
  required int? radius,
  required int gap,
  required EventFrequency events,
  required List<String> levels,
  required List<int> seesAll,
  required List<int> trial,
}) {
  GameRng.seed(seed);
  GameEventLog.entries.clear();
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(
      aiPlayerCount: players,
      distance: distance,
      radius: radius,
      cityGap: gap);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  final names = <String>[];
  for (var i = 0; i < ids.length; i++) {
    final name = levels[i < levels.length ? i : levels.length - 1];
    names.add(name);
    final [level, ...style] = name.split(':');
    final base = AiDifficulty.byName(level)?.profile ?? Opponent.byName(level)?.profile ?? AiDifficulty.easy.profile;
    final profile = style.isEmpty ? base : base.copyWith(fixedDoctrine: style.first);
    notifier.setAiPlayerProfile(ids[i], profile);
    if (!profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], profile.handicap));
    }
  }
  for (var i = 0; i < ids.length; i++) {
    final boost = _boost.contains(i), rich = _rich.contains(i);
    if (!boost && !rich) continue;
    final handicap = boost
        ? const AiHandicap(resourceFactor: 3, extraSettlers: 4, resourceFloor: 4000)
        : const AiHandicap(resourceFloor: 2000);
    notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], handicap));
  }
  if (_layout.isNotEmpty) {
    final islander = ids[_island > 0 ? _island - 1 : ids.length - 1];
    notifier.updateState(overseasLayout(c.read(gameStateProvider), _layout, islander, inner: _inner, water: _water));
  }
  if (fog) notifier.setFogOfWar(true);
  if (events != EventFrequency.off) notifier.setEventFrequency(events);
  if (sky != EventFrequency.off) notifier.setSkyFrequency(sky);
  PerceptionTracker.seesAll
    ..clear()
    ..addAll([for (final i in seesAll) ids[i]]);
  AiExperiment.offFor
    ..clear()
    ..addAll({for (final p in _parts) p: {for (final i in _without) ids[i]}});
  AiExperiment.priceRanked
    ..clear()
    ..addAll([for (final i in _priceRanked) ids[i]]);
  AiExperiment.fogTrial
    ..clear()
    ..addAll([for (final i in trial) ids[i]]);
  AiExperiment.trialOnly
    ..clear()
    ..addAll(only);

  final slots = {for (final id in ids) id: _Slot()};
  final settlerBorn = <String, int>{};
  // Offers waiting for an answer ((from, to) -> kind, with terms or not) and
  // the round each pair last agreed to peace, a pact or an alliance.
  final pending = <(String, String), (String, bool)>{};
  final agreed = <(String, String), int>{};
  var relations = <String, DiplomaticStatus>{};
  final eventsSeen = <EventLogEntry>{};
  final watch = Stopwatch()..start();
  var turn = 0;
  for (; turn < turns; turn++) {
    var s = c.read(gameStateProvider);
    if (s.isGameOver) break;
    ctl.endTurn();
    s = c.read(gameStateProvider);
    final round = s.turn;
    for (final e in GameEventLog.entries) {
      final words = e.split(' ');
      // '[EVENT] t12 ai_player_1 attack ...' and '[EVENT] t12   CAPTURED cityCenter (x,y) a -> b'
      if (words.length > 5) _diplomacy(words, slots, pending, agreed, round);
      final attacker = words.length > 3 && words[3] == 'attack' ? slots[words[2]] : null;
      if (attacker != null) {
        attacker.attacks++;
        attacker.attack ??= round;
      }
      final cap = e.indexOf('CAPTURED cityCenter');
      if (cap >= 0) {
        final parts = e.substring(cap).split(' ');
        final from = parts[3], to = parts[5];
        slots[from]?.lost++;
        if (_trace > 0) _lostCity(c.read(gameStateProvider), notifier, ids, names, parts[2], from, to);
        if (slots[to] case final slot?) {
          slot.captures++;
          slot.capture ??= round;
        }
      }
    }
    GameEventLog.entries.clear();
    if (round % 100 == 0) stderr.writeln('seed $seed fog $fog round $round after ${watch.elapsed.inSeconds} s');
    if (_trace > 0 && round % _trace == 0) {
      for (var i = 0; i < ids.length; i++) {
        final id = ids[i];
        if (s.isEliminated(id)) continue;
        final army = s.units.where((u) => u.ownerID == id && u.isCombatUnit).fold(0.0, (a, u) => a + AiView.strengthOf(u));
        final stands = [
          for (final o in ids)
            o == id ? '-' : s.isEliminated(o) ? 'x' : s.diplomacy.status(id, o).name[0].toUpperCase().replaceFirst('P', s.diplomacy.status(id, o) == DiplomaticStatus.pact ? 'N' : 'P'),
        ].join();
        stderr.writeln('  r$round #${i + 1} ${names[i]}: cities ${_cities(s, id)}, army ${army.round()}, $stands, ${_economy(s, id)}${_mind(notifier.centralPlayers.allRuleLogic[id])}');
      }
    }
    final now = {for (final e in s.diplomacy.relations.entries) e.key: e.value.status};
    for (final e in now.entries) {
      if ((relations[e.key] ?? s.diplomacy.defaultStatus) == e.value) continue;
      for (final id in ids) {
        if (e.key.contains(id)) slots[id]!.changes++;
      }
    }
    relations = now;
    for (final e in s.events.log) {
      if (!eventsSeen.add(e)) continue;
      final slot = slots[e.player];
      if (slot == null) continue;
      switch ((e.kind, e.phase)) {
        case (EventKind.drought, 'started'):
          slot.droughts++;
          slot.spoiled += e.amount;
          if (e.detail.startsWith('bought:')) slot.foodBought++;
        case (EventKind.plague, 'started'):
          slot.plagues++;
          slot.plagueHurt += e.amount;
        case (EventKind.flood, 'hit'):
          slot.floodHurt += e.amount;
        case (EventKind.meteor, 'struck'):
          slot.meteorHurt += e.amount;
          slot.meteorBuildings += int.tryParse(e.detail.replaceFirst('buildings:', '')) ?? 0;
        default:
      }
      if (e.kind != EventKind.find) continue;
      if (e.phase == 'started') slot.ruins++;
      if (e.phase == 'found') slot.ruinsTaken++;
    }
    final settlers = {for (final u in s.units) if (u.type == UnitType.settler) u.id: u.ownerID};
    settlerBorn.removeWhere((id, _) => !settlers.containsKey(id));
    for (final MapEntry(key: unit, value: owner) in settlers.entries) {
      final born = settlerBorn[unit] ??= round;
      final slot = slots[owner];
      if (slot == null) continue;
      slot.settlerRounds++;
      if (round - born > slot.settlerAge) slot.settlerAge = round - born;
    }
    for (final id in ids) {
      final slot = slots[id]!;
      final cities = _cities(s, id);
      if (cities > slot.peakCities) slot.peakCities = cities;
      if (s.isEliminated(id)) {
        slot.out ??= round;
        continue;
      }
      final side = Vision.sideOf(s, id);
      final known = Perception.of(s, id);
      final enemies = {
        for (final p in ids)
          if (!side.contains(p) && !s.isEliminated(p)) p,
      };
      final atWar = {for (final p in enemies) if (DiplomacyRules.atWar(s, id, p)) p};
      if (atWar.isNotEmpty) slot.war ??= round;
      if (slot.seenUnit == null && known.units.any((u) => enemies.contains(u.ownerID))) slot.seenUnit = round;
      final knownCities = {
        for (final b in known.buildings)
          if (b.type == BuildingType.cityCenter && enemies.contains(b.ownerID)) b.ownerID,
      };
      if (knownCities.isNotEmpty) slot.seenCity ??= round;
      if (atWar.isNotEmpty && !atWar.any(knownCities.contains)) slot.blindWar++;
    }
  }
  final end = c.read(gameStateProvider);
  final winners = end.isGameOver ? end.winnerIds : const <String>[];
  final result = {
    'seed': seed,
    'fog': fog,
    'players': players,
    'distance': radius == null ? distance.name : 'radius $radius',
    'gap': gap,
    'events': events.name,
    'sky': sky.name,
    'levels': names,
    'seesAll': seesAll,
    if (_layout.isNotEmpty) 'layout': '$_layout island ${_island > 0 ? _island : ids.length} inner $_inner water $_water',
    if (_boost.isNotEmpty) 'boost': _boost,
    if (_rich.isNotEmpty) 'rich': _rich,
    'trial': trial,
    if (_priceRanked.isNotEmpty) 'priceRanked': _priceRanked,
    if (_without.isNotEmpty) 'without': _without,
    if (_parts.isNotEmpty) 'parts': _parts,
    'end': end.turn,
    'winners': [for (final w in winners) ids.indexOf(w)],
    'seconds': (watch.elapsedMilliseconds / 1000).round(),
    'slots': [for (final id in ids) slots[id]!.toJson(end, id)],
  };
  c.dispose();
  return result;
}
