// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../services/save_game_service.dart';
import '../../services/store/access.dart';
import '../../ui3d/hud/hud_style.dart';
import 'start_backdrop.dart';

/// The list of saved games: autosaves, the quick save and the player's own saves, newest
/// first, with what each looked like when it was saved. Pops with the key of the save to load.
class LoadGameScreen extends StatefulWidget {
  const LoadGameScreen({super.key});

  @override
  State<LoadGameScreen> createState() => _LoadGameScreenState();
}

enum _Tab { all, autosaves, mine }

class _LoadGameScreenState extends State<LoadGameScreen> {
  List<Map<String, dynamic>>? _saves;
  _Tab _tab = _Tab.all;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await SaveGameService.getSaveList();
    list.sort((a, b) => (b['timestamp'] as String? ?? '').compareTo(a['timestamp'] as String? ?? ''));
    if (!mounted) return;
    setState(() {
      _saves = list;
      if (!list.any((s) => s['key'] == _selected)) _selected = list.isEmpty ? null : list.first['key'] as String;
    });
  }

  static bool _isAuto(Map<String, dynamic> s) => (s['name'] as String? ?? '').startsWith(SaveGameService.autoSaveName);
  static bool _isQuick(Map<String, dynamic> s) => s['name'] == 'Quick Save';

  List<Map<String, dynamic>> get _shown => [
        for (final s in _saves ?? const <Map<String, dynamic>>[])
          if (_tab == _Tab.all || (_tab == _Tab.autosaves && (_isAuto(s) || _isQuick(s))) || (_tab == _Tab.mine && !_isAuto(s) && !_isQuick(s))) s,
      ];

  /// The name of a save: the names the game gives are shown in the language of the app, a typed one as it was typed.
  static String _name(BuildContext context, Map<String, dynamic> s) {
    final name = '${s['name']}';
    if (_isQuick(s)) return context.t('load:quickSave');
    if (name == SaveGameService.defaultName) return context.t('load:unnamedSave');
    if (_isAuto(s)) return '${context.t('load:autosave')}${name.substring(SaveGameService.autoSaveName.length)}';
    return name;
  }

  /// The level noted with a save is the engine's English name of it (or "Mixed").
  static String _level(BuildContext context, String level) {
    if (level == 'Mixed') return context.t('load:mixedLevels');
    return AiDifficulty.values.where((d) => d.label == level).firstOrNull?.nameIn(context) ?? level;
  }

  static String _when(BuildContext context, String? iso) {
    final t = DateTime.tryParse(iso ?? '');
    if (t == null) return '';
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final hm = '${two(t.hour)}:${two(t.minute)}';
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    if (days == 0) return context.t('load:today', args: {'time': hm});
    if (days == 1) return context.t('load:yesterday', args: {'time': hm});
    return context.t('load:date', args: {'day': t.day, 'month': t.month, 'time': hm});
  }

  static String _facts(BuildContext context, Map<String, dynamic> s) {
    final parts = <String>[
      if (s['round'] != null) context.t('common:round', args: {'number': s['round'] as Object}),
      if (s['players'] != null) context.t('common:players', count: s['players'] as int),
      if ((s['level'] as String?)?.isNotEmpty ?? false) _level(context, s['level'] as String),
      if (s['fog'] == true) context.t('common:fogOfWar'),
      // The map the free game makes itself is named by the app, not by the player.
      if (s['map'] case final String map)
        context.t('editor:onMap', args: {'name': map == Access.smallWorldName ? context.t('fullVersion:smallWorldName') : map}),
    ];
    return parts.isEmpty ? context.t('load:savedGame') : parts.join(' · ');
  }

  Future<void> _delete(Map<String, dynamic> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: AlertDialog(
          title: Text(context.t('load:deleteTitle', args: {'name': _name(context, s)})),
          content: Text(context.t('load:deleteText')),
          actions: [
            OutlinedButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: Text(context.t('common:cancel'))),
            TextButton(key: const ValueKey('confirm-delete'), onPressed: () => Navigator.pop(context, true), child: Text(context.t('common:delete'), style: const TextStyle(color: HudStyle.bad))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await SaveGameService.deleteSave(s['key'] as String);
    await _reload();
  }

  Widget _row(Map<String, dynamic> s) {
    final selected = s['key'] == _selected;
    final icon = _isAuto(s) ? Icons.history : (_isQuick(s) ? Icons.bolt : Icons.bookmark_border);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('save-${s['key']}'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selected = s['key'] as String),
        onDoubleTap: () => Navigator.pop(context, s['key']),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: selected ? const Color(0x1AE3C27E) : null,
            border: Border.all(color: selected ? HudStyle.gold : Colors.transparent, width: selected ? 2 : 1),
          ),
          child: Row(children: [
            Icon(icon, color: HudStyle.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text([_name(context, s), _when(context, s['timestamp'] as String?)].where((p) => p.isNotEmpty).join(' · '), overflow: TextOverflow.ellipsis),
                Text(_facts(context, s), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
              ]),
            ),
            PopupMenuButton<String>(
              key: ValueKey('more-${s['key']}'),
              tooltip: context.t('common:more'),
              onSelected: (v) => v == 'delete' ? _delete(s) : null,
              itemBuilder: (_) => [PopupMenuItem(value: 'delete', child: Text(context.t('common:delete')))],
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saves = _saves;
    final shown = _shown;
    final sel = saves?.where((s) => s['key'] == _selected).firstOrNull;
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: const Color(0xFF101826),
        body: Stack(children: [
          const Positioned.fill(child: StartBackdrop()),
          Positioned.fill(child: Container(color: const Color(0x80080C13))),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(children: [
                  OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: Text(context.t('common:back'))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(context.t('load:title'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
                ]),
              ),
              Expanded(
                child: saves == null
                    ? const Center(child: CircularProgressIndicator())
                    : saves.isEmpty
                        ? Center(
                            child: Container(
                              key: const ValueKey('no-saves'),
                              width: 560,
                              margin: const EdgeInsets.all(16),
                              padding: const EdgeInsets.all(40),
                              decoration: HudStyle.box(),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Text(context.t('load:noSaves'), style: const TextStyle(fontSize: 22)),
                                const SizedBox(height: 10),
                                Text(context.t('load:noSavesText'), textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted)),
                                const SizedBox(height: 22),
                                SizedBox(height: 52, child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.t('load:startNewGame')))),
                              ]),
                            ),
                          )
                        : LayoutBuilder(builder: (context, c) {
                            final wide = c.maxWidth >= 900;
                            final list = Container(
                              decoration: HudStyle.box(),
                              padding: const EdgeInsets.all(16),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Wrap(spacing: 8, children: [
                                  for (final (t, l) in [
                                    (_Tab.all, context.t('load:all')),
                                    (_Tab.autosaves, context.t('load:autosaves')),
                                    (_Tab.mine, context.t('load:mySaves')),
                                  ])
                                    ChoiceChip(key: ValueKey('tab-${t.name}'), label: Text(l), selected: _tab == t, onSelected: (_) => setState(() {
                                      _tab = t;
                                      // The selection follows the list that is shown.
                                      _selected = _shown.isEmpty ? null : _shown.first['key'] as String;
                                    })),
                                ]),
                                const SizedBox(height: 12),
                                Expanded(child: ListView(children: [for (final s in shown) _row(s)])),
                                Text(context.t('load:autosaveNote'), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
                              ]),
                            );
                            final detail = sel == null ? const SizedBox.shrink() : _Detail(save: sel, onLoad: () => Navigator.pop(context, sel['key']), onDelete: () => _delete(sel));
                            return wide
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(36, 8, 36, 36),
                                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 3, child: list), const SizedBox(width: 20), Expanded(flex: 2, child: detail)]),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                                    child: Column(children: [Expanded(child: list), const SizedBox(height: 8), if (sel != null) _LoadBar(save: sel, onLoad: () => Navigator.pop(context, sel['key']))]),
                                  );
                          }),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  final Map<String, dynamic> save;
  final VoidCallback onLoad;
  final VoidCallback onDelete;
  const _Detail({required this.save, required this.onLoad, required this.onDelete});

  @override
  Widget build(BuildContext context) => Container(
        decoration: HudStyle.box(),
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 120, child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(10)), child: SizedBox.expand(child: StartBackdrop(focusX: .75)))),
          const SizedBox(height: 12),
          Text(_LoadGameScreenState._name(context, save), style: const TextStyle(fontSize: 19)),
          Text(_LoadGameScreenState._when(context, save['timestamp'] as String?), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          const SizedBox(height: 12),
          Text(_LoadGameScreenState._facts(context, save), style: const TextStyle(fontSize: 14)),
          const Spacer(),
          SizedBox(height: 52, child: FilledButton(key: const ValueKey('load-this'), onPressed: onLoad, child: Text(context.t('load:loadThis')))),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton(key: const ValueKey('delete-this'), onPressed: onDelete, child: Text(context.t('common:delete'), style: const TextStyle(color: HudStyle.bad)))),
        ]),
      );
}

class _LoadBar extends StatelessWidget {
  final Map<String, dynamic> save;
  final VoidCallback onLoad;
  const _LoadBar({required this.save, required this.onLoad});

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: double.infinity,
          decoration: HudStyle.box(),
          padding: const EdgeInsets.all(12),
          child: Text('${_LoadGameScreenState._name(context, save)} · ${_LoadGameScreenState._facts(context, save)}', style: const TextStyle(fontSize: 14)),
        ),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, height: 52, child: FilledButton(key: const ValueKey('load-this'), onPressed: onLoad, child: Text(context.t('load:loadThis')))),
      ]);
}
