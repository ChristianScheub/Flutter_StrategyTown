import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the stage 16 chain has the sixteen direct links', () {
    final links = <UnitType, UnitType>{
      UnitType.legionary: UnitType.musketeer,
      UnitType.musketeer: UnitType.motorizedInfantry,
      UnitType.motorizedInfantry: UnitType.mechanizedInfantry,
      UnitType.catapult: UnitType.cannon,
      UnitType.cannon: UnitType.howitzer,
      UnitType.howitzer: UnitType.selfPropelledGun,
      UnitType.galley: UnitType.warship,
      UnitType.warship: UnitType.galleon,
      UnitType.fighter: UnitType.jetFighter,
      UnitType.jetFighter: UnitType.stealthFighter,
      UnitType.bomber: UnitType.jetBomber,
      UnitType.jetBomber: UnitType.stealthBomber,
      UnitType.tank: UnitType.heavyTank,
      UnitType.heavyTank: UnitType.mainBattleTank,
      UnitType.rider: UnitType.dragoon,
      UnitType.armouredCar: UnitType.lightTank,
    };
    expect({
      for (final t in UnitType.values)
        if (UnitSpecs.of(t).successor != null) t: UnitSpecs.of(t).successor!,
    }, links);
  });

  test('successors are acyclic, same-domain, spec-built and trained by the same kind of base', () {
    final trainers = <UnitTrainer>[
      Barracks(id: 'b', position: const Position(x: 0, y: 0), ownerID: 'p'),
      Harbour(id: 'h', position: const Position(x: 0, y: 0), ownerID: 'p'),
      Airfield(id: 'a', position: const Position(x: 0, y: 0), ownerID: 'p'),
    ];
    for (final from in UnitType.values) {
      final to = UnitSpecs.of(from).successor;
      if (to == null) continue;
      expect(UnitSpecs.of(from).builtFromSpec, isTrue, reason: from.name);
      expect(UnitSpecs.of(to).builtFromSpec, isTrue, reason: to.name);
      expect(UnitSpecs.of(from).domain, UnitSpecs.of(to).domain);
      final bases = trainers.where((b) => b.canTrainUnit(from) && b.canTrainUnit(to));
      for (final base in bases) {
        expect(UnitUpgradeRules.listCost(from), base.getTrainingCost(from), reason: from.name);
        expect(UnitUpgradeRules.listCost(to), base.getTrainingCost(to), reason: to.name);
      }
      expect(bases, isNotEmpty, reason: '${from.name} -> ${to.name}');
      expect(UnitUpgradeRules.listCost(from), isNotEmpty);
      expect(UnitUpgradeRules.listCost(to), isNotEmpty);
      expect(UnitUpgradeRules.price(from, to), isNotEmpty);
      var seen = <UnitType>{from};
      var current = from;
      while (UnitSpecs.of(current).successor != null) {
        current = UnitSpecs.of(current).successor!;
        expect(seen.add(current), isTrue, reason: 'cycle at ${current.name}');
      }
    }
  });

  test('each link does not reduce the documented strength', () {
    double strength(UnitType t) {
      final s = UnitSpecs.of(t);
      return 1.5 * s.attack + s.defense + s.health / 10;
    }
    for (final from in UnitType.values) {
      final to = UnitSpecs.of(from).successor;
      if (to != null) expect(strength(to), greaterThanOrEqualTo(strength(from)), reason: '${from.name} -> ${to.name}');
    }
  });
}
