import 'dart:convert';
import 'dart:io';

/// Shows how far a training run is, in German.
///
///   `dart run tool/training/status.dart <training dir>`
void main(List<String> args) {
  final dir = args.isEmpty ? '' : args.first;
  final history = File('$dir/history.jsonl');
  for (final (file, what) in [
    ('part-start.jsonl', 'Ausgangswerte'),
    ('part-generation.jsonl', 'angefangene Generation'),
    ('part-check.jsonl', 'Kontrollmessung'),
  ]) {
    final part = File('$dir/$file');
    if (!part.existsSync()) continue;
    final lines = part.readAsLinesSync();
    final total = (jsonDecode(lines.first) as Map<String, dynamic>)['total'];
    stdout.writeln('Gerade dran: $what, ${lines.length - 1} von $total Partien gespielt.');
  }
  if (!history.existsSync()) {
    stdout.writeln('Noch keine fertige Generation in "$dir".');
    stdout.writeln('Die erste dauert lange, weil vorher die Ausgangswerte gemessen werden.');
    return;
  }
  final lines = [for (final l in history.readAsLinesSync()) if (l.trim().isNotEmpty) jsonDecode(l) as Map<String, dynamic>];
  if (lines.isEmpty) return;
  final last = lines.last;
  final seconds = [for (final l in lines) (l['seconds'] as num).toInt()];
  final recent = seconds.length > 5 ? seconds.sublist(seconds.length - 5) : seconds;
  stdout.writeln('Fertige Generationen: ${last['generation']}');
  stdout.writeln('Dauer je Generation (letzte ${recent.length}): '
      'etwa ${(recent.fold(0, (a, b) => a + b) / recent.length / 60).round()} Minuten (ohne Kontrollmessung)');
  final checks = [for (final l in lines) if (l['validation'] != null) l];
  if (checks.isEmpty) {
    stdout.writeln('Noch keine Kontrollmessung (alle 5 Generationen).');
    return;
  }
  stdout.writeln('');
  stdout.writeln('Kontrollmessungen auf immer denselben Partien, verglichen mit dem Start:');
  stdout.writeln('${'Generation'.padRight(12)}${'Siege'.padLeft(6)}${'Niederlagen'.padLeft(13)}${'Veränderung'.padLeft(14)}');
  for (final l in checks) {
    final v = l['validation'] as Map<String, dynamic>;
    final gain = (v['gain'] as num).toDouble(), error = (v['error'] as num).toDouble();
    final word = gain > 2 * error && gain > 0 ? 'besser' : (gain < -2 * error ? 'schlechter' : 'unklar');
    stdout.writeln('${'${l['generation']}'.padRight(12)}${'${v['won']}'.padLeft(6)}${'${v['lost']}'.padLeft(13)}${word.padLeft(14)}');
  }
  stdout.writeln('');
  stdout.writeln('"unklar" ist am Anfang normal. Erst wenn mehrmals "besser" steht, hat das Training etwas gebracht.');
}
