import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_texts.dart';
import '../../services/developer_mode.dart';
import '../../services/save_game_service.dart';
import '../../services/settings_service.dart';
import '../../ui3d/codex/codex_window.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/scroll_hint.dart';
import '../../services/store/full_version.dart';
import '../about/about_window.dart';
import '../store/full_version_window.dart';
import 'start_backdrop.dart';
import 'start_flow.dart';
import '../../widgets/music_window.dart';

/// The first screen: Continue (the newest autosave or quick save, when there is one), New free game,
/// Campaign, Scenario Game, Load game and How to play, in front of the 3D landscape. Without a saved game
/// the Campaign comes first, as the big button. A low landscape window (a phone on its side) shows the title
/// on the left and the menu on the right; wherever the height is still too little, the screen scrolls.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  Map<String, dynamic>? _latest;
  bool _loaded = false;

  /// Nothing was ever saved or won here: the hint for a new player shows.
  bool _newHere = false;
  bool _anySaves = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    FullVersion.instance.addListener(_bought);
  }

  @override
  void dispose() {
    FullVersion.instance.removeListener(_bought);
    super.dispose();
  }

  void _bought() => setState(() {});

  Future<void> _refresh() async {
    final latest = await SaveGameService.latestAutoOrQuickSave(running: true);
    final anySaves = (await SaveGameService.getSaveList()).isNotEmpty;
    final newHere = latest == null && !anySaves && (await SettingsService.loadCampaignStars()).isEmpty;
    if (!mounted) return;
    setState(() {
      _newHere = newHere;
      _anySaves = anySaves;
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
      if (s['round'] != null) context.t('common:round', args: {'number': s['round'] as Object}),
      if (s['players'] != null) context.t('common:players', count: s['players'] as int),
      _ago(s['timestamp'] as String?),
    ].where((p) => p.isNotEmpty);
    return parts.join(' · ');
  }

  String _ago(String? iso) {
    final t = DateTime.tryParse(iso ?? '');
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return context.t('start:savedJustNow');
    if (d.inMinutes < 60) return context.t('start:savedMinutesAgo', count: d.inMinutes);
    if (d.inHours < 24) return context.t('start:savedHoursAgo', count: d.inHours);
    return context.t('start:savedDaysAgo', count: d.inDays);
  }

  /// The encyclopedia on its start pages; there is no game to tell what is researched.
  void _howToPlay() => CodexWindow.open(context);

  /// [gap] is the room between two entries: less in a low window, so that they all fit.
  Widget _menu(double width, {double gap = 12}) {
    final line = _continueLine;
    return SizedBox(
      width: width,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!_loaded)
          const SizedBox(height: 68)
        else if (_latest != null) ...[
          _Primary(
            key: const ValueKey('continue'),
            title: context.t('start:continue'),
            subtitle: line,
            onTap: () => _go(() => StartFlow.continueGame(context, ref)),
          ),
          SizedBox(height: gap),
        ] else if (_newHere) ...[
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: Container(
              key: const ValueKey('new-here'),
              padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
              decoration: const BoxDecoration(border: Border(left: BorderSide(color: HudStyle.gold, width: 3))),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: context.t('start:newHere'), style: const TextStyle(color: HudStyle.gold)),
                TextSpan(text: context.t('start:newHereText')),
              ])),
            ),
          ),
        ],
        if (_loaded && _latest == null) ...[
          _Primary(
              key: const ValueKey('campaign'),
              title: context.t('start:campaign'),
              subtitle: context.t('start:learnStepByStep'),
              onTap: () => _go(() => StartFlow.campaign(context, ref))),
          SizedBox(height: gap),
          _MenuButton(key: const ValueKey('new-game'), label: context.t('start:newFreeGame'), onTap: () => _go(() => StartFlow.newGame(context, ref))),
        ] else ...[
          _MenuButton(key: const ValueKey('new-game'), label: context.t('start:newFreeGame'), onTap: () => _go(() => StartFlow.newGame(context, ref))),
          SizedBox(height: gap),
          _MenuButton(key: const ValueKey('campaign'), label: context.t('start:campaign'), onTap: () => _go(() => StartFlow.campaign(context, ref))),
        ],
        SizedBox(height: gap),
        _MenuButton(
            key: const ValueKey('scenario-game'),
            label: context.t('start:scenarioGame'),
            locked: !FullVersion.access.scenarios,
            onTap: () => _go(() => StartFlow.scenarioGame(context, ref))),
        if (_anySaves) ...[
          SizedBox(height: gap),
          _MenuButton(key: const ValueKey('load-game'), label: context.t('start:loadGame'), onTap: () => _go(() => StartFlow.loadGame(context, ref))),
        ],
        SizedBox(height: gap),
        _MenuButton(key: const ValueKey('how-to-play'), label: context.t('start:howToPlay'), onTap: _howToPlay),
        if (!FullVersion.access.full) ...[
          SizedBox(height: gap),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('full-version'),
              style: TextButton.styleFrom(minimumSize: const Size(fullVersionTouch, fullVersionTouch)),
              onPressed: () => _go(() => FullVersionWindow.show(context)),
              icon: const FullVersionLock(),
              label: Text(context.t('fullVersion:title')),
            ),
          ),
        ],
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
          final sideBySide = c.maxWidth > c.maxHeight && c.maxHeight < 640;
          final wide = sideBySide || c.maxWidth >= 700;
          // The way to "About & legal": in the line of the crest (top right), in a low window under the title, so that it
          // is never over the title or the menu and scrolls with what it stands by.
          final music = Semantics(
            button: true,
            label: context.t('music:title'),
            child: HudButton(
              key: const ValueKey('music'),
              icon: Icons.music_note,
              tooltip: context.t('music:title'),
              size: 48,
              onPressed: () => MusicWindow.show(context),
            ),
          );
          final info = Semantics(
            button: true,
            label: context.t('about:tooltip'),
            child: HudButton(
              key: const ValueKey('about'),
              icon: Icons.info_outline,
              tooltip: context.t('about:tooltip'),
              size: 48,
              onPressed: () => AboutWindow.open(context),
            ),
          );
          // "Dev Mode" stands on the free side of the two buttons (right of them in a low window, else left), so that
          // they stay where they are.
          final devMode = ValueListenableBuilder<bool>(
            valueListenable: DeveloperMode.instance,
            builder: (context, on, _) => !on
                ? const SizedBox.shrink()
                : Padding(
                    padding: EdgeInsets.only(left: sideBySide ? 12 : 0, right: sideBySide ? 0 : 12),
                    // Smaller where the room beside the buttons is too narrow for very large text.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(context.t('start:devMode'),
                          key: const ValueKey('dev-mode'),
                          style: const TextStyle(color: HudStyle.bad, fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                  ),
          );
          final about = Row(mainAxisSize: MainAxisSize.min, children: [
            if (!sideBySide) Flexible(child: devMode),
            music,
            const SizedBox(width: 8),
            info,
            if (sideBySide) Flexible(child: devMode),
          ]);
          final title = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (sideBySide)
              const _Crest()
            else
              Padding(
                padding: EdgeInsets.only(right: wide ? 24 : 0),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const _Crest(), Flexible(child: about)]),
              ),
            const SizedBox(height: 10),
            // The name stays one word on one line: it gets smaller where it is too wide (a narrow column, large text).
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(context.t('start:title'),
                  softWrap: false,
                  style: TextStyle(fontFamily: 'Georgia', fontSize: wide ? 40 : 34, height: 1.05, letterSpacing: 4, color: HudStyle.gold, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 10),
            Text(context.t('start:tagline'), style: const TextStyle(color: HudStyle.muted, fontSize: 15, letterSpacing: .5)),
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
              child: sideBySide
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(child: Align(alignment: Alignment.centerLeft, child: SingleChildScrollView(child: title))),
                            Padding(padding: const EdgeInsets.only(bottom: 8), child: about),
                          ]),
                        ),
                        const SizedBox(width: 24),
                        SizedBox(
                          width: math.min(320, c.maxWidth * .45),
                          child: _Scrollable(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [_menu(double.infinity, gap: 8)]),
                          ),
                        ),
                      ]),
                    )
                  : wide
                      ? _Scrollable(
                          padding: const EdgeInsets.only(left: 80, top: 24, bottom: 24),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [title, const SizedBox(height: 40), _menu(320)]),
                        )
                      : _Scrollable(
                          // Very large text needs the room above the title, so that the way on stays in view.
                          padding: EdgeInsets.fromLTRB(24, MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 12 : 36, 24, 28),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            title,
                            // Keeps the menu off the tagline once there is no room left between them.
                            Padding(padding: const EdgeInsets.only(top: 8), child: _menu(double.infinity)),
                          ]),
                        ),
            ),
          ]);
        }),
      ),
    );
  }
}

/// [child] with at least the height there is, so that it can place itself in it; it scrolls when it needs more.
class _Scrollable extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;
  const _Scrollable({required this.padding, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => ScrollHint(
          padding: padding,
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: math.max(0, c.maxHeight - padding.vertical)), child: child),
        ),
      );
}

class _Primary extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _Primary({super.key, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        // At least this high: large text or a longer language makes it grow instead of being cut.
        constraints: const BoxConstraints(minHeight: 68),
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            // The round ends of the 68 high button, also when it grows: a pill would cut into the text.
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(34))),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 18)),
            if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400)),
          ]),
        ),
      );
}

class _MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool locked;
  const _MenuButton({super.key, required this.label, required this.onTap, this.locked = false});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
          child: locked
              ? Row(children: [Expanded(child: Text(label, style: const TextStyle(fontSize: 16))), const SizedBox(width: 8), const FullVersionLock()])
              : Text(label, style: const TextStyle(fontSize: 16)),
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
