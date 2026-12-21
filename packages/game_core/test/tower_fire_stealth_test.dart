import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Tower, fortress and flak fire at the end of a round skips the units concealed from the tower owner's side and does not expose them
/// (arsenal concept 6.2.2 rule 8, stage 2, PR 2.2): a tower sees what its owner's side sees, so a detector next to the tower is what makes
/// the fire work.
const a = 'a', b = 'b';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState world(List<Unit> units, {bool war = true}) {
  final s = GameState.empty().copyWith(
    units: units,
    buildings: [Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: a)],
  );
  return war ? s.withEveryoneAtWar() : s;
}

DefensiveTower towerOf(GameState s) => s.buildings.whereType<DefensiveTower>().first;

int health(GameState s, Unit u) => s.units.firstWhere((x) => x.id == u.id).currentHealth;

void main() {
  setUp(() => GameRng.seed(1));

  group('tower fire', () {
    test('a tower does not shoot at a concealed unit, and does not expose it', () {
      final sub = unit(UnitType.submarine, 2, 0, b);
      final s = world([sub]);
      expect(StealthRules.concealedFrom(s, {a}), {sub.id});
      final after = towerOf(s).performAutoAttack(s);
      expect(health(after, sub), sub.currentHealth);
      expect(after.units.firstWhere((u) => u.id == sub.id).combatCapability!.exposedRound, 0);
      expect(identical(after.units, s.units), isTrue, reason: 'nothing happened');
    });

    test('a detector of the owner\'s side near the tower makes the fire work: the destroyer finds the submarine from 4 tiles', () {
      final sub = unit(UnitType.submarine, 2, 0, b), destroyer = unit(UnitType.destroyer, 0, 2, a);
      final s = world([sub, destroyer]);
      expect(StealthRules.concealedFrom(s, {a}), isEmpty);
      final after = towerOf(s).performAutoAttack(s);
      expect(health(after, sub), lessThan(sub.currentHealth));
    });

    test('the same unit once exposed is shot at like any other, and a tower at peace shoots nobody', () {
      final sub = unit(UnitType.submarine, 2, 0, b);
      final s = StealthRules.expose(world([sub]), [sub.id]);
      expect(health(towerOf(s).performAutoAttack(s), sub), lessThan(sub.currentHealth));
      final peace = world([sub], war: false);
      expect(health(towerOf(peace).performAutoAttack(peace), sub), sub.currentHealth);
    });

    test('a concealed unit in a stack is skipped: the shot hits the others on the tile', () {
      final hidden = unit(UnitType.submarine, 2, 0, b), open = unit(UnitType.warship, 2, 0, b);
      final s = world([hidden, open]);
      final after = towerOf(s).performAutoAttack(s);
      expect(health(after, hidden), hidden.currentHealth);
      expect(health(after, open), lessThan(open.currentHealth));
      expect(towerOf(s).stackAt(s, 2, 0).map((u) => u.id), [hidden.id, open.id], reason: 'without the set the stack is as before');
      expect(towerOf(s).stackAt(s, 2, 0, concealed: {hidden.id}).map((u) => u.id), [open.id]);
    });

    test('the tile of a concealed unit is not a target tile: the tower aims at a visible unit farther away instead', () {
      final hidden = unit(UnitType.submarine, 1, 0, b), open = unit(UnitType.warship, 2, 1, b);
      final s = world([hidden, open]);
      expect(towerOf(s).targetTile(s), pos(1, 0), reason: 'the plain choice: the nearest tile');
      expect(towerOf(s).targetTile(s, concealed: {hidden.id}), pos(2, 1));
      final after = towerOf(s).performAutoAttack(s);
      expect(health(after, open), lessThan(open.currentHealth));
      expect(health(after, hidden), hidden.currentHealth);
    });
  });
}
