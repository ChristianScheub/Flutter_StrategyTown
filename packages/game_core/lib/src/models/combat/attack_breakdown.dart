import '../../rules/air/air_ground.dart';
import '../../rules/era_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/garrison_rules.dart';
import '../../rules/laser_defence_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/stealth_rules.dart';
import '../../rules/strike_rules.dart';
import '../../rules/veteran_rules.dart';
import '../buildings/building.dart';
import '../game/game_state.dart';
import '../units/unit.dart';
import 'combat_system.dart';
import 'counter_table.dart';

/// One line of the fight preview.
class BreakdownLine {
  /// What it is: 'base', 'defence', 'garrison', 'era', 'rank', 'tech',
  /// 'kind', 'stealth', 'sword', 'defender_rank', 'defender_tech'.
  final String key;
  final String label;

  /// Defence points it adds (0 for the other lines).
  final int points;

  /// The factor it puts on the damage (1.0: none, 1.15 is +15 %).
  final double factor;

  /// The attack value, for the line 'base'.
  final int value;

  const BreakdownLine(this.key, this.label, {this.points = 0, this.factor = 1.0, this.value = 0});

  /// Whether the line changes the fight (a line of 0 points and factor 1 is
  /// only informative).
  bool get active => points != 0 || factor != 1.0;

  @override
  String toString() => '$label${value != 0 ? ' $value' : ''}${points != 0 ? ' +$points def' : ''}'
      '${factor != 1.0 ? ' x${factor.toStringAsFixed(2)}' : ''}';
}

/// What goes into one attack of a unit on a unit, step by step, as the
/// rules work it out ([CombatSystem.performAttack]):
///
///  1. the attack value of the attacker;
///  2. less 5 % per defence point of the defender (its own, garrison, era
///     gap and rank), at most 80 % less: [raw];
///  3. times 1 + the technology bonus of the attacker (research and mastery,
///     together at most +150 %);
///  4. times the factor of the attacker's rank ([rankAttack]);
///  5. times the kind factor, times the stealth strike of an attacker that is not exposed ([stealth]), divided by 1 + the defender's
///     technology defence;
///  6. times the magic sword; rounded, at least 1.
///
/// [damage] is what the fight does (a test holds it equal to the real fight).
class AttackBreakdown {
  final int baseAttack;

  /// The defender's own defence, and what each source adds.
  final int defenceBase;
  final int garrison;

  /// The building the defender stands in (null: none).
  final BuildingType? garrisonBuilding;
  final int eraGap;
  final int defenceRank;

  /// The damage after the defence points (step 2).
  final int raw;

  /// Whether the 80 % cap cut the defence.
  final bool defenceCapped;

  final double techAttack;
  final double rankAttack;
  final double kind;

  /// The stealth strike (6.2.2 rule 9): 1.25 for a stealth attacker that is not exposed, else 1.
  final double stealth;
  final double techDefence;
  final double sword;

  final UnitRank attackerRank;
  final UnitRank defenderRank;

  /// The damage of the attack (what [CombatSystem.performAttack] does).
  final int damage;

  /// What the area of the attack takes besides the aimed target (empty for a unit without a splash, [CombatSystem.splashHits]).
  final List<StackHit> splash;

  final List<BreakdownLine> lines;

  const AttackBreakdown({
    required this.baseAttack,
    required this.defenceBase,
    required this.garrison,
    required this.garrisonBuilding,
    required this.eraGap,
    required this.defenceRank,
    required this.raw,
    required this.defenceCapped,
    required this.techAttack,
    required this.rankAttack,
    required this.kind,
    this.stealth = 1.0,
    required this.techDefence,
    required this.sword,
    required this.attackerRank,
    required this.defenderRank,
    required this.damage,
    required this.lines,
    this.splash = const [],
  });

  /// All the defence points of the defender against this attacker.
  int get defencePoints => defenceBase + garrison + eraGap + defenceRank;

  factory AttackBreakdown.of(GameState state, Unit attacker, Unit defender) {
    // A parked aircraft has no defence, and the highest counter is against it.
    final parked = AirGround.isParked(state, defender);
    final garrisonBuilding = parked ? null : GarrisonRules.buildingOf(state, defender);
    final garrison = garrisonBuilding == null ? 0 : GarrisonRules.of(garrisonBuilding).$1;
    final era = parked ? 0 : EraRules.gapDefence(state, attacker.ownerID, defender.ownerID, defender.position);
    final rankPoints = parked ? 0 : VeteranRules.defencePoints(defender);
    final ownDefence = parked ? 0 : defender.defenseValue;
    final raw = parked ? attacker.attackValue : CombatSystem.rawDamage(state, attacker, defender);
    final points = ownDefence + garrison + era + rankPoints;
    final techA = ResearchRules.attackBonus(state, attacker.ownerID, attacker.type);
    final rankA = VeteranRules.attackFactor(attacker);
    final kind = parked ? CounterTable.maxMatchup : CounterTable.matchup(attacker.spec, defender.spec);
    final stealth = StealthRules.strikeFactor(state, attacker);
    final techD = ResearchRules.defenceBonus(state, defender.ownerID, defender.type);
    final sword = EventRules.attackFactor(state, attacker);
    final laser = LaserDefenceRules.factorAgainstDrone(state, attacker, defender);
    final interception = StrikeRules.interceptionFactor(state, defender.position, attacker, defender.ownerID);
    final damage = CombatSystem.attackDamage(state, attacker, defender);
    final aRank = VeteranRules.rankOf(attacker), dRank = VeteranRules.rankOf(defender);
    final capped = points * 0.05 > GarrisonRules.maxReduction;
    final splash = CombatSystem.splashHits(state, attacker, defender);
    return AttackBreakdown(
      baseAttack: attacker.attackValue,
      defenceBase: ownDefence,
      garrison: garrison,
      garrisonBuilding: garrisonBuilding?.type,
      eraGap: era,
      defenceRank: rankPoints,
      raw: raw,
      defenceCapped: capped,
      techAttack: techA,
      rankAttack: rankA,
      kind: kind,
      stealth: stealth,
      techDefence: techD,
      sword: sword,
      attackerRank: aRank,
      defenderRank: dRank,
      damage: damage,
      splash: splash,
      lines: [
        BreakdownLine('base', 'Attack', value: attacker.attackValue),
        BreakdownLine('defence', 'Defence', points: ownDefence),
        if (garrison > 0) BreakdownLine('garrison', _garrisonLabel(garrisonBuilding!.type), points: garrison),
        if (era > 0) BreakdownLine('era', 'Era gap', points: era),
        if (rankPoints > 0) BreakdownLine('defender_rank', '${dRank.label} defender', points: rankPoints),
        if (capped) const BreakdownLine('cap', 'Defence capped at 80%'),
        if (techA != 0) BreakdownLine('tech', 'Technology', factor: 1 + techA),
        if (rankA != 1.0) BreakdownLine('rank', '${aRank.label} attacker', factor: rankA),
        if (kind != 1.0) BreakdownLine('kind', 'Counter', factor: kind),
        if (stealth != 1.0) BreakdownLine('stealth', 'Stealth strike', factor: stealth),
        if (techD != 0) BreakdownLine('defender_tech', 'Defender technology', factor: 1 / (1 + techD)),
        if (sword != 1.0) BreakdownLine('sword', 'Magic sword', factor: sword),
        if (laser != 1.0) BreakdownLine('laser', 'Laser defence', factor: laser),
        if (interception < 1.0) BreakdownLine('interception', 'Missile interception', factor: interception),
        if (splash.isNotEmpty) BreakdownLine('splash', splash.length == 1 ? 'Also hits 1 unit' : 'Also hits ${splash.length} units'),
      ],
    );
  }

  static String _garrisonLabel(BuildingType type) => switch (type) {
        BuildingType.defensiveTower => 'Tower',
        BuildingType.barracks => 'Barracks',
        BuildingType.wall => 'Wall',
        _ => 'Garrison',
      };
}
