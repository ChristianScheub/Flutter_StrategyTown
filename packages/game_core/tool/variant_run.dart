/// Experiment: plays the same fixed games with one variant of rules and tells
/// how many are decided.
///
///   dart run tool/variant_run.dart --games <dir of game files> --binary <tournament>
///       --out <dir> [--upto 2] [--turns 1000] [--workers 7] -- <more tournament options>
library;

import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final cut = args.indexOf('--');
  final own = cut < 0 ? args : args.sublist(0, cut), more = cut < 0 ? <String>[] : args.sublist(cut + 1);
  String opt(String name, String fallback) {
    final i = own.indexOf('--$name');
    return i >= 0 && i + 1 < own.length ? own[i + 1] : fallback;
  }

  final from = opt('games', ''), binary = opt('binary', ''), out = opt('out', '');
  final upto = int.parse(opt('upto', '2'));
  Map<String, dynamic> read(File f) => jsonDecode(f.readAsStringSync().trim()) as Map<String, dynamic>;
  final games = [
    for (final f in Directory(from).listSync().whereType<File>())
      if (f.path.endsWith('.json')) read(f)
  ].where((g) => int.parse((g['tag'] as String).split('-').last) < upto).toList()
    ..sort((a, b) => (a['tag'] as String).compareTo(b['tag'] as String));
  Directory(out).createSync(recursive: true);
  var next = 0;
  Future<void> worker() async {
    while (next < games.length) {
      final g = games[next++];
      final file = File('$out/${g['tag']}.json');
      if (file.existsSync()) continue;
      final part = File('${file.path}.part');
      if (part.existsSync()) part.deleteSync();
      final levels = (g['levels'] as List).cast<String>();
      final r = await Process.run(binary, [
        '--games', '1', '--seed', '${g['seed']}', '--players', '${levels.length}', '--turns', opt('turns', '1000'),
        '--distance', g['distance'] as String, '--levels', levels.join(','), '--fog', '--deep',
        '--call-stop', '--quiet', '--tag', g['tag'] as String, '--jsonl', part.path, ...more,
      ]);
      if (r.exitCode != 0 || !part.existsSync()) {
        stdout.writeln('${g['tag']} failed: ${r.stderr}');
        continue;
      }
      part.renameSync(file.path);
    }
  }

  await Future.wait([for (var w = 0; w < int.parse(opt('workers', '7')); w++) worker()]);
  final done = [for (final f in Directory(out).listSync().whereType<File>()) if (f.path.endsWith('.json')) read(f)];
  final ended = done.where((g) => (g['winners'] as List).isNotEmpty).toList();
  final rounds = ended.map((g) => g['rounds'] as int).toList()..sort();
  stdout.writeln('decided ${ended.length} of ${done.length}, median round ${rounds.isEmpty ? '-' : rounds[rounds.length ~/ 2]}, '
      'mean ${done.fold(0, (a, g) => a + (g['seconds'] as int)) ~/ (done.isEmpty ? 1 : done.length)}s');
}
