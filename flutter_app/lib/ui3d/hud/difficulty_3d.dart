// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_texts.dart';
import 'hud_style.dart';

/// A computer player whose level can be set on its own.
typedef DifficultyOpponent = ({String id, String name, String level});

/// Choosing how strong the computer players are, in the style of the 3D
/// interface: one big row per level with a strength gauge and a one-line
/// summary that opens to the full description. With several computer players
/// the level goes to all of them or to one picked at the top: for all, tapping
/// a level picks it and closes; for one, it stays open for the next.
class Difficulty3D extends StatefulWidget {
  /// The name of the level in use now.
  final String current;
  final ValueChanged<AiDifficulty> onPick;

  /// The computer players, each with its level; fewer than two: no choice.
  final List<DifficultyOpponent> opponents;

  /// A level was picked for one of [opponents].
  final void Function(String playerId, AiDifficulty level)? onPickOne;

  /// The content alone, as a page of another window: no frame and no title of its own, and picking
  /// for all does not close anything ([onPick] moves on).
  final bool embedded;

  const Difficulty3D(
      {super.key,
      required this.current,
      required this.onPick,
      this.opponents = const [],
      this.onPickOne,
      this.embedded = false});

  static Future<void> show(BuildContext context,
      {required String current,
      required ValueChanged<AiDifficulty> onPick,
      List<DifficultyOpponent> opponents = const [],
      void Function(String playerId, AiDifficulty level)? onPickOne}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(
          data: theme,
          child: Difficulty3D(current: current, onPick: onPick, opponents: opponents, onPickOne: onPickOne)),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  State<Difficulty3D> createState() => _Difficulty3DState();
}

class _Difficulty3DState extends State<Difficulty3D> {
  final _open = <AiDifficulty>{};

  /// The opponent the next level is for; null: all of them.
  String? _target;

  /// The level of each opponent, kept up to date while the dialog is open.
  late final Map<String, String> _levels = {for (final o in widget.opponents) o.id: o.level};

  bool get _canPickOne => widget.opponents.length > 1 && widget.onPickOne != null;

  /// The level to mark: of the picked opponent, or the one all share (none if they differ).
  String get _marked {
    if (!_canPickOne) return widget.current;
    final target = _target;
    if (target != null) return _levels[target] ?? '';
    final all = _levels.values.toSet();
    return all.length == 1 ? all.single : '';
  }

  void _pick(AiDifficulty level) {
    HapticFeedback.selectionClick();
    final target = _target;
    if (target == null) {
      if (!widget.embedded) Navigator.of(context).pop();
      widget.onPick(level);
    } else {
      widget.onPickOne!(target, level);
      setState(() => _levels[target] = level.name);
    }
  }

  Widget _targets() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.24),
          child: SingleChildScrollView(
            child: SizedBox(
              width: double.infinity,
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                ChoiceChip(
                  key: const ValueKey('difficulty-for:all'),
                  label: Text(context.t('difficultyDialog:all')),
                  selected: _target == null,
                  onSelected: (_) => setState(() => _target = null),
                ),
                for (final o in widget.opponents)
                  ChoiceChip(
                    key: ValueKey('difficulty-for:${o.id}'),
                    label: Text('${o.name} · ${AiDifficulty.byName(_levels[o.id]!)?.nameIn(context) ?? _levels[o.id]}'),
                    selected: _target == o.id,
                    onSelected: (_) => setState(() => _target = o.id),
                  ),
              ]),
            ),
          ),
        ),
      );

  /// Whom the next level is for.
  String _forWhom(BuildContext context) => _target == null
      ? context.t('difficultyDialog:forAll')
      : context.t('difficultyDialog:forOne', args: {'name': widget.opponents.firstWhere((o) => o.id == _target).name});

  Widget _levelList() => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(10),
        children: [
          for (final (i, level) in AiDifficulty.values.indexed) _row(level, i),
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(_forWhom(context), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        ),
        if (_canPickOne) _targets(),
        Expanded(child: _levelList()),
      ]);
    }
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: HudStyle.box(color: HudStyle.panelSolid, radius: 16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      child: Row(children: [
                        const Icon(Icons.smart_toy_outlined, color: HudStyle.gold),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(context.t('difficultyDialog:title'),
                                style: TextStyle(
                                    color: HudStyle.gold,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5)),
                            Text(_forWhom(context),
                                style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                          ]),
                        ),
                        IconButton(
                          tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
                          icon: const Icon(Icons.close),
                          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ]),
                    ),
                    const Divider(height: 1, color: HudStyle.rim),
                    if (_canPickOne) _targets(),
                    Flexible(child: _levelList()),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(AiDifficulty level, int index) {
    final chosen = level.name == _marked;
    final open = _open.contains(level);
    final ok = level.available;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: ok ? 1 : 0.5,
        child: Material(
          key: ValueKey('difficulty:${level.name}'),
          color: chosen ? HudStyle.gold.withValues(alpha: 0.14) : const Color(0x14FFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: chosen ? HudStyle.gold : HudStyle.rim),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: ok ? () => _pick(level) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                child: Row(children: [
                  _Gauge(filled: index + 1, of: AiDifficulty.values.length, lit: chosen),
                  const SizedBox(width: 14),
                  Expanded(
                    child:
                        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Flexible(
                          child: Text(level.nameIn(context),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                        if (chosen) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.check_circle, color: HudStyle.gold, size: 18),
                        ],
                        if (!ok) ...[
                          const SizedBox(width: 8),
                          Text(context.t('difficultyDialog:notReady'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 160),
                        alignment: Alignment.topLeft,
                        child: Text(
                          aiDifficultyDescription(level),
                          maxLines: open ? null : 1,
                          overflow: open ? TextOverflow.visible : TextOverflow.ellipsis,
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5, height: 1.3),
                        ),
                      ),
                    ]),
                  ),
                  IconButton(
                    key: ValueKey('more:${level.name}'),
                    tooltip: open ? context.t('difficultyDialog:less') : context.t('difficultyDialog:more'),
                    icon: AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: const Icon(Icons.expand_more, color: HudStyle.muted),
                    ),
                    style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
                    onPressed: () => setState(() => open ? _open.remove(level) : _open.add(level)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of rising bars: how strong a level is among all of them.
class _Gauge extends StatelessWidget {
  final int filled, of;
  final bool lit;

  const _Gauge({required this.filled, required this.of, required this.lit});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < of; i++) ...[
          if (i > 0) const SizedBox(width: 2.5),
          Container(
            width: 5,
            height: 8 + 18 * i / (of - 1).clamp(1, of),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(1.5),
              color:
                  i < filled ? (lit ? HudStyle.gold : HudStyle.text.withValues(alpha: 0.75)) : const Color(0x22FFFFFF),
            ),
          ),
        ],
      ]),
    );
  }
}
