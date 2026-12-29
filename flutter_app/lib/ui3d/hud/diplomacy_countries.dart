// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_sentences.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'diplomacy_3d.dart';
import 'diplomacy_country_card.dart';
import 'diplomacy_details.dart' show signed;
import 'hud_style.dart';
import '../../services/computer_players.dart';

/// The "Countries" tab: every other player in a short row, grouped by where
/// you stand with them, with a search. A tap unfolds one of them in place.
class DiplomacyCountriesTab extends ConsumerStatefulWidget {
  final String me;
  final List<String> others;
  final String Function(String) name;
  final OwnerColors colors;

  /// The country that is unfolded, and whether "More about …" of it is shown.
  final String? open;
  final bool more;
  final ValueChanged<String> onToggle;
  final VoidCallback onMore;

  /// The folded groups (the window keeps them while the tabs change).
  final Set<DiplomaticStatus> folded;

  /// Where the focus goes when the search is left.
  final FocusNode windowFocus;

  const DiplomacyCountriesTab({
    super.key,
    required this.me,
    required this.others,
    required this.name,
    required this.colors,
    required this.open,
    required this.more,
    required this.onToggle,
    required this.onMore,
    required this.folded,
    required this.windowFocus,
  });

  @override
  ConsumerState<DiplomacyCountriesTab> createState() => _DiplomacyCountriesTabState();
}

class _DiplomacyCountriesTabState extends ConsumerState<DiplomacyCountriesTab> {
  /// The order of the groups.
  static const _groups = [DiplomaticStatus.war, DiplomaticStatus.alliance, DiplomaticStatus.pact, DiplomaticStatus.peace];

  final _search = TextEditingController();
  Set<DiplomaticStatus> get _folded => widget.folded;

  /// The unfolded card: it is scrolled into view when it opens and when it moves to another group.
  final _card = GlobalKey();
  (String, DiplomaticStatus)? _shown;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _search.clear();
    widget.windowFocus.requestFocus();
    setState(() {});
  }

  /// A row was tapped: the search closes and the country stands unfolded in its group. A row never folds: the one that
  /// is open already (a search result) is only scrolled to again.
  void _tap(String id) {
    if (_search.text.isNotEmpty) _clear();
    if (widget.open != id) {
      widget.onToggle(id);
    } else {
      setState(() => _shown = null);
    }
  }

  void _showCard(GameState state) {
    final open = widget.open;
    final now = open == null ? null : (open, state.diplomacy.status(widget.me, open));
    if (now == _shown) return;
    _shown = now;
    if (now == null) return;
    _folded.remove(now.$2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final card = _card.currentContext;
      if (card != null && card.mounted) {
        Scrollable.ensureVisible(card, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    _showCard(state);
    final query = _search.text.trim().toLowerCase();
    final found = [
      for (final id in widget.others)
        if (query.isEmpty || widget.name(id).toLowerCase().contains(query)) id,
    ];
    final cities = <String, int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.cityCenter) cities[b.ownerID] = (cities[b.ownerID] ?? 0) + 1;
    }

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: TextField(
          key: const ValueKey('diplomacy-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => widget.windowFocus.requestFocus(),
          onTapOutside: (_) => widget.windowFocus.requestFocus(),
          textInputAction: TextInputAction.search,
          style: const TextStyle(color: HudStyle.text, fontSize: 15),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: const Color(0xFF1D2736),
            hintText: context.t('diplomacy:searchCountry'),
            hintStyle: const TextStyle(color: HudStyle.muted),
            prefixIcon: const Icon(Icons.search, color: HudStyle.muted, size: 20),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('diplomacy-search-clear'),
                    tooltip: HudStyle.hoverTip(context, context.t('diplomacy:clearSearch')),
                    constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
                    icon: const Icon(Icons.close, color: HudStyle.muted, size: 20),
                    onPressed: _clear,
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.rim)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.gold)),
          ),
        ),
      ),
      Expanded(
        // Not a lazy list: the unfolded card must exist to be scrolled to, and there are at most a few dozen rows.
        child: SingleChildScrollView(
          key: const PageStorageKey('diplomacy-countries'),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.others.isEmpty)
              Text(context.t('diplomacy:nobodyLeft'), style: const TextStyle(color: HudStyle.muted))
            else if (found.isEmpty)
              _nothing(context)
            else ...[
              if (query.isNotEmpty)
                Text(context.t('diplomacy:found', args: {'found': found.length, 'total': widget.others.length}),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
              for (final status in _groups)
                ..._group(context, state, status, [
                  for (final id in found)
                    if (state.diplomacy.status(widget.me, id) == status) id,
                ], cities, searching: query.isNotEmpty),
            ],
          ]),
        ),
      ),
    ]);
  }

  Widget _nothing(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
        child: Column(children: [
          const Icon(Icons.search_off, color: HudStyle.muted, size: 34),
          const SizedBox(height: 8),
          Text(context.t('diplomacy:noMatch', args: {'query': _search.text.trim()}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          Text(context.t('diplomacy:searchedAll', count: widget.others.length),
              textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('diplomacy-search-reset'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _clear,
              child: Text(context.t('diplomacy:clearSearch')),
            ),
          ),
        ]),
      );

  List<Widget> _group(BuildContext context, GameState state, DiplomaticStatus status, List<String> ids,
      Map<String, int> cities,
      {required bool searching}) {
    // While searching only the groups with a match are shown, unfolded.
    if (searching && ids.isEmpty) return const [];
    final unfolded = ids.isNotEmpty && (searching || !_folded.contains(status));
    final title = context.t(switch (status) {
      DiplomaticStatus.war => 'diplomacy:groupWar',
      DiplomaticStatus.alliance => 'diplomacy:groupAlly',
      DiplomaticStatus.pact => 'diplomacy:groupPact',
      DiplomaticStatus.peace => 'diplomacy:groupPeace',
    });
    final color = Diplomacy3D.statusColor(status);
    return [
      InkWell(
        key: ValueKey('group-${status.name}'),
        onTap: ids.isEmpty || searching
            ? null
            : () => setState(() => unfolded ? _folded.add(status) : _folded.remove(status)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HudStyle.touch),
          child: Row(children: [
            Icon(unfolded ? Icons.expand_more : Icons.chevron_right, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  context.t('diplomacy:groupTitle', args: {'group': title, 'number': ids.length}).toUpperCase(),
                  style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            ),
          ]),
        ),
      ),
      if (unfolded)
        for (final id in ids)
          if (id == widget.open && !searching)
            Padding(
              key: _card,
              padding: const EdgeInsets.only(bottom: 6),
              child: DiplomacyCountryCard(
                key: ValueKey('country-card-$id'),
                me: widget.me,
                other: id,
                name: widget.name,
                color: widget.colors.of(id, own: false),
                more: widget.more,
                onClose: () => widget.onToggle(id),
                onMore: widget.onMore,
              ),
            )
          else
            _row(context, state, id, cities[id] ?? 0),
    ];
  }

  /// Name, the one line that matters for this relation, the status.
  Widget _row(BuildContext context, GameState state, String id, int cities) {
    final me = widget.me;
    final d = state.diplomacy;
    final r = d.relation(me, id);
    final left = d.alliesOf(me).contains(id) && DiplomacyRules.canLeaveEarly(state, me)
        ? 0
        : DiplomacyRules.roundsLeft(state, me, id);
    final human = state.playerManager.isHumanPlayer(id);
    final negotiates = DiplomacyRules.negotiates(state, id);
    final memory = human || !negotiates ? null : ref.read(computerPlayersProvider).memoryOf(state, id);
    String? opinion;
    if (memory != null && !memory.isNone) {
      final o = DiplomacyOpinion.of(state, id, me, memory: memory);
      opinion = '${opinionWord(o)} ${signed(o.value)}';
    }
    final line = [
      switch (r.status) {
        DiplomaticStatus.war => context.t('diplomacy:rowWarSince', args: {'round': r.since}),
        DiplomaticStatus.alliance => left == null || left == 0
            ? context.t('diplomacy:rowAllied')
            : context.t('diplomacy:rowBinding', count: left),
        DiplomaticStatus.pact =>
          left == null ? DiplomaticStatus.pact.title : context.t('diplomacy:rowPactLeft', count: left),
        DiplomaticStatus.peace =>
          [?opinion, context.t('diplomacy:cityCount', count: cities)].join(' · '),
      },
      for (final p in d.proposals)
        if (p.from == id && p.to == me) context.t('diplomacy:rowOffersYou', args: {'kind': p.kind.inSentence}),
      for (final p in d.proposals)
        if (negotiates && p.from == me && p.to == id) context.t('diplomacy:rowYouOffered', args: {'kind': p.kind.inSentence}),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('country-$id'),
          borderRadius: BorderRadius.circular(12),
          onTap: () => _tap(id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
              child: Row(children: [
                Diplomacy3D.avatar(widget.name(id), widget.colors.of(id, own: false), size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.name(id),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                  ]),
                ),
                const SizedBox(width: 6),
                Diplomacy3D.statusPill(r.status,
                    label: r.status == DiplomaticStatus.pact ? context.t('diplomacy:pact') : null),
                const Icon(Icons.chevron_right, size: 18, color: HudStyle.muted),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
