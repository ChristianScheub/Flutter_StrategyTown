// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/save_game_service.dart';
import '../../services/store/access.dart';
import '../../services/store/full_version.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/hud_window.dart';
import '../../ui3d/hud/scroll_hint.dart';

/// The smallest size of what one taps here and on the locks that lead here.
const fullVersionTouch = 48.0;

/// The sign of what only the full version has; a screen reader says so.
class FullVersionLock extends StatelessWidget {
  final double size;
  final Color color;
  const FullVersionLock({super.key, this.size = 18, this.color = HudStyle.gold});

  @override
  Widget build(BuildContext context) => Icon(Icons.lock_outline, size: size, color: color, semanticLabel: context.t('fullVersion:title'));
}

/// The one window that sells the full version. It opens only on a tap on something locked, and closing it leads back to
/// exactly where the player was.
class FullVersionWindow extends StatelessWidget {
  /// Opened for a saved game: says that the save stays.
  final bool savedGame;
  const FullVersionWindow({super.key, this.savedGame = false});

  /// Opens the window; true when the full version is owned once it is closed.
  static Future<bool> show(BuildContext context, {bool savedGame = false}) async {
    final version = FullVersion.instance;
    version.dismiss();
    if (version.value.price == null) version.loadPrice();
    await HudWindow.show(context, FullVersionWindow(savedGame: savedGame));
    version.dismiss();
    final owned = version.value.owned;
    if (owned && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.t('fullVersion:thanks'))));
    }
    return owned;
  }

  /// The way through every lock: true at once when [open] already, else after the window, if the player bought.
  static Future<bool> require(BuildContext context, bool Function(Access access) open) async {
    if (open(FullVersion.access)) return true;
    await show(context);
    return open(FullVersion.access);
  }

  /// [SaveGameService.loadGame], offering the full version for a save that needs it. Null as there; with
  /// [LoadProblem.needsFullVersion] the player has seen the window and nothing more is to be said.
  static Future<GameState?> loadSave(BuildContext context, String key,
      {Future<GameState?> Function(String key) read = SaveGameService.loadGame}) async {
    final state = await read(key);
    if (state != null || SaveGameService.lastLoadProblem != LoadProblem.needsFullVersion || !context.mounted) return state;
    if (!await show(context, savedGame: true)) return null;
    return read(key);
  }

  /// A window this low shows what is bought beside the buttons, so that the buttons stay in view.
  static bool _low(Size size) => size.height < 480 && size.width >= 600;

  @override
  Widget build(BuildContext context) => HudWindow(
        title: context.t('fullVersion:title'),
        icon: Icons.lock_open_outlined,
        maxWidth: _low(MediaQuery.sizeOf(context)) ? 760 : 480,
        buttonSize: fullVersionTouch,
        child: _Offer(savedGame: savedGame),
      );
}

class _Offer extends StatefulWidget {
  final bool savedGame;
  const _Offer({required this.savedGame});

  @override
  State<_Offer> createState() => _OfferState();
}

class _OfferState extends State<_Offer> {
  final _version = FullVersion.instance;

  @override
  void initState() {
    super.initState();
    _version.addListener(_changed);
  }

  @override
  void dispose() {
    _version.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    // Bought: the window has done its work.
    if (_version.value.owned && route != null && route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      setState(() {});
    }
  }

  Widget _point(String key) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check, size: 18, color: HudStyle.gold),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t('fullVersion:$key'), style: const TextStyle(fontSize: 15))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final state = _version.value;
    final price = state.price;
    final busy = state.step == PurchaseStep.working || state.step == PurchaseStep.pending;
    final note = switch (state.step) {
      PurchaseStep.working => 'working',
      PurchaseStep.pending => 'pending',
      PurchaseStep.unreachable => 'unreachable',
      PurchaseStep.failed => 'failed',
      PurchaseStep.nothingToRestore => 'nothingToRestore',
      PurchaseStep.idle || PurchaseStep.thanks => null,
    };
    const button = Size(88, fullVersionTouch);
    final info = <Widget>[
      if (widget.savedGame)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(context.t('fullVersion:savedGame'), key: const ValueKey('full-version-save'), style: const TextStyle(fontSize: 15)),
        ),
      Text(context.t('fullVersion:intro'), style: const TextStyle(fontSize: 16, color: HudStyle.gold, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      for (final key in const ['chapters', 'scenarios', 'freeGame', 'ownMaps']) _point(key),
      const SizedBox(height: 10),
      Text(context.t('fullVersion:noSubscription'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
    ];
    final actions = <Widget>[
      if (note != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(context.t('fullVersion:$note'), key: const ValueKey('full-version-note'), style: const TextStyle(fontSize: 14)),
          ),
        ),
      if (state.step == PurchaseStep.unreachable)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton(
            key: const ValueKey('full-version-retry'),
            style: OutlinedButton.styleFrom(minimumSize: button),
            onPressed: _version.loadPrice,
            child: Text(context.t('fullVersion:retry'), textAlign: TextAlign.center),
          ),
        ),
      FilledButton(
        key: const ValueKey('full-version-buy'),
        style: FilledButton.styleFrom(minimumSize: const Size(88, 52), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
        // The price is the store's; without one there is nothing to buy.
        onPressed: price == null || busy || state.step == PurchaseStep.unreachable ? null : _version.buy,
        child: Text(price == null ? context.t('fullVersion:buy') : context.t('fullVersion:buyFor', args: {'price': price}),
            textAlign: TextAlign.center),
      ),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 4, children: [
        TextButton(
          key: const ValueKey('full-version-restore'),
          style: TextButton.styleFrom(minimumSize: button),
          onPressed: state.step == PurchaseStep.working ? null : _version.restore,
          child: Text(context.t('fullVersion:restore')),
        ),
        TextButton(
          key: const ValueKey('full-version-later'),
          style: TextButton.styleFrom(minimumSize: button),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t('fullVersion:notNow')),
        ),
      ]),
    ];
    if (!FullVersionWindow._low(MediaQuery.sizeOf(context))) {
      return _column([...info, const SizedBox(height: 14), ...actions]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: _column(info)),
      Expanded(child: _column(actions)),
    ]);
  }

  /// With large text not everything fits: the sign says that more lies below.
  Widget _column(List<Widget> children) => ScrollHint(
        fill: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}
