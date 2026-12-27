import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'game_over_3d.dart';
import 'hud_style.dart';
import 'scroll_hint.dart';
import 'mission_stars.dart';
import 'share_chart.dart';
import '../../l10n/player_names.dart';
import 'allies.dart';

/// Whose end it is: a person who won (the one at the screen first), else the player at the screen if a person, else
/// the first person in the game.
String endViewer(GameState state) {
  final current = state.currentPlayerId;
  final people = state.playerManager.isHumanPlayer;
  final winners = state.winnerIds;
  if (winners.contains(current) && people(current)) return current;
  final winner = winners.where(people).firstOrNull;
  if (winner != null) return winner;
  if (people(current)) return current;
  return state.playerManager.humanPlayers.firstOrNull?.id ?? current;
}

/// Where the capital of [me] is or was: the capital it has, else the one that was captured from it (see
/// [CapitalRules]), else the oldest own city, else the first city that was taken from [me]; null: the view stays.
Position? endPosition(GameState state, String me) {
  final capital = CityArea.capitalOf(state, me);
  if (capital != null) return capital.position;
  final taken = state.events.capitalNews.where((n) => n.kind == CapitalNewsKind.taken && n.loser == me).lastOrNull;
  if (taken != null) {
    for (final c in state.events.captures.reversed) {
      if (c.victim == me && c.cityName == taken.cityName) return Position(x: c.x, y: c.y);
    }
  }
  // The buildings are in the order they were made (a conquered city keeps its place, so it can be the oldest).
  for (final b in state.buildings) {
    if (b is CityCenter && b.ownerID == me) return b.position;
  }
  for (final c in state.events.captures) {
    if (c.victim == me) return Position(x: c.x, y: c.y);
  }
  return null;
}

/// One goal of a mission at its end.
typedef EndGoal = ({String text, bool met, bool bonus});

/// What the end screen says about a finished game.
class GameEndData {
  final bool victory;

  /// The huge word of the first moment and the line under it.
  final String word, wordSub;

  /// Why the game is over.
  final String why;

  /// The line under the map while the camera flies (null: none).
  final String? realm;

  /// Stars of a won mission (null: not a won mission).
  final int? stars;

  /// Whether the sky celebrates or mourns; false: neither.
  final bool festive;
  final List<EndGoal> goals;

  /// Who won together with the player (names), for an alliance.
  final List<String> allies;

  /// The numbers of the game: what, and how much.
  final List<(String, int)> numbers;

  final List<RoundStats> history;
  final List<String> ids;
  final Map<String, Color> colors;
  final Map<String, String> names;
  final String me;

  const GameEndData({
    required this.victory,
    required this.word,
    required this.wordSub,
    required this.why,
    required this.numbers,
    required this.history,
    required this.ids,
    required this.colors,
    required this.names,
    required this.me,
    this.realm,
    this.stars,
    this.festive = true,
    this.goals = const [],
    this.allies = const [],
    this.epilogue,
  });

  /// The closing words of a campaign chapter whose last mission was just won (null otherwise).
  final String? epilogue;

  factory GameEndData.of(GameState state) {
    final result = GameOverText.of(state);
    final me = endViewer(state);
    final player = state.playerManager.getPlayer(me);
    final winners = state.winnerIds;
    final mission = state.victoryKind == VictoryKind.mission;
    final verdict = state.scenario?.objectives?.verdict;
    final alive = !state.isEliminated(me);
    final gaveUp = !mission && player?.isActive == false;

    // A battle that cannot be won: getting the army away is the success, and nothing celebrates it.
    final battle = mission ? ObjectiveLibrary.of(state.scenario!.id).battle : null;
    final saved = result.victory && battle != null && battle.breaks == null;
    final savedKey = 'campaign:${state.scenario?.id}.won';

    // The same colours as the map and the statistics.
    final colors = OwnerColors.of({
      for (final u in state.units)
        if (u.ownerID != me) u.ownerID,
      for (final b in state.buildings)
        if (b.ownerID != me) b.ownerID,
    });
    final history = [
      ...state.history,
      TurnService.withRoundStats(state.copyWith(history: const []), state.turn).history.single,
    ];
    final ranking = StatsService.ranking(state);
    final ids = <String>{
      for (final s in ranking) s.playerId,
      for (final r in history) ...r.players.keys,
    }.toList();

    var cities = 0;
    for (final b in state.buildings) {
      if (b is CityCenter && b.ownerID == me) cities++;
    }
    // Whoever is out has no city left: the most they ever had is what counts.
    var most = cities;
    for (final r in history) {
      most = math.max(most, r.players[me]?.cities ?? 0);
    }

    final rivals = [
      for (final id in state.activePlayerIds)
        if (!state.playerManager.isHumanPlayer(id)) id,
    ];
    final String? realm = alive && cities > 0
        ? tr('gameEnd:realm', count: cities)
        : (!result.victory && winners.isEmpty && rivals.length > 1
            ? tr('gameEnd:fightOn', count: rivals.length)
            : null);

    return GameEndData(
      victory: result.victory,
      word: saved ? tr('$savedKey.word') : result.victory ? tr('gameOverText:victory') : tr('gameOverText:defeat'),
      festive: !saved,
      wordSub: saved
          ? tr('$savedKey.sub')
          : mission
          ? tr(result.victory ? 'gameEnd:missionWon' : 'gameEnd:missionFailed')
          : (result.victory
              ? tr(winners.length > 1 ? 'gameEnd:youWonTogether' : 'gameEnd:youWon')
              : tr('gameEnd:youLost')),
      why: saved
          ? tr('$savedKey.why', args: {'turn': state.turn})
          : gaveUp
          ? tr('giveUp:ended', args: {'turn': state.turn})
          : !alive && !mission && winners.isEmpty
              ? GameOverText.realmFell(state, me) ?? tr('gameEnd:outInRound', args: {'turn': state.turn})
              : [result.text, if (mission && !result.victory) ..._whyFailed(state)].join('\n'),
      realm: realm,
      stars: verdict != null && verdict.won ? verdict.stars : null,
      goals: _goalsOf(state),
      epilogue: state.scenario == null ? null : chapterEpilogue(state.scenario!.id, won: verdict?.won ?? false),
      allies: [
        if (result.victory && winners.length > 1)
          for (final id in winners)
            if (id != me) playerNameIn(state, id),
      ],
      numbers: [
        (tr('gameEnd:rounds'), state.turn),
        (alive ? tr('gameEnd:cities') : tr('gameEnd:mostCities'), alive ? cities : most),
        (tr('gameEnd:destroyed'), player?.kills ?? 0),
        (tr('gameEnd:lost'), player?.losses ?? 0),
      ],
      history: history,
      ids: ids,
      colors: {for (final id in ids) id: colors.of(id, own: id == me)},
      names: {for (final id in ids) id: id == me ? tr('gameEnd:you') : Allies.named(state, me, id, playerNameIn(state, id))},
      me: me,
    );
  }

  /// The closing words shown when [missionId] was [won]: only for the last mission of its chapter and only when the
  /// chapter has them ([lookup] is the translation, replaced by the tests).
  static String? chapterEpilogue(String missionId, {required bool won, String Function(String key)? lookup}) {
    final chapter = Campaign.chapters.where((c) => c.missions.last.id == missionId).firstOrNull;
    if (!won || chapter == null) return null;
    final key = 'campaign:chapters.${chapter.id}.epilogue';
    final text = lookup == null ? tr(key, fallback: '') : lookup(key);
    return text.isEmpty ? null : text;
  }

  /// What made a mission fail, under the line that it did: the defeat condition that holds, in the words of the briefing
  /// (`campaign:<mission>.lose.n`), or the round limit. Nothing where neither says it.
  static List<String> _whyFailed(GameState state) {
    final progress = state.scenario?.objectives;
    final id = state.scenario?.id;
    if (progress == null || id == null) return const [];
    final definition = ObjectiveLibrary.of(id);
    // As the game stood in the round that was judged: the enemy's turn ends a round after the verdict. A verdict at the
    // end of a round was judged with the next round already counted, so that is asked where the first finds nothing.
    final round = progress.verdict?.round ?? state.turn;
    final view = ObjectiveView(state.copyWith(turn: round), progress, round);
    final held = [view, ObjectiveView(state, progress, round)]
        .expand((v) => [for (var i = 0; i < definition.defeat.length; i++) if (definition.defeat[i].holds(v)) i])
        .firstOrNull;
    if (held != null) {
      final line = tr('campaign:$id.lose.${held + 1}', fallback: '');
      return line.isEmpty ? const [] : [tr('gameEnd:failedBecause'), line];
    }
    final limit = definition.roundLimit;
    return limit != null && view.round >= limit ? [tr('gameEnd:roundLimitReached')] : const [];
  }

  static List<EndGoal> _goalsOf(GameState state) {
    final mission = state.scenario?.objectives;
    final id = state.scenario?.id;
    if (mission == null || id == null) return const [];
    final definition = ObjectiveLibrary.of(id);
    // Judged in the round the engine judged them, not in the one that began since.
    final view = ObjectiveView(state, mission, mission.verdict?.round ?? state.turn);
    final stage = definition.stages.where((s) => s.id == mission.stage).firstOrNull;
    return [
      for (final g in stage?.goals ?? const <Goal>[])
        (text: tr('campaign:$id.goal.${g.id}'), met: g.when.holds(view), bonus: false),
      for (final g in definition.stars)
        (text: tr('campaign:$id.goal.${g.id}'), met: (mission.verdict?.won ?? false) && g.when.holds(view), bonus: true),
    ];
  }
}

enum _Phase { word, flight, end }

/// The end of a game, over the map: first one huge word, then the camera flies home while the sky celebrates or
/// mourns, then the word, the reason, the numbers, the share of the score and where to go from here. A tap skips the
/// show; without motion (or [instant]) only the end is shown.
class GameEndScreen extends StatefulWidget {
  final GameEndData data;
  final bool instant;

  /// The round a loaded, already finished game ended in (null: it ended just now).
  final int? loadedRound;

  /// What the main button says; null: there is none (the last chapter has no next one).
  final String? primaryLabel;

  /// Show the world: called once when the flight starts; [animate] false: be there at once.
  final void Function(bool animate) onFlight;
  /// Where to go from here.
  final void Function(BuildContext context) onPrimary;
  final void Function(BuildContext context) onStats;
  final void Function(BuildContext context) onMenu;

  /// Takes back the giving up that ended the game; null: there is nothing to take back.
  final void Function(BuildContext context)? onUndo;

  const GameEndScreen({
    super.key,
    required this.data,
    this.primaryLabel,
    required this.onFlight,
    required this.onPrimary,
    required this.onStats,
    required this.onMenu,
    this.onUndo,
    this.instant = false,
    this.loadedRound,
  });

  /// The screen that is up (the end can be reported twice). Asked of the route, not a flag: a navigator that is torn
  /// down never completes its pages.
  static Route<void>? _route;
  static bool get showing => (_route?.isActive ?? false) && (_route?.navigator?.mounted ?? false);

  /// Shows the screen over everything (once); completes when it is left.
  static Future<void> show(BuildContext context, GameEndScreen Function() screen) async {
    if (showing) return;
    final theme = HudStyle.theme(Theme.of(context));
    final route = _route = PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => Theme(data: theme, child: screen()),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    );
    await Navigator.of(context).push(route);
  }

  /// How long the word stands alone, and the whole show.
  static const wordTime = Duration(milliseconds: 1200), showTime = Duration(milliseconds: 3000);

  @override
  State<GameEndScreen> createState() => _GameEndScreenState();
}

class _GameEndScreenState extends State<GameEndScreen> with TickerProviderStateMixin {
  late final AnimationController _show;

  /// The sheet rises; its buttons answer only after it has settled.
  late final AnimationController _rise;
  _Phase _phase = _Phase.word;
  bool _flown = false, _started = false;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(vsync: this, duration: GameEndScreen.showTime)
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish(animate: true);
      });
    _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) setState(() {});
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.instant || MediaQuery.disableAnimationsOf(context)) {
      _phase = _Phase.end;
      _rise.value = 1;
      _fly(animate: false);
    } else {
      _show.forward();
    }
  }

  @override
  void dispose() {
    _show.dispose();
    _rise.dispose();
    super.dispose();
  }

  Duration get _elapsed => GameEndScreen.showTime * _show.value;

  void _tick() {
    if (_phase == _Phase.word && _elapsed >= GameEndScreen.wordTime) {
      setState(() => _phase = _Phase.flight);
      _fly(animate: true);
    }
  }

  void _fly({required bool animate}) {
    if (_flown) return;
    _flown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFlight(animate);
    });
  }

  void _finish({required bool animate}) {
    if (!mounted || _phase == _Phase.end) return;
    _fly(animate: false);
    setState(() => _phase = _Phase.end);
    _rise.forward();
  }

  /// A tap skips the show, but not the one that ended the turn.
  void _skip() {
    if (_elapsed < const Duration(milliseconds: 400)) return;
    _show.stop();
    _finish(animate: false);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return Material(
      type: MaterialType.transparency,
      child: Stack(fit: StackFit.expand, children: [
        _shade(),
        if (data.festive) EndSky(victory: data.victory),
        if (_phase == _Phase.flight && data.victory && data.festive) _Fireworks(progress: _show),
        if (_phase != _Phase.end)
          GestureDetector(
              key: const ValueKey('gameEndSkip'),
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: SafeArea(child: _phase == _Phase.word ? _wordView() : _flightView()))
        else
          SafeArea(child: _endView(context)),
      ]),
    );
  }

  /// The dimming over the map: dark for the word, thin while the camera flies, at the top and bottom at the end. A
  /// defeat drains the colour and has a red edge.
  Widget _shade() {
    final data = widget.data;
    final centre = switch (_phase) {
      _Phase.word => data.victory ? const Color(0x99201A0C) : const Color(0xB3121417),
      _Phase.flight => data.victory ? const Color(0x00000000) : const Color(0x55121417),
      _Phase.end => data.victory ? const Color(0x22000000) : const Color(0x66121417),
    };
    final edge = data.victory
        ? (_phase == _Phase.word ? const Color(0xE6080B10) : const Color(0x80080B10))
        : (_phase == _Phase.word ? const Color(0xF0250708) : const Color(0xB3250708));
    return IgnorePointer(
      child: DecoratedBox(
          decoration: BoxDecoration(gradient: RadialGradient(radius: 1.1, colors: [centre, edge]))),
    );
  }

  Color get _accent => widget.data.victory ? HudStyle.gold : const Color(0xFFD6DCE3);

  Widget _word(double size) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          widget.data.word.toUpperCase(),
          key: const Key('gameOverTitle'),
          style: TextStyle(
            color: _accent,
            fontSize: size,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            shadows: [
              Shadow(color: _accent.withValues(alpha: 0.55), blurRadius: 24),
              const Shadow(color: Color(0xCC000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
        ),
      );

  Widget _line(String text, {double size = 15, FontWeight weight = FontWeight.w600}) => Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
            color: HudStyle.text,
            fontSize: size,
            fontWeight: weight,
            height: 1.3,
            shadows: const [Shadow(color: Color(0xE6000000), blurRadius: 8)]),
      );

  Widget _skipHint() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _line(context.t('gameEnd:tapToSkip'), size: 12, weight: FontWeight.w500),
      );

  Widget _wordView() => Column(children: [
        const Spacer(flex: 2),
        AnimatedBuilder(
          animation: _show,
          builder: (context, child) {
            // The word slams in: from large to its size.
            final t = Curves.easeOutBack.transform((_elapsed.inMilliseconds / 450).clamp(0.0, 1.0));
            return Transform.scale(scale: 2.2 - 1.2 * t, child: child);
          },
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _word(72)),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _line(widget.data.wordSub.toUpperCase(), size: 20, weight: FontWeight.w800),
        ),
        const Spacer(flex: 3),
        _skipHint(),
      ]);

  Widget _flightView() => Column(children: [
        const SizedBox(height: 24),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _word(44)),
        const Spacer(),
        if (widget.data.realm != null) _line(widget.data.realm!, size: 17),
        const SizedBox(height: 16),
        _skipHint(),
      ]);

  Widget _endView(BuildContext context) {
    final data = widget.data;
    final largeText = MediaQuery.textScalerOf(context).scale(10) >= 13;
    if (data.epilogue != null) return _epilogueView(context);
    return LayoutBuilder(builder: (context, box) {
      // Too low for a fixed head and a sheet with its own scrolling: then the whole end scrolls.
      final low = largeText || box.maxHeight < 560;
      final sheet = SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: _rise, curve: Curves.easeOutCubic)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: low ? double.infinity : box.maxHeight * 0.64),
          child: _sheet(context, scrolls: !low),
        ),
      );
      final children = [
        const SizedBox(height: 14),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _word(44)),
        Padding(padding: const EdgeInsets.fromLTRB(24, 2, 24, 0), child: _line(data.why, size: 14)),
        if (widget.loadedRound != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _line(context.t('gameEnd:loaded', args: {'turn': widget.loadedRound!}), size: 12),
          ),
        if (data.stars != null) Padding(padding: const EdgeInsets.only(top: 6), child: MissionStars(data.stars!, size: 30)),
        if (!low) const Spacer(),
        sheet,
      ];
      return low
          ? SingleChildScrollView(key: const ValueKey('gameEndScroll'), child: Column(children: children))
          : Column(children: children);
    });
  }

  /// The end of a chapter: everything scrolls above the buttons, so the closing words are never cut off.
  Widget _epilogueView(BuildContext context) {
    final data = widget.data;
    final words = ScrollHint(
      strip: true,
      key: const ValueKey('gameEndScroll'),
      child: Column(children: [
        const SizedBox(height: 14),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _word(MediaQuery.sizeOf(context).height < 500 ? 28 : 44)),
        Padding(padding: const EdgeInsets.fromLTRB(24, 2, 24, 0), child: _line(data.why, size: 14)),
        if (widget.loadedRound != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _line(context.t('gameEnd:loaded', args: {'turn': widget.loadedRound!}), size: 12),
          ),
        if (data.stars != null) Padding(padding: const EdgeInsets.only(top: 6), child: MissionStars(data.stars!, size: 30)),
        Container(
          key: const ValueKey('gameEndEpilogue'),
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(8, 12, 8, 0),
          padding: const EdgeInsets.all(14),
          decoration: HudStyle.box(radius: 14, color: HudStyle.panelSolid),
          child: Text(data.epilogue!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: HudStyle.text, fontSize: 16, height: 1.35, fontStyle: FontStyle.italic)),
        ),
        Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: HudStyle.box(radius: 18, color: HudStyle.panelSolid),
          child: _content(context),
        ),
      ]),
    );
    final buttons = SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero)
          .animate(CurvedAnimation(parent: _rise, curve: Curves.easeOutCubic)),
      child: Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 4), child: _buttons(context)),
    );
    return LayoutBuilder(builder: (context, box) {
      // Held sideways the buttons stand beside the words: below them there would be no room left to read.
      if (box.maxWidth > box.maxHeight) {
        return Row(children: [
          Expanded(child: words),
          SizedBox(
            width: math.min(300, box.maxWidth * 0.36),
            child: Center(child: SingleChildScrollView(child: buttons)),
          ),
        ]);
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(children: [Expanded(child: words), buttons]),
        ),
      );
    });
  }

  Widget _sheet(BuildContext context, {required bool scrolls}) => Container(
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: HudStyle.box(radius: 18, color: HudStyle.panelSolid),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Body(scrolls: scrolls, child: _content(context)),
        const SizedBox(height: 10),
        _buttons(context),
      ]),
    );

  /// The numbers, the goals and the chart of the game.
  Widget _content(BuildContext context) {
    final data = widget.data;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                for (final (label, value) in data.numbers)
                  Expanded(
                    child: Column(children: [
                      Text('$value',
                          style: const TextStyle(color: HudStyle.text, fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(label,
                          textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
                    ]),
                  ),
              ]),
              if (data.allies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 4, children: [
                    for (final name in data.allies)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            border: Border.all(color: HudStyle.gold), borderRadius: BorderRadius.circular(12)),
                        child: Text(name, style: const TextStyle(color: HudStyle.text, fontSize: 12)),
                      ),
                  ]),
                ),
              for (final g in data.goals)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(
                        g.bonus
                            ? (g.met ? Icons.star : Icons.star_border)
                            : (g.met ? Icons.check_circle : Icons.cancel_outlined),
                        size: 16,
                        color: g.met ? (g.bonus ? HudStyle.gold : HudStyle.good) : HudStyle.muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(g.text, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
                  ]),
                ),
              if (data.history.length > 1) ..._chart(context),
            ]);
  }

  /// Where to go from here.
  Widget _buttons(BuildContext context) {
    final ready = _rise.isCompleted;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.primaryLabel != null) FilledButton(
          key: const ValueKey('gameEndPrimary'),
          autofocus: true,
          onPressed: ready ? () => widget.onPrimary(context) : null,
          style: FilledButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
          child: Text(widget.primaryLabel!),
        ),
        const SizedBox(height: 8),
        // Side by side only where both labels fit on one line, else one below the other: no broken words.
        LayoutBuilder(builder: (context, box) {
          final stats = OutlinedButton(
              key: const ValueKey('gameOverStats'),
              onPressed: ready ? () => widget.onStats(context) : null,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
              child: Text(context.t('gameOver3d:statistics')),
            );
          final menu = OutlinedButton(
              key: const ValueKey('gameEndMenu'),
              onPressed: ready ? () => widget.onMenu(context) : null,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
              child: Text(context.t('gameScreen:mainMenu')),
            );
          return widget.data.epilogue == null || box.maxWidth >= 260 * MediaQuery.textScalerOf(context).scale(10) / 10
              ? Row(children: [Expanded(child: stats), const SizedBox(width: 8), Expanded(child: menu)])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [stats, const SizedBox(height: 8), menu]);
        }),
        OverflowBar(alignment: MainAxisAlignment.spaceEvenly, overflowAlignment: OverflowBarAlignment.center, children: [
          TextButton(
            key: const ValueKey('gameEndMap'),
            onPressed: ready ? () => Navigator.of(context).pop() : null,
            style: TextButton.styleFrom(foregroundColor: HudStyle.muted, minimumSize: const Size(0, HudStyle.touch)),
            child: Text(context.t('gameEnd:lookAtMap')),
          ),
          if (widget.onUndo != null)
            TextButton.icon(
              key: const ValueKey('gameEndUndo'),
              onPressed: ready ? () => widget.onUndo!(context) : null,
              style: TextButton.styleFrom(foregroundColor: HudStyle.text, minimumSize: const Size(0, HudStyle.touch)),
              icon: const Icon(Icons.undo, size: 18, color: HudStyle.gold),
              label: Text(context.t('giveUp:undo')),
            ),
        ]),
    ]);
  }

  /// The chart of the Empire window: the shares of the score over the rounds, with who the largest are.
  List<Widget> _chart(BuildContext context) {
    final data = widget.data;
    int score(PlayerRoundStats p) => p.score;
    final last = data.history.last;
    final largest = [...data.ids.where((id) => id != data.me)]
      ..sort((a, b) => (last.players[b]?.score ?? 0).compareTo(last.players[a]?.score ?? 0));
    final listed = [data.me, ...largest.take(3)];
    return [
      const SizedBox(height: 12),
      Text(context.t('gameEnd:shares', args: {'from': data.history.first.round, 'to': last.round}),
          style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
      const SizedBox(height: 4),
      SizedBox(
        height: 100,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HudStyle.radius),
          child: CustomPaint(
            key: const ValueKey('gameEndChart'),
            painter: SharePainter(history: data.history, ids: data.ids, colors: data.colors, value: score, own: data.me),
            child: const SizedBox.expand(),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Wrap(spacing: 10, runSpacing: 2, children: [
        for (final id in listed)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: data.colors[id], shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(data.names[id] ?? id, style: const TextStyle(color: HudStyle.text, fontSize: 12)),
          ]),
      ]),
    ];
  }
}

/// The middle of the sheet: it takes what room is left and scrolls in it, or is simply as high as it is.
class _Body extends StatelessWidget {
  final bool scrolls;
  final Widget child;

  const _Body({required this.scrolls, required this.child});

  @override
  Widget build(BuildContext context) =>
      scrolls ? Flexible(child: SingleChildScrollView(child: child)) : child;
}

/// A few bursts of light over the map while the camera flies home.
class _Fireworks extends StatelessWidget {
  final Animation<double> progress;

  const _Fireworks({required this.progress});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(painter: _FireworkPainter(progress)));
}

class _FireworkPainter extends CustomPainter {
  _FireworkPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  /// Where (share of the screen) and when (seconds) a burst goes up, and its colour.
  static const _bursts = [
    (0.24, 0.30, 1.25, Color(0xFFFFD978)),
    (0.76, 0.24, 1.6, Color(0xFF8FC4FF)),
    (0.42, 0.18, 2.0, Color(0xFFFF9A8A)),
    (0.66, 0.40, 2.3, Color(0xFFFFFFFF)),
    (0.20, 0.45, 2.5, Color(0xFF9EE6A0)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = progress.value * GameEndScreen.showTime.inMilliseconds / 1000;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final (x, y, at, color) in _bursts) {
      final t = (seconds - at) / 0.9;
      if (t < 0 || t > 1) continue;
      final centre = Offset(x * size.width, y * size.height);
      final radius = Curves.easeOutCubic.transform(t) * size.shortestSide * 0.22;
      paint
        ..color = color.withValues(alpha: 1 - t)
        ..strokeWidth = 3 * (1 - t) + 1;
      for (var i = 0; i < 16; i++) {
        final a = i * math.pi / 8;
        final dir = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(centre + dir * radius * 0.72, centre + dir * radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FireworkPainter old) => old.progress != progress;
}
