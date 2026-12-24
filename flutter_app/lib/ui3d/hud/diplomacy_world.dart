// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'diplomacy_3d.dart';
import 'diplomacy_details.dart' show signed;
import 'hud_style.dart';
import 'hud_window.dart';

/// The "World" tab: your reputation, how the others stand with each other,
/// who is remembered as a traitor and the rules.
class DiplomacyWorldTab extends ConsumerStatefulWidget {
  final String me;
  final List<String> others;
  final String Function(String) name;
  final OwnerColors colors;

  /// Where the focus goes when the search is left.
  final FocusNode windowFocus;

  const DiplomacyWorldTab(
      {super.key,
      required this.me,
      required this.others,
      required this.name,
      required this.colors,
      required this.windowFocus});

  /// How many pairs are listed before "Show all".
  static const shownPairs = 8;

  @override
  ConsumerState<DiplomacyWorldTab> createState() => _DiplomacyWorldTabState();
}

class _DiplomacyWorldTabState extends ConsumerState<DiplomacyWorldTab> {
  final _search = TextEditingController();
  bool _all = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final d = state.diplomacy;
    final others = widget.others;
    final name = widget.name;
    final pairs = [
      for (var i = 0; i < others.length; i++)
        for (var j = i + 1; j < others.length; j++)
          if (d.status(others[i], others[j]) != DiplomaticStatus.peace) (others[i], others[j]),
    ];
    final long = pairs.length > DiplomacyWorldTab.shownPairs;
    final query = _search.text.trim().toLowerCase();
    var shown = [
      for (final (a, b) in pairs)
        if (query.isEmpty || name(a).toLowerCase().contains(query) || name(b).toLowerCase().contains(query)) (a, b),
    ];
    if (long && !_all && query.isEmpty) shown = shown.sublist(0, DiplomacyWorldTab.shownPairs);

    return ListView(
      key: const PageStorageKey('diplomacy-world'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      children: [
        _reputation(context, state),
        // Only with two or more rivals (with one there is nothing between them).
        if (others.length >= 2) ...[
          Diplomacy3D.heading(pairs.isEmpty
              ? context.t('diplomacy:betweenOthers')
              : context.t('diplomacy:betweenCount', args: {'number': pairs.length})),
          if (pairs.isEmpty) Text(context.t('diplomacy:allAtPeace'), style: const TextStyle(color: HudStyle.muted)),
          if (long)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                key: const ValueKey('world-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => widget.windowFocus.requestFocus(),
                onTapOutside: (_) => widget.windowFocus.requestFocus(),
                style: const TextStyle(color: HudStyle.text, fontSize: 15),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xFF1D2736),
                  hintText: context.t('diplomacy:searchCountry'),
                  hintStyle: const TextStyle(color: HudStyle.muted),
                  prefixIcon: const Icon(Icons.search, color: HudStyle.muted, size: 20),
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.rim)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: HudStyle.gold)),
                ),
              ),
            ),
          Column(key: const ValueKey('betweenOthers'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (a, b) in shown) _pair(context, a, b, d.status(a, b)),
          ]),
          if (long && !_all && query.isEmpty)
            OutlinedButton(
              key: const ValueKey('world-show-all'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, HudStyle.touch),
                  foregroundColor: HudStyle.text,
                  side: const BorderSide(color: HudStyle.rim)),
              onPressed: () => setState(() => _all = true),
              child: Text(context.t('diplomacy:showAll', args: {'number': pairs.length})),
            ),
        ],
        if (d.traitors.isNotEmpty) ...[
          const SizedBox(height: 12),
          Diplomacy3D.banner(Icons.report_outlined, HudStyle.bad,
              context.t('diplomacy:traitors', args: {'names': d.traitors.map(name).join(', ')})),
        ],
        const SizedBox(height: 10),
        HudHelp(
          title: context.t('diplomacy:howItWorks'),
          text: context.t('diplomacy:rulesNote', args: {'limit': DiplomacyRules.allianceLimit(state)}),
        ),
      ],
    );
  }

  /// "Your reputation: trustworthy / -23".
  Widget _reputation(BuildContext context, GameState state) {
    final rep = DiplomacyOpinion.reputationOf(state, widget.me);
    final word = rep <= -30
        ? context.t('diplomacy:repDistrusted')
        : (rep < 0 ? context.t('diplomacy:repDoubtful') : context.t('diplomacy:repTrustworthy'));
    return Padding(
      key: const ValueKey('reputation'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(context.t('diplomacy:reputationLine', args: {'word': word, 'rep': signed(rep)}),
          style: TextStyle(color: rep < 0 ? HudStyle.bad : HudStyle.good, fontSize: 13)),
    );
  }

  Widget _pair(BuildContext context, String a, String b, DiplomaticStatus s) {
    Widget side(String id) => Flexible(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: widget.colors.of(id, own: false), shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Flexible(
                child: Text(widget.name(id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: HudStyle.text, fontSize: 13))),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      constraints: const BoxConstraints(minHeight: HudStyle.touch),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Expanded(
          child: Row(children: [
            side(a),
            const Text('  –  ', style: TextStyle(color: HudStyle.muted)),
            side(b),
          ]),
        ),
        const SizedBox(width: 6),
        Diplomacy3D.statusPill(s, label: s == DiplomaticStatus.pact ? context.t('diplomacy:pact') : null),
      ]),
    );
  }
}
