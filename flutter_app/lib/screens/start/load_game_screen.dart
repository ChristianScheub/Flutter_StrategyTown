// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../services/save_game_service.dart';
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

  static String _when(String? iso) {
    final t = DateTime.tryParse(iso ?? '');
    if (t == null) return '';
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final hm = '${two(t.hour)}:${two(t.minute)}';
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    if (days == 0) return 'today $hm';
    if (days == 1) return 'yesterday $hm';
    return '${t.day}/${t.month} $hm';
  }

  static String _facts(Map<String, dynamic> s) {
    final parts = <String>[
      if (s['round'] != null) 'Round ${s['round']}',
      if (s['players'] != null) '${s['players']} players',
      if ((s['level'] as String?)?.isNotEmpty ?? false) s['level'] as String,
      if (s['fog'] == true) 'Fog of war',
    ];
    return parts.isEmpty ? 'Saved game' : parts.join(' · ');
  }

  Future<void> _delete(Map<String, dynamic> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Theme(
        data: HudStyle.theme(Theme.of(context)),
        child: AlertDialog(
          title: Text('Delete “${s['name']}”?'),
          content: const Text('The save and its recording are deleted. This cannot be undone.'),
          actions: [
            OutlinedButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(key: const ValueKey('confirm-delete'), onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: HudStyle.bad))),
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
                Text('${s['name']}${_when(s['timestamp'] as String?).isEmpty ? '' : ' · ${_when(s['timestamp'] as String?)}'}', overflow: TextOverflow.ellipsis),
                Text(_facts(s), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
              ]),
            ),
            PopupMenuButton<String>(
              key: ValueKey('more-${s['key']}'),
              tooltip: 'More',
              onSelected: (v) => v == 'delete' ? _delete(s) : null,
              itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Delete'))],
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
                  OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: const Text('‹ Back')),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Load game', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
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
                                const Text('No saved games yet', style: TextStyle(fontSize: 22)),
                                const SizedBox(height: 10),
                                const Text('Start a game and it saves itself every 15 minutes.', textAlign: TextAlign.center, style: TextStyle(color: HudStyle.muted)),
                                const SizedBox(height: 22),
                                SizedBox(height: 52, child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Start a new game'))),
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
                                  for (final (t, l) in [(_Tab.all, 'All'), (_Tab.autosaves, 'Autosaves'), (_Tab.mine, 'My saves')])
                                    ChoiceChip(key: ValueKey('tab-${t.name}'), label: Text(l), selected: _tab == t, onSelected: (_) => setState(() {
                                      _tab = t;
                                      // The selection follows the list that is shown.
                                      _selected = _shown.isEmpty ? null : _shown.first['key'] as String;
                                    })),
                                ]),
                                const SizedBox(height: 12),
                                Expanded(child: ListView(children: [for (final s in shown) _row(s)])),
                                const Text('The game saves itself every 15 minutes; the latest three autosaves are kept.', style: TextStyle(fontSize: 14, color: HudStyle.muted)),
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
          Text('${save['name']}', style: const TextStyle(fontSize: 19)),
          Text(_LoadGameScreenState._when(save['timestamp'] as String?), style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
          const SizedBox(height: 12),
          Text(_LoadGameScreenState._facts(save), style: const TextStyle(fontSize: 14)),
          const Spacer(),
          SizedBox(height: 52, child: FilledButton(key: const ValueKey('load-this'), onPressed: onLoad, child: const Text('Load this game'))),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton(key: const ValueKey('delete-this'), onPressed: onDelete, child: const Text('Delete', style: TextStyle(color: HudStyle.bad)))),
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
          child: Text('${save['name']} · ${_LoadGameScreenState._facts(save)}', style: const TextStyle(fontSize: 14)),
        ),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, height: 52, child: FilledButton(key: const ValueKey('load-this'), onPressed: onLoad, child: const Text('Load this game'))),
      ]);
}
