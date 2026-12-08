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

  const AiProfile({
    required this.aggressiveness,
    required this.caution,
    this.researches = false,
  });

  AiProfile copyWith({double? aggressiveness, double? caution, bool? researches}) => AiProfile(
        aggressiveness: aggressiveness ?? this.aggressiveness,
        caution: caution ?? this.caution,
        researches: researches ?? this.researches,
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
