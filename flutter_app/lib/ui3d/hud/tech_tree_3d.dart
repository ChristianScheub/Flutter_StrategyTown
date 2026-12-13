// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'hud_style.dart';
import 'model_icon.dart' show ResourceIcon;
import '../../utils/amounts.dart';

/// Where a technology stands for the current player.
enum TechStatus { researched, researching, available, locked, soon }

/// The research tree in the style of the 3D interface: one tree per era,
/// columns are tiers, rows are branches, lines lead from what a technology
/// needs to it. Tap a technology for its details and to start it.
class TechTree3D extends ConsumerStatefulWidget {
  const TechTree3D({super.key});

  /// Opens the tree over the map.
  static Future<void> show(BuildContext context) {
    final theme = HudStyle.theme(Theme.of(context));
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: const TechTree3D()),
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

  static const eraNames = {1: 'Antiquity', 2: 'Exploration', 3: 'Modern'};
  static const branchNames = {
    TechBranch.economy: 'Economy',
    TechBranch.science: 'Science',
    TechBranch.land: 'Land military',
    TechBranch.defence: 'Defence',
    TechBranch.naval: 'Naval',
    TechBranch.air: 'Air',
  };

  @override
  ConsumerState<TechTree3D> createState() => _TechTree3DState();
}

class _TechTree3DState extends ConsumerState<TechTree3D> {
  int? _era;
  String? _selected;

  /// On a phone the tree opens a little zoomed out.
  final _phoneView = TransformationController(Matrix4.diagonal3Values(0.85, 0.85, 1));

  @override
  void dispose() {
    _phoneView.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final tree = TechTree.standard;
    final research = state.researchOf(me);
    // Open the newest era that is unlocked.
    final era = _era ??= [3, 2, 1].firstWhere((e) => ResearchRules.eraUnlocked(state, me, e), orElse: () => 1);
    final techs = tree.technologies.where((t) => t.era == era).toList();
    final compact = MediaQuery.sizeOf(context).width < 600;
    final layout = TechLayout.of(techs, compact: compact);
    final selected = _selected == null ? null : tree.byId(_selected!);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final details = selected == null ? null : _details(selected, state, me, research, wide);

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(wide ? 24 : 8),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: HudStyle.box(color: const Color(0xF20D131B), radius: 16),
                child: Column(
                  children: [
                    _header(state, me, research, era, compact),
                    const Divider(height: 1, color: HudStyle.rim),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            // On a phone a tap into the tree closes the details below it.
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: !wide && _selected != null ? () => setState(() => _selected = null) : null,
                              child: _graph(techs, layout, state, me, research, compact),
                            ),
                          ),
                          if (wide && details != null)
                            Container(
                              width: 340,
                              decoration: const BoxDecoration(border: Border(left: BorderSide(color: HudStyle.rim))),
                              child: details,
                            ),
                        ],
                      ),
                    ),
                    if (!wide && details != null)
                      Container(
                        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
                        decoration: const BoxDecoration(border: Border(top: BorderSide(color: HudStyle.rim))),
                        child: details,
                      ),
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

  Widget _header(GameState state, String me, PlayerResearch research, int era, bool compact) {
    final tree = TechTree.standard;
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final unis = state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.university).length;
    final busy = research.active.length;
    final tabs = [
      for (final e in const [1, 2, 3])
        _eraTab(
          e,
          selected: e == era,
          open: ResearchRules.eraUnlocked(state, me, e),
          done: tree.technologies.where((t) => t.era == e && research.completed.contains(t.id)).length,
          total: tree.technologies.where((t) => t.era == e).length,
        ),
    ];
    final Widget status = hasLibrary
        ? Text(
            'Libraries ${state.buildings.where((b) => b.ownerID == me && b.type == BuildingType.library).length}/3 · Universities $unis · Researching $busy',
            style: const TextStyle(color: HudStyle.muted, fontSize: 12),
          )
        : Container(
            key: const ValueKey('noLibraryBanner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0x24E3A84E),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE3A84E)),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock_outline, size: 18, color: Color(0xFFE3A84E)),
              SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'Build a Library', style: TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' with an architect to start research'),
                  ]),
                  style: TextStyle(color: Color(0xFFF2D9A8), fontSize: 13),
                ),
              ),
            ]),
          );
    final close = HudButton(
      icon: Icons.close,
      tooltip: HudStyle.withKey(context, 'Close', 'Esc'),
      size: HudStyle.touch,
      onPressed: () => Navigator.of(context).maybePop(),
    );
    const title = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.science, color: HudStyle.gold),
      SizedBox(width: 8),
      Text('Research', style: TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w700)),
    ]);
    if (compact) {
      // Title and close on one line, the eras as a strip to swipe.
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [title, const Spacer(), close]),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final t in tabs) Padding(padding: const EdgeInsets.only(right: 6), child: t),
            ]),
          ),
          const SizedBox(height: 8),
          status,
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(children: [
        title,
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(spacing: 6, runSpacing: 6, children: tabs),
              status,
            ],
          ),
        ),
        close,
      ]),
    );
  }

  Widget _eraTab(int era, {required bool selected, required bool open, required int done, required int total}) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() {
        _era = era;
        _selected = null;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? const Color(0x33E3C27E) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!open)
              const Padding(
                  padding: EdgeInsets.only(right: 4), child: Icon(Icons.lock, size: 14, color: HudStyle.muted)),
            Text(
              '${TechTree3D.eraNames[era]}  $done/$total',
              style: TextStyle(color: selected ? HudStyle.gold : HudStyle.text, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  // Graph --------------------------------------------------------------------

  Widget _graph(
      List<Technology> techs, TechLayout layout, GameState state, String me, PlayerResearch research, bool compact) {
    return InteractiveViewer(
      key: ValueKey('graph$compact'),
      transformationController: compact ? _phoneView : null,
      constrained: false,
      minScale: 0.4,
      maxScale: 2.0,
      boundaryMargin: const EdgeInsets.all(160),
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
            CustomPaint(
              size: layout.size,
              painter: _Lines(techs: techs, rects: layout.rects, completed: research.completed),
            ),
            for (final row in layout.rows)
              Positioned(
                left: 12,
                top: row.top,
                width: layout.label - (compact ? 12 : 16),
                height: row.height,
                child: compact
                    ? Tooltip(
                        message: TechTree3D.branchNames[row.branch]!,
                        child: _BranchLabel(
                            name: TechTree3D.branchNames[row.branch]!, icon: TechTree3D.iconOf(row.branch)),
                      )
                    : Row(
                        children: [
                          Icon(TechTree3D.iconOf(row.branch), size: 16, color: HudStyle.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              TechTree3D.branchNames[row.branch]!,
                              style: const TextStyle(color: HudStyle.muted, fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
              ),
            for (final t in techs)
              Positioned.fromRect(
                rect: layout.rects[t.id]!,
                child: _node(t, TechTree3D.statusOf(state, me, t), research,
                    noLibrary: !ResearchRules.hasLibrary(state, me)),
              ),
          ],
        ),
      ),
    );
  }

  /// What a locked tech still waits for: "Needs Tools", "Needs Tools +1".
  static String _needs(Technology t, PlayerResearch research) {
    final missing = [
      for (final r in t.requires)
        if (!research.completed.contains(r)) TechTree.standard.byId(r)?.name ?? r,
    ];
    if (missing.isEmpty) return 'Locked';
    return 'Needs ${missing.first}${missing.length > 1 ? ' +${missing.length - 1}' : ''}';
  }

  Widget _node(Technology t, TechStatus status, PlayerResearch research, {bool noLibrary = false}) {
    // Without a library nothing can be started: what would be open is
    // shown like the locked ones, with the reason.
    final waits = noLibrary && status == TechStatus.available;
    if (waits) status = TechStatus.locked;
    final color = TechTree3D.colorOf(status);
    final active = research.active.values.where((a) => a.techId == t.id).firstOrNull;
    final selected = _selected == t.id;
    final sub = switch (status) {
      TechStatus.researched => 'Researched',
      TechStatus.researching => '${active?.turnsLeft} rounds left',
      TechStatus.available => '${t.turns} rounds',
      TechStatus.locked => waits ? 'Needs a library' : _needs(t, research),
      TechStatus.soon => 'Not built yet',
    };
    final progress = active == null || t.turns <= 0 ? null : (1 - active.turnsLeft / t.turns).clamp(0.0, 1.0);
    final dim = status == TechStatus.locked || status == TechStatus.soon;
    return GestureDetector(
      onTap: () => setState(() => _selected = selected ? null : t.id),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: status == TechStatus.researched ? const Color(0xFF2A2618) : const Color(0xFF18212D),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? Colors.white : color, width: selected ? 2.5 : 1.5),
            boxShadow: [
              if (status == TechStatus.available || status == TechStatus.researching || selected)
                BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12),
            ],
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withValues(alpha: dim ? 0.12 : 0.22),
                        border: Border.all(color: color.withValues(alpha: 0.7)),
                      ),
                      child: Icon(
                        status == TechStatus.researched
                            ? Icons.check
                            : waits
                                ? Icons.lock_outline
                                : TechTree3D.iconOf(t.branch),
                        size: 18,
                        color: dim ? HudStyle.muted : color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            t.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: dim ? HudStyle.muted : HudStyle.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (progress != null)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 5,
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
    );
  }

  // Details ------------------------------------------------------------------

  /// On a phone: the technology in a few lines, so most of the tree stays in
  /// view: name, what it does, cost and time (and what is missing), then the
  /// button. A tap on the tree closes it.
  Widget _compactDetails(Technology t, GameState state, String me, PlayerResearch research, Color color, int turns,
      ResourcesCollection resources, String? blocker, List<Building> idle) {
    final tree = TechTree.standard;
    final missing = [for (final r in t.requires) if (!research.completed.contains(r)) tree.byId(r)?.name ?? r];
    return Padding(
      key: const ValueKey('techDetailsCompact'),
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(TechTree3D.iconOf(t.branch), color: color, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Text('${TechTree3D.eraNames[t.era]} · ${TechTree3D.branchNames[t.branch]}',
              style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Close details',
            style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
            onPressed: () => setState(() => _selected = null),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(t.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.3)),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final e in t.cost.entries)
            Row(mainAxisSize: MainAxisSize.min, children: [
              ResourceIcon(e.key, size: 15),
              const SizedBox(width: 3),
              Text(shortCost(e.value),
                  style: TextStyle(
                      color: resources.getAmount(e.key) >= e.value ? HudStyle.text : HudStyle.bad,
                      fontWeight: FontWeight.w600,
                      fontSize: 13)),
            ]),
          Text('⏳ $turns rounds', style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600, fontSize: 13)),
          if (missing.isNotEmpty)
            Text('Needs ${missing.join(', ')}', style: const TextStyle(color: HudStyle.bad, fontSize: 12.5))
          else if (blocker != null)
            Text(blocker.replaceAll(RegExp(r'\.$'), ''), style: const TextStyle(color: HudStyle.bad, fontSize: 12.5)),
        ]),
        if (blocker == null)
          for (final u in idle)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: HudStyle.gold,
                    foregroundColor: const Color(0xFF241A08),
                    minimumSize: const Size.fromHeight(HudStyle.touch),
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(idle.length == 1 ? 'Research' : 'Research at (${u.position.x}, ${u.position.y})'),
                  onPressed: () => ref.read(gameControllerProvider).startResearchAt(u.id, t.id),
                ),
              ),
            ),
      ]),
    );
  }

  Widget _details(Technology t, GameState state, String me, PlayerResearch research, bool wide) {
    final tree = TechTree.standard;
    final status = TechTree3D.statusOf(state, me, t);
    final turns = ResearchRules.turnsFor(state, me, t);
    final resources = state.getPlayerResources(me);
    final canPay = resources.hasEnoughMultiple(t.cost);
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final idle = state.buildings
        .where((b) => b.ownerID == me && b.type == BuildingType.university && !research.active.containsKey(b.id))
        .toList();

    String? blocker;
    if (status == TechStatus.researched) {
      blocker = 'Already researched.';
    } else if (status == TechStatus.researching) {
      blocker = 'Being researched.';
    } else if (status == TechStatus.soon) {
      blocker = 'Its effect is not built yet.';
    } else if (status == TechStatus.locked) {
      blocker = ResearchRules.eraUnlocked(state, me, t.era)
          ? 'Research the requirements first.'
          : 'This era opens when 60% of the previous era is researched, including its key '
              'technology (${tree.byId(TechTree.eraKeys[t.era - 1] ?? '')?.name ?? '-'}).';
    } else if (!hasLibrary) {
      blocker = 'Build a library first.';
    } else if (idle.isEmpty) {
      blocker = state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university)
          ? 'All universities are busy.'
          : 'Build a university first.';
    } else if (!canPay) {
      blocker = 'Not enough resources.';
    }

    final color = TechTree3D.colorOf(status);
    if (!wide) return _compactDetails(t, state, me, research, color, turns, resources, blocker, idle);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(TechTree3D.iconOf(t.branch), color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(t.name,
                    style: const TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              if (!wide)
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Close details',
                  onPressed: () => setState(() => _selected = null),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text('${TechTree3D.eraNames[t.era]} · ${TechTree3D.branchNames[t.branch]}',
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          const SizedBox(height: 10),
          Text(t.description, style: const TextStyle(color: HudStyle.text, height: 1.35)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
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
                    ),
                  ),
                ]),
              Text('⏳ $turns rounds', style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600)),
            ],
          ),
          if (t.requires.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('REQUIRES',
                style: TextStyle(color: HudStyle.gold, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 4),
            for (final r in t.requires)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Icon(
                      research.completed.contains(r) ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 14,
                      color: research.completed.contains(r) ? HudStyle.gold : HudStyle.muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(tree.byId(r)?.name ?? r, style: const TextStyle(color: HudStyle.text, fontSize: 13)),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          if (blocker != null)
            Text(blocker, style: const TextStyle(color: HudStyle.muted, fontStyle: FontStyle.italic))
          else
            for (final u in idle)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: HudStyle.gold,
                      foregroundColor: const Color(0xFF241A08),
                      minimumSize: const Size.fromHeight(HudStyle.touch),
                    ),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(idle.length == 1 ? 'Research' : 'Research at (${u.position.x}, ${u.position.y})'),
                    onPressed: () => ref.read(gameControllerProvider).startResearchAt(u.id, t.id),
                  ),
                ),
              ),
        ],
      ),
    );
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
  static const double nodeH = 60;
  static const double gapX = 56;
  static const double gapY = 12;
  static const double labelW = 130;
  static const double branchGap = 28;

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

  factory TechLayout.of(List<Technology> techs, {bool compact = false}) {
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

  _Lines({required this.techs, required this.rects, required this.completed});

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
      final to = rects[t.id]!;
      for (final r in t.requires) {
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
  bool shouldRepaint(covariant _Lines old) => old.completed != completed || old.techs != techs;
}

/// A branch's name on a phone: the icon with the name written upwards below
/// it, in the narrow column at the left (it costs no room). Where the band is
/// too short for the whole name, only the icon shows; the name is never cut.
class _BranchLabel extends StatelessWidget {
  final String name;
  final IconData icon;

  const _BranchLabel({required this.name, required this.icon});

  static const _style = TextStyle(
      color: Color(0xCCE3C27E), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1);

  @override
  Widget build(BuildContext context) {
    final iconOnly = Icon(icon, size: 20, color: HudStyle.muted);
    return LayoutBuilder(builder: (context, box) {
      final text = TextPainter(
        text: TextSpan(text: name.toUpperCase(), style: _style),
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
          child: Text(name.toUpperCase(), key: ValueKey('branch-$name'), maxLines: 1, softWrap: false, style: _style),
        ),
      ]);
    });
  }
}
