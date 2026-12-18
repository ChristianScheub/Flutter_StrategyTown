// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/first_steps/first_steps.dart';
import '../../services/save_game_service.dart';
import '../../services/settings_service.dart';
import '../../ui3d/hud/hud_style.dart';
import 'start_backdrop.dart';
import 'start_flow.dart';

/// The first screen: Continue (the newest autosave or quick save, when there is one), New game,
/// Load game, How to play and Options, in front of the 3D landscape.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  Map<String, dynamic>? _latest;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final latest = await SaveGameService.latestAutoOrQuickSave();
    if (!mounted) return;
    setState(() {
      _latest = latest;
      _loaded = true;
    });
  }

  Future<void> _go(Future<void> Function() action) async {
    await action();
    if (mounted) _refresh();
  }

  String get _continueLine {
    final s = _latest;
    if (s == null) return '';
    final parts = <String>[
      if (s['round'] != null) 'Round ${s['round']}',
      if (s['players'] != null) '${s['players']} players',
      _ago(s['timestamp'] as String?),
    ].where((p) => p.isNotEmpty);
    return parts.join(' · ');
  }

  static String _ago(String? iso) {
    final t = DateTime.tryParse(iso ?? '');
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'saved just now';
    if (d.inMinutes < 60) return 'saved ${d.inMinutes} min ago';
    if (d.inHours < 24) return 'saved ${d.inHours} h ago';
    return 'saved ${d.inDays} d ago';
  }

  void _howToPlay() => showDialog<void>(
        context: context,
        barrierColor: const Color(0xB3000000),
        builder: (_) => Theme(data: HudStyle.theme(Theme.of(context)), child: const HowToPlayDialog()),
      );

  Future<void> _options() async {
    var map3d = await SettingsService.loadMap3d();
    final steps = ref.read(firstStepsProvider);
    await steps.load();
    var showSteps = steps.always;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: StatefulBuilder(
          builder: (context, set) => AlertDialog(
            title: const Text('Options'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              SwitchListTile(
                key: const ValueKey('option-3d'),
                contentPadding: EdgeInsets.zero,
                title: const Text('3D map'),
                subtitle: const Text('Draw the map in 3D. You can also change it in the game.'),
                value: map3d,
                onChanged: (v) async {
                  await SettingsService.saveMap3d(v);
                  set(() => map3d = v);
                },
              ),
              SwitchListTile(
                key: const ValueKey('option-first-steps'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Show first steps in new games'),
                subtitle: const Text('The list of goals for a new player. Without it, only the first game has it.'),
                value: showSteps,
                onChanged: (v) async {
                  await steps.setAlways(v);
                  set(() => showSteps = v);
                },
              ),
            ]),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
          ),
        ),
      ),
    );
  }

  Widget _menu(double width) {
    final line = _continueLine;
    return SizedBox(
      width: width,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!_loaded)
          const SizedBox(height: 68)
        else if (_latest != null) ...[
          _Primary(
            key: const ValueKey('continue'),
            title: 'Continue',
            subtitle: line,
            onTap: () => _go(() => StartFlow.continueGame(context, ref)),
          ),
          const SizedBox(height: 12),
        ] else ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              key: const ValueKey('new-here'),
              padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
              decoration: const BoxDecoration(border: Border(left: BorderSide(color: HudStyle.gold, width: 3))),
              child: const Text.rich(TextSpan(children: [
                TextSpan(text: 'New here? ', style: TextStyle(color: HudStyle.gold)),
                TextSpan(text: 'Start a game: pick your rivals and go.'),
              ])),
            ),
          ),
        ],
        if (_loaded && _latest == null)
          _Primary(key: const ValueKey('new-game'), title: 'New game', subtitle: 'Takes about a minute', onTap: () => _go(() => StartFlow.newGame(context, ref)))
        else
          _MenuButton(key: const ValueKey('new-game'), label: 'New game', onTap: () => _go(() => StartFlow.newGame(context, ref))),
        if (_latest != null) ...[
          const SizedBox(height: 12),
          _MenuButton(key: const ValueKey('load-game'), label: 'Load game', onTap: () => _go(() => StartFlow.loadGame(context, ref))),
        ],
        const SizedBox(height: 12),
        _MenuButton(key: const ValueKey('how-to-play'), label: 'How to play', onTap: _howToPlay),
        const SizedBox(height: 12),
        _MenuButton(key: const ValueKey('options'), label: 'Options', onTap: _options),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF101826),
        body: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 700;
          final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const _Crest(),
            const SizedBox(height: 10),
            Text('STRATEGY\nTOWN',
                style: TextStyle(fontFamily: 'Georgia', fontSize: wide ? 40 : 34, height: 1.05, letterSpacing: 4, color: HudStyle.gold, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            const Text('Found cities. Shape a world.', style: TextStyle(color: HudStyle.muted, fontSize: 15, letterSpacing: .5)),
          ]);
          return Stack(fit: StackFit.expand, children: [
            Positioned.fill(child: StartBackdrop(focusX: wide ? .55 : .7)),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: wide
                      ? const LinearGradient(colors: [Color(0xC706090F), Color(0x0006090F)], stops: [0, .5])
                      : const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xEB06090F), Color(0x0006090F)], stops: [0, .62]),
                ),
              ),
            ),
            SafeArea(
              child: wide
                  ? Padding(
                      padding: const EdgeInsets.only(left: 80, top: 24, bottom: 24),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [title, const SizedBox(height: 40), _menu(320)]),
                    )
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const Spacer(), _menu(double.infinity)]),
                    ),
            ),
          ]);
        }),
      ),
    );
  }
}

class _Primary extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _Primary({super.key, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 68,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18)),
            if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400), overflow: TextOverflow.ellipsis),
          ]),
        ),
      );
}

class _MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _MenuButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16)),
          child: Text(label, style: const TextStyle(fontSize: 16)),
        ),
      );
}

class _Crest extends StatelessWidget {
  const _Crest();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 54, height: 62, child: CustomPaint(painter: _CrestPainter()));
}

class _CrestPainter extends CustomPainter {
  const _CrestPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 54;
    canvas.scale(s);
    final line = Paint()..color = HudStyle.gold..style = PaintingStyle.stroke..strokeWidth = 2..strokeJoin = StrokeJoin.round;
    final shield = Path()
      ..moveTo(4, 6)
      ..lineTo(50, 6)
      ..lineTo(50, 32)
      ..cubicTo(50, 45, 40, 54, 27, 58)
      ..cubicTo(14, 54, 4, 45, 4, 32)
      ..close();
    canvas.drawPath(shield, Paint()..color = const Color(0x1AE3C27E));
    canvas.drawPath(shield, line);
    final tower = Path()
      ..moveTo(19, 42)
      ..lineTo(19, 24)
      ..lineTo(23, 21)
      ..lineTo(23, 24)
      ..lineTo(27, 21)
      ..lineTo(31, 24)
      ..lineTo(31, 21)
      ..lineTo(35, 24)
      ..lineTo(35, 42)
      ..close();
    canvas.drawPath(tower, line..strokeWidth = 1.8);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// How to play: four short steps with the game's own pictures, under the
/// gold header of the game's dialogs.
class HowToPlayDialog extends StatelessWidget {
  /// Opens the list of first steps (in the game; null on the start screen).
  final VoidCallback? onFirstSteps;

  const HowToPlayDialog({super.key, this.onFirstSteps});

  static const steps = [
    (Icons.account_balance_rounded, 'Found a city', 'Tap your settler, then "Found city".'),
    (Icons.agriculture_rounded, 'Gather & build',
        'Workers harvest wood, stone, iron and food and put up farms, camps and mines. They can harvest by themselves.'),
    (Icons.shield_rounded, 'Grow & win',
        'Research, train an army, make pacts or war. The last player or alliance standing wins.'),
    (Icons.touch_app_rounded, 'Tap to see more',
        'Tap any unit, building or tile to see what it can do. Units can be sent to a far tile.'),
  ];

  @override
  Widget build(BuildContext context) => Dialog(
        key: const ValueKey('howToPlay'),
        backgroundColor: HudStyle.panelSolid,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: const BorderSide(color: HudStyle.rim)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
              child: Row(children: [
                const Icon(Icons.menu_book_rounded, color: HudStyle.gold),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('How to play',
                      style: TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                ),
              ]),
            ),
            const Divider(height: 1, color: HudStyle.rim),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (icon, title, text) in steps)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(icon, color: HudStyle.gold, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(title,
                                style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700, fontSize: 15)),
                            const SizedBox(height: 2),
                            Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.35)),
                          ]),
                        ),
                      ]),
                    ),
                  if (onFirstSteps != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: OutlinedButton.icon(
                        key: const ValueKey('howToFirstSteps'),
                        onPressed: onFirstSteps,
                        icon: const Icon(Icons.flag_outlined),
                        label: const Text('First steps'),
                      ),
                    ),
                  const Text('The game saves itself every 15 minutes.',
                      style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                ]),
              ),
            ),
          ]),
        ),
      );
}
