import '../../models/game/game_state.dart';
import '../../rules/diplomacy_opinion.dart';
import 'deal_policy.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';

/// How much diplomacy an AI uses. All levels share the same module; the level
/// only says which of its rules are on.
enum DiplomacyLevel {
  /// War and peace only: it declares war when it would attack, and makes peace
  /// when it is losing.
  basic,

  /// Also pacts and alliances, offered and accepted, and distrust of traitors.
  full,

  /// Also plays them: agrees targets with its allies, picks partners by
  /// strength and may betray an ally when that wins the game.
  smart,
}

/// What an AI gets on top of the rules: more at the start, and farther sight.
/// A way to make an AI stronger without changing how it plays (a handicap in
/// its favour), and a way to try out what a better level could look like.
class AiHandicap {
  /// Start resources, times this (1 = as everyone).
  final double resourceFactor;

  /// How much farther than the usual 12 tiles the AI sees.
  final int visionBonus;

  /// Settlers on top of the one everybody starts with.
  final int extraSettlers;

  /// Every resource starts at least at this amount (0 = no floor).
  final int resourceFloor;

  const AiHandicap(
      {this.resourceFactor = 1, this.visionBonus = 0, this.extraSettlers = 0, this.resourceFloor = 0});

  static const none = AiHandicap();

  bool get isNone => resourceFactor == 1 && visionBonus == 0 && extraSettlers == 0 && resourceFloor == 0;

  /// Gives [playerId] the start resources and settlers of [handicap]: more of
  /// each resource, and the extra settlers next to its first settler.
  static GameState applyAtStart(GameState state, String playerId, AiHandicap handicap) {
    var s = state;
    if (handicap.resourceFactor != 1 || handicap.resourceFloor > 0) {
      var res = s.getPlayerResources(playerId);
      for (final t in ResourceType.values) {
        final have = res.getAmount(t);
        var extra = (have * (handicap.resourceFactor - 1)).round();
        final floorGap = handicap.resourceFloor - (have + extra);
        if (floorGap > 0) extra += floorGap;
        if (extra > 0) res = res.add(t, extra);
      }
      s = s.updatePlayerResources(playerId, res);
    }
    if (handicap.extraSettlers > 0) {
      final first = s.units.where((u) => u.ownerID == playerId && u.type == UnitType.settler).firstOrNull;
      if (first != null) {
        s = s.copyWith(units: [
          ...s.units,
          for (var i = 0; i < handicap.extraSettlers; i++)
            UnitFactory.createUnit(UnitType.settler, first.position, ownerID: playerId, currentTurn: s.turn),
        ]);
      }
    }
    return s;
  }
}

/// How well a computer player's army acts together (one of the level dials,
/// see `AiLevels`). Every step avoids mistakes; a higher one adds parts.
enum Coordination {
  /// Attacks as soon as a small group (see `AiLevels.waveSize`) is ready.
  loose,

  /// Attacks in waves of the usual size.
  waves,

  /// Gathers before it storms: one city as the goal of the whole army
  /// (campaign), waits at the edge of tower reach (staging), siege towers,
  /// splits the army into defenders and attackers.
  gathered,

  /// All of it, on every front at once: one group per enemy group, field war,
  /// counter-strikes, siege crews and a siege army sized to breach every
  /// tower, air power, and joining its allies' wars.
  full;

  bool atLeast(Coordination other) => index >= other.index;
}

/// How finely the units of a computer player fight (one of the level dials).
/// None of the steps walks into a mistake: every one keeps single units out of
/// the reach of a stronger group and pulls back badly hurt ones.
enum TacticsLevel {
  /// Hits the nearest enemy in reach.
  basic,

  /// Focused fire (kills first, then the most dangerous), free hits on any
  /// enemy in reach, and closing in to strike first.
  standard,

  /// Also evades a stronger group before it strikes, hits and steps back
  /// (kiting), and reckons who moves before its next turn.
  full;

  bool atLeast(TacticsLevel other) => index >= other.index;
}

/// How well a computer player uses the content of the arsenal concept (counter units, stealth, cyber warfare, missiles and
/// the rest, `docs/concept/arsenal/ConceptArsenal.md`, 6.5). A difficulty gradient (how well a level uses the content),
/// **not** a feature switch: the units, technologies and buildings exist for everybody. One dial per level in `AiLevels`:
/// Very easy and Easy `none`, Medium `basic`, Hard, Very hard, the Adaptive AI and the development level `advanced`.
///
/// Stage 0 added the dial (D-27); the getters that the modules read are added by the stage of the module that reads them (stage 1:
/// `counterWeight`; later `wantsDetectors`, `crossesCovertly`, and so on), so that a module never compares a level.
enum ArsenalSkill {
  /// Units are chosen as before the concept (Very easy and Easy).
  none,

  /// Counter-aware training, detectors, missiles (Medium).
  basic,

  /// Everything, including the covert crossing, the hack, spies, gas, carriers, the upgrade of units and the last resort
  /// of nuclear use (Hard and up).
  advanced;

  bool get spies => this == ArsenalSkill.advanced;

  bool get usesGas => this == ArsenalSkill.advanced;

  bool atLeast(ArsenalSkill other) => index >= other.index;

  /// How much of the counter table the unit picker and the strength comparisons use (stage 1, `CounterPicker`, `AiView.matchupPower`):
  /// 0 (the level chooses as before the concept), 0.5 or 1.0.
  double get counterWeight => switch (this) {
        ArsenalSkill.none => 0.0,
        ArsenalSkill.basic => 0.5,
        ArsenalSkill.advanced => 1.0,
      };

  /// Whether the level hacks the research of a rival (stage 4, `CyberModule`): builds the data centre, researches `cyber_warfare` early and
  /// pays for a hack at the rival that leads in research. Only at `advanced`.
  bool get hacks => this == ArsenalSkill.advanced;

  /// Whether the level guards its research against the hacks of others (stage 4): `cryptography` and then `firewalls` come first once a rival
  /// has `cyber_warfare`. From `basic`.
  bool get guardsResearch => atLeast(ArsenalSkill.basic);

  /// Whether a fleet supports four or more aircraft with a carrier.
  bool get usesCarriers => this == ArsenalSkill.advanced;

  /// Whether the level sends stealth units across closed land with the covert flag (stage 2, `CovertModule`): only at `advanced`. Below it every
  /// module plans a stealth unit like any ordinary unit, so no incident arises from a computer player of Very easy to Medium.
  bool get crossesCovertly => this == ArsenalSkill.advanced;

  /// Whether the level asks for detectors (a destroyer) once a stealth unit has been seen (stage 2, `FleetModule`): from `basic`.
  bool get wantsDetectors => atLeast(ArsenalSkill.basic);

  bool get usesMissiles => atLeast(ArsenalSkill.basic);
  bool get upgradesUnits => this == ArsenalSkill.advanced;
  bool get usesStrategicStrikes => atLeast(ArsenalSkill.advanced);

  /// Whether this level protects the AGI race and treats its leader as a
  /// diplomatic and military threat (stage 15).
  bool get watchesResearchRace => atLeast(ArsenalSkill.basic);
}

/// Where the strategy dials (`StrategyKnobs`) of a computer player come from.
enum StyleMode {
  /// No doctrine: the dials are set from outside (a network's training, tests).
  neutral,

  /// One doctrine, chosen at the start (or by the player), kept all game.
  fixed,

  /// A doctrine chosen from the situation and changed when the game turns.
  adaptive,
}

/// A set of behaviours that [AiProfile.ambition] switches on whole from
/// [threshold] on (see `AiLevels.strategicArmy`, `AiLevels.playsToWin`).
class AmbitionPackage {
  final double threshold;
  final String name;
  const AmbitionPackage(this.threshold, this.name);
}

/// The settings of one computer player: the dials of its level (see
/// `AiLevels`, where every level's values are) plus test-only extras.
///
/// Every level plays the same rules and modules; the dials only say how
/// quickly, how ambitiously and how finely it plays.
class AiProfile {
  /// How early and how readily the AI attacks (0..1). Higher attacks with a
  /// smaller advantage and earlier. The levels derive it from [ambition].
  final double aggressiveness;

  /// How much the AI holds back for safety: bigger reserves and army relative
  /// to the perceived threat.
  final double caution;

  /// Rounds before the AI defends its own cities against enemies at their
  /// door (0: at once). At most 1: a player must never look defenceless.
  final int reactionDefence;

  /// Rounds before the AI seizes a chance: an attack, a counter-strike, a
  /// field war, or arming because a neighbour grows dangerous (0: at once).
  final int reactionChance;

  /// How much the AI wants (0..1; above 1 only on trial): the size of its
  /// army, how fast it settles, how much it puts into towers and how firmly it
  /// holds its war aims. Parts come on whole at the thresholds of the
  /// [AmbitionPackage]s.
  final double ambition;

  /// How well the army acts together.
  final Coordination coordination;

  /// How finely the units fight.
  final TacticsLevel tactics;

  /// Where the strategy dials come from: a fixed or an adapting doctrine, or
  /// from outside.
  final StyleMode style;

  /// Whether the AI researches: it builds a library and universities,
  /// researches technologies and trains the units they unlock. Without it the
  /// AI plays with what everyone starts with.
  final bool researches;

  /// A head start (none for most levels).
  final AiHandicap handicap;

  /// How much diplomacy it uses.
  final DiplomacyLevel diplomacy;

  /// How well it uses the content of the arsenal concept ([ArsenalSkill]); stage 1 reads it (`CounterPicker`, `AiView.matchupPower`,
  /// `AirModule`), later stages add readers.
  final ArsenalSkill arsenal;

  /// Whether it stands with others against a player who pulls ahead (see `DiplomacyModule`): it offers alliances to the
  /// others who trail that player and, with an ally, goes to war with the leader.
  final bool coalitions;

  /// What it does with deals, by level (one
  /// table): Very easy nothing, Easy takes simple payments and tribute, every
  /// other level takes and offers everything (see [DealPolicy]).
  DealPolicy get dealPolicy => switch (diplomacy) {
        DiplomacyLevel.basic => DealPolicy.none,
        DiplomacyLevel.full => DealPolicy.simplePayments,
        DiplomacyLevel.smart => DealPolicy.all,
      };

  /// What it remembers of the others' deeds, by
  /// level: Very easy nothing (its diplomacy is war and peace only); Easy
  /// conquests and betrayal; every other level everything, with the situation
  /// and the others' reputation.
  DiplomacyMemory get diplomacyMemory => switch (diplomacy) {
        DiplomacyLevel.basic => DiplomacyMemory.none,
        DiplomacyLevel.full => DiplomacyMemory.conquestAndBetrayal,
        DiplomacyLevel.smart => DiplomacyMemory.all,
      };

  /// Whether a neural network makes its big decisions.
  final bool neural;

  /// Whether it plays a doctrine (fixed or adapting) rather than dials set
  /// from outside.
  bool get doctrines => style != StyleMode.neutral;

  /// Whether ambition reaches [package].
  bool has(AmbitionPackage package) => ambition >= package.threshold;

  /// Whether it also plays the parts still in development (the level
  /// mediumNext), compared in tournaments before they are taken over.
  final bool next;

  /// How erratic it plays (0 = not at all): now and then it declares war out of
  /// the blue, answers offers at random, sends its army on a sudden raid or moves
  /// a unit for no reason, as a person or a language model might. 1 is the usual
  /// strength of it. Used for test opponents (see `ErraticAgent`).
  final double noise;

  /// The name of a doctrine this player keeps all game (a player's pick, or a
  /// test opponent that always digs in or always rushes), or null to let it
  /// choose. Only used when it plays doctrines.
  final String? fixedDoctrine;

  /// The plain constructor is the full brain (no delays, full ambition,
  /// coordination and tactics) with dials from outside; the levels are in
  /// `AiLevels`.
  const AiProfile({
    required this.aggressiveness,
    required this.caution,
    this.reactionDefence = 0,
    this.reactionChance = 0,
    this.ambition = 1.0,
    this.coordination = Coordination.full,
    this.tactics = TacticsLevel.full,
    this.style = StyleMode.neutral,
    this.researches = false,
    this.handicap = AiHandicap.none,
    this.diplomacy = DiplomacyLevel.basic,
    this.arsenal = ArsenalSkill.none,
    this.coalitions = false,
    this.neural = false,
    this.next = false,
    this.noise = 0,
    this.fixedDoctrine,
  });

  AiProfile copyWith(
          {double? aggressiveness,
          double? caution,
          int? reactionDefence,
          int? reactionChance,
          double? ambition,
          Coordination? coordination,
          TacticsLevel? tactics,
          StyleMode? style,
          bool? researches,
          AiHandicap? handicap,
          DiplomacyLevel? diplomacy,
          ArsenalSkill? arsenal,
          bool? coalitions,
          bool? neural,
          bool? next,
          double? noise,
          String? fixedDoctrine}) =>
      AiProfile(
        aggressiveness: aggressiveness ?? this.aggressiveness,
        caution: caution ?? this.caution,
        reactionDefence: reactionDefence ?? this.reactionDefence,
        reactionChance: reactionChance ?? this.reactionChance,
        ambition: ambition ?? this.ambition,
        coordination: coordination ?? this.coordination,
        tactics: tactics ?? this.tactics,
        style: style ?? this.style,
        researches: researches ?? this.researches,
        handicap: handicap ?? this.handicap,
        diplomacy: diplomacy ?? this.diplomacy,
        arsenal: arsenal ?? this.arsenal,
        coalitions: coalitions ?? this.coalitions,
        neural: neural ?? this.neural,
        next: next ?? this.next,
        noise: noise ?? this.noise,
        fixedDoctrine: fixedDoctrine ?? this.fixedDoctrine,
      );

  /// Whether [other] has the same dials (what makes a level; test extras
  /// such as [noise] and [fixedDoctrine] aside).
  bool sameDials(AiProfile other) =>
      aggressiveness == other.aggressiveness &&
      caution == other.caution &&
      reactionDefence == other.reactionDefence &&
      reactionChance == other.reactionChance &&
      ambition == other.ambition &&
      coordination == other.coordination &&
      tactics == other.tactics &&
      style == other.style &&
      researches == other.researches &&
      diplomacy == other.diplomacy &&
      arsenal == other.arsenal &&
      coalitions == other.coalitions &&
      neural == other.neural &&
      next == other.next &&
      handicap.resourceFactor == other.handicap.resourceFactor &&
      handicap.visionBonus == other.handicap.visionBonus &&
      handicap.extraSettlers == other.handicap.extraSettlers &&
      handicap.resourceFloor == other.handicap.resourceFloor;

  /// Knob settings (how early and how hard it attacks, how careful it is).
  static const passive = AiProfile(aggressiveness: 0.3, caution: 0.4);
  static const balanced = AiProfile(aggressiveness: 0.6, caution: 0.6);
  static const aggressive = AiProfile(aggressiveness: 0.9, caution: 0.8);

  static AiProfile? preset(String name) => switch (name) {
        'passive' => passive,
        'balanced' => balanced,
        'aggressive' => aggressive,
        _ => null,
      };

  /// Own army strength must exceed the visible enemy defence by this factor.
  double get attackRatio => 1.8 - 0.8 * aggressiveness;

  /// No attack before this turn.
  int get earliestAttackTurn => (35 - 20 * aggressiveness).round();

  /// From this turn on the AI builds a barracks on its own initiative once its
  /// economy works, whatever the other players do.
  int get barracksTurn => (24 - 12 * aggressiveness).round();

  /// Food kept back (for one soldier) while the AI feels watched.
  int get wariness => (100 * caution).round();

  /// Scales the wanted army size.
  double get armyFactor => 0.7 + 0.6 * caution;

  /// Scales the pace of founding cities (1 at full ambition).
  double get settlingFactor => 0.7 + 0.3 * ambition;
}

/// Parts of the logic that a tournament can
/// switch off one by one, to measure what each is worth. All are on in play.
class AiExperiment {
  AiExperiment._();

  /// Names of the parts that are off (e.g. 'campaign', 'evade').
  static final Set<String> off = {};

  // In play nothing is off: no need to hash the name then.
  static bool on(String part) => off.isEmpty || !off.contains(part);

  /// Simulations: computer players that play without the parts 'massArmy' and
  /// 'breakPeace', to compare both ways of playing in one game. Empty in play.
  static final Set<String> oldWar = {};

  /// Simulations: computer players that work out the war target of the
  /// diplomacy anew every round, as before 'keepWarPlan', to compare both ways
  /// in one game. Empty in play.
  static final Set<String> eachRound = {};

  /// Whether [player] works out what changes slowly only every few rounds ('lightRhythm'): the war target of its
  /// diplomacy, the way out for a shut-in army and the wall to break. Not under fog of war: there
  /// the computer played worse with it (45 wins against 58 in 64 games).
  static bool lightRhythm(String player, {required bool fog}) =>
      !fog && onFor('lightRhythm', player);

  /// Simulations: computer players that may step back by land, as before
  /// 'noStepBack', to compare both ways in one game. Empty in play.
  static final Set<String> stepBack = {};

  /// Simulations: computer players that decide for every unit on its own, as
  /// before 'stackMarch', to compare both ways in one game. Empty in play.
  static final Set<String> eachUnit = {};

  /// Simulations: per part, the computer players that play without it, to
  /// compare old against new in one game. Empty in play.
  static final Map<String, Set<String>> offFor = {};

  /// Whether [player] plays with [part].
  static bool onFor(String part, String player) => on(part) && !(offFor[part]?.contains(player) ?? false);

  /// Simulations: computer players that rank the units they train by price
  /// also when rich, as before 'richArmy', to compare both ways in one game.
  /// Empty in play.
  static final Set<String> priceRanked = {};

  /// The most soldiers 'massArmy' adds to a round. A variable so that
  /// simulations can try other numbers.
  static int maxExtraRecruits = 12;

  /// Simulations: computer players that play with an improvement under fog
  /// of war still on trial (to compare it with the play without it in the
  /// same games). Empty in play: there nobody plays what is still on trial.
  static final Set<String> fogTrial = {};

  /// Whether [player] plays with the improvement on trial under fog of war.
  static bool fogNew(String player) => fogTrial.contains(player);

  /// The improvements on trial that the players of [fogTrial] play, by name
  /// (see [trial]); empty: all of them.
  static final Set<String> trialOnly = {};

  /// Whether [player] plays the improvement [name] that is on trial.
  static bool trial(String player, String name) =>
      fogTrial.contains(player) && (trialOnly.isEmpty || trialOnly.contains(name));
}
