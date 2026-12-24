import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Giving up (docs/concept/capital): the end for the last person, the realm or the computer where others play on.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player', foe = 'ai_player', other = 'ai_2';

Building city(int x, int y, {required String owner}) =>
    Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner);

Unit soldier(int x, int y, {required String owner}) =>
    UnitFactory.createUnit(UnitType.soldierTroop, pos(x, y), ownerID: owner);

/// A person with two cities and two computer players, at war, in round 20.
GameState world() {
  final buildings = [
    city(0, 0, owner: me),
    city(8, 0, owner: me),
    city(20, 0, owner: foe),
    city(28, 0, owner: foe),
    city(-20, 0, owner: other),
  ];
  var map = TileMap(seed: 1);
  for (var x = -30; x <= 30; x++) {
    for (var y = -15; y <= 15; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: TileType.grass, hasBuilding: buildings.any((b) => b.position == p)));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        buildings: buildings,
        units: [soldier(1, 3, owner: me), soldier(19, 3, owner: foe), soldier(-19, 3, owner: other)],
        playerManager: PlayerManager.withDefaultPlayersAndAI().addAIPlayer(name: 'Other', id: other),
        currentPlayerId: me,
        capitals: {me: buildings[0].id, foe: buildings[2].id, other: buildings[4].id},
        turn: 20,
      );
  for (final id in [me, foe, other]) {
    var res = ResourcesCollection.empty();
    for (final t in ResourceType.values) {
      res = res.add(t, 100);
    }
    s = s.updatePlayerResources(id, res);
  }
  return s;
}

/// [world] with `other` played by a second person at the same screen.
GameState hotSeat() {
  final s = world();
  final second = s.playerManager.getPlayer(other)!.copyWith(type: PlayerType.human);
  return s.copyWith(playerManager: s.playerManager.updatePlayer(second));
}

Building at(GameState s, int x, int y) => s.buildings.firstWhere((b) => b.position == pos(x, y));

GameState taken(GameState s) => CombatRules.captureBuilding(s, at(s, 0, 0), foe);

GameState giveUp(GameState s, [String who = me]) {
  final r = executeCommand(s, GiveUp(who));
  expect(r.ok, isTrue, reason: '${r.error}');
  return r.state;
}

int wood(GameState s, String id) => s.getPlayerResources(id).getAmount(ResourceType.wood);

void main() {
  setUp(() => GameRng.seed(1));

  group('the only person gives up', () {
    test('the game is over, a defeat, and nothing on the map changes', () {
      final before = world();
      expect(before.isGameOver, isFalse); // asked first: the answer is kept, and must not stay
      final after = giveUp(before);
      expect(after.isGameOver, isTrue);
      expect(after.isEliminated(me), isTrue);
      expect(after.winnerIds, isEmpty);
      expect(after.buildings, before.buildings);
      expect(after.units, before.units);
      expect(executeCommand(after, GiveUp(me)).error, ActionError.gameOver);
    });

    test('the state before is still a running game: what "undo" goes back to', () {
      final before = world();
      giveUp(before);
      expect(before.isGameOver, isFalse);
      expect(before.isEliminated(me), isFalse);
    });

    test('the one computer player left has won', () {
      final s = world();
      final alone = s.copyWith(
          buildings: s.buildings.where((b) => b.ownerID != other).toList(),
          units: s.units.where((u) => u.ownerID != other).toList());
      expect(giveUp(alone).winnerIds, [foe]);
    });

    test('also while the captured capital counts down', () {
      final after = giveUp(taken(world()));
      expect(after.isGameOver, isTrue);
    });

    test('stays given up after a save and a load', () {
      final loaded = GameState.fromJson(giveUp(world()).toJson());
      expect(loaded.isEliminated(me), isTrue);
      expect(loaded.isGameOver, isTrue);
    });
  });

  group('who cannot', () {
    test('a computer player', () {
      expect(executeCommand(world(), const GiveUp(foe)).error, ActionError.cannotAct);
    });

    test('nobody in the first round', () {
      final s = world().copyWith(turn: 1);
      expect(SurrenderRules.canGiveUp(s, me), isFalse);
      expect(executeCommand(s, const GiveUp(me)).error, ActionError.cannotAct);
    });
  });

  group('one of several people gives up', () {
    test('without a countdown the computer plays the country on, as strong as the others', () {
      final s = hotSeat().copyWith(aiLevels: {foe: 'hard'});
      expect(SurrenderRules.heir(s, me), isNull);
      final after = giveUp(s);
      expect(after.isGameOver, isFalse);
      expect(after.isHumanPlayer(me), isFalse);
      expect(after.isEliminated(me), isFalse);
      expect(after.aiLevels[me], 'hard');
      expect(after.currentPlayerId, other);
      expect(after.buildings, s.buildings);
      expect(after.units, s.units);
    });

    test('with a countdown the one who holds the capital gets the realm at once', () {
      final s = taken(hotSeat());
      expect(SurrenderRules.heir(s, me), foe);
      final after = giveUp(s);
      expect(after.isGameOver, isFalse);
      expect(after.isEliminated(me), isTrue);
      expect(after.capitalClaims, isEmpty);
      expect(after.buildings.where((b) => b.ownerID == me), isEmpty);
      expect(after.units.where((u) => u.ownerID == me), isEmpty);
      expect(at(after, 8, 0).ownerID, foe);
      expect(wood(after, foe), wood(s, foe) + wood(s, me));
      expect(wood(after, me), 0);
      expect(after.currentPlayerId, other);
      final news = after.events.capitalNews.last;
      expect((news.kind, news.loser, news.holder, news.round), (CapitalNewsKind.fell, me, foe, s.turn));
    });

    test('the last person left then ends the game', () {
      final after = giveUp(giveUp(hotSeat()), other);
      expect(after.isGameOver, isTrue);
    });
  });

  test('whether a new capital is still to be had', () {
    final s = taken(world());
    CapitalProspect of(GameState s) => CapitalRules.prospect(s, me, CapitalRules.claimOf(s, me)!);
    expect(CapitalRules.nameableCities(s, me).map((c) => c.id), [at(s, 8, 0).id]);
    expect(of(s), CapitalProspect.outOfReach); // short of 500, no income
    var rich = s.getPlayerResources(me);
    for (final t in CapitalRules.priceResources) {
      rich = rich.add(t, 500); // the capture has looted part of the stores
    }
    expect(of(s.updatePlayerResources(me, rich)), CapitalProspect.payable);
    expect(of(s.copyWith(buildings: s.buildings.where((b) => b.ownerID != me).toList())), CapitalProspect.noCity);
  });

  test('a mission is failed', () {
    final s = world().copyWith(
        scenario: const ScenarioState(id: 'mission', objectives: ObjectiveState(side: me, stage: 'one')));
    final after = giveUp(s);
    expect(after.scenario!.objectives!.verdict, const Verdict(won: false, round: 20));
    expect(after.isGameOver, isTrue);
  });

  test('is a command like any other: written, read, recorded and replayed', () {
    expect(CommandCodec.fromJson(CommandCodec.toJson(const GiveUp(me))), isA<GiveUp>());
    final start = hotSeat();
    final recorder = GameRecorder.start(start);
    addTearDown(recorder.stop);
    final played = TurnService.finishRound(giveUp(start), recordRound: true);
    final replay = GameRecorder.replay(recorder.toText());
    expect(replay.exact, isTrue);
    expect(GameRecorder.checksum(replay.state), GameRecorder.checksum(played));
  });

  test('a recording forgets a give-up that is taken back, and only that', () {
    final start = world();
    final recorder = GameRecorder.start(start);
    addTearDown(recorder.stop);
    expect(recorder.takeBack(const GiveUp(me)), isFalse);
    final before = recorder.lines.length;
    giveUp(start);
    expect(recorder.takeBack(const GiveUp(foe)), isFalse);
    expect(recorder.takeBack(const GiveUp(me)), isTrue);
    expect(recorder.lines.length, before);
  });
}
