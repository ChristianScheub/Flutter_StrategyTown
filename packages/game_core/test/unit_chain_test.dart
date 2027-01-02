import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the upgrade table has these links', () {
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
      UnitType.soldierTroop: UnitType.musketeer,
      UnitType.archer: UnitType.musketeer,
      UnitType.mercenary: UnitType.musketeer,
      UnitType.pikeman: UnitType.musketeer,
      UnitType.machineGunTeam: UnitType.motorizedInfantry,
      UnitType.knight: UnitType.tank,
      UnitType.warElephant: UnitType.tank,
      UnitType.dragoon: UnitType.armouredCar,
      UnitType.ram: UnitType.cannon,
      UnitType.gasArtillery: UnitType.rocketLauncher,
      UnitType.antiTankGun: UnitType.tankDestroyer,
      UnitType.tankDestroyer: UnitType.mainBattleTank,
      UnitType.mobileFlak: UnitType.samLauncher,
      UnitType.submarine: UnitType.nuclearSubmarine,
      UnitType.airship: UnitType.bomber,
      UnitType.strikeFighter: UnitType.stealthFighter,
      UnitType.scoutPlane: UnitType.reconDrone,
      UnitType.v2Rocket: UnitType.ballisticMissile,
    };
    expect({
      for (final t in UnitType.values)
        if (UnitSpecs.of(t).successor != null) t: UnitSpecs.of(t).successor!,
    }, links);
  });

  Unit make(UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'p');

  test('successors are acyclic, of the same domain and trained by the same kind of base at their list price', () {
    final trainers = <UnitTrainer>[
      Barracks(id: 'b', position: const Position(x: 0, y: 0), ownerID: 'p'),
      Harbour(id: 'h', position: const Position(x: 0, y: 0), ownerID: 'p'),
      Airfield(id: 'a', position: const Position(x: 0, y: 0), ownerID: 'p'),
      MissileSilo(id: 's', position: const Position(x: 0, y: 0), ownerID: 'p'),
    ];
    for (final from in UnitType.values) {
      final to = UnitSpecs.of(from).successor;
      if (to == null) continue;
      final armed = make(from).combatCapability != null;
      expect(UnitSpecs.of(to).builtFromSpec, armed, reason: '${from.name}: the upgrade makes a fighter of a fighter only');
      expect(UnitSpecs.of(from).domain, UnitSpecs.of(to).domain);
      bool trains(UnitTrainer b, UnitType t) => b.canTrainUnit(t);
      final base = from == UnitType.mercenary || from == UnitType.knight
          ? trainers.first
          : trainers.singleWhere((b) => trains(b, from) && trains(b, to), orElse: () => fail('${from.name} -> ${to.name}'));
      if (trains(base, from)) expect(UnitUpgradeRules.listCost(from), base.getTrainingCost(from), reason: from.name);
      expect(UnitUpgradeRules.listCost(to), base.getTrainingCost(to), reason: to.name);
      expect(UnitUpgradeRules.listCost(from), isNotEmpty, reason: from.name);
      expect(UnitUpgradeRules.price(from, to), isNotEmpty);
      final seen = <UnitType>{from};
      var current = from;
      while (UnitSpecs.of(current).successor != null) {
        current = UnitSpecs.of(current).successor!;
        expect(seen.add(current), isTrue, reason: 'cycle at ${current.name}');
      }
    }
  });

  test('no armed link loses strength', () {
    double strength(UnitType t) {
      final c = make(t).combatCapability!;
      return 1.5 * c.attackValue + c.defenseValue + c.maxHealth / 10;
    }
    for (final from in UnitType.values) {
      final to = UnitSpecs.of(from).successor;
      if (to == null || make(from).combatCapability == null) continue;
      expect(strength(to), greaterThanOrEqualTo(strength(from)), reason: '${from.name} -> ${to.name}');
    }
  });

  test('a type that is trained beside its successor retires with a later one', () {
    expect({for (final t in UnitType.values) if (UnitSpecs.of(t).retiresWith != null) t: UnitSpecs.of(t).retiresWith}, {
      UnitType.pikeman: UnitType.machineGunTeam,
      UnitType.machineGunTeam: UnitType.mechanizedInfantry,
      UnitType.antiTankGun: UnitType.mainBattleTank,
    });
  });

  test('no armed unit of the first four eras is left without a successor but the ones left out on purpose', () {
    final left = {
      for (final t in UnitCatalog.units)
        if (UnitCatalog.eraOf(t) <= 4 && UnitSpecs.of(t).successor == null && UnitSpecs.of(t).role != CombatRole.none) t,
    };
    expect(left, {
      UnitType.partisan, // crosses borders covertly, which no later unit of its kind does
      UnitType.spy, // steals technologies in every age
      UnitType.cruiser, // the one armed ship that carries six units
      UnitType.galleon, // shown as the battleship: the strongest surface ship
    });
  });
}
