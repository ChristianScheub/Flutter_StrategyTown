// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../screens/start/removed_mission_dialog.dart';
import '../../services/save_game_service.dart';
import '../../l10n/app_texts.dart';
import '../../screens/store/full_version_window.dart';
import 'hud_style.dart';

/// One saved game as the save list describes it.
class SaveEntry {
  final String key;
  final String name;
  final DateTime time;

  /// The round the game was in; null for saves made before it was kept.
  final int? turn;

  const SaveEntry(this.key, this.name, this.time, [this.turn]);

  static SaveEntry of(Map<String, dynamic> data) => SaveEntry(
        data['key'] as String? ?? '',
        data['name'] as String? ?? tr('saveList:unnamed'),
        DateTime.tryParse(data['timestamp'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        (data['round'] as num?)?.toInt(),
      );

  /// The second line of a save in the list, in one format for every save:
  /// "Round 8 · 7 min ago", from a day back "Round 8 · 11 Dec, 09:41".
  String details(DateTime now) {
    final when = now.difference(time).inHours < 24 ? ago(time, now) : date(time, now);
    return turn == null ? when : tr('saveList:round', args: {'turn': turn!, 'when': when});
  }

  static List<String> get _months => [
        tr('saveDates:jan'), tr('saveDates:feb'), tr('saveDates:mar'), tr('saveDates:apr'), tr('saveDates:may'), tr('saveDates:jun'),
        tr('saveDates:jul'), tr('saveDates:aug'), tr('saveDates:sep'), tr('saveDates:oct'), tr('saveDates:nov'), tr('saveDates:dec'),
      ];

  /// "11 Dec, 09:41" ("11 Dec 2025, 09:41" in another year).
  static String date(DateTime time, DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    final year = time.year == now.year ? '' : ' ${time.year}';
    return '${time.day} ${_months[time.month - 1]}$year, ${two(time.hour)}:${two(time.minute)}';
  }

  /// "just now", "5 min ago", "3 h ago", "yesterday", "4 days ago", or the date.
  static String ago(DateTime time, DateTime now) {
    final d = now.difference(time);
    if (d.inMinutes < 1) return tr('saveDates:justNow');
    if (d.inMinutes < 60) return tr('saveDates:minutesAgo', args: {'count': d.inMinutes});
    if (d.inHours < 24) return tr('saveDates:hoursAgo', args: {'count': d.inHours});
    if (d.inDays == 1) return tr('saveDates:yesterday');
    if (d.inDays < 7) return tr('saveDates:daysAgo', args: {'count': d.inDays});
    return '${time.day}.${time.month}.${time.year}';
  }
}

/// Reads the save [key] to take the place of the game on the screen. Where [keep] is given (a game is running) it is
/// asked only for a save that can be loaded; until the answer nothing of the save is laid aside and no autosave pushes
/// it out. [stayed]: the running game stays. Else [state] null: it could not be loaded (see
/// [SaveGameService.lastLoadProblem]).
Future<({GameState? state, bool stayed})> loadInPlace(BuildContext context, String key, Future<bool> Function()? keep) async {
  if (keep == null) return (state: await FullVersionWindow.loadSave(context, key), stayed: false);
  SaveGameService.spared = key;
  try {
    final found = await FullVersionWindow.loadSave(context, key, read: SaveGameService.checkGame);
    if (found == null || !context.mounted) return (state: null, stayed: false);
    if (!await keep() || !context.mounted) return (state: null, stayed: true);
    return (state: await FullVersionWindow.loadSave(context, key), stayed: false);
  } finally {
    SaveGameService.spared = null;
  }
}

/// Saving and loading in the style of the 3D interface: big rows that are
/// easy to hit with a finger. Loading is one tap on a save; saving can
/// replace an existing save.
class SaveLoad3D extends ConsumerStatefulWidget {
  final bool saving;

  /// Set when this is a page of another window: the content alone, without frame and title;
  /// called instead of closing once the game is saved or loaded.
  final VoidCallback? onDone;

  /// Asked before a save replaces the running game, which it keeps; false: do not load.
  final Future<bool> Function()? beforeLoad;

  const SaveLoad3D({super.key, required this.saving, this.onDone, this.beforeLoad});

  static Future<void> show(BuildContext context, {required bool saving}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => Theme(data: theme, child: SaveLoad3D(saving: saving)),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  @override
  ConsumerState<SaveLoad3D> createState() => _SaveLoad3DState();
}

class _SaveLoad3DState extends ConsumerState<SaveLoad3D> {
  final _name = TextEditingController();
  List<SaveEntry>? _saves;
  SaveEntry? _replace;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    List<SaveEntry> saves;
    try {
      saves = (await SaveGameService.getSaveList()).map(SaveEntry.of).toList();
    } catch (_) {
      saves = const [];
    }
    saves.sort((a, b) => b.time.compareTo(a.time));
    if (mounted) setState(() => _saves = saves);
  }

  void _tell(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  void _done() => widget.onDone == null ? Navigator.of(context).pop() : widget.onDone!();

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final name = _name.text.trim();
    final ok = await SaveGameService.saveGame(ref.read(gameStateProvider), name: name.isEmpty ? null : name);
    final old = _replace;
    if (ok && old != null) await SaveGameService.deleteSave(old.key);
    if (!mounted) return;
    setState(() => _busy = false);
    _tell(SaveGameService.saveMessage(ok, context.t('saveLoad:gameSaved')));
    if (ok) _done();
  }

  Future<void> _load(SaveEntry save) async {
    if (_busy) return;
    setState(() => _busy = true);
    final (:state, :stayed) = await loadInPlace(context, save.key, widget.beforeLoad);
    // The window was closed while the save was read: the game goes on, and nothing of the save may wait for it.
    if (!mounted) return SaveGameService.dropLoaded();
    setState(() => _busy = false);
    if (stayed) return;
    if (state == null) {
      if (SaveGameService.lastLoadProblem == LoadProblem.needsFullVersion) return;
      if (SaveGameService.lastLoadProblem == LoadProblem.removedMission) {
        if (await RemovedMissionDialog.showInGame(context, ref) && mounted) _done();
        return;
      }
      _tell(SaveGameService.loadMessage(context.t('saveLoad:couldNotLoad', args: {'name': save.name})));
      return;
    }
    ref.read(gameStateProvider.notifier).loadGameState(state);
    _tell(context.t('saveLoad:loaded', args: {'name': save.name}));
    _done();
  }

  Future<void> _delete(SaveEntry save) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.t('saveLoad:deleteTitle')),
        content: Text(context.t('saveLoad:deleteBody', args: {'name': save.name})),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(88, HudStyle.touch)),
            onPressed: () => Navigator.pop(c, false),
            child: Text(context.t('saveLoad:keep')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, HudStyle.touch), backgroundColor: HudStyle.bad),
            onPressed: () => Navigator.pop(c, true),
            child: Text(context.t('saveLoad:delete')),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await SaveGameService.deleteSave(save.key);
    if (_replace?.key == save.key) _replace = null;
    await _refresh();
  }

  void _pickToReplace(SaveEntry save) => setState(() {
        if (_replace?.key == save.key) {
          _replace = null;
          _name.clear();
        } else {
          _replace = save;
          _name.text = save.name;
        }
      });

  List<Widget> _content(List<SaveEntry>? saves, DateTime now) => [
      if (widget.saving) _saveBar(),
      Flexible(
        child: saves == null
            ? const Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())
            : saves.isEmpty
                ? Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(context.t('saveLoad:noSaves'), style: TextStyle(color: HudStyle.muted)),
                  )
                : ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.fromLTRB(12, widget.saving ? 4 : 12, 12, 12),
                    children: [
                      if (widget.saving)
                        Padding(
                          padding: EdgeInsets.fromLTRB(4, 8, 4, 6),
                          child: Text(context.t('saveLoad:tapToReplace'),
                              style: TextStyle(
                                  color: HudStyle.muted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1)),
                        ),
                      for (final s in saves) _row(s, now),
                    ],
                  ),
      ),
      ];

  @override
  Widget build(BuildContext context) {
    final saves = _saves;
    final now = DateTime.now();
    if (widget.onDone != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: Column(mainAxisSize: MainAxisSize.min, children: _content(saves, now)),
      );
    }
    final title = widget.saving ? context.t('saveLoad:saveGame') : context.t('saveLoad:loadGame');
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: !widget.saving,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  margin: const EdgeInsets.all(12),
                  decoration: HudStyle.box(color: HudStyle.panelSolid, radius: 16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      child: Row(children: [
                        Icon(widget.saving ? Icons.save : Icons.folder_open, color: HudStyle.gold),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(title,
                              style: const TextStyle(
                                  color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5)),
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
                    ..._content(saves, now),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _saveBar() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('saveName'),
              controller: _name,
              autofocus: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: const TextStyle(color: HudStyle.text, fontSize: 16),
              decoration: InputDecoration(
                // The name the save gets when none is typed.
                hintText: SaveGameService.defaultName,
                hintStyle: const TextStyle(color: HudStyle.muted),
                filled: true,
                fillColor: const Color(0x14FFFFFF),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: HudStyle.rim)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: HudStyle.rim)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: HudStyle.gold)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            key: const ValueKey('saveButton'),
            style: FilledButton.styleFrom(minimumSize: const Size(110, 50)),
            onPressed: _busy ? null : _save,
            icon: Icon(_replace == null ? Icons.save : Icons.sync),
            label: Text(_replace == null ? context.t('saveLoad:save') : context.t('saveLoad:replace')),
          ),
        ]),
      );

  Widget _row(SaveEntry s, DateTime now) {
    final chosen = _replace?.key == s.key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: chosen ? HudStyle.gold.withValues(alpha: 0.14) : const Color(0x14FFFFFF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: chosen ? HudStyle.gold : HudStyle.rim),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('save:${s.key}'),
          onTap: _busy ? null : () => widget.saving ? _pickToReplace(s) : _load(s),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(children: [
              const SizedBox(width: 14),
              Icon(s.name == 'Quick Save' ? Icons.bolt : Icons.bookmark_outline,
                  color: chosen ? HudStyle.gold : HudStyle.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15.5)),
                  const SizedBox(height: 2),
                  Text('${SaveGameService.kindOf(s.name)} · ${s.details(now)}',
                      key: ValueKey('saveKind:${s.key}'),
                      style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                ]),
              ),
              if (!widget.saving) const Icon(Icons.play_arrow, color: HudStyle.gold),
              IconButton(
                tooltip: context.t('saveLoad:delete'),
                icon: const Icon(Icons.delete_outline),
                color: HudStyle.muted,
                style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                onPressed: _busy ? null : () => _delete(s),
              ),
              const SizedBox(width: 4),
            ]),
          ),
        ),
      ),
    );
  }
}
