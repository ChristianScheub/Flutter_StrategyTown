import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../rule_based/ai_memory.dart';
import '../rule_based/ai_plan.dart';
import '../rule_based/ai_view.dart';
import 'legacy_techs.dart';
import '../../models/same_sort.dart';

/// What a network sees of the game: a fixed list of numbers, mostly between
/// -1 and 1, about one player's empire, the research, the diplomacy and the
/// three opponents that matter (the nearest, the weakest and the strongest).
/// There is no map picture: the decisions it makes are strategic.
class Observation {
  Observation._();

  /// Opponents described one by one, and numbers for each of them.
  static const int opponentSlots = 3;
  static const int perOpponent = 7;

  /// How many numbers [encode] gives.
  static const int size = 33 + opponentSlots * perOpponent;

  static double _squash(double v) => v.isNaN ? 0 : (v / (1 + v.abs()));
  static double _log(num x) => log(1 + max(0, x)) / ln10 / 5;

  /// The observation of [me] in [state]. [phase] is what the AI planned last
  /// (null: none yet).
  static List<double> encode(GameState state, String me, AiMemory mem, AiPhase? phase) {
    final v = AiView(state, me);
    final res = state.getPlayerResources(me);
    final research = state.researchOf(me);
    final d = state.diplomacy;
    final others = [
      for (final id in state.activePlayerIds)
        if (id != me) id,
    ];

    final out = <double>[
      state.turn / 400,
      v.myCities.length / 15,
      v.army.length / 150,
      v.armyStrength / 3000,
      (v.unitCount(UnitType.farmer) + v.unitCount(UnitType.lumberjack) + v.unitCount(UnitType.miner)) / 30,
      v.myBuildings.length / 300,
      _log(res.getAmount(ResourceType.wood)),
      _log(res.getAmount(ResourceType.stone)),
      _log(res.getAmount(ResourceType.iron)),
      _log(res.getAmount(ResourceType.food)),
      _squash(UpkeepRules.netFood(state, me) / 50),
      LegacyTechs.doneCount(research.completed) / LegacyTechs.count,
      v.buildingCount(BuildingType.library) > 0 ? 1 : 0,
      v.buildingCount(BuildingType.university) / 4,
      v.buildingCount(BuildingType.airfield) > 0 ? 1 : 0,
      v.buildingCount(BuildingType.harbour) > 0 ? 1 : 0,
      v.airForce.length / 12,
      v.navy.length / 8,
      v.unitCount(UnitType.paratrooper) / 8,
    ];
    // The phase it is in, one-hot.
    for (final p in AiPhase.values) {
      out.add(p == phase ? 1 : 0);
    }
    while (out.length < 26) {
      out.add(0);
    }
    out.addAll([
      mem.threatLevel,
      others.where((o) => DiplomacyRules.atWar(state, me, o)).length / 4,
      others.where((o) => d.status(me, o) == DiplomaticStatus.pact).length / 4,
      others.where((o) => d.status(me, o) == DiplomaticStatus.alliance).length / 3,
      others.any((o) => d.traitors.contains(o)) ? 1 : 0,
      others.length / 8,
      // 1 when not homeless or just become so, falling to 0 (a captured capital can stretch the count past the limit).
      min(1, (state.roundsToTakeCity(me) ?? GameState.homelessLimit) / GameState.homelessLimit),
    ]);

    // The opponents that matter: nearest, weakest, strongest.
    // Strength, cities and distance are asked in the comparisons of the sorts, so each is worked out once: the sums
    // of one pass over the units add up a player's fighters in the order of the list.
    final strengths = <String, double>{};
    for (final u in state.units) {
      if (u.isCombatUnit && u.type != UnitType.commander) {
        strengths[u.ownerID] = (strengths[u.ownerID] ?? 0.0) + AiView.strengthOf(u);
      }
    }
    double strength(String id) => strengths[id] ?? 0.0;
    int cities(String id) =>
        state.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
    final planning = AiView(state, me, planning: true);
    final distances = <String, int>{};
    int distance(String id) => distances[id] ??= planning.cityDistanceTo(id) ?? 100;

    final pick = <String?>[null, null, null];
    if (others.isNotEmpty) {
      final byDistance = [...others]..sortSame((a, b) => distance(a).compareTo(distance(b)));
      final byStrength = [...others]..sortSame((a, b) => strength(a).compareTo(strength(b)));
      pick[0] = byDistance.first;
      pick[1] = byStrength.first;
      pick[2] = byStrength.last;
    }
    final mine = v.armyStrength;
    final myCities = v.myCities.length;
    for (final id in pick) {
      if (id == null) {
        out.addAll(List.filled(perOpponent, 0));
        continue;
      }
      final status = d.status(me, id);
      out.addAll([
        1,
        _squash((cities(id) - myCities) / 5),
        _squash(log((strength(id) + 1) / (mine + 1)) / ln2),
        distance(id) / 80,
        status == DiplomaticStatus.war ? 1 : 0,
        status == DiplomaticStatus.pact ? 1 : 0,
        status == DiplomaticStatus.alliance ? 1 : 0,
      ]);
    }
    assert(out.length == size, 'observation has ${out.length} numbers, not $size');
    return out;
  }
}
