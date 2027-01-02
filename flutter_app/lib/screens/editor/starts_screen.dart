// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/map_library.dart';
import '../../ui3d/hud/hud_style.dart';
import '../start/game_options_panel.dart';
import 'editor_widgets.dart';
import 'map_draft.dart';
import 'map_paint.dart';
import 'map_zoom.dart';

/// Step 2: where the players start, and how many there are. "Use map" keeps the map and pops true; Back keeps the draft.
class StartsScreen extends StatefulWidget {
  const StartsScreen({super.key, required this.draft});

  final MapDraft draft;

  @override
  State<StartsScreen> createState() => _StartsScreenState();
}

class _StartsScreenState extends State<StartsScreen> {
  MapDraft get _draft => widget.draft;
  bool _saving = false;

  bool _warnings = false;

  /// How near the map is looked at; it stays while starts are set and the screen is turned.
  final MapZoom _zoom = MapZoom();

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// A start chosen from a message or by a screen reader is brought into view.
  void _choose(int? start) {
    _draft.select(start);
    if (start != null) _zoom.show(_draft.map, _draft.map.starts[start]);
  }

  /// While the map is written nothing changes and nothing is left.
  Future<void> _use() async {
    if (_saving) return;
    setState(() => _saving = true);
    final written = await MapLibrary.save(_draft.map, key: _draft.key, recipe: _draft.recipe);
    if (!mounted) return;
    setState(() => _saving = false);
    final problem = written.problem;
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(storeProblemText(context, problem))));
      return;
    }
    _draft.markSaved(written.key!);
    Navigator.pop(context, true);
  }

  /// A map that came without a recipe has no step before this one: leaving it asks first.
  Future<void> _back() async {
    if (_saving) return;
    if (_draft.recipe == null &&
        _draft.unsaved &&
        !await confirm(context,
            title: context.t('editor:discardTitle'), text: context.t('editor:discardText'), doIt: context.t('editor:discard'), safe: context.t('editor:keepEditing'))) {
      return;
    }
    if (mounted) Navigator.pop(context, false);
  }

  /// Why one of the two buttons for the number of places is off.
  String? _limit(BuildContext context) {
    final count = _draft.map.starts.length;
    if (count >= DrawnMap.maxStarts) return context.t('editor:mostPlaces', args: {'count': DrawnMap.maxStarts});
    if (!_draft.canAddPlace) {
      final size = _draft.recipe?.size;
      return context.t(size != null && size < 96 ? 'editor:largerMap' : 'editor:noFreePlace');
    }
    if (!_draft.canRemovePlace) return context.t('editor:fewestPlaces', args: {'count': 2});
    return null;
  }

  Widget _issue(BuildContext context, MapIssue issue) {
    final bad = issue.kind.blocking;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('issue-${issue.kind.name}-${issue.start}'),
        borderRadius: BorderRadius.circular(8),
        onTap: issue.start == null ? null : () => _choose(issue.start),
        child: Container(
          constraints: const BoxConstraints(minHeight: editorTouch),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(border: Border.all(color: bad ? HudStyle.bad : HudStyle.gold, width: bad ? 2 : 1), borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            Icon(bad ? Icons.cancel : Icons.warning_amber, color: bad ? HudStyle.bad : HudStyle.gold),
            const SizedBox(width: 8),
            Expanded(child: Text(issueText(context, issue))),
          ]),
        ),
      ),
    );
  }

  /// How far apart the cities of a game on this map must stand. Wider than the starts are apart is not offered, and it
  /// says so.
  Widget _spacing(BuildContext context) {
    final offered = MapCheck.spacingsFor(_draft.map);
    final chosen = _draft.citySpacing;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OptionLabel(context.t('gameOptions:citySpacing')),
      EditorChoice<CitySpacing>(
        keyPrefix: 'spacing',
        values: offered,
        id: (c) => c.label,
        label: (c) => Text(c.nameIn(context)),
        value: chosen,
        onChanged: (c) {
          if (!_saving) _draft.setCitySpacing(c);
        },
      ),
      optionHelp(
          chosen == CitySpacing.close
              ? context.t('gameOptions:citySpacingClose')
              : context.t('gameOptions:citySpacingGap', context: 'rival', args: {'gap': chosen.gap, 'rival': context.t('noun:rival', count: 1)}),
          key: const ValueKey('spacing-help')),
      if (offered.length < CitySpacing.values.length) optionHelp(context.t('editor:spacingHidden'), key: const ValueKey('spacing-hidden')),
    ]);
  }

  Widget _limitText(String limit) => Text(limit, key: const ValueKey('place-limit'), style: const TextStyle(fontSize: 13, color: HudStyle.muted));

  Widget _count(Key key, IconData icon, String label, VoidCallback? onTap) => IconButton.outlined(
      key: key, tooltip: label, style: IconButton.styleFrom(minimumSize: const Size.square(editorTouch)), onPressed: onTap, icon: Icon(icon));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: ListenableBuilder(
          listenable: _draft,
          builder: (context, _) {
            final selected = _draft.selected;
            final limit = _limit(context);
            final count = _draft.map.starts.length;
            final warnings = [for (final i in _draft.issues) if (!i.kind.blocking) i];
            // A low, wide screen with very large text: the number of places and the button share one line, so that there is
            // room left to read what stops the map.
            final screen = MediaQuery.sizeOf(context);
            final low = MediaQuery.textScalerOf(context).scale(1) >= 1.35 && screen.height < 500 && screen.width >= 600;
            final stepper = Row(children: [
              Expanded(child: Text(context.t('editor:startPlaces'))),
              _count(const ValueKey('fewer-places'), Icons.remove, context.t('editor:fewer'), _draft.canRemovePlace && !_saving ? _draft.removePlace : null),
              SizedBox(width: 36, child: Text('$count', key: const ValueKey('place-count'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
              _count(const ValueKey('more-places'), Icons.add, context.t('editor:more'), _draft.canAddPlace && !_saving ? _draft.addPlace : null),
            ]);
            final use = FilledButton(
              key: const ValueKey('use-map'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, editorTouch)),
              onPressed: _draft.playable && !_saving ? _use : null,
              child: Text(context.t('editor:useMap'), textAlign: TextAlign.center),
            );
            return EditorLayout(
              // The map is what is worked on here: the messages get less of the screen than the choices of a shape.
              share: .3,
              header: EditorHeader(
                title: context.t('editor:startsTitle'),
                subtitle: _draft.recipe == null ? _draft.map.name : context.t('editor:step', args: {'number': 2}),
                onBack: _back,
                actions: [
                  IconButton(
                      key: const ValueKey('undo'),
                      tooltip: context.t('editor:undo'),
                      style: IconButton.styleFrom(minimumSize: const Size.square(editorTouch)),
                      onPressed: _draft.canUndo && !_saving ? _draft.undo : null,
                      icon: const Icon(Icons.undo)),
                ],
              ),
              picture: Padding(
                padding: const EdgeInsets.all(8),
                child: MapPicture(_draft.map,
                    selected: selected,
                    zoom: _zoom,
                    bad: {for (final i in _draft.issues) if (i.kind.blocking && i.start != null) i.start!},
                    onTile: _saving ? null : _draft.tap,
                    onStart: _saving ? null : _choose,
                    startLabel: (i) => [
                          context.t('editor:startLabel', args: {'n': i + 1}),
                          if (i == 0) context.t('editor:you'),
                          for (final issue in _draft.issues)
                            if (issue.start == i) issueText(context, issue),
                        ].join(', ')),
              ),
              // What comes and goes scrolls above the number of places: that one stands at the bottom and never moves.
              controls: [
                // Where the screen is low, what stops the map comes first: the hint would push it out of sight.
                if (low)
                  for (final issue in _draft.issues)
                    if (issue.kind.blocking) _issue(context, issue),
                Text(selected == null ? context.t('editor:tapStart') : context.t('editor:startSelected', args: {'n': selected + 1}),
                    style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 6),
                if (!low)
                  for (final issue in _draft.issues)
                    if (issue.kind.blocking) _issue(context, issue),
                // Many places bring many warnings: more than two are folded into one line, which opens and closes them.
                if (warnings.length > 2)
                  OutlinedButton.icon(
                    key: const ValueKey('show-warnings'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, editorTouch)),
                    onPressed: () => setState(() => _warnings = !_warnings),
                    icon: const Icon(Icons.warning_amber, color: HudStyle.gold),
                    label: Text(context.t('editor:warnings', count: warnings.length)),
                  ),
                if (warnings.length <= 2 || _warnings)
                  for (final issue in warnings) _issue(context, issue),
                _spacing(context),
                if (low && limit != null) Padding(padding: const EdgeInsets.only(top: 4), child: _limitText(limit)),
              ],
              buttons: low
                  ? Row(children: [Expanded(child: stepper), const SizedBox(width: 12), use])
                  : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (limit != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: _limitText(limit)),
                      stepper,
                      const SizedBox(height: 6),
                      use,
                    ]),
            );
          },
        ),
      );
}
