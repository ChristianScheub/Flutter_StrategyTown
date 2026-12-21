import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The command `Hack` and the data centre (arsenal concept 6.2.5, stage 4): the codec, every precondition and its error, the price, the
/// one stored value, the per-target cooldown, the attribution of a hack, the data centre and the three technologies of the real tree, the
/// measured criterion (70 % and 85 % of the research ticks of a ten-round window) and a replay that holds a hack.

Position pos(int x, int y) => Position(x: x, y: y);

const hackerKnows = {'computers', 'networks', 'cyber_warfare'};

/// Players a (the hacker, with a library, a data centre and `cyber_warfare`), b (the target: a library, [universities] universities that
/// research, `networks`), c and d (far away, with `networks`), all at war (a hack does not need one), in round [turn]. Every player holds
/// [stock] of each resource.
GameState world({
  bool deep = true,
  Set<String> aKnows = hackerKnows,
  Set<String> bKnows = const {'networks'},
  bool dataCentre = true,
  int universities = 2,
  int turn = 30,
  int stock = 100000,
}) {
  const ids = ['a', 'b', 'c', 'd'];
  final unis = [for (var i = 0; i < universities; i++) Building.create(BuildingType.university, pos(101 + i, 100), ownerID: 'b')];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        diplomacyDeep: deep,
        playerManager: PlayerManager(players: {
          for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
        }),
        currentPlayerId: 'a',
        turn: turn,
        buildings: [
          for (var i = 0; i < ids.length; i++) Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
          // A library each: without one a player forgets what it knows (`ResearchRules.advance`).
          for (var i = 0; i < ids.length; i++) Building.create(BuildingType.library, pos(i * 100, 101), ownerID: ids[i]),
          ...unis,
          if (dataCentre) Building.create(BuildingType.dataCentre, pos(1, 100), ownerID: 'a'),
        ],
        research: {
          'a': PlayerResearch(completed: aKnows),
          'b': PlayerResearch(completed: bKnows, active: {for (final u in unis) u.id: ActiveResearch('artificial_intelligence', 100)}),
          'c': const PlayerResearch(completed: {'networks'}),
          'd': const PlayerResearch(completed: {'networks'}),
        },
      );
  for (final id in ids) {
    var res = ResourcesCollection.empty();
    for (final t in ResourceType.values) {
      res = res.add(t, stock);
    }
    s = s.updatePlayerResources(id, res);
  }
  return s;
}

ActionResult hack(GameState s, [String target = 'b', String by = 'a']) => executeCommand(s, Hack(by, target));

GameState hacked(GameState s, [String target = 'b']) {
  final r = hack(s, target);
  expect(r.error, isNull);
  return r.state;
}

GameState withAlliance(GameState s, String x, String y) =>
    s.copyWith(diplomacy: s.diplomacy.withRelation(x, y, const Relation(DiplomaticStatus.alliance, since: 0)));

/// The ticks of every university of 'b' over [rounds] rounds of the whole game (`nextTurn`), in the order of the buildings.
List<int> ticksOver(GameState start, int rounds) {
  var s = start;
  final before = [for (final e in s.researchOf('b').active.entries) e.value.turnsLeft];
  for (var i = 0; i < rounds; i++) {
    s = s.nextTurn();
  }
  final after = [for (final e in s.researchOf('b').active.entries) e.value.turnsLeft];
  return [for (var i = 0; i < before.length; i++) before[i] - after[i]];
}

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;

  group('the command', () {
    test('goes through the codec as a type, a player and a target, and nothing else', () {
      expect(CommandCodec.toJson(const Hack('a', 'b')), {'type': 'hack', 'playerId': 'a', 'target': 'b'});
      final back = CommandCodec.fromJson(jsonDecode(jsonEncode(CommandCodec.toJson(const Hack('a', 'b')))) as Map<String, dynamic>);
      expect(back, isA<Hack>());
      expect((back as Hack).playerId, 'a');
      expect(back.target, 'b');
      expect(back.type, 'hack');
      expect(() => CommandCodec.fromJson({'type': 'hack', 'playerId': 'a'}), throwsA(isA<CommandParseException>()));
      expect(() => CommandCodec.fromJson({'type': 'hack', 'playerId': 'a', 'target': ''}), throwsA(isA<CommandParseException>()));
    });

    test('is written to the event log with its target', () {
      GameEventLog.enabled = true;
      GameEventLog.echo = false;
      addTearDown(() {
        GameEventLog.enabled = false;
        GameEventLog.echo = true;
        GameEventLog.entries.clear();
      });
      GameEventLog.entries.clear();
      hacked(world());
      expect(GameEventLog.entries.where((e) => e.contains('a hack -> b')), hasLength(1));
    });

    test('draws no id and no random number', () {
      final s = world();
      final before = GameRng.idCalls;
      hacked(s);
      expect(GameRng.idCalls, before);
    });
  });

  group('the preconditions, in the order of 6.2.5 rule 1', () {
    test('a data centre and a technology that enables the hack: without either, hackUnavailable', () {
      expect(hack(world()).error, isNull);
      expect(hack(world(dataCentre: false)).error, ActionError.hackUnavailable);
      expect(hack(world(aKnows: {'computers', 'networks'})).error, ActionError.hackUnavailable);
      expect(hack(world(aKnows: const {})).error, ActionError.hackUnavailable);
      // The data centre of another player does not count.
      final other = world(dataCentre: false);
      final stolen = other.copyWith(buildings: [...other.buildings, Building.create(BuildingType.dataCentre, pos(201, 100), ownerID: 'c')]);
      expect(hack(stolen).error, ActionError.hackUnavailable);
    });

    test('not the actor itself, not an ally, not an eliminated player, not a player that is not in the game', () {
      expect(hack(world(), 'a').error, ActionError.hackTargetInvalid);
      expect(hack(withAlliance(world(), 'a', 'b')).error, ActionError.hackTargetInvalid);
      expect(hack(withAlliance(world(), 'a', 'b'), 'c').error, isNull, reason: 'a player that is not the ally can be hacked');
      expect(hack(world(), 'nobody').error, ActionError.hackTargetInvalid);
      // An eliminated player has no city and no unit left.
      final dead = world();
      final out = dead.copyWith(buildings: [for (final b in dead.buildings) if (b.ownerID != 'c') b]);
      expect(out.isEliminated('c'), isTrue);
      expect(hack(out, 'c').error, ActionError.hackTargetInvalid);
    });

    test('the target must have networks: a player that stayed offline cannot be hacked', () {
      expect(hack(world(bKnows: const {})).error, ActionError.notOnline);
      expect(hack(world(bKnows: {'computers'})).error, ActionError.notOnline);
      expect(hack(world(bKnows: {'networks'})).error, isNull);
    });

    test('the target was not hacked within the last 8 rounds: the cooldown is per target', () {
      var s = hacked(world(turn: 30));
      for (var t = 30; t < 38; t++) {
        expect(hack(s.copyWith(turn: t)).error, ActionError.hackCooldown, reason: 'round $t');
        expect(CyberRules.cooldownLeft(s.copyWith(turn: t), 'b'), 38 - t, reason: 'round $t');
      }
      expect(hack(s.copyWith(turn: 38)).error, isNull);
      expect(CyberRules.cooldownLeft(s.copyWith(turn: 38), 'b'), 0);
      // Another target is free at once, and so is the same one after the cooldown of its own.
      s = hacked(s, 'c');
      expect(hack(s, 'd').error, isNull);
      expect(hack(s, 'b').error, ActionError.hackCooldown);
      expect(CyberRules.cooldownLeft(s, 'd'), 0, reason: 'never hacked');
    });

    test('the actor can pay the price: notEnoughResources below it, in any one resource', () {
      final price = CyberRules.priceOf();
      expect(price.keys.toSet(), {ResourceType.wood, ResourceType.stone, ResourceType.iron});
      for (final r in price.keys) {
        final s = world();
        var res = ResourcesCollection.empty();
        for (final e in price.entries) {
          res = res.add(e.key, e.key == r ? e.value - 1 : e.value);
        }
        final poor = s.updatePlayerResources('a', res);
        expect(hack(poor).error, ActionError.notEnoughResources, reason: 'one ${r.name} short');
        expect(hack(poor.updatePlayerResources('a', res.add(r, 1))).error, isNull, reason: 'exactly the price of ${r.name}');
      }
    });

    test('a refused hack changes nothing', () {
      final s = world(bKnows: const {});
      final r = hack(s);
      expect(r.ok, isFalse);
      expect(identical(r.state, s), isTrue);
    });
  });

  group('the price is a share of cyber_warfare', () {
    test('5 % of the scaled cost of every resource of the technology, and the command charges exactly it', () {
      final cost = tree.byId('cyber_warfare')!.cost;
      expect(CyberRules.priceShare, 5);
      final price = CyberRules.priceOf();
      expect(price.keys, cost.keys);
      for (final e in cost.entries) {
        expect(price[e.key], e.value * 5 ~/ 100, reason: e.key.name);
        expect(price[e.key]! * 20, closeTo(e.value, 19), reason: 'a twentieth of one era VI technology: ${e.key.name}');
        expect(price[e.key], greaterThan(0));
      }
      final s = world();
      final after = hacked(s);
      for (final t in ResourceType.values) {
        expect(s.getPlayerResources('a').getAmount(t) - after.getPlayerResources('a').getAmount(t), price[t] ?? 0, reason: t.name);
      }
      // The target pays nothing and gains nothing.
      for (final t in ResourceType.values) {
        expect(after.getPlayerResources('b').getAmount(t), s.getPlayerResources('b').getAmount(t), reason: t.name);
      }
    });

    test('the price follows the cost factor of the era: a tree whose cyber_warfare costs ten times as much asks ten times as much', () {
      const cheap = TechTree([Technology(id: 'cw', name: 'cw', description: '', turns: 4, era: 6, cost: {ResourceType.wood: 100, ResourceType.iron: 200}, enablesHack: true)]);
      const dear = TechTree([Technology(id: 'cw', name: 'cw', description: '', turns: 4, era: 6, cost: {ResourceType.wood: 1000, ResourceType.iron: 2000}, enablesHack: true)]);
      expect(CyberRules.priceOf(tree: dear)[ResourceType.wood], 10 * CyberRules.priceOf(tree: cheap)[ResourceType.wood]!);
      expect(CyberRules.priceOf(tree: const TechTree([])), isEmpty);
    });
  });

  group('the effect: one stored value', () {
    test('hackedUntil of the target is ten rounds from now, and nothing else of any record changes', () {
      final s = world(turn: 30);
      final after = hacked(s);
      expect(after.researchOf('b').hackedUntil, 40);
      expect(after.researchOf('b').hackedBy, 'a', reason: 'the author is written next to it (D-70)');
      expect(after.researchOf('b').copyWith(hackedUntil: 0, hackedBy: ''), s.researchOf('b'),
          reason: 'only hackedUntil and its author are written on the target');
      for (final id in ['a', 'c', 'd']) {
        expect(after.researchOf(id), s.researchOf(id), reason: id);
      }
      expect(after.buildings, s.buildings);
      expect(after.units, s.units);
      expect(CyberRules.dragOf(after, 'b'), 300);
      expect(CyberRules.dragOf(after, 'c'), 0);
      expect(CyberRules.dragOf(after, 'a'), 0, reason: 'the hacker is not slowed');
      expect(CyberRules.hackDuration, 10);
    });

    test('hacks do not stack: a second one after the cooldown refreshes hackedUntil and the drag stays 300', () {
      var s = hacked(world(turn: 30));
      s = hacked(s.copyWith(turn: 38)); // the first still runs for two rounds
      expect(s.researchOf('b').hackedUntil, 48);
      expect(CyberRules.dragOf(s, 'b'), 300);
      // Two hackers do not stack either: another player with a data centre refreshes the same value.
      var two = world(turn: 30);
      two = two.copyWith(
        buildings: [...two.buildings, Building.create(BuildingType.dataCentre, pos(201, 101), ownerID: 'c')],
        research: {...two.research, 'c': const PlayerResearch(completed: {...hackerKnows})},
      );
      two = hacked(two);
      final again = executeCommand(two.copyWith(turn: 31), const Hack('c', 'b'));
      expect(again.error, ActionError.hackCooldown, reason: 'the cooldown is per target, whoever hacked');
      final later = hacked(two.copyWith(turn: 39), 'b');
      expect(later.researchOf('b').hackedUntil, 49);
    });

    test('the drag is 300 with neither technology, 150 with cryptography and 75 with cryptography and firewalls', () {
      final drags = {
        for (final known in [<String>{'networks'}, {'networks', 'cryptography'}, {'networks', 'cryptography', 'firewalls'}, {'networks', 'firewalls'}])
          known.length: CyberRules.dragOf(hacked(world(bKnows: known)), 'b'),
      };
      expect(drags[1], 300);
      expect(CyberRules.dragOf(hacked(world(bKnows: {'networks', 'cryptography'})), 'b'), 150, reason: 'cryptography halves the drag');
      expect(CyberRules.dragOf(hacked(world(bKnows: {'networks', 'cryptography', 'firewalls'})), 'b'), 75);
      expect(CyberRules.dragOf(hacked(world(bKnows: {'networks', 'firewalls'})), 'b'), 225, reason: 'firewalls alone, from the sum of the resistances');
    });

    test('a data centre that is destroyed stops new hacks, and the hack that runs is not recalled', () {
      final s = hacked(world(turn: 30));
      final ruined = s.copyWith(
        turn: 40,
        buildings: [for (final b in s.buildings) if (b.type != BuildingType.dataCentre) b],
      );
      expect(hack(ruined).error, ActionError.hackUnavailable);
      final mid = s.copyWith(
        turn: 33,
        buildings: [for (final b in s.buildings) if (b.type != BuildingType.dataCentre) b],
      );
      expect(CyberRules.dragOf(mid, 'b'), 300, reason: 'the running hack stays');
      expect(mid.researchOf('b').hackedUntil, 40);
    });

    test('a hack on a player without research running takes nothing and costs the price all the same', () {
      final s = world(universities: 0);
      final after = hacked(s);
      expect(after.researchOf('b').hackedUntil, 40);
      expect(after.researchOf('b').active, isEmpty);
    });
  });

  group('who is told: the attribution', () {
    List<Incident> cyberIncidents(GameState s) => [for (final i in s.diplomacy.incidents) if (i.kind == IncidentKind.cyberAttack) i];

    test('with deep diplomacy a victim with cryptography sees the culprit and one incident of weight -10 for 30 rounds is recorded', () {
      final s = hacked(world(bKnows: {'networks', 'cryptography'}, turn: 30));
      final incidents = cyberIncidents(s);
      expect(incidents, hasLength(1));
      expect((incidents.single.actor, incidents.single.victim, incidents.single.turn), ('a', 'b', 30));
      expect(IncidentKind.cyberAttack.weight, -10);
      expect(IncidentKind.cyberAttack.rounds, 30);
      expect(incidents.single.influence(30), -10);
      expect(incidents.single.influence(60), 0, reason: 'faded out after 30 rounds');
      expect(CyberRules.culpritSeenBy(s, 'b'), 'a');
    });

    test('without cryptography there is no incident, the victim sees nobody, and the hacker pays nothing diplomatically', () {
      final s = hacked(world(bKnows: {'networks'}));
      expect(cyberIncidents(s), isEmpty);
      expect(s.diplomacy.incidents, world().diplomacy.incidents);
      expect(CyberRules.culpritSeenBy(s, 'b'), isNull, reason: 'the author is stored, but a victim without cryptography is not told');
      expect(s.researchOf('b').hackedBy, 'a');
    });

    test('in a default game (no deep diplomacy) cryptography still names the culprit; only the incident needs deep diplomacy (D-70)', () {
      final s = hacked(world(deep: false, bKnows: {'networks', 'cryptography'}));
      expect(cyberIncidents(s), isEmpty, reason: 'no incident without deep diplomacy');
      expect(s.diplomacyDeep, isFalse);
      expect(CyberRules.culpritSeenBy(s, 'b'), 'a');
      expect(CyberRules.culpritSeenBy(hacked(world(deep: false, bKnows: {'networks'})), 'b'), isNull);
    });

    test('nobody else is told: not the hacker, not a third player, not a victim that was never hacked', () {
      final s = hacked(world(bKnows: {'networks', 'cryptography'}));
      for (final id in ['a', 'c', 'd']) {
        expect(CyberRules.culpritSeenBy(s, id), isNull, reason: id);
      }
      // A third player with cryptography is not the victim: it sees nothing either.
      final third = s.copyWith(research: {...s.research, 'c': s.researchOf('c').copyWith(completed: {'networks', 'cryptography'})});
      expect(CyberRules.culpritSeenBy(third, 'c'), isNull);
    });

    test('the culprit is told while the hack runs, and to a victim that learns cryptography during it', () {
      final s = hacked(world(bKnows: {'networks'}, turn: 30));
      expect(CyberRules.culpritSeenBy(s, 'b'), isNull);
      final learned = s.copyWith(research: {...s.research, 'b': s.researchOf('b').copyWith(completed: {'networks', 'cryptography'})});
      expect(CyberRules.culpritSeenBy(learned.copyWith(turn: 39), 'b'), 'a');
      expect(CyberRules.culpritSeenBy(learned.copyWith(turn: 40), 'b'), isNull, reason: 'the hack is over in round 40');
      expect(CyberRules.hackRound(learned.researchOf('b')), 30);
    });

    test('a hack that refreshes a running one replaces the author', () {
      var s = world(bKnows: {'networks', 'cryptography'}, turn: 30);
      // 'c' can hack too: a data centre, cyber_warfare and the technologies.
      s = s.copyWith(
        buildings: [...s.buildings, Building.create(BuildingType.dataCentre, pos(201, 100), ownerID: 'c')],
        research: {...s.research, 'c': const PlayerResearch(completed: {'networks', 'computers', 'cyber_warfare'})},
      );
      s = hacked(s);
      expect(CyberRules.culpritSeenBy(s, 'b'), 'a');
      final again = executeCommand(s.copyWith(turn: 38), const Hack('c', 'b'));
      expect(again.error, isNull, reason: 'the cooldown of eight rounds is over, the first hack still runs for two');
      expect(again.state.researchOf('b').hackedUntil, 48);
      expect(CyberRules.culpritSeenBy(again.state, 'b'), 'c');
      expect(CyberRules.dragOf(again.state, 'b'), 150, reason: 'they do not stack');
    });

    test('an incident for another player is not recorded: the other targets stay clean', () {
      final s = hacked(world(bKnows: {'networks', 'cryptography'}));
      expect(cyberIncidents(hacked(s, 'c')), hasLength(1), reason: 'c has networks only: no new one');
    });
  });

  group('the rivals a player knows (fog of war)', () {
    test('without fog every rival that is still in the game', () {
      final s = world();
      expect(CyberRules.knownRivals(s, 'a'), {'b', 'c', 'd'});
      expect(CyberRules.knownRivals(s.copyWith(playersIn: {'a', 'b', 'c'}), 'a'), {'b', 'c'}, reason: 'd is out of the game');
    });

    test('with fog only the rivals in sight (EraRules.visibleRivals), and the one that hacked it while it can name it', () {
      var s = world(bKnows: {'networks', 'cryptography'}).copyWith(fogOfWar: true);
      expect(CyberRules.knownRivals(s, 'a'), isEmpty, reason: 'the cities are a hundred tiles apart');
      // A farm of b within the sight of the data centre of a: b is seen, c and d still are not.
      final seen = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.farm, pos(5, 100), ownerID: 'b')]);
      expect(CyberRules.knownRivals(seen, 'a'), {'b'});
      // The victim that cannot see the culprit is told its name: it may answer it. Without cryptography it knows nobody.
      final hit = hacked(s);
      expect(CyberRules.knownRivals(hit, 'b'), {'a'});
      expect(CyberRules.knownRivals(hacked(world(bKnows: {'networks'}).copyWith(fogOfWar: true)), 'b'), isEmpty);
      // The hack is over: the name is no longer told.
      expect(CyberRules.knownRivals(hit.copyWith(turn: 40), 'b'), isEmpty);
    });
  });

  group('the data centre', () {
    GameState land({Set<String> done = const {'computers'}}) {
      // The map of an empty game with a field of grass drawn over it (no direct call of the TileMap constructor).
      var map = GameState.empty().map;
      for (var x = -20; x <= 20; x++) {
        for (var y = -20; y <= 20; y++) {
          map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
        }
      }
      var s = GameState.empty().withEveryoneAtWar().copyWith(
            map: map,
            buildings: [Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'player')],
            playerManager: PlayerManager.withDefaultPlayersAndAI(),
            currentPlayerId: 'player',
            research: {'player': PlayerResearch(completed: done)},
          );
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 5000);
      }
      return s.updatePlayerResources('player', res);
    }

    test('it needs computers, stands on a tile of an own city, and costs what the table says', () {
      expect(buildingRequiresTech[BuildingType.dataCentre], 'computers');
      expect(ResearchRules.canBuild(land(), 'player', BuildingType.dataCentre), isTrue);
      expect(ResearchRules.canBuild(land(done: const {}), 'player', BuildingType.dataCentre), isFalse);
      final built = BuildRules.buildAt(land(), 'player', BuildingType.dataCentre, pos(1, 0));
      expect(built.error, isNull);
      final b = built.state.buildings.firstWhere((b) => b.type == BuildingType.dataCentre);
      expect(b.ownerID, 'player');
      final cost = ResearchRules.buildCost(land(), 'player', BuildingType.dataCentre);
      expect(cost, baseBuildingCosts[BuildingType.dataCentre]);
      expect(cost.values.every((v) => v > 0), isTrue);
      // Outside the city tiles it is refused: it is a building of the city.
      expect(BuildRules.zoneError(land(), 'player', BuildingType.dataCentre, pos(15, 0)), isNotNull);
      expect(BuildRules.buildAtError(land(), 'player', BuildingType.dataCentre, pos(1, 0)), isNull);
    });

    test('it is a city building without a level: one is enough, it cannot be upgraded and it is no landmark', () {
      final b = Building.create(BuildingType.dataCentre, pos(1, 0), ownerID: 'player');
      expect(b, isA<CityBuilding>());
      expect(b.maxLevel, 1);
      expect(b.atMaxLevel, isTrue);
      expect(landmarkTypes, isNot(contains(BuildingType.dataCentre)));
      expect(BuildingSpecs.of(BuildingType.dataCentre).name, 'Data Centre');
      expect(TerritorySource.claimOf(b), (SourceTier.site, 0), reason: 'it claims its own tile and nothing around it');
      expect(UnitFactory.createUnit(UnitType.architect, pos(0, 0), ownerID: 'player').buildingCapability!.buildableTypes, contains(BuildingType.dataCentre));
    });

    test('it is saved and loaded by name, and rebuilt as the same building', () {
      final s = world();
      final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      final back = GameState.fromJson(json);
      final dc = back.buildings.where((b) => b.type == BuildingType.dataCentre).toList();
      expect(dc, hasLength(1));
      expect(dc.single.ownerID, 'a');
      expect(dc.single, isA<CityBuilding>());
      expect(back.createBuilding(BuildingType.dataCentre, pos(5, 5), ownerID: 'a').type, BuildingType.dataCentre);
      expect(BuildingType.values.map((t) => t.name), contains('dataCentre'));
    });
  });

  group('the three technologies of the real tree', () {
    Technology t(String id) => tree.byId(id)!;

    test('cryptography, cyber_warfare and firewalls: era VI, science, with the requirements and the effects of 6.3', () {
      for (final id in ['cryptography', 'cyber_warfare', 'firewalls']) {
        expect(t(id).era, 6, reason: id);
        expect(t(id).branch, TechBranch.science, reason: id);
        expect(t(id).implemented, isTrue, reason: id);
        expect(t(id).turns, inInclusiveRange(14, 18), reason: id);
        expect(t(id).baseTurns, inInclusiveRange(11, 14), reason: id);
        expect(t(id).cost.keys.toSet(), {ResourceType.wood, ResourceType.stone, ResourceType.iron}, reason: id);
      }
      expect(t('cryptography').requires, ['networks']);
      expect(t('cyber_warfare').requires, ['networks']);
      expect(t('firewalls').requires, ['cryptography']);
      expect((t('cryptography').hackResistance, t('firewalls').hackResistance, t('cyber_warfare').hackResistance), (500, 250, 0));
      expect(tree.technologies.where((x) => x.enablesHack).map((x) => x.id), ['cyber_warfare'], reason: 'one technology enables the hack');
      expect(tree.technologies.where((x) => x.hackResistance > 0).map((x) => x.id).toSet(), {'cryptography', 'firewalls'});
      expect(tree.technologies.every((x) => x.hackResistance >= 0 && x.hackResistance <= 1000), isTrue);
    });

    test('they stand at the end of the tree after the ten of stage 3, and the data centre opens with computers of that stage', () {
      final ids = [for (final x in tree.technologies) x.id];
      expect(ids.indexOf('cryptography'), greaterThan(ids.indexOf('robotics')));
      expect(ids.toSet().length, ids.length);
      expect(t('computers').era, 6);
      expect(tree.technologies.skip(ids.indexOf('computers')).every((x) => x.era == 6), isTrue);
    });
  });

  group('the measured criterion: research ticks over the ten rounds of a hack', () {
    GameState saved(GameState s) => GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);

    test('70 % of the unhacked sum, within one tick per university: drag 300, played twice from one saved state', () {
      for (final turn in [3, 10, 30, 77, 101]) {
        final start = saved(world(turn: turn, universities: 3));
        final free = ticksOver(start, 10);
        final slowed = ticksOver(hacked(start), 10);
        expect(free, [10, 10, 10], reason: 'unhacked, round $turn');
        expect(slowed, [7, 7, 7], reason: 'hacked, round $turn: three of ten skipped');
        for (var i = 0; i < slowed.length; i++) {
          expect((slowed[i] - 0.7 * free[i]).abs(), lessThanOrEqualTo(1), reason: 'within one tick, round $turn');
        }
        expect(slowed.fold(0, (a, b) => a + b), 21);
      }
    });

    test('85 % within one tick with cryptography (drag 150)', () {
      for (final turn in [3, 10, 30, 77, 101]) {
        final start = saved(world(turn: turn, universities: 3, bKnows: {'networks', 'cryptography'}));
        final free = ticksOver(start, 10);
        final slowed = ticksOver(hacked(start), 10);
        expect(free, [10, 10, 10], reason: 'round $turn');
        for (var i = 0; i < slowed.length; i++) {
          expect((slowed[i] - 0.85 * free[i]).abs(), lessThanOrEqualTo(1), reason: 'within one tick, round $turn: ${slowed[i]}');
        }
      }
    });

    test('the same two runs give the same numbers again, and the window ends: the research of round 11 on runs at full speed', () {
      final start = saved(world(turn: 30, universities: 2));
      final run = hacked(start);
      expect(ticksOver(run, 10), ticksOver(run, 10));
      final after = run.copyWith(turn: 40);
      expect(ticksOver(after, 10), [10, 10], reason: 'hackedUntil is 40: the window is over');
      expect(CyberRules.dragOf(after, 'b'), 0);
    });

    test('a player that is not hacked researches at the same speed as before: no tick is lost in 100 rounds', () {
      final start = saved(world(turn: 30, universities: 2));
      expect(ticksOver(start, 90), [90, 90]);
    });
  });

  group('a replay that holds a hack', () {
    test('reproduces its checksums, round by round, and its final state', () {
      GameRng.seed(7);
      var s = world(turn: 5, universities: 2);
      final rec = GameRecorder.start(s);
      try {
        var live = s;
        for (var round = 0; round < 14; round++) {
          if (round == 2) live = executeCommand(live, const Hack('a', 'b')).state;
          if (round == 5) expect(executeCommand(live, const Hack('a', 'b')).error, ActionError.hackCooldown);
          if (round == 11) live = executeCommand(live, const Hack('a', 'b')).state;
          if (round == 11) live = executeCommand(live, const Hack('a', 'c')).state;
          live = TurnService.finishRound(live, recordRound: true);
        }
        s = live;
      } finally {
        rec.stop();
      }
      final text = rec.toText();
      expect('"type":"hack"'.allMatches(text).length, 3, reason: 'the three accepted hacks are in the recording, the refused one is not');
      final r = GameRecorder.replay(text);
      expect(r.rejected, 0, reason: 'every recorded hack is accepted again');
      expect(r.mismatches, 0);
      expect(r.checked, r.rounds);
      expect(r.exact, isTrue);
      expect(GameRecorder.checksum(r.state), GameRecorder.checksum(s));
      expect(r.state.researchOf('b').hackedUntil, s.researchOf('b').hackedUntil);
      expect(s.researchOf('b').hackedUntil, greaterThan(0));
    });
  });
}
