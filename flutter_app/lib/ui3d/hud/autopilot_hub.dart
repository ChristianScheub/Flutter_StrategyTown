// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/auto_harvest/auto_harvest_provider.dart';
import '../../services/auto_upgrade/auto_upgrade_provider.dart';
import '../../services/autopilot/hub_provider.dart';
import '../../services/autopilot/hub_settings.dart';
import '../../widgets/auto_upgrade_sheet.dart';
import '../../services/autopilot/research_provider.dart';
import 'package:game_core/game_core.dart';

import '../../services/auto_harvest/worker_autopilot.dart';
import '../../services/autopilot/architect_provider.dart';
import '../../widgets/architect_autopilot_sheet.dart';
import '../../services/autopilot/training_provider.dart';
import '../../services/autopilot/repair_provider.dart';
import '../../services/autopilot/rotation_provider.dart';
import '../../services/autopilot/combat_provider.dart';
import '../../widgets/repair_autopilot_sheet.dart';
import '../../widgets/rotation_autopilot_sheet.dart';
import '../../widgets/combat_autopilot_sheet.dart';
import '../../widgets/research_autopilot_sheet.dart';
import '../../widgets/training_autopilot_sheet.dart';
import '../../widgets/worker_autopilot_sheet.dart';
import '../../screens/start/playstyles.dart';
import '../../services/autopilot/mode_provider.dart';
import '../../services/autopilot/mode_runner.dart';
import 'hud_nav.dart';
import '../../services/settings_service.dart';
import 'hud_style.dart';
import 'mode_chip.dart' show areasOn;
import 'round_digest_sheet.dart' show RoundHistorySheet;
import 'hud_window.dart';

/// The autopilot hub: every area the autopilot looks after on one page, with
/// its state, "Stop all", and the order in which the areas get the money.
class AutopilotHub extends ConsumerStatefulWidget {
  const AutopilotHub({super.key});

  @override
  ConsumerState<AutopilotHub> createState() => _AutopilotHubState();

  static Future<void> show(BuildContext context) => HudWindow.show(context, const AutopilotHub(), door: HudDoor.more);


  static const _icons = {
    AutopilotArea.workers: Icons.engineering_outlined,
    AutopilotArea.research: Icons.school_outlined,
    AutopilotArea.architects: Icons.architecture,
    AutopilotArea.training: Icons.military_tech_outlined,
    AutopilotArea.upgrades: Icons.keyboard_double_arrow_up_rounded,
    AutopilotArea.repair: Icons.build_circle_outlined,
    AutopilotArea.rotation: Icons.healing_outlined,
    AutopilotArea.combat: Icons.shield_outlined,
  };

  /// Whether the area can be opened (all of them now).
  static bool available(AutopilotArea a) => true;
}

class _AutopilotHubState extends ConsumerState<AutopilotHub> {
  /// The Full segment is open to look at, but the side is not handed over yet.
  bool _draftFull = false;

  /// The first time the window opens, a card says what the three modes mean.
  bool _hint = false;

  @override
  void initState() {
    super.initState();
    SettingsService.loadCoachSeen('autopilot').then((seen) {
      if (!seen && mounted) setState(() => _hint = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(autopilotHubProvider);
    final workers = ref.watch(autoHarvestProvider).autopilot;
    final upgrades = ref.watch(autoUpgradeProvider).settings;
    final research = ref.watch(researchAutopilotProvider).settings;
    final architects = ref.watch(architectAutopilotProvider).settings;
    final training = ref.watch(trainingAutopilotProvider);
    final repair = ref.watch(repairAutopilotProvider).settings;
    final combat = ref.watch(combatAutopilotProvider);
    final combatOn = combat.enabledFor(ref.watch(gameStateProvider.select((s) => s.currentPlayerId)));
    final rotation = ref.watch(rotationAutopilotProvider).settings;
    final s = hub.settings;
    bool isOn(AutopilotArea a) => switch (a) {
          AutopilotArea.workers => workers.isOn,
          AutopilotArea.upgrades => upgrades.isOn,
          AutopilotArea.research => research.enabled,
          AutopilotArea.architects => architects.enabled,
          AutopilotArea.training => training.enabled,
          AutopilotArea.repair => repair.enabled,
          AutopilotArea.rotation => rotation.enabled,
          AutopilotArea.combat => combatOn,
        };
    // The status word and whether it is "On" (the area works now), kept apart so that no text is compared.
    ({String text, bool on}) status(AutopilotArea a) {
      if (!AutopilotHub.available(a)) return (text: context.t('autopilotHub:comingSoon'), on: false);
      if (!isOn(a)) return (text: context.t('autopilotHub:off'), on: false);
      return s.paused ? (text: context.t('autopilotHub:paused'), on: false) : (text: context.t('autopilotHub:on'), on: true);
    }

    String summary(AutopilotArea a) {
      switch (a) {
        case AutopilotArea.workers:
          final parts = [
            for (final e in {
              context.t('autopilotHub:farmers'): UnitType.farmer,
              context.t('autopilotHub:lumberjacks'): UnitType.lumberjack,
              context.t('autopilotHub:miners'): UnitType.miner,
            }.entries)
              if (workers.modeOf(e.value) != WorkerMode.off)
                context.t('autopilotHub:workerMode', args: {'kind': e.key, 'mode': context.t('workerMode:${workers.modeOf(e.value).name}.inSentence')}),
          ];
          return parts.isEmpty ? context.t('autopilotHub:nothingOn') : parts.join(' · ');
        case AutopilotArea.research:
          return research.enabled ? research.goal.label : context.t('autopilotHub:researchSelf');
        case AutopilotArea.architects:
          final n = ref.watch(architectAutopilotProvider).jobCount;
          return n == 0 ? context.t('autopilotHub:architectsNone') : context.t('autopilotHub:plannedJobs', count: n);
        case AutopilotArea.training:
          final n = training.lineCount;
          return n == 0 ? context.t('autopilotHub:trainingNone') : context.t('autopilotHub:trainingLines', count: n);
        case AutopilotArea.combat:
          return combatOn ? combat.report ?? context.t('autopilotHub:combatHard') : context.t('autopilotHub:combatOff');
        case AutopilotArea.rotation:
          return rotation.enabled
              ? context.t('autopilotHub:retreatBelow', args: {'percent': rotation.retreatBelow})
              : context.t('autopilotHub:rotationOff');
        case AutopilotArea.repair:
          return repair.enabled
              ? context.t('autopilotHub:repairsItself', args: {'scope': context.t('repairScope:${repair.scope.name}.inSentence')})
              : context.t('autopilotHub:repairOff');
        case AutopilotArea.upgrades:
          return upgrades.isOn
              ? context.t('autopilotHub:upgradesBack', args: {'types': upgrades.types.length, 'rounds': upgrades.maxPayback})
              : context.t('autopilotHub:upgradesOff');
      }
    }

    void open(AutopilotArea a) {
      switch (a) {
        case AutopilotArea.workers:
          WorkerAutopilotSheet.show(context);
        case AutopilotArea.upgrades:
          AutoUpgradeSheet.show(context);
        case AutopilotArea.research:
          ResearchAutopilotSheet.show(context);
        case AutopilotArea.architects:
          ArchitectAutopilotSheet.show(context);
        case AutopilotArea.training:
          TrainingAutopilotSheet.show(context);
        case AutopilotArea.repair:
          RepairAutopilotSheet.show(context);
        case AutopilotArea.rotation:
          RotationAutopilotSheet.show(context);
        case AutopilotArea.combat:
          CombatAutopilotSheet.show(context);
      }
    }

    final modeRunner = ref.watch(modeRunnerProvider);
    final selective = <Widget>[
          HudCard(
            accent: s.paused ? HudStyle.bad : HudStyle.good,
            child: Row(children: [
              Expanded(
                child: Text(
                  s.paused ? context.t('autopilotHub:pausedAll') : context.t('autopilotHub:actsForYou'),
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700),
                ),
              ),
              HudPill(
                key: const ValueKey('hubStopAll'),
                label: s.paused ? context.t('autopilotHub:resumeAll') : context.t('autopilotHub:stopAll'),
                selected: s.paused,
                onTap: () => hub.update(s.withPaused(!s.paused)),
              ),
            ]),
          ),
          const SizedBox(height: 4),
          Text(context.t('autopilotHub:areas'),
              style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 6),
          for (final a in AutopilotArea.values)
            InkWell(
              key: ValueKey('hubArea-${a.name}'),
              onTap: AutopilotHub.available(a) ? () => open(a) : null,
              child: HudCard(
                accent: isOn(a) && !s.paused ? HudStyle.good : HudStyle.muted,
                child: Row(children: [
                  Icon(AutopilotHub._icons[a], color: HudStyle.gold),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.label,
                          style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(summary(a), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ]),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: status(a).on ? const Color(0x33E3C27E) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: status(a).on ? HudStyle.gold : HudStyle.rim),
                    ),
                    child: Text(status(a).text.toUpperCase(),
                        style: TextStyle(
                            color: status(a).on ? HudStyle.gold : HudStyle.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 4),
                  if (AutopilotHub.available(a)) const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Text(context.t('autopilotHub:moneyFirst'),
              style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 4),
          Text(
            context.t('autopilotHub:moneyHint'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 8),
          for (final a in s.order)
            HudCard(
              key: ValueKey('hubOrder-${a.name}'),
              accent: HudStyle.rim,
              child: Row(children: [
                SizedBox(
                  width: 28,
                  child: Text('${s.rankOf(a) + 1}',
                      style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                Expanded(child: Text(a.label, style: const TextStyle(color: HudStyle.text))),
                IconButton(
                  key: ValueKey('hubUp-${a.name}'),
                  tooltip: context.t('autopilotHub:earlier'),
                  constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                  icon: const Icon(Icons.arrow_upward, size: 20),
                  onPressed: s.rankOf(a) == 0 ? null : () => hub.update(s.moved(a, -1)),
                ),
                IconButton(
                  key: ValueKey('hubDown-${a.name}'),
                  tooltip: context.t('autopilotHub:later'),
                  constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                  icon: const Icon(Icons.arrow_downward, size: 20),
                  onPressed: s.rankOf(a) == s.order.length - 1 ? null : () => hub.update(s.moved(a, 1)),
                ),
              ]),
            ),
    ];

    final shownFull = s.mode == ControlMode.full || _draftFull;
    return HudWindow(
      title: context.t('autopilotHub:title'),
      child: ListView(
        key: const ValueKey('autopilotHub'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          if (_hint)
            HudCard(
              key: const ValueKey('hubHint'),
              accent: HudStyle.gold,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('autopilotHub:threeWays'),
                    style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                Text(
                  context.t('autopilotHub:waysText'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('hubHintOk'),
                    onPressed: () {
                      SettingsService.saveCoachSeen('autopilot');
                      setState(() => _hint = false);
                    },
                    child: Text(context.t('autopilotHub:understood')),
                  ),
                ),
              ]),
            ),
          _modeSwitch(s, modeRunner),
          const SizedBox(height: 10),
          if (shownFull)
            ..._fullPanel(s, modeRunner)
          else if (s.mode == ControlMode.manual)
            ..._manualPanel()
          else
            ...selective,
        ],
      ),
    );
  }

  Widget _modeSwitch(HubSettings s, ModeRunner modeRunner) {
    final hub = ref.read(autopilotHubProvider);
    Future<void> choose(ControlMode m) async {
      if (m == ControlMode.full) {
        setState(() => _draftFull = true);
        return;
      }
      if (s.mode == ControlMode.selective && m == ControlMode.manual && areasOn(ref) > 0) {
        final ok = await _confirm(context.t('autopilotHub:stopAreasTitle'), context.t('autopilotHub:stopAreasBody'));
        if (ok != true) return;
        hub.update(s.withMode(m));
        setState(() => _draftFull = false);
        return;
      }
      if (s.mode == ControlMode.full) {
        final ok = await _confirm(
            context.t('autopilotHub:takeOverTitle'),
            m == ControlMode.manual
                ? context.t('autopilotHub:takeOverManualBody')
                : context.t('autopilotHub:takeOverSelectiveBody'));
        if (ok != true) return;
        modeRunner.takeOver(m);
      } else {
        hub.update(s.withMode(m));
      }
      setState(() => _draftFull = false);
    }

    final shown = _draftFull ? ControlMode.full : s.mode;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final m in ControlMode.values)
        HudPill(
          key: ValueKey('hubMode-${m.name}'),
          label: m.label,
          selected: shown == m,
          onTap: () => choose(m),
        ),
    ]);
  }

  Future<bool?> _confirm(String title, String text) => showDialog<bool>(
        context: context,
        builder: (context) => HudStyle.themed(
          context,
          AlertDialog(
            key: const ValueKey('hubConfirm'),
            title: Text(title),
            content: Text(text),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('common:cancel'))),
              FilledButton(
                  key: const ValueKey('hubConfirmYes'),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(context.t('autopilotHub:yes'))),
            ],
          ),
        ),
      );

  List<Widget> _manualPanel() => [
        HudCard(
          accent: HudStyle.muted,
          child: Text(
            context.t('autopilotHub:manualText'),
            key: const ValueKey('hubManualText'),
            style: TextStyle(color: HudStyle.text, fontSize: 13),
          ),
        ),
      ];

  List<Widget> _fullPanel(HubSettings s, ModeRunner modeRunner) {
    final hub = ref.read(autopilotHubProvider);
    final full = s.full;
    final playing = s.mode == ControlMode.full;
    final levels = [for (final i in LevelInfo.available) if (!i.bonusStart) i];
    final level = AiDifficulty.byName(full.level);
    final allowsStyle = level?.allowsPlaystyle ?? false;
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(t, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
        );
    return [
      HudCard(
        accent: playing ? HudStyle.good : HudStyle.gold,
        child: Text(
          playing ? context.t('autopilotHub:fullPlaying') : context.t('autopilotHub:fullNotPlaying'),
          key: const ValueKey('hubFullText'),
          style: const TextStyle(color: HudStyle.text, fontSize: 13),
        ),
      ),
      heading(context.t('autopilotHub:level')),
      for (final i in levels)
        InkWell(
          key: ValueKey('fullLevel-${i.level.name}'),
          onTap: () => hub.update(s.withFull(full.copyWith(
              level: i.level.name, clearDoctrine: !i.level.allowsPlaystyle))),
          child: HudCard(
            accent: full.level == i.level.name ? HudStyle.gold : HudStyle.rim,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.level.nameIn(context),
                      style: TextStyle(
                          color: full.level == i.level.name ? HudStyle.gold : HudStyle.text,
                          fontWeight: FontWeight.w700)),
                  Text(i.blurbIn(context), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                ]),
              ),
              if (full.level == i.level.name) const Icon(Icons.check, color: HudStyle.gold),
            ]),
          ),
        ),
      heading(context.t('autopilotHub:character')),
      if (!allowsStyle)
        Text(context.t('autopilotHub:adaptiveStyle'),
            key: const ValueKey('fullNoStyle'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final st in PlayStyle.all)
            HudPill(
              key: ValueKey('fullStyle-${st.doctrine ?? 'adapt'}'),
              label: st.nameIn(context),
              selected: full.doctrine == st.doctrine,
              onTap: () => hub.update(s.withFull(st.doctrine == null
                  ? full.copyWith(clearDoctrine: true)
                  : full.copyWith(doctrine: st.doctrine))),
            ),
        ]),
      heading(context.t('autopilotHub:handBack')),
      Row(children: [
        Expanded(
          child: Text(
            full.handBack == null
                ? context.t('autopilotHub:handBackNever')
                : context.t('autopilotHub:handBackRound', args: {'round': full.handBack!}),
            key: const ValueKey('fullHandBackText'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
        ),
        HudPill(
          key: const ValueKey('fullHandBackLess'),
          label: '−',
          selected: false,
          onTap: () {
            final cur = full.handBack;
            hub.update(s.withFull(cur == null || cur <= 10 ? full.copyWith(clearHandBack: true) : full.copyWith(handBack: cur - 5)));
          },
        ),
        const SizedBox(width: 6),
        HudPill(
          key: const ValueKey('fullHandBackMore'),
          label: '+',
          selected: false,
          onTap: () {
            final cur = full.handBack;
            final now = ref.read(gameStateProvider).turn;
            hub.update(s.withFull(full.copyWith(handBack: cur == null ? now + 10 : cur + 5)));
          },
        ),
      ]),
      heading(context.t('autopilotHub:askEvery')),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in FullSettings.askChoices)
          HudPill(
            key: ValueKey('fullAsk-$n'),
            label: context.t('autopilotHub:askRounds', count: n),
            selected: full.askEvery == n,
            onTap: () => hub.update(s.withFull(full.copyWith(askEvery: n))),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(context.t('autopilotHub:askText'),
            key: const ValueKey('fullAskText'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      ),
      if (modeRunner.history.isNotEmpty) ...[
        const SizedBox(height: 10),
        HudPill(
          key: const ValueKey('fullHistory'),
          label: context.t('autopilotHub:history'),
          selected: false,
          onTap: () => RoundHistorySheet.show(context),
        ),
      ],
      const SizedBox(height: 14),
      if (!playing)
        HudPill(
          key: const ValueKey('fullHandOver'),
          label: context.t('autopilotHub:handOver'),
          selected: true,
          onTap: () async {
            final ok = await _confirm(context.t('autopilotHub:handOverTitle'), context.t('autopilotHub:handOverBody'));
            if (ok != true) return;
            modeRunner.handOver(full);
            setState(() => _draftFull = false);
            if (mounted) Navigator.of(context).maybePop();
          },
        )
      else
        HudPill(
          key: const ValueKey('fullTakeOver'),
          label: context.t('autopilotHub:takeOver'),
          selected: false,
          onTap: () async {
            final ok = await _confirm(context.t('autopilotHub:takeOverTitle'), context.t('autopilotHub:takeOverBody'));
            if (ok != true) return;
            modeRunner.takeOver(ControlMode.manual);
            setState(() => _draftFull = false);
          },
        ),
      const SizedBox(height: 6),
      Text(
        context.t('autopilotHub:pausedWhilePlaying'),
        style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
      ),
    ];
  }
}
