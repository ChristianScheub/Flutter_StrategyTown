// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_travel_service.dart';
import '../ui3d/hud/hud_style.dart';
import 'founding_view.dart';
import 'travel_button.dart';

/// "Go to nearest site" for a selected settler in a game with a city gap:
/// sends it to the nearest tile where a city may be founded, like "Send
/// to…" does. Only offered where the settler cannot found a city on its own
/// tile (see [FoundingView.of]).
class FoundingGoButton extends ConsumerWidget {
  final GameState gameState;

  /// The game as the player knows it (with fog of war: what it has seen).
  final GameState known;
  final Unit unit;

  const FoundingGoButton({super.key, required this.gameState, required this.known, required this.unit});

  /// Whether the button is offered for [unit]: a settler that is in a zone
  /// where no city may be founded.
  static bool offeredFor(GameState state, GameState known, Unit unit) {
    final v = FoundingView.of(state, known, unit);
    return v != null &&
        v.tooClose(unit.position) != null &&
        TravelButton.offeredFor(state, unit);
  }

  /// The nearest tile this settler can walk to and found a city on, or null.
  static Position? nearestSite(GameState state, GameState known, Unit unit) => FoundingView.nearestSite(known, unit.position,
      accept: (p) => AutoTravelService.check(state, unit, p) == null);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sideways on a phone the button shares its line with the tiles: the short name, at a very large text size only
    // the icon. A screen reader says the whole name either way.
    final size = MediaQuery.sizeOf(context);
    final sideways = size.height < 560 && size.width >= 600;
    final full = context.t('foundingGoButton:label');
    final iconOnly = sideways && MediaQuery.textScalerOf(context).scale(12) > 12 * 1.3 + 0.01;
    return ActionChip(
      key: const ValueKey('founding-go'),
      avatar: iconOnly ? null : const Icon(Icons.near_me_rounded, size: 18),
      label: iconOnly
          ? Icon(Icons.near_me_rounded, size: 24, semanticLabel: full)
          : Text(sideways ? context.t('foundingGoButton:short') : full, semanticsLabel: full),
      tooltip: iconOnly ? full : HudStyle.hoverTip(context, context.t('foundingGoButton:tip')),
      onPressed: () {
        final site = nearestSite(gameState, known, unit);
        final messenger = ScaffoldMessenger.maybeOf(context)?..hideCurrentSnackBar();
        if (site == null) {
          messenger?.showSnackBar(SnackBar(content: Text(context.t('foundingGoButton:noSite'))));
          return;
        }
        final text = TravelButton.sendTo(ref.read(autoHarvestProvider), ref.read(gameStateProvider), unit.id, site);
        if (text != null) messenger?.showSnackBar(SnackBar(content: Text(text)));
      },
    );
  }
}
