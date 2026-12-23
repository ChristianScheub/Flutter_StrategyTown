import 'dart:math';

import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../rules/combat_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/territory_rules.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import 'ai_view.dart';

/// How the AI feels about the other players right now.
enum Posture {
  /// Nobody is a danger: economy only, no reserves.
  calm,

  /// Someone builds military or comes closer: barracks, a small army, a small
  /// food reserve.
  wary,

  /// Fighters are close or clearly stronger: soldiers, towers, army together.
  defensive,
}

class ThreatAssessment {
  /// 0 (harmless) to 1 (about to be attacked), smoothed over the turns.
  final double level;
  final Posture posture;

  /// Enemy fighters right next to my things.
  final bool fightersClose;

  /// Short explanation for the AI log.
  final String reasons;

  const ThreatAssessment(this.level, this.posture, this.fightersClose, this.reasons);
}

/// Turns what the AI can see into a threat level and a posture.
///
/// Signals: distance of the other cities, visible fighters and how close they
/// are, their strength compared with mine, a visible barracks, and a commander
/// (always noticed, wherever it is). The level rises at once and falls slowly,
/// so the AI relaxes by itself once the other player stops arming.
class ThreatModel {
  ThreatModel._();

  static ThreatAssessment assess(AiView v, AiMemory mem, AiProfile profile,
      {required bool economyGate}) {
    final owners = v.enemyOwners;
    final myStrength =
        v.armyPower + 12.0 * v.buildingCount(BuildingType.defensiveTower) + 10;

    var instant = 0.0;
    var fightersClose = false;
    var commanderAlert = false;
    var why = 'no opponents';
    for (final o in owners) {
      final fighters = v.seenFightersOf(o);
      // The arsenal concept (stage 1, 6.5): from `basic` both strengths are weighed by how well the two armies' unit types meet
      // (`AiView.matchupPower`); at `ArsenalSkill.none` they are the plain sums, as before.
      final weight = profile.arsenal.counterWeight;
      final strength = weight == 0
          ? fighters.fold(0.0, (sum, u) => sum + AiView.powerOf(v.state, u))
          : v.matchupPower(fighters, v.army, weight: weight);
      // (From `basic`, with an enemy in sight, `mine` is the sum of `powerOf` (veterans by their rank) where `myStrength` is `armyPower`,
      // which is the sum of `strengthOf` while no mastery is bought: the two differ by the veterans only.)
      final mine = weight == 0 || fighters.isEmpty
          ? myStrength
          : v.matchupPower(v.army, fighters, weight: weight) + 12.0 * v.buildingCount(BuildingType.defensiveTower) + 10;

      var prox = 0.0;
      if (fighters.isNotEmpty) {
        // Beyond sight the distance does not count (it gives no closeness),
        // so only the eyes within it are looked at.
        // The smallest distance: each tile asked once (fighters stand in
        // stacks), and none can be nearer than 0.
        var d = -1;
        final asked = <int>{};
        for (final u in fighters) {
          final p = u.position;
          if (!asked.add((p.x + 16384) * 32768 + (p.y + 16384))) continue;
          final e = v.distToNearestOwnUpTo(p, AiView.visionRadius);
          if (d < 0 || e < d) d = e;
          if (d == 0) break;
        }
        prox = ((AiView.visionRadius - d) / AiView.visionRadius).clamp(0.0, 1.0);
      }
      final ratio = (strength / mine).clamp(0.0, 1.0);
      // Fighters nearby only worry the AI if they are not clearly outmatched.
      if (prox >= 0.6 && (ratio >= 0.35 || prox >= 0.85)) fightersClose = true;
      // Weak fighters standing nearby are less of a danger than strong ones.
      final proxWeight = ((ratio - 0.2) / 0.6).clamp(0.15, 1.0);
      final barracks = v.seesBarracksOf(o);
      final commander = v.hasCommander(o);
      if (commander) commanderAlert = true;
      final cityDist = v.cityDistanceTo(o) ?? 40;

      var level = 0.2 * (1 - cityDist / 40).clamp(0.0, 1.0) +
          0.5 * prox * proxWeight +
          0.35 * ratio +
          (barracks ? 0.1 : 0) +
          (commander ? 0.15 : 0);
      if (!_reachable(v, mem, o)) level *= 0.4; // no land route: only archers matter

      if (level > instant) {
        instant = level;
        why = '$o dist=$cityDist prox=${prox.toStringAsFixed(2)} '
            'ratio=${ratio.toStringAsFixed(2)}'
            '${barracks ? ' barracks' : ''}${commander ? ' commander' : ''}';
      }
    }

    final level = max(instant, mem.threatLevel * 0.85).clamp(0.0, 1.0).toDouble();
    mem.threatLevel = level;

    // The level's reaction time: fighters at the door are noticed after
    // [AiProfile.reactionDefence] rounds, a growing danger after
    // [AiProfile.reactionChance]. The level itself stays the true one.
    final turn = v.turn;
    final close = mem.held('fightersClose', fightersClose, turn, profile.reactionDefence);
    final high = mem.held('threatHigh', level >= 0.55, turn, profile.reactionChance);
    final watched = mem.held('threatWary', level >= 0.25 || commanderAlert, turn, profile.reactionChance);

    final Posture posture;
    if (!economyGate) {
      // Only a real emergency may pull the AI away from building its economy.
      posture = close ? Posture.defensive : Posture.calm;
    } else if (high || close) {
      posture = Posture.defensive;
    } else if (watched) {
      posture = Posture.wary;
    } else {
      posture = Posture.calm;
    }
    return ThreatAssessment(level, posture, close, why);
  }

  /// Whether [owner] can walk to my cities at all (checked every few turns).
  static bool _reachable(AiView v, AiMemory mem, String owner) {
    final cached = mem.reachCache[owner];
    if (cached != null && v.turn - cached.$1 < 5) return cached.$2;
    var ok = true;
    final mine = v.myCities.firstOrNull;
    final from = mine == null ? null : v.nearestEnemyAssetTo(owner, mine.position);
    if (mine != null && from != null) {
      final probe = UnitFactory.createUnit(UnitType.soldierTroop, from, ownerID: owner);
      final world = v.state.copyWith(units: [probe]);
      ok = !borderShut(world, probe, mine.position) &&
          PathFinder.path(world, probe, mine.position, maxNodes: 6000) != null;
    }
    mem.reachCache[owner] = (v.turn, ok);
    return ok;
  }

  /// Whether the borders alone say that [PathFinder.path] finds no way from [walker] to [target]: the tile lies on land
  /// closed to the walker (at peace, the usual case) and is not a hostile city centre next to which a way could end. The
  /// search answers null without looking at a tile then, but first builds what it knows about the whole world.
  static bool borderShut(GameState world, Unit walker, Position target) =>
      walker.position != target &&
      TerritoryRules.closedLand(world, walker.ownerID).closedAt(target.x, target.y) &&
      CombatRules.hostileBuildingAt(world, walker.ownerID, target)?.type != BuildingType.cityCenter;
}
