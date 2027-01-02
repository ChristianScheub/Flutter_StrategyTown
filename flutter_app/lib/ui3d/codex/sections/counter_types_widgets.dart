// The drawings of the article about the counter types. They only show what the
// article hands them.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../hud/hud_style.dart';
import '../codex_widgets.dart';

const _body = TextStyle(color: HudStyle.text, fontSize: 13.5, height: 1.35);
const _muted = TextStyle(color: HudStyle.muted, fontSize: 12, height: 1.3);
const _strong = TextStyle(color: HudStyle.text, fontSize: 14.5, fontWeight: FontWeight.w800);

/// One strike of the worked example, in words.
typedef MeleeStrike = ({CounterStrike strike, Widget art, String title, String calculation, String share});

/// Melee against shooters: what it comes down to, and one example.
class MeleeCard extends StatelessWidget {
  final String text, harder;
  final List<MeleeStrike> strikes;
  final List<String> exceptions;

  const MeleeCard(
      {super.key, required this.text, required this.harder, required this.strikes, required this.exceptions});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('meleeCard'),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: codexCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: HudStyle.gold)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(text, style: _body),
          const SizedBox(height: 8),
          Text(harder, style: _body),
          for (final s in strikes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CodexDisc(size: 40, child: s.art),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, style: _body.copyWith(fontWeight: FontWeight.w800)),
                    Text(s.calculation, style: _body),
                    Text(s.share, style: _muted),
                  ]),
                ),
              ]),
            ),
          for (final e in exceptions) Padding(padding: const EdgeInsets.only(top: 10), child: Text(e, style: _body)),
        ]),
      );
}

/// A type that unfolds: its units and its factors.
class CounterTypeTile extends StatefulWidget {
  final Widget art;
  final String title, subtitle, unitsTitle;

  /// (key, name, open).
  final List<(Key, String, VoidCallback)> units;

  /// (heading, colour, the types with their factors).
  final List<(String, Color, String)> sections;
  final List<String> notes;

  /// Unfolded from the start, and brought into view: a link asked for it.
  final bool open;

  const CounterTypeTile({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.unitsTitle,
    required this.units,
    required this.sections,
    required this.notes,
    this.open = false,
  });

  @override
  State<CounterTypeTile> createState() => _CounterTypeTileState();
}

class _CounterTypeTileState extends State<CounterTypeTile> {
  late bool _open = widget.open;

  @override
  void initState() {
    super.initState();
    if (widget.open) _reveal();
  }

  @override
  void didUpdateWidget(CounterTypeTile old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) {
      _open = true;
      _reveal();
    }
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(context);
      });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: codexCard,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0x22FFFFFF))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _head(),
            if (_open) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 10), child: _inside()),
          ]),
        ),
      );

  Widget _head() => Semantics(
        button: true,
        expanded: _open,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _open = !_open),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: HudStyle.touch),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                CodexDisc(size: 44, child: widget.art),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title, style: _strong),
                    if (!_open) Text(widget.subtitle, style: _muted),
                  ]),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more, color: HudStyle.muted),
              ]),
            ),
          ),
        ),
      );

  Widget _inside() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.unitsTitle, style: _muted),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (key, name, open) in widget.units)
            OutlinedButton(
              key: key,
              style: OutlinedButton.styleFrom(
                  foregroundColor: HudStyle.text,
                  side: const BorderSide(color: Color(0x33FFFFFF)),
                  minimumSize: const Size(HudStyle.touch, HudStyle.touch),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
              onPressed: open,
              child: Text(name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
        ]),
        for (final (heading, tone, types) in widget.sections) ...[
          const SizedBox(height: 10),
          Text(heading, style: TextStyle(color: tone, fontSize: 12.5, fontWeight: FontWeight.w800)),
          Text(types, style: _body),
        ],
        for (final note in widget.notes) ...[const SizedBox(height: 8), Text(note, style: _body)],
      ]);
}
