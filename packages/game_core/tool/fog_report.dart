import 'dart:convert';
import 'dart:io';

/// Sums up the lines of `tool/fog_sim.dart`: per group of games (fog of war
/// or not, start distance, the slots that see everything) and per kind of
/// player in it (one that sees what fog of war lets it, or one that sees
/// everything) how often it won, how many cities it ended with, and the
/// median rounds until it first saw an enemy, saw an enemy city, went to war,
/// attacked and took a city.
///
///   dart run tool/fog_report.dart games.jsonl [more.jsonl ...]
void main(List<String> args) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final path in args) {
    for (final line in File(path).readAsLinesSync()) {
      if (!line.startsWith('{')) continue;
      final g = jsonDecode(line) as Map<String, dynamic>;
      final key = '${g['fog'] == true ? 'fog' : 'no fog'} ${g['distance']} ${g['players']}p ${(g['levels'] as List).toSet().join('/')}'
          '${(g['seesAll'] as List? ?? const []).isEmpty ? '' : ' sees all: ${(g['seesAll'] as List).map((i) => '#${i + 1}').join(',')}'}'
          '${(g['old'] as List? ?? const []).isEmpty ? '' : ' old: ${(g['old'] as List).map((i) => '#${i + 1}').join(',')}'}';
      groups.putIfAbsent(key, () => []).add(g);
    }
  }
  for (final e in (groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
    final games = e.value;
    final decided = games.where((g) => (g['winners'] as List).isNotEmpty).toList();
    print('${e.key}: ${games.length} games, ${decided.length} decided'
        '${decided.isEmpty ? '' : ' after ${_median([for (final g in decided) g['end'] as int])} rounds (median)'}');
    final kinds = <String, List<(Map<String, dynamic>, Map<String, dynamic>, int)>>{};
    for (final g in games) {
      final all = (g['seesAll'] as List? ?? const []).cast<int>();
      final old = (g['old'] as List? ?? const []).cast<int>();
      final slots = (g['slots'] as List).cast<Map<String, dynamic>>();
      for (var i = 0; i < slots.length; i++) {
        final kind = all.contains(i) ? 'sees all' : old.contains(i) ? 'old' : (g['fog'] == true ? 'fog' : 'all');
        kinds.putIfAbsent(kind, () => []).add((g, slots[i], i));
      }
    }
    for (final k in kinds.entries) {
      final list = k.value;
      final wins = list.where((x) => (x.$1['winners'] as List).contains(x.$3)).length;
      final citiesAll = list.fold<int>(0, (a, x) => a + (x.$2['cities'] as int));
      final citiesGames = games.fold<int>(
          0, (a, g) => a + (g['slots'] as List).fold<int>(0, (b, s) => b + ((s as Map)['cities'] as int)));
      String med(String field) {
        final v = [for (final x in list) if (x.$2[field] != null) x.$2[field] as int];
        return v.isEmpty ? '-' : '${_median(v)} (${v.length}/${list.length})';
      }

      double avg(String field) => list.fold<int>(0, (a, x) => a + (x.$2[field] as int)) / list.length;
      print('  ${k.key.padRight(8)} ${list.length} players: wins ${(100 * wins / list.length).toStringAsFixed(0)} %, '
          'cities held at the end ${(100 * citiesAll / (citiesGames == 0 ? 1 : citiesGames)).toStringAsFixed(0)} % '
          '(fair ${(100 * list.length / games.fold<int>(0, (a, g) => a + (g['slots'] as List).length)).toStringAsFixed(0)} %), '
          'cities ${avg('cities').toStringAsFixed(1)}, took ${avg('captures').toStringAsFixed(1)}, lost ${avg('lost').toStringAsFixed(1)}, '
          'attacks ${avg('attacks').toStringAsFixed(0)}, at war blind ${avg('blindWar').toStringAsFixed(1)} rounds');
      print('           median round: sees an enemy ${med('seenUnit')}, an enemy city ${med('seenCity')}, '
          'war ${med('war')}, attacks ${med('attack')}, takes a city ${med('capture')}');
    }
  }
}

int _median(List<int> v) {
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}
