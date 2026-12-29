// A unit a mission needs carries its name, moves, and takes no worker's order.
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_explore_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/send_build.dart';
import 'package:flutter_city_frontend/ui3d/army/army_overview.dart';
import 'package:flutter_city_frontend/ui3d/hud/waiting_units.dart';
import 'package:flutter_city_frontend/utils/unit_names.dart';
import 'package:flutter_city_frontend/widgets/auto_harvest_toggle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  test('every tag a mission names has a name, singular and plural', () {
    for (final mission in Campaign.missions) {
      final objectives = ObjectiveLibrary.of(mission.id);
      for (final tag in objectives.named) {
        for (final key in ['campaign:${mission.id}.unit.$tag', 'campaign:${mission.id}.unit.${tag}_plural']) {
          expect(tr(key, fallback: ''), isNotEmpty, reason: key);
        }
      }
    }
  });

  test('the carts of the Berezina: named, to move, and no work for them', () {
    var state = ScenarioStart.build(Campaign.byId('napoleon_08')!.resolve(const GameSetup()), worldSeed: 1).state;
    final side = state.scenario!.objectives!.side;
    final cart = state.units.firstWhere((u) => ObjectiveLibrary.namedTagOf(state, u.id) == 'carts');
    expect(cart.ownerID, side);
    expect(nameOfUnits(null, state, cart.type, [cart]), 'Cart');
    expect(BuildRules.buildWithUnit(state, side, cart.id, BuildingType.farm).error, ActionError.missionLocked);
    expect(HarvestRules.harvest(state, side, cart.id).error, ActionError.missionLocked);
    expect(AutoHarvestToggle.offeredFor(state, cart), isFalse);
    expect(AutoExploreService.canExplore(state, cart), isFalse);
    expect(SendBuild.isBuilder(state, cart), isFalse);
    // Never a worker without work, though they have not moved.
    final needs = ArmyOverview.of(state).needs.where((n) => n.kind == ArmyNeedKind.idleWorkers);
    expect([for (final n in needs) ...n.unitIds], isNot(contains(cart.id)));
    final signs = WaitingUnit.named(state, (mission, tag, count) => count > 1 ? 'Carts' : 'Cart');
    expect(signs, isNotEmpty);
    expect(signs.map((s) => s.place).toSet(), hasLength(signs.length));
    expect(signs.map((s) => s.name), contains('Carts'));
  });
}
