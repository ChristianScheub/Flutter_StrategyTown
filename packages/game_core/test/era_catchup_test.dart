import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/tactics.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// Two players, a human 'player' and the computer player 'ai_player', each with a library.
GameState world({Set<String> mine = const {}, Set<String> theirs = const {}, List<Unit> units = const [], List<Building> extra = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -8; x <= 8; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(7, 6), ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6), ownerID: 'ai_player'),
          Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          Building.create(BuildingType.library, pos(-7, -7), ownerID: 'ai_player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: mine), 'ai_player': PlayerResearch(completed: theirs)},
      );
}

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;

  group('catching up', () {
    final gun = tree.byId('gunpowder')!;
    final eraIII = {...upToEra(2)}..remove('writing');

    test('what a rival you see knows takes 30% less, an ally 50% less, the cost stays', () {
      final plain = world(mine: eraIII);
      final rival = world(mine: eraIII, theirs: {'gunpowder'});
      expect(ResearchRules.turnsFor(plain, 'player', gun), gun.turns);
      final rivalTurns = ResearchRules.turnsFor(rival, 'player', gun);
      expect(rivalTurns, EraRules.shortened(gun.turns, 0.3));
      expect(rivalTurns, lessThan(gun.turns));
      var ally = rival.copyWith(diplomacy: rival.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.alliance)));
      final allyTurns = ResearchRules.turnsFor(ally, 'player', gun);
      expect(allyTurns, EraRules.shortened(gun.turns, 0.5));
      expect(allyTurns, lessThan(rivalTurns));
      expect(gun.cost, tree.byId('gunpowder')!.cost, reason: 'the cost does not change');
      // Paying the same: the stores drop by the cost either way.
      ally = ally.updatePlayerResources('player', ally.getPlayerResources('player').addMultiple({for (final e in gun.cost.entries) e.key: e.value}));
      final lib = ally.buildings.firstWhere((b) => b.ownerID == 'player');
      final uni = Building.create(BuildingType.university, pos(6, 7), ownerID: 'player');
      ally = ally.copyWith(buildings: [...ally.buildings, uni]);
      final started = ResearchRules.startResearch(ally, 'player', uni.id, 'gunpowder');
      expect(started.ok, isTrue, reason: '${started.error} $lib');
      expect(started.state.researchOf('player').active[uni.id]!.turnsLeft, allyTurns);
    });

    test('never below two rounds, and a shorter technology keeps its own length', () {
      expect(EraRules.shortened(3, 0.3), 2);
      expect(EraRules.shortened(2, 0.5), 2);
      expect(EraRules.shortened(1, 0.5), 1);
      expect(EraRules.shortened(4, 0.5), 2);
      expect(EraRules.shortened(10, 0.3), 7);
      expect(EraRules.shortened(10, 0), 10);
      // A technology of two rounds with writing: 1 saved, floor 2.
      for (final t in tree.technologies) {
        final s = world(mine: {'writing'}, theirs: {t.id});
        expect(ResearchRules.turnsFor(s, 'player', t), greaterThanOrEqualTo(2));
      }
    });

    test('a rival that is not known to have it does not help', () {
      final s = world(mine: eraIII, theirs: {'archery'});
      expect(ResearchRules.turnsFor(s, 'player', gun), gun.turns);
      expect(EraRules.catchUpOf(s, 'player', 'archery'), CatchUp.rival);
      expect(EraRules.catchUpOf(s, 'player', 'tools'), CatchUp.none);
    });

    test('with fog of war only rivals in sight, sharing sight or allied count', () {
      final fog = world(mine: eraIII, theirs: {'gunpowder'}).copyWith(fogOfWar: true);
      // Their library is far away (-7,-7 against 7,7): not in sight.
      expect(EraRules.visibleRivals(fog, 'player'), isEmpty);
      expect(ResearchRules.turnsFor(fog, 'player', gun), gun.turns);
      // One of their units walks into my sight.
      final scout = UnitFactory.createUnit(UnitType.soldierTroop, pos(3, 3), ownerID: 'ai_player');
      final near = fog.copyWith(units: [scout]);
      expect(EraRules.visibleRivals(near, 'player'), {'ai_player'});
      expect(ResearchRules.turnsFor(near, 'player', gun), lessThan(gun.turns));
      // A deal to share sight shows their research.
      final shared = fog.copyWith(
          diplomacyDeep: true,
          diplomacy: fog.diplomacy.copyWith(deals: [const Deal('player', 'ai_player', DealTerms(sight: true, rounds: 10), 0, 10)]));
      expect(EraRules.visibleRivals(shared, 'player'), {'ai_player'});
      // Without fog everybody is seen.
      expect(EraRules.visibleRivals(world(), 'player'), {'ai_player'});
    });
  });

  group('the gap in eras in defence', () {
    Unit soldier(int x, int y, String owner) => UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

    /// A city of 'ai_player' at (0,0) with a defender on it (or [at]) and an attacker of 'player' next to it.
    ({GameState state, Unit attacker, Unit defender}) fight({int mineEra = 1, int theirEra = 1, Position? at}) {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'ai_player');
      // Next to the city centre: on its tile the city's garrison would add its own defence.
      final defender = soldier(at?.x ?? 1, at?.y ?? 0, 'ai_player');
      // A strong attacker, so that single defence points show in the rounding.
      final attacker = UnitFactory.createUnit(UnitType.tank, pos(at?.x ?? 1, (at?.y ?? 0) + 1), ownerID: 'player');
      final s = world(
        mine: upToEra(mineEra - 1),
        theirs: upToEra(theirEra - 1),
        units: [attacker, defender],
        extra: [city],
      );
      return (state: s, attacker: attacker, defender: defender);
    }

    int dealt(GameState s, Unit attacker, Unit defender) =>
        defender.currentHealth -
        CombatSystem.performAttack(s, attacker, defender).units.firstWhere((u) => u.id == defender.id).currentHealth;

    test('one defence point for each era the attacker is ahead, at most three, in the own city area', () {
      final f0 = fight();
      final even = dealt(f0.state, f0.attacker, f0.defender);
      expect(even, greaterThan(0));
      var last = even;
      for (final gap in [1, 2, 3]) {
        final f = fight(mineEra: 1 + gap);
        expect(EraRules.eraOf(f.state, 'player') - EraRules.eraOf(f.state, 'ai_player'), gap);
        expect(CombatSystem.extraDefence(f.state, f.attacker, f.defender), gap);
        final d = dealt(f.state, f.attacker, f.defender);
        expect(d, lessThan(last), reason: 'gap $gap');
        last = d;
      }
      // The cap: four eras ahead (the top era of the tree: at least five eras exist) still three points.
      final f4 = fight(mineEra: TechTree.standard.maxEra);
      expect(EraRules.eraOf(f4.state, 'player') - EraRules.eraOf(f4.state, 'ai_player'), greaterThanOrEqualTo(4));
      expect(CombatSystem.extraDefence(f4.state, f4.attacker, f4.defender), 3);
      expect(dealt(f4.state, f4.attacker, f4.defender), last);
      // Exactly the 5%-per-point formula (damage of the table aside): attack x (1 - 5% x (defence + gap)).
      final f2 = fight(mineEra: 3);
      final raw = CombatSystem.rawDamage(f2.state, f2.attacker, f2.defender);
      final expected = (f2.attacker.combatCapability!.attackValue * (1 - (f2.defender.defenseValue + 2) * 0.05)).round();
      expect(raw, expected);
    });

    test('nothing outside the own city area, nothing for the one who is ahead, nothing against oneself', () {
      // Defender far from the city (the city core is small).
      final far = fight(mineEra: 4, at: pos(6, 0));
      expect(CombatSystem.extraDefence(far.state, far.attacker, far.defender), 0);
      // The defender is ahead: the attacker gets nothing for it.
      final ahead = fight(theirEra: 4);
      expect(CombatSystem.extraDefence(ahead.state, ahead.attacker, ahead.defender), 0);
      // The other way round: the attacker of the weaker side standing in the other's city gets none.
      expect(EraRules.gapDefence(ahead.state, 'player', 'player', pos(0, 0)), 0);
    });

    test('the computer players and the fight use the same number (the preview shows what happens)', () {
      for (final gap in [0, 1, 2, 3]) {
        final f = fight(mineEra: 1 + gap);
        final tactics = Tactics(f.state, 'ai_player');
        final predicted = tactics.damage(f.attacker, f.defender);
        final real = CombatRules.attack(f.state, 'player', f.attacker.id, f.defender.position);
        expect(real.ok, isTrue);
        final left = real.state.units.firstWhere((u) => u.id == f.defender.id).currentHealth;
        expect(f.defender.currentHealth - left, predicted.round(), reason: 'gap $gap');
      }
    });
  });
}
