import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  setUp(() => GameRng.seed(3));

  test('every article has numbers and links that exist', () {
    for (final article in RuleArticle.values) {
      expect(RuleCodex.numbers(article), isNotEmpty, reason: article.name);
      final links = RuleCodex.links(article);
      for (final id in links.techs) {
        expect(TechTree.standard.byId(id), isNotNull, reason: '${article.name}: $id');
      }
      expect(links.related, isNot(contains(article)), reason: article.name);
      for (final list in [links.units, links.buildings, links.techs, links.related]) {
        expect(list.toSet(), hasLength(list.length), reason: article.name);
      }
    }
  });

  test('the matchups it recommends are good ones', () {
    for (final m in RuleCodex.matchups) {
      expect(m.factor, greaterThan(1), reason: '${m.attacker.name} on ${m.defender.name}');
      expect(m.factor, lessThanOrEqualTo(CounterTable.maxMatchup));
    }
  });

  test('a point of defence takes as much as it says, and no unit goes over the cap alone', () {
    final attacker = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'a');
    final cap = attacker.combatCapability!;
    final strong = attacker.copyWith(combatCapability: cap.copyWith(attackValue: 100));
    int hit(int defence) =>
        strong.combatCapability!.calculateDamage(attacker.copyWith(combatCapability: cap.copyWith(defenseValue: defence)));
    expect(hit(0) - hit(1), RuleCodex.defencePercent);

    final most = RuleCodex.numbers(RuleArticle.combat)['cap'] as int;
    for (final type in UnitCatalog.units) {
      final unit = UnitFactory.createUnit(type, pos(0, 0), ownerID: 'a');
      if (unit.combatCapability == null) continue;
      expect(unit.defenseValue * RuleCodex.defencePercent, lessThanOrEqualTo(most), reason: type.name);
    }
  });

  test('the target of an attack does not strike back', () {
    final a = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'player');
    final d = UnitFactory.createUnit(UnitType.soldierTroop, pos(1, 0), ownerID: 'ai_player');
    final state = GameState.empty()
        .withEveryoneAtWar()
        .copyWith(units: [a, d], playerManager: PlayerManager.withDefaultPlayersAndAI());
    final after = CombatSystem.performAttack(state, a, d);
    expect(after.units.firstWhere((u) => u.id == d.id).currentHealth, lessThan(d.currentHealth));
    expect(after.units.firstWhere((u) => u.id == a.id).currentHealth, a.currentHealth);
  });

  test('a tower fires one more shot where the article says so', () {
    final n = RuleCodex.numbers(RuleArticle.combat);
    final from = n['shotFrom'] as int, next = n['shotNext'] as int;
    expect(RuleCodex.towerShots(from - 1), 1);
    expect(RuleCodex.towerShots(from), 2);
    expect(RuleCodex.towerShots(next - 1), 2);
    expect(RuleCodex.towerShots(next), 3);
  });

  test('a nuclear blast leaves what the article says, and needs no war', () {
    final warhead = UnitFactory.createUnit(UnitType.nuclearWarhead, pos(0, 0), ownerID: 'player');
    final victim = UnitFactory.createUnit(UnitType.tank, pos(10, 0), ownerID: 'ai_player');
    final city = Building.create(BuildingType.cityCenter, pos(11, 0), ownerID: 'ai_player');
    final state = GameState.empty()
        .copyWith(units: [warhead, victim], buildings: [city], playerManager: PlayerManager.withDefaultPlayersAndAI());
    final after = StrikeRules.nuclearBlast(state, warhead, pos(10, 0));
    final n = RuleCodex.numbers(RuleArticle.missiles);
    expect(after.units.single.currentHealth, victim.currentHealth * (n['blastUnit'] as int) ~/ 100);
    expect(after.buildings.single.currentHealth, city.currentHealth * (n['blastBuilding'] as int) ~/ 100);
    expect(warhead.spec.missileClass, isNull, reason: 'no defence stops it, as the article says');
  });

  test('garrisons, ranks, stages and claims come from the rules', () {
    final garrisons = {for (final g in RuleCodex.garrisons) g.building: (g.bonus, g.room)};
    expect(garrisons[BuildingType.wall], (1, 2));
    expect(garrisons[BuildingType.cityCenter], (2, TowerBalance.garrisonRoom));
    expect([for (final r in RuleCodex.ranks) r.xp], [0, VeteranRules.veteranXp, VeteranRules.eliteXp]);
    expect([for (final s in RuleCodex.cityStages) CityArea.rankOf(s.level)], ['Village', 'Town', 'City', 'Capital']);
    for (final claim in RuleCodex.claims) {
      final building = Building.create(claim.building, pos(0, 0), ownerID: 'a');
      expect(TerritorySource.claimOf(building).$2, claim.radius, reason: claim.building.name);
    }
  });

  test('every era but the last has its key technology, every event and missile is listed', () {
    final eras = RuleCodex.eras;
    expect(eras.length, EraRules.eras.length);
    expect(eras.where((e) => e.keyTech == null), [eras.last]);
    expect([for (final e in RuleCodex.events) e.kind], EventKind.values);
    expect([for (final m in RuleCodex.missiles) m.unit], containsAll([UnitType.icbm, UnitType.nuclearWarhead]));
    expect([for (final t in RuleCodex.transports) t.unit], contains(UnitType.galley));
  });
}
