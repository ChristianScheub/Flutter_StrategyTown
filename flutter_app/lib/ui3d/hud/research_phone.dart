// ignore: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_texts.dart';
import '../../services/autopilot/research_planner.dart';
import '../../services/autopilot/research_provider.dart';
import '../../services/autopilot/research_settings.dart';
import '../../services/research_news.dart';
import '../../utils/amounts.dart';
import 'cyber_panel.dart' show CyberView;
import 'era_view.dart';
import 'hud_nav.dart';
import 'hud_style.dart';
import 'model_icon.dart' show ResourceIcon;
import 'research_texts.dart';
import 'research_tree_model.dart';
import 'round_report.dart' show nearestCityName;
import 'tech_tree_3d.dart' show TechStatus, TechTree3D;

const Color _panel = Color(0xFF0D131B);
const Color _card = Color(0xFF18212D);
const Color _sheet = Color(0xFF111925);
const Color _line = Color(0xFF2C3745);
const Color _blue = Color(0xFF64B5F6);
const Color _onGold = Color(0xFF241A08);
const Color _amber = Color(0xFFE3A84E);

/// What the research screen on a phone keeps while it is open (it survives a
/// look at the Mastery tab and turning the phone).
class ResearchPhoneMemory {
  int? era;

  /// The branch the list is filtered to (null: all of them).
  TechBranch? branch;

  /// The opened branches of every era that was shown: the default the first time, then what the player leaves.
  final Map<int, Set<TechBranch>> openBranches = {};

  /// The next step whose branch was last opened for it.
  String? openedFor;
  bool researchedOpen = false;

  /// The technology a "Go to" came from, with its era and filter.
  (String, int, TechBranch?)? backTo;

  /// The technology a jump points at.
  String? marked;

  _Sheet? _sheet;

  /// What was typed into the search.
  final query = TextEditingController();
}

/// What lies over the list.
sealed class _Sheet {
  const _Sheet();
}

class _Details extends _Sheet {
  /// The technologies looked at, the newest last.
  final List<String> trail;

  /// The university chosen for it (null: the fastest free one).
  final String? university;
  const _Details(this.trail, {this.university});
  String get id => trail.last;
}

class _Where extends _Sheet {
  final _Details from;
  const _Where(this.from);
}

class _Universities extends _Sheet {
  const _Universities();
}

class _EraChoice extends _Sheet {
  const _EraChoice();
}

class _Search extends _Sheet {
  const _Search();
}

class _Goal extends _Sheet {
  const _Goal();
}

/// The Research tab on a phone: the technologies of one era as a tree that only
/// scrolls down, with the universities, the goal and the search above it and
/// the eras at the thumb. Held sideways ([split]) the tree stands on the left and
/// everything else on the right.
class ResearchPhoneView extends ConsumerStatefulWidget {
  final ResearchPhoneMemory memory;

  /// Research | Mastery, and the close button.
  final Widget tabs, close;

  /// A technology to show when it opens (null: none).
  final String? focus;
  final bool split;

  const ResearchPhoneView({super.key, required this.memory, required this.tabs, required this.close, this.focus, required this.split});

  @override
  ConsumerState<ResearchPhoneView> createState() => _ResearchPhoneViewState();
}

class _ResearchPhoneViewState extends ConsumerState<ResearchPhoneView> {
  ResearchPhoneMemory get m => widget.memory;

  final Map<String, GlobalKey> _cards = {};
  final _scroll = ScrollController();
  TextEditingController get _query => m.query;

  /// "Artillery started · 6 rounds".
  String? _toast;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    final focus = widget.focus == null ? null : TechTree.standard.byId(widget.focus!);
    if (focus != null && m.era == null) {
      m.era = focus.era;
      m.marked = focus.id;
      m._sheet = _Details([focus.id]);
      _reveal(focus.id);
    } else if (m.era == null) {
      _showRecommended();
    }
  }

  /// Scrolls to the next or recommended technology where the list would open without it in sight.
  void _showRecommended() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    final at = (_cards[_next]?.currentContext ?? _cards[_star]?.currentContext);
    final box = at?.findRenderObject();
    final viewport = box == null ? null : RenderAbstractViewport.maybeOf(box);
    if (at == null || viewport == null) return;
    // The offset at which the card's lower edge meets the lower edge of the list.
    if (viewport.getOffsetToReveal(box!, 1).offset > _scroll.offset) {
      Scrollable.ensureVisible(at, alignment: 0.2, duration: Duration.zero);
    }
  });

  @override
  void dispose() {
    _toastTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  // What the build works with ------------------------------------------------

  late GameState _state;
  late String _me;
  late PlayerResearch _research;
  late ResearchSettings _settings;
  late int _era;
  late Set<String> _visible;
  late Set<String> _fresh;
  String? _star;
  Technology? _goal;

  /// The step marked as the next one (of the goal, else of the running autopilot).
  String? _next;

  void _read() {
    _state = ref.watch(gameStateProvider);
    _me = _state.currentPlayerId;
    _research = _state.researchOf(_me);
    _settings = ref.watch(researchAutopilotProvider).settings;
    _era = m.era ??= EraRules.eraOf(_state, _me);
    _visible = EraRules.visibleRivals(_state, _me);
    _fresh = ref.watch(researchNewsProvider).of(_state, _me);
    _star = EraView.recommended(_state, _me);
    _goal = ResearchTree.goalOf(_state, _me, _settings);
    _next = _goal != null
        ? ResearchTree.nextStep(_state, _me, _goal!.id, _settings.preference)?.id
        : _settings.enabled
        ? ResearchPlanner.ranked(_state, _me, _settings).firstOrNull?.tech.id
        : null;
    // A new next step opens its branch; closed by the player afterwards, it stays closed.
    if (_next != m.openedFor) {
      m.openedFor = _next;
      final t = _next == null ? null : TechTree.standard.byId(_next!);
      if (t != null) m.openBranches[t.era]?.add(t.branch);
    }
  }

  void _open(_Sheet? sheet) => setState(() {
    if (sheet is _Search) _query.clear();
    m._sheet = sheet;
  });

  void _details(String id) => _open(_Details([id]));

  /// Brings the card of [id] into view after the next frame.
  void _reveal(String id) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final at = _cards[id]?.currentContext;
    if (at != null && mounted) Scrollable.ensureVisible(at, alignment: 0.2, duration: Duration.zero);
  });

  void _showEra(int era) => setState(() {
    m.era = era;
    m._sheet = null;
    m.backTo = null;
    m.marked = null;
    m.researchedOpen = false;
    // The cards of the era left behind are gone.
    _cards.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _showRecommended();
  });

  /// Shows [t] in its era with its branch opened, and marks it.
  void _jump(Technology t) {
    m.era = t.era;
    m.marked = t.id;
    m.openBranches[t.era]?.add(t.branch);
    if (m.branch != null && m.branch != t.branch) m.branch = null;
    if (_research.completed.contains(t.id)) m.researchedOpen = true;
    _reveal(t.id);
  }

  void _goTo(Technology target, String from) => setState(() {
    final origin = TechTree.standard.byId(from)!;
    m.backTo = (from, origin.era, m.branch);
    m._sheet = null;
    _jump(target);
  });

  void _goBack() => setState(() {
    final (id, era, branch) = m.backTo!;
    m.backTo = null;
    m.branch = branch;
    m.era = era;
    m.marked = id;
    m.openBranches[era]?.add(TechTree.standard.byId(id)!.branch);
    _reveal(id);
  });

  // Commands -----------------------------------------------------------------

  /// The free universities, the fastest for [t] first.
  List<Building> _free(Technology t) => ResearchPlanner.freeUniversities(_state, _me)
    ..sort((a, b) {
      final c = ResearchRules.turnsFor(_state, _me, t, university: a).compareTo(ResearchRules.turnsFor(_state, _me, t, university: b));
      return c != 0 ? c : a.id.compareTo(b.id);
    });

  void _start(Technology t, Building university) {
    final rounds = ResearchRules.turnsFor(_state, _me, t, university: university);
    if (!ref.read(gameControllerProvider).startResearchAt(university.id, t.id)) return;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _toast = null);
    });
    setState(() {
      m._sheet = null;
      m.marked = null;
      _toast = context.t('researchPhone:started', count: rounds, args: {'name': t.nameIn(context), 'count': rounds});
    });
  }

  /// Sets the goal of the research autopilot. It does not switch the autopilot on.
  void _setGoal(Technology t) {
    final auto = ref.read(researchAutopilotProvider);
    final s = auto.settings;
    final size = ResearchTree.wayTo(_state, _me, t.id, s.preference).length;
    auto.update(s.copyWith(goal: ResearchGoal.tech, techId: t.id, goalSteps: size));
    setState(() {
      m._sheet = null;
      _jump(TechTree.standard.byId(ResearchTree.nextStep(_state, _me, t.id, s.preference)?.id ?? t.id)!);
    });
  }

  void _removeGoal() {
    final auto = ref.read(researchAutopilotProvider);
    auto.update(auto.settings.copyWith(goal: ResearchGoal.recommended));
    _open(null);
  }

  // Build --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    _read();
    // A goal that was reached or removed meanwhile has no window.
    if (m._sheet is _Goal && _goal == null) m._sheet = null;
    final sheet = m._sheet;
    return PopScope(
      canPop: sheet == null,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        _open(switch (sheet) {
          _Where(:final from) => from,
          _Details(:final trail) when trail.length > 1 => _Details(trail.sublist(0, trail.length - 1)),
          _ => null,
        });
      },
      child: Material(
        color: widget.split ? Colors.transparent : _panel,
        child: LayoutBuilder(
          builder: (context, box) {
            return Stack(
              children: [
                Positioned.fill(child: widget.split ? _splitLayout(box) : _column()),
                if (sheet != null) ..._sheetLayers(sheet, box),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _column() => Column(
    children: [
      _topRow(),
      Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _uniRow()),
      Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _goalRow()),
      ?_banners(),
      Expanded(child: _list()),
      _eraBar(),
    ],
  );

  Widget _splitLayout(BoxConstraints box) {
    final side = (box.maxWidth * 0.41).clamp(270.0, 340.0);
    Widget panel(Widget child) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: HudStyle.box(color: _panel, radius: 16),
      child: child,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: panel(Material(type: MaterialType.transparency, child: _list())),
        ),
        const SizedBox(width: 8),
        SizedBox(
          key: const ValueKey('techSide'),
          width: side,
          child: panel(
            Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  // What does not fit a low window scrolls; the eras stay at the bottom.
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _topRow(),
                          Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _uniRow()),
                          Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _goalRow()),
                          ?_banners(),
                        ],
                      ),
                    ),
                  ),
                  _eraBar(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _topRow() => Padding(
    padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
    child: Row(
      children: [
        // A very large text does not cut the two names of the tabs.
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: widget.tabs),
          ),
        ),
        const SizedBox(width: 8),
        widget.close,
      ],
    ),
  );

  Widget? _banners() {
    final slowed = CyberView.slowedLine(_state, _me, context: context);
    if (slowed == null) return null;
    return Container(
      key: const ValueKey('hackBanner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: const Color(0x24FF8A7A),
      child: Row(
        children: [
          const Icon(Icons.security, size: 16, color: HudStyle.bad),
          const SizedBox(width: 8),
          Flexible(
            child: Text(slowed, style: const TextStyle(color: HudStyle.text, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  // Universities and filter ----------------------------------------------------

  /// "2 of 4 free · next in 1 R" and what colour it is in.
  (String, Color, IconData) _uniStatus() {
    final unis = ResearchTree.universities(_state, _me);
    if (unis.isEmpty) return (context.t('researchPhone:uniNone'), _amber, Icons.school_outlined);
    final free = ResearchPlanner.freeUniversities(_state, _me).length;
    final next = ResearchTree.nextFreeIn(_state, _me);
    final after = next == null ? '' : ' · ${context.t('researchPhone:nextIn', args: {'count': next})}';
    if (free == 0) {
      return (
        (unis.length == 1 ? context.t('researchPhone:uniBusyOne') : context.t('researchPhone:uniBusy', args: {'total': unis.length})) +
            after,
        _blue,
        Icons.schedule,
      );
    }
    return (
      (unis.length == 1
              ? context.t('researchPhone:uniFreeOne')
              : context.t('researchPhone:uniFree', args: {'free': free, 'total': unis.length})) +
          after,
      HudStyle.good,
      Icons.schedule,
    );
  }

  Widget _uniRow() {
    final library = ResearchRules.hasLibrary(_state, _me);
    final (text, color, icon) = library ? _uniStatus() : ('', _amber, Icons.lock_outline);
    final row = Material(
      key: library ? const ValueKey('uniRow') : const ValueKey('noLibraryBanner'),
      color: color.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(const _Universities()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: library
                      ? Text(
                          text,
                          style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700),
                        )
                      : Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: context.t(ResearchTree.lacksBoth(_state, _me) ? 'techTree:noLibraryUniversityBold' : 'techTree:noLibraryBold'),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              TextSpan(text: context.t('techTree:noLibraryRest')),
                            ],
                          ),
                          style: const TextStyle(color: Color(0xFFF2D9A8), fontSize: 13),
                        ),
                ),
                const Icon(Icons.chevron_right, size: 16, color: HudStyle.muted),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        Expanded(child: row),
        const SizedBox(width: 8),
        _branchFilter(),
      ],
    );
  }

  Widget _branchFilter() {
    final name = m.branch == null ? context.t('researchPhone:allBranches') : TechTree3D.branchName(context, m.branch!);
    return PopupMenuButton<int>(
      key: const ValueKey('techFilter'),
      tooltip: context.t('techTree:filterTooltip', args: {'name': name}),
      onSelected: (i) => setState(() {
        m.branch = i < 0 ? null : TechBranch.values[i];
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }),
      itemBuilder: (_) => [
        PopupMenuItem(value: -1, key: const ValueKey('filter-all'), child: Text(context.t('researchPhone:allBranches'))),
        for (final b in TechBranch.values)
          if (ResearchTree.techsOf(_era).any((t) => t.branch == b))
            PopupMenuItem(value: b.index, key: ValueKey('filter-${b.name}'), child: Text(TechTree3D.branchName(context, b))),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: HudStyle.touch, minWidth: HudStyle.touch, maxWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: m.branch == null ? _line : HudStyle.gold),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            const Icon(Icons.expand_more, size: 16, color: HudStyle.muted),
          ],
        ),
      ),
    );
  }

  // Goal, search, auto --------------------------------------------------------

  /// How many steps of the way to the goal are done, and of how many.
  (int, int) _progress(List<Technology> way) {
    final total = _settings.goalSteps > way.length ? _settings.goalSteps : way.length;
    return (total - way.length, total);
  }

  Widget _goalRow() {
    final goal = _goal;
    final auto = ref.read(researchAutopilotProvider);
    final eraGoal = _settings.goal == ResearchGoal.era && EraRules.eraOf(_state, _me) < _settings.era;
    final Widget label;
    if (goal != null) {
      final way = ResearchTree.wayTo(_state, _me, goal.id, _settings.preference);
      final (done, total) = _progress(way);
      final next = _next == null ? null : TechTree.standard.byId(_next!);
      label = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('researchPhone:goalLine', args: {'name': goal.nameIn(context), 'done': done, 'total': total}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (next != null)
            Text(
              context.t('researchPhone:goalNextLine', args: {'name': next.nameIn(context)}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: HudStyle.muted, fontSize: 13),
            ),
        ],
      );
    } else {
      label = Text(
        eraGoal ? context.t('researchPhone:goalEra', args: {'era': EraRules.romanOf(_settings.era)}) : context.t('researchPhone:setGoal'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700),
      );
    }
    final target = Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: HudStyle.gold.withValues(alpha: goal == null ? 0.5 : 0.8)),
      ),
      child: InkWell(
        key: const ValueKey('goalRow'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(goal == null ? const _Search() : const _Goal()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Row(
              children: [
                const Icon(Icons.adjust, size: 18, color: HudStyle.gold),
                const SizedBox(width: 8),
                Expanded(child: label),
                if (goal != null) const Icon(Icons.chevron_right, size: 16, color: HudStyle.gold),
              ],
            ),
          ),
        ),
      ),
    );
    final tools = <Widget>[
      _round(const ValueKey('searchButton'), Icons.search, context.t('researchPhone:search'), () => _open(const _Search())),
      const SizedBox(width: 8),
      OutlinedButton(
        key: const ValueKey('techAutoSwitch'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _settings.enabled ? HudStyle.gold : HudStyle.text,
          side: BorderSide(color: _settings.enabled ? HudStyle.gold : _line),
          minimumSize: const Size(HudStyle.touch, HudStyle.touch),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
        ),
        onPressed: () => auto.update(_settings.copyWith(enabled: !_settings.enabled)),
        child: Text(
          context.t(_settings.enabled ? 'researchPhone:autoOn' : 'researchPhone:autoOff'),
          maxLines: 1,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    ];
    // Where the goal would be squeezed (a narrow column, a large text) the other two go below it.
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 180 + 130 * MediaQuery.textScalerOf(context).scale(1)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              target,
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: tools),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: target),
            const SizedBox(width: 8),
            ...tools,
          ],
        );
      },
    );
  }

  Widget _round(Key key, IconData icon, String tip, VoidCallback onTap) => Semantics(
    label: tip,
    button: true,
    child: InkWell(
      key: key,
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: HudStyle.touch,
        height: HudStyle.touch,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _line),
        ),
        child: Icon(icon, size: 20, color: HudStyle.text),
      ),
    ),
  );

  // The list -------------------------------------------------------------------

  Widget _list() {
    final all = ResearchTree.techsOf(_era);
    final techs = m.branch == null
        ? all
        : [
            for (final t in all)
              if (t.branch == m.branch) t,
          ];
    final done = [
      for (final t in techs)
        if (_research.completed.contains(t.id)) t,
    ];
    final open = ResearchRules.eraUnlocked(_state, _me, _era);
    // Every era is shown by branches, unless the list is filtered to one anyway.
    final grouped = m.branch == null;
    final back = m.backTo;
    final freshHere = [
      for (final t in done)
        if (_fresh.contains(t.id)) t,
    ];

    final children = <Widget>[
      if (back != null)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('backTo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: HudStyle.text,
              side: const BorderSide(color: _line),
              minimumSize: const Size(HudStyle.touch, HudStyle.touch),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.chevron_left, color: HudStyle.gold, size: 18),
            label: Text(context.t('researchPhone:backTo', args: {'name': techNameIn(context, back.$1)})),
            onPressed: _goBack,
          ),
        ),
      if (!open) _lockedEra(),
      if (done.isNotEmpty) ...[
        _researchedHead(done, freshHere),
        if (m.researchedOpen)
          for (final t in done) _researchedCard(t),
      ],
    ];

    if (grouped) {
      final opened = m.openBranches[_era] ??= _defaultOpen(techs);
      for (final b in TechBranch.values) {
        final ofBranch = [
          for (final t in techs)
            if (t.branch == b) t,
        ];
        final left = ofBranch.where((t) => !_research.completed.contains(t.id)).length;
        // A branch with nothing left is in the researched ones above.
        if (left == 0) continue;
        final isOpen = opened.contains(b);
        children.add(_branchHead(b, left, ofBranch.length, isOpen, open, () => setState(() => isOpen ? opened.remove(b) : opened.add(b))));
        if (isOpen) children.addAll(_tree(ofBranch));
      }
    } else {
      children.addAll(_tree(techs));
    }

    return Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            key: const ValueKey('researchList'),
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in children.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                    child: c,
                  ),
              ],
            ),
          ),
        ),
        if (_toast != null)
          Positioned(
            left: 10,
            right: 10,
            bottom: 8,
            child: Semantics(
              liveRegion: true,
              child: Container(
                key: const ValueKey('startedNote'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF222D3C),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: HudStyle.good),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check, color: HudStyle.good, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _toast!,
                        style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// What is open when an era is shown for the first time: every branch with something that can be researched now or
  /// runs, and the branches of the era's key (the goal the footer names), of the marked technology and of the next step.
  /// Where there is none of these, the first branch.
  Set<TechBranch> _defaultOpen(List<Technology> techs) {
    final left = [
      for (final t in techs)
        if (!_research.completed.contains(t.id)) t,
    ];
    final key = TechTree.eraKeys[_era];
    final due = {
      for (final t in left)
        if (t.id == key || t.id == m.marked || t.id == _next || _isDue(t)) t.branch,
    };
    if (due.isNotEmpty) return due;
    final branches = {for (final t in left) t.branch};
    return {...TechBranch.values.where(branches.contains).take(1)};
  }

  bool _isDue(Technology t) {
    final status = TechTree3D.statusOf(_state, _me, t);
    return status == TechStatus.available || status == TechStatus.researching;
  }

  List<Widget> _tree(List<Technology> techs) {
    final nodes = ResearchTree.forest(techs, _research.completed);
    // For the lines: whether a later card hangs at the same level of the same parent chain.
    bool continues(int at, int level) {
      for (var j = at + 1; j < nodes.length; j++) {
        if (nodes[j].level < level) return false;
        if (nodes[j].level == level) return true;
      }
      return false;
    }

    return [
      for (final (i, n) in nodes.indexed)
        CustomPaint(
          painter: _Links(n.level, [for (var l = 1; l <= n.level; l++) continues(i, l)]),
          child: Padding(
            padding: EdgeInsets.only(left: 22.0 * n.level),
            child: _node(n),
          ),
        ),
    ];
  }

  Widget _lockedEra() {
    if (_era > ResearchRules.eraCap(_state)) {
      return _bar(const ValueKey('lockedEra'), Icons.lock_outline, context.t('researchPhone:notInMission'));
    }
    final gate = EraView.gateOf(_state, _me, _era - 1)!;
    return _bar(
      const ValueKey('lockedEra'),
      Icons.lock_outline,
      context.t(
        'researchPhone:opensAfter',
        args: {'era': EraRules.romanOf(_era - 1), 'needed': gate.needed, 'total': gate.total, 'key': gate.key?.nameIn(context) ?? '-'},
      ),
    );
  }

  Widget _bar(Key key, IconData icon, String text) => Container(
    key: key,
    constraints: const BoxConstraints(minHeight: 36),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _line),
      color: _card,
    ),
    child: Row(
      children: [
        Icon(icon, size: 16, color: HudStyle.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _researchedHead(List<Technology> done, List<Technology> fresh) => Material(
    color: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: HudStyle.gold.withValues(alpha: 0.45)),
    ),
    child: InkWell(
      key: const ValueKey('researchedToggle'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => m.researchedOpen = !m.researchedOpen),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: HudStyle.touch),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.check, size: 16, color: HudStyle.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  fresh.isEmpty
                      ? context.t('researchPhone:researched', args: {'count': done.length})
                      : context.t('researchPhone:researchedNew', args: {'count': done.length, 'name': fresh.first.nameIn(context)}),
                  style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              Icon(m.researchedOpen ? Icons.expand_less : Icons.expand_more, size: 16, color: HudStyle.gold),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _researchedCard(Technology t) => _cardFrame(
    t,
    border: HudStyle.gold.withValues(alpha: 0.35),
    icon: const Icon(Icons.check, size: 18, color: HudStyle.gold),
    lines: [Text(context.t('techTree:nodeResearched'), style: _sub(HudStyle.muted))],
  );

  Widget _branchHead(TechBranch b, int left, int total, bool isOpen, bool eraOpen, VoidCallback onTap) => Semantics(
    button: true,
    expanded: isOpen,
    child: Material(
      color: _card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isOpen ? HudStyle.gold.withValues(alpha: 0.8) : _line),
      ),
      child: InkWell(
        key: ValueKey('branchHead-${b.name}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(TechTree3D.iconOf(b), size: 18, color: HudStyle.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    TechTree3D.branchName(context, b),
                    style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  eraOpen ? context.t('researchPhone:branchOpen', args: {'left': left, 'total': total}) : '$total',
                  style: _sub(HudStyle.muted),
                ),
                const SizedBox(width: 6),
                Icon(isOpen ? Icons.expand_less : Icons.expand_more, size: 18, color: HudStyle.muted),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  static TextStyle _sub(Color color) => TextStyle(color: color, fontSize: 13, height: 1.3);

  Widget _costs(Technology t, {double size = 14}) {
    final have = _state.getPlayerResources(_me);
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      children: [
        for (final e in t.cost.entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ResourceIcon(e.key, size: 16),
              const SizedBox(width: 3),
              Text(
                shortCost(e.value),
                style: TextStyle(color: have.getAmount(e.key) >= e.value ? HudStyle.text : HudStyle.bad, fontSize: size - 1),
              ),
            ],
          ),
      ],
    );
  }

  String _cityOf(String university) {
    final b = _state.buildings.where((b) => b.id == university).firstOrNull;
    return b == null ? '-' : nearestCityName(_state, _me, b.position).replaceFirst('Near ', '');
  }

  /// "University near Riverford", numbered when two stand near the same city.
  String _uniName(Building u) {
    final all = ResearchTree.universities(_state, _me);
    final city = _cityOf(u.id);
    final same = [
      for (final o in all)
        if (_cityOf(o.id) == city) o,
    ];
    return same.length < 2
        ? context.t('researchPhone:university', args: {'city': city})
        : context.t('researchPhone:universityNumbered', args: {'n': same.indexOf(u) + 1, 'city': city});
  }

  String _shortText(Technology t) {
    final short = ResearchTree.shortOf(_state, _me, t);
    if (short.isEmpty) return context.t('techTree:blockerResources');
    final e = short.entries.first;
    return context.t('researchPhone:short', args: {'amount': shortCost(e.value), 'resource': e.key.wordIn(context)}) +
        (short.length > 1 ? context.t('researchPhone:shortMore', args: {'count': short.length - 1}) : '');
  }

  String _blockText(ResearchBlock block, Technology t) => switch (block) {
    ResearchBlock.none => '',
    ResearchBlock.mission => context.t('researchPhone:notInMission'),
    ResearchBlock.noLibrary => context.t(ResearchTree.lacksBoth(_state, _me) ? 'researchPhone:needLibraryUniversity' : 'researchPhone:needLibrary'),
    ResearchBlock.noUniversity => context.t('researchPhone:needUniversity'),
    ResearchBlock.busy => context.t('researchPhone:freeIn', args: {'count': ResearchTree.nextFreeIn(_state, _me) ?? 1}),
    ResearchBlock.resources => _shortText(t),
  };

  /// The rounds it takes at the fastest free university, the one the button uses.
  String _rounds(Technology t) {
    final time = EraView.timeOf(_state, _me, t, visible: _visible);
    final at = _free(t).firstOrNull;
    final now = at == null ? time.now : ResearchRules.turnsFor(_state, _me, t, university: at);
    return now < time.base
        ? context.t('researchPhone:instead', args: {'now': now, 'base': time.base})
        : context.t('techTree:nodeRounds', args: {'now': now});
  }

  bool _isKey(Technology t) => TechTree.eraKeys[t.era] == t.id;

  Widget _tag(String text, Color color, {Key? key}) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: color.withValues(alpha: 0.7)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
    ),
  );

  Widget _node(ResearchNode n) {
    final t = n.tech;
    final status = TechTree3D.statusOf(_state, _me, t);
    final block = status == TechStatus.available ? ResearchTree.blockOf(_state, _me, t) : ResearchBlock.none;
    final star = _star == t.id;
    final startable = status == TechStatus.available && block == ResearchBlock.none;
    final offer = startable && (star || _next == t.id);
    final isNew = status == TechStatus.available && t.requires.any(_fresh.contains);

    final Color border;
    final Widget icon;
    final lines = <Widget>[];
    switch (status) {
      case TechStatus.researching:
        final at = _research.active.entries.firstWhere((e) => e.value.techId == t.id);
        border = _blue.withValues(alpha: 0.75);
        icon = const Icon(Icons.schedule, size: 20, color: _blue);
        lines.add(
          Text(
            '${context.t('researchPhone:roundsLeft', count: at.value.turnsLeft, args: {'count': at.value.turnsLeft})}'
            ' · ${context.t('researchPhone:near', args: {'city': _cityOf(at.key)})}',
            style: _sub(_blue),
          ),
        );
      case TechStatus.available when startable:
        border = star || _next == t.id ? HudStyle.gold : HudStyle.good.withValues(alpha: 0.55);
        icon = Icon(TechTree3D.iconOf(t.branch), size: 20, color: HudStyle.good);
        lines.add(
          Text(
            [if (_isKey(t)) context.t('researchPhone:eraKey'), _rounds(t), if (!_isKey(t)) techBenefit(context, t)].join(' · '),
            style: _sub(HudStyle.good),
          ),
        );
        lines.add(Padding(padding: const EdgeInsets.only(top: 2), child: _costs(t)));
      case TechStatus.available:
        border = _line;
        icon = const Icon(Icons.lock, size: 20, color: HudStyle.bad);
        lines.add(Text(_blockText(block, t), style: _sub(HudStyle.bad)));
        lines.add(Padding(padding: const EdgeInsets.only(top: 2), child: _costs(t)));
      default:
        border = _line;
        icon = const Icon(Icons.lock_outline, size: 18, color: HudStyle.muted);
        lines.add(_lockedLine(_lockedText(n), _sub(HudStyle.muted)));
    }

    return _cardFrame(
      t,
      border: border,
      icon: icon,
      lines: lines,
      dim: status == TechStatus.locked || status == TechStatus.soon,
      tags: [
        if (star) const Icon(Icons.star_border, key: ValueKey('recommendedStar'), size: 18, color: HudStyle.gold),
        if (_next == t.id)
          _tag(context.t(_goal != null ? 'researchPhone:goalNext' : 'techTree:next'), HudStyle.gold, key: const ValueKey('nextTag')),
        if (isNew) _tag(context.t('researchPhone:newTag'), HudStyle.good),
      ],
      action: offer
          ? FilledButton(
              key: ValueKey('research-${t.id}'),
              style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: _onGold,
                minimumSize: const Size(HudStyle.touch, HudStyle.touch),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
              ),
              onPressed: () => _start(t, _free(t).first),
              child: Text(context.t('researchPhone:research'), style: const TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
    );
  }

  /// Stands in [_lockedText] behind a name that is researched: drawn as a tick, read out as the word.
  static const String _tick = '\u00a0\uE000';

  Widget _lockedLine(String text, TextStyle style) {
    if (!text.contains(_tick)) return Text(text, style: style);
    final parts = text.split('\uE000');
    return Text.rich(
      TextSpan(children: [
        for (final (i, part) in parts.indexed) ...[
          // As a letter of the icon font, not a widget: a line never breaks between it and its name, and it grows with
          // the text.
          if (i > 0)
            TextSpan(
                text: String.fromCharCode(Icons.check.codePoint),
                style: TextStyle(fontFamily: Icons.check.fontFamily)),
          TextSpan(text: part),
        ],
      ]),
      style: style,
      // One sentence for the screen reader, the tick has no stop of its own.
      semanticsLabel: text.replaceAll(_tick, ', ${context.t('techTree:nodeResearched')}'),
    );
  }

  String _lockedText(ResearchNode n) {
    final t = n.tech;
    if (!t.implemented) return context.t('techTree:nodeNotBuilt');
    // Beyond the era of the mission nothing opens it: what it would need is beside the point.
    if (t.era > ResearchRules.eraCap(_state)) return context.t('researchPhone:notInMission');
    if (ResearchTree.needsWholeEra(t)) return context.t('techTree:wholeEra');
    final missing = [
      for (final r in t.requires)
        if (!_research.completed.contains(r)) r,
    ];
    final parentRuns = n.parent != null && _research.active.values.any((a) => a.techId == n.parent);
    if (parentRuns && missing.length == 1) {
      return context.t('researchPhone:possibleAfter', args: {'name': techNameIn(context, n.parent!)});
    }
    String named(String id) {
      final r = TechTree.standard.byId(id);
      if (r == null) return id;
      if (_research.completed.contains(id)) return '${r.nameIn(context)}$_tick';
      return r.era == t.era ? r.nameIn(context) : '${r.nameIn(context)} (${EraRules.romanOf(r.era)})';
    }

    final key = _isKey(t) ? '${context.t('researchPhone:eraKey')} · ' : '';
    if (n.parent == null && missing.isNotEmpty) {
      return key + context.t('researchPhone:needsOther', args: {'names': missing.map(named).join(', ')});
    }
    if (n.also.isNotEmpty) {
      return key + context.t('researchPhone:alsoNeeds', args: {'names': n.also.map(named).join(', ')});
    }
    return key + techBenefit(context, t);
  }

  Widget _cardFrame(
    Technology t, {
    required Color border,
    required Widget icon,
    required List<Widget> lines,
    List<Widget> tags = const [],
    Widget? action,
    bool dim = false,
  }) {
    final marked = m.marked == t.id;
    return Material(
      key: _cards.putIfAbsent(t.id, GlobalKey.new),
      color: _card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: marked ? Colors.white : border, width: marked ? 2.5 : 1.5),
      ),
      child: InkWell(
        key: ValueKey('tech-${t.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => _details(t.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
            child: Row(
              children: [
                SizedBox(width: 20, child: icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t.nameIn(context),
                            style: TextStyle(
                              color: dim ? const Color(0xFFC9CED6) : HudStyle.text,
                              fontSize: 16,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ...tags,
                        ],
                      ),
                      ...lines,
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                action ?? const Icon(Icons.chevron_right, size: 18, color: HudStyle.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // The eras at the thumb ------------------------------------------------------

  Widget _eraBar() {
    final max = TechTree.standard.maxEra;
    final open = ResearchRules.eraUnlocked(_state, _me, _era);
    final all = ResearchTree.techsOf(_era);
    final doneCount = all.where((t) => _research.completed.contains(t.id)).length;
    final gate = EraView.gateOf(_state, _me, _era);
    final String line;
    final double value;
    // Beyond the era of a mission, what is already known stays counted.
    if (!open && !(_era > ResearchRules.eraCap(_state) && doneCount > 0)) {
      line = context.t('researchPhone:gateLocked', args: {'count': all.length});
      value = 0;
    } else if (gate == null) {
      line = context.t('researchPhone:gateLast', args: {'done': doneCount, 'total': all.length});
      value = all.isEmpty ? 0 : doneCount / all.length;
    } else if (gate.open) {
      line = context.t('researchPhone:gateOpen', args: {'have': gate.have, 'total': gate.total, 'next': EraRules.romanOf(gate.next)});
      value = 1;
    } else {
      line = context.t(
        'researchPhone:gateLine',
        args: {'have': gate.have, 'needed': gate.needed, 'next': EraRules.romanOf(gate.next), 'key': gate.key?.nameIn(context) ?? '-'},
      );
      value = gate.needed == 0 ? 0 : (gate.have / gate.needed).clamp(0.0, 1.0);
    }
    final leftBefore = _era > 1 && ResearchRules.eraUnlocked(_state, _me, _era - 1)
        ? ResearchTree.techsOf(_era - 1).where((t) => t.implemented && !_research.completed.contains(t.id)).length
        : 0;

    Widget side(int era, {required bool previous}) {
      if (era < 1 || era > max) return const SizedBox(width: 62);
      return Semantics(
        button: true,
        label: context.t(previous ? 'researchPhone:previousEra' : 'researchPhone:nextEra'),
        child: Material(
          color: _card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _line),
          ),
          child: InkWell(
            key: ValueKey(previous ? 'eraPrev' : 'eraNext'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => _showEra(era),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 62, maxWidth: 76, minHeight: 52),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (previous) const Icon(Icons.chevron_left, size: 16, color: HudStyle.text),
                      Text(
                        EraRules.romanOf(era),
                        style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      if (!previous) const Icon(Icons.chevron_right, size: 16, color: HudStyle.text),
                    ],
                  ),
                  if (previous && leftBefore > 0)
                    Text(
                      context.t('researchPhone:openLeft', args: {'count': leftBefore}),
                      key: const ValueKey('openBefore'),
                      maxLines: 1,
                      style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(
        children: [
          side(_era - 1, previous: true),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              child: InkWell(
                key: const ValueKey('eraPicker'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(const _EraChoice()),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Column(
                    key: const ValueKey('eraGate'),
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              '${EraRules.romanOf(_era)} ${eraNameIn(context, _era)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Icon(Icons.expand_more, size: 16, color: HudStyle.gold),
                        ],
                      ),
                      const SizedBox(height: 3),
                      LinearProgressIndicator(
                        key: const ValueKey('eraGateMeter'),
                        value: value,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(2),
                        backgroundColor: const Color(0x22FFFFFF),
                        color: HudStyle.gold,
                      ),
                      const SizedBox(height: 3),
                      Text(line, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _sub(HudStyle.muted)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          side(_era + 1, previous: false),
        ],
      ),
    );
  }

  // Sheets ---------------------------------------------------------------------

  List<Widget> _sheetLayers(_Sheet sheet, BoxConstraints box) {
    final (Widget body, Widget? footer) = switch (sheet) {
      final _Details d => _detailsSheet(d),
      final _Where w => _whereSheet(w),
      _Universities() => _universitiesSheet(),
      _EraChoice() => _eraSheet(),
      _Search() => _searchSheet(),
      _Goal() => _goalSheet(),
    };
    // Each sheet, and each technology looked at, starts at its top.
    final at = ValueKey('${sheet.runtimeType} ${sheet is _Details ? sheet.id : ''}');
    // How far the keyboard reaches into this view: below it are its margin, the bottom bar and the safe area.
    final below =
        8 +
        (HudNavHost.instance.bar == null || HudBar.useRail(context) ? 0 : HudBar.height) +
        MediaQueryData.fromView(View.of(context)).padding.bottom;
    final lift = (MediaQuery.viewInsetsOf(context).bottom - below).clamp(0.0, box.maxHeight * 0.75);
    final content = Column(
      mainAxisSize: widget.split ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (!widget.split)
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(color: _line, borderRadius: BorderRadius.circular(2)),
          ),
        if (widget.split)
          Expanded(
            child: SingleChildScrollView(key: at, padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), child: body),
          )
        else
          Flexible(
            child: SingleChildScrollView(key: at, padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), child: body),
          ),
        if (footer != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: footer),
      ],
    );
    final panel = Material(
      key: const ValueKey('techSheet'),
      color: _sheet,
      shape: RoundedRectangleBorder(
        borderRadius: widget.split ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: HudStyle.gold.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
    return [
      Positioned.fill(
        child: GestureDetector(
          key: const ValueKey('sheetScrim'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(null),
          child: const ColoredBox(color: Color(0xAA000000)),
        ),
      ),
      widget.split
          ? Positioned(top: 0, bottom: lift, right: 0, width: (box.maxWidth * 0.52).clamp(300.0, 420.0), child: panel)
          : Positioned(
              left: 0,
              right: 0,
              bottom: lift,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: (box.maxHeight - lift).clamp(0.0, box.maxHeight * 0.88)),
                child: panel,
              ),
            ),
    ];
  }

  Widget _sheetHead(String title, {String? subtitle, Widget? leading, List<Widget> trailing = const [], Key? titleKey}) => Row(
    children: [
      if (leading != null) ...[leading, const SizedBox(width: 10)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              key: titleKey,
              style: const TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (subtitle != null) Text(subtitle, style: _sub(HudStyle.muted)),
          ],
        ),
      ),
      ...trailing,
      const SizedBox(width: 6),
      _round(const ValueKey('techClose'), Icons.close, context.t('techTree:closeDetails'), () => _open(null)),
    ],
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1),
    ),
  );

  Widget _primary(Key key, String label, VoidCallback? onPressed, {IconData? icon}) => FilledButton(
    key: key,
    style: FilledButton.styleFrom(
      backgroundColor: HudStyle.gold,
      foregroundColor: _onGold,
      minimumSize: const Size(HudStyle.touch, 48),
      shape: const StadiumBorder(),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _secondary(Key key, String label, VoidCallback? onPressed, {IconData? icon, IconData? trailing}) => OutlinedButton(
    key: key,
    style: OutlinedButton.styleFrom(
      foregroundColor: HudStyle.text,
      side: const BorderSide(color: _line),
      minimumSize: const Size(HudStyle.touch, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: const StadiumBorder(),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 18)],
      ],
    ),
  );

  /// A row of a sheet: at least a finger high.
  Widget _row(
    Key key, {
    required Widget leading,
    required String title,
    String? subtitle,
    Color? subtitleColor,
    Widget? trailing,
    VoidCallback? onTap,
    bool chosen = false,
    Widget? below,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: _card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: chosen ? HudStyle.gold : _line),
      ),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      ?below,
                      if (subtitle != null) Text(subtitle, style: _sub(subtitleColor ?? HudStyle.muted)),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _chip(Technology t, VoidCallback onTap) {
    final done = _research.completed.contains(t.id);
    final running = _research.active.values.any((a) => a.techId == t.id);
    return Material(
      color: const Color(0x0AFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: _line),
      ),
      child: InkWell(
        key: ValueKey('need-${t.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  done ? Icons.check : (running ? Icons.schedule : Icons.lock_outline),
                  size: 16,
                  color: done ? HudStyle.gold : (running ? _blue : HudStyle.muted),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(t.nameIn(context), style: const TextStyle(color: HudStyle.text, fontSize: 14)),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    border: Border.all(color: _line),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(EraRules.romanOf(t.era), style: _sub(HudStyle.muted)),
                ),
                const Icon(Icons.chevron_right, size: 16, color: HudStyle.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (Widget, Widget?) _detailsSheet(_Details d) {
    final tree = TechTree.standard;
    final t = tree.byId(d.id)!;
    final status = TechTree3D.statusOf(_state, _me, t);
    final time = EraView.timeOf(_state, _me, t, visible: _visible);
    final done = status == TechStatus.researched;
    final running = status == TechStatus.researching;
    final block = status == TechStatus.available ? ResearchTree.blockOf(_state, _me, t) : ResearchBlock.none;
    final knownBy = time.catchUp == CatchUp.none ? const <String>[] : EraView.knownBy(_state, _me, t.id, visible: _visible);
    final needs = [
      if (!ResearchTree.needsWholeEra(t))
        for (final r in t.requires) ?tree.byId(r),
    ];
    final leads = [
      for (final o in tree.technologies)
        if (!ResearchTree.needsWholeEra(o) && o.requires.contains(t.id)) o,
    ];
    final free = _free(t);
    final chosen = free.where((u) => u.id == d.university).firstOrNull ?? free.firstOrNull;
    final rounds = chosen == null ? time.now : ResearchRules.turnsFor(_state, _me, t, university: chosen);
    // (no way is shown to what lies beyond the era of the mission)
    final way = !done && !running && status == TechStatus.locked && t.era <= ResearchRules.eraCap(_state)
        ? ResearchTree.wayTo(_state, _me, t.id, _settings.preference)
        : const <Technology>[];
    void look(Technology o) => _open(_Details([...d.trail, o.id]));

    // Where it is researched: above the buttons, in a low window inside the part that scrolls.
    final at = status != TechStatus.available || block != ResearchBlock.none || chosen == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(context.t('researchPhone:at'), style: _sub(HudStyle.muted)),
                const SizedBox(width: 8),
                Flexible(
                  child: _secondary(
                    const ValueKey('uniPick'),
                    _uniName(chosen),
                    () => _open(_Where(_Details(d.trail, university: chosen.id))),
                    trailing: Icons.expand_more,
                  ),
                ),
                if (chosen.id == free.first.id) ...[
                  const SizedBox(width: 8),
                  Text(
                    context.t('researchPhone:fastest'),
                    style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sheetHead(
          t.nameIn(context),
          titleKey: const ValueKey('techName'),
          subtitle:
              '${EraRules.romanOf(t.era)} · ${TechTree3D.branchName(context, t.branch)}'
              '${status == TechStatus.locked ? context.t('techTree:eraLocked') : ''}',
          leading: d.trail.length > 1
              ? _round(
                  const ValueKey('sheetBack'),
                  Icons.chevron_left,
                  context.t('researchPhone:back'),
                  () => _open(_Details(d.trail.sublist(0, d.trail.length - 1))),
                )
              : Icon(TechTree3D.iconOf(t.branch), color: TechTree3D.colorOf(status)),
          trailing: [if (_star == t.id) const Icon(Icons.star_border, color: HudStyle.gold)],
        ),
        const SizedBox(height: 8),
        if (t.chapterCostShare > 0) ...[
          Text(
            _state.researchVictory ? context.t('techTree:agiVictory') : context.t('techTree:agiDisabled'),
            style: const TextStyle(color: HudStyle.gold),
          ),
          Text(
            context.t('techTree:chapterCost', args: {'count': t.chapterCostShare}),
            style: const TextStyle(color: HudStyle.text),
          ),
          if (ResearchTree.needsWholeEra(t)) Text(context.t('techTree:wholeEra'), style: const TextStyle(color: HudStyle.text)),
        ],
        Text(
          t.id == ResearchRules.victoryTech && !_state.researchVictory ? context.t('techTree:victoryOff') : t.descriptionIn(context),
          style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _costs(t, size: 15),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.schedule, size: 16, color: HudStyle.text),
                const SizedBox(width: 5),
                Text(
                  context.t('techTree:nodeRounds', args: {'now': rounds}),
                  key: const ValueKey('techRounds'),
                  style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                if (rounds < time.base) ...[
                  const SizedBox(width: 6),
                  Text(
                    context.t('techTree:nodeRounds', args: {'now': time.base}),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 13, decoration: TextDecoration.lineThrough),
                  ),
                ],
              ],
            ),
          ],
        ),
        if (time.catchUp != CatchUp.none && !done)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.t(
                time.catchUp == CatchUp.ally ? 'researchPhone:catchUpAlly' : 'researchPhone:catchUpRival',
                args: {'names': knownBy.join(', ')},
              ),
              key: const ValueKey('catchUpChip'),
              style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        if (widget.split) ?at,
        if (needs.isNotEmpty) ...[
          _heading(context.t('techTree:needs')),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final o in needs) _chip(o, () => look(o))]),
        ],
        if (leads.isNotEmpty) ...[
          _heading(context.t('researchPhone:leadsTo')),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final o in leads) _chip(o, () => look(o))]),
        ],
        if (way.length > 1) ...[
          _heading(context.t('researchPhone:wayCount', args: {'count': way.length})),
          ..._way(way, t),
        ],
      ],
    );

    if (done || running) {
      return (
        body,
        Text(
          context.t(done ? 'techTree:blockerResearched' : 'techTree:blockerResearching'),
          key: const ValueKey('techBlocker'),
          style: _sub(done ? HudStyle.gold : _blue),
        ),
      );
    }

    final isGoal = _goal?.id == t.id;
    final goalButton = isGoal
        ? _secondary(const ValueKey('goalRemove'), context.t('researchPhone:removeGoal'), _removeGoal, icon: Icons.adjust)
        : _secondary(const ValueKey('goalSet'), context.t('researchPhone:setAsGoal'), () => _setGoal(t), icon: Icons.adjust);
    Widget main;
    String? why;
    // Beyond the era of the mission there is no way to it: no step towards it and no goal.
    final beyond = t.era > ResearchRules.eraCap(_state) && !_research.completed.contains(t.id);
    if (beyond) {
      why = context.t('researchPhone:notInMission');
      main = _primary(const ValueKey('techStart'), context.t('techTree:researchStart', args: {'rounds': time.now}), null);
    } else if (status == TechStatus.locked) {
      why = ResearchRules.eraUnlocked(_state, _me, t.era)
          ? null
          : context.t(
              'techTree:blockerEra',
              args: {'era': EraRules.romanOf(t.era), 'key': tree.byId(TechTree.eraKeys[t.era - 1] ?? '')?.nameIn(context) ?? '-'},
            );
      final to = ResearchTree.nextStep(_state, _me, t.id, _settings.preference);
      main = to != null && to.id != t.id
          ? _primary(const ValueKey('goTo'), context.t('researchPhone:goTo', args: {'name': to.nameIn(context)}), () => _goTo(to, t.id))
          : _primary(const ValueKey('techStart'), context.t('techTree:researchStart', args: {'rounds': time.now}), null);
    } else if (status == TechStatus.soon) {
      why = context.t('techTree:blockerSoon');
      main = _primary(const ValueKey('techStart'), context.t('techTree:researchStart', args: {'rounds': time.now}), null);
    } else {
      why = switch (block) {
        ResearchBlock.none => null,
        ResearchBlock.mission => context.t('researchPhone:notInMission'),
        ResearchBlock.noLibrary => context.t(ResearchTree.lacksBoth(_state, _me) ? 'techTree:blockerLibraryUniversity' : 'techTree:blockerLibrary'),
        ResearchBlock.noUniversity => context.t('techTree:blockerUniversity'),
        ResearchBlock.busy => context.t('techTree:blockerUniversitiesBusy'),
        ResearchBlock.resources => _shortText(t),
      };
      main = _primary(
        const ValueKey('techStart'),
        context.t('techTree:researchStart', args: {'rounds': rounds}),
        block == ResearchBlock.none && chosen != null ? () => _start(t, chosen) : null,
      );
    }

    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (why != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(why, key: const ValueKey('techBlocker'), style: _sub(HudStyle.bad)),
          ),
        if (!widget.split) ?at,
        // Side by side where both fit on one line, else the main button first.
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1)) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [main, if (!beyond) ...[const SizedBox(height: 6), goalButton]]);
            }
            return Row(
              children: [
                if (!beyond) ...[
                  ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: goalButton),
                  const SizedBox(width: 8),
                ],
                Expanded(child: main),
              ],
            );
          },
        ),
      ],
    );
    return (body, footer);
  }

  (Widget, Widget?) _whereSheet(_Where w) {
    final t = TechTree.standard.byId(w.from.id)!;
    final free = _free(t);
    final all = ResearchTree.universities(_state, _me);
    final busy = [
      for (final u in all)
        if (_research.busy(u.id)) u,
    ];
    final chosen = w.from.university ?? free.firstOrNull?.id;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sheetHead(
          context.t('researchPhone:where'),
          subtitle: t.nameIn(context),
          leading: _round(const ValueKey('sheetBack'), Icons.chevron_left, context.t('researchPhone:back'), () => _open(w.from)),
        ),
        const SizedBox(height: 10),
        for (final (i, u) in free.indexed)
          _row(
            ValueKey('uni-${u.id}'),
            chosen: u.id == chosen,
            leading: Icon(
              u.id == chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: u.id == chosen ? HudStyle.gold : HudStyle.muted,
            ),
            title: _uniName(u),
            subtitle: context.t(i == 0 ? 'researchPhone:freeFastest' : 'researchPhone:free'),
            trailing: Text(
              context.t('techTree:nodeRounds', args: {'now': ResearchRules.turnsFor(_state, _me, t, university: u)}),
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700),
            ),
            onTap: () => _open(_Where(_Details(w.from.trail, university: u.id))),
          ),
        for (final u in busy)
          _row(
            ValueKey('uni-${u.id}'),
            leading: const Icon(Icons.schedule, color: _blue),
            title: _uniName(u),
            subtitle: context.t('researchPhone:busyWith', args: {'name': _workName(u.id)}),
            subtitleColor: _blue,
            trailing: Text(
              context.t('researchPhone:leftShort', args: {'count': _workLeft(u.id)}),
              style: const TextStyle(color: HudStyle.muted, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
    final pick = free.where((u) => u.id == chosen).firstOrNull;
    return (
      body,
      pick == null
          ? null
          : SizedBox(
              width: double.infinity,
              child: _primary(
                const ValueKey('techStart'),
                context.t('techTree:researchStart', args: {'rounds': ResearchRules.turnsFor(_state, _me, t, university: pick)}),
                ResearchTree.blockOf(_state, _me, t) == ResearchBlock.none ? () => _start(t, pick) : null,
              ),
            ),
    );
  }

  /// What a busy university works on: a technology or a mastery level.
  String _workName(String university) {
    final a = _research.active[university];
    if (a != null) return techNameIn(context, a.techId);
    final mastery = _research.masteryActive[university];
    if (mastery == null) return '-';
    return context.t('researchPhone:mastery', args: {'name': masteryLineName(mastery.line), 'level': EraRules.romanOf(mastery.level)});
  }

  int _workLeft(String university) => _research.active[university]?.turnsLeft ?? _research.masteryActive[university]?.turnsLeft ?? 0;

  (Widget, Widget?) _universitiesSheet() {
    final all = ResearchTree.universities(_state, _me);
    final (status, _, _) = _uniStatus();
    return (
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHead(
            context.t('researchPhone:universities'),
            subtitle: status,
            leading: const Icon(Icons.school_outlined, color: _blue),
          ),
          const SizedBox(height: 10),
          if (ResearchTree.lacksBoth(_state, _me))
            Text(context.t('techTree:blockerLibraryUniversity'), style: _sub(_amber))
          else ...[
            if (all.isEmpty) Text(context.t('techTree:blockerUniversity'), style: _sub(HudStyle.muted)),
            if (!ResearchRules.hasLibrary(_state, _me)) Text(context.t('techTree:blockerLibrary'), style: _sub(_amber)),
          ],
          for (final u in all)
            if (_research.busy(u.id))
              _row(
                ValueKey('uni-${u.id}'),
                leading: const Icon(Icons.schedule, color: _blue),
                title: _workName(u.id),
                trailing: Text(
                  context.t('techTree:nodeRounds', args: {'now': _workLeft(u.id)}),
                  style: const TextStyle(color: _blue, fontWeight: FontWeight.w700),
                ),
                below: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: LinearProgressIndicator(
                    value: _workShare(u.id),
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    backgroundColor: const Color(0x22FFFFFF),
                    color: _blue,
                  ),
                ),
                subtitle: _uniName(u),
              )
            else
              _row(
                ValueKey('uni-${u.id}'),
                leading: const Icon(Icons.radio_button_unchecked, color: HudStyle.good),
                title: _uniName(u),
                subtitle: context.t('researchPhone:free'),
                subtitleColor: HudStyle.good,
              ),
        ],
      ),
      null,
    );
  }

  /// How far a university is with its work (0..1).
  double _workShare(String university) {
    final left = _workLeft(university);
    final a = _research.active[university];
    if (a != null) {
      final total = EraView.timeOf(_state, _me, TechTree.standard.byId(a.techId)!, visible: _visible).base;
      return total <= 0 ? 0 : (1 - left / total).clamp(0.0, 1.0);
    }
    final mastery = _research.masteryActive[university];
    final total = mastery == null
        ? 0
        : MasteryRules.turnsFor(_state, _me, mastery.level, university: _state.buildings.where((b) => b.id == university).firstOrNull);
    return total <= 0 ? 0 : (1 - left / total).clamp(0.0, 1.0);
  }

  (Widget, Widget?) _eraSheet() {
    return (
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHead(context.t('researchPhone:chooseEra')),
          const SizedBox(height: 10),
          for (final e in EraRules.eras) _eraRow(e.number),
        ],
      ),
      null,
    );
  }

  Widget _eraRow(int era) {
    final techs = ResearchTree.techsOf(era);
    final done = techs.where((t) => _research.completed.contains(t.id)).length;
    final open = ResearchRules.eraUnlocked(_state, _me, era);
    final all = done == techs.length;
    final status = all
        ? context.t('researchPhone:allDone')
        : open
        ? context.t('researchPhone:ofTotal', args: {'done': done, 'total': techs.length})
        : context.t('researchPhone:lockedCount', args: {'count': techs.length});
    return _row(
      ValueKey('eraTab-${EraRules.romanOf(era)}'),
      chosen: era == _era,
      leading: Icon(
        all ? Icons.check : (open ? Icons.science_outlined : Icons.lock_outline),
        size: 20,
        color: all ? HudStyle.gold : (open ? HudStyle.good : HudStyle.muted),
      ),
      title: '${EraRules.romanOf(era)} ${eraNameIn(context, era)}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(status, style: _sub(HudStyle.muted)),
          const Icon(Icons.chevron_right, size: 18, color: HudStyle.muted),
        ],
      ),
      onTap: () => _showEra(era),
    );
  }

  /// The technologies whose name, unit or building matches [query].
  List<Technology> _found(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return [
      for (final t in TechTree.standard.technologies)
        if (t.nameIn(context).toLowerCase().contains(q) ||
            t.unlocksUnits.any((u) => u.nameIn(context).toLowerCase().contains(q)) ||
            buildingRequiresTech.entries.any((e) => e.value == t.id && e.key.nameIn(context).toLowerCase().contains(q)))
          t,
    ];
  }

  (Widget, Widget?) _searchSheet() {
    final found = _found(_query.text);
    return (
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHead(context.t('researchPhone:search')),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('searchField'),
            controller: _query,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: HudStyle.text),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.t('researchPhone:search'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          if (found.isEmpty && _query.text.trim().isNotEmpty) Text(context.t('researchPhone:nothingFound'), style: _sub(HudStyle.muted)),
          for (final t in found.take(20))
            _row(
              ValueKey('found-${t.id}'),
              leading: Icon(TechTree3D.iconOf(t.branch), size: 20, color: TechTree3D.colorOf(TechTree3D.statusOf(_state, _me, t))),
              title: t.nameIn(context),
              subtitle: techBenefit(context, t),
              trailing: Text(EraRules.romanOf(t.era), style: _sub(HudStyle.muted)),
              onTap: () => setState(() {
                m._sheet = _Details([t.id]);
                _jump(t);
              }),
            ),
        ],
      ),
      null,
    );
  }

  /// The way to [target], one row per era.
  List<Widget> _way(List<Technology> way, Technology target) {
    final rows = <Widget>[];
    for (var era = 1; era <= target.era; era++) {
      final ofEra = [
        for (final t in way)
          if (t.era == era) t,
      ];
      if (ofEra.isEmpty) continue;
      final opens = era < target.era && !ResearchRules.eraUnlocked(_state, _me, era + 1);
      final String text;
      if (opens && ofEra.length > 1) {
        text = context.t(
          'researchPhone:wayMore',
          args: {'name': ofEra.first.nameIn(context), 'count': ofEra.length - 1, 'era': EraRules.romanOf(era + 1)},
        );
      } else if (ofEra.length == 2) {
        text = context.t('researchPhone:wayThen', args: {'first': ofEra.first.nameIn(context), 'last': ofEra.last.nameIn(context)});
      } else if (ofEra.length > 3) {
        text = context.t(
          'researchPhone:wayAnd',
          args: {'names': ofEra.take(2).map((t) => t.nameIn(context)).join(', '), 'count': ofEra.length - 2},
        );
      } else {
        text = ofEra.map((t) => t.nameIn(context)).join(', ');
      }
      rows.add(
        Container(
          key: ValueKey('way-$era'),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0x08FFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _line),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  EraRules.romanOf(era),
                  style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: _sub(HudStyle.text))),
            ],
          ),
        ),
      );
    }
    var rounds = 0;
    final cost = <ResourceType, int>{};
    for (final t in way) {
      final running = _research.active.values.where((a) => a.techId == t.id).firstOrNull;
      if (running != null) {
        rounds += running.turnsLeft;
        continue;
      }
      rounds += EraView.timeOf(_state, _me, t, visible: _visible).now;
      for (final e in t.cost.entries) {
        cost[e.key] = (cost[e.key] ?? 0) + e.value;
      }
    }
    rows.add(
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: Text(
          context.t('researchPhone:wayRounds', count: rounds, args: {'count': rounds}),
          key: const ValueKey('wayRounds'),
          style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
    rows.add(
      Wrap(
        spacing: 10,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(context.t('researchPhone:cost'), style: _sub(HudStyle.muted)),
          for (final e in cost.entries)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ResourceIcon(e.key, size: 16),
                const SizedBox(width: 3),
                Text(shortCost(e.value), style: const TextStyle(color: HudStyle.text, fontSize: 13)),
              ],
            ),
        ],
      ),
    );
    return rows;
  }

  (Widget, Widget?) _goalSheet() {
    final goal = _goal!;
    final way = ResearchTree.wayTo(_state, _me, goal.id, _settings.preference);
    final (done, total) = _progress(way);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sheetHead(
          context.t('researchPhone:yourGoal', args: {'name': goal.nameIn(context)}),
          subtitle: context.t('researchPhone:goalDone', args: {'done': done, 'total': total}),
          leading: const Icon(Icons.adjust, color: HudStyle.gold),
        ),
        _heading(context.t('researchPhone:way')),
        ..._way(way, goal),
        const SizedBox(height: 8),
        Text(context.t('researchPhone:goalHint'), style: _sub(HudStyle.muted)),
      ],
    );
    final footer = Row(
      children: [
        Expanded(child: _secondary(const ValueKey('goalRemove'), context.t('researchPhone:removeGoal'), _removeGoal)),
        const SizedBox(width: 8),
        Expanded(child: _secondary(const ValueKey('goalChange'), context.t('researchPhone:changeGoal'), () => _open(const _Search()))),
      ],
    );
    return (body, footer);
  }
}

/// The lines left of an indented card: down from the card above it hangs on,
/// with a stub to this card; a line goes on while a later card hangs on it.
class _Links extends CustomPainter {
  final int level;

  /// Per level (from 1): whether a later card hangs at it.
  final List<bool> goesOn;

  _Links(this.level, this.goesOn);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF4A5666)
      ..strokeWidth = 1.5;
    for (var l = 1; l <= level; l++) {
      final x = 22.0 * l - 12;
      // The gap between the cards (8) belongs to the line.
      const top = -8.0;
      if (l == level) {
        canvas.drawLine(Offset(x, top), Offset(x, goesOn[l - 1] ? size.height : size.height / 2), paint);
        canvas.drawLine(Offset(x, size.height / 2), Offset(x + 12, size.height / 2), paint);
      } else if (goesOn[l - 1]) {
        canvas.drawLine(Offset(x, top), Offset(x, size.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Links old) => old.level != level || old.goesOn.toString() != goesOn.toString();
}
