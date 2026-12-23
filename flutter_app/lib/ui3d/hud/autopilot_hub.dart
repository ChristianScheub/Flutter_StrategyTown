// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    String status(AutopilotArea a) {
      if (!AutopilotHub.available(a)) return 'Coming soon';
      if (!isOn(a)) return 'Off';
      return s.paused ? 'Paused' : 'On';
    }

    String summary(AutopilotArea a) {
      switch (a) {
        case AutopilotArea.workers:
          final parts = [
            for (final e in {'Farmers': UnitType.farmer, 'Lumberjacks': UnitType.lumberjack, 'Miners': UnitType.miner}.entries)
              if (workers.modeOf(e.value) != WorkerMode.off) '${e.key}: ${workers.modeOf(e.value).label.toLowerCase()}',
          ];
          return parts.isEmpty ? 'Nothing on yet. Start here.' : parts.join(' · ');
        case AutopilotArea.research:
          return research.enabled ? research.goal.label : 'Every free university researches by itself';
        case AutopilotArea.architects:
          final n = ref.watch(architectAutopilotProvider).jobCount;
          return n == 0 ? 'Plan buildings per city' : '$n planned ${n == 1 ? 'job' : 'jobs'}';
        case AutopilotArea.training:
          final n = training.lineCount;
          return n == 0 ? 'Queue units per city' : '$n training ${n == 1 ? 'line' : 'lines'}';
        case AutopilotArea.combat:
          return combatOn ? combat.report ?? 'Hard tactics at turn start' : 'Move and fight with Hard tactics';
        case AutopilotArea.rotation:
          return rotation.enabled ? 'Retreat below ${rotation.retreatBelow} %' : 'Wounded fighters heal in the city';
        case AutopilotArea.repair:
          return repair.enabled ? 'Repairs itself: ${repair.scope.label.toLowerCase()}' : 'Buildings repair themselves';
        case AutopilotArea.upgrades:
          return upgrades.isOn ? '${upgrades.types.length} building types, back in ${upgrades.maxPayback} rounds' : 'Raise farms, mines and camps';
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
                  s.paused ? 'Everything is paused.' : 'The autopilot acts for you on your turn.',
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700),
                ),
              ),
              HudPill(
                key: const ValueKey('hubStopAll'),
                label: s.paused ? 'Resume all' : 'Stop all',
                selected: s.paused,
                onTap: () => hub.update(s.withPaused(!s.paused)),
              ),
            ]),
          ),
          const SizedBox(height: 4),
          const Text('Areas', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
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
                      color: status(a) == 'On' ? const Color(0x33E3C27E) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: status(a) == 'On' ? HudStyle.gold : HudStyle.rim),
                    ),
                    child: Text(status(a).toUpperCase(),
                        style: TextStyle(
                            color: status(a) == 'On' ? HudStyle.gold : HudStyle.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 4),
                  if (AutopilotHub.available(a)) const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          const Text('Who gets the money first',
              style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 4),
          const Text(
            'When there is not enough for everything, the areas are served from the top. Move one up or down.',
            style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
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
                  tooltip: 'Earlier',
                  constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                  icon: const Icon(Icons.arrow_upward, size: 20),
                  onPressed: s.rankOf(a) == 0 ? null : () => hub.update(s.moved(a, -1)),
                ),
                IconButton(
                  key: ValueKey('hubDown-${a.name}'),
                  tooltip: 'Later',
                  constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                  icon: const Icon(Icons.arrow_downward, size: 20),
                  onPressed: s.rankOf(a) == s.order.length - 1 ? null : () => hub.update(s.moved(a, 1)),
                ),
              ]),
            ),
    ];

    final shownFull = s.mode == ControlMode.full || _draftFull;
    return HudWindow(
      title: 'Autopilot',
      child: ListView(
        key: const ValueKey('autopilotHub'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          if (_hint)
            HudCard(
              key: const ValueKey('hubHint'),
              accent: HudStyle.gold,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Three ways to play', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                const Text(
                  'Manual: everything by hand.\n'
                  'Selective: you switch single areas on (workers, research, building, training, …); the rest stays yours.\n'
                  'Full: the game\'s computer player plays your side and tells you what it did, every few rounds.',
                  style: TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.4),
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
                    child: const Text('Understood'),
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
        final ok = await _confirm('Stop all areas?',
            'Everything is by hand again. Your areas stay as you set them, paused; choose Selective to bring them back.');
        if (ok != true) return;
        hub.update(s.withMode(m));
        setState(() => _draftFull = false);
        return;
      }
      if (s.mode == ControlMode.full) {
        final ok = await _confirm(
            'Take over?',
            m == ControlMode.manual
                ? 'The computer player stops playing your side. Everything is by hand again; your areas stay as they were, paused.'
                : 'The computer player stops playing your side. The areas you switched on work again.');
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
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(key: const ValueKey('hubConfirmYes'), onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
            ],
          ),
        ),
      );

  List<Widget> _manualPanel() => [
        const HudCard(
          accent: HudStyle.muted,
          child: Text(
            'You play by hand. Nothing happens by itself and all autopilot areas are paused. '
            'Choose Selective to hand single jobs to the autopilot, or Full to let the game\'s computer player play your side.',
            key: ValueKey('hubManualText'),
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
          playing
              ? 'The computer player is playing your side. You read what it did each round and confirm it, or take over.'
              : 'The game\'s own computer player plays your side, with the logic of the computer opponents. '
                  'It plays until you take over. Choose its level and style, then hand over.',
          key: const ValueKey('hubFullText'),
          style: const TextStyle(color: HudStyle.text, fontSize: 13),
        ),
      ),
      heading('Level'),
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
      heading('Character'),
      if (!allowsStyle)
        const Text('The Adaptive AI adapts its style by itself.',
            key: ValueKey('fullNoStyle'), style: TextStyle(color: HudStyle.muted, fontSize: 12.5))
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
      heading('Hand back'),
      Row(children: [
        Expanded(
          child: Text(
            full.handBack == null ? 'Never: it plays until you take over.' : 'You play again from round ${full.handBack}.',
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
      heading('Ask me again every'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in FullSettings.askChoices)
          HudPill(
            key: ValueKey('fullAsk-$n'),
            label: '$n rounds',
            selected: full.askEvery == n,
            onTap: () => hub.update(s.withFull(full.copyWith(askEvery: n))),
          ),
      ]),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('When you let rounds run, they play without notices; after this many you read what happened.',
            key: ValueKey('fullAskText'), style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      ),
      if (modeRunner.history.isNotEmpty) ...[
        const SizedBox(height: 10),
        HudPill(
          key: const ValueKey('fullHistory'),
          label: 'History of the rounds played for you',
          selected: false,
          onTap: () => RoundHistorySheet.show(context),
        ),
      ],
      const SizedBox(height: 14),
      if (!playing)
        HudPill(
          key: const ValueKey('fullHandOver'),
          label: 'Hand over',
          selected: true,
          onTap: () async {
            final ok = await _confirm('Hand over your side?',
                'The computer player plays your side from now on, until you take over. Your areas rest meanwhile and come back in Selective.');
            if (ok != true) return;
            modeRunner.handOver(full);
            setState(() => _draftFull = false);
            if (mounted) Navigator.of(context).maybePop();
          },
        )
      else
        HudPill(
          key: const ValueKey('fullTakeOver'),
          label: 'Take over',
          selected: false,
          onTap: () async {
            final ok = await _confirm('Take over?', 'The computer player stops playing your side. You play by hand again.');
            if (ok != true) return;
            modeRunner.takeOver(ControlMode.manual);
            setState(() => _draftFull = false);
          },
        ),
      const SizedBox(height: 6),
      const Text(
        'Your areas are paused while the computer player plays; they come back when you switch to Selective.',
        style: TextStyle(color: HudStyle.muted, fontSize: 12.5),
      ),
    ];
  }
}
