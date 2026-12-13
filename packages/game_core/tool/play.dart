import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/defence_module.dart';
import 'package:game_core/src/agents/rule_based/economy_module.dart';
import 'package:game_core/src/agents/rule_based/expansion_module.dart';
import 'package:game_core/src/agents/rule_based/front_builder.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'package:game_core/src/agents/rule_based/research_module.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:game_core/src/agents/rule_based/upgrade_module.dart';
import 'package:game_core/src/services/controlService/init_game_for_gui_service.dart'
    show PlayerConfig;
import 'package:riverpod/riverpod.dart';

/// Play one seat yourself against AI players from a terminal (or a script).
/// Reads one command per line from stdin and answers on stdout, so it can be
/// driven by hand or by appending lines to a file that is piped in with
/// `tail -f`.
///
///   dart run tool/play.dart --seed 3 --levels medium[,easy,...] [--distance near] [--fog]
///
/// You are `human_player_1` and move first in every round. Type `help` for the
/// commands. Only what your units and buildings can see is shown.
///
/// `--assist` hands your economy to the Medium logic (building, research,
/// training, upgrades, with Medium's head start) and leaves you the strategy:
/// diplomacy and standing orders for the army (`order ...`). `--log FILE`
/// appends one line per round about every player, for looking at a game later.
/// `--brief` shows the short summary after each round instead of everything.
/// `--assist-level L` runs the assisted economy with the logic of level L.
/// `--humans N` seats N players (human_player_1..N, called p1..pN); `as K`
/// switches the seat the following commands are for (default 1). Every seat
/// moves in each round before the AI players.
void main(List<String> args) {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final seed = int.parse(opt('seed', '1'));
  final levels = opt('levels', 'medium').split(',');
  final distance = StartDistance.values.firstWhere((d) => d.name == opt('distance', 'medium'));
  final assist = args.contains('--assist');
  final brief = args.contains('--brief');
  final logFile = opt('log', '');
  // `--trace FILE`: one JSON line per round with everything worth analysing.
  final traceFile = opt('trace', '');
  final humans = int.parse(opt('humans', '1'));
  final seats = [for (var k = 1; k <= humans; k++) 'human_player_$k'];

  TurnOrchestrator.verbose = false;
  GameEventLog.enabled = true;
  GameEventLog.echo = false;
  GameEventLog.includeMoves = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  final init = c.read(initGameForGuiServiceProvider);
  init.initAITestGame(aiPlayerCount: 0, distance: distance, worldStyle: args.contains('--classic') ? WorldStyle.classic : WorldStyle.realistic); // sets the spawn distance
  init.initCustomGame(playerConfigs: [
    for (var k = 1; k <= humans; k++) PlayerConfig.human(k == 1 ? 'You' : 'Player $k', playerId: 'human_player_$k'),
    for (var i = 0; i < levels.length; i++) PlayerConfig.ai('AI ${i + 1}', playerId: 'ai_player_${i + 1}'),
  ]);
  final notifier = c.read(gameStateProvider.notifier);
  notifier.setCityGap(int.parse(opt('gap', '0'))); // `--gap N`: least distance between two city centres
  var me = 'human_player_1';
  for (var i = 0; i < levels.length; i++) {
    final level = AiDifficulty.byName(levels[i]) ?? AiDifficulty.medium;
    final id = 'ai_player_${i + 1}';
    notifier.setAiPlayerProfile(id, level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, level.profile.handicap));
    }
  }
  // `--fog`: fog of war (the computer players then know only what they see).
  if (args.contains('--fog')) notifier.setFogOfWar(true);
  // `--deep`: deep diplomacy (opinions, reputation, deals; see `opinion` and `propose`).
  if (args.contains('--deep')) notifier.setDiplomacyDeep(true);
  // `--trial`: the computer players play the improvements still on trial (AiExperiment.fogTrial).
  AiExperiment.fogTrial
    ..clear()
    ..addAll([if (args.contains('--trial')) for (var i = 0; i < levels.length; i++) 'ai_player_${i + 1}']);
  // With --assist the economy plays like Medium, so it gets Medium's head start too.
  if (assist) {
    for (final h in seats) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), h, AiLevels.headStartWithSight));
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

  /// ' Veteran xp 9 (15 to Elite)' for a fighter with a rank or experience.
  String rankText(Unit u) {
    if (!VeteranRules.canRank(u) || VeteranRules.xpOf(u) == 0) return '';
    final left = VeteranRules.xpToNext(u);
    return ' ${VeteranRules.rankOf(u).label} xp ${VeteranRules.xpOf(u)}${left == null ? '' : ' ($left to ${VeteranRules.rankOf(u).next!.label})'}';
  }
  String who(String id) => id == me
      ? 'you'
      : id.startsWith('human_player_')
          ? 'p${id.substring(13)}'
          : id.replaceFirst('ai_player_', 'ai');
  // Names in the log do not depend on the seat that is playing.
  String logName(String id) => humans == 1 && id == 'human_player_1'
      ? 'you'
      : id.startsWith('human_player_')
          ? 'p${id.substring(13)}'
          : id.replaceFirst('ai_player_', 'ai');
  String idOf(String name) =>
      name.startsWith('p') ? 'human_player_${name.substring(1)}' : 'ai_player_${name.replaceFirst('ai', '')}';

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
      print('  proposal from ${who(pr.from)}: ${pr.kind.name}${pr.terms == null || pr.terms!.isEmpty ? '' : ' ${jsonEncode(pr.terms!.toJson())}'}');
    }
    print('your buildings:');
    for (final b in v.myBuildings) {
      final train = b is UnitTrainer ? ' trains ${(b as UnitTrainer).trainableUnits.map((t) => t.name).join('/')}' : '';
      print('  ${nameOf(b.id, unit: false)} ${b.type.name} L${b.level} @${p(b.position)} hp ${b.currentHealth}/${b.maxHealth}$train');
    }
    print('your units:');
    for (final u in v.myUnits) {
      print('  ${nameOf(u.id, unit: true)} ${u.type.name} @${p(u.position)} hp ${u.currentHealth}/${u.maxHealth} act ${u.actionsLeft}/${u.maxActions}${rankText(u)}');
    }
    final ranks = VeteranRules.armyRanks(s, me);
    if (ranks.total.total > 0) {
      print('army ranks: ${ranks.total.recruits} Recruit, ${ranks.total.veterans} Veteran, ${ranks.total.elites} Elite');
    }
    final others = s.units.where((u) => u.ownerID != me && v.visible(u.position)).toList();
    final otherB = s.buildings.where((b) => b.ownerID != me && v.visible(b.position)).toList();
    print('seen: ${others.length} foreign units, ${otherB.length} foreign buildings');
    for (final u in others) {
      print('  ${who(u.ownerID)} ${u.type.name} @${p(u.position)} hp ${u.currentHealth}/${u.maxHealth}${VeteranRules.canRank(u) && VeteranRules.xpOf(u) >= VeteranRules.veteranXp ? ' ${VeteranRules.rankOf(u).label}' : ''}');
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

  var traceSeen = 0;
  final assistPlans = <String, AiPlan>{};
  // The events of the last rounds played, kept so that every seat can see them.
  var lastEvents = <String>[];
  void events({bool fresh = true}) {
    if (fresh) {
      lastEvents = GameEventLog.entries.skip(logSeen).where((e) =>
          e.contains('KILLED') || e.contains('STARVED') || e.contains('CAPTURED') || e.contains('DESTROYED') ||
          e.contains('declare') || e.contains('war') || e.contains('HIT')).toList();
    }
    final lines = lastEvents;
    final mine = lines.where((e) => e.contains(me) || e.contains('CAPTURED')).toList();
    final keep = brief ? 6 : 40;
    for (final e in mine.take(keep)) {
      print('  event: $e');
    }
    if (mine.length > keep) print('  ... ${mine.length - keep} more events');
    if (!fresh) return;
    GameEventLog.entries.clear(); // the log is bounded: keep it short
    logSeen = 0;
    traceSeen = 0;
  }

  // ---- assist: economy by the Medium logic, army by standing orders ----------
  final memories = {for (final h in seats) h: AiMemory()};
  final orders = {for (final h in seats) h: 'defend'};
  final orderAts = <String, Position?>{};
  // `--assist-level L` runs the economy with the logic of level L (default medium).
  final assistProfile = (AiDifficulty.byName(opt('assist-level', 'medium')) ?? AiDifficulty.medium).profile;

  void runAssist() {
    final assistMemory = memories[me]!;
    final order = orders[me]!;
    final orderAt = orderAts[me];
    final session = AgentSession(st(), me);
    final plan = AiPlan.decide(AiView(session.state, me), assistMemory, assistProfile);
    assistPlans[me] = plan;
    ResearchModule(session, assistMemory, plan).run();
    DefenceModule(session, assistMemory, plan).run();
    TrainingModule(session, plan, assistMemory).run();
    ExpansionModule(session, assistMemory).run();
    EconomyModule(session, assistMemory, plan).run();
    UpgradeModule(session, plan).run();
    // Commanders build barracks, architects towers at the front.
    FrontBuilder(session, plan, skip: assistMemory.homeBusy).run();
    // The army follows the standing order.
    final v = AiView(session.state, me);
    final scan = MapScan(session.state);
    final foes = session.state.units
        .where((u) => u.ownerID != me && u.isCombatUnit && DiplomacyRules.atWar(session.state, me, u.ownerID))
        .toList();
    final foeBuildings = session.state.buildings
        .where((b) => b.ownerID != me && DiplomacyRules.atWar(session.state, me, b.ownerID))
        .toList();
    for (final id in v.army.map((u) => u.id).toList()) {
      final unit = session.state.units.where((u) => u.id == id).firstOrNull;
      if (unit == null || !unit.canAct || unit.type == UnitType.commander) continue;
      final cap = unit.combatCapability;
      if (cap == null) continue;
      final reach = unit.actionsLeft - 1 + cap.attackRange;
      final home = v.nearestCity(unit.position)?.position;
      // Fight whatever enemy is in reach (when defending: only near home).
      bool inScope(Position p) => order != 'defend' || home == null || p.manhattanDistance(home) <= 8;
      Position? target;
      var best = 1 << 30;
      for (final e in foes) {
        final d = e.position.manhattanDistance(unit.position);
        if (d <= reach && inScope(e.position) && e.currentHealth < best) {
          best = e.currentHealth;
          target = e.position;
        }
      }
      if (target == null && order == 'attack') {
        for (final b in foeBuildings) {
          if (b.position.manhattanDistance(unit.position) <= reach) {
            target = b.position;
            break;
          }
        }
      }
      if (target != null) {
        final stand = scan.tileToAttackFrom(unit, target, cap.attackRange);
        if (stand != null && (stand == unit.position || session.move(unit.id, stand))) {
          session.attack(unit.id, target);
          continue;
        }
      }
      final goal = order == 'attack' ? orderAt : (order == 'defend' ? home : null);
      if (goal == null || goal.manhattanDistance(unit.position) <= (order == 'defend' ? 2 : 0)) continue;
      final step = scan.stepToward(unit, goal);
      if (step != null) session.move(unit.id, step);
    }
    notifier.updateState(session.state);
  }

  final killRe = RegExp(r'KILLED (\w+) \((-?\d+),(-?\d+)\) of (\S+) \(by (\S+)\)');
  final captureRe = RegExp(r'CAPTURED (\w+) \((-?\d+),(-?\d+)\) (\S+) -> (\S+)');
  void traceRound() {
    if (traceFile.isEmpty) return;
    final s = st();
    final fresh = GameEventLog.entries.skip(traceSeen).toList();
    traceSeen = GameEventLog.entries.length;
    final kills = <String, int>{};
    final captures = <Map<String, Object>>[];
    final destroyed = <String, int>{};
    for (final e in fresh) {
      final k = killRe.firstMatch(e);
      if (k != null && k.group(4) != k.group(5)) {
        final key = '${logName(k.group(5)!)}>${logName(k.group(4)!)}';
        kills[key] = (kills[key] ?? 0) + 1;
        continue;
      }
      final c = captureRe.firstMatch(e);
      if (c != null) {
        captures.add({
          'type': c.group(1)!,
          'at': '${c.group(2)},${c.group(3)}',
          'from': logName(c.group(4)!),
          'to': logName(c.group(5)!),
        });
        continue;
      }
      if (e.contains('DESTROYED')) {
        final owner = RegExp(r'of (\S+)').firstMatch(e)?.group(1);
        if (owner != null) destroyed[logName(owner)] = (destroyed[logName(owner)] ?? 0) + 1;
      }
    }
    final agents = notifier.ruleAgents;
    final players = <String, Object>{};
    for (final id in s.playerManager.playerIds) {
      final units = s.units.where((u) => u.ownerID == id).toList();
      final byType = <String, int>{};
      for (final u in units) {
        byType[u.type.name] = (byType[u.type.name] ?? 0) + 1;
      }
      final own = s.buildings.where((b) => b.ownerID == id).toList();
      final towers = own.where((b) => b.type == BuildingType.defensiveTower).toList();
      final r = s.playerManager.getPlayer(id)?.resources;
      final agent = agents[id];
      final plan = agent?.lastPlan ?? assistPlans[id];
      players[logName(id)] = {
        'out': s.isEliminated(id),
        'cities': [for (final b in own.where((b) => b.type == BuildingType.cityCenter)) '${b.position.x},${b.position.y}'],
        'army': units.where((u) => u.isCombatUnit).length,
        'units': byType,
        'buildings': own.length,
        'towers': towers.length,
        'towerMaxLevel': towers.fold(0, (m, b) => b.level > m ? b.level : m),
        'walls': own.where((b) => b.type == BuildingType.wall).length,
        'library': own.where((b) => b.type == BuildingType.library).map((b) => '${b.position.x},${b.position.y}').firstOrNull,
        'techs': s.researchOf(id).completed.length,
        if (s.researchOf(id).mastery.isNotEmpty) 'mastery': {for (final e in s.researchOf(id).mastery.entries) e.key.name: e.value},
        'res': {for (final t in ResourceType.values) t.name: r?.getAmount(t) ?? 0},
        if (plan != null) ...{
          'phase': plan.phase.name,
          'posture': plan.posture.name,
          'threat': double.parse(plan.threat.level.toStringAsFixed(2)),
          'threatWhy': plan.threat.reasons,
          'attackReady': plan.attackReady,
          'target': plan.targetOwner == null ? null : logName(plan.targetOwner!),
          'campaign': plan.campaignTarget == null ? null : '${plan.campaignTarget!.x},${plan.campaignTarget!.y}',
          'armyTarget': plan.armyTarget,
          'citiesTarget': plan.citiesTarget,
          'wantsExpansion': plan.wantsExpansion,
          'doorstep': plan.doorstep,
        },
        if (agent?.memory.doctrine != null) 'doctrine': agent!.memory.doctrine!.name,
        if (orders.containsKey(id)) 'order': '${orders[id]}${orderAts[id] == null ? '' : ' ${p(orderAts[id]!)}'}',
      };
    }
    final rel = {
      for (final e in s.diplomacy.relations.entries)
        if (e.value.status != DiplomaticStatus.peace) e.key.split('|').map(logName).join('-'): e.value.status.name,
    };
    File(traceFile).writeAsStringSync(
        '${jsonEncode({'round': s.turn, 'players': players, 'diplomacy': rel, 'kills': kills, 'captures': captures, 'destroyed': destroyed})}\n',
        mode: FileMode.append);
  }

  void logRound() {
    traceRound();
    if (logFile.isEmpty) return;
    final s = st();
    final parts = <String>[];
    for (final id in s.playerManager.playerIds) {
      final cities = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
      final army = s.units.where((u) => u.ownerID == id && u.isCombatUnit).length;
      final techs = s.researchOf(id).completed.length;
      final lib = s.buildings.any((b) => b.ownerID == id && b.type == BuildingType.library) ? 'L' : '-';
      final towers = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower).length;
      final phase = notifier.aiPhases[id];
      final doctrine = notifier.aiDoctrines[id];
      parts.add('${logName(id)}:${cities}c/${army}a/${techs}t/$towers' 'T$lib${s.isEliminated(id) ? '/out' : ''}'
          '${phase == null ? '' : '[$phase${doctrine == null ? '' : '/$doctrine'}]'}');
    }
    final rel = s.diplomacy.relations.entries
        .where((e) => e.value.status != DiplomaticStatus.peace)
        .map((e) => '${e.key.split('|').map(logName).join('-')}=${e.value.status.name}')
        .join(' ');
    File(logFile).writeAsStringSync('round ${s.turn} ${parts.join(' ')} | $rel\n', mode: FileMode.append);
  }

  void briefShow() {
    final s = st();
    if (s.isEliminated(me)) print('YOU ARE OUT (round ${s.turn})');
    if (s.isGameOver) print('GAME OVER at round ${s.turn}: winner ${s.activePlayerIds.map(who).join(', ')}');
    final v = view();
    final r = s.playerManager.getPlayer(me)?.resources;
    int a(ResourceType t) => r?.getAmount(t) ?? 0;
    final rel = s.playerManager.playerIds
        .where((id) => id != me && !s.isEliminated(id))
        .map((id) => '${who(id)}:${s.diplomacy.status(me, id).name}')
        .join(' ');
    final counts = <String, int>{};
    for (final u in v.myUnits) {
      counts[u.type.name] = (counts[u.type.name] ?? 0) + 1;
    }
    final cities = v.myBuildings.where((b) => b.type == BuildingType.cityCenter).map((b) => p(b.position)).join(' ');
    print('round ${s.turn} food ${a(ResourceType.food)} wood ${a(ResourceType.wood)} stone ${a(ResourceType.stone)} iron ${a(ResourceType.iron)} techs ${s.researchOf(me).completed.length}');
    print('diplomacy: $rel');
    for (final pr in s.diplomacy.proposals.where((x) => x.to == me)) {
      print('  proposal from ${who(pr.from)}: ${pr.kind.name}${pr.terms == null || pr.terms!.isEmpty ? '' : ' ${jsonEncode(pr.terms!.toJson())}'}');
    }
    print('your cities: $cities');
    print('your units: ${counts.entries.map((e) => '${e.key} ${e.value}').join(', ')}');
    print('order: ${orders[me]}${orderAts[me] == null ? '' : ' ${p(orderAts[me]!)}'}');
    for (final id in s.playerManager.playerIds.where((id) => id != me && !s.isEliminated(id))) {
      final seenUnits = s.units.where((u) => u.ownerID == id && u.isCombatUnit && v.visible(u.position)).toList();
      final seenCities = s.buildings
          .where((b) => b.ownerID == id && b.type == BuildingType.cityCenter && v.visible(b.position))
          .map((b) => p(b.position))
          .join(' ');
      final near = seenUnits.where((u) {
        final c = v.nearestCity(u.position);
        return c != null && c.position.manhattanDistance(u.position) <= 6;
      }).length;
      final lib = s.buildings
          .where((b) => b.ownerID == id && b.type == BuildingType.library && v.visible(b.position))
          .map((b) => p(b.position))
          .join(' ');
      final towers = s.buildings
          .where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower && v.visible(b.position))
          .length;
      print('${who(id)}: ${seenUnits.length} fighters seen ($near near your cities); cities seen: ${seenCities.isEmpty ? '-' : seenCities}'
          '; towers seen $towers${lib.isEmpty ? '' : '; library at $lib'}');
    }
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
  mastery                  the lines of military mastery: level, cap, next cost, duration, why not
  buy LINE                 buy the next level of a line (infantry, ranged, cavalry, siege, fortification)
  gift LINE                use a free level of a new era on a line
  war P | propose P KIND | respond P yes/no   diplomacy (P = ai1, ai2 ..., p1, p2 ...; KIND peace/pact/alliance)
  propose P KIND {JSON}    with --deep: terms besides (or, with KIND deal, instead of) a treaty, e.g.
                           {"give":{"wood":100},"get":{"stone":50}} pays once (up to 300 a resource);
                           {"trade":{"give":"wood","giveAmount":20,"get":"food","getAmount":20},"rounds":20},
                           {"sight":true,"rounds":20} or {"guarantee":true,"rounds":20} run for some rounds;
                           {"tech":{"get":"gunpowder"},"give":{"wood":3000}} buys a technology (or "give": you sell
                           one), at once; only one the other has and you lack, of your era or an earlier one
  opinion                  with --deep: what each player thinks of you and why, and your running deals
  enddeal P                end your running deals with P early
  brief                    short summary
  order attack X Y | order defend | order hold   standing order for the army (with --assist)
  end [N]                  end the round (N rounds with no orders)
  quit''');

  print(humans == 1
      ? 'You are "you" (human_player_1) against ${levels.length} AI: ${levels.join(', ')}. seed $seed. Type help.'
      : '$humans seats p1..p$humans (switch with "as K") and ${levels.length} AI: ${levels.join(', ')}. seed $seed. Type help.');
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
          if (u != null) {
            // The fight preview: every contribution as a line.
            final target = CombatRules.targetAt(st(), u, Position(x: n(2), y: n(3)));
            if (target != null && u.isCombatUnit) {
              final b = CombatSystem.breakdown(st(), u, target);
              print('  preview: ${b.lines.map((l) => l.toString()).join(', ')} => ${b.damage} damage (hp ${target.currentHealth})');
            }
          }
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
          final era = EraRules.eraOf(s, me);
          final visible = EraRules.visibleRivals(s, me);
          final open = ResearchRules.available(s, me).map((t) {
            final turns = ResearchRules.turnsFor(s, me, t, visibleRivals: visible);
            final help = switch (EraRules.catchUpOf(s, me, t.id, visible: visible)) {
              CatchUp.ally => ' ally knows it',
              CatchUp.rival => ' a rival knows it',
              CatchUp.none => '',
            };
            return '${t.id}[${EraRules.romanOf(t.era)}](${turns}r${turns == t.turns ? '' : ' of ${t.turns}'} ${t.cost.entries.map((e) => '${e.value} ${e.key.name}').join(' ')}$help)';
          });
          print('era ${EraRules.romanOf(era)} ${EraRules.nameOf(era)}; available: ${open.join(', ')}');
        case 'mastery':
          final s = st();
          final r = s.researchOf(me);
          print('era ${EraRules.romanOf(EraRules.eraOf(s, me))}; free levels to choose: ${r.giftsPending}'
              '${r.giftsPending > 0 ? ' (gift LINE; open: ${MasteryRules.giftLines(s, me).map((l) => l.name).join(', ')})' : ''}');
          for (final m in MasteryRules.overview(s, me)) {
            final next = m.nextLevel == null
                ? ''
                : ' next L${m.nextLevel}: ${m.nextCost.entries.map((e) => '${e.value} ${e.key.name}').join(' ')}, ${m.nextTurns ?? MasteryRules.baseTurnsOf(m.nextLevel!)} rounds (${m.effectText})';
            final running = m.running == null ? '' : ' [researching L${m.running!.level}, ${m.running!.turnsLeft} rounds left]';
            print('  ${m.line.name.padRight(14)} L${m.level} (era cap ${m.eraCap}, last 30)$next$running${m.reason == null ? '' : ' -- ${m.reason}'}');
          }
        case 'buy':
          print(result(notifier.dispatch(BuyMastery(me, w[1]))));
        case 'gift':
          print(result(notifier.dispatch(ChooseEraGift(me, w[1]))));
        case 'war':
          print(result(notifier.dispatch(DeclareWar(me, idOf(w[1])))));
        case 'propose':
          final kind = ProposalKind.values.firstWhere((k) => k.name == w[2]);
          // Deep diplomacy: the terms follow as JSON (see `help`).
          final at = line.indexOf('{');
          final terms = at < 0 ? null : DealTerms.fromJson(jsonDecode(line.substring(at)) as Map<String, dynamic>);
          print(result(notifier.dispatch(Propose(me, idOf(w[1]), kind, terms))));
        case 'opinion':
          final s = st();
          for (final other in s.playerManager.playerIds) {
            if (other == me || s.isEliminated(other)) continue;
            final o = DiplomacyOpinion.of(s, other, me);
            print('${who(other)} thinks of you: ${o.value.round()} (${o.word})'
                '${o.factors.isEmpty ? '' : ': ${o.factors.map((f) => '${f.label} ${f.value.round()}').join(', ')}'}');
          }
          for (final d in s.diplomacy.deals.where((d) => d.involves(me))) {
            final mine = d.a == me ? d.terms : d.terms.mirrored;
            print('deal with ${who(d.otherOf(me))}, ${d.roundsLeft(s.turn)} rounds left: ${jsonEncode(mine.toJson())}');
          }
        case 'enddeal':
          print(result(notifier.dispatch(EndDeal(me, idOf(w[1])))));
        case 'respond':
          print(result(notifier.dispatch(Respond(me, idOf(w[1]), w[2] == 'yes'))));
        case 'end':
          final rounds = w.length > 1 ? n(1) : 1;
          for (var i = 0; i < rounds && !st().isGameOver; i++) {
            final seat = me;
            for (final h in seats) {
              me = h;
              if (assist && st().playerManager.hasPlayer(h) && !st().isEliminated(h)) runAssist();
            }
            me = seat;
            c.read(gameControllerProvider).endTurn();
            logRound();
            if (st().currentPlayerId != me && st().playerManager.hasPlayer(me)) {
              c.read(gameControllerProvider).switchToPlayer(me);
            }
          }
          events();
          if (st().isGameOver || st().isEliminated(me)) {
            print('GAME OVER at round ${st().turn}: ${st().isEliminated(me) ? 'you are out' : 'winner ${st().activePlayerIds.map(who).join(', ')}'}');
          }
          brief ? briefShow() : show();
        case 'brief':
          briefShow();
        case 'events':
          events(fresh: false);
        case 'as':
          final k = n(1);
          if (k < 1 || k > humans) {
            print('no such seat');
            break;
          }
          me = 'human_player_$k';
          print('seat p$k');
        case 'spy':
          // For analysing a game afterwards (sees everything): where player P's
          // fighters stand relative to its library and cities, and who threatens them.
          final s = st();
          final id = idOf(w[1]);
          final lib = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library).firstOrNull;
          final mine = s.units.where((u) => u.ownerID == id && u.isCombatUnit).toList();
          final foes = s.units.where((u) => u.ownerID == me && u.isCombatUnit).toList();
          print('spy ${w[1]}: phase ${notifier.aiPhases[id]} fighters ${mine.length}; my fighters ${foes.length}');
          if (lib != null) {
            int near(List<Unit> us, int r) => us.where((u) => u.position.manhattanDistance(lib.position) <= r).length;
            print('  library @${p(lib.position)} L${lib.level}: own fighters within 2/5/10: ${near(mine, 2)}/${near(mine, 5)}/${near(mine, 10)}; '
                'enemy within 2/5/10: ${near(foes, 2)}/${near(foes, 5)}/${near(foes, 10)}; walls around: '
                '${s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.wall && b.position.manhattanDistance(lib.position) <= 1).length}; '
                'towers within 2: ${s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.defensiveTower && b.position.manhattanDistance(lib.position) <= 2).length}');
          }
          for (final c in s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter)) {
            int near(List<Unit> us) => us.where((u) => u.position.manhattanDistance(c.position) <= 6).length;
            print('  city @${p(c.position)}: own fighters within 6: ${near(mine)}, enemy within 6: ${near(foes)}');
          }
        case 'order':
          orders[me] = w[1];
          orderAts[me] = w[1] == 'attack' ? Position(x: n(2), y: n(3)) : null;
          print('order: ${w[1]}');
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
