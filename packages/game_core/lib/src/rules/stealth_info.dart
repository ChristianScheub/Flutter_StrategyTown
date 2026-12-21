import '../models/game/game_state.dart';
import '../models/units/stealth.dart';
import '../models/units/unit.dart';
import 'stealth_rules.dart';

/// What the unit panel says about stealth (arsenal concept, 6.4 "Unit panel", stage 2, PR 2.5): the view-model of one unit, derived from
/// `UnitSpec.stealth`/`detects`, the technologies of the owner and the exposure window of `StealthRules`. It holds no rule of its own.
class StealthInfo {
  /// The medium the unit hides in and its signature (null: an ordinary unit).
  final Stealth? stealth;

  /// Rounds that the unit stays exposed after it struck (0: it is concealed, or found only while a detector covers it).
  final int exposedRounds;

  /// The farthest tile at which the best detector that exists finds this unit (range minus signature, at least 1); a unit next to it
  /// always finds it. 0 for an ordinary unit.
  final int farthestFound;

  /// What the unit itself detects, per medium: the base range plus the bonus of its owner's technologies.
  final List<({StealthMedium medium, int range})> detects;

  const StealthInfo({required this.stealth, required this.exposedRounds, required this.farthestFound, required this.detects});

  /// Whether the panel has a stealth line to show.
  bool get any => stealth != null || detects.isNotEmpty;

  /// The words for a medium ("submerged", "low observable", "infiltrator").
  static String mediumLabel(StealthMedium m) => switch (m) {
        StealthMedium.submerged => 'submerged',
        StealthMedium.lowObservable => 'low observable',
        StealthMedium.infiltrator => 'infiltrator',
      };

  static StealthInfo of(GameState state, Unit unit) {
    final spec = unit.spec;
    final s = spec.stealth;
    final left = (unit.combatCapability?.exposedRound ?? 0) - state.turn;
    return StealthInfo(
      stealth: s,
      exposedRounds: s != null && left > 0 ? left : 0,
      farthestFound: s == null ? 0 : StealthRules.rangeOf(StealthRules.maxBase(s.medium), 0, s.signature),
      detects: [
        for (final e in spec.detects.entries)
          (medium: e.key, range: e.value + StealthRules.bonusOf(state, unit.ownerID, e.key)),
      ],
    );
  }
}
