// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'cyber_panel.dart' show CyberView;
import 'era_view.dart';
import 'hud_nav.dart';
import 'hud_style.dart';
import 'era_chip.dart' show EraBadge;
import 'mastery_panel.dart';
import 'round_report.dart' show nearestCityName;
import 'model_icon.dart' show ResourceIcon;
import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import '../../services/autopilot/research_planner.dart';
import '../../services/autopilot/research_provider.dart';
import '../../services/autopilot/research_runner.dart';
import '../../l10n/engine_texts.dart';

/// The two tabs of the research screen.
enum TechTreeTab { research, mastery }

/// Where a technology stands for the current player.
enum TechStatus { researched, researching, available, locked, soon }

/// What the filter of the tree leaves lit; the rest is dimmed (the tree keeps
/// its shape, so nothing jumps).
enum TechFilter {
  all('All'),
  military('Military'),
  economy('Economy'),
  available('Available now');

  final String label;
  const TechFilter(this.label);
}

/// The research tree in the style of the 3D interface: one band per era
/// (one tab per era of `EraRules.eras`, with the planned Stone Age before the first era locked), columns are
/// tiers, rows are branches, lines show what the selected technology needs
/// and what it opens. Tap a technology for its details and to start it: in a
/// side column on a wide screen, in a sheet at the bottom on a narrow one.
bool _wholeEra(Technology tech) {
  if (tech.requires.length < 2) return false;
  final others = TechTree.standard.technologies.where((t) =>
      t.era == tech.era && t.id != tech.id && t.chapterCostShare == 0);
  return others.length == tech.requires.length && others.every((t) => tech.requires.contains(t.id));
}

class TechTree3D extends ConsumerStatefulWidget {
  /// A technology to show selected when the tree opens (null: the recommended one).
  final String? focus;

  /// The tab it opens on.
  final TechTreeTab tab;

  const TechTree3D({super.key, this.focus, this.tab = TechTreeTab.research});

  /// Opens the tree over the map.
  static Future<void> show(BuildContext context, {String? focus, TechTreeTab tab = TechTreeTab.research}) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: HudPageFrame(active: HudDoor.research, child: TechTree3D(focus: focus, tab: tab))),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
      ),
    ));
  }

  static TechStatus statusOf(GameState state, String me, Technology t) {
    final research = state.researchOf(me);
    if (research.completed.contains(t.id)) return TechStatus.researched;
    if (research.active.values.any((a) => a.techId == t.id)) return TechStatus.researching;
    if (!t.implemented) return TechStatus.soon;
    if (t.requires.every(research.completed.contains) && ResearchRules.eraUnlocked(state, me, t.era)) {
      return TechStatus.available;
    }
    return TechStatus.locked;
  }

  static Color colorOf(TechStatus s) => switch (s) {
        TechStatus.researched => HudStyle.gold,
        TechStatus.researching => const Color(0xFF64B5F6),
        TechStatus.available => HudStyle.good,
        TechStatus.locked => const Color(0xFF6B7480),
        TechStatus.soon => const Color(0xFF454C56),
      };

  static IconData iconOf(TechBranch b) => switch (b) {
        TechBranch.economy => Icons.savings,
        TechBranch.science => Icons.science,
        TechBranch.land => Icons.military_tech,
        TechBranch.defence => Icons.fort,
        TechBranch.naval => Icons.sailing,
        TechBranch.air => Icons.flight,
      };

  static final eraNames = {for (final e in EraRules.eras) e.number: e.name};
  static const branchNames = {
    TechBranch.economy: 'Economy',
    TechBranch.science: 'Science',
    TechBranch.land: 'Land military',
    TechBranch.defence: 'Defence',
    TechBranch.naval: 'Naval',
    TechBranch.air: 'Air',
  };

  /// A branch's name in the current language ([branchNames] is the English).
  static String branchName(BuildContext context, TechBranch b) => context.t(switch (b) {
        TechBranch.economy => 'techTree:branchEconomy',
        TechBranch.science => 'techTree:branchScience',
        TechBranch.land => 'techTree:branchLand',
        TechBranch.defence => 'techTree:branchDefence',
        TechBranch.naval => 'techTree:branchNaval',
        TechBranch.air => 'techTree:branchAir',
      });

  /// A filter's name in the current language ([TechFilter.label] is the English).
  static String filterName(BuildContext context, TechFilter f) => context.t(switch (f) {
        TechFilter.all => 'techTree:filterAll',
        TechFilter.military => 'techTree:filterMilitary',
        TechFilter.economy => 'techTree:filterEconomy',
        TechFilter.available => 'techTree:filterAvailable',
      });

  /// Whether [t] is lit by [filter].
  static bool lit(TechFilter filter, GameState state, String me, Technology t) => switch (filter) {
        TechFilter.all => true,
        TechFilter.military => EraView.isMilitary(t),
        TechFilter.economy => !EraView.isMilitary(t),
        TechFilter.available => statusOf(state, me, t) == TechStatus.available,
      };

  @override
  ConsumerState<TechTree3D> createState() => _TechTree3DState();
}

/// How the tree is laid out for a window.
enum _Mode {
  /// Narrow or portrait: the details are a sheet at the bottom.
  sheet,

  /// Phone held sideways: a narrow side column that can be folded away.
  side,

  /// Desktop and tablet: a wide side column.
  wide,
}

class _TechTree3DState extends ConsumerState<TechTree3D> {
  int? _era;
  String? _selected;
  TechFilter _filter = TechFilter.all;
  late TechTreeTab _tab = widget.tab;

  /// The side column is folded away (phone held sideways).
  bool _folded = false;

  /// Where the tree is panned to, and whether it still has to bring the
  /// selected technology into view (on opening and when the era changes).
  final _view = TransformationController();
  bool _focusPending = true;
  final _tabKey = GlobalKey();

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // The star is preselected: open the tree, press Research.
    final state = ref.read(gameStateProvider);
    final me = state.currentPlayerId;
    final star = widget.focus ?? EraView.recommended(state, me);
    if (star != null && TechTree.standard.byId(star) != null) {
      _selected = star;
      _era = TechTree.standard.byId(star)?.era;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _showTab());
  }

  /// Scrolls the strip of eras to the open one.
  void _showTab() {
    final tab = _tabKey.currentContext;
    if (tab != null && mounted) Scrollable.ensureVisible(tab, duration: Duration.zero, alignment: 0.5);
  }

  static _Mode _modeOf(Size size) {
    if (size.width < 600 || size.height > size.width) return _Mode.sheet;
    return size.width < 900 ? _Mode.side : _Mode.wide;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final tree = TechTree.standard;
    final research = state.researchOf(me);
    final size = MediaQuery.sizeOf(context);
    final mode = _modeOf(size);
    // Open the newest era that is unlocked.
    final era = _era ??= EraRules.eraOf(state, me);
    final techs = tree.technologies.where((t) => t.era == era).toList();
    final compact = size.width < 900;
    final layout = TechLayout.of(techs, compact: compact, heightScale: MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6));
    final selected = _selected == null ? null : tree.byId(_selected!);
    final visible = EraRules.visibleRivals(state, me);
    final star = EraView.recommended(state, me);
    final auto = ref.watch(researchAutopilotProvider);
    // The technology the research autopilot starts next (null: it is off).
    _nextId = auto.settings.enabled ? ResearchPlanner.ranked(state, me, auto.settings).firstOrNull?.tech.id : null;
    final graph = _graph(techs, layout, state, me, research, compact, star, visible);

    Widget? sideColumn() {
      if (mode == _Mode.sheet) return null;
      final width = mode == _Mode.wide ? 340.0 : 250.0;
      if (_folded) {
        return Container(
          width: 48,
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: HudStyle.rim))),
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 4),
          child: IconButton(
            key: const ValueKey('techUnfold'),
            tooltip: context.t('techTree:showDetails'),
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _folded = false),
          ),
        );
      }
      return Container(
        key: const ValueKey('techSide'),
        width: width,
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: HudStyle.rim))),
        child: selected == null
            ? _emptyDetails(state, me, research, star)
            : _details(selected, state, me, research, visible, star, side: true),
      );
    }

    final side = sideColumn();
    final mastery = _tab == TechTreeTab.mastery;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(mode == _Mode.wide ? 24 : 8),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: HudStyle.box(color: const Color(0xF20D131B), radius: 16),
                child: Column(
                  children: [
                    if (mastery) ...[
                      _masteryHeader(state, me, mode),
                      const Divider(height: 1, color: HudStyle.rim),
                      if (!ResearchRules.hasLibrary(state, me)) _noLibrary(),
                      const Expanded(child: MasteryPanel()),
                    ] else ...[
                    _header(state, me, research, era, mode, star),
                    _autoStrip(auto),
                    const Divider(height: 1, color: HudStyle.rim),
                    _gate(state, me, era, mode),
                    if (CyberView.slowedLine(state, me, context: context) case final slowed?) _hackBanner(slowed),
                    if (!ResearchRules.hasLibrary(state, me)) _noLibrary(),
                    const Divider(height: 1, color: HudStyle.rim),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            // On a phone a tap into the tree closes the sheet below it.
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: mode == _Mode.sheet && _selected != null ? () => setState(() => _selected = null) : null,
                              child: graph,
                            ),
                          ),
                          if (side != null) side,
                        ],
                      ),
                    ),
                    if (mode == _Mode.sheet && selected != null)
                      Container(
                        key: const ValueKey('techSheet'),
                        constraints: BoxConstraints(maxHeight: size.height * 0.46),
                        decoration: const BoxDecoration(border: Border(top: BorderSide(color: HudStyle.rim))),
                        child: _details(selected, state, me, research, visible, star, side: false),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Header -------------------------------------------------------------------

  /// "Research slowed 30 % for 6 more rounds, by Borealis": a hack on the player's research runs (arsenal concept 6.2.5, stage 4).
  Widget _hackBanner(String text) => Container(
        key: const ValueKey('hackBanner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: const Color(0x24FF8A7A),
        child: Row(children: [
          const Icon(Icons.security, size: 16, color: HudStyle.bad),
          const SizedBox(width: 8),
          Flexible(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 12.5))),
        ]),
      );

  Widget _noLibrary() => Container(
        key: const ValueKey('noLibraryBanner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: const Color(0x24E3A84E),
        child: Row(children: [
          Icon(Icons.lock_outline, size: 16, color: Color(0xFFE3A84E)),
          SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: context.t('techTree:noLibraryBold'), style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: context.t('techTree:noLibraryRest')),
              ]),
              style: TextStyle(color: Color(0xFFF2D9A8), fontSize: 12.5),
            ),
          ),
        ]),
      );

  /// The technology the research autopilot takes next (set in [build]).
  String? _nextId;

  /// A thin strip under the header: the research autopilot's goal and its switch.
  Widget _autoStrip(ResearchRunner auto) {
    final s = auto.settings;
    return Padding(
      key: const ValueKey('techAutoStrip'),
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 2),
      child: Row(children: [
        Icon(Icons.auto_mode, size: 16, color: s.enabled ? HudStyle.gold : HudStyle.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            s.enabled ? context.t('techTree:autopilotOn', args: {'goal': s.goal.label}) : context.t('techTree:autopilotOff'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: s.enabled ? HudStyle.text : HudStyle.muted, fontSize: 12.5),
          ),
        ),
        Switch(
          key: const ValueKey('techAutoSwitch'),
          value: s.enabled,
          onChanged: (v) => auto.update(s.copyWith(enabled: v)),
        ),
      ]),
    );
  }

  Widget _header(GameState state, String me, PlayerResearch research, int era, _Mode mode, String? star) {
    final tree = TechTree.standard;
    final sheet = mode == _Mode.sheet;
    // Era 0 (Stone Age) is only planned: locked. Every era of the table has its tab (the Digital Age is the last).
    Widget tab(int e) => _eraTab(
          e,
          selected: e == era,
          open: ResearchRules.eraUnlocked(state, me, e),
          done: tree.technologies.where((t) => t.era == e && research.completed.contains(t.id)).length,
          total: tree.technologies.where((t) => t.era == e).length,
          named: sheet || mode == _Mode.wide,
        );
    final tabs = <Widget>[
      _plannedTab('0', context.t('techTree:stoneAge')),
      for (final i in EraRules.eras) tab(i.number),
    ];
    final close = HudButton(
      icon: Icons.close,
      tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
      size: HudStyle.touch,
      onPressed: () => Navigator.of(context).maybePop(),
    );
    final title = _tabSwitch();
    final running = research.active.values.firstOrNull;
    final filter = _filterButton(sheet, state, me);
    final strip = SingleChildScrollView(
      key: const ValueKey('eraTabs'),
      scrollDirection: Axis.horizontal,
      child: Row(children: [for (final t in tabs) Padding(padding: const EdgeInsets.only(right: 6), child: t)]),
    );
    if (sheet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Flexible(child: title), const SizedBox(width: 8), close]),
          const SizedBox(height: 6),
          strip,
          const SizedBox(height: 6),
          Row(children: [
            filter,
            const SizedBox(width: 8),
            if (running != null)
              Expanded(child: _runningChip(running))
            else if (star != null)
              Expanded(child: _starChip(star)),
          ]),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
      child: Row(children: [
        title,
        const SizedBox(width: 10),
        Expanded(child: strip),
        const SizedBox(width: 6),
        filter,
        const SizedBox(width: 6),
        close,
      ]),
    );
  }

  /// Research | Mastery: two buttons in one pill.
  Widget _tabSwitch() {
    Widget tab(TechTreeTab t, IconData icon, String label) {
      final on = _tab == t;
      return InkWell(
        key: ValueKey('tab-${t.name}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => setState(() => _tab = t),
        child: Container(
          height: HudStyle.touch,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? const Color(0x33E3C27E) : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? HudStyle.gold : Colors.transparent, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: on ? HudStyle.gold : HudStyle.muted, size: 20),
            const SizedBox(width: 6),
            Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: on ? HudStyle.gold : HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700))),
          ]),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: HudStyle.rim)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: tab(TechTreeTab.research, Icons.science, context.t('techTree:tabResearch'))),
        Flexible(child: tab(TechTreeTab.mastery, Icons.shield, context.t('techTree:tabMastery'))),
      ]),
    );
  }

  /// The header of the mastery tab: the tabs, the highest level the era allows,
  /// the state of the research slots, "?" and close.
  Widget _masteryHeader(GameState state, String me, _Mode mode) {
    final era = EraRules.eraOf(state, me);
    final cap = MasteryRules.eraCap(era);
    final (free, all) = MasteryView.slots(state, me);
    final slotText = all == 0
        ? context.t('techTree:slotNoUniversity')
        : free > 0
            ? context.t('techTree:slotFree', args: {'free': free})
            : context.t('techTree:slotBusy');
    final chip = Container(
      key: const ValueKey('masteryMaxLevel'),
      height: HudStyle.touch,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: HudStyle.rim)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        EraBadge(EraRules.romanOf(era), size: 26),
        const SizedBox(width: 8),
        Flexible(
            child: Text(context.t('techTree:maxLevel', args: {'cap': cap}),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600))),
      ]),
    );
    final slotLabel = Text(slotText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: free > 0 ? HudStyle.good : HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600));
    final slot = Container(
      key: const ValueKey('masterySlots'),
      height: HudStyle.touch,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22), border: Border.all(color: free > 0 ? HudStyle.good : HudStyle.rim)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(free > 0 ? Icons.radio_button_unchecked : Icons.circle, size: 16, color: free > 0 ? HudStyle.good : const Color(0xFF64B5F6)),
        const SizedBox(width: 8),
        mode == _Mode.sheet
            ? Flexible(child: slotLabel)
            : slotLabel,
      ]),
    );
    final help = HudButton(
      icon: Icons.help_outline,
      tooltip: context.t('techTree:masteryHelp'),
      onPressed: () => MasteryHelp.show(context),
    );
    final close = HudButton(
      icon: Icons.close,
      tooltip: HudStyle.withKey(context, context.t('common:close'), 'Esc'),
      onPressed: () => Navigator.of(context).maybePop(),
    );
    final sheet = mode == _Mode.sheet;
    if (sheet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Flexible(child: _tabSwitch()), const SizedBox(width: 8), help, const SizedBox(width: 6), close]),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [chip, slot]),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
      child: Row(children: [
        _tabSwitch(),
        const SizedBox(width: 10),
        // At a large text size the chips scroll instead of squeezing.
        Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [chip, const SizedBox(width: 8), slot]))),
        help,
        const SizedBox(width: 6),
        close,
      ]),
    );
  }

  Widget _runningChip(ActiveResearch a) {
    final t = TechTree.standard.byId(a.techId);
    return Container(
      height: HudStyle.touch,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF64B5F6)),
      ),
      child: Row(children: [
        const Icon(Icons.hourglass_bottom, size: 18, color: Color(0xFF64B5F6)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(context.t('techTree:runningChip', args: {'name': t?.name ?? a.techId, 'turns': a.turnsLeft}),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 14)),
        ),
      ]),
    );
  }

  Widget _starChip(String id) {
    final t = TechTree.standard.byId(id);
    return InkWell(
      key: const ValueKey('starChip'),
      borderRadius: BorderRadius.circular(22),
      onTap: () => setState(() {
        _selected = id;
        _era = t?.era ?? _era;
      }),
      child: Container(
        height: HudStyle.touch,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: HudStyle.gold.withValues(alpha: 0.7)),
        ),
        child: Row(children: [
          const Icon(Icons.star, size: 18, color: HudStyle.gold),
          const SizedBox(width: 8),
          Flexible(
            child: Text(context.t('techTree:recommended', args: {'name': t?.nameIn(context) ?? id}),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 14)),
          ),
        ]),
      ),
    );
  }

  Widget _filterButton(bool sheet, GameState state, String me) {
    final active = _filter != TechFilter.all;
    return PopupMenuButton<TechFilter>(
      key: const ValueKey('techFilter'),
      tooltip: context.t('techTree:filterTooltip', args: {'name': TechTree3D.filterName(context, _filter)}),
      initialValue: _filter,
      onSelected: (f) => setState(() => _filter = f),
      itemBuilder: (_) => [
        for (final f in TechFilter.values)
          PopupMenuItem(value: f, key: ValueKey('filter-${f.name}'), child: Text(TechTree3D.filterName(context, f))),
      ],
      child: sheet
          ? Container(
              height: HudStyle.touch,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: HudStyle.panel,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: active ? HudStyle.gold : HudStyle.rim),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.filter_list, size: 20),
                const SizedBox(width: 8),
                Text(TechTree3D.filterName(context, _filter), style: const TextStyle(fontSize: 14)),
                const Icon(Icons.arrow_drop_down, size: 20),
              ]),
            )
          : Container(
              width: HudStyle.touch,
              height: HudStyle.touch,
              decoration: BoxDecoration(
                color: HudStyle.panel,
                shape: BoxShape.circle,
                border: Border.all(color: active ? HudStyle.gold : HudStyle.rim),
              ),
              child: Icon(Icons.filter_list, size: 22, color: active ? HudStyle.gold : HudStyle.text),
            ),
    );
  }

  /// A planned era (before the first): locked, no tree yet.
  Widget _plannedTab(String roman, String name) => Tooltip(
        message: context.t('techTree:plannedTip', args: {'name': name}),
        child: Semantics(
          label: context.t('techTree:plannedSemantic', args: {'name': name}),
          child: Container(
            key: ValueKey('plannedEra-$roman'),
            constraints: const BoxConstraints(minWidth: 56, minHeight: HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x33A7AFB9)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(roman, style: const TextStyle(color: Color(0x88A7AFB9), fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(width: 4),
              const Icon(Icons.lock, size: 14, color: Color(0x88A7AFB9)),
            ]),
          ),
        ),
      );

  Widget _eraTab(int era,
      {required bool selected, required bool open, required int done, required int total, required bool named}) {
    final roman = EraRules.romanOf(era);
    return Semantics(
      key: selected ? _tabKey : null,
      button: true,
      selected: selected,
      label: context.t('techTree:eraSemantic', args: {'name': '${TechTree3D.eraNames[era]}', 'done': done, 'total': total}) +
          (open ? '' : context.t('techTree:eraLocked')),
      child: InkWell(
        key: ValueKey('eraTab-$roman'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => setState(() {
          _era = era;
          _selected = null;
          _focusPending = false;
          _view.value = Matrix4.identity();
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minWidth: 56, minHeight: HudStyle.touch),
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          decoration: BoxDecoration(
            color: selected ? const Color(0x33E3C27E) : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim, width: selected ? 1.5 : 1),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!open) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.lock, size: 13, color: HudStyle.muted)),
              Text(roman,
                  style: TextStyle(
                      color: selected ? HudStyle.gold : HudStyle.text, fontSize: 15, fontWeight: FontWeight.w800)),
              if (selected && named) ...[
                const SizedBox(width: 6),
                Text(TechTree3D.eraNames[era]!, style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ]),
            const SizedBox(height: 3),
            // How much of the era is researched.
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                width: 36,
                height: 3,
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : done / total,
                  backgroundColor: const Color(0x33FFFFFF),
                  color: selected ? HudStyle.gold : HudStyle.muted,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The gate to the next era: how much of this one is researched against
  /// the 60% that open it, and the key technology.
  Widget _gate(GameState state, String me, int era, _Mode mode) {
    final gate = EraView.gateOf(state, me, era);
    final roman = EraRules.romanOf(era);
    final name = TechTree3D.eraNames[era];
    final head = Text('$roman $name',
        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700));
    if (gate == null) {
      return Padding(
        key: const ValueKey('eraGate'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(children: [
          Flexible(child: head),
          Flexible(
              flex: 2,
              child: Text(context.t('techTree:noGate'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: HudStyle.muted, fontSize: 13))),
        ]),
      );
    }
    final meter = SizedBox(
      key: const ValueKey('eraGateMeter'),
      height: 14,
      child: LayoutBuilder(builder: (context, box) {
        final goal = gate.goalPercent / 100;
        return Stack(alignment: Alignment.centerLeft, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              width: double.infinity,
              child: LinearProgressIndicator(
                value: gate.percent / 100,
                backgroundColor: const Color(0x33FFFFFF),
                color: gate.percent >= gate.goalPercent ? HudStyle.good : HudStyle.gold,
              ),
            ),
          ),
          // The 60% mark.
          Positioned(left: box.maxWidth * goal - 1, top: 0, bottom: 0, child: Container(width: 2, color: HudStyle.text)),
        ]);
      }),
    );
    final keyName = gate.key?.name ?? '-';
    final (keyText, keyColor) = switch (gate.keyStatus) {
      TechStatus.researched => (context.t('techTree:keyDone', args: {'key': keyName}), HudStyle.good),
      TechStatus.researching => (context.t('techTree:keyResearching', args: {'key': keyName}), const Color(0xFF64B5F6)),
      TechStatus.available => (context.t('techTree:keyOpen', args: {'key': keyName}), HudStyle.gold),
      _ => (context.t('techTree:keyLocked', args: {'key': keyName}), HudStyle.muted),
    };
    final counts = Text(
      gate.open
          ? context.t('techTree:gateOpen')
          : context.t('techTree:gatePercent', args: {'percent': gate.percent, 'goal': gate.goalPercent}),
      style: TextStyle(color: gate.open ? HudStyle.good : HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600),
    );
    final gateText = Text(context.t('techTree:gateTo', args: {'era': EraRules.romanOf(gate.next)}),
        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.muted, fontSize: 13));
    final key = Text(keyText, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: keyColor, fontSize: 13, fontWeight: FontWeight.w600));
    return Padding(
      key: const ValueKey('eraGate'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: mode == _Mode.sheet
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [Flexible(child: head), const SizedBox(width: 10), Flexible(child: gateText), const SizedBox(width: 8), counts]),
              const SizedBox(height: 4),
              meter,
              const SizedBox(height: 2),
              key,
            ])
          : Row(children: [
              Flexible(child: head),
              const SizedBox(width: 10),
              Flexible(child: gateText),
              const SizedBox(width: 8),
              counts,
              const SizedBox(width: 12),
              Expanded(child: meter),
              const SizedBox(width: 12),
              Flexible(child: key),
            ]),
    );
  }

  // Graph --------------------------------------------------------------------

  Widget _graph(List<Technology> techs, TechLayout layout, GameState state, String me, PlayerResearch research,
      bool compact, String? star, Set<String> visible) {
    final noLibrary = !ResearchRules.hasLibrary(state, me);
    return LayoutBuilder(builder: (context, box) {
      final focus = _selected == null ? null : layout.rects[_selected!];
      if (_focusPending) {
        _focusPending = false;
        if (focus != null) {
          // Bring the selected card into view (the tree can be taller than the window).
          final dx = focus.right + 12 > box.maxWidth ? -(focus.right + 12 - box.maxWidth) : 0.0;
          final dy = focus.bottom + 12 > box.maxHeight ? -(focus.bottom + 12 - box.maxHeight) : 0.0;
          if (dx != 0 || dy != 0) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _view.value = Matrix4.translationValues(dx, dy, 0);
            });
          }
        }
      }
      return _graphView(techs, layout, state, me, research, compact, star, visible, noLibrary);
    });
  }

  Widget _graphView(List<Technology> techs, TechLayout layout, GameState state, String me, PlayerResearch research,
      bool compact, String? star, Set<String> visible, bool noLibrary) {
    return InteractiveViewer(
      key: ValueKey('graph$compact'),
      transformationController: _view,
      constrained: false,
      minScale: 0.6,
      maxScale: 2.0,
      boundaryMargin: const EdgeInsets.all(120),
      child: SizedBox(
        width: layout.size.width,
        height: layout.size.height,
        child: Stack(
          children: [
            for (final row in layout.rows)
              Positioned(
                left: 0,
                right: 0,
                top: row.top - TechLayout.branchGap / 2,
                height: row.height + TechLayout.branchGap,
                child: ColoredBox(color: row.index.isEven ? const Color(0x08FFFFFF) : Colors.transparent),
              ),
            // The lines belong to the selected technology only: what it
            // needs and what it opens.
            CustomPaint(
              size: layout.size,
              painter: _Lines(techs: techs, rects: layout.rects, completed: research.completed, focus: _selected),
            ),
            for (final row in layout.rows)
              Positioned(
                left: 12,
                top: row.top,
                width: layout.label - (compact ? 12 : 16),
                height: row.height,
                child: compact
                    ? Tooltip(
                        message: TechTree3D.branchName(context, row.branch),
                        child: _BranchLabel(
                            name: TechTree3D.branchNames[row.branch]!,
                            label: TechTree3D.branchName(context, row.branch),
                            icon: TechTree3D.iconOf(row.branch)),
                      )
                    : Row(
                        children: [
                          Icon(TechTree3D.iconOf(row.branch), size: 16, color: HudStyle.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              TechTree3D.branchName(context, row.branch),
                              style: const TextStyle(color: HudStyle.muted, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
              ),
            for (final t in techs)
              Positioned.fromRect(
                rect: layout.rects[t.id]!,
                child: _node(t, state, me, research, star == t.id, visible, noLibrary: noLibrary),
              ),
          ],
        ),
      ),
    );
  }

  /// What a locked tech still waits for: "Tools", "Tools +1" (shown after a lock).
  static String _needs(BuildContext context, Technology t, PlayerResearch research, {required bool eraClosed}) {
    final missing = [
      for (final r in t.requires)
        if (!research.completed.contains(r)) techNameIn(context, r),
    ];
    if (missing.isEmpty) {
      return eraClosed
          ? context.t('techTree:needsGate', args: {'era': EraRules.romanOf(t.era)})
          : context.t('techTree:locked');
    }
    return '${missing.first}${missing.length > 1 ? context.t('techTree:needsMore', args: {'count': missing.length - 1}) : ''}';
  }

  Widget _node(Technology t, GameState state, String me, PlayerResearch research, bool star, Set<String> visible,
      {bool noLibrary = false}) {
    var status = TechTree3D.statusOf(state, me, t);
    // Without a library nothing can be started: what would be open is
    // shown like the locked ones, with the reason.
    final waits = noLibrary && status == TechStatus.available;
    if (waits) status = TechStatus.locked;
    final color = TechTree3D.colorOf(status);
    final active = research.active.values.where((a) => a.techId == t.id).firstOrNull;
    final selected = _selected == t.id;
    final time = EraView.timeOf(state, me, t, visible: visible);
    final eraClosed = !ResearchRules.eraUnlocked(state, me, t.era);
    final lit = TechTree3D.lit(_filter, state, me, t);
    final locked = status == TechStatus.locked;
    final String sub = switch (status) {
      TechStatus.researched => context.t('techTree:nodeResearched'),
      TechStatus.researching => context.t('techTree:nodeLeft', args: {'left': '${active?.turnsLeft}', 'base': time.base}),
      TechStatus.available => time.shortened
          ? context.t('techTree:nodeShortened', args: {'base': time.base, 'now': time.now})
          : context.t('techTree:nodeRounds', args: {'now': time.now}),
      TechStatus.locked => waits ? context.t('techTree:nodeNeedsLibrary') : _needs(context, t, research, eraClosed: eraClosed),
      TechStatus.soon => context.t('techTree:nodeNotBuilt'),
    };
    final progress = active == null || time.base <= 0 ? null : (1 - active.turnsLeft / time.base).clamp(0.0, 1.0);
    final dim = locked || status == TechStatus.soon;
    final shortened = time.shortened && (status == TechStatus.available || (locked && !waits));
    final subColor = shortened && status == TechStatus.available ? HudStyle.good : color;
    return Semantics(
      button: true,
      selected: selected,
      label: '${t.nameIn(context)}, ${sub.replaceAll('→', 'to')}${star ? context.t('techTree:recommendedSuffix') : ''}',
      child: GestureDetector(
        key: ValueKey('tech-${t.id}'),
        onTap: () => setState(() {
          _selected = selected ? null : t.id;
          if (_selected != null) _folded = false;
        }),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Opacity(
            opacity: lit ? 1 : 0.28,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                color: status == TechStatus.researched ? const Color(0xFF2A2618) : const Color(0xFF18212D),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: selected ? Colors.white : color, width: selected ? 2.5 : 1.5),
                boxShadow: [
                  if (status == TechStatus.available || status == TechStatus.researching || selected)
                    BoxShadow(color: color.withValues(alpha: 0.30), blurRadius: 10),
                ],
              ),
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color.withValues(alpha: dim ? 0.12 : 0.22),
                            border: Border.all(color: color.withValues(alpha: 0.7)),
                          ),
                          child: Icon(
                            status == TechStatus.researched ? Icons.check : TechTree3D.iconOf(t.branch),
                            size: 16,
                            color: dim ? HudStyle.muted : color,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                t.nameIn(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: dim ? HudStyle.muted : HudStyle.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Row(children: [
                                if (locked && !waits)
                                  const Padding(
                                      padding: EdgeInsets.only(right: 3),
                                      child: Icon(Icons.lock_outline, size: 12, color: HudStyle.muted)),
                                if (shortened && status == TechStatus.available)
                                  const Padding(
                                      padding: EdgeInsets.only(right: 2),
                                      child: Icon(Icons.south_east, size: 12, color: HudStyle.good)),
                                Flexible(
                                  child: Text(sub,
                                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: subColor, fontSize: 11)),
                                ),
                              ]),
                            ],
                          ),
                        ),
                        if (star)
                          const Padding(
                              padding: EdgeInsets.only(left: 2),
                              child: Icon(Icons.star, key: ValueKey('recommendedStar'), size: 20, color: HudStyle.gold)),
                        if (_nextId == t.id)
                          Container(
                            key: const ValueKey('nextTag'),
                            margin: const EdgeInsets.only(left: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0x33E3C27E),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: HudStyle.gold),
                            ),
                            child: Text(context.t('techTree:next'),
                                style: TextStyle(color: HudStyle.gold, fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                  ),
                  if (progress != null)
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3,
                          backgroundColor: const Color(0x22FFFFFF),
                          color: color,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Details ------------------------------------------------------------------

  /// Shown in the side column while nothing is selected.
  Widget _emptyDetails(GameState state, String me, PlayerResearch research, String? star) {
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final unis = state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).length;
    final libraries = state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.library).length;
    return SingleChildScrollView(
      key: const ValueKey('techEmpty'),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(context.t('techTree:details'), style: const TextStyle(color: HudStyle.gold, fontSize: 16, fontWeight: FontWeight.w700))),
          IconButton(
            key: const ValueKey('techFold'),
            tooltip: context.t('techTree:foldDetails'),
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => _folded = true),
          ),
        ]),
        Text(context.t('techTree:tapTech'),
            style: TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.3)),
        const SizedBox(height: 10),
        if (hasLibrary)
          Text(context.t('techTree:libraries', args: {'libraries': libraries, 'unis': unis, 'busy': research.busyCount}),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        if (star != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.star, size: 16, color: HudStyle.gold),
            const SizedBox(width: 6),
            Expanded(
                child: Text(context.t('techTree:recommended', args: {'name': '${TechTree.standard.byId(star)?.nameIn(context)}'}),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13))),
          ]),
        ],
      ]),
    );
  }

  Widget _cost(Technology t, ResourcesCollection resources) => Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // The same drawn icons as the resources in the top bar.
          for (final e in t.cost.entries)
            Row(mainAxisSize: MainAxisSize.min, children: [
              ResourceIcon(e.key, size: 16),
              const SizedBox(width: 4),
              Text(
                shortCost(e.value),
                style: TextStyle(
                  color: resources.getAmount(e.key) >= e.value ? HudStyle.text : HudStyle.bad,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ]),
        ],
      );

  Widget _details(Technology t, GameState state, String me, PlayerResearch research, Set<String> visible, String? star,
      {required bool side}) {
    final tree = TechTree.standard;
    final status = TechTree3D.statusOf(state, me, t);
    final time = EraView.timeOf(state, me, t, visible: visible);
    final resources = state.getPlayerResources(me);
    final canPay = resources.hasEnoughMultiple(t.cost);
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final idle = state.buildings
        .where((b) => b.ownerID == me && b.type == BuildingType.university && !research.busy(b.id))
        .toList();

    String? blocker;
    if (status == TechStatus.researched) {
      blocker = context.t('techTree:blockerResearched');
    } else if (status == TechStatus.researching) {
      blocker = context.t('techTree:blockerResearching');
    } else if (status == TechStatus.soon) {
      blocker = context.t('techTree:blockerSoon');
    } else if (status == TechStatus.locked) {
      blocker = ResearchRules.eraUnlocked(state, me, t.era)
          ? context.t('techTree:blockerRequirements')
          : context.t('techTree:blockerEra', args: {
              'era': EraRules.romanOf(t.era),
              'key': tree.byId(TechTree.eraKeys[t.era - 1] ?? '')?.nameIn(context) ?? '-',
            });
    } else if (!hasLibrary) {
      blocker = context.t('techTree:blockerLibrary');
    } else if (idle.isEmpty) {
      blocker = state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university)
          ? context.t('techTree:blockerUniversitiesBusy')
          : context.t('techTree:blockerUniversity');
    } else if (!canPay) {
      blocker = context.t('techTree:blockerResources');
    }

    final color = TechTree3D.colorOf(status);
    final label = EraView.catchUpLabel(time.catchUp);
    final knownBy = time.catchUp == CatchUp.none ? const <String>[] : EraView.knownBy(state, me, t.id, visible: visible);
    final missing = [if (!_wholeEra(t)) for (final r in t.requires) tree.byId(r)].whereType<Technology>().toList();

    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(TechTree3D.iconOf(t.branch), color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(t.nameIn(context),
              key: const ValueKey('techName'),
              style: const TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        if (star == t.id) const Icon(Icons.star, size: 20, color: HudStyle.gold),
        IconButton(
          key: const ValueKey('techClose'),
          icon: Icon(side ? Icons.chevron_right : Icons.close, size: 22),
          tooltip: side ? context.t('techTree:foldDetails') : context.t('techTree:closeDetails'),
          onPressed: () => setState(() {
            if (side) {
              _folded = true;
            } else {
              _selected = null;
            }
          }),
        ),
      ]),
      Text('${EraRules.romanOf(t.era)} · ${TechTree3D.branchName(context, t.branch)}',
          style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      const SizedBox(height: 8),
      if (t.chapterCostShare > 0) ...[
        Text(state.researchVictory ? context.t('techTree:agiVictory') : context.t('techTree:agiDisabled'),
            style: const TextStyle(color: HudStyle.gold)),
        Text(context.t('techTree:chapterCost', args: {'count': t.chapterCostShare}), style: const TextStyle(color: HudStyle.text)),
        if (_wholeEra(t)) Text(context.t('techTree:wholeEra'), style: const TextStyle(color: HudStyle.text)),
      ],
      Text(t.id == ResearchRules.victoryTech && !state.researchVictory
          ? context.t('techTree:victoryOff') : t.descriptionIn(context), style: const TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.3)),
      const SizedBox(height: 10),
      _cost(t, resources),
      const SizedBox(height: 8),
      Row(children: [
        const Icon(Icons.hourglass_bottom, size: 18, color: HudStyle.text),
        const SizedBox(width: 6),
        Text(context.t('techTree:roundsCount', count: time.now, args: {'count': time.now}),
            key: const ValueKey('techRounds'),
            style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600, fontSize: 15)),
      ]),
      if (label != null && status != TechStatus.researched) ...[
        const SizedBox(height: 8),
        Container(
          key: const ValueKey('catchUpChip'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0x1A8FD48A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: HudStyle.good.withValues(alpha: 0.7)),
          ),
          child: Row(children: [
            const Icon(Icons.south_east, size: 16, color: HudStyle.good),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  context.t('techTree:catchUp', args: {'label': label, 'base': time.base, 'now': time.now}) +
                      (knownBy.isEmpty ? '' : context.t('techTree:knownBy', args: {'names': knownBy.join(', ')})),
                  style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ],
      if (missing.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(context.t('techTree:needs'),
            style: TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 4),
        for (final r in missing)
          Container(
            key: ValueKey('need-${r.id}'),
            constraints: const BoxConstraints(minHeight: 36),
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0x0DFFFFFF),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: HudStyle.rim),
            ),
            child: Row(children: [
              Icon(research.completed.contains(r.id) ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18, color: research.completed.contains(r.id) ? HudStyle.gold : HudStyle.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(r.name, style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600))),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(border: Border.all(color: HudStyle.muted), borderRadius: BorderRadius.circular(6)),
                child: Text(EraRules.romanOf(r.era), style: const TextStyle(color: HudStyle.muted, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
      ],
    ]);

    // The button stays in view: the text above scrolls, this does not.
    Widget footer() {
      // The first free university with the shortest time is the one the main
      // button uses; the others are named, not given by coordinates.
      final unis = [for (final b in state.buildings) if (b.ownerID == me && b.type == BuildingType.university) b];
      final ranked = [...idle]..sort((a, b) => ResearchRules.turnsFor(state, me, t, university: a)
          .compareTo(ResearchRules.turnsFor(state, me, t, university: b)));
      String where(Building u) => context.t('techTree:universityNear', args: {
            'n': unis.indexOf(u) + 1,
            'city': nearestCityName(state, me, u.position).replaceFirst('Near ', ''),
          });
      Widget start(Building? u, {required bool main}) {
        final rounds = u == null ? time.now : ResearchRules.turnsFor(state, me, t, university: u);
        final press = blocker == null && u != null ? () => ref.read(gameControllerProvider).startResearchAt(u.id, t.id) : null;
        final label = main
            ? context.t('techTree:researchStart', args: {'rounds': rounds})
            : context.t('techTree:atUniversity', args: {'where': where(u!), 'rounds': rounds});
        return SizedBox(
          width: double.infinity,
          child: main
              ? FilledButton.icon(
                  key: const ValueKey('techStart'),
                  style: FilledButton.styleFrom(
                    backgroundColor: HudStyle.gold,
                    foregroundColor: const Color(0xFF241A08),
                    minimumSize: const Size.fromHeight(HudStyle.touch),
                    visualDensity: VisualDensity.standard,
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: press,
                )
              : OutlinedButton(
                  key: ValueKey('techStart-${u!.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HudStyle.text,
                    side: const BorderSide(color: HudStyle.rim),
                    minimumSize: const Size.fromHeight(HudStyle.touch),
                    visualDensity: VisualDensity.standard,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: press,
                  child: Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
                ),
        );
      }

      if (status == TechStatus.researched || status == TechStatus.researching) return const SizedBox.shrink();
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (blocker != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(blocker,
                key: const ValueKey('techBlocker'),
                style: const TextStyle(color: HudStyle.bad, fontSize: 12.5, fontStyle: FontStyle.italic)),
          ),
        if (blocker == null)
          for (final (i, u) in ranked.indexed) Padding(padding: const EdgeInsets.only(bottom: 6), child: start(u, main: i == 0))
        else if (status == TechStatus.available)
          start(null, main: true),
      ]);
    }

    final pinned = footer();
    return Column(key: ValueKey(side ? 'techDetailsSide' : 'techDetailsSheet'), mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(14, 8, 8, 8), child: body)),
      if (pinned is! SizedBox)
        Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 10), child: pinned),
    ]);
  }
}

/// A branch row of the tree.
class TechRow {
  final TechBranch branch;
  final int index;
  final double top;
  final double height;
  const TechRow(this.branch, this.index, this.top, this.height);
}

/// Where the technologies of one era sit: the tier (longest chain of
/// requirements within the era) gives the column, the branch the row.
class TechLayout {
  static const double nodeW = 200;
  static const double nodeH = 56;
  static const double gapX = 56;
  static const double gapY = 10;
  static const double labelW = 130;
  static const double branchGap = 24;

  /// On a phone the branch column shows only its icon and the nodes are a
  /// little narrower, so more of the tree fits the screen.
  static const double compactLabelW = 44;
  static const double compactNodeW = 172;
  static const double compactGapX = 40;

  final Map<String, Rect> rects;
  final List<TechRow> rows;
  final Size size;

  /// Width of the branch column on the left.
  final double label;

  const TechLayout({required this.rects, required this.rows, required this.size, this.label = labelW});

  /// [heightScale] makes the cards taller when the text is larger, so a card
  /// keeps all its lines.
  factory TechLayout.of(List<Technology> techs, {bool compact = false, double heightScale = 1}) {
    final nodeH = TechLayout.nodeH * heightScale;
    final labelW = compact ? compactLabelW : TechLayout.labelW;
    final nodeW = compact ? compactNodeW : TechLayout.nodeW;
    final gapX = compact ? compactGapX : TechLayout.gapX;
    final byId = {for (final t in techs) t.id: t};
    final tier = <String, int>{};
    int tierOf(Technology t) => tier.putIfAbsent(t.id, () {
          var m = -1;
          for (final r in t.requires) {
            final dep = byId[r];
            if (dep == null) continue;
            final d = tierOf(dep);
            if (d > m) m = d;
          }
          return m + 1;
        });
    for (final t in techs) {
      tierOf(t);
    }
    final branches = [
      for (final b in TechBranch.values)
        if (techs.any((t) => t.branch == b)) b
    ];
    final rects = <String, Rect>{};
    final rows = <TechRow>[];
    var y = 16.0;
    for (final branch in branches) {
      final placed = <int, int>{};
      var maxStack = 1;
      for (final t in techs.where((t) => t.branch == branch)) {
        final k = placed[tier[t.id]!] ?? 0;
        placed[tier[t.id]!] = k + 1;
        if (k + 1 > maxStack) maxStack = k + 1;
        rects[t.id] = Rect.fromLTWH(labelW + tier[t.id]! * (nodeW + gapX), y + k * (nodeH + gapY), nodeW, nodeH);
      }
      final height = maxStack * nodeH + (maxStack - 1) * gapY;
      rows.add(TechRow(branch, rows.length, y, height));
      y += height + branchGap;
    }
    final maxTier = tier.values.fold(0, (a, b) => a > b ? a : b);
    return TechLayout(rects: rects, rows: rows, size: Size(labelW + (maxTier + 1) * (nodeW + gapX), y), label: labelW);
  }
}

class _Lines extends CustomPainter {
  final List<Technology> techs;
  final Map<String, Rect> rects;
  final Set<String> completed;

  /// The selected technology: only the lines to what it needs and what it
  /// opens are drawn (null: none).
  final String? focus;

  _Lines({required this.techs, required this.rects, required this.completed, this.focus});

  @override
  void paint(Canvas canvas, Size size) {
    final done = Paint()
      ..color = HudStyle.gold.withValues(alpha: 0.85)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final open = Paint()
      ..color = const Color(0x55A7AFB9)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final t in techs) {
      if (_wholeEra(t)) continue;
      final to = rects[t.id]!;
      for (final r in t.requires) {
        if (focus == null || (t.id != focus && r != focus)) continue;
        final from = rects[r];
        if (from == null) continue; // in another era
        final a = Offset(from.right, from.center.dy);
        final b = Offset(to.left, to.center.dy);
        final mid = (a.dx + b.dx) / 2;
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy),
          completed.contains(r) ? done : open,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Lines old) => old.completed != completed || old.techs != techs || old.focus != focus;
}

/// A branch's name on a phone: the icon with the name written upwards below
/// it, in the narrow column at the left (it costs no room). Where the band is
/// too short for the whole name, only the icon shows; the name is never cut.
class _BranchLabel extends StatelessWidget {
  /// The English name (it is the key of the label; the key does not change with the language).
  final String name;

  /// The name shown, in the current language.
  final String label;
  final IconData icon;

  const _BranchLabel({required this.name, required this.label, required this.icon});

  static const _style = TextStyle(
      color: Color(0xCCE3C27E), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1);

  @override
  Widget build(BuildContext context) {
    final iconOnly = Icon(icon, size: 20, color: HudStyle.muted);
    return LayoutBuilder(builder: (context, box) {
      final text = TextPainter(
        text: TextSpan(text: label.toUpperCase(), style: _style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final fits = text.width + 20 + 6 <= box.maxHeight && text.height <= box.maxWidth;
      text.dispose();
      if (!fits) return Center(child: iconOnly);
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: 16, color: HudStyle.muted),
        const SizedBox(height: 6),
        RotatedBox(
          quarterTurns: 3,
          child: Text(label.toUpperCase(), key: ValueKey('branch-$name'), maxLines: 1, softWrap: false, style: _style),
        ),
      ]);
    });
  }
}
