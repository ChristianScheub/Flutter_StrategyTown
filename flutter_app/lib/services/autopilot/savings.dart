import 'dart:math';

import 'package:game_core/game_core.dart';

import 'hub_settings.dart';

/// The price of the next purchase of an area that saves up for it.
class SavingTarget {
  /// What it is for, as the player reads it ("Mathematics", "Knight in Riverford").
  final String name;
  final Map<ResourceType, int> cost;

  /// The share of the store (percent) the area leaves alone when it buys. It has to be kept for the area as well, or the
  /// areas below spend the store down to the bare price and the purchase never happens.
  final int reserve;
  const SavingTarget(this.name, this.cost, {this.reserve = 0});
}

/// What the saving areas keep back. An area that saves up keeps the price of its next purchase from the areas below it in the
/// money order. Only the autopilot looks at this: the player's own clicks and orders are never held back.
class Savings {
  Savings({required this.settings, required this.targets, this.first});

  final HubSettings Function() settings;

  /// Kept from every area whatever the money order says: the price of a new capital while a countdown runs.
  final Map<ResourceType, int> Function(GameState state, String me)? first;

  Map<ResourceType, int> firstOf(GameState state, String me) => first?.call(state, me) ?? const {};

  /// The next purchase of each area that spends money; null when it is off or has nothing to buy.
  final Map<AutopilotArea, SavingTarget? Function(GameState state, String me)> targets;

  SavingTarget? targetOf(AutopilotArea area, GameState state, String me) => targets[area]?.call(state, me);

  /// What the saving areas ranked above [area] keep from it.
  Map<ResourceType, int> heldFrom(AutopilotArea area, GameState state, String me) {
    final above = _heldBy(settings().rankOf(area), state, me), before = firstOf(state, me);
    if (before.isEmpty) return above;
    return {
      ...above,
      for (final e in before.entries) e.key: (above[e.key] ?? 0) + e.value,
    };
  }

  /// What the saving [area] needs out of the store that is left to it before it can buy: the price of its next purchase and,
  /// on top, its own reserve.
  Map<ResourceType, int> needOf(AutopilotArea area, GameState state, String me) {
    final rank = settings().rankOf(area);
    final above = _heldBy(rank, state, me), withIt = _heldBy(rank + 1, state, me);
    return {
      for (final e in targetOf(area, state, me)?.cost.entries ?? const <MapEntry<ResourceType, int>>[])
        if (e.value > 0 && withIt[e.key] != null) e.key: withIt[e.key]! - (above[e.key] ?? 0),
    };
  }

  /// The store the first [count] areas of the order keep back together: each saving area adds its price to what is held above
  /// it, and, where it leaves a share of the store alone, enough for that share too.
  Map<ResourceType, int> _heldBy(int count, GameState state, String me) {
    final s = settings();
    if (s.areasPaused || s.saving.isEmpty || count <= 0) return const {};
    final held = <ResourceType, int>{};
    for (final area in s.order.take(count)) {
      if (!s.saving.contains(area)) continue;
      final target = targetOf(area, state, me);
      if (target == null) continue;
      final open = 100 - target.reserve;
      for (final e in target.cost.entries) {
        if (e.value <= 0) continue;
        held[e.key] = (((held[e.key] ?? 0) + e.value) * 100 + open - 1) ~/ open;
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
