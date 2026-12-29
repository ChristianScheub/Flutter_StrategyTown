// Europe 2020 is today: every country starts in the modern age, and the first round is a quiet one.
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

void main() {
  CentralAi.install();
  setUp(() => CentralPlayers.verbose = false);

  test('every country starts in the modern age and keeps it, with something left to research and food to live on', () {
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final outcome = c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: 'DEU');
    expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}' : '');

    void modern(GameState s) {
      final me = s.playerManager.humanPlayers.single.id;
      for (final id in s.playerManager.playerIds) {
        expect(EraRules.eraOf(s, id), 5, reason: id);
        final libraries = s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library).length;
        expect(libraries, inInclusiveRange(1, 3), reason: 'the research of $id lives in a library');
        expect(s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.university), isNotEmpty, reason: '$id can research');
        expect(s.getPlayerResources(id).getAmount(ResourceType.food), greaterThan(0), reason: id);
      }
      expect(s.researchOf(me).completed, containsAll(EraPresets.techsFor(5)));
      // There is something to choose.
      expect(ResearchRules.available(s, me), isNotEmpty);
    }

    final start = c.read(gameStateProvider);
    modern(start);
    // Three levels above the usual, as far as a building goes.
    int levelOf(BuildingType type) => start.buildings.where((b) => b.type == type).map((b) => b.level).reduce((a, b) => a < b ? a : b);
    expect(levelOf(BuildingType.farm), 4);
    expect(levelOf(BuildingType.mine), 4);
    expect(levelOf(BuildingType.wall), 4);
    expect(levelOf(BuildingType.harbour), 4);
    expect(levelOf(BuildingType.housing), 3);
    expect(levelOf(BuildingType.library), 1);
    for (final capital in start.capitals.values) {
      expect(start.buildings.firstWhere((b) => b.id == capital).level, 8, reason: capital);
    }
    // Nothing is announced as new: the era it stands in was given already.
    final me = start.playerManager.humanPlayers.single.id;
    expect(start.researchOf(me).giftEra, 5);
    c.read(gameControllerProvider).endTurn();
    modern(c.read(gameStateProvider));
    expect(c.read(gameStateProvider).researchOf(me).completed, start.researchOf(me).completed);
  });
}
