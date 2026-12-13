import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'diplomacy_details.dart';
import 'diplomacy_forecast.dart';
import 'hud_style.dart';

/// "Make a deal" (deep diplomacy): what you give and what you get, for how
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
      builder: (_) => Dialog(
        backgroundColor: HudStyle.panelSolid,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
          child: DealBuilder(me: me, other: other, otherName: otherName, initial: initial, kind: kind),
        ),
      ),
    );
  }

  @override
  ConsumerState<DealBuilder> createState() => _DealBuilderState();
}

class _DealBuilderState extends ConsumerState<DealBuilder> {
  late ResourceType _giveType, _getType, _tradeGive, _tradeGet;
  late int _give, _get, _tradeGiveAmount, _tradeGetAmount, _rounds;
  late bool _trade, _sight, _guarantee;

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
    _rounds = t.rounds >= DealRules.minRounds ? t.rounds : 10;
  }

  bool get _atWar => widget.kind == ProposalKind.peace;

  /// A step that gets from 0 to [cap] in about thirty taps (at least 10).
  static int _step(int cap) => cap <= 600 ? 10 : ((cap / 30) / 10).round() * 10;

  Widget _limit(String key, String text) =>
      Text(text, key: ValueKey(key), style: const TextStyle(color: HudStyle.muted, fontSize: 11.5));

  DealTerms get _terms {
    final lasts = !_atWar && (_trade || _sight || _guarantee);
    var t = DealTerms(
      give: _give > 0 ? {_giveType: _give} : const {},
      get: _get > 0 ? {_getType: _get} : const {},
      sight: !_atWar && _sight,
      guarantee: !_atWar && _guarantee,
      rounds: lasts ? _rounds : 0,
    );
    if (!_atWar && _trade) t = t.withTrade(_tradeGive, _tradeGiveAmount, _tradeGet, _tradeGetAmount);
    return t;
  }

  Widget _stepper(String key, int value, int step, int max, ValueChanged<int> onChanged, {int min = 0}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('$key-minus'),
            onPressed: value > min ? () => setState(() => onChanged((value - step).clamp(min, max))) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
              width: 44,
              child: Text('$value', key: ValueKey('$key-value'), textAlign: TextAlign.center, style: const TextStyle(color: HudStyle.text))),
          IconButton(
            key: ValueKey('$key-plus'),
            onPressed: value < max ? () => setState(() => onChanged((value + step).clamp(min, max))) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      );

  Widget _type(String key, ResourceType value, ValueChanged<ResourceType> onChanged) => DropdownButton<ResourceType>(
        key: ValueKey(key),
        value: value,
        dropdownColor: HudStyle.panelSolid,
        items: [for (final t in ResourceType.values) DropdownMenuItem(value: t, child: Text(t.name))],
        onChanged: (t) => setState(() => onChanged(t ?? value)),
      );

  Widget _row(String label, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
          ...children,
        ]),
      );

  Widget _heading(String t) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text(t.toUpperCase(),
            style: const TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
      );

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
    final forecast = err == null ? OfferForecast.of(ref, state, widget.me, widget.other, widget.kind, terms: terms) : null;
    final answer = forecast?.answer;
    final help = err == null && answer != null && !answer.yes
        ? OfferForecast.help(ref, state, widget.me, widget.other, widget.kind, terms: terms)
        : const <ForecastHelp>[];
    final voice = answer == null
        ? null
        : OfferForecast.voice(ref, state, widget.other, answer.yes ? SayOccasion.thanks : SayOccasion.refuse);

    return Container(
      key: const ValueKey('deal-builder'),
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_atWar ? 'Peace with ${widget.otherName}' : 'Deal with ${widget.otherName}',
              style: const TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(
              _atWar
                  ? 'You are at war: only a payment can go with your offer of peace.'
                  : 'Choose what each side gives. The answer is worked out the way the computer player works it out.',
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          _heading('You give'),
          _row('Payment', [
            _type('give-type', _giveType, (t) => _giveType = t),
            _stepper('give', _give, _step(giveCap), giveCap, (v) => _give = v),
          ]),
          _limit('give-limit', 'Up to $giveCap ${_giveType.name} at once'),
          _heading('You get'),
          _row('Payment', [
            _type('get-type', _getType, (t) => _getType = t),
            _stepper('get', _get, _step(getCap), getCap, (v) => _get = v),
          ]),
          _limit('get-limit', 'Up to $getCap ${_getType.name} at once'),
          if (!_atWar) ...[
            _heading('Lasting terms'),
            Wrap(spacing: 8, children: [
              FilterChip(
                  key: const ValueKey('deal-chip-trade'),
                  label: const Text('Trade every round'),
                  selected: _trade,
                  onSelected: (v) => setState(() => _trade = v)),
              FilterChip(
                  key: const ValueKey('deal-chip-sight'),
                  label: const Text('Share sight'),
                  selected: _sight,
                  onSelected: (v) => setState(() => _sight = v)),
              FilterChip(
                  key: const ValueKey('deal-chip-guarantee'),
                  label: const Text('Border guarantee'),
                  selected: _guarantee,
                  onSelected: (v) => setState(() => _guarantee = v)),
            ]),
            if (_trade) ...[
              _row('You give each round', [
                _type('tgive-type', _tradeGive, (t) => _tradeGive = t),
                _stepper('tgive', _tradeGiveAmount, _step(tradeGiveCap) ~/ 10, tradeGiveCap, (v) => _tradeGiveAmount = v, min: 1),
              ]),
              _limit('tgive-limit', 'Up to $tradeGiveCap ${_tradeGive.name} a round'),
              _row('You get each round', [
                _type('tget-type', _tradeGet, (t) => _tradeGet = t),
                _stepper('tget', _tradeGetAmount, _step(tradeGetCap) ~/ 10, tradeGetCap, (v) => _tradeGetAmount = v, min: 1),
              ]),
              _limit('tget-limit', 'Up to $tradeGetCap ${_tradeGet.name} a round'),
            ],
            if (_trade || _sight || _guarantee) ...[
              _row('Runs for', [
                _stepper('rounds', _rounds, 1, DealRules.maxRounds, (v) => _rounds = v, min: DealRules.minRounds),
                const Text('rounds', style: TextStyle(color: HudStyle.muted)),
              ]),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                    'Runs only in peace. A declaration of war breaks it and counts as a broken treaty; ending it yourself '
                    'costs a small mark against you.',
                    style: TextStyle(color: HudStyle.muted, fontSize: 11.5)),
              ),
            ],
          ],
          _heading('Their answer'),
          const SizedBox(height: 6),
          if (err != null)
            Text(
                terms.isEmpty
                    ? 'Choose something to offer.'
                    : err == ActionError.notEnoughResources
                        ? 'One side does not have that much.'
                        : err == ActionError.alreadyProposed
                            ? 'A deal like this is running already.'
                            : 'The rules do not allow these terms (limits now: up to $giveCap ${_giveType.name} you give and '
                                '$getCap ${_getType.name} you get at once, $tradeGiveCap ${_tradeGive.name} and '
                                '$tradeGetCap ${_tradeGet.name} a round, ${DealRules.minRounds}-${DealRules.maxRounds} rounds).',
                key: const ValueKey('deal-problem'),
                style: const TextStyle(color: HudStyle.bad, fontSize: 13))
          else if (answer == null)
            Text(forecast?.why ?? 'They answer for themselves.',
                key: const ValueKey('deal-unknown'), style: const TextStyle(color: HudStyle.muted, fontSize: 13))
          else ...[
            FactorTable.answer('${widget.otherName} on this deal (threshold: +0)', answer),
            if (voice != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('“$voice”',
                    key: const ValueKey('deal-voice'),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13, fontStyle: FontStyle.italic)),
              ),
            if (help.isNotEmpty)
              Padding(
                key: const ValueKey('deal-help'),
                padding: const EdgeInsets.only(top: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('WHAT WOULD HELP?',
                      style: TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                  for (final h in help)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text('${h.label} · ${h.hint}${h.makesYes ? ' → yes' : ''}',
                          style: TextStyle(color: h.makesYes ? HudStyle.good : HudStyle.muted, fontSize: 12.5)),
                    ),
                ]),
              ),
          ],
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
                key: const ValueKey('deal-cancel'), onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            const SizedBox(width: 8),
            FilledButton(
              key: const ValueKey('deal-send'),
              onPressed: err == null ? () => _send(context, terms) : null,
              child: const Text('Send'),
            ),
          ]),
        ]),
      ),
    );
  }

  void _send(BuildContext context, DealTerms terms) {
    final result = ref.read(gameControllerProvider).dispatch(Propose(widget.me, widget.other, widget.kind, terms));
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(SnackBar(
        content: Text(result.ok ? 'Offer sent; the answer comes at the end of your round.' : 'Not possible: ${result.error?.name}')));
  }
}
