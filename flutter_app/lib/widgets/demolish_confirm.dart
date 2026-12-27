import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';

/// Tearing down a building with an architect: the panels show the button,
/// this asks first whether the building should really go.
class DemolishConfirm {
  DemolishConfirm._();

  /// The label of the button for [b] ("Tear down Mill").
  static String label(Building b) => tr('buildingDemolish:tearDown', args: {'name': b.type.nameIn(null)});

  /// Why the button cannot be used now (null: it can).
  static String? blocked(ActionError? e) => switch (e) {
        null => null,
        ActionError.cannotDemolish => tr('buildingDemolish:cityCentreStays'),
        ActionError.aircraftAboard => tr('buildingDemolish:aircraftAboard'),
        ActionError.capitalStands => tr('buildingDemolish:capitalStays'),
        ActionError.capitalClaim => tr('buildingDemolish:countdownRunning'),
        ActionError.cannotAct => tr('buildingDemolish:noActionsLeft'),
        _ => tr('buildingDemolish:notPossibleHere'),
      };

  /// What goes with the building besides itself, as a warning in the dialog.
  static String? warning(GameState state, Building b) {
    if (b.type == BuildingType.cityCenter) {
      final cities = state.buildings.where((x) => x.ownerID == b.ownerID && x.type == BuildingType.cityCenter).length;
      final settler = state.units.any((u) => u.ownerID == b.ownerID && u.type == UnitType.settler);
      if (cities == 1 && !settler) {
        return tr('buildingDemolish:lastCity', args: {'rounds': GameState.homelessLimit});
      }
      return tr('buildingDemolish:cityGone');
    }
    if (b.type == BuildingType.library &&
        state.buildings.where((x) => x.ownerID == b.ownerID && x.type == BuildingType.library).length == 1) {
      // A mission forgets nothing but the research that runs.
      if (state.scenario?.objectives == null) return tr('buildingDemolish:lastLibrary');
      return state.researchOf(b.ownerID).active.isEmpty ? null : tr('buildingDemolish:researchLost');
    }
    if (b.type == BuildingType.university && state.researchOf(b.ownerID).busy(b.id)) {
      return tr('buildingDemolish:researchLost');
    }
    return null;
  }

  /// Asks whether [b] should be torn down; true when the player confirms.
  static Future<bool> ask(BuildContext context, GameState state, Building b) async {
    final spec = BuildingSpecs.of(b.type);
    final warn = warning(state, b);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('demolish-dialog'),
        title: Text(context.t('demolishConfirm:title', args: {'name': b.type.nameIn(context)})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t('demolishConfirm:removed', args: {'emoji': spec.emoji, 'name': b.type.nameIn(context), 'level': b.level})),
            if (warn != null) ...[
              const SizedBox(height: 8),
              Text(warn,
                  key: const ValueKey('demolish-warning'),
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const ValueKey('demolish-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.t('common:cancel')),
          ),
          FilledButton.icon(
            key: const ValueKey('demolish-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.delete_forever),
            label: Text(context.t('demolishConfirm:tearDown')),
          ),
        ],
      ),
    );
    return yes ?? false;
  }

  /// Asks for the building the selected architect [unitId] stands on and,
  /// when confirmed, calls [demolish].
  static Future<void> run(BuildContext context, GameState state, String? unitId, void Function() demolish) async {
    if (unitId == null) return;
    final b = BuildRules.buildingToDemolish(state, state.currentPlayerId, unitId);
    if (b == null) return;
    if (await ask(context, state, b)) demolish();
  }
}
