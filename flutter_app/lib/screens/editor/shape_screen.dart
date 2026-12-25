// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import 'editor_widgets.dart';
import 'map_draft.dart';
import 'map_paint.dart';
import 'starts_screen.dart';

/// Step 1: the size and shape of a map and how much water, forest and mountain it has. Pops true when the map was used.
class ShapeScreen extends StatefulWidget {
  const ShapeScreen({super.key, required this.draft});

  final MapDraft draft;

  @override
  State<ShapeScreen> createState() => _ShapeScreenState();
}

class _ShapeScreenState extends State<ShapeScreen> {
  MapDraft get _draft => widget.draft;

  /// The sliders while a finger drags them: the map is shaped when it lets go.
  MapRecipe? _dragged;

  Future<void> _back() async {
    if (_draft.unsaved &&
        !await confirm(context,
            title: context.t('editor:discardTitle'), text: context.t('editor:discardText'), doIt: context.t('editor:discard'), safe: context.t('editor:keepEditing'))) {
      return;
    }
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _next() async {
    final used = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => StartsScreen(draft: _draft)));
    if (used == true && mounted) Navigator.pop(context, true);
  }

  String _shapeName(MapShape shape) => context.t(switch (shape) {
        MapShape.island => 'editor:shapeIsland',
        MapShape.lakes => 'editor:shapeLakes',
        MapShape.twoValleys => 'editor:shapeTwoValleys',
        MapShape.plains => 'editor:shapePlains',
      });

  /// The name and how much above the slider: a longer language has the whole width.
  Widget _slider(String keyName, String label, int value, MapRecipe Function(int) with_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: Text(label)),
          Text(_amount(value), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
        ]),
        SizedBox(
          height: editorTouch,
          child: Slider(
            key: ValueKey(keyName),
            value: value.toDouble(),
            max: 100,
            semanticFormatterCallback: (v) => '$label ${_amount(v.round())}',
            onChanged: (v) => setState(() => _dragged = with_(v.round())),
            onChangeEnd: (v) {
              setState(() => _dragged = null);
              _draft.reshape(with_(v.round()));
            },
          ),
        ),
      ]);

  String _amount(int value) => context.t(value < 34 ? 'editor:amountLittle' : (value < 67 ? 'editor:amountSome' : 'editor:amountMuch'));

  static bool _stacked(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) >= 1.35 && MediaQuery.sizeOf(context).width < 600;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: ListenableBuilder(
          listenable: _draft,
          builder: (context, _) {
            final recipe = _dragged ?? _draft.recipe!;
            return EditorLayout(
              header: EditorHeader(
                title: context.t('editor:shapeTitle'),
                subtitle: context.t('editor:step', args: {'number': 1}),
                onBack: _back,
                actions: [
                  IconButton(
                      key: const ValueKey('undo'),
                      tooltip: context.t('editor:undo'),
                      style: IconButton.styleFrom(minimumSize: const Size.square(editorTouch)),
                      onPressed: _draft.canUndo ? _draft.undo : null,
                      icon: const Icon(Icons.undo)),
                ],
              ),
              picture: Padding(padding: const EdgeInsets.all(8), child: MapPicture(_draft.map)),
              controls: [
                EditorChoice<int>(
                  keyPrefix: 'size',
                  values: const [48, 64, 96],
                  id: (s) => '$s',
                  value: recipe.size,
                  label: (s) => Text(context.t(switch (s) { 48 => 'editor:sizeSmall', 64 => 'editor:sizeMedium', _ => 'editor:sizeLarge' }, args: {'size': s})),
                  onChanged: (s) => _draft.reshape(recipe.copyWith(size: s)),
                ),
                const SizedBox(height: 8),
                EditorChoice<MapShape>(
                  keyPrefix: 'shape',
                  values: MapShape.values,
                  id: (s) => s.name,
                  value: recipe.shape,
                  label: (s) => Text(_shapeName(s)),
                  onChanged: (s) => _draft.reshape(recipe.copyWith(shape: s)),
                ),
                _slider('water', context.t('editor:water'), recipe.water, (v) => recipe.copyWith(water: v)),
                _slider('forest', context.t('editor:forest'), recipe.forest, (v) => recipe.copyWith(forest: v)),
                _slider('mountains', context.t('editor:mountains'), recipe.mountains, (v) => recipe.copyWith(mountains: v)),
              ],
              // Side by side; one under the other with very large text on a narrow screen.
              buttons: Flex(
                direction: _stacked(context) ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                children: [
                Flexible(
                  fit: _stacked(context) ? FlexFit.loose : FlexFit.tight,
                  child: OutlinedButton.icon(
                    key: const ValueKey('shuffle'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, editorTouch)),
                    onPressed: _draft.shuffle,
                    icon: const Icon(Icons.casino),
                    label: Text(context.t('editor:shuffle'), textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 8, height: 8),
                Flexible(
                  fit: _stacked(context) ? FlexFit.loose : FlexFit.tight,
                  child: FilledButton(
                    key: const ValueKey('next-starts'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, editorTouch)),
                    onPressed: _next,
                    child: Text(context.t('editor:nextStarts'), textAlign: TextAlign.center),
                  ),
                ),
              ]),
            );
          },
        ),
      );
}
