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

/// The units still on their way to [point]; none when another building shares the point (they may be that one's).
List<String> rallyWalkers(AutoHarvestRunner harvest, RallyRunner rally, Position point, String buildingId) =>
    rally.points.entries.any((e) => e.key != buildingId && e.value == point)
        ? const []
        : [
            for (final e in harvest.orders.entries)
              if (e.value.rally && e.value.destination == point) e.key,
          ];

String rallyRefusalText(BuildContext context, RallyRefusal why) => context.t('rally:${why.name}');

/// Sets the point of [buildingId]; units on their way to its old point follow. Returns the points as before, or null.
Map<String, Position>? setRallyPoint(WidgetRef ref, String buildingId, Position at, {bool wholeCity = false}) {
  final rally = ref.read(rallyProvider);
  final harvest = ref.read(autoHarvestProvider);
  final old = rally.pointOf(buildingId);
  final followers = old == null || old == at ? const <String>[] : rallyWalkers(harvest, rally, old, buildingId);
  final before = rally.set(buildingId, at, wholeCity: wholeCity);
  if (before == null) return null;
  harvest.endRally(followers);
  for (final id in followers) {
    harvest.sendToRally(id, at);
  }
  return before;
}

ButtonStyle _small(BuildContext context) => OutlinedButton.styleFrom(
    minimumSize: const Size(HudStyle.touch, HudStyle.touch), padding: const EdgeInsets.symmetric(horizontal: 10));

/// The rally point line of the card of an own building that trains units.
class RallyRow extends ConsumerWidget {
  final GameState state;
  final Building building;

  const RallyRow({super.key, required this.state, required this.building});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rally = ref.watch(rallyProvider);
    final resting = ref.watch(autopilotHubProvider).settings.mode == ControlMode.full;
    final point = rally.pointOf(building.id);
    final city = CityArea.of(state).cityAt(building.position);
    final differ = point != null &&
        RallyRunner.siblings(state, building).any((b) => rally.pointOf(b.id) != null && rally.pointOf(b.id) != point);
    final away = point == null ? 0 : building.position.manhattanDistance(point);
    final title = point == null ? context.t('rally:title') : context.t('rally:atDistance', count: away);
    final String sub;
    if (resting) {
      sub = context.t('rally:resting');
    } else if (point == null) {
      sub = context.t('rally:none');
    } else if (differ && city != null) {
      sub = context.t('rally:differ', args: {'city': CityArea.of(state).nameOf(city.id)});
    } else {
      sub = context.t(RallyRunner.isNaval(building) ? 'rally:sailThere' : 'rally:walkThere');
    }
    void pick() => ref.read(rallyPickProvider.notifier).state = RallyPick(building.id);
    final buttons = <Widget>[
      if (point == null)
        OutlinedButton.icon(
          key: const ValueKey('rallySet'),
          style: _small(context),
          onPressed: pick,
          icon: const Icon(Icons.add, size: 18),
          label: Text(context.t('rally:set')),
        )
      else ...[
        if (differ)
          OutlinedButton(
            key: const ValueKey('rallyForAll'),
            style: _small(context),
            onPressed: () => setRallyPoint(ref, building.id, point, wholeCity: true),
            child: Text(context.t('rally:useForAll')),
          ),
        OutlinedButton(key: const ValueKey('rallyMove'), style: _small(context), onPressed: pick, child: Text(context.t('rally:move'))),
        IconButton(
          key: const ValueKey('rallyRemove'),
          tooltip: context.t('rally:remove'),
          onPressed: () => removeRallyPoint(context, ref, state, building),
          icon: const Icon(Icons.close, color: HudStyle.bad),
        ),
      ],
      IconButton(
        key: const ValueKey('rallyHelp'),
        tooltip: context.t('rally:how'),
        onPressed: () => showRallyHelp(context),
        icon: const Icon(Icons.help_outline_rounded, color: HudStyle.muted),
      ),
    ];
    return Container(
      key: const ValueKey('rallyRow'),
      margin: const EdgeInsets.only(top: 8, right: 6),
      padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
      decoration: BoxDecoration(
          color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
      // The text takes the width there is; with large text on a narrow phone the buttons go to a second line.
      child: LayoutBuilder(builder: (context, box) {
        final text = Row(children: [
          const Icon(Icons.flag_rounded, size: 18, color: HudStyle.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700)),
              Text(sub, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
            ]),
          ),
        ]);
        // (a button with words is about 80 wide, an icon button 48)
        final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
        final words = buttons.where((w) => w is! IconButton).length;
        final narrow = box.maxWidth < (140 + 76 * words) * scale + 48 * (buttons.length - words);
        return narrow
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                text,
                Wrap(alignment: WrapAlignment.end, spacing: 4, children: buttons),
              ])
            : Row(children: [Expanded(child: text), ...buttons]);
      }),
    );
  }
}

/// Removes the point of [building]: with units on their way it asks what becomes of them, else it can be undone.
Future<void> removeRallyPoint(BuildContext context, WidgetRef ref, GameState state, Building building) async {
  final rally = ref.read(rallyProvider);
  final harvest = ref.read(autoHarvestProvider);
  final point = rally.pointOf(building.id);
  if (point == null) return;
  final walkers = rallyWalkers(harvest, rally, point, building.id);
  final messenger = ScaffoldMessenger.of(context);
  if (walkers.isEmpty) {
    final removed = context.t('rally:removed', args: {'name': rallyName(context, state, building)});
    final undo = context.t('rally:undo');
    final before = rally.remove(building.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(removed),
        action: SnackBarAction(label: undo, onPressed: () => rally.restorePoints(before)),
      ));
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
    return Container(
      key: const ValueKey('rallyPickCard'),
      decoration: HudStyle.box(color: HudStyle.panelSolid).copyWith(border: Border.all(color: HudStyle.gold, width: 1.5)),
      padding: const EdgeInsets.all(12),
      // (the ink of the tick box needs a surface of its own inside the painted card)
      child: Material(
        type: MaterialType.transparency,
        child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t('rally:pickTitle', args: {'name': rallyName(context, state, building)}),
              style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
          Text(
              at == null || turns == null
                  ? context.t('rally:pickHint')
                  : context.t('rally:pickChosen', count: away, args: {'turns': context.t('rally:turns', count: turns!)}),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          if (city != null && RallyRunner.siblings(state, building).isNotEmpty)
            CheckboxListTile(
              key: const ValueKey('rallyWholeCity'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: pick.wholeCity,
              onChanged: (v) => ctl.state = pick.copyWith(wholeCity: v ?? false),
              title: Text(context.t('rally:wholeCity', args: {'city': CityArea.of(state).nameOf(city.id)}),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13)),
            )
          else
            const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    key: const ValueKey('rallyCancel'), onPressed: () => ctl.state = null, child: Text(context.t('rally:cancel')))),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const ValueKey('rallySetHere'),
                onPressed: at == null
                    ? null
                    : () {
                        setRallyPoint(ref, building.id, at, wholeCity: pick.wholeCity);
                        ctl.state = null;
                      },
                child: Text(context.t('rally:setHere')),
              ),
            ),
          ]),
        ]),
        ),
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
