import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';
import '../utils/amounts.dart';

/// The research tree: one tree per era, columns are tiers, rows are branches,
/// lines connect a technology with what it needs. Tap a technology for its
/// details and to start researching it.
class ResearchScreen extends ConsumerStatefulWidget {
  const ResearchScreen({super.key});

  @override
  ConsumerState<ResearchScreen> createState() => _ResearchScreenState();
}

enum _Status { researched, researching, available, locked, soon }

class _ResearchScreenState extends ConsumerState<ResearchScreen> {
  static const double _nodeW = 176;
  static const double _nodeH = 70;
  static const double _gapX = 64;
  static const double _gapY = 14;
  static const double _labelW = 96;
  static const double _branchGap = 26;

  static final _eraNames = {for (final e in EraRules.eras) e.number: '${e.roman}  ${e.name}'};
  static const _branchNames = {
    TechBranch.economy: 'Economy',
    TechBranch.science: 'Science',
    TechBranch.land: 'Land military',
    TechBranch.defence: 'Defence',
    TechBranch.naval: 'Naval',
    TechBranch.air: 'Air',
  };

  int _era = 1;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final research = state.researchOf(me);
    final tree = TechTree.standard;
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final techs = tree.technologies.where((t) => t.era == _era).toList();
    final layout = _layout(techs);

    _Status statusOf(Technology t) {
      if (research.completed.contains(t.id)) return _Status.researched;
      if (research.active.values.any((a) => a.techId == t.id)) return _Status.researching;
      if (!t.implemented) return _Status.soon;
      if (t.requires.every(research.completed.contains) &&
          ResearchRules.eraUnlocked(state, me, t.era)) {
        return _Status.available;
      }
      return _Status.locked;
    }

    final selected = _selected == null ? null : tree.byId(_selected!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Research'),
        actions: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _header(state, me, hasLibrary),
          _eraTabs(tree, research),
          Expanded(
            child: InteractiveViewer(
              constrained: false,
              minScale: 0.5,
              maxScale: 2.0,
              boundaryMargin: const EdgeInsets.all(120),
              child: SizedBox(
                width: layout.size.width,
                height: layout.size.height,
                child: Stack(
                  children: [
                    CustomPaint(
                      size: layout.size,
                      painter: _LinePainter(
                        techs: techs,
                        rects: layout.rects,
                        completed: research.completed,
                      ),
                    ),
                    for (final row in layout.rows)
                      Positioned(
                        left: 8,
                        top: row.top,
                        width: _labelW - 12,
                        height: row.height,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _branchNames[row.branch]!,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    for (final t in techs)
                      Positioned.fromRect(
                        rect: layout.rects[t.id]!,
                        child: _node(t, statusOf(t), research),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (selected != null) _details(selected, statusOf(selected), state, me, research),
        ],
      ),
    );
  }

  // ---- header and tabs --------------------------------------------------------

  Widget _header(GameState state, String me, bool hasLibrary) {
    final unis = state.buildings
        .where((b) => b.ownerID == me && b.type == BuildingType.university)
        .length;
    final busy = state.researchOf(me).active.length;
    final libs = state.buildings
        .where((b) => b.ownerID == me && b.type == BuildingType.library)
        .length;
    return Container(
      width: double.infinity,
      color: hasLibrary ? Colors.green.shade50 : Colors.orange.shade50,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        hasLibrary
            ? '📚 Libraries: $libs of 3 (knowledge is lost only with the last one).  🎓 Universities: $unis ($busy researching).'
            : '📚 No library: build one with an architect to research. Without it all knowledge is lost.',
      ),
    );
  }

  Widget _eraTabs(TechTree tree, PlayerResearch research) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final era in [for (final i in EraRules.eras) i.number])
            ChoiceChip(
              avatar: ResearchRules.eraUnlocked(ref.read(gameStateProvider),
                      ref.read(gameStateProvider).currentPlayerId, era)
                  ? null
                  : const Icon(Icons.lock, size: 16),
              label: Text(
                '${_eraNames[era]}  '
                '(${tree.technologies.where((t) => t.era == era && research.completed.contains(t.id)).length}'
                '/${tree.technologies.where((t) => t.era == era).length})',
              ),
              selected: _era == era,
              onSelected: (_) => setState(() => _era = era),
            ),
          const SizedBox(width: 12),
          ..._legend(),
        ],
      ),
    );
  }

  List<Widget> _legend() {
    Widget dot(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ]);
    return [
      dot(_color(_Status.researched), 'researched'),
      dot(_color(_Status.researching), 'researching'),
      dot(_color(_Status.available), 'available'),
      dot(_color(_Status.locked), 'locked'),
      dot(_color(_Status.soon), 'not built yet'),
    ];
  }

  // ---- layout -----------------------------------------------------------------

  _Layout _layout(List<Technology> techs) {
    final ids = techs.map((t) => t.id).toSet();
    final tier = <String, int>{};
    int tierOf(Technology t) => tier.putIfAbsent(t.id, () {
          var m = -1;
          for (final r in t.requires.where(ids.contains)) {
            final dep = techs.firstWhere((x) => x.id == r);
            final d = tierOf(dep);
            if (d > m) m = d;
          }
          return m + 1;
        });
    for (final t in techs) {
      tierOf(t);
    }

    final branches = [for (final b in TechBranch.values) if (techs.any((t) => t.branch == b)) b];
    final rects = <String, Rect>{};
    final rows = <_Row>[];
    var y = 12.0;
    for (final branch in branches) {
      final inBranch = techs.where((t) => t.branch == branch).toList();
      final stack = <int, int>{}; // tier -> how many placed
      var maxStack = 1;
      for (final t in inBranch) {
        final n = stack[tier[t.id]!] ?? 0;
        stack[tier[t.id]!] = n + 1;
        if (n + 1 > maxStack) maxStack = n + 1;
      }
      final placed = <int, int>{};
      for (final t in inBranch) {
        final k = placed[tier[t.id]!] ?? 0;
        placed[tier[t.id]!] = k + 1;
        rects[t.id] = Rect.fromLTWH(
          _labelW + tier[t.id]! * (_nodeW + _gapX),
          y + k * (_nodeH + _gapY),
          _nodeW,
          _nodeH,
        );
      }
      final height = maxStack * _nodeH + (maxStack - 1) * _gapY;
      rows.add(_Row(branch, y, height));
      y += height + _branchGap;
    }
    final maxTier = tier.values.isEmpty ? 0 : tier.values.reduce((a, b) => a > b ? a : b);
    return _Layout(
      rects: rects,
      rows: rows,
      size: Size(_labelW + (maxTier + 1) * (_nodeW + _gapX), y + 12),
    );
  }

  // ---- nodes ------------------------------------------------------------------

  Color _color(_Status s) => switch (s) {
        _Status.researched => const Color(0xFF43A047),
        _Status.researching => const Color(0xFF1E88E5),
        _Status.available => const Color(0xFFFFB300),
        _Status.locked => const Color(0xFF9E9E9E),
        _Status.soon => const Color(0xFFBDBDBD),
      };

  Widget _node(Technology t, _Status status, PlayerResearch research) {
    final color = _color(status);
    final active = research.active.values.where((a) => a.techId == t.id).firstOrNull;
    final sub = switch (status) {
      _Status.researched => '✔ researched',
      _Status.researching => '${active?.turnsLeft} rounds left',
      _Status.available => '${t.turns} rounds',
      _Status.locked => 'locked',
      _Status.soon => 'not built yet',
    };
    final foreign = t.requires
        .map((r) => TechTree.standard.byId(r))
        .whereType<Technology>()
        .where((r) => r.era != t.era)
        .map((r) => r.name)
        .toList();
    final selected = _selected == t.id;
    return GestureDetector(
      onTap: () => setState(() => _selected = t.id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: status == _Status.researched
              ? color.withOpacity(0.18)
              : status == _Status.soon
                  ? Colors.grey.shade100
                  : Colors.white,
          border: Border.all(color: color, width: selected ? 4 : 2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: status == _Status.soon ? Colors.grey.shade600 : Colors.black87,
              ),
            ),
            Text(sub, style: TextStyle(fontSize: 12, color: color.withOpacity(0.95))),
            if (foreign.isNotEmpty)
              Text(
                'needs ${foreign.join(', ')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
          ],
        ),
      ),
    );
  }

  // ---- details and start ------------------------------------------------------

  Widget _details(Technology t, _Status status, GameState state, String me, PlayerResearch research) {
    final tree = TechTree.standard;
    final turns = ResearchRules.turnsFor(state, me, t);
    final resources = state.getPlayerResources(me);
    final costText = t.cost.entries.map((e) => '${shortCost(e.value)} ${_emoji(e.key)}').join('  ');
    final canPay = resources.hasEnoughMultiple(t.cost);
    final hasLibrary = ResearchRules.hasLibrary(state, me);
    final idle = state.buildings
        .where((b) =>
            b.ownerID == me &&
            b.type == BuildingType.university &&
            !research.active.containsKey(b.id))
        .toList();

    String? blocker;
    if (status == _Status.researched) {
      blocker = 'Already researched.';
    } else if (status == _Status.researching) {
      blocker = 'Being researched.';
    } else if (status == _Status.soon) {
      blocker = 'Its effect is not built yet.';
    } else if (status == _Status.locked) {
      blocker = ResearchRules.eraUnlocked(state, me, t.era)
          ? 'Research the requirements first.'
          : 'This era opens when 60% of the previous era is researched, including its key '
              'technology (${TechTree.standard.byId(TechTree.eraKeys[t.era - 1] ?? '')?.name ?? '-'}).';
    } else if (!hasLibrary) {
      blocker = 'Build a library first.';
    } else if (idle.isEmpty) {
      blocker = state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.university)
          ? 'All universities are busy.'
          : 'Build a university first.';
    } else if (!canPay) {
      blocker = 'Not enough resources.';
    }

    return Material(
      elevation: 8,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text('${_eraNames[t.era]}  ·  ${_branchNames[t.branch]}',
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
                  const SizedBox(height: 6),
                  Text(t.description),
                  const SizedBox(height: 6),
                  Text('Cost: ${costText.isEmpty ? '-' : costText}    Duration: $turns rounds'),
                  if (t.requires.isNotEmpty)
                    Text(
                      'Requires: ${t.requires.map((r) {
                        final done = research.completed.contains(r);
                        return '${done ? '✔' : '○'} ${tree.byId(r)?.name ?? r}';
                      }).join(',  ')}',
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (blocker != null)
                  Text(blocker, style: TextStyle(color: Colors.grey.shade700))
                else
                  for (final u in idle)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ElevatedButton.icon(
                        icon: const Text('🎓'),
                        label: Text(idle.length == 1
                            ? 'Research'
                            : 'Research at (${u.position.x}, ${u.position.y})'),
                        onPressed: () =>
                            ref.read(gameControllerProvider).startResearchAt(u.id, t.id),
                      ),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _emoji(ResourceType t) => switch (t) {
        ResourceType.wood => '🌲',
        ResourceType.stone => '🪨',
        ResourceType.iron => '⛏️',
        ResourceType.food => '🌾',
      };
}

class _Row {
  final TechBranch branch;
  final double top;
  final double height;
  const _Row(this.branch, this.top, this.height);
}

class _Layout {
  final Map<String, Rect> rects;
  final List<_Row> rows;
  final Size size;
  const _Layout({required this.rects, required this.rows, required this.size});
}

class _LinePainter extends CustomPainter {
  final List<Technology> techs;
  final Map<String, Rect> rects;
  final Set<String> completed;
  _LinePainter({required this.techs, required this.rects, required this.completed});

  @override
  void paint(Canvas canvas, Size size) {
    for (final t in techs) {
      final to = rects[t.id]!;
      for (final r in t.requires) {
        final from = rects[r];
        if (from == null) continue; // requirement is in another era
        final done = completed.contains(r);
        final paint = Paint()
          ..color = done ? const Color(0xFF43A047) : Colors.grey.shade400
          ..strokeWidth = done ? 3 : 2
          ..style = PaintingStyle.stroke;
        final a = Offset(from.right, from.center.dy);
        final b = Offset(to.left, to.center.dy);
        final mid = (a.dx + b.dx) / 2;
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.completed != completed || old.techs != techs;
}
