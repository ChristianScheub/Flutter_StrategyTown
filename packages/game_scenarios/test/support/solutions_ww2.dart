import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions_ww1.dart';

/// Aircraft of the player fly from their base against the nearest of [targets] within their radius, else whatever they
/// reach (with [only], nothing else). One with nothing in reach moves up to a base of its own that is nearer to the
/// targets, [base] when hurt.
void sortie(Bot bot, Iterable<Position> targets, Position base, {bool only = false}) {
  for (final plane in [for (final u in bot.mine()) if (u.isAir && u.isCombatUnit) u]) {
    int near(Position from) => targets.fold(1 << 20, (best, t) => Bot.distance(t, from) < best ? Bot.distance(t, from) : best);
    bot.fly(plane.id, first: targets.toList()..sort((a, b) => Bot.distance(a, plane.position).compareTo(Bot.distance(b, plane.position))), only: only);
    final u = bot.unit(plane.id);
    if (u == null || u.actionsLeft <= 0) continue;
    final hurt = u.currentHealth <= u.maxHealth ~/ 2;
    final homes = [for (final at in AirBases.positionsOf(bot.state, bot.me)) if (at != u.position && (hurt ? at == base : near(at) < near(u.position))) at]
      ..sort((a, b) => near(a).compareTo(near(b)));
    for (final at in homes) {
      if (bot.run(AirRelocate(bot.me, [plane.id], at))) break;
    }
  }
}

/// The fighters that are neither aircraft nor ships.
List<String> ground(Bot bot) => [for (final id in fighters(bot)) if (!bot.unit(id)!.isAir && !bot.unit(id)!.isNaval) id];

List<String> ships(Bot bot) => [for (final id in fighters(bot)) if (bot.unit(id)!.isNaval) id];

List<Position> buildingsAt(Bot bot, List<(int, int)> places) =>
    [for (final (x, y) in places) if (bot.state.buildings.any((b) => b.position == at(x, y) && b.ownerID != bot.me)) at(x, y)];

/// Ships of the group [tag] take the waiting [passengers] from the near shore (water column [load]) to the far one
/// (column [land]) and put them ashore there.
void ferry(Bot bot, List<String> passengers, {required int load, required int land, String tag = 'boat'}) {
  Set<String> aboard() => {for (final ids in bot.state.cargo.values) ...ids};
  for (final boatId in group(bot, tag)) {
    var boat = bot.unit(boatId)!;
    final carried = [...?bot.state.cargo[boatId]];
    if (carried.isNotEmpty && boat.position.x >= land - 1) {
      for (final id in carried) {
        for (final (dx, dy) in const [(1, 0), (1, 1), (1, -1), (0, 1), (0, -1)]) {
          final shore = Position(x: boat.position.x + dx, y: boat.position.y + dy);
          if (NavalRules.canLandAlone(bot.state, bot.me, shore) && bot.run(Disembark(bot.me, id, shore))) break;
        }
      }
    }
    final waiting = [for (final id in passengers) if (bot.unit(id) != null && !aboard().contains(id) && bot.unit(id)!.position.x < load) id];
    boat = bot.unit(boatId)!;
    for (final id in waiting) {
      if (boat.position.x <= load) bot.run(Embark(bot.me, id, boatId));
    }
    final full = (bot.state.cargo[boatId]?.length ?? 0);
    final goHome = full == 0 && waiting.isNotEmpty;
    final onward = full > 0 && (full >= UnitSpecs.of(boat.type).capacity || waiting.isEmpty || boat.position.x > load);
    for (var dy = 0; dy < 8 && (goHome || onward); dy++) {
      final y = (boat.position.y + (dy.isEven ? dy ~/ 2 : -(dy ~/ 2 + 1)));
      if (y < 1 || y > 26) continue;
      final to = Position(x: goHome ? load : land, y: y);
      final before = bot.unit(boatId)!.position;
      bot.march(boatId, to);
      if (bot.unit(boatId)!.position != before) break;
    }
  }
  // Those still ashore walk to the nearest ship with room.
  for (final id in passengers) {
    final u = bot.unit(id);
    if (u == null || aboard().contains(id) || u.position.x >= load) continue;
    final boats = [for (final b in group(bot, tag)) if ((bot.state.cargo[b]?.length ?? 0) < UnitSpecs.of(bot.unit(b)!.type).capacity) bot.unit(b)!.position]
      ..sort((a, b) => Bot.distance(a, u.position).compareTo(Bot.distance(b, u.position)));
    if (boats.isNotEmpty) bot.march(id, Position(x: load - 1, y: boats.first.y));
    for (final b in group(bot, tag)) {
      if (bot.run(Embark(bot.me, id, b))) break;
    }
  }
}

/// The troops of [ids] that have reached the far shore (east of [shore]).
List<String> ashore(Bot bot, List<String> ids, int shore) {
  final aboard = {for (final c in bot.state.cargo.values) ...c};
  return [for (final id in ids) if (bot.unit(id) != null && !aboard.contains(id) && bot.unit(id)!.position.x > shore) id];
}

/// Hunts with those of [ids] that are fit; the hurt (less than [share] of their health) only shoot and fall back to [rear].
void wary(Bot bot, List<String> ids, List<Position> targets, Position rear, double share) {
  final hurt = [for (final id in ids) if (bot.unit(id)!.currentHealth < bot.unit(id)!.maxHealth * share) id];
  hunt(bot, [for (final id in ids) if (!hurt.contains(id)) id], targets);
  for (final id in hurt) {
    bot.strike([id]);
    if (bot.unit(id) != null) bot.march(id, rear);
  }
}

/// The units [ids] fight as one: they fire together at the enemy that falls to the fewest of them, each from the tile in
/// its reach where the fewest enemies can answer. When nobody can be felled they fire at the one they hurt most, if
/// [bold] or an enemy is near enough to strike anyway. Whoever has no target goes to [post]. The [frail], and whoever has
/// lost more than half of its health, fire only from where nobody can answer, and are kept out of reach.
void together(Bot bot, List<String> ids, Set<String> sides, Position post, {bool bold = false, Set<UnitType> frail = const {}}) {
  bool shy(Unit u) => frail.contains(u.type) || u.currentHealth * 2 < u.maxHealth;
  bool seen(Unit u) => !StealthRules.isConcealed(bot.state, u, {bot.me});
  List<Unit> enemies() => [
        for (final u in bot.state.units)
          if (sides.contains(bot.state.scenario!.factionOf[u.ownerID]) && seen(u)) u,
      ];
  int reach(Unit u) => u.spec.actions + u.combatCapability!.attackRange - 1;
  final free = [for (final id in ids) if (bot.unit(id)?.canAct ?? false) id];
  while (free.isNotEmpty) {
    final foes = enemies();
    if (foes.isEmpty) break;
    // For each fighter still free: the tiles it can fire from this round.
    final tiles = {
      for (final id in free)
        id: {
          bot.unit(id)!.position,
          for (final e in PathFinder.moveCosts(bot.state, bot.unit(id)!).entries)
            if (e.value < bot.unit(id)!.actionsLeft) e.key,
        },
    };
    int danger(Unit me, Position p) => foes.where((f) => f.combatCapability != null && CombatSystem.canHit(f, me) && Bot.distance(f.position, p) <= reach(f)).length;
    for (final id in free) {
      final u = bot.unit(id)!;
      if (shy(u)) tiles[id]!.removeWhere((p) => danger(u, p) > 1);
    }
    Unit? target;
    List<String> party = const [];
    var bestScore = double.infinity;
    for (final foe in foes) {
      final can = [
        for (final id in free)
          if (CombatSystem.canHit(bot.unit(id)!, foe) &&
              tiles[id]!.any((p) => Bot.distance(p, foe.position) <= bot.unit(id)!.combatCapability!.attackRange))
            (id, CombatSystem.attackDamage(bot.state, bot.unit(id)!, foe)),
      ]..sort((a, b) => b.$2.compareTo(a.$2));
      if (can.isEmpty) continue;
      var left = foe.currentHealth;
      final chosen = <String>[];
      for (final (id, hit) in can) {
        if (left <= 0) break;
        chosen.add(id);
        left -= hit;
      }
      final score = left <= 0 ? chosen.length.toDouble() : 1000.0 + left;
      if (score < bestScore) {
        bestScore = score;
        target = foe;
        party = chosen;
      }
    }
    if (target == null) break;
    if (bestScore >= 1000 && !bold && !free.any((id) => danger(bot.unit(id)!, bot.unit(id)!.position) > 0)) break;
    // The sturdiest go first: they take the near tiles.
    for (final id in party) {
      free.remove(id);
      final u = bot.unit(id)!;
      if (bot.unit(target.id) == null) continue;
      final from = [for (final p in tiles[id]!) if (Bot.distance(p, target.position) <= u.combatCapability!.attackRange) p]
        ..sort((a, b) {
          final d = danger(u, a).compareTo(danger(u, b));
          return d != 0 ? d : Bot.distance(a, u.position).compareTo(Bot.distance(b, u.position));
        });
      for (final p in from) {
        if (p != u.position && !bot.run(MoveUnit(bot.me, id, p))) continue;
        bot.run(Attack(bot.me, id, target.position));
        break;
      }
    }
  }
  for (final id in free) {
    final u = bot.unit(id);
    if (u == null) continue;
    if (!shy(u)) {
      bot.march(id, post);
      continue;
    }
    final foes = [for (final f in enemies()) if (f.combatCapability != null && CombatSystem.canHit(f, u)) f];
    int threats(Position p) => foes.where((f) => Bot.distance(f.position, p) <= reach(f)).length;
    final places = [u.position, ...PathFinder.moveCosts(bot.state, u).keys]
      ..sort((a, b) {
        final d = threats(a).compareTo(threats(b));
        return d != 0 ? d : Bot.distance(a, post).compareTo(Bot.distance(b, post));
      });
    if (places.first != u.position) bot.run(MoveUnit(bot.me, id, places.first));
  }
}

/// Mission 8 with the order given in round [order]: until then the fleet hunts the submarines that lie in wait.
void Function(Bot bot) decide(int order) => (bot) {
      final commander = bot.mine(UnitType.commander).firstOrNull;
      if (stageOf(bot) == 'order' && commander != null) {
        bot.march(commander.id, at(bot.state.turn >= order ? 5 : 2, 13));
      }
      final boats = foes(bot, {'boats'});
      final planes = [for (final id in fighters(bot)) if (bot.unit(id)!.isAir) id];
      final waveIsHere = bot.state.scenario!.objectives!.fired.any((t) => t.endsWith('Boats'));
      if (!waveIsHere || boats.length > 1) {
        // Against the small wave the fleet sails out to where its fighters still reach; the great one it awaits by the harbour.
        together(bot, [...ships(bot), ...planes], {'boats'}, !waveIsHere ? (order < 12 ? at(8, 15) : at(10, 6)) : at(order < 12 ? 12 : 9, 12), frail: {UnitType.scoutBoat});
        sortie(bot, boats, at(6, 5));
        return;
      }
      // Then the big ships go for the fortress, and the destroyers stay out of its reach.
      sortie(bot, foes(bot, {'battery'}), at(6, 5));
      final big = [for (final id in ships(bot)) if (const {UnitType.warship, UnitType.galleon}.contains(bot.unit(id)!.type)) id];
      hunt(bot, big, [at(33, 12)]);
      together(bot, [for (final id in ships(bot)) if (!big.contains(id)) id], {'boats'}, at(20, 12), frail: {UnitType.destroyer, UnitType.scoutBoat});
    };

/// Mission 9: all sixteen jump in the same round, eight at each tower, take it together and hold it from the inside.
void Function(Bot bot) nightDropPlayer() {
  var dropped = false;
  final squad = <String, int>{};
  return (bot) {
    const towers = [(19, 9), (19, 15)];
    // Beside the tower first, then behind it.
    const landing = [
      [(18, 9), (19, 8), (18, 8), (17, 9), (17, 8), (18, 7), (17, 10), (16, 9)],
      [(18, 15), (19, 16), (18, 16), (17, 15), (17, 16), (18, 17), (17, 14), (16, 15)],
    ];
    final planes = group(bot, 'planes');
    final paras = group(bot, 'army');
    Set<String> aboard() => {for (final c in bot.state.cargo.values) ...c};
    if (!dropped) {
      if (aboard().length < paras.length) {
        for (final plane in planes) {
          bot.march(plane, at(7, 12));
        }
      }
      for (final (i, id) in paras.indexed) {
        squad.putIfAbsent(id, () => i ~/ 8);
        if (aboard().contains(id)) continue;
        for (final plane in planes) {
          if ((bot.state.cargo[plane]?.length ?? 0) < 4 && bot.run(Embark(bot.me, id, plane))) break;
        }
        if (aboard().contains(id)) continue;
        bot.march(id, at(7, 12));
        for (final plane in planes) {
          if ((bot.state.cargo[plane]?.length ?? 0) < 4 && bot.run(Embark(bot.me, id, plane))) break;
        }
      }
      if (paras.every(aboard().contains)) {
        for (final (i, plane) in planes.indexed) {
          bot.march(plane, at(16, i < 2 ? 10 : 14));
        }
        if (planes.every((p) => bot.unit(p)!.position.x >= 16)) {
          dropped = true;
          for (final (i, plane) in planes.indexed) {
            for (final id in [...?bot.state.cargo[plane]]) {
              squad[id] = i ~/ 2;
              for (final (x, y) in landing[i ~/ 2]) {
                if (NavalRules.canLandAlone(bot.state, bot.me, at(x, y)) && bot.run(Disembark(bot.me, id, at(x, y)))) break;
              }
            }
          }
        }
      }
    } else {
      for (final plane in planes) {
        bot.march(plane, at(7, 12));
      }
    }
    for (final (i, (x, y)) in towers.indexed) {
      final men = [for (final id in paras) if (squad[id] == i && !aboard().contains(id) && bot.unit(id)!.position.x > 14) id];
      final tower = at(x, y);
      for (final id in men) {
        final mine = bot.state.buildings.any((b) => b.position == tower && b.ownerID == bot.me);
        if (mine) {
          bot.march(id, tower);
          bot.strike([id]);
        } else {
          if (Bot.distance(bot.unit(id)!.position, tower) > 1) bot.march(id, at(x - 1, y));
          if (!bot.run(Attack(bot.me, id, tower))) bot.strike([id]);
        }
      }
    }
  };
}

/// The test players of chapter 9.
final Map<String, void Function(Bot bot) Function()> ww2Solutions = {
  'ike_02': () => (bot) {
        sortie(bot, foes(bot, {'corps', 'field', 'paras'}), at(7, 14));
        // A guard never leaves the city: the paratroopers will come down beside it.
        final guard = [for (final id in ground(bot)) if (bot.unit(id)!.type == UnitType.motorizedInfantry) id].reversed.take(3).toList();
        final raiders = foes(bot, {'paras'});
        hunt(bot, guard, raiders.isNotEmpty ? raiders : [at(3, 9), at(3, 17)]);
        final army = [for (final id in ground(bot)) if (!guard.contains(id)) id];
        if (stageOf(bot) == 'airfield') {
          final near = foes(bot, {'corps'}).where((p) => p.x < 34).toList();
          hunt(bot, army, near.isNotEmpty ? near : [at(38, 12)]);
          if (foes(bot, {'field'}).isEmpty) {
            for (final id in army) {
              bot.march(id, at(38, 12));
            }
          }
        } else {
          hunt(bot, army, raiders);
        }
      },
  'ike_03': () => (bot) {
        if (stageOf(bot) == 'back') {
          bot.strike();
          var i = 0;
          for (final id in [...ground(bot), for (final c in bot.mine(UnitType.commander)) c.id]) {
            bot.march(id, at(10 + i % 4, const [7, 18, 12, 14][i++ % 4]));
          }
          bot.strike();
        } else {
          // Until his army is near, they wait in front of the ridge.
          final near = foes(bot, {'africa'}).where((p) => p.x <= 22).toList();
          wary(bot, ground(bot), near.isNotEmpty ? near : [at(18, 12)], at(10, 12), 0.7);
        }
      },
  'ike_04': () => (bot) {
        final sea = stageOf(bot) == 'sea';
        sortie(bot, foes(bot, sea ? {'ships'} : {}), at(20, 13));
        for (final id in ships(bot)) {
          hunt(bot, [id], foes(bot, {'ships'}));
        }
        if (!sea) {
          final near = foes(bot, {'reserve'}).where((p) => p.x <= 28).toList();
          hunt(bot, ground(bot), near.isNotEmpty ? near : buildingsAt(bot, [(27, 8), (27, 18)]));
        } else {
          hunt(bot, ground(bot), foes(bot, {'reserve', 'hill'}));
        }
      },
  'ike_06': () => (bot) {
        final enemies = foes(bot, {'panzer'});
        // The planes leave the hill guard be: struck, it would come down on the beach.
        sortie(bot, enemies, at(9, 17), only: true);
        // Back to the beach while they come; then out after the thrust that waits inland.
        final near = enemies.where((p) => p.x <= 22).toList();
        // Until the armistice the army goes at the hill guard: struck, it would come down on the beach and the planes.
        final hill = bot.state.scenario!.objectives!.fired.contains('armistice') ? <Position>[] : foes(bot, {'italians'});
        final fresh = stageOf(bot) == 'first' ? (hill.isNotEmpty ? hill : [at(12, 8), at(12, 19)]) : enemies;
        // Against the columns they fight as one; the stragglers are run down.
        if (near.length > 12) {
          together(bot, [...ground(bot), ...ships(bot)], {'panzer', 'italians'}, at(12, 13), bold: true);
        } else {
          hunt(bot, [...ground(bot), ...ships(bot)], near.isNotEmpty ? near : fresh);
        }
      },
  'ike_07': () => (bot) {
        final raid = foes(bot, {'boats'});
        final warned = bot.state.scenario!.objectives!.due.containsKey('raid');
        if (raid.isNotEmpty || warned) {
          // The raid goes for the harbour: everybody who can hit a boat comes home and fights it there.
          sortie(bot, raid, at(7, 12));
          for (final id in [...ships(bot), for (final u in bot.mine(UnitType.mobileFlak)) u.id]) {
            hunt(bot, [id], raid.where((p) => Bot.distance(p, at(10, 16)) <= 5).followedBy([at(10, 16)]));
          }
          return;
        }
        final fields = buildingsAt(bot, [(15, 10), (15, 14)]);
        final targets = stageOf(bot) == 'fields' ? fields : foes(bot, {'battery'});
        // The flak towers come down first: they cost aircraft every round they stand.
        final towers = [for (final b in bot.state.buildings) if (b.ownerID != bot.me && b.type == BuildingType.flakTower && (stageOf(bot) != 'fields' || b.position.x < 20)) b.position];
        // Nothing else is worth flying into the flak for.
        final aim = towers.isNotEmpty ? towers : targets;
        // The flak fires at the first that come: the soundest lead, so that the hits are shared and nobody falls.
        final wing = [for (final u in bot.mine()) if (u.isAir) u]..sort((a, b) => b.currentHealth.compareTo(a.currentHealth));
        for (final plane in wing) {
          bot.fly(plane.id, first: aim, only: true);
        }
        for (final id in ships(bot)) {
          hunt(bot, [id], [at(11, 12)]);
        }
      },
  'ike_08': () => decide(1),
  'ike_01': () => (bot) {
        final troops = ground(bot);
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 12)]);
        }
        ferry(bot, troops, load: 7, land: 10);
        final landed = ashore(bot, troops, 10);
        final relief = foes(bot, {'axis'});
        // The column storms on by itself: it is met together at the fort, not one by one on the road.
        if (stageOf(bot) == 'road' && !relief.any((p) => Bot.distance(p, at(20, 12)) <= 7)) {
          bot.strike(landed);
          for (final (i, id) in landed.indexed) {
            bot.march(id, at(19 + i % 3, 9 + i % 7));
          }
          bot.strike(landed);
          return;
        }
        // Ashore they close up before they go at the fort.
        if (stageOf(bot) == 'harbour' && landed.length < 14) {
          bot.strike(landed);
          for (final id in landed) {
            bot.march(id, at(15, 12));
          }
          return;
        }
        hunt(bot, landed, relief.isNotEmpty ? relief : [...foes(bot, {'vichy'}), ...buildingsAt(bot, [(20, 12)])]);
      },
  'ike_05': () => (bot) {
        // The paratroopers stay on the far side as the guard of the airfield and the commander.
        final paras = [for (final id in group(bot, 'army')) if (bot.unit(id)!.type == UnitType.paratrooper) id];
        final troops = [for (final id in ground(bot)) if (bot.unit(id)!.type == UnitType.marines || paras.take(6).contains(id)) id];
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 12)]);
        }
        ferry(bot, troops, load: 7, land: 10);
        final landed = ashore(bot, troops, 10);
        final counter = foes(bot, {'axis'});
        final raiders = counter.where((p) => p.x <= 6).toList();
        hunt(bot, [for (final id in ground(bot)) if (paras.skip(6).contains(id)) id], raiders.isNotEmpty ? raiders : [at(3, 11), at(3, 13)]);
        final ashoreFoes = counter.where((p) => p.x > 6 && (stageOf(bot) == 'beach' || p.x > 10)).toList();
        // The counter-attack is announced from the north and the south: half of the troops wait for each column, and once
        // it is there they fire together with the ships.
        if (stageOf(bot) == 'beach') {
          final fleet = ships(bot).where((id) => !group(bot, 'boat').contains(id)).toList();
          if (ashoreFoes.isNotEmpty) {
            together(bot, [...landed, ...fleet], {'axis'}, at(14, 8));
            return;
          }
          for (final north in [true, false]) {
            hunt(bot, [for (final (i, id) in landed.indexed) if (i.isEven == north) id], [at(19, north ? 8 : 15)]);
          }
          for (final id in fleet) {
            hunt(bot, [id], [at(10, 12)]);
          }
          return;
        }
        // In the town they make straight for the harbour.
        for (final id in landed) {
          bot.run(Attack(bot.me, id, at(30, 12)));
        }
        for (final id in landed) {
          bot.march(id, at(29, 12));
          bot.run(Attack(bot.me, id, at(30, 12)));
        }
        bot.strike();
        for (final id in ships(bot)) {
          hunt(bot, [id], [...foes(bot, {'italy'}), ...buildingsAt(bot, [(30, 12)])]);
        }
      },
  'ike_09': nightDropPlayer,
  'ike_10': () => (bot) {
        final troops = ground(bot);
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 16)]);
        }
        ferry(bot, troops.where((id) => bot.unit(id)!.type != UnitType.commander).toList(), load: 8, land: 11);
        final landed = ashore(bot, troops, 11);
        final stage = stageOf(bot);
        sortie(bot, foes(bot, stage == 'pocket' ? {'columns'} : {'beach', 'seventh'}), at(5, 18));
        const bunkers = [(14, 4), (14, 7), (14, 14), (14, 17), (14, 24), (14, 27)];
        if (stage == 'beaches') {
          hunt(bot, landed, [...buildingsAt(bot, bunkers), ...foes(bot, {'beach'})]);
        } else if (stage == 'port') {
          final armour = foes(bot, {'seventh'}).where((p) => p.x <= 32).toList();
          // The tanks do not wait for the port: they cut into the columns before these get away.
          final fast = [for (final id in landed) if (bot.unit(id)!.type == UnitType.tank) id];
          final rest = [for (final id in landed) if (!fast.contains(id)) id];
          hunt(bot, fast, foes(bot, {'columns'}));
          hunt(bot, rest, armour.isNotEmpty ? armour : buildingsAt(bot, [(26, 4)]));
          for (final id in rest) {
            if (armour.isEmpty) bot.march(id, at(26, 4));
          }
        } else {
          final columns = foes(bot, {'columns'});
          hunt(bot, landed, columns);
          var i = 0;
          for (final id in landed) {
            if (columns.length < 5) bot.march(id, at(37 + i % 4, 20 + i++ % 6));
          }
          bot.strike();
        }
      },
};
