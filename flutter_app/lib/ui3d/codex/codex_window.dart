// The "How to play" window (More > Help and the start screen; the code calls it codex): tabs, search, the list of a tab and the page
// of an entry. Narrow: the list, then the page; wide: the list beside the page.
// What is listed and drawn comes from the tabs in `sections/` (codex_section).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/hud_nav.dart';
import '../hud/hud_style.dart';
import '../hud/hud_window.dart';
import 'codex_section.dart';
import 'codex_strings.dart';
import 'codex_widgets.dart';
import 'sections/buildings_section.dart';
import 'sections/research_section.dart';
import 'sections/rules_section.dart';
import 'sections/scenarios_section.dart';
import 'sections/start_section.dart';
import 'sections/units_section.dart';

/// The tabs, in the order they are shown.
const codexSections = <CodexSection>[
  StartSection(),
  UnitsSection(),
  BuildingsSection(),
  ResearchSection(),
  ScenariosSection(),
  RulesSection(),
];

/// The room the list and the page need to stand side by side.
const _wideFrom = 840.0;

/// What a list row and a header take, roughly: to scroll near a row that is
/// not built yet.
const _rowExtent = 64.0, _headerExtent = 34.0;

class CodexWindow extends StatefulWidget {
  final GameState? state;

  /// The entry to open first (null: the list of [tab]).
  final CodexRef? initial;

  /// The tab to start on.
  final CodexTab tab;

  const CodexWindow({super.key, this.state, this.initial, this.tab = CodexTab.start});

  static Future<void> open(BuildContext context,
          {GameState? state, CodexRef? target, CodexTab tab = CodexTab.start}) =>
      HudWindow.show(
          context, CodexWindow(state: state, initial: target, tab: tab),
          door: HudDoor.more);

  @override
  State<CodexWindow> createState() => _CodexWindowState();
}

/// A header of the list, or one of its rows.
typedef _Item = ({String? header, int count, CodexEntry? entry});

class _CodexWindowState extends State<CodexWindow> {
  late CodexTab _tab = widget.initial?.tab ?? widget.tab;
  late CodexRef? _open = widget.initial;

  /// The page it opened at was never left for a list: the back button leads out of the window then, the player has not seen
  /// a list.
  late bool _direct = widget.initial != null;
  String? _filter;

  /// The entry a link led to: its row is brought into view.
  CodexRef? _linked;

  /// The row that was brought into view last.
  CodexRef? _anchor;
  final _anchorRow = GlobalKey();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _selectedChip = GlobalKey();

  /// The entries of the tabs, made when first asked for.
  final _entries = <CodexTab, List<CodexEntry>>{};
  late CodexContext _codex;

  String get _query => _search.text.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    _linked = widget.initial;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _entries.clear(); // the language may be another one
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  CodexSection _section(CodexTab tab) => codexSections.firstWhere((s) => s.tab == tab);

  List<CodexEntry> _of(CodexTab tab) => _entries[tab] ??= _section(tab).entries(_codex);

  /// The tabs to show: one without a single entry is left out.
  List<CodexSection> get _sections => [
        for (final s in codexSections)
          if (_of(s.tab).isNotEmpty) s
      ];

  /// A link from a page: to its tab, with the list showing the row.
  void _follow(CodexRef ref) {
    setState(() {
      _search.clear();
      _filter = null;
      _tab = ref.tab;
      _open = ref;
      _linked = ref;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  void _reveal() {
    final linked = _linked;
    // Narrow, on a page: there is no list yet. It is done on the way back.
    if (!mounted || linked == null || !_scroll.hasClients) return;
    final chip = _selectedChip.currentContext;
    if (chip != null) Scrollable.ensureVisible(chip, alignment: 0.5);
    final items = _items();
    final index = items.indexWhere((i) => i.entry?.ref == linked);
    if (index < 0) return;
    var top = -_scroll.position.viewportDimension / 3;
    for (final item in items.take(index)) {
      top += item.entry == null ? _headerExtent : _rowExtent;
    }
    _scroll.jumpTo(top.clamp(0.0, _scroll.position.maxScrollExtent));
    _linked = null;
    // Near enough for the row to be built: then exactly.
    setState(() => _anchor = linked);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _anchorRow.currentContext;
      if (row != null) Scrollable.ensureVisible(row, alignment: 0.3);
    });
  }

  void _back() {
    setState(() => _open = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  void _setTab(CodexTab tab) => setState(() {
        _search.clear();
        _filter = null;
        _tab = tab;
        _open = null;
        if (_scroll.hasClients) _scroll.jumpTo(0);
      });

  List<_Item> _items() {
    final items = <_Item>[];
    void add(List<CodexEntry> entries, {String? title}) {
      if (title != null) items.add((header: title, count: entries.length, entry: null));
      String group = '';
      for (final e in entries) {
        if (title == null && e.group.isNotEmpty && e.group != group) {
          group = e.group;
          items.add((header: group, count: entries.where((x) => x.group == group).length, entry: null));
        }
        items.add((header: null, count: 0, entry: e));
      }
    }

    final q = _query;
    if (q.isEmpty) {
      add([
        for (final e in _of(_tab))
          if (_filter == null || e.filter == _filter) e
      ]);
    } else {
      bool hit(CodexEntry e) => '${e.title}\n${e.subtitle}\n${e.text}'.toLowerCase().contains(q);
      for (final s in _sections) {
        final found = _of(s.tab).where(hit).toList();
        if (found.isNotEmpty) add(found, title: _codex.strings.tab(s.tab));
      }
    }
    return items;
  }

  CodexEntry? _find(CodexRef? ref) => ref == null ? null : _of(ref.tab).where((e) => e.ref == ref).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final strings = CodexStrings.of(context);
    return HudWindow(
      title: strings.title,
      icon: Icons.auto_stories_outlined,
      maxWidth: 1120,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= _wideFrom;
        _codex = CodexContext(
            state: widget.state,
            strings: strings,
            wide: wide,
            part: _open?.part,
            open: _follow,
            find: _find);
        final items = _items();
        final shown = _find(_open) ?? (wide ? items.where((i) => i.entry != null).firstOrNull?.entry : null);
        if (wide || shown == null) _direct = false; // (the list is seen)
        return PopScope(
          // The back button of a phone leads from a page to its list first.
          canPop: wide || shown == null || _direct && shown.ref == widget.initial,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _back();
          },
          child: wide ? _wide(items, shown) : _narrow(items, shown),
        );
      }),
    );
  }

  Widget _wide(List<_Item> items, CodexEntry? shown) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(children: [
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in _sections)
                  HudPill(
                    key: ValueKey('codex-tab-${s.tab.name}'),
                    label: _codex.strings.tab(s.tab),
                    selected: s.tab == _tab && _query.isEmpty,
                    onTap: () => _setTab(s.tab),
                  ),
              ]),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 280, child: _searchField()),
          ]),
        ),
        const Divider(height: 1, color: HudStyle.rim),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 330, child: Column(children: [_filters(wide: true), Expanded(child: _list(items, shown))])),
            const VerticalDivider(width: 1, thickness: 1, color: HudStyle.rim),
            Expanded(child: shown == null ? const SizedBox.shrink() : _page(shown)),
          ]),
        ),
      ]);

  Widget _narrow(List<_Item> items, CodexEntry? shown) {
    if (shown != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextButton.icon(
          key: const ValueKey('codexBack'),
          onPressed: _back,
          icon: const Icon(Icons.chevron_left),
          label: Text(_codex.strings.tab(shown.ref.tab)),
        ),
        Expanded(child: _page(shown)),
      ]);
    }
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 8), child: _searchField()),
      _tabStrip(),
      _filters(wide: false),
      Expanded(child: _list(items, null)),
    ]);
  }

  /// Narrow: all tabs always in sight, icon over word.
  Widget _tabStrip() => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: HudStyle.rim))),
        child: Row(children: [
          for (final s in _sections)
            Expanded(
              child: Builder(builder: (context) {
                final on = s.tab == _tab && _query.isEmpty;
                final tone = on ? HudStyle.gold : HudStyle.muted;
                return Semantics(
                  button: true,
                  selected: on,
                  child: InkWell(
                    key: ValueKey('codex-tab-${s.tab.name}'),
                    onTap: () => _setTab(s.tab),
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: on ? HudStyle.gold : Colors.transparent, width: 2.5)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(s.icon, size: 20, color: tone),
                        const SizedBox(height: 3),
                        // A longer word of another language shrinks, it does not cut.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_codex.strings.tab(s.tab),
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: tone)),
                        ),
                      ]),
                    ),
                  ),
                );
              }),
            ),
        ]),
      );

  Widget _searchField() => TextField(
        key: const ValueKey('codexSearch'),
        controller: _search,
        onChanged: (_) => setState(() {
          _open = null;
          if (_scroll.hasClients) _scroll.jumpTo(0);
        }),
        style: const TextStyle(color: HudStyle.text, fontSize: 14.5),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, color: HudStyle.muted, size: 20),
          hintText: _codex.strings.searchHint,
          hintStyle: const TextStyle(color: HudStyle.muted),
          filled: true,
          isDense: true,
          fillColor: const Color(0xFF1D2736),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.rim)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.gold)),
        ),
      );

  /// The chips of the tab: wrapped where there is room, else scrolled sideways.
  Widget _filters({required bool wide}) {
    final filters = _query.isEmpty ? _section(_tab).filters(_codex) : const <(String, String)>[];
    if (filters.isEmpty) return const SizedBox.shrink();
    Widget chip(String? id, String label) {
      final on = _filter == id;
      return Padding(
        key: on ? _selectedChip : null,
        padding: const EdgeInsets.only(right: 6),
        child: InkWell(
          key: ValueKey('codex-filter-${id ?? 'all'}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() {
            _filter = id;
            _open = null;
            if (_scroll.hasClients) _scroll.jumpTo(0);
          }),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: on ? const Color(0x33E3C27E) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: on ? HudStyle.gold : const Color(0x33FFFFFF)),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5, color: on ? HudStyle.gold : HudStyle.muted, fontWeight: FontWeight.w700)),
          ),
        ),
      );
    }

    final chips = [chip(null, _codex.strings.all), for (final (id, label) in filters) chip(id, label)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: wide
            ? Wrap(runSpacing: 6, children: chips)
            : SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: chips)),
      ),
    );
  }

  Widget _list(List<_Item> items, CodexEntry? shown) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(_codex.strings.nothingFound, style: const TextStyle(color: HudStyle.muted)),
      );
    }
    return ListView.builder(
      key: const ValueKey('codexList'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 14),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final (:header, :count, :entry) = items[i];
        return entry == null
            ? Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                child: CodexHeading(header!, trailing: '$count'),
              )
            : _row(entry, selected: entry.ref == shown?.ref);
      },
    );
  }

  Widget _row(CodexEntry e, {required bool selected}) => Padding(
        key: e.ref == _anchor ? _anchorRow : null,
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected ? const Color(0x2EE3C27E) : codexCard,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: selected ? HudStyle.gold : const Color(0x22FFFFFF))),
          child: InkWell(
            key: ValueKey('codex-row-${e.ref}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() {
              _open = e.ref;
              // A hit of the search keeps the hits in the list.
              if (_query.isEmpty) _tab = e.ref.tab;
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
              child: Row(children: [
                CodexDisc(size: 44, child: e.art(36)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HudStyle.text, fontSize: 14.5, fontWeight: FontWeight.w700)),
                    if (e.subtitle.isNotEmpty)
                      Text(e.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                  ]),
                ),
                if (e.unlocked == false)
                  const Padding(
                      padding: EdgeInsets.only(left: 8), child: Icon(Icons.lock_outline, size: 15, color: HudStyle.muted)),
                if (e.era != null) Padding(padding: const EdgeInsets.only(left: 8), child: CodexEraBadge(e.era!)),
              ]),
            ),
          ),
        ),
      );

  Widget _page(CodexEntry entry) => SingleChildScrollView(
        key: ValueKey('codex-page-${entry.ref}'),
        padding: EdgeInsets.fromLTRB(_codex.wide ? 22 : 14, _codex.wide ? 18 : 2, _codex.wide ? 22 : 14, 20),
        child: _section(entry.ref.tab).page(_codex, entry),
      );
}
