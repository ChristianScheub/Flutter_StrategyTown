import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/services/controlService/init_game_for_gui_service.dart'
    show PlayerConfig;
import 'package:riverpod/riverpod.dart';

/// Play one seat yourself against AI players from a terminal (or a script).
/// Reads one command per line from stdin and answers on stdout, so it can be
/// driven by hand or by appending lines to a file that is piped in with
/// `tail -f`.
///
///   dart run tool/play.dart --seed 3 --levels medium[,easy,...] [--distance near]
///
/// You are `human_player_1` and move first in every round. Type `help` for the
/// commands. Only what your units and buildings can see is shown.
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '1'));
  final levels = opt('levels', 'medium').split(',');
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'medium'));

  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  final init = c.read(initGameForGuiServiceProvider);
  init.initAITestGame(aiPlayerCount: 0, distance: distance); // sets the spawn distance
  init.initCustomGame(playerConfigs: [
    PlayerConfig.human('You', playerId: 'human_player_1'),
    for (var i = 0; i < levels.length; i++) PlayerConfig.ai('AI ${i + 1}', playerId: 'ai_player_${i + 1}'),
  ]);
  final notifier = c.read(gameStateProvider.notifier);
  const me = 'human_player_1';
  for (var i = 0; i < levels.length; i++) {
    final level = AiDifficulty.byName(levels[i]) ?? AiDifficulty.medium;
    final id = 'ai_player_${i + 1}';
    notifier.setAiPlayerProfile(id, level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, level.profile.handicap));
    }
  }
  if (c.read(gameStateProvider).currentPlayerId != me) {
    c.read(gameControllerProvider).switchToPlayer(me);
  }
  GameState st() => c.read(gameStateProvider);
  var logSeen = GameEventLog.entries.length;

  // Short names: u12 for units, b7 for buildings, stable for the whole game.
  final alias = <String, String>{};
  final byAlias = <String, String>{};
  var nextU = 1, nextB = 1;
  String nameOf(String id, {required bool unit}) => alias.putIfAbsent(id, () {
        final a = unit ? 'u${nextU++}' : 'b${nextB++}';
        byAlias[a] = id;
        return a;
      });
  String p(Position x) => '${x.x},${x.y}';
  String who(String id) => id == me ? 'you' : id.replaceFirst('ai_player_', 'ai');

  AiView view() => AiView(st(), me);

  void show() {
    final s = st();
    final v = view();
    final r = s.playerManager.getPlayer(me)?.resources;
    int a(ResourceType t) => r?.getAmount(t) ?? 0;
    print('round ${s.turn}  food ${a(ResourceType.food)} wood ${a(ResourceType.wood)} stone ${a(ResourceType.stone)} iron ${a(ResourceType.iron)}');
    final rel = s.diplomacy.relations.entries
        .where((e) => e.key.contains(me))
        .map((e) => '${e.key.split('|').where((x) => x != me).map(who).join()}:${e.value.status.name}')
        .join(' ');
    print('diplomacy: ${rel.isEmpty ? 'peace with all' : rel}');
    for (final pr in s.diplomacy.proposals.where((x) => x.to == me)) {
      print('  proposal from ${who(pr.from)}: ${pr.kind.name}');
    }
    print('your buildings:');
    for (final b in v.myBuildings) {
      final train = b is UnitTrainer ? ' trains ${(b as UnitTrainer).trainableUnits.map((t) => t.name).join('/')}' : '';
      print('  ${nameOf(b.id, unit: false)} ${b.type.name} L${b.level} @${p(b.position)} hp ${b.currentHealth}/${b.maxHealth}$train');
    }
    print('your units:');
    for (final u in v.myUnits) {
      print('  ${nameOf(u.id, unit: true)} ${u.type.name} @${p(u.position)} hp ${u.currentHealth}/${u.maxHealth} act ${u.actionsLeft}/${u.maxActions}');
    }
    final others = s.units.where((u) => u.ownerID != me && v.visible(u.position)).toList();
    final otherB = s.buildings.where((b) => b.ownerID != me && v.visible(b.position)).toList();
    print('seen: ${others.length} foreign units, ${otherB.length} foreign buildings');
    for (final u in others) {
      print('  ${who(u.ownerID)} ${u.type.name} @${p(u.position)} hp ${u.currentHealth}/${u.maxHealth}');
    }
    for (final b in otherB) {
      print('  ${who(b.ownerID)} ${b.type.name} L${b.level} @${p(b.position)} hp ${b.currentHealth}/${b.maxHealth}');
    }
  }

  void map(int cx, int cy, int r) {
    final s = st();
    final v = view();
    for (var y = cy - r; y <= cy + r; y++) {
      final row = StringBuffer('${y.toString().padLeft(4)} ');
      for (var x = cx - r; x <= cx + r; x++) {
        final pos = Position(x: x, y: y);
        if (!v.visible(pos)) {
          row.write(' ?');
          continue;
        }
        final u = s.units.where((u) => u.position == pos).firstOrNull;
        final b = s.buildings.where((b) => b.position == pos).firstOrNull;
        String ch;
        if (u != null) {
          ch = u.ownerID == me ? (u.isCombatUnit ? 'A' : 'W') : (u.isCombatUnit ? 'E' : 'e');
        } else if (b != null) {
          ch = b.type == BuildingType.cityCenter
              ? (b.ownerID == me ? 'C' : 'X')
              : (b.ownerID == me ? 'B' : 'Y');
        } else {
          ch = switch (s.map.getTile(pos).type) {
            TileType.grass => '.',
            TileType.water => '~',
            TileType.mountain => '^',
            TileType.forest => 'f',
          };
        }
        row.write(' $ch');
      }
      print(row);
    }
    print('     x from ${cx - r} to ${cx + r}. A/W your fighter/worker, C/B your city/building, '
        'E/e foreign fighter/worker, X/Y foreign city/building, ? not seen');
  }

  Unit? unitOf(String a) {
    final id = byAlias[a] ?? a;
    return st().units.where((u) => u.id == id).firstOrNull;
  }

  Building? buildingOf(String a) {
    final id = byAlias[a] ?? a;
    return st().buildings.where((b) => b.id == id).firstOrNull;
  }

  String result(ActionResult r) => r.ok ? 'ok' : 'failed: ${r.error?.name}';

  void events() {
    final lines = GameEventLog.entries.skip(logSeen).where((e) =>
        e.contains('KILLED') || e.contains('CAPTURED') || e.contains('DESTROYED') ||
        e.contains('declare') || e.contains('war') || e.contains('HIT'));
    final mine = lines.where((e) => e.contains(me) || e.contains('CAPTURED')).toList();
    for (final e in mine.take(40)) {
      print('  event: $e');
    }
    if (mine.length > 40) print('  ... ${mine.length - 40} more events');
    GameEventLog.entries.clear(); // the log is bounded: keep it short
    logSeen = 0;
  }

  void help() => print('''
commands (units/buildings by the short names from "show"):
  show                     resources, diplomacy, your units and buildings, what you see
  map X Y [R]              map around X,Y (radius R, default 8)
  move U X Y               move unit (one action per step)
  goto U X Y               walk towards X,Y as far as this round allows
  attack U X Y             attack the unit/building at X,Y
  found U                  settler founds a city
  build U TYPE             worker builds TYPE where it stands (farm, lumberCamp, mine, barracks, defensiveTower, wall, ...)
  buildat TYPE X Y         build TYPE at X,Y (next to your city)
  harvest U                worker harvests
  train B TYPE             building B trains unit TYPE
  upgrade B                upgrade building
  research B TECH          university B starts TECH
  techs                    list technologies you can research
  war P | propose P KIND | respond P yes/no   diplomacy (P = ai1, ai2 ...; KIND peace/pact/alliance)
  end [N]                  end the round (N rounds with no orders)
  quit''');

  print('You are "you" (human_player_1) against ${levels.length} AI: ${levels.join(', ')}. seed $seed. Type help.');
  show();
  for (var line = stdin.readLineSync(); line != null; line = stdin.readLineSync()) {
    final w = line.trim().split(RegExp(r'\s+'));
    if (w.isEmpty || w.first.isEmpty || w.first.startsWith('#')) continue;
    print('> ${line.trim()}');
    int n(int i) => int.parse(w[i]);
    try {
      switch (w.first) {
        case 'help':
          help();
        case 'show':
          show();
        case 'map':
          map(n(1), n(2), w.length > 3 ? n(3) : 8);
        case 'move':
          final u = unitOf(w[1]);
          print(u == null ? 'no such unit' : result(notifier.dispatch(MoveUnit(me, u.id, Position(x: n(2), y: n(3))))));
        case 'goto':
          final u = unitOf(w[1]);
          if (u == null) {
            print('no such unit');
            break;
          }
          final path = PathFinder.path(st(), u, Position(x: n(2), y: n(3)));
          if (path == null || path.length < 2) {
            print('no path');
            break;
          }
          final steps = path.length - 1 < u.actionsLeft ? path.length - 1 : u.actionsLeft;
          final to = path[steps];
          print('to ${p(to)}: ${result(notifier.dispatch(MoveUnit(me, u.id, to)))}');
        case 'attack':
          final u = unitOf(w[1]);
          print(u == null ? 'no such unit' : result(notifier.dispatch(Attack(me, u.id, Position(x: n(2), y: n(3))))));
          events();
        case 'found':
          final u = unitOf(w[1]);
          print(u == null ? 'no such unit' : result(notifier.dispatch(FoundCity(me, u.id))));
        case 'build':
          final u = unitOf(w[1]);
          final t = BuildingType.values.where((t) => t.name == w[2]).firstOrNull;
          print(u == null || t == null ? 'unknown unit or type' : result(notifier.dispatch(BuildWithUnit(me, u.id, t))));
        case 'buildat':
          final t = BuildingType.values.where((t) => t.name == w[1]).firstOrNull;
          print(t == null ? 'unknown type' : result(notifier.dispatch(BuildAt(me, t, Position(x: n(2), y: n(3))))));
        case 'harvest':
          final u = unitOf(w[1]);
          print(u == null ? 'no such unit' : result(notifier.dispatch(Harvest(me, u.id))));
        case 'train':
          final b = buildingOf(w[1]);
          final t = UnitType.values.where((t) => t.name == w[2]).firstOrNull;
          print(b == null || t == null ? 'unknown building or type' : result(notifier.dispatch(TrainUnit(me, b.id, t))));
        case 'upgrade':
          final b = buildingOf(w[1]);
          print(b == null ? 'no such building' : result(notifier.dispatch(UpgradeBuilding(me, b.id))));
        case 'research':
          final b = buildingOf(w[1]);
          print(b == null ? 'no such building' : result(notifier.dispatch(StartResearch(me, b.id, w[2]))));
        case 'techs':
          final s = st();
          final open = ResearchRules.available(s, me).map((t) => '${t.id}(${t.turns}r ${t.cost.entries.map((e) => '${e.value} ${e.key.name}').join(' ')})');
          print('available: ${open.join(', ')}');
        case 'war':
          print(result(notifier.dispatch(DeclareWar(me, 'ai_player_${w[1].replaceFirst('ai', '')}'))));
        case 'propose':
          final kind = ProposalKind.values.firstWhere((k) => k.name == w[2]);
          print(result(notifier.dispatch(Propose(me, 'ai_player_${w[1].replaceFirst('ai', '')}', kind))));
        case 'respond':
          print(result(notifier.dispatch(Respond(me, 'ai_player_${w[1].replaceFirst('ai', '')}', w[2] == 'yes'))));
        case 'end':
          final rounds = w.length > 1 ? n(1) : 1;
          for (var i = 0; i < rounds && !st().isGameOver; i++) {
            c.read(gameControllerProvider).endTurn();
            if (st().currentPlayerId != me && st().playerManager.hasPlayer(me)) {
              c.read(gameControllerProvider).switchToPlayer(me);
            }
          }
          events();
          if (st().isGameOver || st().isEliminated(me)) {
            print('GAME OVER at round ${st().turn}: ${st().isEliminated(me) ? 'you are out' : 'winner ${st().activePlayerIds.map(who).join(', ')}'}');
          }
          show();
        case 'save':
          File(w[1]).writeAsStringSync(jsonEncode(st().toJson()));
          print('saved');
        case 'mark':
          print('#mark ${w.skip(1).join(' ')}');
        case 'quit':
          exit(0);
        default:
          print('unknown command, type help');
      }
    } catch (e) {
      print('error: $e');
    }
  }
}
