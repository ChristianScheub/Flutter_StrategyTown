import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'era_chip.dart';
import 'era_view.dart';
import 'feel.dart';
import 'hud_style.dart';
import 'research_texts.dart';
import '../../l10n/engine_texts.dart';
import 'scroll_hint.dart';

/// What the moment of a new era says (the first time full screen, later a
/// banner): the era and how it stands to the rivals the player may see.
class EraMoment {
  final int era;
  final int round;

  /// "Rival 1 is level", "Rival 2 is ahead of you", "You are the first".
  final String standing;

  const EraMoment(this.era, this.round, this.standing);

  String get roman => EraRules.romanOf(era);
  String get name => eraNameIn(null, era);

  /// The moment of [me] standing in [era] in [state].
  static EraMoment of(GameState state, String me, int era) {
    final rows = [for (final r in EraView.standings(state, me)) if (r.id != me && r.seen) r];
    String names(Iterable<EraStanding> r) => r.map((e) => e.name).join(tr('common:listAnd'));
    final ahead = rows.where((r) => r.era! > era);
    final level = rows.where((r) => r.era! == era);
    final text = ahead.isNotEmpty
        ? tr('eraMomentText:aheadOfYou', count: ahead.length, args: {'names': names(ahead)})
        : level.isNotEmpty
            ? tr('eraMomentText:isLevel', count: level.length, args: {'names': names(level)})
            : rows.isEmpty
                ? tr('eraMomentText:nobodyInSight')
                : tr('eraMomentText:youAreFirst');
    return EraMoment(era, state.turn, text);
  }
}

/// The first time an era is reached: the whole screen darkens, the numeral
/// lands, the name and the standing are told. A tap skips it; it leaves by
/// itself after a few seconds. With reduced motion the numeral just appears.
class EraStamp extends StatefulWidget {
  final EraMoment moment;
  final VoidCallback onDone;

  /// How long it stays before it leaves by itself.
  final Duration? stay;

  /// The technologies the new era opens (the first few are named).
  final List<Technology> brought;

  /// Opens the research screen (null: the stamp only announces).
  final VoidCallback? onSee;

  const EraStamp({super.key, required this.moment, required this.onDone, this.stay, this.brought = const [], this.onSee});

  /// How many of [brought] are named.
  static const int named = 3;

  @override
  State<EraStamp> createState() => _EraStampState();
}

class _EraStampState extends State<EraStamp> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.forward();
    Feel.heavy();
    // With something to read it stays longer.
    _timer = Timer(widget.stay ?? Duration(seconds: widget.brought.isEmpty ? 5 : 15), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.moment;
    final still = MediaQuery.disableAnimationsOf(context);
    // A phone held sideways: smaller, and what is new side by side, so the button is in view.
    final low = MediaQuery.sizeOf(context).height < 560;
    return Material(
      color: const Color(0xE6070B10),
      child: InkWell(
        key: const ValueKey('eraStamp'),
        onTap: widget.onDone,
        child: Stack(children: [
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: StampSparks()))),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, child) {
                  final t = still ? 1.0 : Curves.easeOutBack.transform(_c.value);
                  return Opacity(
                    opacity: still ? 1 : _c.value.clamp(0.0, 1.0),
                    child: Transform.scale(scale: 1.6 - 0.6 * t, child: child),
                  );
                },
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(context.t('eraMoment:newEra'),
                      style: TextStyle(color: HudStyle.muted, fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 2)),
                  SizedBox(height: low ? 4 : 14),
                  SizedBox(
                      width: low ? 76 : 130,
                      height: low ? 62 : 110,
                      child: PopIn(
                          duration: const Duration(milliseconds: 900),
                          child: EraBadge(m.roman, size: low ? 54 : 96, key: const ValueKey('eraStampNumeral')))),
                  SizedBox(height: low ? 4 : 16),
                  Text(m.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: HudStyle.text, fontSize: low ? 24 : 34, fontWeight: FontWeight.w800)),
                  SizedBox(height: low ? 2 : 6),
                  Text(context.t('eraMoment:roundStanding', args: {'round': m.round, 'standing': m.standing}),
                      textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 16)),
                  if (widget.brought.isNotEmpty) ...[
                    SizedBox(height: low ? 8 : 16),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                    for (final t in widget.brought.take(EraStamp.named))
                      Container(
                        key: ValueKey('eraNew-${t.id}'),
                        // Side by side in a low window, else one under the other.
                        width: low ? 200 : 340,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                            color: const Color(0xFF18212D),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF2C3745))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.nameIn(context),
                              style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                          Text(techBenefit(context, t), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
                        ]),
                      ),
                    ]),
                    if (widget.brought.length > EraStamp.named)
                      Text(context.t('eraMoment:andMore', args: {'count': widget.brought.length - EraStamp.named}),
                          style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
                  ],
                  if (widget.onSee != null && widget.brought.isNotEmpty) ...[
                    SizedBox(height: low ? 6 : 12),
                    FilledButton(
                      key: const ValueKey('eraStampSee'),
                      style: FilledButton.styleFrom(
                          backgroundColor: HudStyle.gold,
                          foregroundColor: const Color(0xFF241A08),
                          minimumSize: const Size(200, 48),
                          shape: const StadiumBorder()),
                      onPressed: widget.onSee,
                      child: Text(context.t('eraMoment:seeNew'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                  // A low window has no room for the hint.
                  if (!low) ...[
                    const SizedBox(height: 28),
                    Text(context.t('eraMoment:tapToSkip'), style: TextStyle(color: HudStyle.muted, fontSize: 14)),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A few golden dots, always at the same places (no random state).
class StampSparks extends CustomPainter {
  const StampSparks();

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(3);
    final paint = Paint()..color = HudStyle.gold.withValues(alpha: 0.75);
    for (var i = 0; i < 34; i++) {
      canvas.drawCircle(Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height), 1.5 + rng.nextDouble() * 2.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant StampSparks old) => false;
}

/// The short banner of every later era: the numeral, the name, and a link to
/// the round report (when there is one). Closes by itself.
class EraBanner extends StatefulWidget {
  final EraMoment moment;
  final VoidCallback onClose;

  /// Opens the round report (null: there is none for this round).
  final VoidCallback? onReport;

  /// Opens the choice of the era gift (null: none waits).
  final VoidCallback? onGift;
  final Duration stay;

  const EraBanner(
      {super.key, required this.moment, required this.onClose, this.onReport, this.onGift, this.stay = const Duration(seconds: 7)});

  @override
  State<EraBanner> createState() => _EraBannerState();
}

class _EraBannerState extends State<EraBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Feel.medium();
    _timer = Timer(widget.stay, () {
      if (mounted) widget.onClose();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.moment;
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const ValueKey('eraBanner'),
        constraints: const BoxConstraints(maxWidth: 520, minHeight: 56),
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: HudStyle.box(color: const Color(0xF2131A24), radius: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          PopIn(child: EraBadge(m.roman, size: 36)),
          const SizedBox(width: 10),
          Flexible(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('eraMoment:reached', args: {'name': m.name}),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
              Text(context.t('eraMoment:roundStanding', args: {'round': m.round, 'standing': m.standing}),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ]),
          ),
          if (widget.onGift != null)
            FilledButton(
              key: const ValueKey('eraBannerGift'),
              style: FilledButton.styleFrom(
                  backgroundColor: HudStyle.gold,
                  foregroundColor: const Color(0xFF241A08),
                  minimumSize: const Size(0, HudStyle.touch),
                  shape: const StadiumBorder()),
              onPressed: widget.onGift,
              child: Text(context.t('eraMoment:choose'), style: TextStyle(fontWeight: FontWeight.w700)),
            )
          else if (widget.onReport != null)
            TextButton(
              key: const ValueKey('eraBannerReport'),
              onPressed: widget.onReport,
              child: Text(context.t('eraMoment:roundReport'), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
            ),
          IconButton(
            key: const ValueKey('eraBannerClose'),
            tooltip: context.t('common:close'),
            icon: const Icon(Icons.close, size: 20),
            onPressed: widget.onClose,
          ),
        ]),
      ),
    );
  }
}

/// A short banner with a mark and two lines ("Promotions", "2 to Veteran"),
/// a link to the round report when there is one, and a close button. Leaves
/// by itself.
class NoticeBanner extends StatefulWidget {
  final Widget leading;
  final String title, text;
  final VoidCallback onClose;
  final VoidCallback? onReport;

  /// Shows the place the notice is about ("Show": the view jumps there).
  final VoidCallback? onShow;

  /// The words of the "Show" button, where the short one says too little.
  final String? showLabel;
  final Duration stay;

  const NoticeBanner(
      {super.key,
      required this.leading,
      required this.title,
      required this.text,
      required this.onClose,
      this.onReport,
      this.onShow,
      this.showLabel,
      this.stay = const Duration(seconds: 6)});

  @override
  State<NoticeBanner> createState() => _NoticeBannerState();
}

class _NoticeBannerState extends State<NoticeBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    Feel.light();
    _timer = Timer(widget.stay, () {
      if (mounted) widget.onClose();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      if (widget.onShow != null) _action('noticeBannerShow', widget.showLabel ?? context.t('eraMoment:show'), widget.onShow!),
      if (widget.onReport != null) _action('noticeBannerReport', context.t('eraMoment:roundReport'), widget.onReport!),
    ];
    return Material(
      color: Colors.transparent,
      child: Container(
        key: const ValueKey('noticeBanner'),
        // Never more than a good part of the screen: with very large text it scrolls.
        constraints: BoxConstraints(maxWidth: 520, minHeight: 56, maxHeight: MediaQuery.sizeOf(context).height * 0.45),
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: HudStyle.box(color: const Color(0xF2131A24), radius: 16),
        child: IntrinsicWidth(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Only the words scroll: the close button and the two actions stay in sight.
            Flexible(
              child: Row(children: [
                PopIn(child: widget.leading),
                const SizedBox(width: 10),
                Expanded(
                  child: ScrollHint(
                    strip: true,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(widget.text, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                    ]),
                  ),
                ),
                IconButton(tooltip: context.t('common:close'), icon: const Icon(Icons.close, size: 20), onPressed: widget.onClose),
              ]),
            ),
            // The buttons have their own row: beside the text they left the title no room.
            if (actions.isNotEmpty) Wrap(alignment: WrapAlignment.end, spacing: 4, children: actions),
          ]),
        ),
      ),
    );
  }

  Widget _action(String key, String label, VoidCallback onPressed) => TextButton(
        key: ValueKey(key),
        style: TextButton.styleFrom(minimumSize: const Size(64, HudStyle.touch), foregroundColor: HudStyle.gold),
        onPressed: onPressed,
        child: Text(label, style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w700)),
      );
}
