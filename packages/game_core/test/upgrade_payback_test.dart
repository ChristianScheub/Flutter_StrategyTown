import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// A building of [type] at [level] with the stored yield the game gives it
/// (each upgrade x1.4 up to level 7, x1.2 above, rounded).
Building at(BuildingType type, int level) {
  Building b = switch (type) {
    BuildingType.farm => Farm.create(const Position(x: 1, y: 1), ownerID: 'p'),
    BuildingType.lumberCamp => LumberCamp.create(const Position(x: 1, y: 1), ownerID: 'p'),
    _ => Mine.create(const Position(x: 1, y: 1), ownerID: 'p'),
  };
  while (b.level < level) {
    b = b.upgrade();
  }
  return b;
}

void main() {
  // The measured table (formula_base): real payback = cost / real gain, no
  // research, multiplier 1.
  const farm = {1: 14.3, 6: 5.2, 7: 12.0, 10: 15.9, 20: 40.5, 30: 105.0};
  const mine = {1: 7.8, 6: 2.8, 7: 12.1, 10: 15.5, 20: 40.5, 30: 104.5};
  const lumber = {1: 10.9, 6: 4.0, 7: 11.6, 20: 40.2};

  group('real payback matches the measurements', () {
    for (final (type, table) in [
      (BuildingType.farm, farm),
      (BuildingType.mine, mine),
      (BuildingType.lumberCamp, lumber),
    ]) {
      table.forEach((level, expected) {
        test('${type.name} level $level', () {
          final p = UpgradePayback.forStored(at(type, level))!;
          expect(p.rounds, closeTo(expected, expected * 0.04 + 0.2));
        });
      });
    }
  });

  test('the gain is the stored yield of the next level minus now', () {
    final p = UpgradePayback.forStored(at(BuildingType.farm, 10))!;
    expect(p.gain, {ResourceType.food: 26});
    expect(p.cost, {ResourceType.food: 414});
    final m = UpgradePayback.forStored(at(BuildingType.mine, 6))!;
    expect(m.gain[ResourceType.stone], greaterThan(0));
    expect(m.gain[ResourceType.iron], greaterThan(0));
  });

  test('the multiplier raises the gain and shortens the payback', () {
    final plain = UpgradePayback.forStored(at(BuildingType.farm, 10))!;
    final boosted = UpgradePayback.forStored(at(BuildingType.farm, 10), multiplier: 1.8)!;
    expect(boosted.rounds, lessThan(plain.rounds));
    expect(boosted.gain[ResourceType.food], 46);
  });

  test('a discount on the cost shortens the payback', () {
    final b = at(BuildingType.farm, 10);
    final half = UpgradePayback.forStored(b, cost: {ResourceType.food: 207})!;
    expect(half.rounds, closeTo(UpgradePayback.forStored(b)!.rounds / 2, 0.01));
  });

  test('buildings that do not pay back through yield have none', () {
    final barracks = Barracks.create(const Position(x: 1, y: 1), ownerID: 'p');
    expect(UpgradePayback.pays(barracks), isFalse);
    expect(UpgradePayback.forStored(barracks), isNull);
  });

  test('tone: good up to 10, ok up to 30, slow above', () {
    PaybackTone toneOf(int level) => UpgradePayback.forStored(at(BuildingType.farm, level))!.tone;
    expect(toneOf(6), PaybackTone.good); // 5.2
    expect(toneOf(1), PaybackTone.ok); // 14.3
    expect(toneOf(10), PaybackTone.ok); // 15.9
    expect(toneOf(20), PaybackTone.slow); // 40.5
    expect(toneOf(30), PaybackTone.slow); // 105
  });

  test('shown rounds: rounded up, more than 60 is not given', () {
    expect(UpgradePayback.forStored(at(BuildingType.farm, 1))!.shownRounds, 15);
    expect(UpgradePayback.forStored(at(BuildingType.farm, 20))!.shownRounds, 41);
    expect(UpgradePayback.forStored(at(BuildingType.farm, 30))!.shownRounds, isNull); // 105 rounds
    expect(UpgradePayback.forStored(at(BuildingType.farm, 20), cost: {ResourceType.food: 1000000000})!.shownRounds,
        isNull);
  });

  test('with a game state: cost after research and countryside multiplier', () {
    final state = GameState.initial();
    final player = state.currentPlayerId;
    final b = at(BuildingType.farm, 10).copyWith(ownerID: player);
    final p = UpgradePayback.of(state, player, b)!;
    final plain = UpgradePayback.forStored(b)!;
    // No research yet: the cost is the same; the multiplier is at least 1.
    expect(p.cost, plain.cost);
    expect(p.rounds, lessThanOrEqualTo(plain.rounds + 0.001));
    expect(UpgradePayback.yieldPerRound(state, b)[ResourceType.food], greaterThanOrEqualTo(b is Farm ? b.foodPerTurn : 0));
  });
}
