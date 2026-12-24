import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_sentences.dart';
import 'diplomacy_forecast.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';

/// The text for [key]: from the context when there is one, else English from the
/// translation file (the helpers below are also used without a widget, e.g. in tests).
String _tr(BuildContext? context, String key, {int? count, Map<String, Object> args = const {}}) => context != null
    ? context.t(key, count: count, args: args)
    : AppTexts.forLocale(const Locale('en')).t(key, count: count, variables: {...args});

/// "+8", "-46" (a real minus sign), "+0": a factor as a signed whole number.
String signed(double v) {
  final n = v.round();
  return n < 0 ? '−${-n}' : '+$n';
}

Color _tint(double v) => v > 0.5 ? HudStyle.good : (v < -0.5 ? HudStyle.bad : HudStyle.muted);

/// The word for a result: "yes", "no", "just a yes" / "just a no" when the sum
/// is within [DiplomacyAnswer.closeCall] of the threshold.
String resultWord(DiplomacyAnswer a, {BuildContext? context}) {
  if (a.vetoed) return _tr(context, 'diplomacyDetails:wordNo');
  final close = (a.sum - DiplomacyAnswer.threshold).abs() < DiplomacyAnswer.closeCall;
  return a.yes
      ? (close ? _tr(context, 'diplomacyDetails:wordJustYes') : _tr(context, 'diplomacyDetails:wordYes'))
      : (close ? _tr(context, 'diplomacyDetails:wordJustNo') : _tr(context, 'diplomacyDetails:wordNo'));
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
        for (final v in vetoes)
          row(_tr(context, 'diplomacyDetails:hardReason', args: {'label': sentence(v.labelRef, v.label)}), sentenceOrNull(v.hintRef, v.hint),
              _tr(context, 'diplomacyDetails:wordNo'), HudStyle.bad,
              key: const ValueKey('factor-veto')),
        for (final f in factors)
          row(sentence(f.labelRef, f.label), sentenceOrNull(f.hintRef, f.hint), signed(f.value), _tint(f.value)),
        if (result != null) ...[
          const Divider(height: 10, color: HudStyle.rim),
          Row(children: [
            Expanded(child: Text(_tr(context, 'diplomacyDetails:sum'), style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700))),
            Text(result!,
                key: const ValueKey('factor-result'),
                style: TextStyle(color: resultColor ?? HudStyle.text, fontWeight: FontWeight.w800)),
          ]),
        ],
        if (chance != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_tr(context, 'diplomacyDetails:chance', args: {'chance': chance!}),
                key: const ValueKey('factor-chance'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
      ]),
    );
  }

  /// The table for an AI's answer to an offer.
  factory FactorTable.answer(String title, DiplomacyAnswer a, {BuildContext? context}) => FactorTable(
        title: title,
        factors: a.factors,
        vetoes: a.vetoes,
        result: a.vetoed
            ? _tr(context, 'diplomacyDetails:hardNo')
            : _tr(context, 'diplomacyDetails:arrowResult', args: {'sum': signed(a.sum), 'word': resultWord(a, context: context)}),
        resultColor: a.yes ? HudStyle.good : HudStyle.bad,
        chance: chanceWord(a),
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
        Text(context.t('diplomacyDetails:opinionOf', args: {'word': opinionWord(o), 'value': signed(v)}),
            style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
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
List<String> termsLines(DealTerms t, {String giver = 'You', String taker = 'they', BuildContext? context}) {
  String bundle(Map<ResourceType, int> m) =>
      [for (final e in m.entries) if (e.value > 0) '${e.value} ${e.key.wordIn(context)}'].join(', ');
  // 'You' and 'they' are the sentinels for the speaker and the other side; the
  // sentence shape depends on them, the words shown come from the translations.
  final giverIsYou = giver == 'You';
  final takerIsThey = taker == 'they';
  final takerIsYou = taker == 'you';
  final giverWho = giverIsYou ? _tr(context, 'diplomacyDetails:you') : giver;
  final takerWho = takerIsYou ? _tr(context, 'diplomacyDetails:you') : _cap(taker);
  String t_(String key, {Map<String, Object> args = const {}}) => _tr(context, 'diplomacyDetails:$key', args: args);
  return [
    if (t.give.values.any((v) => v > 0))
      giverIsYou
          ? t_('termYouPay', args: {'bundle': bundle(t.give)})
          : t_('termNamePays', args: {'who': giverWho, 'bundle': bundle(t.give)}),
    if (t.get.values.any((v) => v > 0))
      takerIsThey
          ? t_('termTheyPay', args: {'bundle': bundle(t.get)})
          : takerIsYou
          ? t_('termYouPay', args: {'bundle': bundle(t.get)})
          : t_('termNamePays', args: {'who': takerWho, 'bundle': bundle(t.get)}),
    if (t.hasTrade)
      t_('tradeLine', args: {
        'rounds': t.rounds,
        'giveFrom': giverIsYou ? t_('termYouGive') : t_('termNameGives', args: {'who': giver}),
        'giveAmt': t.tradeGiveAmount,
        'giveRes': t.tradeGive!.wordIn(context),
        'getFrom': takerIsThey ? t_('termTheyGive') : takerIsYou ? t_('termYouGiveLower') : t_('termNameGives', args: {'who': taker}),
        'getAmt': t.tradeGetAmount,
        'getRes': t.tradeGet!.wordIn(context),
      }),
    if (t.techGive != null)
      giverIsYou
          ? t_('termYouGiveTech', args: {'tech': techNameIn(context, t.techGive!)})
          : t_('termNameGivesTech', args: {'who': giverWho, 'tech': techNameIn(context, t.techGive!)}),
    if (t.techGet != null)
      takerIsThey
          ? t_('termTheyGiveTech', args: {'tech': techNameIn(context, t.techGet!)})
          : takerIsYou
          ? t_('termYouGiveTech', args: {'tech': techNameIn(context, t.techGet!)})
          : t_('termNameGivesTech', args: {'who': takerWho, 'tech': techNameIn(context, t.techGet!)}),
    if (t.sight) t_('termSight', args: {'rounds': t.rounds}),
    if (t.guarantee) t_('termGuarantee', args: {'rounds': t.rounds}),
    if (t.passage) t_('termPassage', args: {'rounds': t.rounds}),
  ];
}


String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A sentence for an incident, from the point of view of [me].
String incidentText(Incident i, String me, String Function(String) name, {BuildContext? context}) {
  String who(String id) => id == me ? _tr(context, 'diplomacyDetails:you') : name(id);
  String whom(String id) => id == me ? _tr(context, 'diplomacyDetails:youLower') : name(id);
  final a = who(i.actor), v = whom(i.victim);
  String s(String key) => _tr(context, 'diplomacyDetails:$key', args: {'actor': a, 'victim': v});
  return switch (i.kind) {
    IncidentKind.cityTaken => s('incidentCityTaken'),
    IncidentKind.warDeclared => s('incidentWarDeclared'),
    IncidentKind.treatyBroken => s('incidentTreatyBroken'),
    IncidentKind.allianceLeft => s('incidentAllianceLeft'),
    IncidentKind.peaceRefused => s('incidentPeaceRefused'),
    IncidentKind.borderViolation => s('incidentBorderViolation'),
    IncidentKind.borderTension => s('incidentBorderTension'),
    IncidentKind.sharedWar => s('incidentSharedWar'),
    IncidentKind.peaceKept => s('incidentPeaceKept'),
    IncidentKind.dealEnded => s('incidentDealEnded'),
    IncidentKind.nuclearStrike => i.actor == i.victim ? s('incidentNuclearSelf') : s('incidentNuclearStrike'),
    IncidentKind.chemicalAttack => s('incidentChemical'),
    IncidentKind.espionage => s('incidentEspionage'),
    IncidentKind.cyberAttack => s('incidentCyber'),
    IncidentKind.covertIntrusion => s('incidentCovert'),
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

  // The keys stay English; the labels are translated.
  static const _tabs = ['Reasons', 'Offers', 'History'];
  static const _tabKeys = ['tabReasons', 'tabOffers', 'tabHistory'];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final other = widget.other;
    return Column(key: ValueKey('details-body-$other'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, children: [
        for (var i = 0; i < _tabs.length; i++)
          ChoiceChip(
            key: ValueKey('tab-$other-${_tabs[i].toLowerCase()}'),
            label: Text(context.t('diplomacyDetails:${_tabKeys[i]}')),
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
      return Text(context.t('diplomacyDetails:peopleOwn'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5));
    }
    final children = <Widget>[];
    final memory = ref.read(gameStateProvider.notifier).aiProfileOf(other).diplomacyMemory;
    final o = DiplomacyOpinion.of(state, other, me, memory: memory);
    children.add(Padding(
      key: ValueKey('opinion-$other'),
      padding: const EdgeInsets.only(bottom: 10),
      child: memory.isNone
          ? Text(context.t('diplomacyDetails:noGrudges'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
          : FactorTable(
              title: context.t('diplomacyDetails:whyThinks', args: {'name': widget.name(other)}),
              factors: o.factors,
              result: context.t('diplomacyDetails:arrowResult', args: {'sum': signed(o.value), 'word': opinionWord(o)}),
              resultColor: o.value <= -20 ? HudStyle.bad : (o.value >= 20 ? HudStyle.good : HudStyle.text),
            ),
    ));
    for (final kind in kinds) {
      final f = OfferForecast.of(ref, state, me, other, kind);
      if (f == null) continue;
      final a = f.answer;
      if (a == null) {
        children.add(Text(context.t('diplomacyDetails:kindWhy', args: {'kind': kind.title, 'why': f.why}),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)));
        continue;
      }
      children.add(Padding(
        key: ValueKey('factors-$other-${kind.name}'),
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FactorTable.answer(
              context.t('diplomacyDetails:onKind', args: {'name': widget.name(other), 'kind': kind.inSentence}), a,
              context: context),
          _help(state, kind),
        ]),
      ));
    }
    if (children.isEmpty) {
      return Text(context.t('diplomacyDetails:nothingToOffer'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5));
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
          ? Text(context.t('diplomacyDetails:helpNone'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('diplomacyDetails:whatWouldHelp'),
                  style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
              for (final h in helps)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Expanded(
                      child: Text(context.t('diplomacyDetails:helpLine', args: {'label': h.label, 'hint': h.hint}),
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                    ),
                    Text('${signed(h.delta)}${h.makesYes ? context.t('diplomacyDetails:arrowYes') : ''}',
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
          context.t('diplomacyDetails:youOffered', args: {
            'kind': p.kind.inSentence,
            'turn': p.turn,
            'terms': p.terms == null
                ? ''
                : context.t('diplomacyDetails:termsIn', args: {'terms': termsLines(p.terms!, taker: widget.name(other), context: context).join('; ')}),
          })
        else if (p.from == other && p.to == me)
          context.t('diplomacyDetails:offeredBy', args: {
            'name': widget.name(other),
            'kind': p.kind.inSentence,
            'turn': p.turn,
            'terms': p.terms == null
                ? ''
                : context.t('diplomacyDetails:termsIn',
                    args: {'terms': termsLines(p.terms!, giver: widget.name(other), taker: 'you', context: context).join('; ')}),
          }),
    ];
    return _lines(lines, context.t('diplomacyDetails:noOffers'));
  }

  Widget _history(GameState state) {
    final me = widget.me, other = widget.other;
    final d = state.diplomacy;
    final lines = <String>[];
    final r = d.relation(me, other);
    for (final deal in d.deals) {
      if (deal.involves(me) && deal.involves(other)) {
        lines.add(context.t('diplomacyDetails:dealSince', args: {
          'round': deal.since,
          'terms': termsLines(deal.terms,
                  giver: deal.a == me ? 'You' : widget.name(deal.a),
                  taker: deal.b == me ? 'you' : widget.name(deal.b),
                  context: context)
              .join('; '),
        }));
      }
    }
    lines.add(switch (r.status) {
      DiplomaticStatus.war => context.t('diplomacyDetails:warSince', args: {'round': r.since}),
      DiplomaticStatus.pact => context.t('diplomacyDetails:pactSince', args: {'round': r.since}),
      DiplomaticStatus.alliance => context.t('diplomacyDetails:alliedSince', args: {'round': r.since}),
      DiplomaticStatus.peace => r.since > 0
          ? context.t('diplomacyDetails:peaceSince', args: {'round': r.since})
          : context.t('diplomacyDetails:peaceFromStart'),
    });
    for (final third in state.activePlayerIds) {
      if (third == other || third == me) continue;
      final t = d.relation(other, third);
      if (t.status == DiplomaticStatus.peace) continue;
      lines.add(context.t('diplomacyDetails:thirdRelation', args: {
        'a': widget.name(other),
        'b': widget.name(third),
        'status': t.status.inSentence,
        'round': t.since,
      }));
    }
    // Newest first: what happened between the two of you and what the other did to the rest.
    final mine = [
      for (final i in d.incidents)
        if ((i.actor == me && i.victim == other) || (i.actor == other && i.victim == me)) i,
    ].reversed;
    for (final i in mine) {
      final left = i.kind.rounds - (state.turn - i.turn);
      final text = incidentText(i, me, widget.name, context: context);
      lines.add(context.t('diplomacyDetails:roundLine', args: {
        'round': i.turn,
        'text': left > 0 ? text + context.t('diplomacyDetails:fades', count: left, args: {'count': left}) : text,
      }));
    }
    for (final i in d.incidents.reversed) {
      if (i.actor == other && i.victim != me && i.kind.repRounds > 0) {
        lines.add(context.t('diplomacyDetails:othersRemember', args: {
          'round': i.turn,
          'text': incidentText(i, me, widget.name, context: context),
        }));
      }
    }
    if (d.traitors.contains(other)) {
      lines.add(context.t('diplomacyDetails:traitorOther', args: {'name': widget.name(other)}));
    }
    if (d.traitors.contains(me)) lines.add(context.t('diplomacyDetails:traitorYou'));
    return _lines(lines, context.t('diplomacyDetails:nothingYet'));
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
