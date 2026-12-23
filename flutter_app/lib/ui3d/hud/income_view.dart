// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'model_icon.dart';

const _tabular = [FontFeature.tabularFigures()];

/// "+12", "−3" or "±0" (an amount that rises, falls or stays).
String signedAmount(int v) => v > 0 ? '+${shortAmount(v)}' : (v < 0 ? shortAmount(v) : '±0');

String resourceTitle(ResourceType r) => '${r.name[0].toUpperCase()}${r.name.substring(1)}';

Color _tone(int v) => v > 0 ? HudStyle.good : (v < 0 ? HudStyle.bad : HudStyle.muted);

/// What a line of the income statement is called.
String incomeLineName(IncomeLine l, String Function(String id) nameOf, BuildContext context) {
  final n = l.count > 1 ? context.t('income:countMult', args: {'count': l.count}) : '';
  return switch (l.source) {
    IncomeSource.farms => '${context.t('income:srcFarms')}$n',
    IncomeSource.lumberCamps => '${context.t('income:srcLumber')}$n',
    IncomeSource.mines => '${context.t('income:srcMines')}$n',
    IncomeSource.weather => context.t('income:srcWeather'),
    IncomeSource.trade => l.partners.length == 1
        ? context.t('income:tradeDealWith', args: {'name': nameOf(l.partners.first)})
        : '${context.t('income:srcTrade')}$n',
    IncomeSource.upkeep => context.t('income:upkeepLine', count: l.count, args: {'count': l.count}),
  };
}

IconData incomeLineIcon(IncomeSource s) => switch (s) {
      IncomeSource.farms => Icons.agriculture_outlined,
      IncomeSource.lumberCamps => Icons.forest_outlined,
      IncomeSource.mines => Icons.landscape_outlined,
      IncomeSource.weather => Icons.thunderstorm_outlined,
      IncomeSource.trade => Icons.handshake_outlined,
      IncomeSource.upkeep => Icons.restaurant_outlined,
    };

/// The income statement of one resource: income, expenses and the net per
/// round, with how long the stock lasts when it shrinks.
class IncomeTable extends StatelessWidget {
  final IncomeStatement statement;
  final String Function(String id) nameOf;

  /// Shown when nothing is made yet (a hint what to build).
  final String? emptyHint;

  const IncomeTable({super.key, required this.statement, required this.nameOf, this.emptyHint});

  @override
  Widget build(BuildContext context) {
    final s = statement;
    if (s.isEmpty) {
      return Padding(
        key: const ValueKey('income-empty'),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(emptyHint ?? context.t('income:nothingYet'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 13, height: 1.35)),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s.income.isNotEmpty) ...[
        _section(context.t('income:income')),
        for (final l in s.income) _line(context, l),
        if (s.expenses.isNotEmpty) _total(context.t('income:totalIncome'), s.totalIncome),
      ],
      if (s.expenses.isNotEmpty) ...[
        _section(context.t('income:expenses')),
        for (final l in s.expenses) _line(context, l),
        if (s.income.isNotEmpty) _total(context.t('income:totalExpenses'), s.totalExpenses),
      ],
      _total(context.t('income:netPerRound'), s.net, key: ValueKey('income-net-${s.resource.name}'), strong: true),
      const SizedBox(height: 4),
      Text(
        s.roundsLeft == null
            ? context.t('income:stockNotShrinking', args: {'stock': shortAmount(s.stock)})
            : context.t('income:stockLasts', count: s.roundsLeft, args: {'stock': shortAmount(s.stock), 'count': s.roundsLeft!}),
        key: ValueKey('income-lasts-${s.resource.name}'),
        style: TextStyle(color: s.roundsLeft == null ? HudStyle.muted : const Color(0xFFF0B35A), fontSize: 12.5),
      ),
    ]);
  }

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 2),
        child: Text(text.toUpperCase(),
            style: const TextStyle(color: HudStyle.gold, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9)),
      );

  Widget _line(BuildContext context, IncomeLine l) => Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x12FFFFFF)))),
        child: Row(children: [
          Icon(incomeLineIcon(l.source), size: 16, color: HudStyle.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(incomeLineName(l, nameOf, context), style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
          Text(signedAmount(l.amount),
              key: ValueKey('income-line-${l.source.name}'),
              style: TextStyle(color: _tone(l.amount), fontSize: 13.5, fontFeatures: _tabular)),
        ]),
      );

  Widget _total(String label, int v, {Key? key, bool strong = false}) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      color: HudStyle.text, fontSize: strong ? 14.5 : 13.5, fontWeight: FontWeight.w700))),
          Text(signedAmount(v),
              key: key,
              style: TextStyle(
                  color: _tone(v), fontSize: strong ? 16 : 13.5, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
        ]),
      );
}

/// Every resource side by side (source × resource), for a wide screen.
class IncomeMatrix extends StatelessWidget {
  final GameState state;
  final String playerId;

  const IncomeMatrix({super.key, required this.state, required this.playerId});

  @override
  Widget build(BuildContext context) {
    final types = ResourceType.values;
    final all = {for (final t in types) t: IncomeRules.of(state, playerId, t)};
    int at(ResourceType t, IncomeSource s) =>
        all[t]!.lines.where((l) => l.source == s).fold(0, (a, l) => a + l.amount);
    final sources = [
      for (final s in IncomeSource.values)
        if (types.any((t) => at(t, s) != 0)) s,
    ];
    final names = {
      IncomeSource.farms: context.t('income:srcFarms'),
      IncomeSource.lumberCamps: context.t('income:srcLumber'),
      IncomeSource.mines: context.t('income:srcMines'),
      IncomeSource.weather: context.t('income:srcWeather'),
      IncomeSource.trade: context.t('income:srcTrade'),
      IncomeSource.upkeep: context.t('income:srcUpkeep'),
    };
    Widget cell(String text, {Color? color, bool bold = false, TextAlign align = TextAlign.right}) => Expanded(
          child: Text(text,
              textAlign: align,
              style: TextStyle(color: color ?? HudStyle.text, fontSize: 13.5, fontWeight: bold ? FontWeight.w800 : null, fontFeatures: _tabular)),
        );
    return Column(key: const ValueKey('income-matrix'), children: [
      Row(children: [
        const Expanded(flex: 2, child: SizedBox()),
        for (final t in types)
          Expanded(
              child: Align(alignment: Alignment.centerRight, child: ResourceIcon(t, size: 18))),
      ]),
      const SizedBox(height: 4),
      for (final s in sources)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x12FFFFFF)))),
          child: Row(children: [
            Expanded(flex: 2, child: Text(names[s]!, style: const TextStyle(color: HudStyle.text, fontSize: 13.5))),
            for (final t in types) cell(at(t, s) == 0 ? '–' : signedAmount(at(t, s)), color: at(t, s) == 0 ? HudStyle.muted : _tone(at(t, s))),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Expanded(flex: 2, child: Text(context.t('income:netPerRound'), style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w800))),
          for (final t in types) cell(signedAmount(all[t]!.net), color: _tone(all[t]!.net), bold: true),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Expanded(flex: 2, child: Text(context.t('income:stockLastsHeader'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))),
          for (final t in types)
            Expanded(
              child: Text(
                  all[t]!.roundsLeft == null
                      ? context.t('income:stockInfinite', args: {'stock': shortAmount(all[t]!.stock)})
                      : context.t('income:stockRd', args: {'stock': shortAmount(all[t]!.stock), 'rounds': all[t]!.roundsLeft!}),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      color: all[t]!.roundsLeft == null ? HudStyle.muted : const Color(0xFFF0B35A),
                      fontSize: 12.5,
                      fontFeatures: _tabular)),
            ),
        ]),
      ),
    ]);
  }
}

/// A small window over the game with the statement of [type] (what a tap on
/// a resource in the top bar opens). [onFull] opens the statistics.
Future<void> showIncomePopover(
  BuildContext context, {
  required GameState state,
  required String playerId,
  required ResourceType type,
  required String Function(String id) nameOf,
  VoidCallback? onFull,
}) {
  final theme = HudStyle.theme(Theme.of(context));
  final statement = IncomeRules.of(state, playerId, type);
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x55000000),
    builder: (ctx) => Theme(
      data: theme,
      child: Align(
        alignment: Alignment.topCenter,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 56, 12, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Material(
                key: ValueKey('income-popover-${type.name}'),
                color: const Color(0xFF131A24),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14), side: const BorderSide(color: HudStyle.gold, width: 1)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      ResourceIcon(type, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(resourceTitle(type),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                      const Spacer(),
                      Text(context.t('income:perRound', args: {'amount': signedAmount(statement.net)}),
                          style: TextStyle(
                              color: _tone(statement.net), fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: _tabular)),
                    ]),
                    IncomeTable(
                      statement: statement,
                      nameOf: nameOf,
                      emptyHint: context.t('income:emptyBuild', args: {'what': _hint(context, type), 'resource': type.name}),
                    ),
                    const SizedBox(height: 10),
                    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      if (onFull != null)
                        OutlinedButton(
                          key: const ValueKey('income-full'),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onFull();
                          },
                          child: Text(context.t('income:fullStatement')),
                        ),
                      TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(context.t('common:close'))),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _hint(BuildContext context, ResourceType t) => switch (t) {
      ResourceType.wood => context.t('income:hintLumber'),
      ResourceType.stone || ResourceType.iron => context.t('income:hintMine'),
      ResourceType.food => context.t('income:hintFarm'),
    };

/// The hint of the empty statement in the statistics.
String incomeEmptyHint(ResourceType t, BuildContext context) =>
    context.t('income:emptyBuild', args: {'what': _hint(context, t), 'resource': t.name});
