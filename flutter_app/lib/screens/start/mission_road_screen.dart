// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/mission_stars.dart';
import '../../ui3d/hud/scroll_hint.dart';
import 'campaign_common.dart';
import 'mission_briefing_screen.dart';

/// How far each circle of the road stands from the left: a zigzag that repeats.
const _zigzag = [0.0, 28.0, 12.0];

/// The missions of [chapter] as a road from top to bottom, at the first one without a star. Pops with the mission
/// started from its briefing.
class MissionRoadScreen extends StatefulWidget {
  final Chapter chapter;
  final Map<String, int> stars;

  const MissionRoadScreen({super.key, required this.chapter, required this.stars});

  @override
  State<MissionRoadScreen> createState() => _MissionRoadScreenState();
}

class _MissionRoadScreenState extends State<MissionRoadScreen> {
  /// The first mission without a star (null: all are won).
  late final int? _next = () {
    final i = widget.chapter.missions.indexWhere((m) => (widget.stars[m.id] ?? 0) == 0);
    return i < 0 ? null : i;
  }();
  late int _chosen = _next ?? widget.chapter.missions.length - 1;
  /// One for each row: a row keeps its own, so that choosing it does not build it anew (focus, semantics).
  late final _rows = [for (final _ in widget.chapter.missions) GlobalKey()];

  @override
  void initState() {
    super.initState();
    _showChosen();
  }

  Orientation? _orientation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = MediaQuery.orientationOf(context);
    if (_orientation != null && _orientation != now) _showChosen();
    _orientation = now;
  }

  void _showChosen() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = _rows[_chosen].currentContext;
        if (row != null) {
          Scrollable.of(row).position.ensureVisible(row.findRenderObject()!, alignment: _next == null ? 1 : 0.35);
        }
      });

  Scenario get _mission => widget.chapter.missions[_chosen];

  String _title(BuildContext context, Scenario m) => context.t('campaign:${m.id}.title');

  Future<void> _briefing() async {
    final mission = _mission;
    if (await showMissionBriefing(context, mission) && mounted) Navigator.pop(context, mission);
  }

  /// Done, next or open: always a sign and a word.
  ({IconData icon, String word}) _state(BuildContext context, int i) => (widget.stars[widget.chapter.missions[i].id] ?? 0) > 0
      ? (icon: ChapterState.done.icon, word: context.t('campaignScreens:done'))
      : i == _next
          ? (icon: Icons.play_arrow, word: context.t('campaignScreens:next'))
          : (icon: ChapterState.open.icon, word: context.t('campaignScreens:open'));

  Widget _stateLine(BuildContext context, int i) {
    final (:icon, :word) = _state(context, i);
    final stars = widget.stars[widget.chapter.missions[i].id] ?? 0;
    return Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      // The mission that comes next reads "Next ▶".
      Text.rich(signAndWord(icon, word, signLast: i == _next, size: 13), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
      if (stars > 0) MissionStars(stars, size: 16),
    ]);
  }

  Widget _stop(BuildContext context, int i, bool straight) {
    final mission = widget.chapter.missions[i];
    final count = widget.chapter.missions.length;
    double indent(int n) => straight ? 0 : _zigzag[n % _zigzag.length];
    final battle = mission.objectives!.battle != null;
    final chosen = i == _chosen, next = i == _next;
    final label = [
      context.t('campaignScreens:missionLabel',
          args: {'number': i + 1, 'title': _title(context, mission), 'state': _state(context, i).word}),
      if (battle) context.t('campaignScreens:greatBattle'),
      if ((widget.stars[mission.id] ?? 0) > 0) context.t('campaign:starsOf', args: {'won': widget.stars[mission.id]!, 'all': 3}),
    ].join(', ');
    final row = Semantics(
      label: label,
      button: true,
      selected: chosen,
      onTap: () => setState(() => _chosen = i),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('mission-${mission.id}'),
        borderRadius: BorderRadius.circular(HudStyle.radius),
        onTap: () => setState(() => _chosen = i),
        child: CustomPaint(
          painter: _RoadPainter(
            x: campaignTarget / 2 + indent(i),
            from: i == 0 ? null : campaignTarget / 2 + indent(i - 1),
            to: i == count - 1 ? null : campaignTarget / 2 + indent(i + 1),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(indent(i), 4, 4, 4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(children: [
                Container(
                  width: campaignTarget,
                  height: campaignTarget,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: next ? HudStyle.gold : const Color(0xFF131A24),
                    // The chosen mission has a thick ring.
                    border: Border.all(color: chosen ? HudStyle.text : HudStyle.gold, width: chosen ? 4 : 2),
                  ),
                  child: Text('${i + 1}',
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                      style: TextStyle(color: next ? const Color(0xFF131A24) : HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(_title(context, mission),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: HudStyle.text, fontSize: 15, height: 1.2, fontWeight: chosen ? FontWeight.w700 : FontWeight.w400)),
                    if (battle) const GreatBattleLine(),
                    _stateLine(context, i),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    return KeyedSubtree(key: _rows[i], child: row);
  }

  Widget _road(BuildContext context) {
    final straight = largeText(context);
    return ScrollHint(
      strip: true,
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < widget.chapter.missions.length; i++) _stop(context, i, straight),
      ]),
    );
  }

  Widget _briefingButton(BuildContext context) => FilledButton(
      key: const ValueKey('briefing'), style: campaignButton, onPressed: _briefing, child: Text(context.t('campaignScreens:briefing')));

  /// Upright: the chosen mission's name and "Briefing", fixed below the road.
  Widget _bottom(BuildContext context) {
    final name = Text('${_chosen + 1} · ${_title(context, _mission)}',
        key: const ValueKey('chosen-mission'),
        textAlign: largeText(context) ? TextAlign.center : TextAlign.start,
        style: const TextStyle(color: HudStyle.text, fontSize: 15));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: largeText(context)
          ? Column(mainAxisSize: MainAxisSize.min, children: [name, const SizedBox(height: 6), _briefingButton(context)])
          : Row(children: [Expanded(child: name), const SizedBox(width: 8), _briefingButton(context)]),
    );
  }

  /// Sideways: the chosen mission beside the road.
  Widget _detail(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(0, 0, 12, 8),
        decoration: HudStyle.box(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ScrollHint(
              key: ValueKey('detail-${_mission.id}'),
              strip: true,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_title(context, _mission),
                    key: const ValueKey('chosen-mission'),
                    style: const TextStyle(color: HudStyle.gold, fontSize: 19, fontWeight: FontWeight.w600)),
                if (_mission.objectives!.battle != null) const GreatBattleLine(),
                _stateLine(context, _chosen),
                const SizedBox(height: 8),
                Text(context.t('campaign:${_mission.id}.brief'), style: const TextStyle(color: HudStyle.text, fontSize: 14)),
              ]),
            ),
          ),
          Padding(padding: const EdgeInsets.all(8), child: Center(child: _briefingButton(context))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return CampaignScaffold(
      title: context.t('campaign:chapters.${widget.chapter.id}.title'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: size.width > size.height
              ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 5, child: _road(context)),
                  Expanded(flex: 4, child: _detail(context)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: _road(context)), _bottom(context)]),
        ),
      ),
    );
  }
}

/// The part of the road in the row of one mission: from the circle half way to each neighbour.
class _RoadPainter extends CustomPainter {
  final double x;
  final double? from, to;

  const _RoadPainter({required this.x, this.from, this.to});

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = HudStyle.gold.withValues(alpha: .7)
      ..strokeWidth = 2;
    final centre = Offset(x, size.height / 2);
    if (from case final from?) canvas.drawLine(Offset((from + x) / 2, 0), centre, line);
    if (to case final to?) canvas.drawLine(centre, Offset((to + x) / 2, size.height), line);
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.x != x || old.from != from || old.to != to;
}
