/// The computer players with and without 'massArmy' and 'breakPeace' in the
/// same games: two players, each map played twice with the
/// seats swapped.
///
/// ```
///   dart run tool/war_duel.dart --binary <tournament> --out <dir>
///       [--maps 40] [--level hardRules] [--turns 1000] [--workers 7] [--levy 12] [--off breakPeace]
/// ```
library;

import 'dart:convert';
import 'dart:io';
import 'package:game_core/game_core.dart' show CentralAi;

Future<void> main(List<String> args) async {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final binary = opt('binary', ''), out = opt('out', '');
  if (binary.isEmpty || out.isEmpty) {
    stderr.writeln('usage: war_duel.dart --binary <tournament> --out <dir>');
    exit(64);
  }
  final level = opt('level', 'hardRules'), turns = opt('turns', '1000');
  final maps = int.parse(opt('maps', '40'));
  final off = opt('off', ''), levy = opt('levy', '');
  Directory(out).createSync(recursive: true);
  final jobs = [
    for (var m = 0; m < maps; m++)
      for (final oldSeat in [1, 2]) (m, oldSeat)
  ];
  var next = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      final (m, oldSeat) = jobs[next++];
      final file = File('$out/$m-$oldSeat.json');
      if (file.existsSync()) continue;
      final part = File('${file.path}.part');
      if (part.existsSync()) part.deleteSync();
      final r = await Process.run(binary, [
        '--games', '1', '--seed', '${300000 + m}', '--players', '2', '--turns', turns,
        '--distance', const ['near', 'medium', 'far'][m % 3], '--levels', '$level,$level', '--fog',
        '--call-stop', '--quiet', '--jsonl', part.path, '--old-war', '$oldSeat',
        if (off.isNotEmpty) ...['--off', off],
        if (levy.isNotEmpty) ...['--levy', levy],
      ]);
      if (r.exitCode != 0 || !part.existsSync()) {
        stdout.writeln('map $m failed: ${r.stderr}');
        continue;
      }
      part.renameSync(file.path);
    }
  }

  await Future.wait([for (var w = 0; w < int.parse(opt('workers', '7')); w++) worker()]);
  var won = 0, lost = 0, open = 0, oldStanding = 0.0;
  for (final (m, oldSeat) in jobs) {
    final file = File('$out/$m-$oldSeat.json');
    if (!file.existsSync()) continue;
    final g = jsonDecode(file.readAsStringSync().trim()) as Map<String, dynamic>;
    final winners = (g['winners'] as List).cast<int>();
    if (winners.isEmpty) {
      open++;
      oldStanding += ((g['standing'] as List)[oldSeat - 1] as num).toDouble();
    } else if (winners.contains(oldSeat - 1)) {
      lost++;
    } else {
      won++;
    }
  }
  stdout.writeln('new play: won $won, lost $lost, open $open'
      '${open == 0 ? '' : ' (standing of the old side in them ${(oldStanding / open).toStringAsFixed(2)})'}');
}
