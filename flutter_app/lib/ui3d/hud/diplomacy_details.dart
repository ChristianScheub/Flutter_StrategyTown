import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'diplomacy_forecast.dart';
import 'hud_style.dart';

/// "+8", "-46" (a real minus sign), "+0": a factor as a signed whole number.
String signed(double v) {
  final n = v.round();
  return n < 0 ? '−${-n}' : '+$n';
}

Color _tint(double v) => v > 0.5 ? HudStyle.good : (v < -0.5 ? HudStyle.bad : HudStyle.muted);

/// The word for a result: "yes", "no", "just a yes" / "just a no" when the sum
/// is within [DiplomacyAnswer.closeCall] of the threshold.
String resultWord(DiplomacyAnswer a) {
  if (a.vetoed) return 'no';
  final close = (a.sum - DiplomacyAnswer.threshold).abs() < DiplomacyAnswer.closeCall;
  return a.yes ? (close ? 'just a yes' : 'yes') : (close ? 'just a no' : 'no');
}

/// A table of reasons: label with note, a signed number, then the sum and what
/// it comes to. Shared by the answer to an offer and by an AI's opinion.
class FactorTable extends StatelessWidget {
  final String title;
  final List<DiplomacyFactor> factors;
  final List<DiplomacyVeto> vetoes;

  /// The line under the table ("-6 -> just a no"), or null for none.
  final String? result;
  final Color? resultColor;
  final String? chance;

  const FactorTable({
    super.key,
    required this.title,
    required this.factors,
    this.vetoes = const [],
    this.result,
    this.resultColor,
    this.chance,
  });

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String? hint, String number, Color color, {Key? key}) => Padding(
          key: key,
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
                if (hint != null) Text(hint, style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
              ]),
            ),
            Text(number, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13.5)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x0DFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: HudStyle.rim),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title.toUpperCase(),
            style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        const SizedBox(height: 4),
        for (final v in vetoes) row('Hard reason: ${v.label}', v.hint, 'no', HudStyle.bad, key: const ValueKey('factor-veto')),
        for (final f in factors) row(f.label, f.hint, signed(f.value), _tint(f.value)),
        if (result != null) ...[
          const Divider(height: 10, color: HudStyle.rim),
          Row(children: [
            const Expanded(child: Text('Sum', style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700))),
            Text(result!,
                key: const ValueKey('factor-result'),
                style: TextStyle(color: resultColor ?? HudStyle.text, fontWeight: FontWeight.w800)),
          ]),
        ],
        if (chance != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Chance: $chance',
                key: const ValueKey('factor-chance'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
      ]),
    );
  }

  /// The table for an AI's answer to an offer.
  factory FactorTable.answer(String title, DiplomacyAnswer a) => FactorTable(
        title: title,
        factors: a.factors,
        vetoes: a.vetoes,
        result: a.vetoed ? 'a hard reason: no' : '${signed(a.sum)} → ${resultWord(a)}',
        resultColor: a.yes ? HudStyle.good : HudStyle.bad,
        chance: a.chance,
      );
}

/// The three tabs under a player in the diplomacy window: why an AI answers
/// as it does ("Reasons"), the offers between you ("Offers") and what has
/// happened between you ("History").
class PlayerDetails extends ConsumerStatefulWidget {
  final String me;
  final String other;
  final String Function(String) name;

  const PlayerDetails({super.key, required this.me, required this.other, required this.name});

  @override
  ConsumerState<PlayerDetails> createState() => _PlayerDetailsState();
}

class _PlayerDetailsState extends ConsumerState<PlayerDetails> {
  int _tab = 0;

  static const _tabs = ['Reasons', 'Offers', 'History'];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final other = widget.other;
    return Column(key: ValueKey('details-body-$other'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, children: [
        for (var i = 0; i < _tabs.length; i++)
          ChoiceChip(
            key: ValueKey('tab-$other-${_tabs[i].toLowerCase()}'),
            label: Text(_tabs[i]),
            selected: _tab == i,
            onSelected: (_) => setState(() => _tab = i),
          ),
      ]),
      const SizedBox(height: 8),
      switch (_tab) {
        0 => _reasons(state),
        1 => _offers(state),
        _ => _history(state),
      },
    ]);
  }

  Widget _reasons(GameState state) {
    final me = widget.me, other = widget.other;
    final r = state.diplomacy.relation(me, other);
    final kinds = [
      if (r.status == DiplomaticStatus.war) ProposalKind.peace,
      if (r.status == DiplomaticStatus.peace) ProposalKind.pact,
      if (r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) ProposalKind.alliance,
    ];
    if (state.playerManager.isHumanPlayer(other)) {
      return const Text('People answer for themselves.', style: TextStyle(color: HudStyle.muted, fontSize: 12.5));
    }
    final children = <Widget>[];
    for (final kind in kinds) {
      final f = OfferForecast.of(ref, state, me, other, kind);
      if (f == null) continue;
      final a = f.answer;
      if (a == null) {
        children.add(Text('${kind.label}: ${f.why}', style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)));
        continue;
      }
      children.add(Padding(
        key: ValueKey('factors-$other-${kind.name}'),
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FactorTable.answer('${widget.name(other)} on ${kind.label.toLowerCase()} (threshold: +0)', a),
          _help(state, kind),
        ]),
      ));
    }
    if (children.isEmpty) {
      return const Text('Nothing to offer in this state.', style: TextStyle(color: HudStyle.muted, fontSize: 12.5));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  /// "What would help?": the same calculation with what can be done today.
  Widget _help(GameState state, ProposalKind kind) {
    final helps = OfferForecast.help(ref, state, widget.me, widget.other, kind);
    final answer = OfferForecast.of(ref, state, widget.me, widget.other, kind)?.answer;
    if (answer == null || answer.yes) return const SizedBox.shrink();
    return Padding(
      key: ValueKey('help-${widget.other}-${kind.name}'),
      padding: const EdgeInsets.only(top: 6),
      child: helps.isEmpty
          ? const Text('What would help? Nothing you can do now changes this answer.',
              style: TextStyle(color: HudStyle.muted, fontSize: 12))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('WHAT WOULD HELP?',
                  style: TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
              for (final h in helps)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Expanded(
                      child: Text('${h.label} · ${h.hint}',
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                    ),
                    Text('${signed(h.delta)}${h.makesYes ? ' → yes' : ''}',
                        style: const TextStyle(color: HudStyle.good, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ]),
                ),
            ]),
    );
  }

  Widget _offers(GameState state) {
    final me = widget.me, other = widget.other;
    final d = state.diplomacy;
    final lines = [
      for (final p in d.proposals)
        if (p.from == me && p.to == other)
          'You offered ${p.kind.label.toLowerCase()} in round ${p.turn}; the answer comes at the end of the round.'
        else if (p.from == other && p.to == me)
          '${widget.name(other)} offered ${p.kind.label.toLowerCase()} in round ${p.turn}.',
    ];
    return _lines(lines, 'No open offers between you.');
  }

  Widget _history(GameState state) {
    final me = widget.me, other = widget.other;
    final d = state.diplomacy;
    final lines = <String>[];
    final r = d.relation(me, other);
    lines.add(switch (r.status) {
      DiplomaticStatus.war => 'War since round ${r.since}.',
      DiplomaticStatus.pact => 'Pact since round ${r.since}.',
      DiplomaticStatus.alliance => 'Allied since round ${r.since}.',
      DiplomaticStatus.peace =>
        r.since > 0 ? 'Peace since round ${r.since}.' : 'At peace from the start.',
    });
    for (final third in state.activePlayerIds) {
      if (third == other || third == me) continue;
      final t = d.relation(other, third);
      if (t.status == DiplomaticStatus.peace) continue;
      lines.add('${widget.name(other)} and ${widget.name(third)}: ${t.status.label.toLowerCase()} since round ${t.since}.');
    }
    if (d.traitors.contains(other)) lines.add('${widget.name(other)} left an alliance and is remembered for it.');
    if (d.traitors.contains(me)) lines.add('You left an alliance and are remembered for it.');
    return _lines(lines, 'Nothing has happened yet.');
  }

  Widget _lines(List<String> lines, String empty) => Column(
        key: ValueKey('details-lines-${widget.other}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lines.isEmpty) Text(empty, style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(l, style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
            ),
        ],
      );
}
