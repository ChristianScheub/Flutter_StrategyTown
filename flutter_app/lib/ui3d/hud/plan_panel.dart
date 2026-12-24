// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/autopilot/architect_runner.dart';
import '../../services/autopilot/architect_provider.dart';
import '../../services/autopilot/architect_settings.dart';
import '../../services/autopilot/training_provider.dart';
import '../../services/autopilot/training_runner.dart';
import '../../services/autopilot/training_settings.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import 'city_template_window.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import '../../l10n/engine_texts.dart';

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
  bool _addingUnit = false;

  @override
  void initState() {
    super.initState();
    // Opening the plan ends a pick of a place that was left open.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(planSitePickProvider.notifier).state = null;
    });
  }

  static String statusText(BuildContext context, JobState s) => switch (s) {
        JobState.queued => context.t('planPanel:statusQueued'),
        JobState.noArchitect => context.t('planPanel:statusNoArchitect'),
        JobState.onTheWay => context.t('planPanel:statusOnTheWay'),
        JobState.waitingForResources => context.t('planPanel:statusWaiting'),
        JobState.noSite => context.t('planPanel:statusNoSite'),
        JobState.blocked => context.t('planPanel:statusBlocked'),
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
          content: Text(context.t('planPanel:tapCityTile', args: {'name': type.nameIn(context)}))));
  }

  @override
  Widget build(BuildContext context) {
    final runner = ref.watch(architectAutopilotProvider);
    final train = ref.watch(trainingAutopilotProvider);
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
                job.type.nameIn(context),
                style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
            Text(statusText(context, s), style: TextStyle(color: statusColor(s), fontSize: 12.5)),
          ]),
          const SizedBox(height: 4),
          costLine(state, me, cost,
              prefix: [
                if (job.site != null) '(${job.site!.x}, ${job.site!.y})${job.chosen ? '' : context.t('planPanel:auto')}',
                if (job.source != 'player')
                  job.source == ArchitectRunner.researchSource ? context.t('planPanel:sourceResearch') : job.source,
              ].join(' · ')),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _iconButton(ValueKey('planUp-${job.id}'), Icons.arrow_upward, context.t('planPanel:earlier'),
                index == 0 ? null : () => runner.move(widget.cityId, job.id, by: -1)),
            _iconButton(ValueKey('planDown-${job.id}'), Icons.arrow_downward, context.t('planPanel:later'),
                index == jobs.length - 1 ? null : () => runner.move(widget.cityId, job.id, by: 1)),
            _iconButton(ValueKey('planPlace-${job.id}'), Icons.place_outlined, context.t('planPanel:choosePlace'),
                () => _pickOnMap(job.type, jobId: job.id)),
            _iconButton(ValueKey('planRemove-${job.id}'), Icons.delete_outline, context.t('planPanel:remove'),
                () => runner.remove(widget.cityId, job.id)),
          ]),
        ]),
      );
    }


    List<Widget> trainSection() {
      final lines = train.linesOf(widget.cityId);
      final rule = train.ruleOf(widget.cityId);
      final next = [for (final st in train.plan(state, me)) if (st.cityId == widget.cityId) st];
      final total = <ResourceType, int>{};
      for (final st in next) {
        for (final e in st.cost.entries) {
          total[e.key] = (total[e.key] ?? 0) + e.value;
        }
      }
      return [
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Text(context.t('planPanel:train'), style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ]),
        const SizedBox(height: 8),
        if (!train.enabled)
          HudCard(
            accent: HudStyle.gold,
            child: Row(children: [
              Expanded(
                child: Text(context.t('planPanel:trainingOff'),
                    style: TextStyle(color: HudStyle.text, fontSize: 13)),
              ),
              HudPill(
                key: const ValueKey('planTurnOnTraining'),
                label: context.t('planPanel:turnOn'),
                selected: false,
                onTap: () => train.setEnabled(true),
              ),
            ]),
          ),
        if (_addingUnit) ...[
          for (final (type, building) in TrainingRunner.trainable(state, me, widget.cityId))
            HudCard(
              key: ValueKey('trainType-${type.name}'),
              accent: HudStyle.rim,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${type.nameIn(context)} · ${building.type.nameIn(context)}',
                    style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
                costLine(state, me, ResearchRules.trainingCost(state, me, building as UnitTrainer, type)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in const [1, 3, 5])
                    HudPill(
                      key: ValueKey('trainCount-${type.name}-$n'),
                      label: '$n ×',
                      selected: false,
                      onTap: () {
                        train.add(widget.cityId, type, n);
                        setState(() => _addingUnit = false);
                      },
                    ),
                  HudPill(
                    key: ValueKey('trainEvery-${type.name}'),
                    label: context.t('planPanel:everyRound'),
                    selected: false,
                    onTap: () {
                      train.add(widget.cityId, type, 1, everyRound: true);
                      setState(() => _addingUnit = false);
                    },
                  ),
                ]),
              ]),
            ),
        ] else if (lines.isEmpty)
          Text(
            context.t('planPanel:noTrainingLines'),
            style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
          )
        else ...[
          for (var i = 0; i < lines.length; i++)
            HudCard(
              key: ValueKey('trainLine-${lines[i].id}'),
              accent: HudStyle.rim,
              child: Row(children: [
                Expanded(
                  child: Text(
                      lines[i].everyRound
                          ? context.t('planPanel:trainLineEvery', args: {'n': lines[i].count, 'unit': lines[i].type.nameIn(context)})
                          : context.t('planPanel:trainLine', args: {'n': lines[i].count, 'unit': lines[i].type.nameIn(context)}),
                      style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
                ),
                _iconButton(ValueKey('trainUp-${lines[i].id}'), Icons.arrow_upward, context.t('planPanel:earlier'),
                    i == 0 ? null : () => train.move(widget.cityId, lines[i].id, -1)),
                _iconButton(ValueKey('trainDown-${lines[i].id}'), Icons.arrow_downward, context.t('planPanel:later'),
                    i == lines.length - 1 ? null : () => train.move(widget.cityId, lines[i].id, 1)),
                _iconButton(ValueKey('trainRemove-${lines[i].id}'), Icons.delete_outline, context.t('planPanel:remove'),
                    () => train.remove(widget.cityId, lines[i].id)),
              ]),
            ),
          Text(context.t('planPanel:train'), style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final w in TrainWhen.values)
              HudPill(
                key: ValueKey('trainWhen-${w.name}'),
                label: w.label,
                selected: rule.when == w,
                onTap: () => train.setRule(widget.cityId, rule.copyWith(when: w)),
              ),
          ]),
          const SizedBox(height: 8),
          Text(context.t('planPanel:keepInStore'), style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in TrainRule.reserveChoices)
              HudPill(
                key: ValueKey('trainReserve-$n'),
                label: '$n %',
                selected: rule.reserve == n,
                onTap: () => train.setRule(widget.cityId, rule.copyWith(reserve: n)),
              ),
          ]),
          const SizedBox(height: 8),
          Text(
            next.isEmpty
                ? context.t('planPanel:nextRoundNothing')
                : context.t('planPanel:nextRoundUnits', count: next.length, args: {'cost': costText(total)}),
            key: const ValueKey('trainNext'),
            style: const TextStyle(color: HudStyle.text, fontSize: 13),
          ),
        ],
      ];
    }

    return HudWindow(
      title: context.t('planPanel:title', args: {'name': name}),
      icon: Icons.architecture,
      maxWidth: 720,
      child: Column(children: [
        Expanded(
          child: ListView(
        key: const ValueKey('planWindow'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          if (!on)
            HudCard(
              accent: HudStyle.gold,
              child: Row(children: [
                Expanded(
                  child: Text(context.t('planPanel:architectsOff'),
                      style: TextStyle(color: HudStyle.text, fontSize: 13)),
                ),
                HudPill(
                  key: const ValueKey('planTurnOnArchitects'),
                  label: context.t('planPanel:turnOn'),
                  selected: false,
                  onTap: () => runner.update(runner.settings.copyWith(enabled: true)),
                ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: HudPill(
              key: const ValueKey('planTemplate'),
              label: context.t('cityTemplate:cityRow',
                  args: {'name': templateName(context, runner.settings.templates[widget.cityId])}),
              selected: runner.settings.templates.containsKey(widget.cityId),
              onTap: () => CityTemplateWindow.show(context, widget.cityId),
            ),
          ),
          Row(children: [
            Expanded(
              child: Text(context.t('planPanel:build'), style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
          ]),
          const SizedBox(height: 8),
          if (_adding) ...[
            for (final type in addable(state, me))
              HudCard(
                key: ValueKey('planType-${type.name}'),
                accent: HudStyle.rim,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(type.nameIn(context), style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700)),
                  costLine(state, me, ResearchRules.buildCost(state, me, type)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    HudPill(
                      key: ValueKey('planAuto-${type.name}'),
                      label: context.t('planPanel:autoPlace'),
                      selected: false,
                      onTap: () {
                        runner.add(widget.cityId, type);
                        setState(() => _adding = false);
                      },
                    ),
                    HudPill(
                      key: ValueKey('planMap-${type.name}'),
                      label: context.t('planPanel:pickOnMap'),
                      selected: false,
                      onTap: () => _pickOnMap(type),
                    ),
                  ]),
                ]),
              ),
          ] else if (jobs.isEmpty)
            Text(
              context.t('planPanel:nothingPlanned'),
              style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
            )
          else
            for (var i = 0; i < jobs.length; i++) row(jobs[i], i),
          ...trainSection(),
        ],
          ),
        ),
        // The two add buttons stay at the bottom, within the thumb's reach.
        const Divider(height: 1, color: HudStyle.rim),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Row(children: [
            Expanded(
              child: HudPill(
                key: const ValueKey('planAdd'),
                label: _adding ? context.t('planPanel:done') : context.t('planPanel:addJob'),
                selected: _adding,
                onTap: () => setState(() {
                  _adding = !_adding;
                  _addingUnit = false;
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HudPill(
                key: const ValueKey('trainAdd'),
                label: _addingUnit ? context.t('planPanel:done') : context.t('planPanel:addLine'),
                selected: _addingUnit,
                onTap: () => setState(() {
                  _addingUnit = !_addingUnit;
                  _adding = false;
                }),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _iconButton(Key key, IconData icon, String tip, VoidCallback? onTap) => IconButton(
        key: key,
        tooltip: tip,
        constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
        icon: Icon(icon, size: 20),
        onPressed: onTap,
      );

  /// A cost as coloured text: a resource the store does not hold enough of is red.
  static Widget costLine(GameState state, String me, Map<ResourceType, int> cost, {String prefix = '', BuildContext? context}) {
    final have = state.getPlayerResources(me);
    final spans = <InlineSpan>[];
    for (final e in cost.entries.where((e) => e.value > 0)) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: ', '));
      final short = have.getAmount(e.key) < e.value;
      spans.add(TextSpan(
        text: '${shortCost(e.value)} ${e.key.wordIn(context)}',
        style: TextStyle(color: short ? HudStyle.bad : HudStyle.muted, fontWeight: short ? FontWeight.w700 : FontWeight.w400),
      ));
    }
    return Text.rich(
      TextSpan(children: [if (prefix.isNotEmpty) TextSpan(text: '$prefix · '), ...spans]),
      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
    );
  }

  /// "60 stone, 30 wood" for a cost.
  static String costText(Map<ResourceType, int> cost, {BuildContext? context}) =>
      cost.entries.where((e) => e.value > 0).map((e) => '${shortCost(e.value)} ${e.key.wordIn(context)}').join(', ');
}
