import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../l10n/app_texts.dart';
import '../utils/amounts.dart';

/// The market of the action panel: exchange resources, two given for one
/// received, in the size picked above the trades.
class MarketPanel extends StatefulWidget {
  /// How much one trade gives away.
  static const List<int> sizes = [100, 10000, 1000000, 100000000];

  final GameState state;
  final Building market;
  final void Function(String marketId, ResourceType from, ResourceType to, int amount) onExchange;

  const MarketPanel({super.key, required this.state, required this.market, required this.onExchange});

  @override
  State<MarketPanel> createState() => _MarketPanelState();
}

class _MarketPanelState extends State<MarketPanel> {
  int _give = MarketPanel.sizes.first;

  @override
  Widget build(BuildContext context) {
    final market = widget.market;
    final isOwner = market.ownerID == widget.state.currentPlayerId;
    final res = widget.state.getPlayerResources(market.ownerID);
    final give = _give;
    final get = give ~/ TradeRules.rate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t('marketPanel:header', args: {'give': shortAmount(give), 'get': shortAmount(get)}),
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        if (!isOwner)
          Text(context.t('marketPanel:notYours'))
        else ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final size in MarketPanel.sizes)
                ChoiceChip(
                  key: ValueKey('market-size-$size'),
                  label: Text(shortAmount(size)),
                  selected: size == give,
                  onSelected: (_) => setState(() => _give = size),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final from in ResourceType.values)
                for (final to in ResourceType.values)
                  if (from != to)
                    ElevatedButton(
                      key: ValueKey('trade-${from.name}-${to.name}'),
                      onPressed: res.hasEnough(from, give) && TradeRules.hasRoom(widget.state, market, to, give)
                          ? () => widget.onExchange(market.id, from, to, give)
                          : null,
                      child: Text(
                          '${shortAmount(give)} ${Resource.resourceIcons[from]} → '
                          '${shortAmount(get)} ${Resource.resourceIcons[to]}',
                          style: const TextStyle(fontSize: 12)),
                    ),
            ],
          ),
        ],
      ],
    );
  }
}
