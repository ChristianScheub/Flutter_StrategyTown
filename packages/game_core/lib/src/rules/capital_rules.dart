import 'dart:math';

import '../models/buildings/building.dart';
import '../models/buildings/city_center.dart';
import '../models/game/capital_claim.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_events.dart';
import '../models/game/game_state.dart';
import '../models/resource/resource.dart';
import '../models/units/unit.dart';
import '../models/resource/resources_collection.dart';
import 'action_result.dart';
import 'build_rules.dart';
import 'city_area.dart';
import 'era_rules.dart';
import 'strike_rules.dart';
import 'territory_expulsion.dart';

/// Whether a new capital is still to be had while the countdown runs: the stores pay for it now, the income brings the
/// rest in time, it is out of reach, or there is neither a city nor a settler to name one with.
enum CapitalProspect { payable, inReach, outOfReach, noCity }

/// The capital rule (docs/concept/capital): every player has a capital from
/// its first city on. Whoever takes it keeps it for [claimRounds] rounds and
/// gets the whole realm (cities, buildings, stores; the soldiers disband),
/// unless the loser takes it back or names another capital before.
///
/// The one place of the rule. A mission (a scenario with objectives) is left
/// as it was: see [applies].
class CapitalRules {
  CapitalRules._();

  /// How many rounds after the capture the countdown ends.
  static const int claimRounds = 15;

  /// How many rounds a new holder of an old capital has to hold it at least.
  static const int holdRounds = 5;

  /// What naming a capital costs: this much wood, stone and iron, by the era
  /// (1 to 6) of the player who pays.
  static const List<int> priceByEra = [500, 4000, 15000, 30000, 60000, 400000];

  /// The resources the price is paid in.
  static const List<ResourceType> priceResources = [ResourceType.wood, ResourceType.stone, ResourceType.iron];

  static bool applies(GameState state) => state.scenario?.objectives == null;

  // ---- who and what ------------------------------------------------------------------

  /// The countdown that runs against [playerId], or null.
  static CapitalClaim? claimOf(GameState state, String playerId) {
    for (final c in state.capitalClaims) {
      if (c.loser == playerId) return c;
    }
    return null;
  }

  /// The countdown whose old capital is the city [cityId], or null.
  static CapitalClaim? claimOnCity(GameState state, String cityId) {
    for (final c in state.capitalClaims) {
      if (c.cityId == cityId) return c;
    }
    return null;
  }

  /// How many rounds, the one at hand included, are left of [claim].
  static int roundsLeft(GameState state, CapitalClaim claim) => max(0, claim.lastRound - state.turn + 1);

  /// How many capitals [playerId] has lost (every capture counts).
  static int lostBy(GameState state, String playerId) => state.capitalsLost[playerId] ?? 0;

  // ---- the price ---------------------------------------------------------------------

  /// The era the price of [playerId] follows: the highest it ever reached.
  static int eraFor(GameState state, String playerId) =>
      max(state.capitalEra[playerId] ?? 1, EraRules.eraOf(state, playerId));

  /// How often the price is doubled: once for every lost capital after the first.
  static int doublings(GameState state, String playerId) => min(20, max(0, lostBy(state, playerId) - 1));

  /// What naming a capital costs [playerId] now (in a mission: the old flat price).
  static Map<ResourceType, int> moveCost(GameState state, String playerId) {
    if (!applies(state)) return CityArea.moveCapitalCost;
    final era = eraFor(state, playerId).clamp(1, priceByEra.length);
    final amount = priceByEra[era - 1] * (1 << doublings(state, playerId));
    return {for (final r in priceResources) r: amount};
  }

  /// Whether the pause between two moves of the capital counts for [playerId]:
  /// not while its capital is taken.
  static bool pauseCounts(GameState state, String playerId) => !applies(state) || claimOf(state, playerId) == null;

  // ---- what is not allowed -----------------------------------------------------------

  /// Why [playerId] may not demolish [building] for this rule's sake, or null:
  /// no capital is demolished, and whose capital is taken demolishes nothing.
  static ActionError? demolishError(GameState state, String playerId, Building building) {
    if (!applies(state)) return null;
    if (claimOf(state, playerId) != null) return ActionError.capitalClaim;
    if (building is! CityCenter) return null;
    if (claimOnCity(state, building.id) != null || CityArea.capitalOf(state, building.ownerID)?.id == building.id) {
      return ActionError.capitalStands;
    }
    return null;
  }

  /// Why [playerId] may not give resources away (a payment or a trade), or null.
  static ActionError? giveError(GameState state, String playerId) =>
      applies(state) && claimOf(state, playerId) != null ? ActionError.capitalClaim : null;

  /// Why [members] may not form one alliance, or null: a player cannot be
  /// allied with whoever holds its capital.
  static ActionError? allianceError(GameState state, Set<String> members) {
    if (!applies(state)) return null;
    for (final c in state.capitalClaims) {
      if (members.contains(c.loser) && members.contains(c.holder)) return ActionError.capitalClaim;
    }
    return null;
  }

  /// Whether a player with nothing left stays in the game all the same: its
  /// countdown runs and an ally with something left could take the capital back.
  static bool keptIn(GameState state, String playerId) {
    if (state.capitalClaims.isEmpty || claimOf(state, playerId) == null) return false;
    return state.diplomacy.alliesOf(playerId).any(state.hasMeans);
  }

  /// The cities [playerId] could name its capital: its own, less the old capitals whose countdown runs.
  static Iterable<CityCenter> nameableCities(GameState state, String playerId) => state.buildings
      .whereType<CityCenter>()
      .where((b) => b.ownerID == playerId && claimOnCity(state, b.id) == null);

  /// Whether [playerId], against whom [claim] runs, can still name a new capital before it ends.
  static CapitalProspect prospect(GameState state, String playerId, CapitalClaim claim) {
    if (nameableCities(state, playerId).isEmpty &&
        !state.units.any((u) => u.ownerID == playerId && u.type == UnitType.settler)) {
      return CapitalProspect.noCity;
    }
    final price = moveCost(state, playerId);
    final stores = state.getPlayerResources(playerId);
    if (stores.hasEnoughMultiple(price)) return CapitalProspect.payable;
    final income = state.collectResourcesForPlayer(playerId, ResourcesCollection.empty());
    final rounds = roundsLeft(state, claim) - 1;
    final reachable = price.entries.every((e) => stores.getAmount(e.key) + income.getAmount(e.key) * rounds >= e.value);
    return reachable ? CapitalProspect.inReach : CapitalProspect.outOfReach;
  }

  /// What [playerId] keeps back for a new capital: the price, while the countdown runs against it, it has a city to name
  /// (or a settler to found one), and its stores pay the price or its income brings the rest in time. Else nothing (the
  /// stores go into the fight for the old one). The computer players and the autopilot spend around it.
  static Map<ResourceType, int> reserve(GameState state, String playerId) {
    final claim = claimOf(state, playerId);
    if (claim == null) return const {};
    return switch (prospect(state, playerId, claim)) {
      CapitalProspect.payable || CapitalProspect.inReach => moveCost(state, playerId),
      CapitalProspect.outOfReach || CapitalProspect.noCity => const {},
    };
  }

  // ---- the life of a capital ---------------------------------------------------------

  /// [cityId] is the capital of [playerId] from now on if it has none and never
  /// lost one (the first city it owns, founded or taken). A city it does not
  /// own never becomes it (an ally that wins a capital back hands it over).
  static GameState firstCapital(GameState state, String playerId, String cityId) {
    if (!applies(state) ||
        state.capitals.containsKey(playerId) ||
        lostBy(state, playerId) > 0 ||
        claimOnCity(state, cityId) != null ||
        !state.buildings.any((b) => b.id == cityId && b.ownerID == playerId)) {
      return state;
    }
    return state.copyWith(capitals: {...state.capitals, playerId: cityId});
  }

  /// What a capture means for the rule: [after] is the state in which [taker]
  /// has the city [cityId] (and the buildings [gained] of its core) that
  /// [before] still shows with [victim].
  static GameState onCityTaken(GameState before, GameState after,
      {required String cityId, required String taker, required String victim, Iterable<String> gained = const []}) {
    if (!applies(after)) return after;
    var next = after;
    final claim = claimOnCity(before, cityId);
    if (claim != null) {
      next = _changedHands(next, claim, taker, came: {cityId, ...gained}, round: before.turn);
    } else if (CityArea.capitalOf(before, victim)?.id == cityId) {
      final lastRound = before.turn + claimRounds;
      next = next.copyWith(
        capitals: next.capitals.containsKey(victim) ? ({...next.capitals}..remove(victim)) : null,
        capitalsLost: {...next.capitalsLost, victim: lostBy(next, victim) + 1},
        capitalClaims: [
          ...next.capitalClaims,
          CapitalClaim(loser: victim, cityId: cityId, holder: taker, lastRound: lastRound),
        ],
      );
      next = _endTrades(next, victim);
      next = _told(next, CapitalNewsKind.taken, loser: victim, holder: taker, cityId: cityId, round: before.turn, lastRound: lastRound);
    }
    return firstCapital(next, taker, cityId);
  }

  /// [playerId] named [cityId] its capital: a running countdown is over.
  static GameState onCapitalNamed(GameState state, String playerId, String cityId) {
    final claim = claimOf(state, playerId);
    if (claim == null) return state;
    final next = state.copyWith(capitalClaims: [
      for (final c in state.capitalClaims)
        if (c.loser != playerId) c,
    ]);
    // Told to whoever held the old one, too.
    return _told(next, CapitalNewsKind.moved, loser: playerId, holder: claim.holder, cityId: cityId, round: state.turn);
  }

  /// The end of a round ([before] is the state before the new round began):
  /// countdowns that are over, or whose loser is out, pass the realm on, in the
  /// order in which the capitals were captured.
  static GameState endOfRound(GameState before, GameState state) {
    if (!applies(state)) return state;
    var next = _rememberEras(before, state);
    while (true) {
      CapitalClaim? due;
      for (final c in next.capitalClaims) {
        if (next.turn > c.lastRound || next.isEliminated(c.loser)) {
          due = c;
          break;
        }
      }
      if (due == null) break;
      next = _passOn(next, due, round: next.turn - 1);
    }
    return _fillCapitals(next);
  }

  /// Who gets the realm of [playerId] if its countdown ends now: whoever has its old capital; null without a countdown.
  static String? heirOf(GameState state, String playerId) {
    final claim = claimOf(state, playerId);
    if (claim == null) return null;
    final holder = state.buildings.where((b) => b.id == claim.cityId).firstOrNull?.ownerID;
    return holder == null || holder == playerId || !state.playerManager.hasPlayer(holder) ? null : holder;
  }

  /// [playerId] gives up (see `SurrenderRules`): its countdown ends in this round and the realm passes on at once.
  /// Null when there is nobody to get it.
  static GameState? giveIn(GameState state, String playerId) =>
      heirOf(state, playerId) == null ? null : _passOn(state, claimOf(state, playerId)!, round: state.turn);

  /// [state] with the realm of the loser of [claim] handed to whoever has its
  /// old capital now; [round] is the round in which that happens.
  static GameState _passOn(GameState state, CapitalClaim claim, {required int round}) {
    final loser = claim.loser;
    var next = state.copyWith(capitalClaims: [
      for (final c in state.capitalClaims)
        if (c.loser != loser) c,
    ]);
    Building? city;
    for (final b in next.buildings) {
      if (b.id == claim.cityId) {
        city = b;
        break;
      }
    }
    final holder = city?.ownerID;
    if (holder == null || holder == loser || !next.playerManager.hasPlayer(holder)) return next;

    final moved = <Building>[];
    final buildings = <Building>[];
    var cities = 0;
    for (final b in next.buildings) {
      if (b.ownerID != loser) {
        buildings.add(b);
        continue;
      }
      moved.add(b);
      var handed = b.copyWith(ownerID: holder);
      if (handed is CityCenter) {
        cities++;
        // Only the capital reaches the top level, and the holder has its own.
        if (handed.level >= CityArea.capitalLevel) handed = BuildRules.atLevel(handed, CityArea.capitalLevel - 1);
      }
      buildings.add(handed);
    }
    final ids = {for (final b in moved) b.id};
    var from = next.getPlayerResources(loser), to = next.getPlayerResources(holder);
    for (final type in ResourceType.values) {
      final amount = from.getAmount(type);
      if (amount <= 0) continue;
      from = from.subtract(type, amount);
      to = to.add(type, amount);
    }
    next = next.copyWith(
      buildings: buildings,
      units: [
        for (final u in next.units)
          if (u.ownerID != loser) u,
      ],
      autoRepair: next.autoRepair.any(ids.contains) ? next.autoRepair.where((i) => !ids.contains(i)).toSet() : null,
      capitals: next.capitals.containsKey(loser) ? ({...next.capitals}..remove(loser)) : null,
    );
    next = next.updatePlayerResources(loser, from).updatePlayerResources(holder, to);
    for (final b in moved) {
      next = StrikeRules.onBuildingLost(next, b);
    }
    next = _told(next, CapitalNewsKind.fell,
        loser: loser, holder: holder, cityId: claim.cityId, round: round, lastRound: claim.lastRound, cities: cities);
    // Old capitals of others that the loser held pass on with the realm.
    for (final other in List.of(next.capitalClaims)) {
      if (!ids.contains(other.cityId)) continue;
      final core = {
        for (final p in CityArea.of(next).coreOf(other.cityId)) '${p.x},${p.y}',
      };
      next = _changedHands(next, other, holder,
          came: {
            other.cityId,
            for (final b in moved)
              if (core.contains('${b.position.x},${b.position.y}')) b.id,
          },
          round: round);
    }
    // Units of others may stand on land that is closed to them now.
    return TerritoryExpulsion.settle(next).$1.cleanedCargo();
  }

  /// The old capital of [claim] belongs to [owner] since the round [round]; the
  /// buildings [came] changed hands with it. To the loser or an ally of it, it
  /// goes home; to anybody else, the countdown runs for them.
  static GameState _changedHands(GameState state, CapitalClaim claim, String owner,
      {required Set<String> came, required int round}) {
    final loser = claim.loser;
    if (owner == loser || state.diplomacy.status(owner, loser) == DiplomaticStatus.alliance) {
      final back = [
        for (final b in state.buildings)
          if (came.contains(b.id) && b.ownerID != loser) b,
      ];
      final ids = {for (final b in back) b.id};
      var next = state.copyWith(
        buildings: ids.isEmpty
            ? null
            : [for (final b in state.buildings) ids.contains(b.id) ? b.copyWith(ownerID: loser) : b],
        autoRepair: state.autoRepair.any(ids.contains) ? state.autoRepair.where((i) => !ids.contains(i)).toSet() : null,
        capitals: {...state.capitals, loser: claim.cityId},
        capitalClaims: [
          for (final c in state.capitalClaims)
            if (c.loser != loser) c,
        ],
      );
      for (final b in back) {
        next = StrikeRules.onBuildingLost(next, b);
      }
      return _told(next, CapitalNewsKind.regained,
          loser: loser, holder: owner, former: claim.holder, cityId: claim.cityId, round: round);
    }
    if (owner == claim.holder) return state;
    final lastRound = max(claim.lastRound, round + holdRounds);
    final next = state.copyWith(capitalClaims: [
      for (final c in state.capitalClaims) c.loser == loser ? c.copyWith(holder: owner, lastRound: lastRound) : c,
    ]);
    return _told(next, CapitalNewsKind.passedOn,
        loser: loser, holder: owner, former: claim.holder, cityId: claim.cityId, round: round, lastRound: lastRound);
  }

  /// The trades of [playerId] end, without counting as broken.
  static GameState _endTrades(GameState state, String playerId) {
    final d = state.diplomacy;
    if (!d.deals.any((x) => x.involves(playerId) && x.terms.hasTrade)) return state;
    return state.copyWith(
        diplomacy: d.copyWith(deals: [
      for (final x in d.deals)
        if (!(x.involves(playerId) && x.terms.hasTrade)) x,
    ]));
  }

  /// The highest era of every player is remembered: research is forgotten
  /// without a library, the price of a capital is not.
  static GameState _rememberEras(GameState before, GameState after) {
    Map<String, int>? changed;
    for (final id in after.playerManager.playerIds) {
      final now = max(EraRules.eraOf(before, id), EraRules.eraOf(after, id));
      if (now > (after.capitalEra[id] ?? 1)) (changed ??= {})[id] = now;
    }
    return changed == null ? after : after.copyWith(capitalEra: {...after.capitalEra, ...changed});
  }

  /// A player with a city and no capital that never lost one gets its oldest.
  static GameState _fillCapitals(GameState state) {
    Map<String, String>? added;
    for (final b in state.buildings) {
      if (b is! CityCenter) continue;
      final owner = b.ownerID;
      if (state.capitals.containsKey(owner) ||
          (added?.containsKey(owner) ?? false) ||
          lostBy(state, owner) > 0 ||
          claimOnCity(state, b.id) != null ||
          !state.playerManager.hasPlayer(owner)) {
        continue;
      }
      (added ??= {})[owner] = b.id;
    }
    return added == null ? state : state.copyWith(capitals: {...state.capitals, ...added});
  }

  static GameState _told(GameState state, CapitalNewsKind kind,
          {required String loser,
          required String holder,
          required String cityId,
          required int round,
          String former = '',
          int lastRound = 0,
          int cities = 0}) =>
      state.copyWith(
          events: state.events.withCapitalNews(CapitalNews(
        round: round,
        kind: kind,
        loser: loser,
        holder: holder,
        former: former,
        cityName: CityArea.of(state).nameOf(cityId),
        lastRound: lastRound,
        cities: cities,
      )));
}
