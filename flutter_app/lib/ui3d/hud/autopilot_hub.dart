// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../widgets/repair_autopilot_sheet.dart';
import '../../widgets/rotation_autopilot_sheet.dart';
import '../../widgets/research_autopilot_sheet.dart';
import '../../widgets/training_autopilot_sheet.dart';
import '../../widgets/worker_autopilot_sheet.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// The autopilot hub: every area the autopilot looks after on one page, with
/// its state, "Stop all", and the order in which the areas get the money.
class AutopilotHub extends ConsumerWidget {
  const AutopilotHub({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const AutopilotHub());

  static const _icons = {
    AutopilotArea.workers: Icons.engineering_outlined,
    AutopilotArea.research: Icons.school_outlined,
    AutopilotArea.architects: Icons.architecture,
    AutopilotArea.training: Icons.military_tech_outlined,
    AutopilotArea.upgrades: Icons.keyboard_double_arrow_up_rounded,
    AutopilotArea.repair: Icons.build_circle_outlined,
    AutopilotArea.rotation: Icons.healing_outlined,
  };

  /// Whether the area can be opened (all of them now).
  static bool available(AutopilotArea a) => true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hub = ref.watch(autopilotHubProvider);
    final workers = ref.watch(autoHarvestProvider).autopilot;
    final upgrades = ref.watch(autoUpgradeProvider).settings;
    final research = ref.watch(researchAutopilotProvider).settings;
    final architects = ref.watch(architectAutopilotProvider).settings;
    final training = ref.watch(trainingAutopilotProvider);
    final repair = ref.watch(repairAutopilotProvider).settings;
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
        };
    String status(AutopilotArea a) {
      if (!available(a)) return 'Coming soon';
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
      }
    }

    return HudWindow(
      title: 'Autopilot',
      child: ListView(
        key: const ValueKey('autopilotHub'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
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
              onTap: available(a) ? () => open(a) : null,
              child: HudCard(
                accent: isOn(a) && !s.paused ? HudStyle.good : HudStyle.muted,
                child: Row(children: [
                  Icon(_icons[a], color: HudStyle.gold),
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
                  if (available(a)) const Icon(Icons.chevron_right, color: HudStyle.muted),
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
        ],
      ),
    );
  }
}
