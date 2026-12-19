// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/hud/hud_style.dart';
import 'start_backdrop.dart';

/// A scenario of the scenario menu.
class ScenarioInfo {
  /// What a `GameSetup.scenario` calls it.
  final String id;
  final String title;
  final String blurb;
  ScenarioInfo(this.id, this.title, this.blurb);

  static final europe = ScenarioInfo(
    TileMap.europeScenario,
    'Europe',
    'The real map of Europe, ${europeNations.length} countries, each led by a computer player. Pick your country and see how far it gets.',
  );

  /// The scenarios that can be played.
  static final all = [europe];
}

/// The scenario menu: one card per scenario. Pops with the chosen [ScenarioInfo].
class ScenarioMenuScreen extends StatelessWidget {
  const ScenarioMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: const Text('‹ Back')),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Scenario Game', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
                ]),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      for (final s in ScenarioInfo.all) _ScenarioCard(info: s, onTap: () => Navigator.pop(context, s)),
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

class _ScenarioCard extends StatelessWidget {
  final ScenarioInfo info;
  final VoidCallback onTap;
  const _ScenarioCard({required this.info, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          key: ValueKey('scenario-${info.id}'),
          borderRadius: BorderRadius.circular(HudStyle.radius),
          onTap: onTap,
          child: Container(
            decoration: HudStyle.box(),
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(info.title, style: const TextStyle(color: HudStyle.gold, fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(info.blurb, style: const TextStyle(color: HudStyle.muted, fontSize: 15)),
                ]),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.chevron_right, color: HudStyle.gold),
            ]),
          ),
        ),
      );
}
