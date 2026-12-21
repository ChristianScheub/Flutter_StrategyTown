import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The stealth rules that act on the real state (arsenal concept 6.2.2, stage 2, PR 2.2): the bump of a move into a concealed enemy unit
/// (rule 10, the eight cases of the concept), the targets of an attack (rule 8), the stealth strike (rule 9), mines (rule 11) and the
/// caches of the path finder that must not outlive an exposure or a detection bonus. Written on a sea: every tile of a field of water.
const a = 'a', b = 'b';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// A sea of 25 x 13 tiles (x -12 to 12, y -6 to 6) with the given units, [a] and [b] at war (or at peace).
GameState sea({
  List<Unit> units = const [],
  bool war = true,
  Map<String, Set<String>> done = const {},
  int turn = 5,
  Map<String, String> mines = const {},
}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.water));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: turn,
    units: units,
    mines: mines,
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  return war ? s.withEveryoneAtWar() : s;
}

Unit get(GameState s, Unit u) => s.units.firstWhere((x) => x.id == u.id);

int exposedRound(GameState s, Unit u) => get(s, u).combatCapability!.exposedRound;

void main() {
  setUp(() => GameRng.seed(1));

  group('the bump: a move into a tile with a concealed enemy unit of the mover\'s layer (6.2.2 rule 10)', () {
    test('(i) is accepted, ends on the last free tile, spends the actions and exposes both units', () {
      final mover = unit(UnitType.submarine, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final s = sea(units: [mover, hidden]);
      // Neither side finds the other: the submarines have no detection range and are 3 tiles apart.
      expect(StealthRules.concealedFrom(s, {a}), {hidden.id});
      final r = MovementRules.moveUnit(s, a, mover.id, pos(3, 0));
      expect(r.ok, isTrue, reason: 'a move that bumps succeeds: no refusal reveals the unit');
      final after = get(r.state, mover);
      expect(after.position, pos(2, 0));
      expect(after.actionsLeft, 0);
      expect(exposedRound(r.state, mover), 5 + StealthRules.exposeRounds, reason: 'a concealed mover is exposed');
      expect(exposedRound(r.state, hidden), 5 + StealthRules.exposeRounds, reason: 'and so is the unit it bumped into');
      expect(get(r.state, hidden).position, pos(3, 0));
    });

    test('(ii) a move through such a tile ends before it', () {
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final r = MovementRules.moveUnit(sea(units: [mover, hidden]), a, mover.id, pos(4, 0));
      expect(r.ok, isTrue);
      expect(get(r.state, mover).position, pos(2, 0), reason: 'the route (1,0), (2,0), (3,0), (4,0) is cut before (3,0)');
      expect(get(r.state, mover).actionsLeft, 0);
      expect(exposedRound(r.state, hidden), greaterThan(0));
      expect(exposedRound(r.state, mover), 0, reason: 'an ordinary ship has no stealth to lose');
    });

    test('(iii) validMoves offers the tile: a different preview would reveal the unit', () {
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final s = sea(units: [mover, hidden]);
      expect(MovementRules.validMoves(s, mover), contains(pos(3, 0)));
      expect(MovementRules.isValidMove(s, mover, pos(3, 0)), isTrue);
      expect(PathFinder.blocked(s, mover, pos(3, 0)), isFalse, reason: 'the blockers leave it out: the target tile answers free');
      // A visible enemy in its place blocks, and the move is refused with `occupied`.
      final visible = sea(units: [mover, unit(UnitType.warship, 3, 0, b)]);
      expect(MovementRules.validMoves(visible, mover), isNot(contains(pos(3, 0))));
      expect(MovementRules.moveUnit(visible, a, mover.id, pos(3, 0)).error, ActionError.occupied);
    });

    test('(iv) at peace the unit is passed like a visible one: nothing stops the mover and nothing is exposed', () {
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final s = sea(units: [mover, hidden], war: false);
      final r = MovementRules.moveUnit(s, a, mover.id, pos(3, 0));
      expect(r.ok, isTrue);
      expect(get(r.state, mover).position, pos(3, 0));
      expect(get(r.state, mover).actionsLeft, mover.actionsLeft - 3);
      expect(exposedRound(r.state, hidden), 0);
    });

    test('(v) on the perception state the move is an ordinary move onto free water, and the real state decides when it is executed', () {
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final real = sea(units: [mover, hidden]);
      final seen = Perception.of(real, a);
      expect(seen.units.map((u) => u.id), [mover.id], reason: 'the concealed unit is not in the perception');
      expect(MovementRules.validMoves(seen, mover), contains(pos(3, 0)));
      expect(MovementRules.moveUnit(seen, a, mover.id, pos(3, 0)).state.units.single.position, pos(3, 0), reason: 'on what the player sees nothing is in the way');
      final session = AgentSession(real, a);
      expect(session.move(mover.id, pos(3, 0)), isTrue);
      expect(get(session.real, mover).position, pos(2, 0), reason: 'the command ran on the real state: the bump');
      expect(get(session.real, mover).actionsLeft, 0);
    });

    test('(vi) a cached context is not reused after the round passes `exposedRound`, (vi-b) nor across a change of the research that finds the unit', () {
      PathFinder.memoize = true;
      addTearDown(() => PathFinder.memoize = false);
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final plain = sea(units: [mover, hidden]);
      final exposed = StealthRules.expose(plain, [hidden.id]); // exposed in rounds 5 and 6
      expect(PathFinder.blocked(exposed, mover, pos(3, 0)), isTrue, reason: 'an exposed unit blocks like any visible enemy');
      final later = exposed.copyWith(turn: 7); // the same lists, the exposure is over
      expect(identical(later.units, exposed.units), isTrue);
      expect(PathFinder.blocked(later, mover, pos(3, 0)), isFalse, reason: 'not the blocker set of the earlier round');
      expect(PathFinder.blocked(exposed, mover, pos(3, 0)), isTrue, reason: 'and the earlier round is answered as it was');
      // (vi-b) a destroyer 5 tiles from the submarine does not find it (6 - 2 = 4); with sonar (+2) it does: the same lists, a new research map.
      final destroyer = unit(UnitType.destroyer, 8, 0, a);
      final far = sea(units: [mover, hidden, destroyer]);
      expect(StealthRules.concealedFrom(far, {a}), {hidden.id});
      expect(PathFinder.blocked(far, mover, pos(3, 0)), isFalse);
      final sonar = far.copyWith(research: {a: const PlayerResearch(completed: {'sonar'})});
      expect(identical(sonar.units, far.units), isTrue);
      expect(PathFinder.blocked(sonar, mover, pos(3, 0)), isTrue, reason: 'the detection bonus finds it: it blocks again');
    });

    test('(vii) a bump on the first tile of the route would leave the mover where it was: it cannot arise, because the unit beside the mover is always found', () {
      // The first tile of a route is next to the mover, and a unit next to a stealth unit always finds it (rule 3): a concealed enemy
      // is never on the first tile. A unit there is a visible enemy and blocks like one (the guard in `MovementRules.moveUnit` stays for a
      // state in which the set was not worked out for this mover).
      final mover = unit(UnitType.warship, 0, 0, a), beside = unit(UnitType.submarine, 1, 0, b);
      final s = sea(units: [mover, beside]);
      expect(StealthRules.concealedFrom(s, {a}), isEmpty, reason: 'next to the mover: found');
      expect(PathFinder.blocked(s, mover, pos(1, 0)), isTrue);
      expect(MovementRules.moveUnit(s, a, mover.id, pos(1, 0)).error, ActionError.occupied);
      // The route round it is an ordinary move.
      final r = MovementRules.moveUnit(s, a, mover.id, pos(2, 1));
      expect(r.ok, isTrue);
      expect(get(r.state, mover).position, pos(2, 1));
      expect(exposedRound(r.state, beside), 0);
    });

    test('(viii) the exposure of a unit without a capability is skipped (the spy and the drone, whose types come in stages 5 and 9): `expose` leaves it', () {
      // No unarmed stealth type exists yet; the rule that the bump relies on is `StealthRules.expose` ignoring a unit with no `CombatCapability`
      // (stealth_rules_test), and the mover that stops beside it finds it by adjacency (rule 3): the neighbour of a concealed unit sees it.
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 2, 0, b);
      final r = MovementRules.moveUnit(sea(units: [mover, hidden]), a, mover.id, pos(2, 0));
      expect(get(r.state, mover).position, pos(1, 0));
      expect(StealthRules.concealedFrom(r.state, {a}), isEmpty, reason: 'next to it the mover finds it (and it is exposed)');
      expect(StealthRules.concealedFrom(r.state.copyWith(turn: 9), {a}), isEmpty, reason: 'even when the exposure is over: adjacency');
    });

    test('an aircraft does not bump into a submarine, and a submarine does not bump into an aircraft: only the same layer', () {
      final fighter = unit(UnitType.fighter, 0, 0, a), hidden = unit(UnitType.submarine, 2, 0, b);
      final s = sea(units: [fighter, hidden]);
      final r = MovementRules.moveUnit(s, a, fighter.id, pos(3, 0));
      expect(r.ok, isTrue);
      expect(get(r.state, fighter).position, pos(3, 0));
      expect(exposedRound(r.state, hidden), 0);
    });

    test('a mover that stops beside the unit is not told by a refusal: the same move to a free tile and to the tile of the unit succeed alike', () {
      final mover = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final s = sea(units: [mover, hidden]);
      expect(MovementRules.moveUnit(s, a, mover.id, pos(3, 0)).ok, isTrue);
      expect(MovementRules.moveUnit(s, a, mover.id, pos(3, 1)).ok, isTrue);
    });
  });

  group('targets: a player cannot target what its side does not see (rule 8)', () {
    test('an attack on a tile where the attacker\'s side sees no unit is `nothingToAttack`; found or exposed, the same attack lands', () {
      final warship = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b);
      final s = sea(units: [warship, hidden]);
      expect(CombatRules.attack(s, a, warship.id, pos(3, 0)).error, ActionError.nothingToAttack);
      expect(CombatRules.targetAt(s, warship, pos(3, 0)), isNull);
      // A destroyer of the side within 4 tiles finds it: the attack lands.
      final destroyer = unit(UnitType.destroyer, 3, 4, a);
      final found = sea(units: [warship, hidden, destroyer]);
      expect(CombatRules.attack(found, a, warship.id, pos(3, 0)).ok, isTrue);
      // Exposed, every player sees it.
      final exposed = StealthRules.expose(s, [hidden.id]);
      expect(CombatRules.attack(exposed, a, warship.id, pos(3, 0)).ok, isTrue);
    });

    test('a concealed unit in a stack is skipped: the shot hits the others on the tile', () {
      final warship = unit(UnitType.warship, 0, 0, a), hidden = unit(UnitType.submarine, 3, 0, b), open = unit(UnitType.warship, 3, 0, b);
      final s = sea(units: [warship, hidden, open]);
      expect(CombatRules.targetAt(s, warship, pos(3, 0))!.id, open.id);
      final r = CombatRules.attack(s, a, warship.id, pos(3, 0));
      expect(r.ok, isTrue);
      expect(get(r.state, hidden).currentHealth, hidden.currentHealth, reason: 'the concealed unit was not hit');
      expect(get(r.state, open).currentHealth, lessThan(open.currentHealth));
    });

    test('the attack of a stealth unit exposes it for two rounds, whatever it hit', () {
      final sub = unit(UnitType.submarine, 0, 0, a), target = unit(UnitType.warship, 2, 0, b);
      final r = CombatRules.attack(sea(units: [sub, target]), a, sub.id, pos(2, 0));
      expect(r.ok, isTrue);
      expect(exposedRound(r.state, sub), 7);
      expect(StealthRules.isExposed(r.state, get(r.state, sub)), isTrue);
      expect(StealthRules.concealedFrom(r.state, {b}), isEmpty, reason: 'the target\'s side sees it now');
    });
  });

  group('the stealth strike: x1.25 for an un-exposed stealth unit, at most every second round (rule 9)', () {
    Unit rested(Unit u) => u.copyWith(actionsLeft: u.maxActions);

    test('the preview equals the damage, with and without the factor', () {
      final sub = unit(UnitType.submarine, 0, 0, a), target = unit(UnitType.warship, 2, 0, b);
      final s = sea(units: [sub, target]);
      // raw = round(18 x (1 - 6 x 0.05)) = round(12.6) = 13; the submarine against the warship role is x1.6; the strike x1.25.
      expect(CombatSystem.rawDamage(s, sub, target), 13);
      final breakdown = AttackBreakdown.of(s, sub, target);
      expect(breakdown.stealth, 1.25);
      expect(breakdown.kind, 1.6);
      expect(breakdown.damage, 26, reason: 'round(13 x 1.6 x 1.25) = 26');
      expect(breakdown.lines.map((l) => l.key), contains('stealth'));
      expect(CombatSystem.attackDamage(s, sub, target), breakdown.damage);
      final r = CombatRules.attack(s, a, sub.id, pos(2, 0));
      expect(get(r.state, target).currentHealth, target.currentHealth - 26);
      // The same attack in the next round, exposed: round(13 x 1.6) = 21.
      final exposed = rested(get(r.state, sub));
      final next = r.state.copyWith(turn: 6, units: [for (final u in r.state.units) u.id == sub.id ? exposed : u]);
      final b2 = AttackBreakdown.of(next, get(next, sub), get(next, target));
      expect((b2.stealth, b2.damage), (1.0, 21));
      expect(b2.lines.map((l) => l.key), isNot(contains('stealth')));
      expect(CombatSystem.attackDamage(next, get(next, sub), get(next, target)), 21);
    });

    test('a strike in round t gives the factor again in round t + 2, not in t + 1: at most every second round', () {
      final sub = unit(UnitType.submarine, 0, 0, a), target = unit(UnitType.cruiser, 2, 0, b);
      var s = sea(units: [sub, target]);
      final damages = <int>[];
      for (var round = 5; round <= 8; round++) {
        s = s.copyWith(turn: round, units: [for (final u in s.units) u.id == sub.id ? rested(u) : u]);
        final before = get(s, target).currentHealth;
        final r = CombatRules.attack(s, a, sub.id, pos(2, 0));
        expect(r.ok, isTrue, reason: 'round $round');
        s = r.state;
        damages.add(before - get(s, target).currentHealth);
        // Heal the target so it survives every round.
        s = s.copyWith(units: [for (final u in s.units) u.id == target.id ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: before)) : u]);
      }
      // Round 5: the factor (exposed until 7); 6: exposed; 7: the strike of round 6 renewed the exposure to round 8, so no factor; 8: none.
      expect(damages[0], greaterThan(damages[1]));
      expect(damages[1], damages[2], reason: 'a unit that strikes in every round is exposed all the time and has the factor once');
      expect(damages[2], damages[3]);
    });

    test('a unit that holds fire for a round has the factor again two rounds after its strike', () {
      final sub = unit(UnitType.submarine, 0, 0, a), target = unit(UnitType.cruiser, 2, 0, b);
      var s = sea(units: [sub, target]);
      s = CombatRules.attack(s, a, sub.id, pos(2, 0)).state; // round 5: the factor; exposed until round 7
      s = s.copyWith(turn: 6, units: [for (final u in s.units) u.id == sub.id ? rested(u) : u]);
      expect(StealthRules.strikeFactor(s, get(s, sub)), 1.0, reason: 'round 6: still exposed');
      s = s.copyWith(turn: 7);
      expect(StealthRules.strikeFactor(s, get(s, sub)), 1.25, reason: 'round 7: the factor again (the unit held fire in round 6)');
    });

    test('an ordinary unit gets no factor and shows no stealth line', () {
      final warship = unit(UnitType.warship, 0, 0, a), target = unit(UnitType.warship, 2, 0, b);
      final s = sea(units: [warship, target]);
      final bd = AttackBreakdown.of(s, warship, target);
      expect(bd.stealth, 1.0);
      expect(bd.lines.map((l) => l.key), isNot(contains('stealth')));
    });
  });

  group('mines (rule 11)', () {
    test('a mine hits a submerged unit at war like any boat, and exposes it; the mine layer\'s side sees it then', () {
      final sub = unit(UnitType.submarine, 0, 0, a);
      final s = sea(units: [sub], mines: {GameState.mineKey(pos(2, 0)): b});
      final r = MovementRules.moveUnit(s, a, sub.id, pos(3, 0));
      expect(r.ok, isTrue);
      final after = get(r.state, sub);
      expect(after.position, pos(2, 0));
      expect(after.currentHealth, sub.currentHealth - EngineeringRules.mineDamage);
      expect(after.actionsLeft, 0);
      expect(exposedRound(r.state, sub), 7);
      expect(StealthRules.concealedFrom(r.state, {b}), isEmpty);
      expect(r.state.mines, isEmpty, reason: 'the mine is spent');
    });

    test('at peace a mine does not hit it and nothing is exposed', () {
      final sub = unit(UnitType.submarine, 0, 0, a);
      final s = sea(units: [sub], war: false, mines: {GameState.mineKey(pos(2, 0)): b});
      final r = MovementRules.moveUnit(s, a, sub.id, pos(3, 0));
      expect(get(r.state, sub).position, pos(3, 0));
      expect(get(r.state, sub).currentHealth, sub.currentHealth);
      expect(exposedRound(r.state, sub), 0);
    });
  });

  group('no cargo (rule 12): a stealth unit is not a passenger', () {
    test('the boat of its owner refuses it, and it is not offered a boat to step on', () {
      final sub = unit(UnitType.submarine, 0, 0, a), cruiser = unit(UnitType.cruiser, 1, 0, a);
      final s = sea(units: [sub, cruiser]);
      expect(NavalRules.embark(s, a, sub.id, cruiser.id).error, ActionError.wrongUnitType);
      expect(MovementRules.boardableBoat(s, sub, pos(1, 0)), isNull);
    });
  });
}
