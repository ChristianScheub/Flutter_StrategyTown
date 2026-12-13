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

/// The two knobs that shape how an AI player behaves, plus presets.
///
/// Both run from 0 to 1. They only scale thresholds in the plan (when to
/// attack, how big the army and the reserves are); the behaviour itself is the
/// same for every setting.
class AiProfile {
  /// How early and how readily the AI attacks. Higher attacks with a smaller
  /// advantage and earlier.
  final double aggressiveness;

  /// How much the AI holds back for safety: bigger reserves and army relative
  /// to the perceived threat.
  final double caution;

  /// Whether the AI researches: it builds a library and universities,
  /// researches technologies and trains the units they unlock. Without it the
  /// AI plays with what everyone starts with.
  final bool researches;

  /// Extras on top of the rules (none for the normal levels).
  final AiHandicap handicap;

  /// How much diplomacy it uses.
  final DiplomacyLevel diplomacy;

  /// What it does with deals in a game with deep diplomacy, by level (one
  /// table): Very easy nothing, Easy takes simple payments and tribute, every
  /// other level takes and offers everything (see [DealPolicy]).
  DealPolicy get dealPolicy => switch (diplomacy) {
        DiplomacyLevel.basic => DealPolicy.none,
        DiplomacyLevel.full => DealPolicy.simplePayments,
        DiplomacyLevel.smart => DealPolicy.all,
      };

  /// What it remembers of the others' deeds in a game with deep diplomacy, by
  /// level (one table, here): Very easy nothing (its diplomacy is war and
  /// peace only); Easy conquests and betrayal; every other level (Medium,
  /// Very hard, Hard, the Hard rules and the next version) everything, with
  /// the situation and the others' reputation. The Adaptive AI's network sees
  /// none of it: it plays the Hard rules on top of its own decisions.
  DiplomacyMemory get diplomacyMemory => switch (diplomacy) {
        DiplomacyLevel.basic => DiplomacyMemory.none,
        DiplomacyLevel.full => DiplomacyMemory.conquestAndBetrayal,
        DiplomacyLevel.smart => DiplomacyMemory.all,
      };

  /// Whether a neural network makes its big decisions.
  final bool neural;

  /// Whether it picks a doctrine (a setting of the strategy dials) from what
  /// it sees and changes it when the game turns.
  final bool doctrines;

  /// Whether it plays with the improved strategic and tactical logic
  /// (threat-aware targets, better attack timing, focused fire and so on).
  final bool advanced;

  /// Whether it also plays the parts still in development on top of
  /// [advanced] (the level mediumNext), compared in tournaments with
  /// mediumEnhanced before they are taken over.
  final bool next;
  /// How erratic it plays (0 = not at all): now and then it declares war out of
  /// the blue, answers offers at random, sends its army on a sudden raid or moves
  /// a unit for no reason, as a person or a language model might. 1 is the usual
  /// strength of it. Used for test opponents (see `ErraticAgent`).
  final double noise;

  /// The name of a doctrine this player keeps all game (a test opponent that
  /// always digs in or always rushes), or null to let it choose by the situation.
  /// Only used with [doctrines].
  final String? fixedDoctrine;

  const AiProfile({
    required this.aggressiveness,
    required this.caution,
    this.researches = false,
    this.handicap = AiHandicap.none,
    this.diplomacy = DiplomacyLevel.basic,
    this.neural = false,
    this.doctrines = false,
    this.advanced = false,
    this.next = false,
    this.noise = 0,
    this.fixedDoctrine,
  });

  AiProfile copyWith(
          {double? aggressiveness,
          double? caution,
          bool? researches,
          AiHandicap? handicap,
          DiplomacyLevel? diplomacy,
          bool? neural,
          bool? doctrines,
          bool? advanced,
          bool? next,
          double? noise,
          String? fixedDoctrine}) =>
      AiProfile(
        aggressiveness: aggressiveness ?? this.aggressiveness,
        caution: caution ?? this.caution,
        researches: researches ?? this.researches,
        handicap: handicap ?? this.handicap,
        diplomacy: diplomacy ?? this.diplomacy,
        neural: neural ?? this.neural,
        doctrines: doctrines ?? this.doctrines,
        advanced: advanced ?? this.advanced,
        next: next ?? this.next,
        noise: noise ?? this.noise,
        fixedDoctrine: fixedDoctrine ?? this.fixedDoctrine,
      );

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
}

/// Parts of the improved logic ([AiProfile.advanced]) that a tournament can
/// switch off one by one, to measure what each is worth. All are on in play.
class AiExperiment {
  AiExperiment._();

  /// Names of the parts that are off (e.g. 'campaign', 'evade').
  static final Set<String> off = {};

  static bool on(String part) => !off.contains(part);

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
