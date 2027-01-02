import 'dart:io';
import 'dart:isolate';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:game_scenarios/src/campaign/sweep.dart';
import 'package:game_ai/internals.dart';
import '../../test/support/bot.dart';
import '../../test/support/blunt.dart';
import '../../test/support/sensible.dart';
import '../../test/support/solutions.dart';
import '../../test/support/garrison_probe.dart';

String play(String id, String who, String level) {
  CentralAi.install();
  Campaign.install();
  CentralPlayers.verbose = false;
  GameRng.seed(5);
  try {
    final bot = Bot(id);
    bot.state = bot.state.copyWith(aiLevels: {for (final k in bot.state.aiLevels.keys) k: level});
    bot.play(who == 'model' ? solutions[id]!() : who == 'charge' ? blunt : sensible, rounds: 90);
    final v = bot.verdict;
    return v == null ? 'open' : v.won ? '${v.stars}* r${v.round}' : 'lost';
  } catch (e) {
    return 'err';
  }
}

Future<void> main() async {
  final jobs = <(String, String, String)>[
    for (final id in sweepIds) ...[
      (id, 'model', 'medium'), (id, 'sensible', 'medium'), (id, 'charge', 'medium'),
      (id, 'sensible', 'veryEasy'), (id, 'sensible', 'hardRules'), (id, 'silent', ''),
    ]
  ];
  var next = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      final (id, who, level) = jobs[next++];
      final got = await Isolate.run(() {
        if (who != 'silent') return play(id, who, level);
        CentralAi.install();
        Campaign.install();
        CentralPlayers.verbose = false;
        return '${silentHits(id).length}';
      });
      stdout.writeln('$id|$who|$level|$got');
    }
  }
  await Future.wait([for (var i = 0; i < 4; i++) worker()]);
}
