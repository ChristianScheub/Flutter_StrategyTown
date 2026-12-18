import '../models/buildings/building.dart';
import '../models/buildings/farm.dart';
import '../models/buildings/lumber_camp.dart';
import '../models/buildings/mine.dart';
import '../models/game/deal.dart';
import '../models/game/game_state.dart';
import '../models/research/technology.dart';
import '../models/resource/resource.dart';
import '../models/game/diplomacy.dart';
import 'city_area.dart';
import 'event_rules.dart';
import 'research_rules.dart';
import 'upkeep_rules.dart';

/// Where a line of an [IncomeStatement] comes from.
enum IncomeSource {
  /// Farms (food), lumber camps (wood), mines (stone and iron).
  farms,
  lumberCamps,
  mines,

  /// Drought, rich harvest, flood and mud (events): what the weather adds to
  /// or takes from the farms' yield.
  weather,

  /// Trade deals with other players (they move goods every round).
  trade,

  /// What the units eat (food).
  upkeep,
}

/// One line of an [IncomeStatement]: what [source] changes the stock by each
/// round (negative for an expense). [count] is how many buildings, units or
/// deals it comes from; [partners] are the players of the trade deals.
class IncomeLine {
  final IncomeSource source;
  final int amount;
  final int count;
  final List<String> partners;

  const IncomeLine(this.source, this.amount, this.count, [this.partners = const []]);

  bool get isIncome => amount > 0;
}

/// What the stock of one resource of a player changes by in a round, split by
/// where it comes from: the same numbers the end of the round uses
/// ([GameState.collectResourcesForPlayer], [UpkeepRules] and the running
/// trade deals), counted ahead. Only recurring items are in it: one-off
/// spending (building, training, repairs) is not.
class IncomeStatement {
  final ResourceType resource;
  final List<IncomeLine> lines;
  final int stock;

  const IncomeStatement(this.resource, this.lines, this.stock);

  List<IncomeLine> get income => [for (final l in lines) if (l.amount > 0) l];
  List<IncomeLine> get expenses => [for (final l in lines) if (l.amount < 0) l];

  int get totalIncome => income.fold(0, (a, l) => a + l.amount);
  int get totalExpenses => expenses.fold(0, (a, l) => a + l.amount);

  /// What the stock changes by per round.
  int get net => totalIncome + totalExpenses;

  /// How many rounds the stock lasts at this rate, or null when it does not
  /// shrink.
  int? get roundsLeft => net >= 0 ? null : stock ~/ -net;

  bool get isEmpty => lines.isEmpty;
}

/// Builds the [IncomeStatement]s (a read-only view on the rules; it changes
/// no state).
class IncomeRules {
  IncomeRules._();

  /// The statement of [type] for [playerId].
  static IncomeStatement of(GameState state, String playerId, ResourceType type) {
    final food = ResearchRules.yieldMultiplier(state, playerId, YieldKind.food);
    final wood = ResearchRules.yieldMultiplier(state, playerId, YieldKind.wood);
    final minerals = ResearchRules.yieldMultiplier(state, playerId, YieldKind.minerals);
    final area = CityArea.of(state);

    var farms = 0, farmCount = 0, weather = 0;
    var camps = 0, campCount = 0;
    var mines = 0, mineCount = 0;
    for (final b in state.buildings) {
      if (b.ownerID != playerId) continue;
      final c = (b is Farm || b is Mine || b is LumberCamp) ? area.countrysideBonus(playerId, b.position) : 0.0;
      if (b is Farm && type == ResourceType.food) {
        final base = (b.foodPerTurn * (food + c)).round();
        final actual = !state.events.touchesFood
            ? base
            : (base * EventRules.foodFactor(state, playerId, b.position)).round();
        farms += base;
        weather += actual - base;
        if (base > 0) farmCount++;
      } else if (b is Mine && (type == ResourceType.stone || type == ResourceType.iron)) {
        final per = type == ResourceType.stone ? b.stonePerTurn : b.ironPerTurn;
        final y = (per * (minerals + c)).round();
        mines += y;
        if (y > 0) mineCount++;
      } else if (b is LumberCamp && type == ResourceType.wood) {
        final y = (b.woodPerTurn * (wood + c)).round();
        camps += y;
        if (y > 0) campCount++;
      }
    }

    final lines = <IncomeLine>[];
    void add(IncomeSource s, int amount, int count, [List<String> partners = const []]) {
      if (amount != 0) lines.add(IncomeLine(s, amount, count, partners));
    }

    add(IncomeSource.farms, farms, farmCount);
    add(IncomeSource.lumberCamps, camps, campCount);
    add(IncomeSource.mines, mines, mineCount);
    add(IncomeSource.weather, weather, 0);

    // Running trade deals move goods at the end of every round.
    var traded = 0;
    final partners = <String>[];
    var deals = 0;
    for (final d in state.diplomacy.deals) {
      if (!d.involves(playerId) || !d.terms.hasTrade || state.turn > d.until) continue;
      if (state.diplomacy.status(d.a, d.b) == DiplomaticStatus.war) continue;
      final t = d.terms;
      final mineIsGive = d.a == playerId;
      final gives = mineIsGive ? t.tradeGive! : t.tradeGet!;
      final getsType = mineIsGive ? t.tradeGet! : t.tradeGive!;
      final giveAmount = mineIsGive ? t.tradeGiveAmount : t.tradeGetAmount;
      final getAmount = mineIsGive ? t.tradeGetAmount : t.tradeGiveAmount;
      var touched = false;
      if (gives == type) {
        traded -= giveAmount;
        touched = true;
      }
      if (getsType == type) {
        traded += getAmount;
        touched = true;
      }
      if (touched) {
        deals++;
        partners.add(d.otherOf(playerId));
      }
    }
    add(IncomeSource.trade, traded, deals, partners);

    if (type == ResourceType.food) {
      final units = state.units.where((u) => u.ownerID == playerId && u.spec.upkeep > 0).length;
      add(IncomeSource.upkeep, -UpkeepRules.upkeepOf(state, playerId), units);
    }
    return IncomeStatement(type, lines, state.getPlayerResources(playerId).getAmount(type));
  }

  /// The change per round of every resource (types without change left out).
  static Map<ResourceType, int> netPerRound(GameState state, String playerId) {
    final out = <ResourceType, int>{};
    for (final type in ResourceType.values) {
      final n = of(state, playerId, type).net;
      if (n != 0) out[type] = n;
    }
    return out;
  }
}
