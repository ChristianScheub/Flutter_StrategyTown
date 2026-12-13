import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Sums up the lines of `tool/acceptance_sim.dart`: per group of games (fog of war
/// or not, start distance, the slots that see everything) and per kind of
/// player in it (one that sees what fog of war lets it, or one that sees
/// everything) how often it won, how many cities it ended with, and the
/// median rounds until it first saw an enemy, saw an enemy city, went to war,
/// attacked and took a city.
///
/// Games of the same seed and setup played twice, with the improvement on
/// trial in other slots (`--trial 2,4` and `--trial 1,3` with the same
/// `--seed`), are also compared seed by seed (see [_mirrored]): the slots
/// of one seed are not equally strong, and over a few games that weighs more
/// than most improvements.
///
///   dart run tool/acceptance_report.dart games.jsonl [more.jsonl ...]
void main(List<String> args) {
  final groups = <String, List<Map<String, dynamic>>>{};
  final all = <Map<String, dynamic>>[];
  for (final path in args) {
    for (final line in File(path).readAsLinesSync()) {
      if (!line.startsWith('{')) continue;
      final g = jsonDecode(line) as Map<String, dynamic>;
      all.add(g);
      final key = '${g['fog'] == true ? 'fog' : 'no fog'} ${g['distance']} ${g['players']}p ${(g['levels'] as List).toSet().join('/')}'
          '${(g['gap'] as int? ?? 0) > 0 ? ' gap ${g['gap']}' : ''}${g['deep'] == true ? ' deep' : ''}'
          '${(g['events'] ?? 'off') != 'off' ? ' events ${g['events']}' : ''}${(g['sky'] ?? 'off') != 'off' ? ' sky ${g['sky']}' : ''}'
          '${(g['seesAll'] as List? ?? const []).isEmpty ? '' : ' sees all: ${(g['seesAll'] as List).map((i) => '#${i + 1}').join(',')}'}'
          '${(g['old'] as List? ?? const []).isEmpty ? '' : ' old: ${(g['old'] as List).map((i) => '#${i + 1}').join(',')}'}'
          '${(g['trial'] as List? ?? const []).isEmpty ? '' : ' trial: ${(g['trial'] as List).map((i) => '#${i + 1}').join(',')}'}';
      groups.putIfAbsent(key, () => []).add(g);
    }
  }
  // Over all groups: per kind of player its wins, its share of the cities
  // at the end and of the decided games.
  final total = <String, (int players, int wins, int cities, int out)>{};
  var allCities = 0;
  for (final e in (groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
    final games = e.value;
    final decided = games.where((g) => (g['winners'] as List).isNotEmpty).toList();
    print('${e.key}: ${games.length} games, ${decided.length} decided'
        '${decided.isEmpty ? '' : ' after ${_median([for (final g in decided) g['end'] as int])} rounds (median)'}');
    final kinds = <String, List<(Map<String, dynamic>, Map<String, dynamic>, int)>>{};
    for (final g in games) {
      final all = (g['seesAll'] as List? ?? const []).cast<int>();
      final old = (g['old'] as List? ?? const []).cast<int>();
      final trial = (g['trial'] as List? ?? const []).cast<int>();
      final slots = (g['slots'] as List).cast<Map<String, dynamic>>();
      final levels = (g['levels'] as List).cast<String>();
      final mixed = levels.toSet().length > 1;
      for (var i = 0; i < slots.length; i++) {
        final kind = (all.contains(i) ? 'sees all' : old.contains(i) ? 'old' : trial.contains(i) ? 'trial' : (g['fog'] == true ? 'fog' : 'all')) +
            (mixed ? ' ${levels[i]}' : '');
        kinds.putIfAbsent(kind, () => []).add((g, slots[i], i));
      }
    }
    final mixedWidth = kinds.keys.fold<int>(8, (a, k) => k.length > a ? k.length : a);
    for (final k in kinds.entries) {
      final list = k.value;
      final wins = list.where((x) => (x.$1['winners'] as List).contains(x.$3)).length;
      final citiesAll = list.fold<int>(0, (a, x) => a + (x.$2['cities'] as int));
      final out = list.where((x) => x.$2['out'] != null).length;
      final t = total[k.key] ?? (0, 0, 0, 0);
      total[k.key] = (t.$1 + list.length, t.$2 + wins, t.$3 + citiesAll, t.$4 + out);
      allCities += citiesAll;
      final citiesGames = games.fold<int>(
          0, (a, g) => a + (g['slots'] as List).fold<int>(0, (b, s) => b + ((s as Map)['cities'] as int)));
      String med(String field) {
        final v = [for (final x in list) if (x.$2[field] != null) x.$2[field] as int];
        return v.isEmpty ? '-' : '${_median(v)} (${v.length}/${list.length})';
      }

      double avg(String field) => list.fold<int>(0, (a, x) => a + (x.$2[field] as int)) / list.length;
      double avg2(String field) => list.fold<int>(0, (a, x) => a + (x.$2[field] as int? ?? 0)) / list.length;
      print('  ${k.key.padRight(mixedWidth)} ${list.length} players: wins ${(100 * wins / list.length).toStringAsFixed(0)} %, '
          'out ${(100 * out / list.length).toStringAsFixed(0)} % (median round ${med('out')}), '
          'cities held at the end ${(100 * citiesAll / (citiesGames == 0 ? 1 : citiesGames)).toStringAsFixed(0)} % '
          '(fair ${(100 * list.length / games.fold<int>(0, (a, g) => a + (g['slots'] as List).length)).toStringAsFixed(0)} %), '
          'cities ${avg('cities').toStringAsFixed(1)}, took ${avg('captures').toStringAsFixed(1)}, lost ${avg('lost').toStringAsFixed(1)}, '
          'attacks ${avg('attacks').toStringAsFixed(0)}, at war blind ${avg('blindWar').toStringAsFixed(1)} rounds'
          '${list.any((x) => x.$2['settlerAge'] != null) ? ', settlers: oldest ${list.fold<int>(0, (a, x) => max(a, x.$2['settlerAge'] as int? ?? 0))}, '
              'rounds ${avg2('settlerRounds').toStringAsFixed(0)}' : ''}');
      if (list.any((x) => x.$2['harbours'] != null)) {
        print('           at the end per player: harbours ${avg2('harbours').toStringAsFixed(1)}, ships ${avg2('ships').toStringAsFixed(1)}'
            '${list.any((x) => x.$2['coastCities'] != null) ? ', of them fishing boats ${avg2('fishers').toStringAsFixed(1)}, cities by open water ${avg2('coastCities').toStringAsFixed(1)}' : ''}');
      }
      if (list.any((x) => (x.$2['ruins'] as int? ?? 0) > 0)) {
        print('           ruins: appeared ${avg2('ruins').toStringAsFixed(1)}, taken ${avg2('ruinsTaken').toStringAsFixed(1)} per player');
      }
      if (list.any((x) => x.$2['events'] != null)) {
        double ev(String f) =>
            list.fold<int>(0, (a, x) => a + ((x.$2['events'] as Map?)?[f] as int? ?? 0)) / list.length;
        print('           events per player: droughts ${ev('droughts').toStringAsFixed(1)} (food spoiled ${ev('spoiled').toStringAsFixed(0)}, bought ${ev('foodBought').toStringAsFixed(1)} times), '
            'plagues ${ev('plagues').toStringAsFixed(1)} (units hurt ${ev('plagueHurt').toStringAsFixed(1)}), '
            'buildings hurt by floods ${ev('floodHurt').toStringAsFixed(1)}, units hurt by meteorites ${ev('meteorHurt').toStringAsFixed(1)} '
            '(buildings ${ev('meteorBuildings').toStringAsFixed(1)})');
      }
      if (list.any((x) => x.$2['changes'] != null)) {
        int sumMap(String field) => list.fold<int>(
            0, (a, x) => a + ((x.$2[field] as Map?)?.values.fold<int>(0, (b, v) => b + (v as int)) ?? 0));
        final asked = sumMap('yes') + sumMap('no');
        print('           diplomacy per player: offers ${(sumMap('offers') / list.length).toStringAsFixed(1)}, '
            'answered yes ${asked == 0 ? '-' : '${(100 * sumMap('yes') / asked).toStringAsFixed(0)} %'}, '
            'deals ${avg2('deals').toStringAsFixed(1)}, ended early ${avg2('dealsEnded').toStringAsFixed(1)}, '
            'wars ${avg2('wars').toStringAsFixed(1)}, of those after a treaty ${avg2('quickBreaks').toStringAsFixed(1)}, '
            'relation changes ${avg2('changes').toStringAsFixed(1)}');
      }
      print('           median round: sees an enemy ${med('seenUnit')}, an enemy city ${med('seenCity')}, '
          'war ${med('war')}, attacks ${med('attack')}, takes a city ${med('capture')}');
    }
  }
  if (groups.length > 1) {
    final players = total.values.fold<int>(0, (a, t) => a + t.$1);
    print('all groups: ${[
      for (final e in total.entries)
        '${e.key}: ${e.value.$1} players, wins ${e.value.$2} (${(100 * e.value.$2 / e.value.$1).toStringAsFixed(1)} %), '
            'out ${e.value.$4} (${(100 * e.value.$4 / e.value.$1).toStringAsFixed(1)} %), '
            'cities ${(100 * e.value.$3 / (allCities == 0 ? 1 : allCities)).toStringAsFixed(1)} % '
            '(fair ${(100 * e.value.$1 / players).toStringAsFixed(0)} %)',
    ].join('; ')}');
  }
  _mirrored(all);
}

/// The games of one seed and setup played with the trial in other slots:
/// per seed the trial slots' share of the cities at the end, averaged over its
/// games, against the share their number of slots would have; the mean of
/// those differences over the seeds, with its standard error.
void _mirrored(List<Map<String, dynamic>> games) {
  final bySeed = <String, List<Map<String, dynamic>>>{};
  for (final g in games) {
    final trial = (g['trial'] as List? ?? const []);
    if (trial.isEmpty) continue;
    final setup = {...g}..removeWhere((k, _) => !const {'seed', 'fog', 'players', 'distance', 'gap', 'deep', 'events', 'sky', 'levels'}.contains(k));
    bySeed.putIfAbsent(jsonEncode(setup), () => []).add(g);
  }
  final diffs = <double>[];
  var wins = 0, winsOthers = 0, out = 0, outOthers = 0;
  for (final list in bySeed.values) {
    if (list.map((g) => (g['trial'] as List).join(',')).toSet().length < 2) continue;
    var d = 0.0;
    for (final g in list) {
      final trial = (g['trial'] as List).cast<int>();
      final slots = (g['slots'] as List).cast<Map<String, dynamic>>();
      final cities = slots.fold<int>(0, (a, s) => a + (s['cities'] as int));
      final mine = [for (final i in trial) slots[i]['cities'] as int].fold<int>(0, (a, c) => a + c);
      d += (cities == 0 ? 0 : mine / cities) - trial.length / slots.length;
      for (var i = 0; i < slots.length; i++) {
        final won = (g['winners'] as List).contains(i), gone = slots[i]['out'] != null;
        if (trial.contains(i)) {
          wins += won ? 1 : 0;
          out += gone ? 1 : 0;
        } else {
          winsOthers += won ? 1 : 0;
          outOthers += gone ? 1 : 0;
        }
      }
    }
    diffs.add(d / list.length);
  }
  if (diffs.isEmpty) return;
  final mean = diffs.reduce((a, b) => a + b) / diffs.length;
  final variance = diffs.length < 2
      ? 0.0
      : diffs.fold<double>(0, (a, x) => a + (x - mean) * (x - mean)) / (diffs.length - 1);
  print('mirrored: ${diffs.length} seeds played with the trial in other slots: trial share of the cities '
      '${mean >= 0 ? '+' : ''}${(100 * mean).toStringAsFixed(1)} ± ${(100 * sqrt(variance / diffs.length)).toStringAsFixed(1)} points '
      'against a fair share; wins $wins against $winsOthers, out $out against $outOthers');
}

int _median(List<int> v) {
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}
