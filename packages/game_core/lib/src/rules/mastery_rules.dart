import 'dart:math';

import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/research/mastery.dart';
import '../models/research/player_research.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import 'action_result.dart';
import 'era_rules.dart';
import 'research_rules.dart';

/// What one line of mastery is: its name, the cost of its first level and
/// whether it can be bought.
class MasteryLineInfo {
  final MasteryLine line;
  final String name;

  /// What level 1 costs (the cost of the tree technology of the same kind:
  /// Drill, Composite bows, Lances and saddles, Siege crews, Fortification,
  /// Armoured warfare, Steel hulls, Flight).
  final Map<ResourceType, int> baseCost;

  /// False for a row of the table that cannot be bought yet (none at the
  /// moment: every line can be bought).
  final bool available;

  /// Why the line cannot be bought (null when it can).
  final String? lockedReason;

  const MasteryLineInfo(this.line, this.name, this.baseCost,
      {this.available = true, this.lockedReason});
}

/// What a level of a line gives in total (shares, 0.08 = +8%).
class MasteryEffect {
  final double attack;
  final double health;
  final double towerDamage;
  final double towerHealth;
  final double wallHealth;
  final double buildingDamage;
  const MasteryEffect({
    this.attack = 0,
    this.health = 0,
    this.towerDamage = 0,
    this.towerHealth = 0,
    this.wallHealth = 0,
    this.buildingDamage = 0,
  });
}

/// The state of one line for the screens and the computer players: what it is
/// now, what the next level costs and why it cannot be bought (if it cannot).
class MasteryStatus {
  final MasteryLine line;
  final String name;
  final int level;

  /// The highest level of the main range the era allows now (2 per era,
  /// 2..10). Above level 10 the era does not matter (the tail, up to
  /// [MasteryRules.maxLevel]).
  final int eraCap;

  /// The next level (null: the line is at its last level or cannot be bought).
  final int? nextLevel;
  final Map<ResourceType, int> nextCost;

  /// Rounds the next level would take at the best free university (null when
  /// none is free or nothing can be bought).
  final int? nextTurns;

  /// Why [BuyMastery] would fail now (null: it would work), and the same in
  /// words.
  final ActionError? blocker;
  final String? reason;

  /// The level being researched now, if any, with the rounds left.
  final ActiveMastery? running;

  /// Rounds until a university is free again when all are busy (else 0).
  final int waitRounds;

  /// Unit types of the line.
  final List<UnitType> units;

  /// Total effect of the current and of the next level.
  final MasteryEffect effect;
  final MasteryEffect nextEffect;

  /// What the next level adds, in words.
  final String effectText;

  const MasteryStatus({
    required this.line,
    required this.name,
    required this.level,
    required this.eraCap,
    required this.nextLevel,
    required this.nextCost,
    required this.nextTurns,
    required this.blocker,
    required this.reason,
    required this.running,
    required this.waitRounds,
    required this.units,
    required this.effect,
    required this.nextEffect,
    required this.effectText,
  });

  bool get canBuy => blocker == null;
  bool get inTail => level >= MasteryRules.mainLevels;
}

/// Military mastery: repeatable research per line of units. The one place of
/// the numbers (effect per level, caps, costs, durations, the era gift) and of
/// the rules (docs/military-mastery.md). Technology bonuses and mastery go
/// through one sum (`ResearchRules.attackBonus`), so fights, previews and the
/// computer players' estimates use the same value.
class MasteryRules {
  MasteryRules._();

  // ---- levels and effects ------------------------------------------------------

  /// The main range: levels 1 to 10 (two per era).
  static const int mainLevels = 10;
  static const int levelsPerEra = 2;

  /// The last level of the tail.
  static const int maxLevel = 30;

  /// Each level of the main range adds this to attack and health of the units
  /// of the line (additive with the technologies in the same sum).
  static const double perLevel = 0.08;

  /// Each level of the tail adds this instead.
  static const double perTailLevel = 0.02;

  /// Attack of a unit from technologies and mastery together is never more
  /// than +150%.
  static const double attackCap = 1.5;

  /// Fortification: each level adds this to the damage and health of the
  /// player's towers and to the health of the walls (tail: [perTailLevel]).
  /// Siege: each level adds the same to the damage against buildings, on top
  /// of the attack bonus.
  static const double fortificationPerLevel = perLevel;
  static const double siegeBuildingPerLevel = perLevel;

  /// The share a line has gained at [level] (0.08 per level up to 10, then
  /// 0.02 per level).
  static double shareAt(int level) {
    if (level <= 0) return 0;
    final main = level > mainLevels ? mainLevels : level;
    final tail = level > mainLevels ? level - mainLevels : 0;
    return main * perLevel + tail * perTailLevel;
  }

  /// The eras that carry levels of the main range (two levels each: the first five), and so the eras that give a free level.
  static const int giftEras = mainLevels ~/ levelsPerEra;

  /// The highest level of the main range [era] allows: two per era (2 to 10).
  static int eraCap(int era) {
    final c = era * levelsPerEra;
    return c > mainLevels ? mainLevels : (c < levelsPerEra ? levelsPerEra : c);
  }

  /// The era (1 to [giftEras]) a level of the main range belongs to: ceil(level / 2).
  static int tierOf(int level) => (level + levelsPerEra - 1) ~/ levelsPerEra;

  // ---- the lines -----------------------------------------------------------------

  static const List<MasteryLineInfo> lines = [
    MasteryLineInfo(MasteryLine.infantry, 'Infantry', {
      ResourceType.wood: 140,
      ResourceType.stone: 100,
      ResourceType.iron: 110
    }),
    MasteryLineInfo(MasteryLine.ranged, 'Ranged', {
      ResourceType.wood: 140,
      ResourceType.stone: 100,
      ResourceType.iron: 90
    }),
    MasteryLineInfo(MasteryLine.cavalry, 'Cavalry', {
      ResourceType.wood: 150,
      ResourceType.stone: 100,
      ResourceType.iron: 110
    }),
    MasteryLineInfo(MasteryLine.siege, 'Siege', {
      ResourceType.wood: 150,
      ResourceType.stone: 110,
      ResourceType.iron: 100
    }),
    MasteryLineInfo(MasteryLine.fortification, 'Fortification', {
      ResourceType.wood: 150,
      ResourceType.stone: 200,
      ResourceType.iron: 60
    }),
    MasteryLineInfo(MasteryLine.armour, 'Armour', {
      ResourceType.wood: 300,
      ResourceType.stone: 250,
      ResourceType.iron: 300
    }),
    MasteryLineInfo(MasteryLine.navy, 'Navy', {
      ResourceType.wood: 260,
      ResourceType.stone: 200,
      ResourceType.iron: 240
    }),
    MasteryLineInfo(MasteryLine.air, 'Air', {
      ResourceType.wood: 280,
      ResourceType.stone: 240,
      ResourceType.iron: 200
    }),
  ];

  static MasteryLineInfo info(MasteryLine line) => lines[line.index];

  /// The line called [name] (null: there is none).
  static MasteryLine? lineByName(String name) {
    for (final l in MasteryLine.values) {
      if (l.name == name) return l;
    }
    return null;
  }

  /// The line of every unit type (null: no line, e.g. civilians and the
  /// commander). Only units with a combat value belong to a line, so the
  /// unarmed boats and planes (scout and fishing boat, minelayer,
  /// minesweeper, scout and transport plane) have none: a level would do
  /// nothing for them, and the screens and the autopilot count the units of
  /// a line to recommend it. Musketeers shoot (range 2): they
  /// are ranged although the technology Drill counts them as infantry; the
  /// knight rides: cavalry although Drill counts it as infantry. The tower
  /// that shoots in a fight ([UnitType.virtualTower]) belongs to the
  /// fortification line.
  static MasteryLine? lineOf(UnitType type) => switch (type) {
        UnitType.soldierTroop ||
        UnitType.mercenary ||
        UnitType.pikeman ||
        UnitType.specialForces ||
        UnitType.marines ||
        UnitType.legionary ||
        UnitType.partisan ||
        UnitType.motorizedInfantry =>
          MasteryLine.infantry,
        UnitType.archer ||
        UnitType.musketeer ||
        UnitType.machineGunTeam ||
        UnitType.antiTankGun ||
        UnitType.mobileFlak =>
          MasteryLine.ranged,
        UnitType.rider ||
        UnitType.knight ||
        UnitType.dragoon ||
        UnitType.warElephant =>
          MasteryLine.cavalry,
        UnitType.ram ||
        UnitType.cannon ||
        UnitType.rocketLauncher ||
        UnitType.selfPropelledGun ||
        UnitType.catapult ||
        UnitType.howitzer ||
        UnitType.gasArtillery =>
          MasteryLine.siege,
        UnitType.virtualTower => MasteryLine.fortification,
        UnitType.tank ||
        UnitType.tankDestroyer ||
        UnitType.heavyTank ||
        UnitType.lightTank ||
        UnitType.mechanizedInfantry ||
        UnitType.armouredCar =>
          MasteryLine.armour,
        UnitType.warship ||
        UnitType.cruiser ||
        UnitType.galleon ||
        UnitType.flakCruiser ||
        UnitType.submarine ||
        UnitType.destroyer ||
        UnitType.nuclearSubmarine ||
        UnitType.carrier ||
        UnitType.galley =>
          MasteryLine.navy,
        UnitType.fighter ||
        UnitType.bomber ||
        UnitType.patrolBomber ||
        UnitType.paratrooper ||
        UnitType.attackHelicopter ||
        UnitType.stealthFighter ||
        UnitType.stealthBomber ||
        UnitType.airship ||
        UnitType.jetFighter ||
        UnitType.jetBomber ||
        UnitType.heavyBomber ||
        UnitType.strikeFighter ||
        UnitType.aswHelicopter =>
          MasteryLine.air,
        _ => null,
      };

  static final Map<MasteryLine, List<UnitType>> _units = {
    for (final l in MasteryLine.values)
      l: [
        for (final t in UnitType.values)
          if (lineOf(t) == l) t
      ],
  };

  /// The unit types of [line].
  static List<UnitType> unitsOf(MasteryLine line) => _units[line]!;

  /// The buildings the fortification line makes tougher (besides the walls).
  static bool isTower(BuildingType t) =>
      t == BuildingType.defensiveTower ||
      t == BuildingType.fortress ||
      t == BuildingType.flakTower;

  // ---- costs and durations ----------------------------------------------------------

  /// The base cost of level 1 is multiplied by this for each era a level
  /// lies further on (tier 1: 1, tier 2: 3, ... tier 5: 81).
  static const double tierFactor = 3.0;

  /// Each level of the main range costs this much more than the one before.
  static const double levelFactor = 1.25;

  /// Each tail level costs this much more than the one before. The first idea
  /// was 1.35 (level 30 = 85 million, 500 rounds of income of a late computer
  /// player); 1.08 makes level 30 cost about a million (docs/military-mastery.md).
  static const double tailFactor = 1.08;

  /// Rounds of the levels 1 to 10 (tier 1: 5 to 6 ... tier 5: 12 to 14).
  static const List<int> mainTurns = [5, 6, 7, 8, 8, 10, 10, 12, 12, 14];

  /// The tail takes 12, 13, 14 rounds, over again.
  static const int tailTurnsMin = 12;
  static const int tailTurnsSpan = 3;

  static final Map<MasteryLine, List<Map<ResourceType, int>>> _costs = {};

  /// What level [level] (1 to 30) of [line] costs.
  static Map<ResourceType, int> costOf(MasteryLine line, int level) {
    final table = _costs[line] ??= _costTable(line);
    return table[level.clamp(1, maxLevel) - 1];
  }

  static List<Map<ResourceType, int>> _costTable(MasteryLine line) {
    final base = info(line).baseCost;
    final out = <Map<ResourceType, int>>[];
    for (var level = 1; level <= maxLevel; level++) {
      final Map<ResourceType, int> c;
      if (level <= mainLevels) {
        final f =
            pow(tierFactor, tierOf(level) - 1) * pow(levelFactor, level - 1);
        c = {for (final e in base.entries) e.key: _cap((e.value * f).round())};
      } else {
        c = {
          for (final e in out.last.entries)
            e.key: _cap((e.value * tailFactor).round())
        };
      }
      out.add(c);
    }
    return out;
  }

  static int _cap(int v) => v > Resource.maxAmount ? Resource.maxAmount : v;

  /// The rounds level [level] takes before savings.
  static int baseTurnsOf(int level) => level <= mainLevels
      ? mainTurns[level - 1]
      : tailTurnsMin + (level - mainLevels - 1) % tailTurnsSpan;

  /// The rounds level [level] takes [playerId] (at [university]): the savings
  /// of the technologies, the great library and a university with library
  /// and housing next to it, never below 2 rounds. Catching up does not
  /// apply (nobody else has your mastery).
  static int turnsFor(GameState state, String playerId, int level,
      {Building? university, TechTree tree = TechTree.standard}) {
    final turns = baseTurnsOf(level) -
        ResearchRules.turnsSaved(state, playerId,
            university: university, tree: tree);
    return turns < 2 ? 2 : turns;
  }

  // ---- bonuses -------------------------------------------------------------------------

  static final Expando<_Sums> _sums = Expando();

  /// Extra attack of [type] units from mastery (0.16 = +16%). For
  /// [UnitType.virtualTower] it is the tower damage.
  static double attackBonus(PlayerResearch r, UnitType type) {
    final m = r.mastery;
    if (m.isEmpty) return 0;
    final line = lineOf(type);
    if (line == null) return 0;
    final sums = _sums[m] ??= _Sums();
    return sums.attack[type.index] ??= shareAt(m[line] ?? 0);
  }

  /// The factor mastery puts on the attack of [type] units of [playerId]
  /// beyond the technologies: (1 + all bonuses) / (1 + technologies alone),
  /// exactly 1.0 without mastery. For the strength estimates of the computer
  /// players.
  static double attackFactor(GameState state, String playerId, UnitType type) {
    // The same state and player as asked last (a state is never changed):
    // the answer table is at hand (null: no mastery, the factor is 1).
    if (identical(state, _askedState) && identical(playerId, _askedPlayer)) {
      final table = _askedTable;
      if (table == null) return 1.0;
      return table[type.index] ??= _attackFactor(state, playerId, type);
    }
    final r = state.researchOf(playerId);
    if (r.mastery.isEmpty) {
      _askedState = state;
      _askedPlayer = playerId;
      _askedTable = null;
      return 1.0;
    }
    // It depends on the player's research only: kept per research object
    // (a state's research is never changed), the one asked last first.
    final List<double?> factors;
    if (identical(r, _factorsOwner)) {
      factors = _factors;
    } else {
      factors =
          _factorsOf[r] ??= List<double?>.filled(UnitType.values.length, null);
      _factorsOwner = r;
      _factors = factors;
    }
    _askedState = state;
    _askedPlayer = playerId;
    _askedTable = factors;
    return factors[type.index] ??= _attackFactor(state, playerId, type);
  }

  static GameState? _askedState;
  static String? _askedPlayer;
  static List<double?>? _askedTable;

  static double _attackFactor(GameState state, String playerId, UnitType type) {
    final tech = ResearchRules.techAttackBonus(state, playerId, type);
    return (1 + ResearchRules.attackBonus(state, playerId, type)) / (1 + tech);
  }

  static final Expando<List<double?>> _factorsOf = Expando();
  static Object? _factorsOwner;
  static List<double?> _factors = const [];

  /// Extra maximum health of [type] units from mastery.
  static double healthBonus(PlayerResearch r, UnitType type) {
    if (r.mastery.isEmpty || type == UnitType.virtualTower) return 0;
    final line = lineOf(type);
    return line == null ? 0 : shareAt(r.levelOf(line));
  }

  /// Extra health of the towers of [r]'s owner.
  static double towerHealthBonus(PlayerResearch r) =>
      r.mastery.isEmpty ? 0 : shareAt(r.levelOf(MasteryLine.fortification));

  /// Extra health of the walls.
  static double wallHealthBonus(PlayerResearch r) => towerHealthBonus(r);

  /// What the siege line adds to the damage against buildings.
  static double buildingDamageBonus(PlayerResearch r) =>
      r.mastery.isEmpty ? 0 : shareAt(r.levelOf(MasteryLine.siege));

  /// Extra health of [building] of [playerId] from mastery (towers and walls).
  static double buildingHealthBonus(PlayerResearch r, BuildingType type) {
    if (r.mastery.isEmpty) return 0;
    if (type == BuildingType.wall) return wallHealthBonus(r);
    return isTower(type) ? towerHealthBonus(r) : 0;
  }

  /// The effect of [line] at [level] (the line's own entries).
  static MasteryEffect effectAt(MasteryLine line, int level) {
    final s = shareAt(level);
    return switch (line) {
      MasteryLine.fortification =>
        MasteryEffect(towerDamage: s, towerHealth: s, wallHealth: s),
      MasteryLine.siege =>
        MasteryEffect(attack: s, health: s, buildingDamage: s),
      _ => MasteryEffect(attack: s, health: s),
    };
  }

  /// The words for what [level] of [line] adds on top of the level before.
  static String effectText(MasteryLine line, int level) {
    final p = level > mainLevels ? perTailLevel : perLevel;
    final pc = '+${(p * 100).round()}%';
    final who = info(line).name.toLowerCase();
    return switch (line) {
      MasteryLine.fortification =>
        '$pc tower damage, $pc tower health, $pc wall health',
      MasteryLine.siege =>
        '$pc attack and health of $who units, $pc damage against buildings',
      // Every second level of the navy line also gives every carrier one more hangar seat (6.2.9, K-23).
      MasteryLine.navy when level.isEven =>
        '$pc attack and health of $who units, +1 hangar seat per carrier',
      _ => '$pc attack and health of $who units',
    };
  }

  /// The hangar seats that the navy mastery of [research] adds to every carrier: one for every two levels of the navy line (level 2: 1, level 10: 5,
  /// level 30: 15). **Derived from the level**, never stored, so a lost library takes nothing away (mastery is kept, `ResearchRules.advance`) and no
  /// `MasteryEffect` field is needed. The carrier has `UnitSpec.hangar` seats of its own: `AirRules.carrierSeats` (arsenal concept 6.2.9, D-30,
  /// D-36 answer 3).
  static int hangarBonus(PlayerResearch research) =>
      research.levelOf(MasteryLine.navy) ~/ 2;

  // ---- the computer players ------------------------------------------------------------------

  /// A computer player buys mastery after this many technologies, or once it
  /// stands in era [aiMinEra], whichever comes first.
  static const int aiMinTechs = 30;
  static const int aiMinEra = 3;

  /// Fortification takes part from this many towers and fortresses on.
  static const int aiMinTowers = 4;

  /// It pays only when its stock is at least this many times the price (plus
  /// the usual reserve), so training and building do not starve.
  static const double aiStockFactor = 1.5;

  // ---- the state of a line ----------------------------------------------------------------

  /// The era of [playerId] (the cap follows from it).
  static int _era(GameState state, String playerId, TechTree tree) =>
      EraRules.eraOf(state, playerId, tree: tree);

  /// Everything the screens need about [line] for [playerId].
  static MasteryStatus status(
      GameState state, String playerId, MasteryLine line,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final level = r.levelOf(line);
    final plan = _plan(state, playerId, line, null, tree);
    final next = level >= maxLevel ? null : level + 1;
    final running =
        r.masteryActive.values.where((a) => a.line == line).firstOrNull;
    var wait = 0;
    if (plan.error == ActionError.universityBusy) {
      for (final a in r.masteryActive.values) {
        if (wait == 0 || a.turnsLeft < wait) wait = a.turnsLeft;
      }
      for (final a in r.active.values) {
        if (wait == 0 || a.turnsLeft < wait) wait = a.turnsLeft;
      }
    }
    final i = info(line);
    return MasteryStatus(
      line: line,
      name: i.name,
      level: level,
      eraCap: eraCap(_era(state, playerId, tree)),
      nextLevel: i.available ? next : null,
      nextCost: next == null ? const {} : costOf(line, next),
      nextTurns: plan.university == null || next == null
          ? null
          : turnsFor(state, playerId, next,
              university: plan.university, tree: tree),
      blocker: plan.error,
      reason:
          plan.error == null ? null : reasonText(plan.error!, line, next, wait),
      running: running,
      waitRounds: wait,
      units: unitsOf(line),
      effect: effectAt(line, level),
      nextEffect: effectAt(line, next ?? level),
      effectText: next == null ? '' : effectText(line, next),
    );
  }

  /// [status] of every line, in the order of [lines].
  static List<MasteryStatus> overview(GameState state, String playerId,
          {TechTree tree = TechTree.standard}) =>
      [for (final i in lines) status(state, playerId, i.line, tree: tree)];

  /// The words for a refusal.
  static String reasonText(
          ActionError e, MasteryLine line, int? next, int wait) =>
      switch (e) {
        ActionError.masteryLocked =>
          info(line).lockedReason ?? 'Not available yet',
        ActionError.masteryMaxLevel => 'Highest level reached',
        ActionError.masteryCapReached =>
          'Needs era ${EraRules.romanOf(tierOf(next ?? mainLevels))} (2 levels per era)',
        ActionError.masteryTailNeedsTen => 'Needs level $mainLevels first',
        ActionError.masteryRunning =>
          'A level of this line is being researched',
        ActionError.noLibrary => 'Needs a library',
        ActionError.noUniversity => 'Needs a university',
        ActionError.universityBusy =>
          'No free university${wait > 0 ? ' (one is free in $wait rounds)' : ''}',
        ActionError.notEnoughResources => 'Not enough resources',
        _ => e.name,
      };

  /// What buying [level] (null: the next one) of [line] would do: why not, or
  /// the level and the free university.
  static _Plan _plan(GameState state, String playerId, MasteryLine line,
      int? asked, TechTree tree) {
    final r = state.researchOf(playerId);
    final level = r.levelOf(line);
    final next = level + 1;
    if (!info(line).available) return _Plan(ActionError.masteryLocked);
    if (level >= maxLevel) return _Plan(ActionError.masteryMaxLevel);
    if (asked != null && asked > mainLevels && level < mainLevels)
      return _Plan(ActionError.masteryTailNeedsTen);
    if (asked != null && asked != next)
      return _Plan(ActionError.masteryWrongLevel);
    if (r.masteryActive.values.any((a) => a.line == line))
      return _Plan(ActionError.masteryRunning);
    if (next <= mainLevels && next > eraCap(_era(state, playerId, tree)))
      return _Plan(ActionError.masteryCapReached);
    if (!ResearchRules.hasLibrary(state, playerId))
      return _Plan(ActionError.noLibrary);
    Building? free;
    var any = false;
    for (final b in state.buildings) {
      if (b.ownerID != playerId || b.type != BuildingType.university) continue;
      any = true;
      if (!r.busy(b.id)) {
        free = b;
        break;
      }
    }
    if (!any) return _Plan(ActionError.noUniversity);
    if (free == null) return _Plan(ActionError.universityBusy);
    if (!state
        .getPlayerResources(playerId)
        .hasEnoughMultiple(costOf(line, next))) {
      return _Plan(ActionError.notEnoughResources, university: free);
    }
    return _Plan(null, university: free);
  }

  // ---- buying ---------------------------------------------------------------------------------

  /// [playerId] buys the next level of [line] (or [level] when given, which
  /// must be the next one): the cost is paid and the first free university
  /// works for the level's rounds.
  static ActionResult buy(GameState state, String playerId, MasteryLine line,
      {int? level, TechTree tree = TechTree.standard}) {
    final plan = _plan(state, playerId, line, level, tree);
    if (plan.error != null) return ActionResult.fail(state, plan.error!);
    final r = state.researchOf(playerId);
    final next = r.levelOf(line) + 1;
    final university = plan.university!;
    final paid = state.updatePlayerResources(
        playerId,
        state
            .getPlayerResources(playerId)
            .subtractMultiple(costOf(line, next)));
    final turns =
        turnsFor(state, playerId, next, university: university, tree: tree);
    final updated = r.copyWith(masteryActive: {
      ...r.masteryActive,
      university.id: ActiveMastery(line, next, turns)
    });
    return ActionResult.ok(
        paid.copyWith(research: {...paid.research, playerId: updated}));
  }

  /// A level finished: [line] stands at [level] now, units and buildings that
  /// exist are brought up to it.
  static GameState _reach(
      GameState state, String playerId, MasteryLine line, int level) {
    final r = state.researchOf(playerId);
    final from = r.levelOf(line);
    if (level <= from) return state;
    final after = r.copyWith(mastery: {...r.mastery, line: level});
    final next = state.copyWith(research: {...state.research, playerId: after});
    return _upgradeExisting(next, playerId, line, from, level);
  }

  /// The level of [line] of [playerId] went from [from] to [to] in [after]:
  /// the health of its units and buildings in the line follows (the share
  /// of the new level over the share of the old one, so that mastery and
  /// technologies stay additive).
  static GameState _upgradeExisting(
      GameState after, String playerId, MasteryLine line, int from, int to) {
    var next = after;
    final types = unitsOf(line);
    if (types.isNotEmpty && line != MasteryLine.fortification) {
      final techHealth = <UnitType, double>{
        for (final t in types)
          t: ResearchRules.techHealthBonus(after, playerId, t),
      };
      final units = next.units.map((u) {
        final cap = u.combatCapability;
        if (u.ownerID != playerId || cap == null || !types.contains(u.type))
          return u;
        final tech = techHealth[u.type]!;
        final max = (cap.maxHealth *
                (1 + tech + shareAt(to)) /
                (1 + tech + shareAt(from)))
            .round();
        return u.copyWith(
            combatCapability: cap.copyWith(
                maxHealth: max,
                currentHealth: cap.currentHealth + (max - cap.maxHealth)));
      }).toList();
      next = next.copyWith(units: units);
    }
    if (line == MasteryLine.fortification) {
      final k = (1 + shareAt(to)) / (1 + shareAt(from));
      final buildings = next.buildings.map((b) {
        if (b.ownerID != playerId ||
            (b.type != BuildingType.wall && !isTower(b.type))) return b;
        final max = (b.maxHealth * k).round();
        return b.copyWith(
            maxHealth: max,
            currentHealth: b.currentHealth + (max - b.maxHealth));
      }).toList();
      next = next.copyWith(buildings: buildings);
    }
    return next;
  }

  /// End of a round for [playerId]'s mastery: running levels move on and the
  /// finished ones are reached. [state] holds the research of [r] already.
  static GameState advance(
      GameState state, String playerId, Set<String> universities) {
    final r = state.researchOf(playerId);
    if (r.masteryActive.isEmpty) return state;
    final running = <String, ActiveMastery>{};
    final done = <ActiveMastery>[];
    for (final e in r.masteryActive.entries) {
      if (!universities.contains(e.key)) continue; // university lost: work lost
      final ticked = e.value.ticked();
      if (ticked.turnsLeft <= 0) {
        done.add(ticked);
      } else {
        running[e.key] = ticked;
      }
    }
    var s = state.copyWith(research: {
      ...state.research,
      playerId: r.copyWith(masteryActive: running)
    });
    for (final d in done) {
      s = _reach(s, playerId, d.line, d.level);
    }
    return s;
  }

  // ---- the gift of an era -------------------------------------------------------------------------

  /// A player entering era II to V for the first time gets one free level in
  /// a line of its choice: [PlayerResearch.giftsPending] counts them until it
  /// chooses. [giftEra] remembers the highest era counted (it never falls, so
  /// losing the library and coming back gives nothing twice). Only an era that
  /// opens levels of the main range gives one ([giftEras]: two levels per era,
  /// ten levels, so the first five eras): the Digital Age (era VI) adds no level
  /// to the main range and so no gift (arsenal concept, stage 3).
  static GameState settleGifts(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final reached = _era(state, playerId, tree);
    final era = reached > giftEras ? giftEras : reached;
    if (era <= r.giftEra) return state;
    final next = r.copyWith(
        giftEra: era, giftsPending: r.giftsPending + (era - r.giftEra));
    return state.copyWith(research: {...state.research, playerId: next});
  }

  /// The lines a free level can go to now: bought lines below their era cap
  /// (the gift stays inside the main range) with no level running.
  static List<MasteryLine> giftLines(GameState state, String playerId,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    final cap = eraCap(_era(state, playerId, tree));
    return [
      for (final i in lines)
        if (i.available &&
            r.levelOf(i.line) < cap &&
            r.levelOf(i.line) < mainLevels &&
            !r.masteryActive.values.any((a) => a.line == i.line))
          i.line,
    ];
  }

  /// [playerId] uses a free level on [line]: at once, no university needed.
  static ActionResult chooseGift(
      GameState state, String playerId, MasteryLine line,
      {TechTree tree = TechTree.standard}) {
    final r = state.researchOf(playerId);
    if (r.giftsPending <= 0)
      return ActionResult.fail(state, ActionError.noEraGift);
    if (!info(line).available)
      return ActionResult.fail(state, ActionError.masteryLocked);
    if (r.masteryActive.values.any((a) => a.line == line))
      return ActionResult.fail(state, ActionError.masteryRunning);
    if (r.levelOf(line) >= mainLevels ||
        r.levelOf(line) >= eraCap(_era(state, playerId, tree))) {
      return ActionResult.fail(state, ActionError.masteryCapReached);
    }
    final level = r.levelOf(line) + 1;
    final spent = state.copyWith(research: {
      ...state.research,
      playerId: r.copyWith(giftsPending: r.giftsPending - 1)
    });
    return ActionResult.ok(_reach(spent, playerId, line, level));
  }
}

class _Plan {
  final ActionError? error;
  final Building? university;
  const _Plan(this.error, {this.university});
}

class _Sums {
  final List<double?> attack =
      List<double?>.filled(UnitType.values.length, null);
}
