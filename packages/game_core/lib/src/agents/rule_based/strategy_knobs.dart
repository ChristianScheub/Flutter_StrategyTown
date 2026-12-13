/// Thirteen dials that bend the rule AI's decisions, each from -1 to +1 with 0
/// meaning "as the rules always did". They are what a doctrine is made of and
/// what the neural network sets: the network chooses the big decisions, the
/// modules carry them out.
class StrategyKnobs {
  /// How early and readily it attacks (profile aggressiveness +-0.4).
  final double aggression;

  /// How much it holds back for safety (profile caution +-0.4).
  final double caution;

  /// Pace of founding cities (target x 0.5 .. 1.5).
  final double expansion;

  /// Size of the army it wants (x 0.6 .. 1.4).
  final double armySize;

  /// Weight of land and defence technologies in the research order.
  final double martialResearch;

  /// Weight of naval and air technologies in the research order.
  final double navalAirResearch;

  /// Share of ranged soldiers in the army (-1: close combat, +1: ranged).
  final double ranged;

  /// How many siege weapons it builds (x 0.4 .. 1.6).
  final double siege;

  /// How many aircraft it keeps (x 0.2 .. 1.8).
  final double air;

  /// How many warships it keeps (x 0.2 .. 1.8).
  final double sea;

  /// Willingness to accept and offer non-aggression pacts.
  final double pacts;

  /// Willingness to accept and offer alliances.
  final double alliances;

  /// Whom to attack: -1 the nearest, +1 the weakest wherever it is.
  final double targetWeak;

  /// How little of an edge it needs to start a war (attack ratio x 1.3 .. 0.7).
  final double eagerness;

  const StrategyKnobs({
    this.aggression = 0,
    this.caution = 0,
    this.expansion = 0,
    this.armySize = 0,
    this.martialResearch = 0,
    this.navalAirResearch = 0,
    this.ranged = 0,
    this.siege = 0,
    this.air = 0,
    this.sea = 0,
    this.pacts = 0,
    this.alliances = 0,
    this.targetWeak = 0,
    this.eagerness = 0,
  });

  static const neutral = StrategyKnobs();

  /// How many numbers a network must give.
  static const int count = 14;

  /// From a list of [count] numbers (each clamped to -1..1).
  factory StrategyKnobs.fromList(List<double> v) {
    double k(int i) => i < v.length ? v[i].clamp(-1.0, 1.0) : 0.0;
    return StrategyKnobs(
      aggression: k(0),
      caution: k(1),
      expansion: k(2),
      armySize: k(3),
      martialResearch: k(4),
      navalAirResearch: k(5),
      ranged: k(6),
      siege: k(7),
      air: k(8),
      sea: k(9),
      pacts: k(10),
      alliances: k(11),
      targetWeak: k(12),
      eagerness: k(13),
    );
  }

  List<double> toList() => [
        aggression, caution, expansion, armySize, martialResearch, navalAirResearch, ranged,
        siege, air, sea, pacts, alliances, targetWeak, eagerness,
      ];

  // ---- what the modules read -------------------------------------------------------

  double get citiesFactor => 1 + 0.5 * expansion;
  double get armyFactor => 1 + 0.4 * armySize;
  double get siegeFactor => 1 + 0.6 * siege;
  double get airFactor => 1 + 0.8 * air;
  double get seaFactor => 1 + 0.8 * sea;

  /// Ships and aircraft kept at least, whatever the army (0 for neutral dials).
  int get seaBase => (2 * sea).floor().clamp(0, 2);
  int get airBase => (2 * air).floor().clamp(0, 2);

  /// Bombers kept per fighter (1 for neutral dials): bombers break the towers
  /// that have no flak, so a love for aircraft means more of them.
  double get bomberShare => 1 + (air > 0 ? air : 0);

  /// How soon the water is crossed: the army needed, the rounds waited and
  /// the rounds before looking over the water are multiplied by this
  /// (below 1 with a love for the sea).
  double get seaPace => 1 - 0.4 * sea;

  /// Added to the penalty of an attack (negative: attacks with a smaller edge).
  double get attackBoldness => -0.3 * eagerness;

  /// Weight of the distance in choosing a target (lower: distance counts less).
  double get distanceWeight => 0.8 * (1 - 0.8 * targetWeak);

  /// The wish for ranged soldiers as a share of the army (0.2 .. 0.8).
  double get rangedShare => 0.5 + 0.3 * ranged;

  /// Whether it takes part in pacts (accepts and offers) at all.
  bool get likesPacts => pacts > -0.5;
  bool get offersPacts => pacts > -0.1;
  bool get likesAlliances => alliances > -0.5;
  bool get offersAlliances => alliances > -0.1;

  /// A named doctrine, for the rule AI and for tests.
  static const rusher = StrategyKnobs(aggression: 0.7, eagerness: 0.6, armySize: 0.5, expansion: -0.3, ranged: -0.3, martialResearch: 0.6, pacts: -0.6, targetWeak: 0.4);
  static const turtle = StrategyKnobs(aggression: -0.4, caution: 0.7, armySize: 0.2, siege: 0.4, martialResearch: 0.5, pacts: 0.6, alliances: 0.5, eagerness: -0.4);
  static const boomer = StrategyKnobs(expansion: 0.8, armySize: -0.3, caution: 0.3, aggression: -0.2, pacts: 0.7, alliances: 0.3, eagerness: -0.3);
  static const skyAndSea = StrategyKnobs(navalAirResearch: 0.9, air: 1.0, sea: 0.9, martialResearch: -0.2, siege: -0.2);
  static const raider = StrategyKnobs(aggression: 0.5, ranged: -0.7, armySize: 0.2, targetWeak: 0.8, eagerness: 0.4, air: 0.3);
}
