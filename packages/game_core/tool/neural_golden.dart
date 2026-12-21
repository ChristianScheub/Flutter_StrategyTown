import 'dart:convert';
import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/features.dart';
import 'package:game_core/src/agents/neural/legacy_techs.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';

/// The golden vectors of the frozen neural inputs (arsenal concept, stage 0, PR 0.2, N-05).
///
/// The input vectors of the networks (`Observation`, `EmpireFeatures`, `RivalFeatures`) of fixed states that hold
/// **legacy content only** (the 59 technologies and 31 unit types of the game before the arsenal concept): the two
/// saves of the benchmark (`tool/bench/saves`, inputs that are never regenerated) and states made from the first one
/// by giving a player a set of technologies that lies exactly at, or just below, a threshold that opens an era.
///
/// `test/features_golden_test.dart` compares [neuralGolden] with the stored `test/fixtures/neural_golden.json`.
/// The file was written once, by the code of the game as it stood before the inputs were frozen, and is **never
/// regenerated**: a failing comparison means that a frozen rule moved and the change is wrong (section 16).
///
///   dart run tool/neural_golden.dart [path]      (prints the JSON; with a path, writes it there)
const savesDir = 'tool/bench/saves';

GameState loadSave(String name) =>
    GameState.fromJson(jsonDecode(utf8.decode(gzip.decode(File('$savesDir/$name.json.gz').readAsBytesSync()))) as Map<String, dynamic>);

/// The technologies of [era] (1 to 5) in the order of the frozen list (`LegacyTechs`: the tree of the game that the
/// networks were trained on; the tree of a later stage has more technologies, these sets stay as they are).
List<String> idsOfEra(int era) => LegacyTechs.byEra[era - 1];

/// All technologies of the eras below [era].
Set<String> below(int era) => {for (var e = 1; e < era; e++) ...idsOfEra(e)};

/// The key technology that leaves [era] (the one of era V is `radar`).
String keyOf(int era) => era <= 4 ? LegacyTechs.keys[era - 1] : 'radar';

/// The key technology of [era] first, then the others of the era in order, [count] in all.
Set<String> some(int era, int count) {
  final key = keyOf(era);
  return {key, ...idsOfEra(era).where((id) => id != key)}.take(count).toSet();
}

/// Research sets that lie at a threshold: every technology of the eras below, and [count] of [era]. The threshold
/// that opens era `e + 1` is 8, 9, 7, 7 and 7 technologies of the era `e` (with its key technology).
Map<String, Set<String>> thresholdSets() => {
      'none': {},
      'era2_below': some(1, 7),
      'era2_at': some(1, 8),
      'era3_below': {...below(2), ...some(2, 8)},
      'era3_at': {...below(2), ...some(2, 9)},
      'era4_below': {...below(3), ...some(3, 6)},
      'era4_at': {...below(3), ...some(3, 7)},
      'era5_below': {...below(4), ...some(4, 6)},
      'era5_at': {...below(4), ...some(4, 7)},
      // The boundary between era V and the era VI of later stages: 7 of the 11 technologies of era V with radar.
      'v_to_vi_below': {...below(5), ...some(5, 6)},
      'v_to_vi_at': {...below(5), ...some(5, 7)},
      'everything': {...LegacyTechs.ids},
    };

List<double> _list(List<double> v) => v;

Map<String, dynamic> _vectors(GameState state, String me, {bool full = true}) {
  final out = <String, dynamic>{};
  final sightings = Sightings();
  if (full) {
    out['observation'] = _list(Observation.encode(state, me, AiMemory(), AiPhase.grow));
    out['empire'] = _list(EmpireFeatures.encode(state, me));
  }
  out['rivals'] = {
    for (final id in state.activePlayerIds)
      if (id != me) id: _list(RivalFeatures.encode(state, me, id, sightings)),
  };
  return out;
}

/// Everything that is stored: for the two saves every player's three vectors, for each research set the vectors of
/// the first player who owns it and the vector that the second player has of that rival.
Map<String, dynamic> neuralGolden() {
  final golden = <String, dynamic>{};
  for (final name in const ['mid_r125', 'late_r300']) {
    final state = loadSave(name);
    golden[name] = {for (final id in state.activePlayerIds) id: _vectors(state, id)};
  }
  final mid = loadSave('mid_r125');
  final ids = mid.activePlayerIds.toList();
  for (final e in thresholdSets().entries) {
    final state = mid.copyWith(research: {
      ...mid.research,
      ids[0]: mid.researchOf(ids[0]).copyWith(completed: e.value),
    });
    golden[e.key] = {
      ids[0]: _vectors(state, ids[0]),
      ids[1]: _vectors(state, ids[1], full: false),
    };
  }
  return golden;
}

/// The JSON of [value]: maps indented, every list of numbers on one line (a vector per line).
String render(Object? value, [String indent = '']) {
  if (value is Map) {
    final inner = '$indent ';
    return '{\n${value.entries.map((e) => '$inner${jsonEncode(e.key)}: ${render(e.value, inner)}').join(',\n')}\n$indent}';
  }
  return jsonEncode(value);
}

void main(List<String> args) {
  final json = render(neuralGolden());
  if (args.isEmpty) {
    print(json);
  } else {
    File(args.first).writeAsStringSync('$json\n');
    stdout.writeln('wrote ${args.first}');
  }
}
