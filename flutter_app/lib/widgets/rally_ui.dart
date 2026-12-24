// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../l10n/engine_texts.dart';
import '../services/auto_harvest/auto_harvest_provider.dart';
import '../services/auto_harvest/auto_harvest_runner.dart';
import '../services/autopilot/hub_provider.dart';
import '../services/autopilot/hub_settings.dart';
import '../services/rally/rally_provider.dart';
import '../services/rally/rally_runner.dart';
import '../ui3d/hud/hud_style.dart';

/// The name a building goes by in the rally texts (a city centre: its city's).
String rallyName(BuildContext context, GameState state, Building b) =>
    b is CityCenter ? CityArea.of(state).nameOf(b.id) : b.type.nameIn(context);

/// The units of [buildingId] still on their way.
List<String> rallyWalkers(AutoHarvestRunner harvest, String buildingId) => [
      for (final e in harvest.orders.entries)
        if (e.value.rallyFrom == buildingId) e.key,
    ];

/// Units on their way follow the point of their building, where it has one.
void _redirect(AutoHarvestRunner harvest, RallyRunner rally, Iterable<String> buildingIds) {
  for (final buildingId in buildingIds) {
    final to = rally.pointOf(buildingId);
    if (to == null) continue;
    for (final id in rallyWalkers(harvest, buildingId)) {
      harvest.redirectRally(id, to, buildingId);
    }
  }
}

String rallyRefusalText(BuildContext context, RallyRefusal why) => context.t('rally:${why.name}');

/// Sets the point of [buildingId]; units on their way follow. A note says so, with "Undo".
void setRallyPoint(BuildContext context, WidgetRef ref, String buildingId, Position at, {bool wholeCity = false}) {
  final rally = ref.read(rallyProvider);
  final harvest = ref.read(autoHarvestProvider);
  final before = rally.set(buildingId, at, wholeCity: wholeCity);
  if (before == null || before.isEmpty) return;
  _redirect(harvest, rally, before.keys);
  _undoable(context, context.t('rally:setDone'), () {
    rally.revert(before);
    _redirect(harvest, rally, before.keys);
  });
}

void _undoable(BuildContext context, String text, VoidCallback undo) {
  final label = context.t('rally:undo');
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(seconds: 5),
      content: Text(text),
      action: SnackBarAction(label: label, onPressed: undo),
    ));
}

ButtonStyle _small(BuildContext context) => OutlinedButton.styleFrom(
    minimumSize: const Size(HudStyle.touch, HudStyle.touch), padding: const EdgeInsets.symmetric(horizontal: 10));

/// The flag beside the info line of an own building that trains units: without a point a tap picks one, with a point it opens
/// what can be done with it. It takes no height of its own, so the card's actions stay in view on a small phone.
class RallyButton extends ConsumerWidget {
  final GameState state;
  final Building building;

  const RallyButton({super.key, required this.state, required this.building});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final point = ref.watch(rallyProvider).pointOf(building.id);
    final away = point == null ? 0 : building.position.manhattanDistance(point);
    final label = point == null ? context.t('rally:short') : context.t('rally:tiles', count: away);
    return Padding(
      padding: const EdgeInsets.only(left: 6, right: 6),
      child: Tooltip(
        message: point == null ? context.t('rally:title') : context.t('rally:atDistance', count: away),
        child: OutlinedButton(
          key: ValueKey(point == null ? 'rallySet' : 'rallyOpen'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(56, HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            backgroundColor: point == null ? null : const Color(0x33E3C27E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => point == null
              ? ref.read(rallyPickProvider.notifier).state = RallyPick(building.id)
              : showRallyMenu(context, ref, state, building),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(point == null ? Icons.outlined_flag_rounded : Icons.flag_rounded, size: 20, color: HudStyle.gold),
            // (the words stay small: the flag says it, and the card must not grow)
            Text(label,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(color: HudStyle.text, fontSize: 11, fontWeight: FontWeight.w700, height: 1.1)),
          ]),
        ),
      ),
    );
  }
}

/// What can be done with the point of [building].
void showRallyMenu(BuildContext context, WidgetRef ref, GameState state, Building building) {
  final rally = ref.read(rallyProvider);
  final point = rally.pointOf(building.id);
  if (point == null) return;
  final resting = ref.read(autopilotHubProvider).settings.mode == ControlMode.full;
  final city = CityArea.of(state).cityAt(building.position);
  final differ = RallyRunner.siblings(state, building).any((b) => rally.pointOf(b.id) != null && rally.pointOf(b.id) != point);
  final sub = resting
      ? context.t('rally:resting')
      : differ && city != null
          ? context.t('rally:differ', args: {'city': CityArea.of(state).nameOf(city.id)})
          : context.t(RallyRunner.isNaval(building) ? 'rally:sailThere' : 'rally:walkThere');
  final away = building.position.manhattanDistance(point);
  // (the window closes first; what follows works with the screen's own context)
  void choose(BuildContext sheet, void Function() then) {
    Navigator.pop(sheet);
    then();
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HudStyle.panelSolid,
    builder: (sheet) => HudStyle.themed(
      sheet,
      SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('rallyMenu'),
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('rally:atDistance', count: away),
                style: const TextStyle(color: HudStyle.text, fontSize: 17, fontWeight: FontWeight.w700)),
            Text(sub, style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
            const SizedBox(height: 12),
            if (differ) ...[
              FilledButton(
                  key: const ValueKey('rallyForAll'),
                  onPressed: () => choose(sheet, () => setRallyPoint(context, ref, building.id, point, wholeCity: true)),
                  child: Text(context.t('rally:useForAll'))),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
                key: const ValueKey('rallyMove'),
                onPressed: () => choose(sheet, () => ref.read(rallyPickProvider.notifier).state = RallyPick(building.id)),
                child: Text(context.t('rally:move'))),
            const SizedBox(height: 8),
            OutlinedButton(
                key: const ValueKey('rallyRemove'),
                style: _small(sheet).copyWith(foregroundColor: const WidgetStatePropertyAll(HudStyle.bad)),
                onPressed: () => choose(sheet, () => removeRallyPoint(context, ref, state, building)),
                child: Text(context.t('rally:remove'))),
            const SizedBox(height: 8),
            TextButton.icon(
                key: const ValueKey('rallyHelp'),
                onPressed: () => choose(sheet, () => showRallyHelp(context)),
                icon: const Icon(Icons.help_outline_rounded),
                label: Text(context.t('rally:how'))),
          ]),
        ),
      ),
    ),
  );
}

/// Removes the point of [building]: with units on their way it asks what becomes of them, else it can be undone.
Future<void> removeRallyPoint(BuildContext context, WidgetRef ref, GameState state, Building building) async {
  final rally = ref.read(rallyProvider);
  final harvest = ref.read(autoHarvestProvider);
  final point = rally.pointOf(building.id);
  if (point == null) return;
  final walkers = rallyWalkers(harvest, building.id);
  if (walkers.isEmpty) {
    final removed = context.t('rally:removed', args: {'name': rallyName(context, state, building)});
    final before = rally.remove(building.id);
    _undoable(context, removed, () => rally.revert(before));
    return;
  }
  final stop = await showDialog<bool>(
    context: context,
    builder: (context) => HudStyle.themed(
      context,
      SimpleDialog(
        key: const ValueKey('rallyRemoveDialog'),
        title: Text(context.t('rally:removeTitle')),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          Text(context.t('rally:stillWalking', count: walkers.length)),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('rally:letArrive'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t('rally:stopThere'))),
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('rally:keep'))),
        ],
      ),
    ),
  );
  if (stop == null) return;
  rally.remove(building.id);
  if (stop) harvest.endRally(walkers);
}

/// The rules, behind the "?" of the rally line.
void showRallyHelp(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HudStyle.panelSolid,
      builder: (context) => HudStyle.themed(
        context,
        SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey('rallyHelpSheet'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(context.t('rally:how'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 17, fontWeight: FontWeight.w700)),
              for (final (icon, title, text) in [
                (Icons.school_rounded, context.t('rally:helpNewTitle'), context.t('rally:helpNew')),
                (Icons.pan_tool_rounded, context.t('rally:helpManualTitle'), context.t('rally:helpManual')),
                (Icons.flag_rounded, context.t('rally:helpFlagTitle'), context.t('rally:helpFlag')),
                (Icons.smart_toy_rounded, context.t('rally:helpOwnTitle'), context.t('rally:helpOwn')),
                (Icons.flight_rounded, context.t('rally:helpBaseTitle'), context.t('rally:helpBase')),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(icon, color: HudStyle.gold),
                  title: Text(title, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
                  subtitle: Text(text, style: const TextStyle(color: HudStyle.muted)),
                ),
            ]),
          ),
        ),
      ),
    );

/// The card at the bottom while the player picks a tile for a rally point.
class RallyPickCard extends ConsumerWidget {
  final GameState state;
  final Building building;
  final RallyPick pick;

  /// The turns a unit needs to the chosen tile (null: none chosen, or not known).
  final int? turns;

  const RallyPickCard({super.key, required this.state, required this.building, required this.pick, this.turns});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(rallyPickProvider.notifier);
    final city = CityArea.of(state).cityAt(building.position);
    final at = pick.at;
    final away = at == null ? 0 : building.position.manhattanDistance(at);
    // Low, so that the map stays free: the title, what is chosen and the buttons, in one row where it is wide enough.
    final words = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.t('rally:pickTitle', args: {'name': rallyName(context, state, building)}),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700)),
      Text(
          at == null || turns == null
              ? context.t('rally:pickHint')
              : context.t('rally:pickChosen', count: away, args: {'turns': context.t('rally:turns', count: turns!)}),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
    ]);
    final help = IconButton(
      key: const ValueKey('rallyPickHelp'),
      tooltip: context.t('rally:how'),
      onPressed: () => showRallyHelp(context),
      icon: const Icon(Icons.help_outline_rounded, color: HudStyle.muted),
    );
    final buttons = <Widget>[
      if (city != null && RallyRunner.siblings(state, building).isNotEmpty)
        FilterChip(
          key: const ValueKey('rallyWholeCity'),
          selected: pick.wholeCity,
          onSelected: (v) => ctl.state = pick.copyWith(wholeCity: v),
          // (a tick box, so that it reads as a switch and not as an action)
          showCheckmark: false,
          avatar: Icon(pick.wholeCity ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              size: 18, color: HudStyle.gold),
          label: Text(context.t('rally:wholeCity')),
        ),
      OutlinedButton(
          key: const ValueKey('rallyCancel'),
          style: _small(context),
          onPressed: () => ctl.state = null,
          child: Text(context.t('rally:cancel'))),
      FilledButton(
        key: const ValueKey('rallySetHere'),
        onPressed: at == null
            ? null
            : () {
                setRallyPoint(context, ref, building.id, at, wholeCity: pick.wholeCity);
                ctl.state = null;
              },
        child: Text(context.t('rally:setHere')),
      ),
    ];
    return Container(
      key: const ValueKey('rallyPickCard'),
      decoration: HudStyle.box(color: HudStyle.panelSolid).copyWith(border: Border.all(color: HudStyle.gold, width: 1.5)),
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 6),
      // (the ink of the chip needs a surface of its own inside the painted card)
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(builder: (context, box) {
          // (larger text needs more room for one row)
          final wide = box.maxWidth >= 600 * MediaQuery.textScalerOf(context).scale(10) / 10;
          final row = Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: buttons);
          final card = wide
              // (one row: the words take what the buttons leave)
              ? Row(children: [
                  Expanded(child: words),
                  for (final button in buttons) ...[const SizedBox(width: 8), button],
                  help,
                ])
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [Expanded(child: words), help]),
                  row,
                ]);
          return SingleChildScrollView(child: card);
        }),
      ),
    );
  }
}

/// On the card of a unit that waits at its rally point.
class RallyWaitingBanner extends ConsumerWidget {
  final Unit unit;

  const RallyWaitingBanner({super.key, required this.unit});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        key: const ValueKey('rallyWaiting'),
        margin: const EdgeInsets.only(bottom: 8, right: 6),
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        decoration: BoxDecoration(
            color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
        child: Row(children: [
          const Icon(Icons.flag_rounded, size: 18, color: HudStyle.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(context.t('rally:waiting'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700)),
              Text(context.t('rally:waitingSub'), style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
            ]),
          ),
          OutlinedButton(
            key: const ValueKey('rallyRelease'),
            style: _small(context),
            onPressed: () => ref.read(autoHarvestProvider).endRally([unit.id]),
            child: Text(context.t('rally:release')),
          ),
        ]),
      );
}
