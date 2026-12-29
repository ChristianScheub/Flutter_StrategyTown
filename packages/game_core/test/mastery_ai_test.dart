import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'player' (human) and 'ai_player' with a library and [universities] universities each.
GameState world({
  Set<String> mine = const {},
  Map<MasteryLine, int> mastery = const {},
  int universities = 2,
  List<Unit> units = const [],
  List<Building> extra = const [],
  bool library = true,
  int resources = 100000000,
}) {
  assert(resources >= 0);
  var map = TileMap(seed: 1);
  for (var x = -8; x <= 8; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(7, 6), ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6), ownerID: 'ai_player'),
          if (library) Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          for (var i = 0; i < universities; i++) Building.create(BuildingType.university, pos(5 - i, 5), ownerID: 'player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: mine, mastery: mastery)},
      );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, resources);
  }
  return s.updatePlayerResources('player', res);
}


void main() {
  CentralAi.install();
  setUp(() => GameRng.seed(1));

  Unit mk(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

  group('what the computer players see', () {
    test('the computer players see mastery in the strength of an army, the neural net does not', () {
      final soldier = mk(UnitType.soldierTroop, 0, 0, 'player');
      final plain = world(units: [soldier]);
      final strong = world(mastery: {MasteryLine.infantry: 10}, units: [soldier]);
      expect(AiView.powerOf(plain, soldier), AiView.strengthOf(soldier));
      expect(AiView.powerOf(strong, soldier), greaterThan(AiView.strengthOf(soldier)));
      final cap = soldier.combatCapability!;
      expect(AiView.powerOf(strong, soldier), closeTo(cap.attackValue * 1.8 * 1.5 + cap.defenseValue + cap.currentHealth / 10, 1e-9));
      expect(AiView(strong, 'player').armyPower, greaterThan(AiView(strong, 'player').armyStrength));
      expect(AiView(plain, 'player').armyPower, AiView(plain, 'player').armyStrength);
      // What the net sees stays the raw number.
      expect(AiView(strong, 'player').armyStrength, AiView(plain, 'player').armyStrength);
      expect(AiView(strong, 'player').strengthOfPlayer('player'), greaterThan(AiView(plain, 'player').strengthOfPlayer('player')));
    });
  });

  group('computer players', () {
    test('they choose the gift at once for the line with most units, buy levels after 30 technologies', () {
      GameRng.seed(3);
      final c = ProviderContainer();
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: StartDistance.near);
      final notifier = c.read(gameStateProvider.notifier);
      final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
      for (final id in ids) {
        notifier.setAiPlayerProfile(id, AiDifficulty.mediumEnhanced.profile);
      }
      final ctl = c.read(gameControllerProvider);
      var bought = 0;
      final waited = <String, int>{};
      for (var i = 0; i < 160; i++) {
        final s = c.read(gameStateProvider);
        if (s.isGameOver) break;
        ctl.endTurn();
        for (final id in ids) {
          final r = c.read(gameStateProvider).researchOf(id);
          bought = bought > r.mastery.length ? bought : r.mastery.length;
          // The era is entered at the end of a round; the gift is used in the
          // computer player's next turn, never kept longer when a line can take it.
          if (r.giftsPending > 0) {
            waited[id] = (waited[id] ?? 0) + 1;
            if (MasteryRules.giftLines(c.read(gameStateProvider), id).isNotEmpty) {
              expect(waited[id], 1, reason: 'turn $i $id');
            }
          } else {
            waited[id] = 0;
          }
          // Never more work than universities, never a university twice.
          final unis = c.read(gameStateProvider).buildings.where((b) => b.ownerID == id && b.type == BuildingType.university).length;
          expect(r.busyCount, lessThanOrEqualTo(unis));
          expect(r.active.keys.toSet().intersection(r.masteryActive.keys.toSet()), isEmpty);
          if (r.mastery.isNotEmpty || r.masteryActive.isNotEmpty) {
            expect(r.completed.length >= MasteryRules.aiMinTechs || EraRules.eraOf(c.read(gameStateProvider), id) >= MasteryRules.aiMinEra || r.giftEra > 1, isTrue);
          }
        }
      }
      final end = c.read(gameStateProvider);
      expect(bought, greaterThan(0), reason: 'a computer player owns some mastery after 160 rounds');
      for (final id in ids) {
        for (final e in end.researchOf(id).mastery.entries) {
          expect(MasteryRules.info(e.key).available, isTrue);
          expect(e.value, lessThanOrEqualTo(MasteryRules.maxLevel));
        }
        for (final t in ResourceType.values) {
          expect(end.getPlayerResources(id).getAmount(t), lessThan(Resource.maxAmount));
        }
      }
      c.dispose();
    });
  });}
