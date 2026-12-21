import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/missile_silo.dart';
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
import 'map_scan.dart';

/// Uses conventional missiles through the same build, train and attack rules
/// as the player. All target and threat choices use the AI's observed state.
class StrikeModule {
  StrikeModule(this.session, this.plan);

  final AgentSession session;
  final AiPlan plan;

  static const research = {
    'liquid_rockets',
    'rocketry',
    'missile_defence',
    'hypersonics'
  };

  void run() {
    if (!plan.profile.arsenal.usesMissiles) return;
    final me = session.playerId;
    final view = AiView(session.state, me);
    final silos = view.myBuildings.whereType<MissileSilo>().toList();
    if (silos.isEmpty &&
        ResearchRules.canBuild(view.state, me, BuildingType.missileSilo)) {
      for (final city in view.myCities) {
        if (_build(city, BuildingType.missileSilo)) break;
      }
    }
    if (ResearchRules.canBuild(view.state, me, BuildingType.missileDefence)) {
      final threats =
          view.visibleEnemyUnits.where((u) => u.spec.expendable).toList();
      final area = CityArea.of(session.state);
      for (final city in view.myCities) {
        if (!threats.any((u) =>
            u.position.manhattanDistance(city.position) <=
            u.combatCapability!.attackRange)) continue;
        final batteries = area.countIn(session.state, city.id,
            (b) => b.type == BuildingType.missileDefence && b.ownerID == me);
        if (batteries == 0) _build(city, BuildingType.missileDefence);
      }
    }

    final state = session.state;
    final targets = {
      for (final b in state.buildings)
        if (DiplomacyRules.atWar(state, me, b.ownerID)) b.position,
      for (final u in state.units)
        if (!u.spec.expendable && DiplomacyRules.atWar(state, me, u.ownerID))
          u.position,
    };
    if (targets.isEmpty) return;
    for (final missile
        in state.units.where((u) => u.ownerID == me && u.spec.expendable)) {
      for (final target in targets) {
        if (!CombatRules.canAttack(session.state, missile, target)) continue;
        if (session.attack(missile.id, target)) break;
      }
    }
    for (final silo in session.state.buildings
        .whereType<MissileSilo>()
        .where((s) => s.ownerID == me)) {
      final current = session.state;
      if (!TrainingRules.hasMissileCapacity(current, me)) break;
      for (final type in silo.trainableUnits) {
        final range = UnitSpecs.of(type).range;
        if (!targets
            .any((target) => silo.position.manhattanDistance(target) <= range))
          continue;
        if (!ResearchRules.canTrain(current, me, type)) continue;
        final cost = ResearchRules.trainingCost(current, me, silo, type);
        final view = AiView(current, me);
        final against = state.buildings.where((b) => targets.contains(b.position) &&
            silo.position.manhattanDistance(b.position) <= range && DiplomacyRules.atWar(state, me, b.ownerID) &&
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
