import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'hud_style.dart';
import 'mission_stars.dart';

/// What the end of [state] means for the people at the screen.
class GameOverText {
  final bool victory;
  final String title;
  final String text;

  const GameOverText(this.victory, this.title, this.text);

  factory GameOverText.of(GameState state) {
    final winners = state.winnerIds;
    final humanWon = winners.any(state.playerManager.isHumanPlayer);
    final names = winners.map((id) => state.playerManager.getPlayer(id)?.name ?? id).join(tr('common:listAnd'));
    switch (state.victoryKind) {
      case VictoryKind.research:
        return GameOverText(
            humanWon,
            humanWon ? tr('gameOverText:researchVictory') : tr('gameOverText:defeat'),
            tr('gameOverText:researchVictoryFor', args: {'names': names, 'turn': state.turn}));
      case VictoryKind.mission:
        return GameOverText(
            humanWon,
            humanWon ? tr('gameOverText:victory') : tr('gameOverText:defeat'),
            tr(humanWon ? 'gameOverText:missionWon' : 'gameOverText:missionLost', args: {'turn': state.turn}));
      case VictoryKind.conquest:
      case null:
        break;
    }
    final title = humanWon ? tr('gameOverText:victory') : tr('gameOverText:defeat');
    final text = humanWon
        ? (winners.length > 1
            ? tr('gameOverText:allianceWon', args: {'turn': state.turn})
            : tr('gameOverText:soloWon', args: {'turn': state.turn}))
        : (realmFell(state) ??
            (winners.isNotEmpty
                ? tr('gameOverText:takenOver', count: winners.length, args: {'names': names})
                : tr('gameOverText:noHumanLeft', args: {'turn': state.turn})));
    return GameOverText(humanWon, title, text);
  }

  /// That a person's realm has just passed on because a captured capital was
  /// kept (see [CapitalRules]); null when nothing like that happened. [player]:
  /// only theirs.
  static String? realmFell(GameState state, [String? player]) {
    for (final n in state.events.capitalNews.reversed) {
      // Only a countdown that ran out: a realm with nothing left was wiped out, not outlasted.
      if (n.kind != CapitalNewsKind.fell || n.round < state.turn - 1 || n.round < n.lastRound) continue;
      if (player != null ? n.loser != player : !state.playerManager.isHumanPlayer(n.loser)) continue;
      return tr('gameEnd:capitalFell',
          args: {'holder': state.playerManager.getPlayer(n.holder)?.name ?? n.holder, 'turn': state.turn});
    }
    return null;
  }
}

/// The end of a game on the 3D map: a full screen card that rises out of a
/// darkened map. A victory rains gold and coloured confetti and shines a slow
/// halo behind the title; a defeat lets grey ash drift down.
class GameOver3D extends StatefulWidget {
  final bool victory;
  final String title;
  final String text;
  final VoidCallback onClose;
  final VoidCallback onNewGame;

  /// What the second button says; null: "New game".
  final String? newGameLabel;

  /// Stars of a won mission (0 to 3); null: not a mission.
  final int? stars;

  /// Opens the statistics of the game that ended; null: no such button.
  final VoidCallback? onStats;

  const GameOver3D({
    super.key,
    required this.victory,
    required this.title,
    required this.text,
    required this.onClose,
    required this.onNewGame,
    this.onStats,
    this.newGameLabel,
    this.stars,
  });

  /// Whether the screen is up (the end can be reported twice: by the turn
  /// that ended the game and by the end turn button).
  static bool _showing = false;

  /// Shows the screen over everything in [context]'s navigator (once).
  static Future<void> show(
    BuildContext context, {
    required bool victory,
    required String title,
    required String text,
    required VoidCallback onNewGame,
    void Function(BuildContext context)? onStats,
    String? newGameLabel,
    int? stars,
  }) async {
    if (_showing) return;
    _showing = true;
    try {
      await Navigator.of(context).push(PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 500),
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (routeContext, _, __) => Theme(
          data: HudStyle.theme(Theme.of(context)),
          child: GameOver3D(
            victory: victory,
            title: title,
            text: text,
            newGameLabel: newGameLabel,
            stars: stars,
            onClose: () => Navigator.of(routeContext).pop(),
            onNewGame: () {
              Navigator.of(routeContext).pop();
              onNewGame();
            },
            onStats: onStats == null ? null : () => onStats(routeContext),
          ),
        ),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      ));
    } finally {
      _showing = false;
    }
  }

  @override
  State<GameOver3D> createState() => _GameOver3DState();
}

class _GameOver3DState extends State<GameOver3D> with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  late List<_Flake> _flakes;

  /// Its own fixed seed: decoration only, never the game's random numbers.
  static List<_Flake> _makeFlakes(bool victory) {
    final random = math.Random(victory ? 7 : 11);
    return List.generate(victory ? 90 : 110, (_) => _Flake(random, victory));
  }

  @override
  void didUpdateWidget(GameOver3D old) {
    super.didUpdateWidget(old);
    if (old.victory != widget.victory) {
      _flakes = _makeFlakes(widget.victory);
      _clock.forward(from: 0);
    }
  }

  @override
  void initState() {
    super.initState();
    _flakes = _makeFlakes(widget.victory);
    _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60))..forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.victory ? HudStyle.gold : const Color(0xFFB9C0C9);
    return Material(
      type: MaterialType.transparency,
      child: Stack(fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.1,
              colors: widget.victory
                  ? const [Color(0x99201A0C), Color(0xE6080B10)]
                  : const [Color(0xB3121417), Color(0xF0050607)],
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _SkyPainter(_clock, _flakes, widget.victory),
          ),
        ),
        Center(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, child) {
              final t = (_clock.value * 60 / 0.7).clamp(0.0, 1.0);
              final rise = Curves.easeOutBack.transform(t);
              return Opacity(
                opacity: Curves.easeOut.transform(t),
                child: Transform.translate(
                  offset: Offset(0, 40 * (1 - rise)),
                  child: Transform.scale(scale: 0.85 + 0.15 * rise, child: child),
                ),
              );
            },
            child: _card(context, accent),
          ),
        ),
      ]),
    );
  }

  Widget _card(BuildContext context, Color accent) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
          decoration: HudStyle.box(radius: 18, color: HudStyle.panelSolid),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              widget.victory ? Icons.emoji_events : Icons.flag_outlined,
              size: 56,
              color: accent,
              shadows: [Shadow(color: accent.withValues(alpha: 0.6), blurRadius: 24)],
            ),
            const SizedBox(height: 10),
            Text(
              widget.title,
              key: const Key('gameOverTitle'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                shadows: [Shadow(color: accent.withValues(alpha: 0.5), blurRadius: 18)],
              ),
            ),
            if (widget.stars != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MissionStars(widget.stars!, size: 34),
              ),
            const SizedBox(height: 12),
            Text(
              widget.text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: HudStyle.text, fontSize: 15, height: 1.35),
            ),
            const SizedBox(height: 22),
            Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
              TextButton(
                onPressed: widget.onClose,
                style:
                    TextButton.styleFrom(foregroundColor: HudStyle.muted, minimumSize: const Size(96, HudStyle.touch)),
                child: Text(context.t('common:close')),
              ),
              if (widget.onStats != null)
                OutlinedButton.icon(
                  key: const ValueKey('gameOverStats'),
                  onPressed: widget.onStats,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(120, HudStyle.touch)),
                  icon: const Icon(Icons.bar_chart),
                  label: Text(context.t('gameOver3d:statistics')),
                ),
              FilledButton.icon(
                onPressed: widget.onNewGame,
                style: FilledButton.styleFrom(minimumSize: const Size(140, HudStyle.touch)),
                icon: const Icon(Icons.replay),
                label: Text(widget.newGameLabel ?? context.t('gameOver3d:newGame')),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// The sky of the end of a game: confetti and a halo of rays for a victory, drifting ash for a defeat. Decoration only.
class EndSky extends StatefulWidget {
  final bool victory;

  const EndSky({super.key, required this.victory});

  @override
  State<EndSky> createState() => _EndSkyState();
}

class _EndSkyState extends State<EndSky> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  late List<_Flake> _flakes = _GameOver3DState._makeFlakes(widget.victory);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Without motion nothing falls.
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating && !_clock.isCompleted) {
      _clock.forward();
    }
  }

  @override
  void didUpdateWidget(EndSky old) {
    super.didUpdateWidget(old);
    if (old.victory != widget.victory) _flakes = _GameOver3DState._makeFlakes(widget.victory);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
      child: RepaintBoundary(child: CustomPaint(painter: _SkyPainter(_clock, _flakes, widget.victory))));
}

/// One piece of confetti or ash, placed by its own random numbers.
class _Flake {
  final double x, phase, delay, speed, sway, swayRate, spin, size;
  final Color color;

  _Flake(math.Random r, bool victory)
      : x = r.nextDouble(),
        // Ash is already in the air, confetti bursts in from the top.
        phase = victory ? 0 : r.nextDouble() * 1.2,
        delay = victory ? r.nextDouble() * 2.5 : 0,
        speed = victory ? 0.16 + r.nextDouble() * 0.14 : 0.04 + r.nextDouble() * 0.05,
        sway = 6 + r.nextDouble() * 22,
        swayRate = 1 + r.nextDouble() * 2.5,
        spin = (r.nextDouble() - 0.5) * 10,
        size = victory ? 4 + r.nextDouble() * 5 : 1.5 + r.nextDouble() * 2.5,
        color = victory
            ? _confetti[r.nextInt(_confetti.length)]
            : Color.lerp(const Color(0x66C8CCD2), const Color(0x33707780), r.nextDouble())!;

  static const _confetti = [
    Color(0xFFE3C27E),
    Color(0xFFF4E2A8),
    Color(0xFF5B9BE6),
    Color(0xFFE66B5B),
    Color(0xFF8FD48A),
    Color(0xFFFFFFFF),
  ];
}

class _SkyPainter extends CustomPainter {
  final Animation<double> clock;
  final List<_Flake> flakes;
  final bool victory;

  _SkyPainter(this.clock, this.flakes, this.victory) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = clock.value * 60;
    final centre = size.center(Offset(0, -size.height * 0.08));
    if (victory) {
      // A slowly turning halo of light rays behind the card.
      final rays = Paint()..color = const Color(0x14FFE7A8);
      final reach = size.longestSide * 0.7;
      final glow = (seconds / 0.8).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(seconds * 0.06);
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6;
        final path = Path()
          ..moveTo(0, 0)
          ..lineTo(math.cos(a - 0.09) * reach, math.sin(a - 0.09) * reach)
          ..lineTo(math.cos(a + 0.09) * reach, math.sin(a + 0.09) * reach)
          ..close();
        canvas.drawPath(path, rays..color = Color.fromRGBO(255, 231, 168, 0.06 * glow));
      }
      canvas.restore();
    }
    final paint = Paint();
    for (final f in flakes) {
      final t = seconds - f.delay;
      if (t < 0) continue;
      // Confetti falls once and then keeps falling in a loop; ash drifts.
      final fall = (f.phase + t * f.speed) % 1.25 - 0.1;
      final y = fall * size.height;
      final x = f.x * size.width + math.sin(t * f.swayRate) * f.sway;
      paint.color = f.color;
      if (victory) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(t * f.spin);
        // A flat piece that turns over: its width follows a cosine.
        final w = f.size * (0.25 + 0.75 * math.cos(t * f.spin * 0.7).abs());
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: f.size * 0.6), paint);
        canvas.restore();
      } else {
        canvas.drawCircle(Offset(x, y), f.size, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.flakes != flakes || old.victory != victory;
}
