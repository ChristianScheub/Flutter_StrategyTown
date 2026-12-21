import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import 'counter_matrix_rows.dart';

/// The stealth part of `tool/counter_matrix.dart` (arsenal concept 6.2.2 rules 6 and 9, 6.3 "Cross-checks" (c); PR 2.0).
///
/// Two things are modelled and one thing is checked:
///
///  * the **stealth strike** (6.2.2 rule 9): a stealth stack that is not exposed deals [stealthStrikeFactor] with its strike, and the
///    strike exposes it for [exposeRounds] rounds (the round of the strike and the next), so a stack that strikes in every round
///    of an engagement has the factor with its **first** strike only, and one that holds fire for a round has it again;
///  * **concealment** in the reach pass (6.2.2 rules 3 and 5): an un-exposed stealth stack is struck only by a stack whose unit
///    type detects it at the distance, that is `max(1, base range - signature)` tiles (a unit next to it always does); an exposed
///    stack is struck like any other;
///  * **check (c)** (6.3): for every stealth unit there is a detector that finds it from at least [minDetectionTiles] tiles and costs
///    no more than the stealth unit, or is a building that stands anyway.
///
/// The numbers are the proposals of the concept: the same names live in `StealthRules` once the rules exist (PR 2.1), and the test
/// of the tool compares them.

/// The damage factor of a stealth unit that is not exposed (6.2.2 rule 9, proposal).
const double stealthStrikeFactor = 1.25;

/// How many rounds a stealth unit is exposed after it struck: the round of the strike and the next (6.2.2 rule 6, proposal).
const int exposeRounds = 2;

/// The shortest distance from which the detector of check (c) must find the stealth unit (6.3, proposal).
const int minDetectionTiles = 2;

/// How far a detector with the base range [base] finds a stealth unit of [signature] (6.2.2 rule 3): `max(1, base - signature)`,
/// no technology bonus. A unit next to the target (distance 1) always detects it.
int detectionRange(int base, int signature) => math.max(1, base - signature);

/// How far [hunter] finds [target] (1 for a hunter without a detection range of the medium: adjacency only).
int hunterRange(UnitRow hunter, UnitRow target) {
  final s = target.stealth;
  if (s == null) return 0;
  return detectionRange(hunter.detects[s.medium] ?? 0, s.signature);
}

/// A source of detection for check (c): a unit type or a building, with its base range per medium.
class DetectorSource {
  final String name;
  final String medium;
  final int baseRange;

  /// A building stands anyway and costs the stealth unit's owner nothing extra; a unit has a [cost] (the sum of the amounts of its price).
  final bool building;
  final int cost;

  const DetectorSource(this.name, this.medium, this.baseRange, {this.building = false, this.cost = 0});

  /// How far it finds a unit of [signature] without technology bonuses.
  int rangeVs(int signature) => detectionRange(baseRange, signature);
}

/// The unit detectors that [rows] hold: one source per medium of every row with a detection range, priced as the row. (The unarmed
/// detectors of stage 5, the `mobileRadar` and the `awacs`, are not in the list of armed types: that stage adds them to this list.)
List<DetectorSource> unitDetectors(List<UnitRow> rows) => [
      for (final r in rows)
        for (final e in r.detects.entries) DetectorSource(r.type.name, e.key, e.value, cost: r.cost),
    ];

/// The buildings that detect: one source per medium of every row of `Detectors.buildings` (a building stands anyway, so check (c) counts
/// it whatever it costs).
List<DetectorSource> buildingDetectors() => [
      for (final b in Detectors.buildings.entries)
        for (final m in b.value.entries) DetectorSource(b.key.name, m.key.name, m.value, building: true),
    ];

/// Check (c) for one stealth unit: the detectors that find it from [minDetectionTiles] tiles or more and cost no more than it (or
/// are buildings).
class StealthCheck {
  final UnitRow unit;
  final List<DetectorSource> detectors;

  /// Every source of the unit's medium, with what it finds, for the report (the ones that do not qualify are listed as information).
  final List<DetectorSource> others;

  const StealthCheck(this.unit, this.detectors, this.others);

  bool get holds => detectors.isNotEmpty;
}

/// Check (c) over every stealth unit of [rows]: the detectors are [units] (every unit type with a detection range, armed or not:
/// the `mobileRadar` and the `awacs` are unarmed) and [buildings].
List<StealthCheck> stealthChecks(List<UnitRow> rows, {List<DetectorSource> units = const [], List<DetectorSource> buildings = const []}) {
  final out = <StealthCheck>[];
  for (final row in rows) {
    final s = row.stealth;
    if (s == null) continue;
    final all = [for (final d in [...units, ...buildings]) if (d.medium == s.medium) d];
    bool qualifies(DetectorSource d) => d.rangeVs(s.signature) >= minDetectionTiles && (d.building || d.cost <= row.cost);
    out.add(StealthCheck(row, [for (final d in all) if (qualifies(d)) d], [for (final d in all) if (!qualifies(d)) d]));
  }
  return out;
}

/// The lines of check (c) of the report: the detectors of every stealth unit, with the range at which each finds it and its cost.
List<String> renderStealthChecks(List<StealthCheck> checks) => [
      for (final c in checks)
        '- ${c.holds ? 'ok  ' : 'FAIL'} ${c.unit.type.name} (${c.unit.stealth!.medium}, signature ${c.unit.stealth!.signature}, cost ${c.unit.cost}): '
            '${c.detectors.isEmpty ? 'no detector finds it from $minDetectionTiles tiles at its price' : c.detectors.map((d) => _describe(d, c.unit)).join(', ')}'
            '${c.others.isEmpty ? '' : '; not counted: ${c.others.map((d) => _describe(d, c.unit)).join(', ')}'}',
    ];

String _describe(DetectorSource d, UnitRow target) =>
    '${d.name}${d.building ? ' (building)' : ' (cost ${d.cost})'} from ${d.rangeVs(target.stealth!.signature)} tiles';
