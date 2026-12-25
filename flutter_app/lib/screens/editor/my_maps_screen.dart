// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../services/map_library.dart';
import '../../ui3d/hud/hud_style.dart';
import 'editor_widgets.dart';
import 'map_draft.dart';
import 'map_paint.dart';
import 'shape_screen.dart';
import 'starts_screen.dart';

/// The player's maps: choose one for the game, make a new one, edit, rename, copy or delete. Pops with the key of the
/// chosen map (or of the one just made), null when the player went back.
class MyMapsScreen extends StatefulWidget {
  const MyMapsScreen({super.key});

  @override
  State<MyMapsScreen> createState() => _MyMapsScreenState();
}

class _MyMapsScreenState extends State<MyMapsScreen> {
  List<SavedMap>? _maps;

  /// How many things stop a game on each map, worked out once when the list is read.
  Map<String, int> _problems = const {};

  /// A new map or an editor is being opened: a second tap must not open another.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final maps = await MapLibrary.list();
    if (!mounted) return;
    setState(() {
      _maps = maps;
      _problems = {for (final m in maps) m.key: MapCheck.check(m.map).where((i) => i.kind.blocking).length};
    });
  }

  Future<void> _new() => _once(() async {
        final base = context.t('editor:defaultName');
        final taken = {for (final m in _maps ?? const <SavedMap>[]) m.map.name};
        var n = 1;
        while (taken.contains('$base $n')) {
          n++;
        }
        final seed = DateTime.now().microsecondsSinceEpoch % 2147483647;
        await _make(MapDraft.shaped(MapRecipe(shape: MapShape.island, seed: seed), name: '$base $n'));
      });

  Future<void> _once(Future<void> Function() open) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await open();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A map with a recipe opens on its shape, one without on its starts.
  Future<void> _make(MapDraft draft) async {
    final used = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => draft.recipe != null ? ShapeScreen(draft: draft) : StartsScreen(draft: draft)));
    if (!mounted) return;
    if (used == true) {
      Navigator.pop(context, draft.key);
    } else {
      await _load();
    }
  }

  void _report(MapWrite written) {
    final problem = written.problem;
    if (problem != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(storeProblemText(context, problem))));
  }

  Future<void> _rename(SavedMap saved) async {
    final name = await showDialog<String>(context: context, builder: (_) => HudStyle.themed(context, _NameDialog(saved.map.name)));
    if (name == null || !mounted) return;
    _report(await MapLibrary.rename(saved.key, name));
    await _load();
  }

  Future<void> _copy(SavedMap saved) async {
    _report(await MapLibrary.copy(saved.key));
    await _load();
  }

  Future<void> _delete(SavedMap saved) async {
    final yes = await confirm(context,
        title: context.t('editor:deleteTitle', args: {'name': saved.map.name}),
        text: context.t('editor:deleteText'),
        doIt: context.t('common:delete'),
        safe: context.t('common:cancel'));
    if (!yes) return;
    await MapLibrary.delete(saved.key);
    if (mounted) await _load();
  }

  Widget _card(SavedMap saved) {
    final map = saved.map;
    final problems = _problems[saved.key] ?? 0;
    return Container(
      key: ValueKey('card-${saved.key}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: HudStyle.box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          MapThumb(map, side: 72),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                key: ValueKey('name-${saved.key}'),
                onTap: () => _rename(saved),
                child: Text(map.name, style: const TextStyle(fontSize: 18, color: HudStyle.gold, fontWeight: FontWeight.w600)),
              ),
              Text(
                  context.t('editor:mapInfo',
                      args: {'width': map.width, 'height': map.height, 'places': context.t('editor:places', count: map.starts.length)}),
                  style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
              Text(
                  context.t('load:date', args: {'day': saved.changed.day, 'month': saved.changed.month, 'time': '${saved.changed.hour.toString().padLeft(2, '0')}:${saved.changed.minute.toString().padLeft(2, '0')}'}),
                  style: const TextStyle(fontSize: 13, color: HudStyle.muted)),
              if (problems > 0) Text(context.t('editor:draft', count: problems), style: const TextStyle(fontSize: 13, color: HudStyle.bad)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
          FilledButton(
              key: ValueKey('choose-${saved.key}'),
              style: FilledButton.styleFrom(minimumSize: const Size(96, editorTouch)),
              onPressed: problems == 0 ? () => Navigator.pop(context, saved.key) : null,
              child: Text(context.t('editor:choose'))),
          OutlinedButton.icon(
              key: ValueKey('edit-${saved.key}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(editorTouch, editorTouch)),
              onPressed: _busy ? null : () => _once(() => _make(MapDraft(map: map, recipe: saved.recipe, key: saved.key))),
              icon: const Icon(Icons.edit),
              label: Text(context.t('editor:edit'))),
          PopupMenuButton<String>(
            key: ValueKey('more-${saved.key}'),
            tooltip: context.t('common:more'),
            onSelected: (what) => switch (what) { 'rename' => _rename(saved), 'copy' => _copy(saved), _ => _delete(saved) },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', height: editorTouch, child: Text(context.t('editor:rename'))),
              PopupMenuItem(value: 'copy', height: editorTouch, child: Text(context.t('editor:copy'))),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'delete', height: editorTouch, child: Text(context.t('common:delete'), style: const TextStyle(color: HudStyle.bad))),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: editorTouch),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(24)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.more_horiz), const SizedBox(width: 6), Text(context.t('common:more'))]),
            ),
          ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maps = _maps;
    return EditorFrame(
      child: Column(children: [
        EditorHeader(title: context.t('editor:myMaps'), onBack: () => Navigator.pop(context)),
        Expanded(
          child: maps == null
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: maps.length + 1,
                      itemBuilder: (context, i) => i > 0
                          ? _card(maps[i - 1])
                          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              FilledButton.icon(
                          key: const ValueKey('new-map'),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, editorTouch)),
                          onPressed: _busy ? null : _new,
                          icon: const Icon(Icons.add),
                          label: Text(context.t('editor:newMap'))),
                      const SizedBox(height: 12),
                      if (maps.isEmpty) Text(context.t('editor:noMaps'), textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted)),
                            ]),
                    ),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.name);

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(context.t('editor:rename')),
        content: TextField(
          key: const ValueKey('map-name'),
          controller: _text,
          autofocus: true,
          maxLength: MapLibrary.maxNameLength,
          decoration: InputDecoration(labelText: context.t('editor:mapName')),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('common:cancel'))),
          FilledButton(key: const ValueKey('save-name'), onPressed: () => Navigator.pop(context, _text.text), child: Text(context.t('editor:save'))),
        ],
      );
}
