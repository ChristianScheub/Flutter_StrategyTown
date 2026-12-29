/// Plays the games of a measurement that stayed open once more, with another
/// build of the tournament, and tells how many end now.
///
/// ```
///   dart run tool/stall_rerun.dart --games <dir of game files> --binary <tournament>
///       --out <dir> [--workers 7] [--open-at 2000] [--turns 1000] [--off massArmy,breakPeace]
///       [--levy 12]
/// ```
///
/// Finished games in --out are kept, so a stopped run goes on.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:game_core/game_core.dart' show CentralAi;

Future<void> main(List<String> args) async {
  CentralAi.install();
  String opt(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final from = opt('games', ''), binary = opt('binary', ''), out = opt('out', '');
  if (from.isEmpty || binary.isEmpty || out.isEmpty) {
    stderr.writeln('usage: stall_rerun.dart --games <dir> --binary <tournament> --out <dir>');
    exit(64);
  }
  final openAt = int.parse(opt('open-at', '2000')), turns = int.parse(opt('turns', '1000'));
  final off = opt('off', ''), levy = opt('levy', '');
  Map<String, dynamic> read(File f) => jsonDecode(f.readAsStringSync().trim()) as Map<String, dynamic>;
  final open = [
    for (final f in Directory(from).listSync().whereType<File>())
      if (f.path.endsWith('.json')) read(f)
  ].where((g) => (g['winners'] as List).isEmpty && (g['rounds'] as int) >= openAt).toList()
    ..sort((a, b) => (a['tag'] as String).compareTo(b['tag'] as String));
  Directory(out).createSync(recursive: true);
  stdout.writeln('${open.length} open games');
  var next = 0;
  Future<void> worker() async {
    while (next < open.length) {
      final g = open[next++];
      final file = File('$out/${g['tag']}.json');
      if (file.existsSync()) continue;
      final part = File('${file.path}.part');
      if (part.existsSync()) part.deleteSync();
      final levels = (g['levels'] as List).cast<String>();
      final r = await Process.run(binary, [
        '--games', '1', '--seed', '${g['seed']}', '--players', '${levels.length}', '--turns', '$turns',
        '--distance', g['distance'] as String, '--levels', levels.join(','), '--fog',
        '--events', g['events'] as String, '--call-stop', '--quiet', '--tag', g['tag'] as String,
        '--jsonl', part.path,
        if (off.isNotEmpty) ...['--off', off],
        if (levy.isNotEmpty) ...['--levy', levy],
      ]);
      if (r.exitCode != 0 || !part.existsSync()) {
        stdout.writeln('${g['tag']} failed: ${r.stderr}');
        continue;
      }
      part.renameSync(file.path);
      final now = read(file);
      stdout.writeln('${g['tag']}: round ${now['rounds']}, winners ${now['winners']}, ${now['seconds']}s');
    }
  }

  await Future.wait([for (var w = 0; w < int.parse(opt('workers', '7')); w++) worker()]);
  final done = [for (final f in Directory(out).listSync().whereType<File>()) if (f.path.endsWith('.json')) read(f)];
  final ended = done.where((g) => (g['winners'] as List).isNotEmpty).toList();
  final rounds = ended.map((g) => g['rounds'] as int).toList()..sort();
  stdout.writeln('${ended.length} of ${done.length} formerly open games end now'
      '${rounds.isEmpty ? '' : ', median round ${rounds[rounds.length ~/ 2]}'}, '
      'mean ${done.fold(0, (a, g) => a + (g['seconds'] as int)) ~/ max(1, done.length)}s a game');
}
