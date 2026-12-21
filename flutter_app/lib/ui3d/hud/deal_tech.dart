// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../utils/amounts.dart';
import 'diplomacy_details.dart';
import 'era_chip.dart' show EraBadge;
import 'hud_style.dart';
import 'tech_tree_3d.dart' show TechTree3D;

/// The words for what the rules of a technology deal say ([TechTradeRules]),
/// for the screens (the rule texts of the game are written for the computer
/// players' answers).
abstract final class TechTradeText {
  /// Why [id] cannot be [giver] -> [receiver] now (null: it can). [name] says
  /// a player ("You", "Rival 2") for the sentences; [from]/[to] are the
  /// proposer and the other player as the rules read them.
  static String? reason(GameState state, String from, String to, DealTerms terms, String Function(String) name) {
    final p = TechTradeRules.problem(state, from, to, terms);
    if (p == null) return null;
    final transfer = TechTradeRules.transferOf(from, to, terms);
    final giver = transfer?.$1, receiver = transfer?.$2;
    final tech = transfer == null ? null : TechTree.standard.byId(transfer.$3);
    switch (p.rule) {
      case TechTradeRule.notTradable:
        return 'AGI cannot be traded';
      case TechTradeRule.window:
        final n = TechTradeRules.windowLeft(state, giver!, receiver!);
        return 'Time window: next trade in $n ${n == 1 ? 'round' : 'rounds'}';
      case TechTradeRule.resale:
        final n = TechTradeRules.resaleLeft(state, giver!, transfer!.$3);
        return 'Bought lately: not for sale for $n more ${n == 1 ? 'round' : 'rounds'}';
      case TechTradeRule.eraTooHigh:
        final e = EraRules.eraOf(state, receiver!);
        final who = receiver == state.currentPlayerId ? 'your' : "${name(receiver)}'s";
        return 'Era ${EraRules.romanOf(tech!.era)}: higher than $who era ${EraRules.romanOf(e)}';
      case TechTradeRule.alreadyKnown:
        return '${name(receiver!)} already ${receiver == state.currentPlayerId ? 'know' : 'knows'} it';
      case TechTradeRule.noLibrary:
        return '${name(receiver!)} ${receiver == state.currentPlayerId ? 'have' : 'has'} no library to keep it in';
      case TechTradeRule.notKnownToGiver:
        return '${name(giver!)} ${giver == state.currentPlayerId ? 'do' : 'does'} not know it';
      case TechTradeRule.oneOnly:
        return 'A deal carries one technology only';
      case TechTradeRule.unknown:
        return 'There is no such technology';
    }
  }

  /// The rule of the window in one sentence for the pair [me] and [other].
  static String windowRule(GameState state, String me, String other) {
    final both = TechTradeRules.isComputer(state, me) && TechTradeRules.isComputer(state, other);
    return both
        ? 'Between two computer players: one technology in ${EraRules.aiWindow} rounds each.'
        : 'Person and computer player: one technology in ${EraRules.humanWindow} rounds per pair.';
  }

  /// "Wait n rounds" for a time window, null for the other reasons.
  static int? waitRounds(GameState state, String from, String to, DealTerms terms) {
    final p = TechTradeRules.problem(state, from, to, terms);
    final t = TechTradeRules.transferOf(from, to, terms);
    if (p == null || p.rule != TechTradeRule.window || t == null) return null;
    return TechTradeRules.windowLeft(state, t.$1, t.$2);
  }
}

/// One technology row of the deal ("You give" / "You take"): the era mark, the
/// name and what it is, and "change" at the right. The whole row is the
/// button (at least 48 high).
class DealTechRow extends StatelessWidget {
  final String label;
  final String? techId;
  final String hint;
  final VoidCallback? onTap;
  final bool enabled;

  const DealTechRow({super.key, required this.label, required this.techId, required this.hint, required this.onTap, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    final tech = techId == null ? null : TechTree.standard.byId(techId!);
    final tone = enabled ? HudStyle.text : HudStyle.muted;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label: ${tech?.name ?? 'no technology'}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tech != null ? HudStyle.gold.withValues(alpha: 0.8) : HudStyle.rim),
          ),
          child: Row(children: [
            if (tech != null)
              EraBadge(EraRules.romanOf(tech.era), size: 30, filled: false)
            else
              Icon(Icons.science_outlined, size: 26, color: HudStyle.muted.withValues(alpha: enabled ? 1 : 0.5)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(tech?.name ?? 'No technology',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tone, fontSize: 15, fontWeight: FontWeight.w700)),
                Text(tech == null ? hint : '${TechTree3D.branchNames[tech.branch]} · Era ${EraRules.romanOf(tech.era)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
              ]),
            ),
            Text('change', style: TextStyle(color: enabled ? HudStyle.gold : HudStyle.muted, fontSize: 14, fontWeight: FontWeight.w700)),
            Icon(Icons.chevron_right, size: 20, color: enabled ? HudStyle.gold : HudStyle.muted),
          ]),
        ),
      ),
    );
  }
}

/// What the picker returns: the chosen technology (null: none).
class TechPick {
  final String? id;
  const TechPick(this.id);
}

/// "Technology to give" / "Technology to take": every technology that could
/// change hands, the ones the rules forbid now with their reason (and
/// locked). A fixed button below applies the choice.
class TechPicker extends StatefulWidget {
  final GameState state;
  final String me, other, otherName;

  /// True: I give (from my technologies); false: I take (theirs).
  final bool give;
  final String? initial;

  const TechPicker(
      {super.key,
      required this.state,
      required this.me,
      required this.other,
      required this.otherName,
      required this.give,
      this.initial});

  static Future<TechPick?> show(BuildContext context,
      {required GameState state,
      required String me,
      required String other,
      required String otherName,
      required bool give,
      String? initial}) {
    return showDialog<TechPick>(
      context: context,
      builder: (c) => HudStyle.themed(
        c,
        Dialog(
          backgroundColor: HudStyle.panelSolid,
          insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
            child: TechPicker(state: state, me: me, other: other, otherName: otherName, give: give, initial: initial),
          ),
        ),
      ),
    );
  }

  /// The technologies that could be offered: what [give]ing player knows and
  /// the other lacks, tradable ones first (the dearest first), then the
  /// forbidden ones with their reason.
  static List<(Technology, String?)> candidates(GameState state, String me, String other, bool give, String Function(String) name) {
    final giver = give ? me : other, receiver = give ? other : me;
    final have = state.researchOf(giver).completed;
    final lack = state.researchOf(receiver).completed;
    final out = <(Technology, String?)>[];
    for (final t in TechTree.standard.technologies) {
      if (!t.implemented || !have.contains(t.id) || lack.contains(t.id)) continue;
      final terms = give ? DealTerms(techGive: t.id) : DealTerms(techGet: t.id);
      out.add((t, TechTradeText.reason(state, me, other, terms, name)));
    }
    out.sort((a, b) {
      final ba = a.$2 != null, bb = b.$2 != null;
      if (ba != bb) return ba ? 1 : -1;
      return EraRules.valueOf(b.$1).compareTo(EraRules.valueOf(a.$1));
    });
    return out;
  }

  @override
  State<TechPicker> createState() => _TechPickerState();
}

class _TechPickerState extends State<TechPicker> {
  String? _picked;

  @override
  void initState() {
    super.initState();
    _picked = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    String name(String id) => id == widget.me ? 'You' : widget.otherName;
    final list = TechPicker.candidates(widget.state, widget.me, widget.other, widget.give, name);
    final wait = TechTradeRules.windowLeft(widget.state, widget.me, widget.other);
    return Column(key: const ValueKey('tech-picker'), mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
        child: Row(children: [
          Expanded(
              child: Text(widget.give ? 'Technology to give' : 'Technology to take',
                  style: const TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w800))),
          IconButton(
            key: const ValueKey('tech-picker-close'),
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ]),
      ),
      if (wait > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Time window: next trade with ${widget.otherName} in $wait ${wait == 1 ? 'round' : 'rounds'}',
                style: const TextStyle(color: HudStyle.bad, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
      Flexible(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          children: [
            _row(null, null),
            for (final (t, why) in list.where((e) => e.$2 == null)) _row(t, why),
            if (list.any((e) => e.$2 != null))
              Padding(
                padding: const EdgeInsets.only(top: 12, left: 4),
                child: Text('NOT POSSIBLE NOW (${list.where((e) => e.$2 != null).length})',
                    key: const ValueKey('picker-blocked-heading'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
            for (final (t, why) in list.where((e) => e.$2 != null)) _row(t, why),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                    widget.give
                        ? 'You know nothing that ${widget.otherName} lacks.'
                        : '${widget.otherName} knows nothing that you lack.',
                    key: const ValueKey('tech-picker-empty'),
                    style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const ValueKey('tech-picker-apply'),
            style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: const Color(0xFF241A08),
                minimumSize: const Size.fromHeight(HudStyle.touch),
                shape: const StadiumBorder()),
            onPressed: () => Navigator.of(context).pop(TechPick(_picked)),
            child: const Text('Apply', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    ]);
  }

  Widget _row(Technology? t, String? why) {
    final blocked = why != null;
    final selected = t?.id == _picked;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Semantics(
        button: true,
        enabled: !blocked,
        selected: selected,
        label: t == null ? 'No technology' : '${t.name}${blocked ? ', not possible: $why' : ''}',
        child: InkWell(
          key: ValueKey('tech-pick-${t?.id ?? 'none'}'),
          borderRadius: BorderRadius.circular(12),
          onTap: blocked ? null : () => setState(() => _picked = t?.id),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? const Color(0x1AE3C27E) : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? HudStyle.gold : HudStyle.rim, width: selected ? 2 : 1),
            ),
            child: Row(children: [
              if (t == null)
                const Icon(Icons.block, size: 26, color: HudStyle.muted)
              else
                EraBadge(EraRules.romanOf(t.era), size: 30, filled: false, color: blocked ? HudStyle.muted : null),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(t?.name ?? 'No technology',
                      style: TextStyle(color: blocked ? HudStyle.muted : HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
                  if (t != null)
                    Text(blocked ? why : '${TechTree3D.branchNames[t.branch]} · worth about ${shortAmount(EraRules.valueOf(t))}',
                        style: TextStyle(color: blocked ? HudStyle.bad : HudStyle.muted, fontSize: 12.5)),
                ]),
              ),
              if (blocked)
                const Icon(Icons.lock_outline, size: 22, color: HudStyle.muted)
              else
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 24, color: selected ? HudStyle.gold : HudStyle.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The answer as a bar of three parts (refuses, close call, accepts) with the
/// one that applies lit, and a headline above it.
class VerdictBar extends StatelessWidget {
  final DiplomacyAnswer answer;
  final String name;

  const VerdictBar({super.key, required this.answer, required this.name});

  /// 0 refuses, 1 close call, 2 accepts.
  static int levelOf(DiplomacyAnswer a) {
    if (a.vetoed) return 0;
    if ((a.sum - DiplomacyAnswer.threshold).abs() < DiplomacyAnswer.closeCall) return 1;
    return a.yes ? 2 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final level = levelOf(answer);
    final word = resultWord(answer);
    final (String, Color, IconData) head = switch (level) {
      2 => ('$name will likely accept', HudStyle.good, Icons.check_circle),
      1 => ('Close call: $name ${answer.yes ? 'may accept' : 'may refuse'}', const Color(0xFFE8C45B), Icons.help),
      _ => ('$name will likely refuse', HudStyle.bad, Icons.cancel),
    };
    Widget seg(int i, String text, Color color) => Expanded(
          child: Column(children: [
            Container(
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: i == level ? 1 : 0.28),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 4),
            Text(text,
                style: TextStyle(
                    color: i == level ? HudStyle.text : HudStyle.muted,
                    fontSize: 12,
                    fontWeight: i == level ? FontWeight.w800 : FontWeight.w400)),
          ]),
        );
    return Column(key: const ValueKey('deal-verdict'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        label: '${head.$1} ($word)',
        child: Row(children: [
          Icon(head.$3, color: head.$2, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(head.$1, style: TextStyle(color: head.$2, fontSize: 16, fontWeight: FontWeight.w800))),
        ]),
      ),
      const SizedBox(height: 8),
      Row(children: [
        seg(0, 'Refuses', const Color(0xFFC0504D)),
        seg(1, 'Close call', const Color(0xFFE8C45B)),
        seg(2, 'Accepts', HudStyle.good),
      ]),
    ]);
  }
}
