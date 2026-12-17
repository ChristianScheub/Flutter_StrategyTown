// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/auto_harvest/send_build.dart';
import '../../services/autopilot/architect_runner.dart';
import '../../services/autopilot/architect_provider.dart';
import '../../services/autopilot/architect_settings.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// The place of a planned building is being picked on the map: the city, the
/// building and (when a line gets another place) its id.
class PlanSitePick {
  final String cityId;
  final BuildingType type;
  final int? jobId;
  const PlanSitePick(this.cityId, this.type, {this.jobId});
}

final planSitePickProvider = StateProvider<PlanSitePick?>((ref) => null);

/// The build plan of one city: the buildings the architects put up one after
/// another, where each goes, and what each waits for. The places show on the
/// map as see-through buildings.
class PlanWindow extends ConsumerStatefulWidget {
  final String cityId;
  const PlanWindow({super.key, required this.cityId});

  static Future<void> show(BuildContext context, String cityId) => HudWindow.show(context, PlanWindow(cityId: cityId));

  @override
  ConsumerState<PlanWindow> createState() => _PlanWindowState();
}

class _PlanWindowState extends ConsumerState<PlanWindow> {
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    // Opening the plan ends a pick of a place that was left open.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(planSitePickProvider.notifier).state = null;
    });
  }

  static String statusText(JobState s) => switch (s) {
        JobState.queued => 'Queued',
        JobState.noArchitect => 'Waiting for an architect',
        JobState.onTheWay => 'Architect on the way',
        JobState.waitingForResources => 'Waiting for resources',
        JobState.noSite => 'No place found',
        JobState.blocked => 'Cannot be built there',
      };

  static Color statusColor(JobState s) => switch (s) {
        JobState.onTheWay => HudStyle.good,
        JobState.noSite || JobState.blocked => HudStyle.bad,
        JobState.waitingForResources || JobState.noArchitect => HudStyle.gold,
        JobState.queued => HudStyle.muted,
      };

  /// What an architect can build in this city now (researched), cheapest first.
  static List<BuildingType> addable(GameState state, String me) => [
        for (final t in BuildRules.unitBuildableTypes)
          if (ResearchRules.canBuild(state, me, t)) t,
      ];

  void _pickOnMap(BuildingType type, {int? jobId}) {
    ref.read(planSitePickProvider.notifier).state = PlanSitePick(widget.cityId, type, jobId: jobId);
    Navigator.of(context).pop();
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 4),
          content: Text('Tap a city tile with a hammer: the ${SendBuild.nameOf(type)} goes there.')));
  }

  @override
  Widget build(BuildContext context) {
    final runner = ref.watch(architectAutopilotProvider);
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final area = CityArea.of(state);
    final name = area.nameOf(widget.cityId);
    final jobs = runner.jobsOf(widget.cityId);
    final on = runner.settings.enabled;

    Widget row(BuildJob job, int index) {
      final s = runner.stateOf(state, widget.cityId, job);
      final cost = ResearchRules.buildCost(state, me, job.type);
      return HudCard(
        key: ValueKey('planJob-${job.id}'),
        accent: statusColor(s),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                SendBuild.nameOf(job.type) +
                    (job.site == null ? '' : ' · (${job.site!.x}, ${job.site!.y})${job.chosen ? '' : ' auto'}'),
                style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            Text(statusText(s), style: TextStyle(color: statusColor(s), fontSize: 12.5)),
          ]),
          const SizedBox(height: 4),
          Text(costText(cost) + (job.source == 'player' ? '' : ' · ${job.source}'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _iconButton(ValueKey('planUp-${job.id}'), Icons.arrow_upward, 'Earlier',
                index == 0 ? null : () => runner.move(widget.cityId, job.id, by: -1)),
            _iconButton(ValueKey('planDown-${job.id}'), Icons.arrow_downward, 'Later',
                index == jobs.length - 1 ? null : () => runner.move(widget.cityId, job.id, by: 1)),
            _iconButton(ValueKey('planPlace-${job.id}'), Icons.place_outlined, 'Choose another place',
                () => _pickOnMap(job.type, jobId: job.id)),
            _iconButton(ValueKey('planRemove-${job.id}'), Icons.delete_outline, 'Remove',
                () => runner.remove(widget.cityId, job.id)),
          ]),
        ]),
      );
    }

    return HudWindow(
      title: 'Build plan · $name',
      icon: Icons.architecture,
      child: ListView(
        key: const ValueKey('planWindow'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          if (!on)
            HudCard(
              accent: HudStyle.gold,
              child: const Text(
                'The architect autopilot is off: the plan is kept, but nothing is built by itself. '
                'Switch it on under Autopilot → Architects.',
                style: TextStyle(color: HudStyle.text, fontSize: 13),
              ),
            ),
          Row(children: [
            const Expanded(
              child: Text('Build', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
            HudPill(
              key: const ValueKey('planAdd'),
              label: _adding ? 'Done' : 'Add job',
              selected: _adding,
              onTap: () => setState(() => _adding = !_adding),
            ),
          ]),
          const SizedBox(height: 8),
          if (_adding) ...[
            for (final type in addable(state, me))
              HudCard(
                key: ValueKey('planType-${type.name}'),
                accent: HudStyle.rim,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(SendBuild.nameOf(type), style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
                  Text(costText(ResearchRules.buildCost(state, me, type)),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    HudPill(
                      key: ValueKey('planAuto-${type.name}'),
                      label: 'Auto place',
                      selected: false,
                      onTap: () {
                        runner.add(widget.cityId, type);
                        setState(() => _adding = false);
                      },
                    ),
                    HudPill(
                      key: ValueKey('planMap-${type.name}'),
                      label: 'Pick on map',
                      selected: false,
                      onTap: () => _pickOnMap(type),
                    ),
                  ]),
                ]),
              ),
          ] else if (jobs.isEmpty)
            const Text(
              'Nothing planned. Add a job: it is built by a free architect, in the order of this list, '
              'when you can pay for it. You can let the architect pick a place or choose it on the map; planned '
              'buildings show see-through on the map.',
              style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
            )
          else
            for (var i = 0; i < jobs.length; i++) row(jobs[i], i),
        ],
      ),
    );
  }

  Widget _iconButton(Key key, IconData icon, String tip, VoidCallback? onTap) => IconButton(
        key: key,
        tooltip: tip,
        constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
        icon: Icon(icon, size: 20),
        onPressed: onTap,
      );

  /// "60 stone, 30 wood" for a cost.
  static String costText(Map<ResourceType, int> cost) =>
      cost.entries.where((e) => e.value > 0).map((e) => '${shortCost(e.value)} ${e.key.name}').join(', ');
}
