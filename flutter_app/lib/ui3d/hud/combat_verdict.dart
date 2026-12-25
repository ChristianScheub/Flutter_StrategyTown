import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../utils/amounts.dart';
import 'combat_3d.dart';
import 'hud_style.dart';
import 'rank_widgets.dart';
import 'scroll_hint.dart';
import 'unit_counter_lines.dart';
import '../../l10n/engine_texts.dart';

/// The four verdicts of an attack, from the numbers of the game's own attack
/// rule: [sure] (the target falls with room to spare), [probable] (it falls
/// narrowly), [risky] (it survives) and [loss] (it survives and could kill the
/// attacker in its next round).
enum VerdictLevel { sure, probable, risky, loss }

class VerdictInfluence {
  final String label;
  final bool good;
  const VerdictInfluence(this.label, this.good);
}

/// What attacking one target would do, in words, and why. All numbers come
/// from [CombatPreview] (the attack rule itself) and [CombatSystem.breakdown]
/// (which equals the real fight).
class CombatVerdict {
  final VerdictLevel level;
  final String headline, result, risk;

  /// [result] and [risk] in a few words, for the low card of a phone held sideways (the long ones are on "Why?").
  final String shortResult, shortRisk;
  final List<VerdictInfluence> influences;
  final AttackBreakdown? breakdown;

  /// More lines on a building target: the breach, what a capture changes.
  final List<String> notes;

  /// The attack takes the building over (the button says Capture).
  final bool captures;

  const CombatVerdict(this.level, this.headline, this.result, this.risk, this.influences, this.breakdown,
      {this.notes = const [], this.captures = false, String? shortResult, String? shortRisk})
      : shortResult = shortResult ?? result,
        shortRisk = shortRisk ?? risk;

  /// The verdict of [attacker] against the target of [odds] in [state].
  static CombatVerdict of(GameState state, Unit attacker, CombatOdds odds) {
    final target = CombatRules.targetAt(state, attacker, odds.at);
    final b = target == null ? null : CombatSystem.breakdown(state, attacker, target);
    final falls = odds.destroyed || odds.captured;
    // The target hits back in its next round: what it would do to the attacker.
    int? strike;
    if (target != null && target.isCombatUnit && !falls) {
      strike = CombatSystem.breakdown(state, target, attacker).damage;
    }
    final lethal = strike != null && strike >= attacker.currentHealth;
    final VerdictLevel level;
    if (falls) {
      level = odds.healthBefore > 0 && odds.damage >= odds.healthBefore * 1.2 || odds.captured || target == null
          ? VerdictLevel.sure
          : (b != null && b.damage >= odds.healthBefore * 1.2 ? VerdictLevel.sure : VerdictLevel.probable);
    } else {
      level = lethal ? VerdictLevel.loss : VerdictLevel.risky;
    }
    final damage = b?.damage ?? odds.damage;
    final result = falls
        ? (odds.captured
            ? tr('combatVerdictText:targetTakenOver', args: {'name': odds.name})
            : tr('combatVerdictText:targetFalls', args: {'damage': damage, 'health': odds.healthBefore}))
        : tr('combatVerdictText:targetSurvives', args: {'after': odds.healthAfter, 'max': odds.maxHealth});
    final shoots = odds.buildingType == BuildingType.defensiveTower ||
        odds.buildingType == BuildingType.fortress ||
        odds.buildingType == BuildingType.flakTower;
    final risk = falls
        ? tr('combatVerdictText:riskNone')
        : strike == null
            ? (shoots ? tr('combatVerdictText:riskShoots') : tr('combatVerdictText:riskCannotHit'))
            : lethal
                ? tr('combatVerdictText:riskUnitCouldFall',
                    args: {'unit': attacker.type.nameIn(null), 'strike': strike, 'health': attacker.currentHealth})
                : tr('combatVerdictText:riskHitsYou', args: {'strike': strike, 'health': attacker.currentHealth});
    final head = switch (level) {
      VerdictLevel.sure => tr('combatVerdictText:headSure'),
      VerdictLevel.probable => tr('combatVerdictText:headProbable'),
      VerdictLevel.risky => tr('combatVerdictText:headRisky'),
      VerdictLevel.loss => tr('combatVerdictText:headLoss'),
    };
    String pc(double f) => '${f >= 1 ? '+' : '−'}${((f - 1).abs() * 100).round()} %';
    final inf = <VerdictInfluence>[];
    if (b != null) {
      for (final l in b.lines) {
        switch (l.key) {
          case 'tech':
            inf.add(VerdictInfluence(tr('combatVerdictText:researchMastery', args: {'percent': pc(l.factor)}), true));
          case 'rank':
            inf.add(VerdictInfluence(tr('combatVerdictText:rank', args: {'percent': pc(l.factor)}), true));
          case 'kind':
            inf.add(VerdictInfluence(
                tr('combatVerdictText:counter', args: {'factor': UnitCounterLines.factorText(l.factor)}), l.factor >= 1));
          case 'laser':
            inf.add(VerdictInfluence(tr('combatVerdictText:laserDefence', args: {'percent': pc(l.factor)}), false));
          case 'garrison':
          case 'era':
          case 'defender_rank':
            inf.add(VerdictInfluence(tr('combatVerdictText:influenceMinus', args: {'label': breakdownLabel(b, l), 'points': l.points * 5}), false));
        }
      }
    }
    // A tower, fortress or city: where the breach is and what a capture changes.
    final knownSplash = b == null || b.splash.isEmpty
        ? 0
        : CombatSystem.splashTargets(Perception.of(state, attacker.ownerID), attacker, target!).length;
    final notes = <String>[
      ...odds.facts,
      if (knownSplash == 1) tr('combatVerdictText:alsoHits', count: knownSplash),
      if (knownSplash > 1) tr('combatVerdictText:alsoHits', count: knownSplash),
      if (attacker.spec.role == CombatRole.gas)
        tr('combatVerdictText:chemicalAttack'),
      if (odds.breachBelow != null && !odds.captured && !odds.destroyed)
        if (odds.breachBefore && !odds.canTake)
          tr('combatVerdictText:alreadyInBreach')
        else if (odds.breachBefore)
          tr('combatVerdictText:inBreachTakes')
        else if (odds.breachAfter)
          tr('combatVerdictText:opensBreach')
        else
          tr('combatVerdictText:breachBelowThen', args: {'health': shortAmount(odds.breachBelow!)}),
    ];
    return CombatVerdict(level, head, result, risk, inf, b,
        notes: notes,
        captures: odds.captured,
        shortResult: falls ? null : tr('combatVerdictText:shortSurvives', args: {'after': odds.healthAfter, 'max': odds.maxHealth}),
        shortRisk: falls || strike == null
            ? null
            : tr('combatVerdictText:shortStrike', args: {'strike': strike, 'health': attacker.currentHealth}));
  }

  Color get color => switch (level) {
        VerdictLevel.sure => HudStyle.good,
        VerdictLevel.probable => const Color(0xFFB7D96A),
        VerdictLevel.risky => const Color(0xFFE8C25A),
        VerdictLevel.loss => HudStyle.bad,
      };

  IconData get icon => switch (level) {
        VerdictLevel.sure => Icons.check_circle,
        VerdictLevel.probable => Icons.check_circle_outline,
        VerdictLevel.risky => Icons.warning_amber_rounded,
        VerdictLevel.loss => Icons.cancel,
      };
}

/// The card over the action panel while a fighting unit is selected: one
/// verdict for the chosen target (colour, word and sign), the figures behind
/// it on "Why?", and an Attack button that is always there. With several
/// targets a row of chips picks the one.
class CombatVerdictCard extends StatefulWidget {
  final GameState state;
  final Unit attacker;
  final List<CombatOdds> odds;
  final ValueChanged<Position>? onLookAt;

  /// Attacks the target (the game's own attack command).
  final ValueChanged<Position>? onAttack;

  /// The target the verdict is about is shown on the map (a ring); the card
  /// says which one it is.
  final ValueChanged<Position?>? onTarget;

  /// The chosen target and the choice of another one (with several).
  /// (without them the card holds its target itself and has no close button)
  final Position? target;
  final ValueChanged<Position>? onTargetChosen;
  final VoidCallback? onClose;

  const CombatVerdictCard(
      {super.key,
      required this.state,
      required this.attacker,
      required this.odds,
      this.target,
      this.onTargetChosen,
      this.onClose,
      this.onLookAt,
      this.onAttack,
      this.onTarget});

  @override
  State<CombatVerdictCard> createState() => _CombatVerdictCardState();
}

class _CombatVerdictCardState extends State<CombatVerdictCard> {
  bool _why = false;
  Position? _chosen;

  Position get _target => widget.target ?? _chosen ?? widget.odds.first.at;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTarget?.call(_target);
    });
  }

  @override
  void didUpdateWidget(CombatVerdictCard old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onTarget?.call(_target);
      });
    }
  }

  @override
  void dispose() {
    widget.onTarget?.call(null);
    super.dispose();
  }

  /// "Knight 118" (and the place when two look the same).
  String _label(int n) {
    final o = widget.odds[n];
    final same = widget.odds.where((x) => x.name == o.name && x.healthBefore == o.healthBefore).length > 1;
    return same
        ? context.t('combatVerdict:labelAt', args: {'name': o.nameIn(context), 'health': o.healthBefore, 'x': o.at.x, 'y': o.at.y})
        : context.t('combatVerdict:label', args: {'name': o.nameIn(context), 'health': o.healthBefore});
  }

  @override
  Widget build(BuildContext context) {
    final odds = widget.odds;
    final i = math.max(0, odds.indexWhere((o) => o.at == _target));
    final o = odds[i];
    final v = CombatVerdict.of(widget.state, widget.attacker, o);
    final size = MediaQuery.sizeOf(context);
    // A phone held sideways: a low card, the calculation opens apart.
    final low = size.height < 560;
    final attack = FilledButton.icon(
      key: const ValueKey('attackButton'),
      style: FilledButton.styleFrom(
        backgroundColor: v.level == VerdictLevel.loss ? const Color(0xFF8E3A3A) : const Color(0xFFB8454F),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        visualDensity: VisualDensity.standard,
        shape: const StadiumBorder(),
      ),
      onPressed: widget.onAttack == null ? null : () => widget.onAttack!(o.at),
      icon: Icon(v.captures ? Icons.flag_rounded : Icons.gps_fixed, size: 20),
      label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(_attackLabel(context, v), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w800))),
    );
    final whyButton = OutlinedButton(
      key: const ValueKey('whyButton'),
      style: OutlinedButton.styleFrom(
          foregroundColor: HudStyle.text,
          side: const BorderSide(color: HudStyle.rim),
          minimumSize: const Size(64, 48),
          visualDensity: VisualDensity.standard,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: const StadiumBorder()),
      onPressed: low ? () => _showWhy(context, v, o, attack: attack) : () => setState(() => _why = !_why),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(context.t('combatVerdict:why'), style: const TextStyle(fontWeight: FontWeight.w700)),
          Icon(_why && !low ? Icons.expand_less : Icons.expand_more),
        ]),
      ),
    );
    final targets = odds.length < 2
        ? null
        : PopupMenuButton<int>(
            key: const ValueKey('targetMenu'),
            tooltip: context.t('combatVerdict:chooseTarget'),
            onSelected: (n) {
              setState(() => _chosen = odds[n].at);
              widget.onTargetChosen?.call(odds[n].at);
              if (widget.onTargetChosen == null) widget.onTarget?.call(odds[n].at);
              widget.onLookAt?.call(odds[n].at);
            },
            itemBuilder: (_) => [
              for (var n = 0; n < odds.length; n++)
                PopupMenuItem(value: n, key: ValueKey('target-$n'), height: 48, child: Text(_label(n))),
            ],
            child: Container(
              height: 48,
              constraints: const BoxConstraints(minWidth: 64),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24), border: Border.all(color: HudStyle.rim)),
              // (never made smaller: a long name takes two lines)
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.gps_fixed, size: 18, color: HudStyle.bad),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(_label(i),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.1)),
                ),
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
          );
    final badge = Container(
      width: 34,
      height: 34,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(shape: BoxShape.circle, color: v.color.withValues(alpha: 0.16)),
      child: Icon(v.icon, color: v.color, size: 22),
    );
    Widget headline() => Text(v.headline,
        key: const ValueKey('verdictHeadline'), style: TextStyle(color: v.color, fontSize: low ? 17 : 19, fontWeight: FontWeight.w800));
    Widget result() => Text(v.result, key: const ValueKey('verdictResult'), style: const TextStyle(color: HudStyle.text, fontSize: 13.5));
    Widget risk() => Text(v.risk,
        key: const ValueKey('verdictRisk'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            color: v.level == VerdictLevel.sure || v.level == VerdictLevel.probable ? HudStyle.muted : v.color,
            fontSize: 13.5,
            fontWeight: FontWeight.w600));
    Widget notes() => v.notes.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(key: const ValueKey('verdictNotes'), crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final n in v.notes)
                Text(n, style: TextStyle(color: v.captures ? HudStyle.gold : HudStyle.muted, fontSize: 13, height: 1.3)),
            ]),
          );
    Widget influences() => v.influences.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 14, runSpacing: 2, children: [
              for (final f in v.influences)
                Text.rich(TextSpan(children: [
                  WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(f.good ? Icons.arrow_drop_up : Icons.arrow_drop_down, color: f.good ? HudStyle.good : HudStyle.bad, size: 22)),
                  TextSpan(text: f.label),
                ]), style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
            ]),
          );

    final close = widget.onClose == null ? const SizedBox(width: 8, height: HudStyle.touch) : IconButton(
      key: const ValueKey('verdictClose'),
      tooltip: context.t('common:close'),
      onPressed: widget.onClose,
      icon: const Icon(Icons.close, color: HudStyle.muted),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
    );
    // Sideways there is little height: the buttons stand beside the words, the close button in the other top corner.
    if (low) {
      // (no sign beside the word: the word keeps its size)
      final lowAttack = FilledButton(
        key: const ValueKey('attackButton'),
        style: FilledButton.styleFrom(
            backgroundColor: v.level == VerdictLevel.loss ? const Color(0xFF8E3A3A) : const Color(0xFFB8454F),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            visualDensity: VisualDensity.standard,
            shape: const StadiumBorder()),
        onPressed: widget.onAttack == null ? null : () => widget.onAttack!(o.at),
        child: Text(_attackLabel(context, v),
            maxLines: 2,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.05)),
      );
      return HudPanel(
        key: const ValueKey('combatVerdict'),
        padding: const EdgeInsets.fromLTRB(2, 2, 6, 2),
        color: HudStyle.panelSolid,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [close, Expanded(child: headline())]),
              Flexible(
                child: ScrollHint(
                  padding: const EdgeInsets.only(left: 8, right: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // What it can cost stands first: it must not be the line that is scrolled away.
                    Text(v.shortRisk,
                        key: const ValueKey('verdictRisk'),
                        style: TextStyle(color: v.color, fontSize: 13, fontWeight: FontWeight.w600)),
                    Text(v.shortResult,
                        key: const ValueKey('verdictResult'), style: const TextStyle(color: HudStyle.text, fontSize: 13.5)),
                    notes(),
                    if (targets != null) Padding(padding: const EdgeInsets.only(top: 4), child: targets),
                  ]),
                ),
              ),
            ]),
          ),
          SizedBox(
            width: 108,
            // (scrolls too where a march or large text leave it very little height)
            child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 2),
              SizedBox(height: HudStyle.touch, child: lowAttack),
              const SizedBox(height: 4),
              SizedBox(height: HudStyle.touch, child: whyButton),
            ]),
          )),
        ]),
      );
    }
    return HudPanel(
      key: const ValueKey('combatVerdict'),
      padding: const EdgeInsets.fromLTRB(10, 2, 4, 8),
      color: HudStyle.panelSolid,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 760, maxHeight: size.height * 0.62),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // The close button stands in the corner, away from "Attack".
          Row(children: [
            badge,
            Expanded(child: headline()),
            close,
          ]),
          // What scrolls: the verdict and, on Why?, the calculation.
          Flexible(
            child: ScrollHint(
              padding: const EdgeInsets.only(right: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                result(),
                notes(),
                risk(),
                influences(),
                if (_why && v.breakdown != null) _calculation(v.breakdown!),
              ]),
            ),
          ),
          const SizedBox(height: 6),
          // What stays: the target and the buttons.
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (targets != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: targets),
              Row(children: [
                SizedBox(width: 92, child: whyButton),
                const SizedBox(width: 8),
                Expanded(child: attack),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _attackLabel(BuildContext context, CombatVerdict v) => v.captures
      ? context.t('combatVerdict:capture')
      : v.level == VerdictLevel.loss
          ? context.t('combatVerdict:attackAnyway')
          : context.t('combatVerdict:attack');

  /// The calculation apart (slim bar): its own dialog, the buttons below it.
  void _showWhy(BuildContext context, CombatVerdict v, CombatOdds o, {required Widget attack}) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: HudStyle.panelSolid,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
          child: Column(key: const ValueKey('whyDialog'), mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                Icon(v.icon, color: v.color),
                const SizedBox(width: 8),
                Expanded(child: Text(context.t('combatVerdict:whyTitle', args: {'headline': v.headline, 'name': o.name}), style: TextStyle(color: v.color, fontSize: 18, fontWeight: FontWeight.w800))),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(v.result, style: const TextStyle(color: HudStyle.text, fontSize: 14)),
                  for (final n in v.notes)
                    Text(n, style: TextStyle(color: v.captures ? HudStyle.gold : HudStyle.muted, fontSize: 13.5, height: 1.3)),
                  Text(v.risk, style: TextStyle(color: v.color, fontSize: 14, fontWeight: FontWeight.w600)),
                  influences(v),
                  if (v.breakdown != null) _calculation(v.breakdown!),
                ]),
              ),
            ),
            const Divider(height: 1, color: HudStyle.rim),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(
                    key: const ValueKey('whyClose'),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(context.t('common:close'))),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: v.level == VerdictLevel.loss ? const Color(0xFF8E3A3A) : const Color(0xFFB8454F),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      visualDensity: VisualDensity.standard,
                      shape: const StadiumBorder()),
                  onPressed: widget.onAttack == null
                      ? null
                      : () {
                          Navigator.of(dialogContext).pop();
                          widget.onAttack!(o.at);
                        },
                  icon: Icon(v.captures ? Icons.flag_rounded : Icons.gps_fixed, size: 20),
                  label: Text(_attackLabel(context, v), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget influences(CombatVerdict v) => v.influences.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 14, runSpacing: 2, children: [
            for (final f in v.influences)
              Text.rich(TextSpan(children: [
                  WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(f.good ? Icons.arrow_drop_up : Icons.arrow_drop_down, color: f.good ? HudStyle.good : HudStyle.bad, size: 22)),
                  TextSpan(text: f.label),
                ]), style: const TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
          ]),
        );

  /// The calculation line by line, as the game does it.
  Widget _calculation(AttackBreakdown b) {
    String pc(double f) => '${f >= 1 ? '+' : '−'}${((f - 1).abs() * 100).round()} %';
    Widget row(String label, String value, {Color? color, bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(label, style: TextStyle(color: HudStyle.text, fontSize: 13.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w400))),
            Text(value, style: TextStyle(color: color ?? HudStyle.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ]),
        );
    return Container(
      key: const ValueKey('calculation'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in b.lines)
          switch (l.key) {
            'base' => row(context.t('combatVerdict:baseValue', args: {'label': breakdownLabel(b, l)}), '${l.value}', bold: true),
            'defence' => row(context.t('combatVerdict:ofTarget', args: {'label': breakdownLabel(b, l)}),
                context.t('combatVerdict:points', args: {'points': l.points})),
            'garrison' || 'era' || 'defender_rank' => row(breakdownLabel(b, l), context.t('combatVerdict:defence', args: {'points': l.points}), color: HudStyle.bad),
            'cap' => row(breakdownLabel(b, l), '', color: HudStyle.muted),
            'tech' => row(context.t('combatVerdict:researchMastery'), pc(l.factor), color: l.factor >= 1 ? HudStyle.good : HudStyle.bad),
            'kind' => row(context.t('combatVerdict:counter'), 'x${UnitCounterLines.factorText(l.factor)}',
                color: l.factor >= 1 ? HudStyle.good : HudStyle.bad),
            'rank' || 'sword' => row(breakdownLabel(b, l), pc(l.factor), color: l.factor >= 1 ? HudStyle.good : HudStyle.bad),
            'defender_tech' => row(breakdownLabel(b, l), pc(l.factor), color: HudStyle.bad),
            _ => row(breakdownLabel(b, l), ''),
          },
        const Divider(height: 10, color: HudStyle.rim),
        row(context.t('combatVerdict:damage'), '${b.damage}', bold: true),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(context.t('combatVerdict:calcNote'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ),
        if (b.attackerRank != UnitRank.recruit || b.defenderRank != UnitRank.recruit)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              RankMark(b.attackerRank, size: 18, showRecruit: true),
              const SizedBox(width: 4),
              Text(context.t('combatVerdict:youRank', args: {'rank': rankLabel(context, b.attackerRank)}),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              const SizedBox(width: 14),
              RankMark(b.defenderRank, size: 18, showRecruit: true),
              const SizedBox(width: 4),
              Text(context.t('combatVerdict:targetRank', args: {'rank': rankLabel(context, b.defenderRank)}),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ]),
          ),
      ]),
    );
  }
}
