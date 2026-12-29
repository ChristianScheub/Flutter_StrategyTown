// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_sentences.dart';
import '../../utils/amounts.dart';
import '../../widgets/ai_level_label.dart';
import 'deal_builder.dart';
import 'diplomacy_3d.dart';
import 'diplomacy_details.dart';
import 'diplomacy_forecast.dart';
import 'hud_style.dart';
import 'rival_era.dart';
import 'tech_tree_3d.dart';
import '../../services/computer_players.dart';

/// The parts behind "More about …".
enum _About { era, deals, reasons, offers, history }

/// A country unfolded in the list: who it is, where you stand, what you can
/// offer or declare, and behind "More about …" the eras, the running deals
/// and the numbers behind its answers.
class DiplomacyCountryCard extends ConsumerStatefulWidget {
  final String me;
  final String other;
  final String Function(String) name;
  final Color color;
  final bool more;
  final VoidCallback onClose;
  final VoidCallback onMore;

  const DiplomacyCountryCard({
    super.key,
    required this.me,
    required this.other,
    required this.name,
    required this.color,
    required this.more,
    required this.onClose,
    required this.onMore,
  });

  @override
  ConsumerState<DiplomacyCountryCard> createState() => _DiplomacyCountryCardState();
}

class _DiplomacyCountryCardState extends ConsumerState<DiplomacyCountryCard> {
  _About _about = _About.era;

  /// From this width on the head of an open card has the status beside the name.
  static const double _wideHead = 420;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = widget.me, other = widget.other, name = widget.name, color = widget.color;
    final d = state.diplomacy;
    final r = d.relation(me, other);
    final left = state.diplomacy.alliesOf(me).contains(other) && DiplomacyRules.canLeaveEarly(state, me)
        ? 0 : DiplomacyRules.roundsLeft(state, me, other);
    // A side of a mission never answers: it is offered nothing, and an offer still lying there is not spoken of.
    final negotiates = DiplomacyRules.negotiates(state, other);
    final sent = d.proposals.where((p) => negotiates && p.from == me && p.to == other).map((p) => p.kind).toSet();
    final lock = r.status == DiplomaticStatus.peace && state.turn < r.lockUntil ? r.lockUntil - state.turn : 0;
    final cities = state.buildings.where((b) => b.ownerID == other && b.type == BuildingType.cityCenter).length;
    // Their army as far as the player's side has found it (6.2.2 rule 7).
    final concealed = StealthRules.concealedFrom(state, Vision.sideOf(state, me));
    final army = state.units.where((u) => u.ownerID == other && u.isCombatUnit && !concealed.contains(u.id)).length;
    final points = ScoreService.getPlayerPoints(state, other);
    final human = state.playerManager.isHumanPlayer(other);

    Widget action(String key, String label, IconData icon, VoidCallback? onPressed, {bool danger = false}) =>
        OutlinedButton.icon(
          key: ValueKey('$key-$other'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: danger ? HudStyle.bad : HudStyle.text,
            side: BorderSide(color: danger ? HudStyle.bad.withValues(alpha: 0.7) : HudStyle.rim),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: onPressed,
          icon: Icon(icon, size: 18),
          label: Text(label, textAlign: TextAlign.center),
        );

    Widget offer(ProposalKind kind, String key, IconData icon, String words, String done) => action(
        key,
        context.t(sent.contains(kind) ? done : words),
        icon,
        sent.contains(kind) ? null : () => Diplomacy3D.send(context, ref, Propose(me, other, kind), context.t(done)));

    final actions = <Widget>[
      if (negotiates && r.status == DiplomaticStatus.war)
        offer(ProposalKind.peace, 'offer-peace', Icons.spa_outlined, 'diplomacy:offerPeace', 'diplomacy:peaceOffered'),
      if (negotiates && r.status == DiplomaticStatus.peace)
        offer(ProposalKind.pact, 'offer-pact', Icons.handshake_outlined, 'diplomacy:offerPact', 'diplomacy:pactOffered'),
      if (negotiates &&
          (r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) &&
          !DiplomacyRules.allianceEndsGame(state, me, other))
        offer(ProposalKind.alliance, 'offer-alliance', Icons.shield_outlined, 'diplomacy:offerAlliance',
            'diplomacy:allianceOffered'),
      if (r.status == DiplomaticStatus.alliance)
        action(
            'leave-alliance',
            context.t('diplomacy:leaveAlliance'),
            Icons.logout,
            left == 0
                ? () => Diplomacy3D.send(context, ref, LeaveAlliance(me), context.t('diplomacy:leftAlliance'))
                : null),
      if (negotiates) action(
          'make-deal',
          r.status == DiplomaticStatus.war ? context.t('diplomacy:peaceWithPayment') : context.t('diplomacy:makeDeal'),
          Icons.swap_horiz,
          () => DealBuilder.show(context,
              me: me,
              other: other,
              otherName: name(other),
              kind: r.status == DiplomaticStatus.war ? ProposalKind.peace : ProposalKind.deal)),
      if (r.status == DiplomaticStatus.peace)
        action(
            'declare-war',
            context.t('diplomacy:declareWar'),
            Icons.gpp_maybe,
            lock == 0
                ? () async {
                    final yes = await Diplomacy3D.confirmWar(context, name(other),
                        withdrawn: sent.isNotEmpty,
                        facts: Diplomacy3D.warFacts(state, me, other),
                        nameOf: name,
                        outlook: Diplomacy3D.warOutlook(ref, state, me, other));
                    if (yes && context.mounted) {
                      Diplomacy3D.send(context, ref, DeclareWar(me, other),
                          context.t('diplomacy:warDeclaredOn', args: {'name': name(other)}));
                    }
                  }
                : null,
            danger: true),
    ];
    final deals = state.diplomacy.deals.where((x) => x.involves(me) && x.involves(other)).toList();

    // Where we stand, with dates: since when, until when.
    final notes = <String>[
      if (r.status == DiplomaticStatus.war) context.t('diplomacy:warSince', args: {'round': r.since}),
      if (left != null)
        r.status == DiplomaticStatus.pact
            ? context.t('diplomacy:pactUntil', count: left, args: {'round': r.since + Diplomacy.pactRounds})
            : left == 0
                ? context.t('diplomacy:allied', args: {'round': r.since})
                : context.t('diplomacy:alliedBinding', count: left, args: {'round': r.since}),
      if (lock > 0) context.t('diplomacy:peaceSince', count: lock, args: {'round': r.since}),
      if (sent.isNotEmpty)
        context.t('diplomacy:offered', args: {'kinds': sent.map((k) => k.title).join(', ')}),
    ];


    // Two buttons to a row.
    final rows = [
      for (var i = 0; i < actions.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: actions[i]),
              if (i + 1 < actions.length) ...[const SizedBox(width: 8), Expanded(child: actions[i + 1])],
            ]),
          ),
        ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HudStyle.gold),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          key: ValueKey('country-close-$other'),
          onTap: widget.onClose,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: LayoutBuilder(builder: (context, box) {
              // On a narrow card the status stands under the name too, so that the name has the width.
              final narrow = box.maxWidth < _wideHead;
              final pill = Diplomacy3D.statusPill(r.status,
                  label: r.status == DiplomaticStatus.pact ? context.t('diplomacy:pact') : null);
              return Row(children: [
              Diplomacy3D.avatar(name(other), color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name(other),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
                  // The marks stand under the name, beside the level: the name keeps the whole width.
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Icon(human ? Icons.person : Icons.computer, size: 15, color: HudStyle.muted),
                      if (d.traitors.contains(other))
                        Tooltip(
                            message: context.t('diplomacy:leftAllianceTip'),
                            child: const Icon(Icons.warning_amber, size: 16, color: HudStyle.bad)),
                      ?AiLevelLabel.chip(ref, state, other,
                          background: HudStyle.muted.withValues(alpha: 0.25), foreground: HudStyle.text),
                      if (narrow) pill,
                    ]),
                  ),
                ]),
              ),
              if (!narrow) pill,
              const Icon(Icons.expand_less, size: 20, color: HudStyle.muted),
              ]);
            }),
          ),
        ),
        if (!human && negotiates)
          Padding(
            key: ValueKey('opinion-bar-$other'),
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: ref.read(computerPlayersProvider).memoryOf(state, other).isNone
                ? Text(context.t('diplomacy:keepsNoOpinions'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
                : OpinionBar(DiplomacyOpinion.of(state, other, me,
                    memory: ref.read(computerPlayersProvider).memoryOf(state, other))),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
              context.t('diplomacy:pointsLine', args: {
                'points': shortAmount(points),
                'cities': context.t('diplomacy:cityCount', count: cities),
                'army': army,
              }),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(n, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        if (!negotiates)
          Padding(
            key: ValueKey('no-talks-$other'),
            padding: const EdgeInsets.only(top: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, size: 15, color: HudStyle.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(context.t('diplomacy:noTalksInMission'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              ),
            ]),
          ),
        // How the AI would answer each offer that can be made now.
        if (negotiates) for (final kind in [
          if (r.status == DiplomaticStatus.war) ProposalKind.peace,
          if (r.status == DiplomaticStatus.peace) ProposalKind.pact,
          if ((r.status == DiplomaticStatus.peace || r.status == DiplomaticStatus.pact) &&
              !DiplomacyRules.allianceEndsGame(state, me, other))
            ProposalKind.alliance,
        ])
          if (!sent.contains(kind))
            if (OfferForecast.of(ref, state, me, other, kind) case final f?)
              Padding(
                key: ValueKey('forecast-$other-${kind.name}'),
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(
                    switch (f.yes) { true => Icons.check_circle, false => Icons.cancel, null => Icons.help_outline },
                    size: 15,
                    color: switch (f.yes) { true => HudStyle.good, false => HudStyle.bad, null => HudStyle.muted },
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('${kind == ProposalKind.pact ? context.t('diplomacy:pact') : kind.title}: ${f.word} · ${f.why}',
                        style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
                  ),
                ]),
              ),
        ...rows,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: ValueKey('details-$other'),
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
            onPressed: widget.onMore,
            icon: Icon(widget.more ? Icons.expand_less : Icons.expand_more, size: 18),
            label: Text(context.t(widget.more ? 'diplomacy:lessAbout' : 'diplomacy:moreAbout', args: {'name': name(other)})),
          ),
        ),
        if (widget.more) ..._moreAbout(context, state, r.status, human, deals),
      ]),
    );
  }

  Widget _part(BuildContext context, {required Key key, required String label, required bool on, required _About part}) {
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: on ? const Color(0x33E3C27E) : const Color(0x14FFFFFF),
        shape: StadiumBorder(side: BorderSide(color: on ? HudStyle.gold : HudStyle.rim)),
        child: InkWell(
          key: key,
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _about = part),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HudStyle.touch),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                          color: on ? HudStyle.gold : HudStyle.text)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _moreAbout(
      BuildContext context, GameState state, DiplomaticStatus status, bool human, List<Deal> deals) {
    final me = widget.me, other = widget.other, name = widget.name;
    // A person answers for themselves: there is nothing to explain.
    final negotiates = DiplomacyRules.negotiates(state, other);
    final parts = [
      _About.era,
      _About.deals,
      if (!human) ...[if (negotiates) ...[_About.reasons, _About.offers], _About.history],
    ];
    final about = parts.contains(_about) ? _about : _About.era;
    String label(_About a) => context.t(switch (a) {
          _About.era => 'diplomacy:tabEra',
          _About.deals => 'diplomacy:tabDeals',
          _About.reasons => 'diplomacyDetails:tabReasons',
          _About.offers => 'diplomacyDetails:tabOffers',
          _About.history => 'diplomacyDetails:tabHistory',
        });
    return [
      // One row, whatever the width: the parts share it.
      Row(children: [
        for (final (i, a) in parts.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: _part(context, key: ValueKey('tab-$other-${a.name}'), label: a == _About.deals && deals.isNotEmpty ? '${label(a)} · ${deals.length}' : label(a), on: a == about, part: a)),
        ],
      ]),
      const SizedBox(height: 4),
      switch (about) {
        // Eras against yours, and what catching up saves (leads into the offer).
        _About.era => RivalEraBlock(
            state: state,
            me: me,
            other: other,
            otherName: name(other),
            canDeal: negotiates && status != DiplomaticStatus.war,
            onDeal: (id) =>
                DealBuilder.show(context, me: me, other: other, otherName: name(other), initial: DealTerms(techGet: id)),
            onTree: (id) => TechTree3D.show(context, focus: id),
          ),
        // Running deals, with their time left, and a way to end them (a small mark against you).
        _About.deals => deals.isEmpty
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.t('diplomacy:noDeals'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              )
            : Padding(
                key: ValueKey('running-deals-$other'),
                padding: const EdgeInsets.only(top: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final d in deals)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                          context.t('diplomacy:runningDeal', count: d.roundsLeft(state.turn), args: {
                            'terms': termsLines(d.terms,
                                    giver: d.a == me ? 'You' : name(d.a), taker: d.b == me ? 'you' : name(d.b), context: context)
                                .join('; '),
                          }),
                          style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                    ),
                  TextButton.icon(
                    key: ValueKey('end-deal-$other'),
                    style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                    onPressed: () => Diplomacy3D.send(context, ref, EndDeal(me, other), context.t('diplomacy:dealsEnded')),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(context.t('diplomacy:endDeals')),
                  ),
                ]),
              ),
        _ => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PlayerDetails(
                me: me,
                other: other,
                name: name,
                tab: switch (about) { _About.reasons => 0, _About.offers => 1, _ => 2 }),
          ),
      },
    ];
  }
}
