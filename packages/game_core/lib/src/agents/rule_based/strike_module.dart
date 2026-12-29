import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/buildings_by_owner.dart';
import '../../models/buildings/missile_silo.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/training_rules.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import '../../rules/map_scan.dart';

/// Uses missiles through the same build, train and attack rules
/// as the player. All target and threat choices use the AI's observed state.
class StrikeModule {
  StrikeModule(this.session, this.plan);

  final AgentSession session;
  final AiPlan plan;

  static const research = {
    'liquid_rockets',
    'rocketry',
    'missile_defence',
    'hypersonics',
    'intercontinental_missiles',
  };

  static const advancedResearch = {'nuclear_weapons', 'submarine_launched_missiles'};

  /// An advanced AI retaliates only against a current enemy that hit it.
  bool mayLaunchNuclear(GameState state, String enemy) {
    final me = session.playerId;
    return plan.profile.arsenal.usesStrategicStrikes &&
        DiplomacyRules.atWar(state, me, enemy) &&
        state.diplomacy.incidents.any((i) =>
            i.kind == IncidentKind.nuclearStrike && i.actor == enemy &&
            i.victim == me && !i.fadedAt(state.turn));
  }

  Set<Position> _retaliationTargets(AiView view) {
    if (!plan.profile.arsenal.usesStrategicStrikes) return {};
    return {
      for (final building in view.visibleEnemyBuildings)
        if (mayLaunchNuclear(view.state, building.ownerID)) building.position,
      for (final unit in view.visibleEnemyUnits)
        if (!unit.spec.expendable && mayLaunchNuclear(view.state, unit.ownerID)) unit.position,
    };
  }

  void run({bool combatOnly = false}) {
    if (!plan.profile.arsenal.usesMissiles) return;
    final me = session.playerId;
    final view = AiView(session.state, me);
    final silos = view.myBuildings.whereType<MissileSilo>().toList();
    if (!combatOnly && silos.isEmpty &&
        ResearchRules.canBuild(view.state, me, BuildingType.missileSilo)) {
      for (final city in view.myCities) {
        if (_build(city, BuildingType.missileSilo)) break;
      }
    }
    if (!combatOnly && ResearchRules.canBuild(view.state, me, BuildingType.missileDefence)) {
      final threats =
          view.visibleEnemyUnits.where((u) => u.spec.expendable).toList();
      final area = CityArea.of(session.state);
      for (final city in view.myCities) {
        if (!threats.any((u) =>
            u.position.manhattanDistance(city.position) <=
            u.combatCapability!.attackRange)) {
          continue;
        }
        final batteries = area.countIn(session.state, city.id,
            (b) => b.type == BuildingType.missileDefence && b.ownerID == me);
        if (batteries == 0) _build(city, BuildingType.missileDefence);
      }
    }

    final state = session.state;
    // Everything below fires a missile or trains one in a silo: without either there is nothing to look for.
    if (!AiView(state, me).myUnits.any((u) => u.spec.expendable) &&
        !BuildingsByOwner.of(state.buildings, me).any((b) => b is MissileSilo)) {
      return;
    }
    final targets = {
      for (final b in state.buildings)
        if (DiplomacyRules.atWar(state, me, b.ownerID)) b.position,
      for (final u in state.units)
        if (!u.spec.expendable && DiplomacyRules.atWar(state, me, u.ownerID))
          u.position,
    };
    final retaliation = _retaliationTargets(AiView(state, me));
    if (targets.isEmpty && retaliation.isEmpty) return;
    for (final missile
        in state.units.where((u) => u.ownerID == me && u.spec.expendable)) {
      for (final target in missile.spec.nuclearBlast ? retaliation : targets) {
        if (!CombatRules.canAttack(session.state, missile, target)) continue;
        if (session.attack(missile.id, target)) break;
      }
    }
    if (combatOnly) return;
    for (final silo in session.state.buildings
        .whereType<MissileSilo>()
        .where((s) => s.ownerID == me)) {
      final current = session.state;
      if (!TrainingRules.hasMissileCapacity(current, me)) break;
      final types = [
        if (ResearchRules.hasLandmark(current, me, BuildingType.manhattanProject)) UnitType.nuclearWarhead,
        ...silo.trainableUnits.where((type) => type != UnitType.nuclearWarhead),
      ];
      for (final type in types) {
        final spec = UnitSpecs.of(type);
        final aim = spec.nuclearBlast ? retaliation : targets;
        if (!aim
            .any((target) => silo.position.manhattanDistance(target) <= spec.range)) {
          continue;
        }
        if (!ResearchRules.canTrain(current, me, type)) continue;
        final cost = ResearchRules.trainingCost(current, me, silo, type);
        final view = AiView(current, me);
        final against = !state.researchVictory ? null : state.buildings.where((b) => aim.contains(b.position) &&
            silo.position.manhattanDistance(b.position) <= spec.range && DiplomacyRules.atWar(state, me, b.ownerID) &&
            state.researchOf(b.ownerID).completed.contains('agi_1')).firstOrNull?.ownerID;
        if (!plan.canSpend(view, cost, against: against)) continue;
        if (session.train(silo.id, type, against: against)) break;
      }
    }
  }

  bool _build(Building city, BuildingType type) {
    final state = session.state;
    final me = session.playerId;
    final cost = ResearchRules.buildCost(state, me, type);
    if (!plan.canSpend(AiView(state, me), cost)) return false;
    final area = CityArea.of(state);
    final tile = MapScan(state).nearest(
        city.position,
        CityArea.radiusFor(city.level),
        (t) =>
            t.canBuildOnFor(type) &&
            area.cityAt(t.position)?.id == city.id &&
            BuildRules.buildAtError(state, me, type, t.position) == null,
        minRadius: 1);
    return tile != null && session.issue(BuildAt(me, type, tile)).ok;
  }
}
