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

/// "-46" with its word and a bar from -100 to +100 (a1): how an AI stands to
/// you. [value] null: it keeps no opinions.
class OpinionBar extends StatelessWidget {
  final DiplomacyOpinion? opinion;

  const OpinionBar(this.opinion, {super.key});

  @override
  Widget build(BuildContext context) {
    final o = opinion;
    if (o == null) return const SizedBox.shrink();
    final v = o.value;
    final color = v <= -20 ? HudStyle.bad : (v >= 20 ? HudStyle.good : HudStyle.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Text('Opinion of you: ${o.word} ${signed(v)}',
              style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, c) => SizedBox(
            height: 10,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: const LinearGradient(colors: [Color(0xFFD9534F), Color(0xFFE0B04F), Color(0xFF5DB65D)]),
                ),
              ),
              Positioned(
                left: (v + 100) / 200 * (c.maxWidth - 4),
                top: -2,
                child: Container(width: 4, height: 14, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2))),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Words for what [t] carries, from the side of the one who proposes it:
/// [giver] gives, [taker] gets.
List<String> termsLines(DealTerms t, {String giver = 'You', String taker = 'they'}) {
  String bundle(Map<ResourceType, int> m) =>
      [for (final e in m.entries) if (e.value > 0) '${e.value} ${e.key.name}'].join(', ');
  return [
    if (t.give.values.any((v) => v > 0)) '$giver pay${giver == 'You' ? '' : 's'} ${bundle(t.give)} once',
    if (t.get.values.any((v) => v > 0)) '${_cap(taker)} pay${taker == 'they' ? '' : 's'} ${bundle(t.get)} once',
    if (t.hasTrade)
      'Every round for ${t.rounds} rounds: $giver give${giver == 'You' ? '' : 's'} ${t.tradeGiveAmount} ${t.tradeGive!.name}, '
          '$taker give${taker == 'they' ? '' : 's'} ${t.tradeGetAmount} ${t.tradeGet!.name}',
    if (t.techGive != null) '$giver give${giver == 'You' ? '' : 's'} the technology ${_techName(t.techGive!)}',
    if (t.techGet != null) '${_cap(taker)} give${taker == 'they' ? '' : 's'} the technology ${_techName(t.techGet!)}',
    if (t.sight) 'Both see what the other sees, for ${t.rounds} rounds',
    if (t.guarantee) 'Both keep their troops off the other\'s land, for ${t.rounds} rounds',
    if (t.passage) 'Both may cross the other\'s land, for ${t.rounds} rounds',
  ];
}

String _techName(String id) => TechTree.standard.byId(id)?.name ?? id;

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A sentence for an incident, from the point of view of [me].
String incidentText(Incident i, String me, String Function(String) name) {
  String who(String id) => id == me ? 'You' : name(id);
  String whom(String id) => id == me ? 'you' : name(id);
  final a = who(i.actor), v = whom(i.victim);
  return switch (i.kind) {
    IncidentKind.cityTaken => '$a took a city of $v',
    IncidentKind.warDeclared => '$a declared war on $v',
    IncidentKind.treatyBroken => '$a broke a peace treaty with $v',
    IncidentKind.allianceLeft => '$a left the alliance with $v',
    IncidentKind.peaceRefused => '$a refused peace from $v',
    IncidentKind.borderViolation => '$a broke a border agreement with $v',
    IncidentKind.borderTension => 'Troops at the border of $a and $v',
    IncidentKind.sharedWar => '$a and $v fought a common enemy',
    IncidentKind.peaceKept => '$a and $v kept the peace',
    IncidentKind.dealEnded => '$a ended a deal with $v early',
    IncidentKind.nuclearStrike => i.actor == i.victim
        ? '$a launched a nuclear warhead'
        : '$a hit $v with a nuclear strike',
    IncidentKind.chemicalAttack => '$a used chemical weapons against $v',
    IncidentKind.espionage => '$a spied on $v',
    IncidentKind.cyberAttack => '$a hacked the research of $v',
    IncidentKind.covertIntrusion => '$a was found on the land of $v without leave',
  };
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
    if (state.diplomacyDeep) {
      final memory = ref.read(gameStateProvider.notifier).aiProfileOf(other).diplomacyMemory;
      final o = DiplomacyOpinion.of(state, other, me, memory: memory);
      children.add(Padding(
        key: ValueKey('opinion-$other'),
        padding: const EdgeInsets.only(bottom: 10),
        child: memory.isNone
            ? const Text('This computer player keeps no grudges and no favours.',
                style: TextStyle(color: HudStyle.muted, fontSize: 12.5))
            : FactorTable(
                title: 'Why ${widget.name(other)} thinks so',
                factors: o.factors,
                result: '${signed(o.value)} \u2192 ${o.word}',
                resultColor: o.value <= -20 ? HudStyle.bad : (o.value >= 20 ? HudStyle.good : HudStyle.text),
              ),
      ));
    }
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
          'You offered ${p.kind.label.toLowerCase()} in round ${p.turn}${p.terms == null ? '' : ' (${termsLines(p.terms!, taker: widget.name(other)).join('; ')})'}; the answer comes at the end of the round.'
        else if (p.from == other && p.to == me)
          '${widget.name(other)} offered ${p.kind.label.toLowerCase()} in round ${p.turn}${p.terms == null ? '' : ' (${termsLines(p.terms!, giver: widget.name(other), taker: 'you').join('; ')})'}.',
    ];
    return _lines(lines, 'No open offers between you.');
  }

  Widget _history(GameState state) {
    final me = widget.me, other = widget.other;
    final d = state.diplomacy;
    final lines = <String>[];
    final r = d.relation(me, other);
    for (final deal in d.deals) {
      if (deal.involves(me) && deal.involves(other)) {
        lines.add('Deal since round ${deal.since}: ${termsLines(deal.terms, giver: deal.a == me ? 'You' : widget.name(deal.a), taker: deal.b == me ? 'you' : widget.name(deal.b)).join('; ')}.');
      }
    }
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
    if (state.diplomacyDeep) {
      // Newest first: what happened between the two of you and what the other did to the rest.
      final mine = [
        for (final i in d.incidents)
          if ((i.actor == me && i.victim == other) || (i.actor == other && i.victim == me)) i,
      ].reversed;
      for (final i in mine) {
        final left = i.kind.rounds - (state.turn - i.turn);
        lines.add('Round ${i.turn}: ${incidentText(i, me, widget.name)}'
            '${left > 0 ? ' (fades in $left ${left == 1 ? 'round' : 'rounds'})' : ''}.');
      }
      for (final i in d.incidents.reversed) {
        if (i.actor == other && i.victim != me && i.kind.repRounds > 0) {
          lines.add('Round ${i.turn}: ${incidentText(i, me, widget.name)} (others remember).');
        }
      }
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
