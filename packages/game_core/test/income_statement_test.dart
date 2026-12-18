import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Player a with a city, two farms, a lumber camp, a mine and four soldiers;
/// player b with a city.
GameState world({int turn = 10}) {
  final rich = ResourcesCollection.initial();
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      'a': Player.ai(id: 'a', name: 'a', resources: rich),
      'b': Player.ai(id: 'b', name: 'b', resources: rich),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'a'),
      Building.create(BuildingType.farm, pos(1, 0), ownerID: 'a'),
      Building.create(BuildingType.farm, pos(2, 0), ownerID: 'a').upgrade(),
      Building.create(BuildingType.lumberCamp, pos(3, 0), ownerID: 'a'),
      Building.create(BuildingType.mine, pos(4, 0), ownerID: 'a'),
      Building.create(BuildingType.cityCenter, pos(100, 0), ownerID: 'b'),
    ],
    units: [
      for (var n = 0; n < 4; n++) UnitFactory.createUnit(UnitType.soldierTroop, pos(n, 5), ownerID: 'a'),
    ],
  );
}

GameState withTrade(GameState s, DealTerms terms, {int until = 20}) =>
    s.copyWith(diplomacy: s.diplomacy.copyWith(deals: [Deal('a', 'b', terms, 1, until)]));

void main() {
  group('IncomeRules', () {
    test('the lines add up to what the end of the round collects', () {
      final s = world();
      final made = s.collectResourcesForPlayer('a', ResourcesCollection.empty());
      for (final t in ResourceType.values) {
        final st = IncomeRules.of(s, 'a', t);
        final upkeep = t == ResourceType.food ? UpkeepRules.upkeepOf(s, 'a') : 0;
        expect(st.net, made.getAmount(t) - upkeep, reason: t.name);
        expect(st.stock, s.getPlayerResources('a').getAmount(t));
      }
    });

    test('food: farms bring it in, the units eat it', () {
      final s = world();
      final st = IncomeRules.of(s, 'a', ResourceType.food);
      final farms = st.lines.firstWhere((l) => l.source == IncomeSource.farms);
      expect(farms.count, 2);
      expect(farms.amount, greaterThan(0));
      final upkeep = st.lines.firstWhere((l) => l.source == IncomeSource.upkeep);
      expect(upkeep.amount, -UpkeepRules.upkeepOf(s, 'a'));
      expect(upkeep.count, 4);
      expect(st.net, UpkeepRules.netFood(s, 'a'));
    });

    test('wood, stone and iron come from their own buildings only', () {
      final s = world();
      expect(IncomeRules.of(s, 'a', ResourceType.wood).lines.map((l) => l.source), [IncomeSource.lumberCamps]);
      expect(IncomeRules.of(s, 'a', ResourceType.stone).lines.map((l) => l.source), [IncomeSource.mines]);
      expect(IncomeRules.of(s, 'a', ResourceType.iron).lines.map((l) => l.source), [IncomeSource.mines]);
    });

    test('a player without buildings has an empty statement', () {
      final s = world();
      expect(IncomeRules.of(s, 'b', ResourceType.wood).isEmpty, isTrue);
      expect(IncomeRules.of(s, 'b', ResourceType.wood).net, 0);
    });

    test('a trade deal is an income of what comes in and an expense of what goes out, for both sides', () {
      final terms = const DealTerms(rounds: 5).withTrade(ResourceType.iron, 7, ResourceType.wood, 9);
      final s = withTrade(world(), terms);
      final aIron = IncomeRules.of(s, 'a', ResourceType.iron);
      final aWood = IncomeRules.of(s, 'a', ResourceType.wood);
      expect(aIron.lines.firstWhere((l) => l.source == IncomeSource.trade).amount, -7);
      expect(aWood.lines.firstWhere((l) => l.source == IncomeSource.trade).amount, 9);
      expect(aWood.lines.firstWhere((l) => l.source == IncomeSource.trade).partners, ['b']);
      // The other side sees it the other way round.
      expect(IncomeRules.of(s, 'b', ResourceType.iron).net, 7);
      expect(IncomeRules.of(s, 'b', ResourceType.wood).net, -9);
    });

    test('a trade deal that ran out or lies under a war counts for nothing', () {
      final terms = const DealTerms(rounds: 5).withTrade(ResourceType.iron, 7, ResourceType.wood, 9);
      final over = withTrade(world(turn: 30), terms, until: 20);
      expect(IncomeRules.of(over, 'a', ResourceType.wood).lines.any((l) => l.source == IncomeSource.trade), isFalse);
      var war = withTrade(world(), terms);
      war = war.copyWith(
          diplomacy: war.diplomacy.withRelation('a', 'b', Relation(DiplomaticStatus.war, since: 1)));
      expect(IncomeRules.of(war, 'a', ResourceType.wood).lines.any((l) => l.source == IncomeSource.trade), isFalse);
    });

    test('rounds left: only when the stock shrinks', () {
      final s = world();
      final trade = withTrade(s, const DealTerms(rounds: 5).withTrade(ResourceType.iron, 400, ResourceType.wood, 1));
      final st = IncomeRules.of(trade, 'a', ResourceType.iron);
      expect(st.net, lessThan(0));
      expect(st.roundsLeft, st.stock ~/ -st.net);
      expect(IncomeRules.of(s, 'a', ResourceType.wood).roundsLeft, isNull);
    });

    test('netPerRound leaves out what does not change', () {
      final s = world();
      final n = IncomeRules.netPerRound(s, 'b');
      expect(n.isEmpty, isTrue);
      expect(IncomeRules.netPerRound(s, 'a')[ResourceType.wood], greaterThan(0));
    });
  });
}
