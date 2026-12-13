import 'dart:async';
import 'dart:io';

import 'baseline_plan.dart';

/// Plays the baseline measurement: every game of the plan in a process of its
/// own, several at a time. A game whose result file exists is not played again,
/// so a stopped run goes on where it was. See MEASURING.md.
///
///   dart run tool/baseline.dart --binary <tournament executable> --out <dir>
///       [--workers 6] [--from 0] [--to 100] [--turns 2000] [--limit N]
///       [--timeout-minutes 180]
Future<void> main(List<String> args) async {
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final binary = opt('binary', '');
  final out = opt('out', '');
  if (binary.isEmpty || out.isEmpty) {
    stderr.writeln('usage: baseline.dart --binary <tournament executable> --out <dir> [--workers 6]');
    exit(64);
  }
  final workers = int.parse(opt('workers', '6'));
  final turns = opt('turns', '2000');
  final limit = int.parse(opt('limit', '0'));
  final timeout = Duration(minutes: int.parse(opt('timeout-minutes', '180')));
  final games = Directory('$out/games')..createSync(recursive: true);
  final logs = Directory('$out/failed')..createSync(recursive: true);

  var jobs = [
    for (final j in plan(from: int.parse(opt('from', '0')), to: int.parse(opt('to', '100'))))
      if (!File('${games.path}/${j.id}.json').existsSync()) j,
  ];
  if (limit > 0 && jobs.length > limit) jobs = jobs.sublist(0, limit);
  stdout.writeln('${jobs.length} games to play, $workers at a time');

  var next = 0, done = 0, failed = 0;
  final clock = Stopwatch()..start();
  Future<void> worker() async {
    while (next < jobs.length) {
      final job = jobs[next++];
      final partial = File('${games.path}/${job.id}.part');
      if (partial.existsSync()) partial.deleteSync();
      final process = await Process.start(binary, [
        '--games', '1',
        '--seed', '${job.seed}',
        '--players', '${job.seats.length}',
        '--turns', turns,
        '--distance', job.distance,
        '--levels', job.seats.join(','),
        '--fog',
        '--deep',
        // Every tenth game is played to the end to check the early call.
        job.index % 10 == 0 ? '--call' : '--call-stop',
        '--quiet',
        '--tag', job.id,
        '--jsonl', partial.path,
      ]);
      final output = StringBuffer();
      final drained = Future.wait([
        process.stdout.transform(systemEncoding.decoder).forEach(output.write),
        process.stderr.transform(systemEncoding.decoder).forEach(output.write),
      ]);
      var timedOut = false;
      final watchdog = Timer(timeout, () {
        timedOut = true;
        process.kill();
      });
      final code = await process.exitCode;
      watchdog.cancel();
      await drained;
      if (code == 0 && partial.existsSync()) {
        partial.renameSync('${games.path}/${job.id}.json');
        done++;
      } else {
        failed++;
        File('${logs.path}/${job.id}.log')
            .writeAsStringSync('exit $code${timedOut ? ' (timed out)' : ''}\n$output');
      }
      final n = done + failed;
      if (n % 20 == 0 || n == jobs.length) {
        final left = clock.elapsed * ((jobs.length - n) / n);
        stdout.writeln('$n/${jobs.length} games, $failed failed, ${clock.elapsed.inMinutes} min, '
            'about ${left.inMinutes} min left');
      }
    }
  }

  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  stdout.writeln('finished: $done played, $failed failed');
}
