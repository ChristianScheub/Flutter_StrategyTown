/// What the encyclopedia says about the counter types. Everything is read from
/// the counter table, the unit specs and the real damage rule, so that the
/// article cannot say something else than the game.
library;

import '../combat/attack_breakdown.dart';
import '../combat/combat_role.dart';
import '../combat/counter_table.dart';
import '../combat/unit_counter_info.dart';
import '../game/game_state.dart';
import '../map/position.dart';
import '../same_sort.dart';
import '../units/unit.dart';
import '../units/unit_factory.dart';
import '../units/unit_spec.dart';
import 'unit_catalog.dart';
import 'units.dart';

/// Where the units of a type are, in the order of the article.
enum CounterDomain { land, water, air }

/// One type seen from another: one line of a list.
class CounterLine {
  /// The other type.
  final CombatRole role;

  /// The factor of the table; the one of the fight where every unit of the
  /// type gets the same (a fighter's own factor on top).
  final double factor;

  /// Defenders no attacker of the type can shoot at in flight, where others it
  /// can.
  final List<UnitType> unreached;

  const CounterLine(this.role, this.factor, [this.unreached = const []]);
}

/// Units that hit a type harder than their own type says.
class CounterUnits {
  final List<UnitType> units;
  final double factor;

  const CounterUnits(this.units, this.factor);
}

/// A factor units have of their own against everything of a domain. It is taken
/// times the factor of the type, together at most [CounterTable.maxMatchup].
class CounterExtra {
  final List<UnitType> units;
  final UnitDomain against;
  final double factor;

  const CounterExtra(this.units, this.against, this.factor);
}

/// One type with its units and what it does and takes.
class CounterType {
  final CombatRole role;
  final CounterDomain domain;
  final List<UnitType> units;

  /// What the type hits with a factor above and below 1.
  final List<CounterLine> harder, softer;

  /// The types that hit it with a factor above 1, and the units that do so by a
  /// factor of their own.
  final List<CounterLine> hitHarderBy;
  final List<CounterUnits> hitHarderByUnits;

  final List<CounterExtra> extras;

  const CounterType(this.role, this.domain, this.units, this.harder, this.softer, this.hitHarderBy,
      this.hitHarderByUnits, this.extras);

  /// Whether every unit of the type only reaches the next tile.
  bool get melee => units.every((t) => (UnitProfile.of(t).range ?? 1) <= 1);

  /// Whether every unit of the type shoots farther than the next tile.
  bool get shoots => units.every((t) => (UnitProfile.of(t).range ?? 1) > 1);

  /// A shooter that hits the footman harder and that the footman hits softer
  /// (the machine gun): players count it as a shooter, yet melee does not win.
  bool get shootsDownFoot =>
      shoots && CounterTable.factor(role, CombatRole.footman) > 1 && CounterTable.factor(CombatRole.footman, role) < 1;
}

/// One strike of the worked example, as the damage rule works it out.
class CounterStrike {
  final UnitType attacker, defender;
  final int attack;

  /// What the defence points take away, in percent.
  final int defencePercent;

  /// The damage after the defence, before the factor.
  final int raw;
  final double factor;
  final int damage;

  /// The health of the defender.
  final int health;

  const CounterStrike(this.attacker, this.defender, this.attack, this.defencePercent, this.raw, this.factor,
      this.damage, this.health);

  int get healthPercent => (damage * 100 / health).round();

  /// How many such strikes a fresh defender takes until it falls.
  int get strikesToFall => (health / damage).ceil();
}

abstract final class CounterCodex {
  /// The shooters the example is about.
  static const shooters = CombatRole.ranged;

  static final Map<CombatRole, List<UnitType>> _units = _unitsByRole();

  static Map<CombatRole, List<UnitType>> _unitsByRole() {
    final units = <CombatRole, List<UnitType>>{};
    for (final t in UnitCatalog.units) {
      final role = UnitSpecs.of(t).role;
      if (role != CombatRole.none) units.putIfAbsent(role, () => []).add(t);
    }
    return units;
  }

  /// Every type that a unit of the game has, land first, then sea and air.
  static final List<CounterType> types = _types();

  static CounterType? of(CombatRole role) => types.where((t) => t.role == role).firstOrNull;

  /// Whether a strike of [attacker] at [defender] in the field can happen at
  /// all: missiles are never a target, and aircraft in flight are only hit by
  /// what shoots at the sky.
  static bool reaches(UnitSpec attacker, UnitSpec defender) =>
      !defender.expendable && (defender.domain != UnitDomain.air || attacker.hitsAir);

  /// What the type [attacker] does to the type [defender]; null where its
  /// strikes are normal, and where none of them can happen in the field (a
  /// factor against aircraft of a type that cannot shoot at them never counts:
  /// on an airfield every unit hits them alike).
  static CounterLine? line(CombatRole attacker, CombatRole defender) {
    final from = _units[attacker], to = _units[defender];
    if (from == null || to == null) return null;
    final table = CounterTable.factor(attacker, defender);
    final factors = <double>{};
    final unreached = <UnitType>[];
    var everyAttacker = true;
    for (final d in to) {
      var reached = false;
      for (final a in from) {
        if (!reaches(UnitSpecs.of(a), UnitSpecs.of(d))) {
          everyAttacker = false;
          continue;
        }
        reached = true;
        factors.add(CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d)));
      }
      if (!reached && !UnitSpecs.of(d).expendable) unreached.add(d);
    }
    if (factors.isEmpty) return null;
    // (a factor only a few of the type can bring to bear is theirs, not the type's)
    final factor = factors.length == 1 && everyAttacker ? factors.single : table;
    return factor == 1 ? null : CounterLine(defender, factor, unreached);
  }

  /// The units that hit one of [defenders] harder by a factor of their own,
  /// beyond what the line of their type says; the same factor in one entry.
  static List<CounterUnits> unitsHarder(CombatRole defender, List<UnitType> defenders) {
    final groups = <double, List<UnitType>>{};
    for (final MapEntry(key: role, value: units) in _units.entries) {
      final stated = line(role, defender)?.factor ?? 1.0;
      for (final a in units) {
        final spec = UnitSpecs.of(a);
        var most = 0.0;
        for (final d in defenders) {
          final to = UnitSpecs.of(d);
          if ((spec.strongAgainst[to.domain] ?? 1) <= 1 || !reaches(spec, to)) continue;
          final real = CounterTable.matchup(spec, to);
          if (real > most) most = real;
        }
        if (most > 1 && most != stated) groups.putIfAbsent(most, () => []).add(a);
      }
    }
    return [for (final e in groups.entries) CounterUnits(e.value, e.key)]
      ..sortSame((a, b) => b.factor.compareTo(a.factor));
  }

  static List<CounterExtra> _extras(List<UnitType> units) {
    final groups = <(UnitDomain, double), List<UnitType>>{};
    for (final t in units) {
      for (final e in UnitSpecs.of(t).strongAgainst.entries) {
        groups.putIfAbsent((e.key, e.value), () => []).add(t);
      }
    }
    return [for (final e in groups.entries) CounterExtra(e.value, e.key.$1, e.key.$2)];
  }

  static List<CounterType> _types() {
    final types = <CounterType>[];
    for (final role in CombatRole.values) {
      final units = _units[role];
      if (units == null) continue;
      final out = [
        for (final d in CombatRole.values)
          if (line(role, d) case final l?) l,
      ];
      types.add(CounterType(
        role,
        _domainOf(units),
        units,
        [for (final l in out) if (l.factor > 1) l]..sortSame((a, b) => b.factor.compareTo(a.factor)),
        [for (final l in out) if (l.factor < 1) l]..sortSame((a, b) => a.factor.compareTo(b.factor)),
        [
          for (final a in CombatRole.values)
            if (line(a, role)?.factor case final factor? when factor > 1) CounterLine(a, factor),
        ]..sortSame((a, b) => b.factor.compareTo(a.factor)),
        unitsHarder(role, units),
        _extras(units),
      ));
    }
    types.sortSame((a, b) => a.domain.index.compareTo(b.domain.index));
    return types;
  }

  /// The factor a unit of [spec] really has against the type [defender], where
  /// it is the same against all of it: null where it cannot reach the type,
  /// [table] where its units differ.
  static double? ownFactor(UnitSpec spec, CombatRole defender, double table) {
    final to = _units[defender];
    if (to == null) return table;
    final factors = {
      for (final d in to)
        if (reaches(spec, UnitSpecs.of(d))) CounterTable.matchup(spec, UnitSpecs.of(d)),
    };
    if (factors.isEmpty) return null;
    return factors.length == 1 ? factors.single : table;
  }

  /// Where most of [units] are.
  static CounterDomain _domainOf(List<UnitType> units) {
    int count(UnitDomain d) => units.where((t) => UnitSpecs.of(t).domain == d).length;
    final domains = [UnitDomain.land, UnitDomain.water, UnitDomain.air];
    var best = domains.first;
    for (final d in domains) {
      if (count(d) > count(best)) best = d;
    }
    return switch (best) {
      UnitDomain.land => CounterDomain.land,
      UnitDomain.water => CounterDomain.water,
      UnitDomain.air => CounterDomain.air,
    };
  }

  /// The units that fight without a type: every strike of theirs is normal.
  static List<UnitType> get untyped => [
        for (final t in UnitCatalog.units)
          if (UnitSpecs.of(t).role == CombatRole.none && (UnitProfile.of(t).attack ?? 0) > 0) t,
      ];

  /// The melee types on land that hit shooters harder, strongest first.
  static List<CounterEntry> get meleeAgainstShooters => [
        for (final l in of(shooters)!.hitHarderBy)
          if (of(l.role) case final type? when type.melee && type.domain == CounterDomain.land)
            CounterEntry(l.role, l.factor),
      ];

  /// The types that shoot and beat the footman: melee does not win against them.
  static List<CounterType> get shootingDownFoot => [for (final t in types) if (t.shootsDownFoot) t];

  /// The melee types on land that hit [role] softer.
  static List<CombatRole> meleeSofterAgainst(CombatRole role) => [
        for (final t in types)
          if (t.melee && t.domain == CounterDomain.land && CounterTable.factor(t.role, role) < 1) t.role,
      ];

  /// A pikeman and an archer side by side: each strikes the other once.
  static final List<CounterStrike> example = _example(UnitType.pikeman, UnitType.archer);

  static List<CounterStrike> _example(UnitType first, UnitType second) {
    final a = UnitFactory.createUnit(first, const Position(x: 0, y: 0), ownerID: 'a');
    final b = UnitFactory.createUnit(second, const Position(x: 1, y: 0), ownerID: 'b');
    final state = GameState.empty().copyWith(units: [a, b]);
    CounterStrike strike(Unit from, Unit to) {
      final r = AttackBreakdown.of(state, from, to);
      return CounterStrike(from.type, to.type, r.baseAttack, r.defencePoints * 5, r.raw, r.kind, r.damage,
          to.currentHealth);
    }

    return [strike(a, b), strike(b, a)];
  }
}
