// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_texts.dart';
import '../services/music/music_director.dart';
import '../ui3d/hud/hud_style.dart';
import '../ui3d/hud/hud_window.dart';

/// Music on or off and how loud: the same window from the start screen and from the More menu.
class MusicWindow extends ConsumerWidget {
  const MusicWindow({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const MusicWindow());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final music = ref.watch(musicProvider);
    final percent = context.t('music:percent', args: {'value': (music.volume * 100).round()});
    return HudWindow(
      title: context.t('music:title'),
      icon: Icons.music_note,
      maxWidth: 420,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            key: const ValueKey('music-on'),
            title: Text(context.t('music:on'), style: const TextStyle(color: HudStyle.text)),
            value: music.enabled,
            onChanged: music.setEnabled,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(context.t('music:volume'), style: TextStyle(color: music.enabled ? HudStyle.text : HudStyle.muted))),
              const SizedBox(width: 8),
              Text(percent, style: const TextStyle(color: HudStyle.muted)),
            ]),
          ),
          Semantics(
            label: context.t('music:volume'),
            child: Slider(
              key: const ValueKey('music-volume'),
              value: music.volume,
              divisions: 20,
              semanticFormatterCallback: (v) => context.t('music:percent', args: {'value': (v * 100).round()}),
              onChanged: music.enabled ? music.setVolume : null,
              onChangeEnd: (_) => music.saveVolume(),
            ),
          ),
        ]),
      ),
    );
  }
}
