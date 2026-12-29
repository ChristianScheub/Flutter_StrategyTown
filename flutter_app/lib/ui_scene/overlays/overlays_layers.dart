import 'package:game_core/game_core.dart' show Building, Unit;

import '../../ui3d/render/scene_painter.dart' show OwnerColors, plannedGhosts;
import '../scene_layer.dart';
import 'defense_plan.dart';
import 'event_plan.dart';
import 'flight_plan.dart';
import 'fog_layer.dart';
import 'goal_area_plan.dart';
import 'ghost_plan.dart';
import 'plan_layer.dart';
import 'territory_plan.dart';
import 'travel_plan.dart';
import 'zones_plan.dart';

/// The overlay layers of the realistic map, in drawing order (lowest first):
/// the borders of the land, city zones and founding view, defence view, event marks, travel (routes,
/// destinations, exploring), what is being placed (ghost, planned buildings, wall
/// plan) and the fog of war. Each lies on the ground and follows the terrain.
/// The integrator adds `...overlayLayers()` to the layer list.
List<SceneLayer> overlayLayers() {
  var far = false;
  return [
      PlanLayer<TerritoryPlan>(
        name: 'territory',
        renderOrder: 0.9,
        watch: (f) => [
          f.input.territory,
          f.input.map.enemyBuildings,
          f.input.map.enemyUnits,
          OwnerColors.assigned,
          far = TerritoryPlan.farAt(f.zoom, was: far),
        ],
        planOf: (f) => TerritoryPlan.of(
            f.input.territory,
            OwnerColors.of({
              for (final b in f.input.map.enemyBuildings ?? const <Building>[]) b.ownerID,
              for (final u in f.input.map.enemyUnits ?? const <Unit>[]) u.ownerID,
            }),
            far: far),
      ),
      PlanLayer<ZonesPlan>(
        name: 'zones',
        renderOrder: 1,
        watch: (f) => [f.input.cityZones, f.input.map.founding],
        planOf: (f) => ZonesPlan.of(f.input.cityZones, f.input.map.founding),
      ),
      PlanLayer<DefensePlan>(
        name: 'defense',
        renderOrder: 1.2,
        watch: (f) => [f.input.defense],
        planOf: (f) => DefensePlan.of(f.input.defense),
      ),
      PlanLayer<GoalAreaPlan>(
        name: 'goal-areas',
        renderOrder: 1.3,
        watch: (f) => [f.input.map.goalAreas],
        planOf: (f) => GoalAreaPlan.of(f.input.map.goalAreas),
      ),
      PlanLayer<FlightPlan>(
        name: 'flight-reach',
        renderOrder: 1.35,
        watch: (f) => [f.input.map.flight, f.input.map.patrolAreas, f.input.map.airAim],
        planOf: (f) => FlightPlan.of(f.input.map.flight, f.input.map.patrolAreas, f.input.map.airAim),
      ),
      PlanLayer<EventPlan>(
        name: 'event-marks',
        renderOrder: 1.4,
        watch: (f) => [f.input.map.eventMarks],
        planOf: (f) => EventPlan.of(f.input.map.eventMarks),
      ),
      PlanLayer<TravelPlan>(
        name: 'travel',
        renderOrder: 2,
        watch: (f) => [
          f.input.map.travelDestinations,
          f.input.map.travelRoutes,
          f.input.map.exploreMarks,
          f.input.map.rallyFlags,
          f.input.map.arrivals,
          f.input.map.waiting,
          f.input.map.rallyPath,
          f.input.map.units,
        ],
        planOf: (f) {
          final m = f.input.map;
          return TravelPlan.from(
            // (the realistic map has no numbered marks yet: a flag where something arrives)
            destinations: [...m.travelDestinations, for (final flag in m.rallyFlags) flag.position, for (final c in m.arrivals) c.place, for (final w in m.waiting) w.place],
            path: m.rallyPath,
            routes: m.travelRoutes,
            units: m.units,
            exploreMarks: m.exploreMarks,
          );
        },
      ),
      PlanLayer<GhostPlan>(
        name: 'placing',
        renderOrder: 2.5,
        watch: (f) => [f.input.ghost?.value, f.input.wallPlan?.value, plannedGhosts.value],
        planOf: (f) => GhostPlan.of(f.input.ghost?.value, plannedGhosts.value, f.input.wallPlan?.value),
      ),
      FogLayer(),
    ];
}
