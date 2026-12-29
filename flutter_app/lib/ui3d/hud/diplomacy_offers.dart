// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/computer_players.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_sentences.dart';
import '../../utils/amounts.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'deal_builder.dart';
import 'diplomacy_3d.dart';
import 'diplomacy_details.dart';
import 'diplomacy_forecast.dart';
import 'hud_style.dart';

/// The "Offers" tab: every offer to you as a card with its own buttons, then
/// what you have offered yourself.
class DiplomacyOffersTab extends ConsumerWidget {
  final String me;
  final String Function(String) name;
  final OwnerColors colors;

  /// A row of "Sent by you" was tapped: show that country in the list.
  final ValueChanged<String> onOpenCountry;

  const DiplomacyOffersTab(
      {super.key, required this.me, required this.name, required this.colors, required this.onOpenCountry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameStateProvider);
    final offers = [for (final p in state.diplomacy.proposals) if (p.to == me) p];
    final sent = _sent(state);
    return ListView(
      key: const PageStorageKey('diplomacy-offers'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
      children: [
        if (offers.isEmpty) ...[
          Text(context.t('diplomacy:noOffersToYou'),
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          Text(context.t('diplomacy:noOffersHint'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
        ],
        for (final p in offers) _offer(context, ref, state, p),
        if (sent.isNotEmpty) ...[
          Diplomacy3D.heading(context.t('diplomacy:sentByYou', args: {'number': sent.length})),
          for (final s in sent) _sentRow(context, s),
          Text(context.t('diplomacy:waitsOneRound'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ],
      ],
    );
  }

  /// What I have offered: one entry for each offer. An alliance asks everybody of both groups: it is one offer to each
  /// group outside mine, and the others who must agree are named with it.
  List<({String other, ProposalKind kind, List<String> alsoAsked})> _sent(GameState state) {
    final mine = [
      for (final p in state.diplomacy.proposals)
        if (p.from == me && DiplomacyRules.negotiates(state, p.to)) p,
    ];
    final group = state.diplomacy.groupOf(me);
    final asked = [for (final p in mine) if (p.kind == ProposalKind.alliance) p.to];
    final own = [for (final id in asked) if (group.contains(id)) id];
    final outside = <List<String>>[];
    for (final id in asked) {
      if (group.contains(id) || outside.any((g) => g.contains(id))) continue;
      final theirs = state.diplomacy.groupOf(id);
      outside.add([for (final other in asked) if (theirs.contains(other)) other]);
    }
    return [
      for (final p in mine)
        if (p.kind != ProposalKind.alliance) (other: p.to, kind: p.kind, alsoAsked: const <String>[]),
      for (final g in outside) (other: g.first, kind: ProposalKind.alliance, alsoAsked: [...g.skip(1), ...own]),
    ];
  }

  Widget _sentRow(BuildContext context, ({String other, ProposalKind kind, List<String> alsoAsked}) s) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('sent-${s.other}-${s.kind.name}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => onOpenCountry(s.other),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  Diplomacy3D.avatar(name(s.other), colors.of(s.other, own: false)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name(s.other),
                          style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(context.t('diplomacy:youOffered', args: {'kind': s.kind.title}),
                          style: const TextStyle(color: HudStyle.gold, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      if (s.alsoAsked.isNotEmpty)
                        Text(context.t('diplomacy:mustAgree', args: {'names': s.alsoAsked.map(name).join(', ')}),
                            style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                      Text(context.t('diplomacy:answerEnd'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: HudStyle.muted),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _offer(BuildContext context, WidgetRef ref, GameState state, Proposal p) {
    final human = state.playerManager.isHumanPlayer(p.from);
    Widget button(Widget child) => Expanded(child: child);
    final outlined = OutlinedButton.styleFrom(
        minimumSize: const Size(0, HudStyle.touch),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        foregroundColor: HudStyle.text,
        side: const BorderSide(color: HudStyle.rim));
    Widget label(String key) => FittedBox(fit: BoxFit.scaleDown, child: Text(context.t(key)));
    return Container(
      key: ValueKey('offer-${p.from}-${p.kind.name}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HudStyle.gold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudStyle.gold),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Diplomacy3D.avatar(name(p.from), colors.of(p.from, own: false)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.t('diplomacy:offers', args: {'name': name(p.from), 'kind': p.kind.inSentence}),
                style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ]),
        if (p.terms != null || p.kind == ProposalKind.deal) _terms(context, ref, state, p),
        Padding(
          key: ValueKey('offer-meaning-${p.from}'),
          padding: const EdgeInsets.only(top: 8),
          child: Text(
              '${Diplomacy3D.offerMeaning(context, p.kind, allianceLimit: DiplomacyRules.allianceLimit(state))} ${context.t('diplomacy:expires')}',
              style: const TextStyle(color: HudStyle.text, fontSize: 13)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_offerContext(context, state, p.from), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        ),
        if (p.kind == ProposalKind.alliance)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                context.t('diplomacy:groupAgree', args: {'members': state.diplomacy.groupOf(p.from).map(name).join(', ')}),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        const SizedBox(height: 10),
        // Every button answers the offer of its own card: a player can have two offers open.
        Row(children: [
          button(FilledButton(
            key: ValueKey('offer-accept-${p.from}'),
            style: FilledButton.styleFrom(
                minimumSize: const Size(0, HudStyle.touch), padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => Diplomacy3D.send(
                context, ref, Respond(me, p.from, true, kind: p.kind), context.t('diplomacy:accepted')),
            child: label('diplomacy:accept'),
          )),
          if (!human) ...[
            const SizedBox(width: 8),
            button(OutlinedButton(
              key: ValueKey('offer-counter-${p.from}'),
              style: outlined,
              onPressed: () {
                // Counter: the offer is declined and the builder opens with its terms turned around.
                final terms = p.terms?.mirrored ?? const DealTerms();
                final kind = p.kind == ProposalKind.peace ? ProposalKind.peace : ProposalKind.deal;
                ref.read(gameControllerProvider).dispatch(Respond(me, p.from, false, kind: p.kind));
                DealBuilder.show(context, me: me, other: p.from, otherName: name(p.from), initial: terms, kind: kind);
              },
              child: label('diplomacy:counter'),
            )),
          ],
          const SizedBox(width: 8),
          button(OutlinedButton(
            key: ValueKey('offer-decline-${p.from}'),
            style: outlined,
            onPressed: () => Diplomacy3D.send(
                context, ref, Respond(me, p.from, false, kind: p.kind), context.t('diplomacy:declined')),
            child: label('diplomacy:decline'),
          )),
        ]),
      ]),
    );
  }

  /// An incoming offer with terms: what the player says, what it carries and what it is worth to you.
  Widget _terms(BuildContext context, WidgetRef ref, GameState state, Proposal p) {
    final t = p.terms ?? const DealTerms();
    final occasion = p.kind == ProposalKind.peace
        ? (t.hasPayment ? SayOccasion.tribute : SayOccasion.offerPeace)
        : SayOccasion.offerTrade;
    final voice = OfferForecast.voice(ref, state, p.from, occasion);
    // Worth to you in units: what they give minus what you give (payments once, trade over its whole time).
    final once = t.giveTotal - t.getTotal;
    final perRound = t.hasTrade ? (t.tradeGiveAmount - t.tradeGetAmount) * t.rounds : 0;
    String signedUnits(int v) => v > 0 ? '+$v' : (v < 0 ? '\u2212${-v}' : '0');
    return Padding(
      key: ValueKey('deal-offer-${p.from}'),
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (voice != null)
          Text('\u201c$voice\u201d',
              key: ValueKey('deal-offer-voice-${p.from}'),
              style: const TextStyle(color: HudStyle.text, fontSize: 14, fontStyle: FontStyle.italic)),
        for (final line in termsLines(t, giver: name(p.from), taker: 'you', context: context))
          Padding(padding: const EdgeInsets.only(top: 3), child: Text(line, style: const TextStyle(color: HudStyle.text, fontSize: 13))),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              '${context.t('diplomacy:worth', args: {'units': signedUnits(once + perRound)})}'
              '${t.hasTech ? context.t('diplomacy:worthTech') : t.sight || t.guarantee || t.passage ? context.t('diplomacy:worthSight') : ''}',
              key: ValueKey('deal-offer-worth-${p.from}'),
              style: TextStyle(
                  color: once + perRound >= 0 ? HudStyle.good : HudStyle.bad, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  /// Who is offering: "Computer: 127 points (you 378) · at war with nobody".
  String _offerContext(BuildContext context, GameState state, String from) {
    final wars = [
      for (final id in state.activePlayerIds)
        if (id != from && DiplomacyRules.atWar(state, from, id)) id == me ? context.t('offerWords:you') : name(id),
    ];
    return context.t('diplomacy:offerContext', args: {
      'name': name(from),
      'points': shortAmount(ScoreService.getPlayerPoints(state, from)),
      'you': shortAmount(ScoreService.getPlayerPoints(state, me)),
      'wars': wars.isEmpty ? context.t('diplomacy:nobody') : wars.join(', '),
    });
  }
}
