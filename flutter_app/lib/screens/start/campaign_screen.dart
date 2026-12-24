// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../../services/settings_service.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/mission_stars.dart';
import 'start_backdrop.dart';

/// The campaign: one card per chapter, under it (when opened) its missions with their stars and locks. Pops with the
/// mission the player chose after its briefing.
class CampaignScreen extends StatefulWidget {
  const CampaignScreen({super.key});

  @override
  State<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends State<CampaignScreen> {
  Map<String, int>? _stars;
  String? _open;

  @override
  void initState() {
    super.initState();
    SettingsService.loadCampaignStars().then((stars) {
      if (!mounted) return;
      setState(() {
        _stars = stars;
        // The chapter with the next mission to play is open.
        _open = Campaign.chapters
            .firstWhere((c) => c.missions.any((m) => !stars.containsKey(m.id)), orElse: () => Campaign.chapters.first)
            .id;
      });
    });
  }

  Future<void> _choose(Scenario mission) async {
    if (await showMissionBriefing(context, mission) && mounted) Navigator.pop(context, mission);
  }

  Widget _chapter(BuildContext context, Chapter chapter, Map<String, int> stars) {
    final open = _open == chapter.id;
    final won = stars.keys.toSet();
    final sum = chapter.missions.fold(0, (a, m) => a + (stars[m.id] ?? 0));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: HudStyle.box(),
        // Its own surface, so the rows show their ink on the card.
        child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            key: ValueKey('chapter-${chapter.id}'),
            borderRadius: BorderRadius.circular(HudStyle.radius),
            onTap: () => setState(() => _open = open ? null : chapter.id),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('campaign:chapters.${chapter.id}.title'),
                    style: const TextStyle(color: HudStyle.gold, fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(context.t('campaign:chapters.${chapter.id}.card'), style: const TextStyle(color: HudStyle.muted, fontSize: 15)),
                const SizedBox(height: 8),
                Text(context.t('campaign:starsOf', args: {'won': sum, 'all': chapter.missions.length * 3}),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13)),
              ]),
            ),
          ),
          if (open)
            for (final (i, mission) in chapter.missions.indexed) _mission(context, i + 1, mission, stars[mission.id], Campaign.isUnlocked(mission.id, won)),
        ])),
      ),
    );
  }

  Widget _mission(BuildContext context, int number, Scenario mission, int? stars, bool unlocked) => ListTile(
        key: ValueKey('mission-${mission.id}'),
        enabled: unlocked,
        leading: Text('$number', style: TextStyle(color: unlocked ? HudStyle.gold : HudStyle.muted, fontSize: 18)),
        title: Text(context.t('campaign:${mission.id}.title'), style: TextStyle(color: unlocked ? HudStyle.text : HudStyle.muted)),
        trailing: unlocked ? MissionStars(stars ?? 0) : const Icon(Icons.lock_outline, color: HudStyle.muted, size: 18),
        onTap: unlocked ? () => _choose(mission) : null,
      );

  @override
  Widget build(BuildContext context) {
    final stars = _stars;
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF101826),
        body: Stack(children: [
          const Positioned.fill(child: StartBackdrop()),
          Positioned.fill(child: Container(color: const Color(0x80080C13))),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(children: [
                  OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: Text(context.t('common:back'))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.t('start:campaign'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
                ]),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: stars == null
                        ? const SizedBox.shrink()
                        : ListView(padding: const EdgeInsets.all(16), children: [
                            for (final chapter in Campaign.chapters) _chapter(context, chapter, stars),
                          ]),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The story and the goals of [mission]; true when the player starts it.
Future<bool> showMissionBriefing(BuildContext context, Scenario mission) async {
  final objectives = mission.objectives!;
  final start = await showDialog<bool>(
    context: context,
    builder: (context) => Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: AlertDialog(
        title: Text(context.t('campaign:${mission.id}.title')),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('campaign:${mission.id}.brief'), style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 16)),
              const SizedBox(height: 16),
              Text(context.t('campaign:goals'), style: const TextStyle(color: HudStyle.gold)),
              for (final goal in objectives.stages.first.goals) Text('• ${context.t('campaign:${mission.id}.goal.${goal.id}')}'),
              const SizedBox(height: 12),
              Text(context.t('campaign:bonus'), style: const TextStyle(color: HudStyle.gold)),
              for (final goal in objectives.stars) Text('★ ${context.t('campaign:${mission.id}.goal.${goal.id}')}'),
              if (objectives.roundLimit != null) ...[
                const SizedBox(height: 12),
                Text(context.t('campaign:withinRounds', args: {'limit': objectives.roundLimit!}), style: const TextStyle(color: HudStyle.muted)),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('common:back'))),
          FilledButton(key: const ValueKey('mission-start'), onPressed: () => Navigator.pop(context, true), child: Text(context.t('campaign:start'))),
        ],
      ),
    ),
  );
  return start ?? false;
}
