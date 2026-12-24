// A mine pays what the tile it stands on makes it pay, and a save keeps that (concept K-31, D-85).
//
// A mine built on iron yields little stone (3, against 8 on stone) and much iron (8, against 3). That depends on where it was built, not on its type
// and level, and the loader used to build every mine as a mine on stone: a Europe game that was saved and loaded gave
// the human 73 stone in the first round instead of 67, and the recording of a Europe game drifted from the first round.
import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'support/games.dart';

const _where = Position(x: 3, y: 4);

Map<String, dynamic> _json(Building b) => jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>;

Mine _saved(Mine b) => GameState.buildingFromJson(_json(b)) as Mine;

GameState _roundTrip(GameState state) =>
    GameState.fromJson(jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>);

void main() {
  group('a building saved and loaded pays what it paid', () {
    test('a mine on iron pays 8 iron and 3 stone, and still does after a save', () {
      final live = Mine.create(_where, isIronMine: true, ownerID: 'p');
      expect(live.stonePerTurn, 3, reason: 'little stone on iron');
      expect(live.ironPerTurn, 8, reason: 'much iron on iron');
      final back = _saved(live);
      expect(back.ironMine, isTrue);
      expect(back.stonePerTurn, live.stonePerTurn);
      expect(back.ironPerTurn, live.ironPerTurn);
    });

    test('a mine on stone pays 8 stone and 3 iron, and its JSON is as it was (no new key)', () {
      final live = Mine.create(_where, ownerID: 'p');
      expect(live.stonePerTurn, 8);
      expect(live.ironPerTurn, 3);
      expect(_json(live).containsKey('ironMine'), isFalse, reason: 'the JSON of a mine on stone does not change');
      final back = _saved(live);
      expect(back.ironMine, isFalse);
      expect(back.stonePerTurn, 8);
      expect(back.ironPerTurn, live.ironPerTurn);
    });

    test('an upgraded mine on iron pays the same at every level (the loader replays the upgrades)', () {
      var live = Mine.create(_where, isIronMine: true, ownerID: 'p');
      for (var level = 1; level <= 7; level++) {
        final back = _saved(live);
        expect(back.level, level);
        expect(back.stonePerTurn, live.stonePerTurn, reason: 'stone at level $level');
        expect(back.ironPerTurn, live.ironPerTurn, reason: 'iron at level $level');
        expect(back.ironMine, isTrue, reason: 'the flag survives the upgrade, copyWith and a save');
        live = live.upgrade();
      }
    });

    test('a save from before the flag (no key) loads as a mine on stone, as it always did', () {
      final old = _json(Mine.create(_where, isIronMine: true, ownerID: 'p'))..remove('ironMine');
      final back = GameState.buildingFromJson(old) as Mine;
      expect(back.ironMine, isFalse);
      expect(back.stonePerTurn, 8);
    });

    test('the flag is part of the mine (equal when it is the same, not when it differs)', () {
      final a = Mine.create(_where, isIronMine: true, ownerID: 'p');
      expect(a.copyWith(level: 1), a, reason: 'copyWith keeps the flag');
      expect(a.copyWith(id: a.id), a);
      expect(Mine.create(_where, ownerID: 'p').copyWith(id: a.id), isNot(a));
    });
  });

  group('a started game saved and loaded pays what it paid', () {
    void expectSameYields(GameState live, GameState loaded) {
      expect(loaded.buildings.length, live.buildings.length);
      var irons = 0;
      for (var i = 0; i < live.buildings.length; i++) {
        final a = live.buildings[i], b = loaded.buildings[i];
        expect(b.id, a.id);
        expect(b.getProduction(), a.getProduction(), reason: '${a.type} at ${a.position.x},${a.position.y}');
        if (a is Mine && a.ironMine) irons++;
      }
      expect(irons, greaterThan(0), reason: 'the game has mines on iron: the test means something');
      final human = live.currentPlayerId;
      expect(loaded.collectResourcesForPlayer(human, ResourcesCollection.empty()).getAmount(ResourceType.stone),
          live.collectResourcesForPlayer(human, ResourcesCollection.empty()).getAmount(ResourceType.stone));
    }

    test('the Europe scenario (its start puts mines on iron)', () {
      final live = startScenario(seed: 5).live;
      expectSameYields(live, _roundTrip(live));
    });

    test('a free game with a mine made on iron and one made on stone', () {
      final game = startFree(setup: const GameSetup(levels: ['easy', 'medium']), seed: 12);
      final human = game.live.currentPlayerId;
      final live = game.live.copyWith(buildings: [
        ...game.live.buildings,
        Mine.create(const Position(x: 6, y: 9), isIronMine: true, ownerID: human),
        Mine.create(const Position(x: 7, y: 9), ownerID: human),
      ]);
      expectSameYields(live, _roundTrip(live));
    });
  });

  group('the checksum of a game does not see how a mine was made (the save does)', () {
    // The same mine twice, once flagged: only the save is told apart.
    Mine mine(bool iron) => Mine(
          id: 'm1',
          position: const Position(x: 6, y: 9),
          stonePerTurn: 3,
          ironPerTurn: 8,
          ironMine: iron,
          ownerID: 'p',
        );

    test('a state with a mine on iron has the checksum it had before the key existed, and the save keeps the key', () {
      final base = startFree(setup: const GameSetup(levels: ['easy']), seed: 12).live;
      final flagged = base.copyWith(buildings: [...base.buildings, mine(true)]);
      final plain = base.copyWith(buildings: [...base.buildings, mine(false)]);
      expect(GameRecorder.checksum(flagged), GameRecorder.checksum(plain), reason: 'the key is not in the checksum');
      expect(GameRecorder.checksum(flagged), GameRecorder.checksumOfText(flagged));
      expect(GameRecorder.checksumOfText(flagged), GameRecorder.checksumOfText(plain));
      expect(jsonEncode(flagged.toJson()), contains('"ironMine":true'), reason: 'the save keeps it');
      expect(jsonEncode(plain.toJson()), isNot(contains('ironMine')));
    });

    test('also in a game with fog of war, where a player remembers the mine it saw', () {
      final base = startFree(setup: const GameSetup(levels: ['easy']), seed: 12).live;
      GameState fog(bool iron) => base.copyWith(fogOfWar: true, fogMemory: {
            'p': FogMemory({'m1': RememberedBuilding(mine(iron), 4)}),
          });
      final flagged = fog(true), plain = fog(false);
      expect(jsonEncode(flagged.toJson()['fogMemory']), contains('"ironMine":true'));
      expect(GameRecorder.checksum(flagged), GameRecorder.checksum(plain));
      expect(GameRecorder.checksum(flagged), GameRecorder.checksumOfText(flagged));
    });
  });
}
