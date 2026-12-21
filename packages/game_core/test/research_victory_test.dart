import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'era_rules_test.dart' show world;

void main() {
  const won = PlayerResearch(completed: {'agi_1', 'agi_2'});
  test('a change to research alone invalidates the outcome and a tie is shared', () {
    final s = world().copyWith(turn: 20);
    expect(s.isGameOver, isFalse);
    final victory = s.copyWith(research: {'player': won});
    expect(victory.isGameOver, isTrue);
    expect(victory.victoryKind, VictoryKind.research);
    expect(victory.winnerId, 'player');
    expect(victory.winnerIds, ['player']);
    final disabled = victory.copyWith(researchVictory: false);
    expect(disabled.isGameOver, isFalse);
    expect(ResearchRules.raceOf(disabled), isEmpty);
    expect(GameState.fromJson(disabled.toJson()).researchVictory, isFalse);
    expect(GameRecorder.checksum(disabled), GameRecorder.checksumOfText(disabled));
    expect(GameRecorder.checksum(disabled), isNot(GameRecorder.checksum(victory)));
    expect(s.toJson().containsKey('researchVictory'), isFalse);
    final tie = s.copyWith(research: {'player': won, 'ai_player': won});
    expect(tie.winnerIds, unorderedEquals(['player', 'ai_player']));
    expect(tie.winnerId, isNull);
  });

  test('public countdown ends without victory when the library falls', () {
    final s = world().copyWith(turn: 20, research: {
      'player': const PlayerResearch(completed: {'agi_1'}, active: {'u': ActiveResearch('agi_2', 1)}),
    });
    final race = ResearchRules.raceOf(s)['player']!;
    expect(race.stage, 1);
    expect(race.running!.turnsLeft, 1);
    final after = ResearchRules.advance(s.copyWith(buildings: s.buildings.where((b) => b.type != BuildingType.library).toList()));
    expect(after.researchOf('player').completed, isEmpty);
    expect(after.isGameOver, isFalse);
  });

  test('AGI cannot be traded or found', () {
    final all = TechTree.standard.technologies.where((t) => t.tradable).map((t) => t.id).toSet();
    final s = world(mine: all, theirs: won.completed);
    for (final id in won.completed) {
      expect(TechTradeRules.problem(s, 'player', 'ai_player', DealTerms(techGet: id))!.rule, TechTradeRule.notTradable);
    }
    expect(EventRules.pickFind(s, 'player', 'site'), isNull);
  });
}
