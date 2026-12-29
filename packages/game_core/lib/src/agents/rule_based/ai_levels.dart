import '../../models/ai/ai_difficulty.dart';
import 'ai_profile.dart';

/// The computer player levels: every value of every level, in one place.
///
/// Every level plays the same rules with the same modules. They differ only
/// by the dials of [AiProfile] (see the documentation of each field there):
///
/// * reaction: rounds before it defends its cities / seizes a chance,
/// * ambition: how much it wants (army, settling, towers, war aims),
/// * coordination: loose groups, waves, gathered waves, or all fronts at once,
/// * tactics: how finely its units fight,
/// * research, style (fixed or adapting doctrine), diplomacy, head start,
/// * arsenal: how well it uses the later content (counters, stealth, missiles),
/// * coalition: whether it teams up with others against a player who pulls ahead.
///
/// What every switch does: `docs/ai_levels.md`. Tuning the ladder means editing
/// this file; the modules read the dials, never a level.
class AiLevels {
  AiLevels._();

  /// The head starts by name. Which level has which is written once, in [AiDifficulty].
  static const headStart = AiHandicap.headStart;
  static const headStartWithSight = AiHandicap.headStartWithSight;

  //                         reaction    ambition coordination          tactics                research style               diplomacy             arsenal                coalition head start
  //                         def chance
  static final veryEasy = _row(1, 3, 0.2, Coordination.loose,    TacticsLevel.basic,    false, StyleMode.fixed,    DiplomacyLevel.basic, ArsenalSkill.none,     false,    AiDifficulty.veryEasy.handicap);
  static final easy     = _row(1, 2, 0.4, Coordination.waves,    TacticsLevel.basic,    true,  StyleMode.fixed,    DiplomacyLevel.full,  ArsenalSkill.none,     false,    AiDifficulty.easy.handicap);
  static final medium   = _row(0, 1, 0.6, Coordination.gathered, TacticsLevel.standard, true,  StyleMode.fixed,    DiplomacyLevel.smart, ArsenalSkill.basic,    false,    AiDifficulty.medium.handicap);
  static final hard     = _row(0, 0, 1.0, Coordination.full,     TacticsLevel.full,     true,  StyleMode.adaptive, DiplomacyLevel.smart, ArsenalSkill.advanced, true,     AiDifficulty.hardRules.handicap);
  static final veryHard = _row(0, 0, 1.0, Coordination.full,     TacticsLevel.full,     true,  StyleMode.adaptive, DiplomacyLevel.smart, ArsenalSkill.advanced, true,     AiDifficulty.mediumEnhanced.handicap);

  /// The Adaptive AI: Hard (its arsenal skill too), and a trained network sets the strategy dials
  /// (ambition and style among them) on top of the doctrine.
  static final adaptive = hard.copyWith(neural: true);

  /// Not offered: Hard (its arsenal skill too) with the parts still on trial (`next`).
  static final hardNext = hard.copyWith(next: true);

  // ---- what ambition switches on, and from which value ----------------------------
  // The continuous part: attack eagerness 0.3 + 0.3 x ambition (0.6 at 1),
  // settling tempo 0.7 + 0.3 x ambition. The packages come on whole.

  /// Strategic army, from 0.5 (Medium and up): wealth turned into soldiers
  /// (army cap x2), up to 10 recruits a round, two barracks per step,
  /// architects for towers, towers at every city (DefenceModule), upgrades by
  /// payback (UpgradeModule; below it: surplus up to level 3).
  static const strategicArmy = AmbitionPackage(0.5, 'strategic army');

  /// Plays to win, from 0.8 (Hard and up): settles past ten cities (two
  /// settlers when rich), more towers (at the library, at rich works, when
  /// rich, catching up at threatened cities), keeps up with the largest rival
  /// army, turns hoarded food into soldiers, war aims (no peace while winning
  /// or with the last rival, a truce kept to build up), war when it sees its
  /// chance, and gives an army with no enemy in reach something to do
  /// (`IdleArmy`).
  static const playsToWin = AmbitionPackage(0.8, 'plays to win');

  // ---- what coordination sets --------------------------------------------------------

  /// Fighters an attack needs at least, by coordination.
  static int waveSize(Coordination c) => c == Coordination.loose ? 3 : 6;

  // ---- the continuous part of ambition ----------------------------------------------

  /// The attack eagerness ([AiProfile.aggressiveness]) of an ambition.
  static double aggressivenessFor(double ambition) => (0.3 + 0.3 * ambition).clamp(0.05, 1.0);

  /// Caution is the same on every level.
  static const double caution = 0.6;

  /// One row of the table: the dials of a level as a profile.
  static AiProfile _row(int reactionDefence, int reactionChance, double ambition, Coordination coordination,
          TacticsLevel tactics, bool researches, StyleMode style, DiplomacyLevel diplomacy, ArsenalSkill arsenal,
          bool coalitions, AiHandicap handicap) =>
      AiProfile(
        aggressiveness: aggressivenessFor(ambition),
        caution: caution,
        reactionDefence: reactionDefence,
        reactionChance: reactionChance,
        ambition: ambition,
        coordination: coordination,
        tactics: tactics,
        style: style,
        researches: researches,
        diplomacy: diplomacy,
        arsenal: arsenal,
        coalitions: coalitions,
        handicap: handicap,
      );
}
