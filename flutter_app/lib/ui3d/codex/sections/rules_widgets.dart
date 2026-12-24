// The small drawings of the rules articles: steps, rank cards, tables, links.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../hud/hud_style.dart';
import '../codex_widgets.dart';

const _rim = BorderSide(color: Color(0x26E3C27E));

const _body = TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.35);
const _muted = TextStyle(color: HudStyle.muted, fontSize: 11.5, height: 1.3);
const _strong = TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w800);

/// A few short sentences, each behind a small mark.
class RuleBullets extends StatelessWidget {
  final List<String> lines;

  const RuleBullets(this.lines, {super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                  padding: EdgeInsets.only(top: 6, right: 8),
                  child: Icon(Icons.circle, size: 5, color: HudStyle.gold)),
              Expanded(child: Text(line, style: _body)),
            ]),
          ),
      ]);
}

/// One step of a [RuleFlow].
typedef RuleStep = (IconData icon, String title, String text);

/// Steps one after another: side by side with arrows where they fit, else one
/// below the other with numbers.
class RuleFlow extends StatelessWidget {
  final List<RuleStep> steps;

  const RuleFlow(this.steps, {super.key});

  static const _minStep = 72.0, _arrow = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final need = steps.length * _minStep + (steps.length - 1) * _arrow;
        return size.maxWidth >= need ? _row() : _column();
      });

  Widget _row() => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              const SizedBox(width: _arrow, child: Icon(Icons.chevron_right, size: _arrow, color: HudStyle.muted)),
            Expanded(child: _card(steps[i])),
          ],
        ]),
      );

  Widget _card(RuleStep step) => _Box(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(children: [
          Icon(step.$1, size: 20, color: HudStyle.gold),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(step.$2, style: _strong)),
          Text(step.$3, style: _muted, textAlign: TextAlign.center),
        ]),
      );

  Widget _column() => Column(children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _Box(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(children: [
                SizedBox(
                    width: 18,
                    child: Text('${i + 1}',
                        style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 13))),
                Icon(steps[i].$1, size: 20, color: HudStyle.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(steps[i].$2, style: _strong),
                    Text(steps[i].$3, style: _muted),
                  ]),
                ),
              ]),
            ),
          ),
      ]);
}

/// Cards of equal size in a row (ranks, eras of catching up, states).
class RuleCards extends StatelessWidget {
  /// (icon, title, lines in grey, lines in green).
  final List<(IconData, String, List<String>, List<String>)> cards;

  /// The least width of a card: what does not fit wraps to the next row.
  final double minWidth;

  const RuleCards(this.cards, {super.key, this.minWidth = 92});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        var cols = ((size.maxWidth + 8) / (minWidth + 8)).floor().clamp(1, cards.length);
        // Four cards rather stand in two rows of two than three and one.
        if (cards.length == 4 && cols == 3) cols = 2;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i += cols)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var k = 0; k < cols; k++) ...[
                    if (k > 0) const SizedBox(width: 8),
                    Expanded(child: i + k < cards.length ? _card(cards[i + k]) : const SizedBox.shrink()),
                  ],
                ]),
              ),
            ),
        ]);
      });

  Widget _card((IconData, String, List<String>, List<String>) card) {
    final (icon, title, grey, green) = card;
    return _Box(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Column(children: [
        Icon(icon, size: 20, color: HudStyle.gold),
        const SizedBox(height: 4),
        Text(title, style: _strong, textAlign: TextAlign.center),
        for (final line in grey)
          Padding(padding: const EdgeInsets.only(top: 3), child: Text(line, style: _muted, textAlign: TextAlign.center)),
        for (final line in green)
          Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(line,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HudStyle.good, fontSize: 12, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// One row of a [RuleTable].
class RuleRow {
  final Widget leading;
  final String title, text;

  /// A short value at the right ('' for none).
  final String value;

  /// Goes to the entry of the row (null: nothing to go to).
  final VoidCallback? onTap;

  const RuleRow({required this.leading, required this.title, this.text = '', this.value = '', this.onTap});
}

/// Rows of facts, two side by side where there is room.
class RuleTable extends StatelessWidget {
  final List<RuleRow> rows;

  const RuleTable(this.rows, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final cols = size.maxWidth >= 620 ? 2 : 1;
        final width = (size.maxWidth - (cols - 1) * 8) / cols;
        return Wrap(spacing: 8, runSpacing: 6, children: [
          for (final row in rows) SizedBox(width: width, child: _row(row)),
        ]);
      });

  Widget _row(RuleRow row) => Material(
        color: codexCard,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: row.onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: HudStyle.touch),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(children: [
              SizedBox(width: 30, child: Center(child: row.leading)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(row.title, style: _strong),
                      if (row.text.isNotEmpty) Text(row.text, style: _muted),
                    ]),
              ),
              if (row.value.isNotEmpty) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Text(row.value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(color: HudStyle.gold, fontSize: 12.5, fontWeight: FontWeight.w800)),
                ),
              ],
              if (row.onTap != null) const Icon(Icons.chevron_right, color: HudStyle.muted, size: 18),
            ]),
          ),
        ),
      );
}

/// A good strike: who, how much, whom.
class RuleMatchupRow extends StatelessWidget {
  final Widget attackerArt, defenderArt;
  final String attacker, defender, factor;
  final VoidCallback onAttacker, onDefender;

  const RuleMatchupRow({
    super.key,
    required this.attackerArt,
    required this.attacker,
    required this.factor,
    required this.defenderArt,
    required this.defender,
    required this.onAttacker,
    required this.onDefender,
  });

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: _pair()),
      );

  Widget _pair() => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: _side(attackerArt, attacker, onAttacker, left: true)),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(color: const Color(0x2645A35A), borderRadius: BorderRadius.circular(10)),
            child: Text(factor, style: const TextStyle(color: HudStyle.good, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          Expanded(child: _side(defenderArt, defender, onDefender, left: false)),
        ]),
      );

  Widget _side(Widget art, String name, VoidCallback onTap, {required bool left}) {
    final words = Expanded(
        child: Text(name,
            maxLines: 2,
            textAlign: left ? TextAlign.start : TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w700)));
    final disc = CodexDisc(size: 40, child: art);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Row(children: left ? [disc, const SizedBox(width: 8), words] : [words, const SizedBox(width: 8), disc]),
    );
  }
}

/// The names of related articles, as buttons.
class RuleChips extends StatelessWidget {
  /// (key, icon, name, open).
  final List<(Key, IconData, String, VoidCallback)> chips;

  const RuleChips(this.chips, {super.key});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (key, icon, name, open) in chips)
          OutlinedButton.icon(
            key: key,
            style: OutlinedButton.styleFrom(
                foregroundColor: HudStyle.text,
                side: _rim,
                minimumSize: const Size(0, HudStyle.touch),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: open,
            icon: Icon(icon, size: 17, color: HudStyle.gold),
            label: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
      ]);
}

class _Box extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;

  const _Box({required this.padding, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
            color: codexTile, borderRadius: BorderRadius.circular(10), border: Border.fromBorderSide(_rim)),
        child: child,
      );
}
