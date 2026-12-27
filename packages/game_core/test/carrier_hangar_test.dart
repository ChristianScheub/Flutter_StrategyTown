import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The carrier and its hangar (arsenal concept 6.2.9): 5 seats (`UnitSpec.hangar`), plus one for every two levels of the owner's navy mastery
/// (`MasteryRules.hangarBonus`), and a smaller repair than an airfield. What stands on a seat and how it gets there is tested with the air
/// bases and orders (`air_bases_test.dart`, `air_test.dart`).

Position pos(int x, int y) => Position(x: x, y: y);

/// A unit of [type] with a fixed [id], so that the order of the ids is the one the test says.
Unit unit(UnitType type, String id, int x, int y, [String owner = 'a']) =>
    UnitFactory.createUnit(type, pos(x, y), ownerID: owner).copyWith(id: id);

/// Players a and b at war; a has [navy] levels of the navy mastery. [units] and [buildings] stand where the test says (b has a city far away).
GameState world({List<Unit> units = const [], List<Building> buildings = const [], int navy = 0, int turn = 5}) {
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        playerManager: PlayerManager(players: {
          for (final id in ['a', 'b']) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        turn: turn,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-300, 0), ownerID: 'a'),
          Building.create(BuildingType.cityCenter, pos(300, 0), ownerID: 'b'),
          ...buildings,
        ],
        research: {'a': PlayerResearch(mastery: {if (navy > 0) MasteryLine.navy: navy}), 'b': const PlayerResearch()},
      );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, 100000);
  }
  s = s.updatePlayerResources('a', res);
  return s;
}

/// Six fighters 'f1' to 'f6' (fuel 8) on [x], [y] and a carrier 'c1' at the origin.
List<Unit> squadron({int count = 6, int x = 4, int y = 0}) =>
    [unit(UnitType.carrier, 'c1', 0, 0), for (var i = 1; i <= count; i++) unit(UnitType.fighter, 'f$i', x, y)];

void main() {
  setUp(() => GameRng.seed(1));

  group('the seats of a carrier', () {
    test('there are 5 by default', () {
      final s = world(units: squadron());
      expect(AirRules.seatsOf(s, s.units.first), 5);
    });

    test('navy mastery level 2 gives 6 seats and level 10 gives 10 (one per two levels, derived from the level, 20 at level 30)', () {
      expect(MasteryRules.hangarBonus(const PlayerResearch()), 0);
      for (final (level, seats) in [(1, 5), (2, 6), (3, 6), (4, 7), (10, 10), (11, 10), (12, 11), (30, 20)]) {
        final s = world(units: squadron(), navy: level);
        expect(AirRules.seatsOf(s, s.units.first), seats, reason: 'navy level $level');
        expect(MasteryRules.hangarBonus(PlayerResearch(mastery: {MasteryLine.navy: level})), seats - 5, reason: 'level $level');
      }
    });

    test('the navy line says it: every even level, tail levels included, adds "+1 hangar seat per carrier" to the text of the line (K-23); the other lines keep theirs', () {
      for (final level in [2, 4, 10, 12, 30]) {
        expect(MasteryRules.effectText(MasteryLine.navy, level), endsWith('+1 hangar seat per carrier'), reason: 'level $level');
      }
      for (final level in [1, 3, 11, 29]) {
        expect(MasteryRules.effectText(MasteryLine.navy, level), isNot(contains('hangar')), reason: 'level $level');
      }
      expect(MasteryRules.effectText(MasteryLine.navy, 2), '+8% attack and health of navy units, +1 hangar seat per carrier');
      expect(MasteryRules.effectText(MasteryLine.air, 2), '+8% attack and health of air units, radius +1');
      expect(MasteryRules.effectText(MasteryLine.air, 3), '+8% attack and health of air units');
      expect(MasteryRules.effectText(MasteryLine.air, 2 * AirFlight.maxMasteryBonus + 2), isNot(contains('radius')), reason: 'capped');
    });

    test('a carrier repairs less than an airfield and trains nothing: the carrier carries no land units and is no building', () {
      final hurt = unit(UnitType.fighter, 'f1', 0, 0);
      final hurtCap = hurt.copyWith(combatCapability: hurt.combatCapability!.copyWith(currentHealth: 30));
      final s = world(units: [unit(UnitType.carrier, 'c1', 0, 0), hurtCap]);
      final after = AirRules.endOfRound(s);
      expect(GameState.unitById(after.units, 'f1')!.currentHealth, 30 + (hurt.maxHealth * AirRules.carrierRepair).round());
      final withField = AirRules.endOfRound(s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.airfield, pos(0, 0), ownerID: 'a')]));
      expect(GameState.unitById(withField.units, 'f1')!.currentHealth, 30 + (hurt.maxHealth * AirRules.airfieldRepair).round(),
          reason: 'the same aircraft on an airfield is repaired more');
      final spec = UnitSpecs.of(UnitType.carrier);
      expect((spec.capacity, spec.hangar), (0, 5));
      expect(NavalRules.capacity(UnitType.carrier), 0, reason: 'a base, not a harbour: no land units');
      for (final b in BuildingType.values) {
        final building = Building.create(b, pos(0, 0), ownerID: 'a');
        if (building is UnitTrainer) expect((building as UnitTrainer).trainableUnits, isNot(contains(UnitType.fighter)).or(isNot(contains(UnitType.carrier))), reason: b.name);
      }
    });
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
