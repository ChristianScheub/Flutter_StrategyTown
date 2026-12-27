import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_texts.dart';
import '../render/defense_view.dart';
import '../render/reach_paint.dart';
import 'hud_style.dart';

/// The pattern of a reach, small, as the legend and the cards show it.
class ReachSwatch extends StatelessWidget {
  final ReachKind kind;
  final bool enemy;

  const ReachSwatch(this.kind, {super.key, this.enemy = false});

  static const Size size = Size(30, 18);

  @override
  Widget build(BuildContext context) => CustomPaint(size: size, painter: _SwatchPainter(kind, enemy));
}

class _SwatchPainter extends CustomPainter {
  final ReachKind kind;
  final bool enemy;

  const _SwatchPainter(this.kind, this.enemy);

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(3);
    final area = Path()..addRect(box);
    // Radar is a line of marks, the others an area with its rim.
    final rim = kind == ReachKind.radar
        ? (Path()
          ..moveTo(0, size.height / 2)
          ..lineTo(size.width, size.height / 2))
        : area;
    paintReach(canvas, kind, enemy, area, rim);
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.kind != kind || old.enemy != enemy;
}

/// The lines of a card about what a building or unit reaches, each with the
/// pattern the map draws it with.
class ReachLines extends StatelessWidget {
  final List<TowerReach> reaches;
  final Color color;

  const ReachLines(this.reaches, {super.key, required this.color});

  static const _keys = {
    ReachKind.ground: 'reach:cardGround',
    ReachKind.air: 'reach:cardAir',
    ReachKind.radar: 'reach:cardStealth',
  };

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in reaches)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ReachSwatch(r.kind, enemy: r.enemy),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(context.t(_keys[r.kind]!, count: r.range),
                      key: ValueKey('reach-${r.kind.name}'), style: TextStyle(color: color, fontSize: 12, height: 1.25)),
                ),
              ]),
            ),
        ],
      );
}

/// What the looks of the defence view mean: only those on the map are named,
/// one's own and the enemy's in a column each. A tap folds it into a button,
/// and it stays as the player left it.
class ReachLegend extends StatefulWidget {
  /// The kinds and sides that are on the map.
  final List<ReachArea> areas;

  /// Fog of war: what is shown of the enemy is only what is known.
  final bool fog;

  const ReachLegend({super.key, required this.areas, required this.fog});

  static const prefsKey = 'reachLegendFolded';

  /// As the player left it (null: not read yet, open).
  static bool? folded;

  @override
  State<ReachLegend> createState() => _ReachLegendState();
}

class _ReachLegendState extends State<ReachLegend> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (ReachLegend.folded == null) _read();
  }

  Future<void> _read() async {
    final prefs = await SharedPreferences.getInstance();
    ReachLegend.folded ??= prefs.getBool(ReachLegend.prefsKey) ?? false;
    if (mounted) setState(() {});
  }

  void _fold(bool folded) {
    setState(() => ReachLegend.folded = folded);
    SharedPreferences.getInstance().then((p) => p.setBool(ReachLegend.prefsKey, folded));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A fold target a finger hits.
  static const double _touch = 48;

  static const _labels = {
    ReachKind.ground: 'reach:hitsGround',
    ReachKind.air: 'reach:hitsAir',
    ReachKind.radar: 'reach:findsStealth',
  };

  @override
  Widget build(BuildContext context) {
    final folded = ReachLegend.folded ?? false;
    const text = TextStyle(color: HudStyle.text, fontSize: 12.5, fontWeight: FontWeight.w700);
    final decoration = BoxDecoration(color: const Color(0xEB131A24), borderRadius: BorderRadius.circular(14));
    if (folded) {
      return Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('reachLegendOpen'),
          onTap: () => _fold(false),
          child: Container(
            constraints: const BoxConstraints(minHeight: _touch, minWidth: _touch),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: decoration,
            child: Center(widthFactor: 1, heightFactor: 1, child: Text(context.t('reach:legend'), style: text)),
          ),
        ),
      );
    }
    final kinds = [
      for (final kind in ReachKind.values)
        if (widget.areas.any((a) => a.kind == kind)) kind,
    ];
    final foes = widget.areas.any((a) => a.enemy);
    bool shows(ReachKind kind, bool enemy) => widget.areas.any((a) => a.kind == kind && a.enemy == enemy);
    Widget swatch(ReachKind kind, bool enemy) => shows(kind, enemy) ? ReachSwatch(kind, enemy: enemy) : const SizedBox();
    final head = text.copyWith(color: HudStyle.muted, fontSize: 12);
    return GestureDetector(
      key: const ValueKey('reachLegend'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _fold(true),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        // Larger text takes more width before it takes more lines.
        constraints: BoxConstraints(
            minHeight: _touch, maxWidth: (MediaQuery.textScalerOf(context).scale(12.5) * 25).clamp(320, 460)),
        decoration: decoration,
        child: Scrollbar(
          controller: _scroll,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scroll,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                columnWidths: {foes ? 2 : 1: const FlexColumnWidth()},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  if (foes)
                    TableRow(children: [
                      Padding(padding: const EdgeInsets.only(right: 8), child: Text(context.t('reach:you'), style: head)),
                      Padding(padding: const EdgeInsets.only(right: 8), child: Text(context.t('reach:enemy'), style: head)),
                      const SizedBox(),
                    ]),
                  for (final kind in kinds)
                    TableRow(children: [
                      Padding(padding: const EdgeInsets.fromLTRB(0, 2, 8, 2), child: Align(alignment: Alignment.centerLeft, child: swatch(kind, false))),
                      if (foes)
                        Padding(padding: const EdgeInsets.fromLTRB(0, 2, 8, 2), child: Align(alignment: Alignment.centerLeft, child: swatch(kind, true))),
                      Text(context.t(_labels[kind]!), style: text),
                    ]),
                ],
              ),
              if (widget.fog)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(context.t('reach:knownOnly'), key: const ValueKey('reachKnownOnly'), style: head),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
