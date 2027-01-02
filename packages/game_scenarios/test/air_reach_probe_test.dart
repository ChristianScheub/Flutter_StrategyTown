import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';

class LogBot extends Bot {
  LogBot(super.id);
  final raw = <List<int>>[]; // round, x, y of every strike of my troops
  final fights = <(Position, bool)>[]; // where my ground and sea troops struck, and whether an aircraft could reach it
  int sorties = 0, moves = 0;
  Iterable<Unit> get flyers => state.units.where((u) => u.ownerID == me && AirBases.isBased(u) && u.spec.airOrders.contains(AirOrder.attack));
  @override
  bool run(GameCommand command) {
    final before = state;
    final ok = super.run(command);
    if (!ok) return false;
    if (command is AirAttack) sorties++;
    if (command is AirRelocate) moves++;
    if (command is Attack) {
      final t = command.target;
      final f = before.units.where((u) => u.ownerID == me && AirBases.isBased(u) && u.spec.airOrders.contains(AirOrder.attack));
      raw.add([before.turn, t.x, t.y]);
      fights.add((t, f.any((u) => Bot.distance(u.position, t) <= AirFlight.radiusOf(before, u))));
    }
    return true;
  }
}

void main() {
  final ids = Platform.environment['IDS']!.split(',');
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  for (final id in ids) {
    test(id, () {
      GameRng.seed(5);
      final bot = LogBot(id);
      final me = bot.me;
      bool foe(String o) => o != me && DiplomacyRules.atWar(bot.state, me, o);
      final s = bot.state;
      final w = s.map.drawn?.width, h = s.map.drawn?.height;
      final bases = [for (final b in s.buildings) if (b.ownerID == me && b.type == BuildingType.airfield) b.position];
      final carriers = [for (final u in s.units) if (u.ownerID == me && u.type == UnitType.carrier) u.position];
      final foes = [for (final u in s.units) if (foe(u.ownerID) && !u.isAir) u.position];
      final works = [for (final b in s.buildings) if (foe(b.ownerID) && b.type != BuildingType.wall) b.position];
      String p(Position a) => '${a.x},${a.y}';
      final types = <String, Map<String, Object>>{};
      for (final u in bot.flyers) {
        final r = AirFlight.radiusOf(s, u);
        final key = '${u.type.name}@${p(u.position)}';
        if (types.containsKey(key)) {
          types[key]!['n'] = (types[key]!['n'] as int) + 1;
          continue;
        }
        final ds = [for (final f in foes) Bot.distance(f, u.position)]..sort();
        types[key] = {
          'n': 1, 'r': r,
          'units': ds.where((d) => d <= r).length,
          'works': works.where((f) => Bot.distance(f, u.position) <= r).length,
          'nearest': ds.isEmpty ? -1 : ds.first,
          'median': ds.isEmpty ? -1 : ds[ds.length ~/ 2],
        };
      }
      final perRound = <List<int>>[]; // flyers, flyers with no target, with one or two, targets of all
      final rounds = <Map<String, Object>>[];
      final policy = solutions[id]!();
      final verdict = bot.play((b) {
        final fl = bot.flyers.toList();
        final all = [
          for (final u in bot.state.units) if (foe(u.ownerID)) u.position,
          for (final x in bot.state.buildings) if (foe(x.ownerID) && x.type != BuildingType.wall) x.position,
        ];
        final n = [for (final u in fl) all.where((t) => Bot.distance(t, u.position) <= AirFlight.radiusOf(bot.state, u)).length];
        perRound.add([fl.length, n.where((x) => x == 0).length, n.where((x) => x == 1 || x == 2).length, all.length, n.fold(0, (a, c) => a + c)]);
        rounds.add({
          'f': [for (final u in fl) [u.position.x, u.position.y, AirFlight.radiusOf(bot.state, u)]],
          'b': [for (final x in bot.state.buildings) if (x.ownerID == me && x.type == BuildingType.airfield) [x.position.x, x.position.y]],
          'm': [for (final u in bot.mine()) if (u.isCombatUnit && !u.isAir) [u.position.x, u.position.y]],
          'e': [for (final t in all) [t.x, t.y]],
        });
        policy(b);
      }, rounds: 90);
      int sum(int i) => perRound.fold(0, (a, r) => a + r[i]);
      final reached = bot.fights.where((f) => f.$2).length;
      final out = {
        'id': id, 'map': '${w}x$h', 'bases': bases.map(p).toList(), 'carriers': carriers.map(p).toList(), 'foes': foes.length, 'works': works.length,
        'start': types,
        'result': verdict == null ? 'open' : '${verdict.won ? 'won' : 'lost'} ${verdict.round} ${verdict.stars}*',
        'flyerRounds': sum(0), 'noTarget': sum(1), 'oneTwo': sum(2), 'sorties': bot.sorties, 'moves': bot.moves,
        'fights': bot.fights.length, 'fightsInReach': reached,
        'rounds': rounds, 'raw': bot.raw,
        'size': [s.map.drawn?.width, s.map.drawn?.height],
        'early': [for (final r in perRound.take(40)) r[0] == 0 ? '-' : '${(r[4] / r[0]).toStringAsFixed(0)}/${r[3]}'].join(' '),
      };
      File('${Platform.environment['OUT']}/$id.json').writeAsStringSync(jsonEncode(out));
    }, timeout: const Timeout(Duration(minutes: 9)));
  }
}
