import 'dart:async';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:game_ai/internals.dart';

/// Measures the standing armies of a Europe 2020 game: how many fighters of each country have not moved or fought for
/// [_idle] rounds, how many countries are at war, how high the stacks are and how many of the idle fighters are boxed in
/// (no tile at all can be walked to from where they stand, e.g. a tile of their own enclosed by a neighbour at peace). Played as `europe_prof.dart` plays it.
///
///   SEED (1), ROUNDS (130), FROM (60), EVERY (10), IDLE (10), LEVEL (hardRules), SIDE (hardRules), FOG (false),
///   FACTION (DEU), DETAIL (false: a line per country too), OFF (parts of `AiExperiment` to switch off, joined by '+').
///   The line `agent time` sums the computer turns of the rounds 81-130.
const _seed = int.fromEnvironment('SEED', defaultValue: 1);
const _rounds = int.fromEnvironment('ROUNDS', defaultValue: 130);
const _from = int.fromEnvironment('FROM', defaultValue: 60);
const _every = int.fromEnvironment('EVERY', defaultValue: 10);
const _idle = int.fromEnvironment('IDLE', defaultValue: 10);
const _level = String.fromEnvironment('LEVEL', defaultValue: 'hardRules');
const _side = String.fromEnvironment('SIDE', defaultValue: 'hardRules');
const _fog = bool.fromEnvironment('FOG', defaultValue: false);
const _faction = String.fromEnvironment('FACTION', defaultValue: 'DEU');
const _detail = bool.fromEnvironment('DETAIL', defaultValue: false);
const _off = String.fromEnvironment('OFF');

final _root = Zone.root;
void _out(String text) => _root.print(text);

Future<void> main() async {
  CentralAi.install();
  await runZonedGuarded(_run, (error, stack) => _out('FAILED: $error\n$stack'),
      zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) {}));
}

bool _fighter(Unit u) => u.isCombatUnit && u.type != UnitType.commander;

Future<void> _run() async {
  AiExperiment.off.addAll(_off.split('+').where((p) => p.isNotEmpty));
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(_seed);
  final c = ProviderContainer();
  final outcome =
      c.read(gameStarterProvider).startNow(europe2020, GameSetup(levels: [_level], fogOfWar: _fog), faction: _faction);
  if (outcome is! GameStarted) return _out('start FAILED');
  final notifier = c.read(gameStateProvider.notifier);
  final human = c.read(gameStateProvider).playerManager.humanPlayers.single.id;
  final profile = _side.isEmpty ? null : AiSeat.resolve(_side)?.profile;
  final orch = CentralPlayers();
  final lastActive = <String, int>{};
  final watch = Stopwatch();
  _out('Europe 2020, seed $_seed, computers $_level, human side ${_side.isEmpty ? 'idle' : _side}, fog $_fog, '
      'idle = no move and no attack for $_idle rounds');
  _out('round countries atWar pactsOrAllies fighters idle idle% idleAtPeace% maxStack stacks>=20 wars declared boxedIn');
  for (var t = 1; t <= _rounds; t++) {
    var s = c.read(gameStateProvider);
    if (s.isGameOver) {
      _out('game over after round ${t - 1}');
      break;
    }
    final turn = s.turn;
    final before = {for (final u in s.units) if (_fighter(u)) u.id: u.position};
    for (final u in s.units) {
      if (_fighter(u)) lastActive.putIfAbsent(u.id, () => turn);
    }
    void look(GameState now) {
      for (final u in now.units) {
        if (!_fighter(u)) continue;
        final from = before[u.id];
        if (from != null && (from != u.position || u.actionsLeft < u.maxActions)) lastActive[u.id] = turn;
      }
    }

    if (profile != null) {
      s = orch.playPlayer(s, human, profile: profile);
      notifier.updateState(s);
      look(s);
    }
    var last = s;
    if (t > 80) watch.start();
    for (final step in orch.runAiPlayersSteps(s)) {
      last = step;
      look(step);
    }
    watch.stop();
    final next = TurnService.finishRound(last, recordRound: true);
    notifier.updateState(next);
    await Future<void>.delayed(Duration.zero);
    if (t < _from || (t - _from) % _every != 0) continue;

    final alive = next.activePlayerIds.toList();
    var fighters = 0, idle = 0, peaceFighters = 0, peaceIdle = 0, warCountries = 0, bound = 0;
    final stacks = <Position, int>{};
    var boxed = 0;
    // Whether a unit can walk anywhere at all, asked once per owner, tile and domain.
    final stuck = <(String, Position, bool, bool), bool>{};
    bool boxedIn(Unit u) => stuck[(u.ownerID, u.position, u.isNaval, u.isAir)] ??=
        !u.isAir && PathFinder.reachable(next, u.copyWith(actionsLeft: u.maxActions), u.maxActions).keys.every((p) => p == u.position);
    final lines = <String>[];
    for (final id in alive) {
      final wars = alive.where((o) => o != id && DiplomacyRules.atWar(next, id, o)).length;
      final pacts = alive
          .where((o) =>
              o != id &&
              (next.diplomacy.status(id, o) == DiplomaticStatus.pact ||
                  next.diplomacy.status(id, o) == DiplomaticStatus.alliance))
          .length;
      if (wars > 0) warCountries++;
      if (pacts > 0) bound++;
      var mine = 0, lazy = 0, top = 0;
      final own = <Position, int>{};
      for (final u in next.units) {
        if (u.ownerID != id || !_fighter(u)) continue;
        mine++;
        if (turn - (lastActive[u.id] ?? turn) >= _idle) {
          lazy++;
          if (boxedIn(u)) boxed++;
        }
        final n = own[u.position] = (own[u.position] ?? 0) + 1;
        stacks[u.position] = (stacks[u.position] ?? 0) + 1;
        if (n > top) top = n;
      }
      fighters += mine;
      idle += lazy;
      if (wars == 0) {
        peaceFighters += mine;
        peaceIdle += lazy;
      }
      final r = next.getPlayerResources(id);
      lines.add('    ${id.padRight(5)} wars $wars pacts $pacts fighters $mine idle $lazy maxStack $top '
          'cities ${next.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length} '
          'food ${r.getAmount(ResourceType.food)} wood ${r.getAmount(ResourceType.wood)}');
    }
    final top = stacks.values.fold(0, (a, b) => a > b ? a : b);
    final wars = next.diplomacy.relations.values.where((r) => r.status == DiplomaticStatus.war).length;
    final declared = next.diplomacy.incidents.where((i) => i.kind == IncidentKind.warDeclared).length;
    String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).round()}';
    _out('${'$t'.padLeft(5)} ${'${alive.length}'.padLeft(5)} ${'$warCountries'.padLeft(5)} ${'$bound'.padLeft(5)} '
        '${'$fighters'.padLeft(8)} ${'$idle'.padLeft(5)} ${pct(idle, fighters).padLeft(4)} ${pct(peaceIdle, peaceFighters).padLeft(6)} '
        '${'$top'.padLeft(6)} ${'${stacks.values.where((v) => v >= 20).length}'.padLeft(5)} ${'$wars'.padLeft(4)} ${'$declared'.padLeft(5)} $boxed');
    if (_detail) lines.forEach(_out);
  }
  _out('agent time of the computer countries, rounds 81-130: ${watch.elapsed.inSeconds} s');
  _out('checksum ${GameRecorder.checksum(c.read(gameStateProvider))} agent errors ${CentralPlayers.agentErrors}');
}
