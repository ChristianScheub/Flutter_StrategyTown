import 'dart:math';

import 'package:game_core/game_core.dart';

import 'hub_settings.dart';

/// The price of the next purchase of an area that saves up for it.
class SavingTarget {
  /// What it is for, as the player reads it ("Mathematics", "Knight in Riverford").
  final String name;
  final Map<ResourceType, int> cost;
  const SavingTarget(this.name, this.cost);
}

/// What the saving areas keep back. An area that saves up keeps the price of its next purchase from the areas below it in the
/// money order. Only the autopilot looks at this: the player's own clicks and orders are never held back.
class Savings {
  Savings({required this.settings, required this.targets});

  final HubSettings Function() settings;

  /// The next purchase of each area that spends money; null when it is off or has nothing to buy.
  final Map<AutopilotArea, SavingTarget? Function(GameState state, String me)> targets;

  SavingTarget? targetOf(AutopilotArea area, GameState state, String me) => targets[area]?.call(state, me);

  /// What the saving areas ranked above [area] keep from it.
  Map<ResourceType, int> heldFrom(AutopilotArea area, GameState state, String me) {
    final s = settings();
    final rank = s.rankOf(area);
    if (s.areasPaused || s.saving.isEmpty || rank < 0) return const {};
    final held = <ResourceType, int>{};
    for (final above in s.order.take(rank)) {
      if (!s.saving.contains(above)) continue;
      for (final e in targetOf(above, state, me)?.cost.entries ?? const <MapEntry<ResourceType, int>>[]) {
        held[e.key] = (held[e.key] ?? 0) + e.value;
      }
    }
    return held;
  }

  /// [stock] less [held], never below nothing.
  static ResourcesCollection without(ResourcesCollection stock, Map<ResourceType, int> held) => held.isEmpty
      ? stock
      : stock.subtractMultiple({for (final e in held.entries) e.key: min(e.value, stock.getAmount(e.key))});

  /// [state] as an area sees it that may not touch [held] of [player]'s store.
  static GameState stateWithout(GameState state, String player, Map<ResourceType, int> held) =>
      held.isEmpty ? state : state.updatePlayerResources(player, without(state.getPlayerResources(player), held));
}
