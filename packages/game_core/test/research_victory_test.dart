import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/cyber.dart' as multiplayer;
import 'package:game_core/testing/era_rules.dart' show world;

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

  test('an ally does not share AGI victory and eliminated researchers cannot win', () {
    final s = world(theirs: won.completed).copyWith(turn: 20);
    final three = multiplayer.world(mine: won.completed);
    final allied = three.copyWith(diplomacy: three.diplomacy.withRelation(
        'foe', 'ai_player', const Relation(DiplomaticStatus.alliance, since: 2)));
    expect(allied.victoryKind, VictoryKind.research);
    expect(allied.winnerIds, ['ai_player']);
    final eliminated = s.copyWith(buildings: s.buildings.where((b) => b.ownerID != 'ai_player').toList());
    expect(eliminated.isEliminated('ai_player'), isTrue);
    expect(ResearchRules.victors(eliminated), isEmpty);
    expect(eliminated.winnerIds, ['player']);
  });

  test('100 changes to units and stores reuse the outcome until research changes', () {
    final soldier = UnitFactory.createUnit(UnitType.soldierTroop, const Position(x: 0, y: 0), ownerID: 'player');
    var s = world(units: [soldier]).copyWith(turn: 20);
    final previous = GameState.measure;
    final runs = GameState.gameOverRuns;
    final checks = ResearchRules.victorsRuns;
    addTearDown(() {
      GameState.measure = previous;
      GameState.gameOverRuns = runs;
      ResearchRules.victorsRuns = checks;
    });
    GameState.measure = true;
    expect(s.isGameOver, isFalse);
    final initial = GameState.gameOverRuns;
    for (var i = 0; i < 100; i++) {
      s = s.copyWith(units: [soldier.copyWith(
        position: Position(x: i.isEven ? 1 : 0, y: 0),
        combatCapability: soldier.combatCapability!.copyWith(currentHealth: soldier.currentHealth - i % 10),
      )])
          .updatePlayerResources('player', s.getPlayerResources('player').add(ResourceType.food, 1));
      expect(s.isGameOver, isFalse);
    }
    expect(GameState.gameOverRuns, initial);
    expect(ResearchRules.victorsRuns, checks);
    expect(s.copyWith(research: {'player': won}).isGameOver, isTrue);
    expect(GameState.gameOverRuns, initial + 1);
    expect(ResearchRules.victorsRuns, checks + 1);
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
