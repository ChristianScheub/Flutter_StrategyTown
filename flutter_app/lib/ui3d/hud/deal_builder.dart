import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../services/computer_players.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import 'deal_tech.dart';
import 'diplomacy_details.dart';
import 'diplomacy_forecast.dart';
import 'era_view.dart';
import 'hud_style.dart';
import '../../l10n/engine_texts.dart';

/// "Make a deal": what you give and what you get, for how
/// long, and what the other player would answer, with the numbers behind it.
/// With a war on, only a payment can go with the peace offer.
class DealBuilder extends ConsumerStatefulWidget {
  final String me;
  final String other;
  final String otherName;

  /// What the builder starts with (a counter offer starts from the other's terms).
  final DealTerms initial;

  /// Peace with a payment (at war) or a deal (otherwise).
  final ProposalKind kind;

  const DealBuilder({
    super.key,
    required this.me,
    required this.other,
    required this.otherName,
    this.initial = const DealTerms(),
    this.kind = ProposalKind.deal,
  });

  static Future<void> show(BuildContext context,
      {required String me,
      required String other,
      required String otherName,
      DealTerms initial = const DealTerms(),
      ProposalKind kind = ProposalKind.deal}) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final size = MediaQuery.sizeOf(dialogContext);
        // A phone held sideways gets (nearly) the whole window: the terms
        // stand on the left, the answer on the right.
        return HudStyle.themed(
          dialogContext,
          Dialog(
            backgroundColor: HudStyle.panelSolid,
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: size.width >= 700 ? 860 : 560, maxHeight: 760),
              child: DealBuilder(me: me, other: other, otherName: otherName, initial: initial, kind: kind),
            ),
          ),
        );
      },
    );
  }

  @override
  ConsumerState<DealBuilder> createState() => _DealBuilderState();
}

class _DealBuilderState extends ConsumerState<DealBuilder> {
  late ResourceType _giveType, _getType, _tradeGive, _tradeGet;
  late int _give, _get, _tradeGiveAmount, _tradeGetAmount, _rounds;
  late bool _trade, _sight, _guarantee, _passage;

  /// The technology I give or take (one per deal at most).
  String? _techGive, _techGet;

  /// A payment is suggested once when the builder opens with a technology to
  /// take and nothing else (the catch-up chip): what tips their answer to yes.
  bool _suggested = false;

  @override
  void initState() {
    super.initState();
    final t = widget.initial;
    _giveType = t.give.entries.where((e) => e.value > 0).firstOrNull?.key ?? ResourceType.iron;
    _getType = t.get.entries.where((e) => e.value > 0).firstOrNull?.key ?? ResourceType.iron;
    _give = t.give[_giveType] ?? 0;
    _get = t.get[_getType] ?? 0;
    _trade = t.hasTrade;
    _tradeGive = t.tradeGive ?? ResourceType.wood;
    _tradeGet = t.tradeGet ?? ResourceType.food;
    _tradeGiveAmount = t.hasTrade ? t.tradeGiveAmount : 5;
    _tradeGetAmount = t.hasTrade ? t.tradeGetAmount : 5;
    _sight = t.sight;
    _guarantee = t.guarantee;
    _passage = t.passage;
    _rounds = t.rounds >= DealRules.minRounds ? t.rounds : 10;
    _techGive = t.techGive;
    _techGet = t.techGet;
  }

  bool get _atWar => widget.kind == ProposalKind.peace;

  /// Whether a running deal with them holds what [terms] cannot run beside (a passage and a border guarantee exclude each other).
  bool _excludesRunning(GameState state, DealTerms terms) => state.diplomacy.deals.any((d) =>
      d.involves(widget.me) &&
      d.involves(widget.other) &&
      ((terms.passage && d.terms.guarantee) || (terms.guarantee && d.terms.passage)));

  /// A step that gets from 0 to [cap] in about thirty taps (at least 10).
  static int _step(int cap) => cap <= 600 ? 10 : ((cap / 30) / 10).round() * 10;

  Widget _limit(String key, String text) =>
      Text(text, key: ValueKey(key), style: const TextStyle(color: HudStyle.muted, fontSize: 12));

  DealTerms get _terms {
    final lasts = !_atWar && (_trade || _sight || _guarantee || _passage);
    var t = DealTerms(
      give: _give > 0 ? {_giveType: _give} : const {},
      get: _get > 0 ? {_getType: _get} : const {},
      sight: !_atWar && _sight,
      guarantee: !_atWar && _guarantee,
      passage: !_atWar && _passage,
      rounds: !lasts ? 0 : (_passage ? DealRules.passageRounds : _rounds),
      techGive: _atWar ? null : _techGive,
      techGet: _atWar ? null : _techGet,
    );
    if (!_atWar && _trade) t = t.withTrade(_tradeGive, _tradeGiveAmount, _tradeGet, _tradeGetAmount);
    return t;
  }

  /// A round button of 44 x 44 (the circle is smaller, the area is not).
  Widget _stepButton(String key, IconData icon, VoidCallback? onPressed, String tip) => IconButton(
        key: ValueKey(key),
        tooltip: tip,
        onPressed: onPressed,
        icon: Icon(icon, size: 28),
        style: IconButton.styleFrom(
          minimumSize: const Size.square(HudStyle.touch),
          fixedSize: const Size.square(HudStyle.touch),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: EdgeInsets.zero,
        ),
      );

  Widget _stepper(String key, int value, int step, int max, ValueChanged<int> onChanged, {int min = 0}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton('$key-minus', Icons.remove_circle_outline, value > min ? () => setState(() => onChanged((value - step).clamp(min, max))) : null, context.t('dealBuilder:less')),
          SizedBox(
              width: 52,
              child: Text('$value',
                  key: ValueKey('$key-value'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w700))),
          _stepButton('$key-plus', Icons.add_circle_outline, value < max ? () => setState(() => onChanged((value + step).clamp(min, max))) : null, context.t('dealBuilder:more')),
        ],
      );

  Widget _type(String key, ResourceType value, ValueChanged<ResourceType> onChanged) => DropdownButton<ResourceType>(
        key: ValueKey(key),
        value: value,
        dropdownColor: HudStyle.panelSolid,
        itemHeight: 48,
        items: [for (final t in ResourceType.values) DropdownMenuItem(value: t, child: Text(t.wordIn(context)))],
        onChanged: (t) => setState(() => onChanged(t ?? value)),
      );

  Widget _row(String label, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
          SizedBox(width: 76, child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
          ...children,
        ]),
      );

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text(t.toUpperCase(),
            style: const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
      );

  /// A quick pick: a chip at least 44 high.
  Widget _quick(String key, String label, VoidCallback? onTap, {bool on = false}) => ActionChip(
        key: ValueKey(key),
        label: Text(label, style: TextStyle(color: on ? HudStyle.gold : HudStyle.text, fontWeight: FontWeight.w700, fontSize: 14)),
        onPressed: onTap,
        side: BorderSide(color: on ? HudStyle.gold : HudStyle.rim),
        backgroundColor: Colors.transparent,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        labelPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      );

  String _nameOf(String id) => id == widget.me ? context.t('dealBuilder:you') : widget.otherName;

  Future<void> _pickTech(GameState state, {required bool give}) async {
    final pick = await TechPicker.show(context,
        state: state,
        me: widget.me,
        other: widget.other,
        otherName: widget.otherName,
        give: give,
        initial: give ? _techGive : _techGet);
    if (pick == null || !mounted) return;
    setState(() {
      // One technology per deal: choosing one side empties the other.
      if (give) {
        _techGive = pick.id;
        if (pick.id != null) {
          _techGet = null;
          _passage = false;
        }
      } else {
        _techGet = pick.id;
        if (pick.id != null) {
          _techGive = null;
          _passage = false;
        }
      }
    });
  }

  Widget _techBlock(GameState state, {required bool give}) {
    final id = give ? _techGive : _techGet;
    final other = give ? _techGet : _techGive;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: DealTechRow(
        key: ValueKey(give ? 'deal-tech-give' : 'deal-tech-take'),
        label: give ? context.t('dealBuilder:giveTech') : context.t('dealBuilder:takeTech'),
        techId: id,
        hint: other != null
            ? context.t('dealBuilder:onePerDeal')
            : (give ? context.t('dealBuilder:tapToGive') : context.t('dealBuilder:tapToTake')),
        onTap: () => _pickTech(state, give: give),
      ),
    );
  }

  /// The payment rows, shared by "You give" and "You get".
  Widget _payment(bool give, int cap, GameState state) {
    final type = give ? _giveType : _getType;
    final amount = give ? _give : _get;
    final k = give ? 'give' : 'get';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _row(context.t('dealBuilder:payment'), [
        _type('$k-type', type, (t) => give ? _giveType = t : _getType = t),
        _stepper(k, amount, _step(cap), cap, (v) => give ? _give = v : _get = v),
      ]),
      _limit('$k-limit', context.t('dealBuilder:limitAtOnce', args: {'cap': cap, 'resource': type.wordIn(context)})),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    // The caps follow the stores: the larger of a fixed value and a share of
    // what the giver holds (payments) or earns each round (trade).
    final giveCap = DealRules.paymentCap(state, widget.me, _giveType);
    final getCap = DealRules.paymentCap(state, widget.other, _getType);
    final tradeGiveCap = DealRules.tradeCap(state, widget.me, _tradeGive);
    final tradeGetCap = DealRules.tradeCap(state, widget.other, _tradeGet);
    final terms = _terms;
    final err = terms.isEmpty ? ActionError.diplomacyInvalid : DealRules.check(state, widget.me, widget.other, widget.kind, terms);
    final techReason = terms.hasTech ? TechTradeText.reason(state, widget.me, widget.other, terms, _nameOf, context: context) : null;
    final wait = terms.hasTech ? TechTradeText.waitRounds(state, widget.me, widget.other, terms) : null;
    final forecast = err == null ? OfferForecast.of(ref, state, widget.me, widget.other, widget.kind, terms: terms) : null;
    final answer = forecast?.answer;
    final help = err == null && answer != null && !answer.yes
        ? OfferForecast.help(ref, state, widget.me, widget.other, widget.kind, terms: terms)
        : const <ForecastHelp>[];
    final voice = answer == null
        ? null
        : OfferForecast.voice(ref, state, widget.other, answer.yes ? SayOccasion.thanks : SayOccasion.refuse);
    final windowLeft = _atWar ? 0 : TechTradeRules.windowLeft(state, widget.me, widget.other);
    if (!_suggested) {
      _suggested = true;
      final t = widget.initial;
      if (t.techGet != null && !t.hasPayment && !t.lasts && t.techGive == null && err == null && answer != null && !answer.yes) {
        final units = answer.paymentUnits;
        final stock = state.getPlayerResources(widget.me);
        var type = ResourceType.values.first;
        for (final r in ResourceType.values) {
          if (stock.getAmount(r) > stock.getAmount(type)) type = r;
        }
        if (units != null && units <= DealRules.paymentCap(state, widget.me, type) && stock.getAmount(type) >= units) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _giveType = type;
                _give = units;
              });
            }
          });
        }
      }
    }
    // What the technology saves: the research time with and without it known.
    String? gain;
    if (terms.techGet != null && TechTree.standard.byId(terms.techGet!) != null && techReason == null) {
      final tech = TechTree.standard.byId(terms.techGet!)!;
      gain = context.t('dealBuilder:gain', args: {'tech': tech.nameIn(context), 'rounds': '${EraView.timeOf(state, widget.me, tech).now}'});
    }

    final terms1 = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(context.t('dealBuilder:youGive')),
      if (!_atWar) _techBlock(state, give: true),
      _payment(true, giveCap, state),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 4, children: [
        _quick('deal-quick-100', '+100', _give + 100 <= giveCap ? () => setState(() => _give = (_give + 100).clamp(0, giveCap)) : null),
        _quick('deal-quick-500', '+500', _give + 500 <= giveCap ? () => setState(() => _give = (_give + 500).clamp(0, giveCap)) : null),
        _quick('deal-quick-max', context.t('dealBuilder:max'), () {
          final held = state.getPlayerResources(widget.me).getAmount(_giveType);
          setState(() => _give = giveCap < held ? giveCap : held);
        }),
        if (!_atWar)
          _quick('deal-quick-sight', context.t('dealBuilder:mapSight', args: {'rounds': _sight ? _rounds : 10}), () => setState(() {
                _sight = !_sight;
                if (_sight) _passage = false;
                if (_sight && _rounds < DealRules.minRounds) _rounds = 10;
              }), on: _sight),
      ]),
      _heading(context.t('dealBuilder:youTake')),
      if (!_atWar) _techBlock(state, give: false),
      _payment(false, getCap, state),
      if (!_atWar && windowLeft > 0 && !terms.hasTech)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(context.t('dealBuilder:windowNote', count: windowLeft, args: {'name': widget.otherName}),
              key: const ValueKey('deal-window-note'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
        ),
      if (!_atWar) ...[
        _heading(context.t('dealBuilder:lastingTerms')),
        Wrap(spacing: 8, runSpacing: 4, children: [
          FilterChip(
              key: const ValueKey('deal-chip-trade'),
              label: Text(context.t('dealBuilder:chipTrade')),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selected: _trade,
              onSelected: (v) => setState(() {
                    _trade = v;
                    if (v) _passage = false;
                  })),
          FilterChip(
              key: const ValueKey('deal-chip-sight'),
              label: Text(context.t('dealBuilder:chipSight')),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selected: _sight,
              onSelected: (v) => setState(() {
                    _sight = v;
                    if (v) _passage = false;
                  })),
          FilterChip(
              key: const ValueKey('deal-chip-guarantee'),
              label: Text(context.t('dealBuilder:chipGuarantee')),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selected: _guarantee,
              onSelected: (v) => setState(() {
                    _guarantee = v;
                    if (v) _passage = false;
                  })),
          // A passage stands alone in its deal, lasts ten rounds, and is no use between allies (they cross freely).
          FilterChip(
              key: const ValueKey('deal-chip-passage'),
              label: Text(context.t('dealBuilder:chipPassage')),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selected: _passage,
              onSelected: state.diplomacy.status(widget.me, widget.other) == DiplomaticStatus.alliance && !_passage
                  ? null
                  : (v) => setState(() {
                        _passage = v;
                        if (v) {
                          _trade = _sight = _guarantee = false;
                          _techGive = _techGet = null;
                        }
                      })),
        ]),
        if (_passage)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                context.t('dealBuilder:passageNote', args: {
                  'rounds': DealRules.passageRounds,
                  'warning': DealRules.passageWarning,
                  'troops': DiplomacyRules.borderTroops,
                }),
                key: const ValueKey('deal-passage-note'),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        if (_trade) ...[
          _row(context.t('dealBuilder:giveEachRound'), [
            _type('tgive-type', _tradeGive, (t) => _tradeGive = t),
            _stepper('tgive', _tradeGiveAmount, _step(tradeGiveCap) ~/ 10, tradeGiveCap, (v) => _tradeGiveAmount = v, min: 1),
          ]),
          _limit('tgive-limit', context.t('dealBuilder:limitPerRound', args: {'cap': tradeGiveCap, 'resource': _tradeGive.wordIn(context)})),
          _row(context.t('dealBuilder:getEachRound'), [
            _type('tget-type', _tradeGet, (t) => _tradeGet = t),
            _stepper('tget', _tradeGetAmount, _step(tradeGetCap) ~/ 10, tradeGetCap, (v) => _tradeGetAmount = v, min: 1),
          ]),
          _limit('tget-limit', context.t('dealBuilder:limitPerRound', args: {'cap': tradeGetCap, 'resource': _tradeGet.wordIn(context)})),
        ],
        if (_trade || _sight || _guarantee) ...[
          _row(context.t('dealBuilder:runsFor'), [
            _stepper('rounds', _rounds, 1, DealRules.maxRounds, (v) => _rounds = v, min: DealRules.minRounds),
            Text(context.t('dealBuilder:roundsWord'), style: const TextStyle(color: HudStyle.muted)),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                context.t('dealBuilder:runsOnlyInPeace'),
                style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
        ],
        if (terms.hasTech)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(context.t('dealBuilder:techNote'),
                key: const ValueKey('deal-tech-note'), style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
          ),
      ],
    ]);

    final answerPart = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(context.t('dealBuilder:theirAnswer')),
      const SizedBox(height: 6),
      if (techReason != null)
        Container(
          key: const ValueKey('deal-block-reason'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0x22FF8A7A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: HudStyle.bad.withValues(alpha: 0.8)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(techReason, style: const TextStyle(color: HudStyle.bad, fontSize: 15, fontWeight: FontWeight.w800)),
            if (wait != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(TechTradeText.windowRule(state, widget.me, widget.other, context: context),
                    style: const TextStyle(color: HudStyle.bad, fontSize: 12.5)),
              ),
          ]),
        )
      else if (err != null)
        Text(
            terms.isEmpty
                ? context.t('dealBuilder:chooseSomething')
                : err == ActionError.notEnoughResources
                    ? context.t('dealBuilder:notEnough')
                    : err == ActionError.alreadyProposed
                        ? (terms.passage || terms.guarantee) && _excludesRunning(state, terms)
                            ? context.t('dealBuilder:excludes')
                            : context.t('dealBuilder:alreadyRunning')
                        : context.t('dealBuilder:rulesLimits', args: {
                            'giveCap': giveCap,
                            'giveType': _giveType.wordIn(context),
                            'getCap': getCap,
                            'getType': _getType.wordIn(context),
                            'tradeGiveCap': tradeGiveCap,
                            'tradeGiveType': _tradeGive.wordIn(context),
                            'tradeGetCap': tradeGetCap,
                            'tradeGetType': _tradeGet.wordIn(context),
                            'minRounds': DealRules.minRounds,
                            'maxRounds': DealRules.maxRounds,
                          }),
            key: const ValueKey('deal-problem'),
            style: const TextStyle(color: HudStyle.bad, fontSize: 13))
      else if (answer == null)
        Text(forecast?.why ?? context.t('dealBuilder:answerSelf'),
            key: const ValueKey('deal-unknown'), style: const TextStyle(color: HudStyle.muted, fontSize: 13))
      else ...[
        VerdictBar(answer: answer, name: widget.otherName),
        const SizedBox(height: 10),
        FactorTable.answer(context.t('dealBuilder:onThisDeal', args: {'name': widget.otherName}), answer, context: context),
        if (gain != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(gain, key: const ValueKey('deal-gain'), style: const TextStyle(color: HudStyle.good, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        if (voice != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('\u201c$voice\u201d',
                key: const ValueKey('deal-voice'),
                style: const TextStyle(color: HudStyle.text, fontSize: 13, fontStyle: FontStyle.italic)),
          ),
        if (help.isNotEmpty)
          Padding(
            key: const ValueKey('deal-help'),
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('dealBuilder:whatWouldHelp'),
                  style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
              for (final h in help)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('${h.label} \u00b7 ${h.hint}${h.makesYes ? ' \u2192 ${context.t('dealBuilder:yes')}' : ''}',
                      style: TextStyle(color: h.makesYes ? HudStyle.good : HudStyle.muted, fontSize: 12.5)),
                ),
            ]),
          ),
      ],
    ]);

    final blocked = wait != null;
    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        TextButton(
            key: const ValueKey('deal-cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(context.t('common:cancel'))),
        const SizedBox(width: 8),
        FilledButton(
          key: const ValueKey('deal-send'),
          onPressed: err == null ? () => _send(context, terms) : null,
          child: Text(blocked ? context.t('dealBuilder:blocked', args: {'wait': wait}) : context.t('dealBuilder:send')),
        ),
      ]),
    );

    return Container(
      key: const ValueKey('deal-builder'),
      child: LayoutBuilder(builder: (context, box) {
        final twoColumns = box.maxWidth >= 680;
        final title = Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_atWar ? context.t('dealBuilder:peaceWith', args: {'name': widget.otherName}) : context.t('dealBuilder:dealWith', args: {'name': widget.otherName}),
                style: const TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800)),
            // A phone held sideways has no room for the explanation.
            if (MediaQuery.sizeOf(context).height >= 480) ...[
              const SizedBox(height: 2),
              Text(
                  _atWar
                      ? context.t('dealBuilder:atWarExplain')
                      : context.t('dealBuilder:explain'),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ],
          ])),
            if (!_atWar)
              IconButton(
                key: const ValueKey('deal-info'),
                tooltip: context.t('dealBuilder:techRulesTip'),
                icon: const Icon(Icons.info_outline),
                onPressed: () => _rules(context, state),
              ),
          ]),
        );
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title,
          Flexible(
            child: twoColumns
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 10, 8), child: terms1)),
                    Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(10, 0, 16, 8), child: answerPart)),
                  ])
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [terms1, answerPart])),
          ),
          const Divider(height: 1, color: HudStyle.rim),
          footer,
        ]);
      }),
    );
  }

  void _rules(BuildContext context, GameState state) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('deal-rules'),
        title: Text(context.t('dealBuilder:rulesTitle')),
        content: SingleChildScrollView(
          child: Text(
              context.t('dealBuilder:rulesText', args: {
                'window': TechTradeText.windowRule(state, widget.me, widget.other, context: context),
                'resale': EraRules.resaleBan,
              })),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(context.t('common:close')))],
      ),
    );
  }

  void _send(BuildContext context, DealTerms terms) {
    final result = ref.read(gameControllerProvider).dispatch(Propose(widget.me, widget.other, widget.kind, terms));
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    final error = result.error;
    messenger?.showSnackBar(SnackBar(
        content: Text(error == null
            ? context.t('dealBuilder:offerSent')
            : context.t('dealBuilder:notPossible', args: {'reason': actionErrorText(error)}))));
  }
}
