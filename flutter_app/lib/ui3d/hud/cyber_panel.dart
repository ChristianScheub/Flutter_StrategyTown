// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';

/// What the research of one university of a hacked player is doing (arsenal concept 6.2.5 rule 3, "cyber espionage"): the technology,
/// how far it has got and how many rounds it still has.
class CyberResearchLine {
  final String tech;
  final int percent;
  final int roundsLeft;
  const CyberResearchLine(this.tech, this.percent, this.roundsLeft);

  /// "Hypersonics, 60 %" (the line of the panel, with the rounds left).
  String get text => '$tech, $percent % · $roundsLeft ${roundsLeft == 1 ? 'round' : 'rounds'} left';
}

/// One player that can be hacked: has `networks`, so it shows in the list.
class CyberTarget {
  final String id;
  final String name;

  /// Why it cannot be hacked now, or null (`CyberRules.check`).
  final ActionError? why;

  /// Rounds until it may be hacked again (0: now).
  final int cooldownLeft;

  /// Rounds that a hack of the viewer on it still runs (0: none; what another player did to it is not the viewer's to know).
  final int hackLeft;

  /// What its universities research, while a hack of the viewer on it runs (otherwise empty): the research of the target is shown to the
  /// player that hacked it, with the hack, and ends with it (6.2.5 rule 3).
  final List<CyberResearchLine> research;

  const CyberTarget({
    required this.id,
    required this.name,
    required this.why,
    required this.cooldownLeft,
    required this.hackLeft,
    required this.research,
  });

  bool get canHack => why == null;
}

/// Everything the Cyber panel shows, worked out from the game state alone (read-only; the panel writes nothing but the command `Hack`).
class CyberView {
  /// The player has a data centre, and has the technology that enables the hack.
  final bool hasDataCentre;
  final bool knowsHack;

  /// What one hack costs.
  final Map<ResourceType, int> price;

  /// How strong a hack on the viewer's research is now, in per mille of its ticks (0: none runs), and for how many rounds more.
  final int drag;
  final int roundsLeft;

  /// How strong a hack on the viewer would be with the technologies it has, in per mille.
  final int dragIfHacked;

  /// The player that hacked the viewer, named only to a viewer with `cryptography` while the hack runs, with or without deep diplomacy
  /// (6.2.5 rule 3, D-70), or null.
  final String? hackedBy;

  /// Whether the viewer has `cryptography`.
  final bool resistant;

  final List<CyberTarget> targets;

  const CyberView({
    required this.hasDataCentre,
    required this.knowsHack,
    required this.price,
    required this.drag,
    required this.roundsLeft,
    required this.dragIfHacked,
    required this.hackedBy,
    required this.resistant,
    required this.targets,
  });

  bool get canHack => hasDataCentre && knowsHack;

  /// "30 %" for a drag in per mille ("7.5 %" at 75).
  static String percent(int permille) {
    final tenths = permille / 10;
    return tenths == tenths.roundToDouble() ? '${tenths.round()} %' : '${tenths.toStringAsFixed(1)} %';
  }

  static CyberView of(GameState state, String me, {TechTree tree = TechTree.standard}) {
    final research = state.researchOf(me);
    final drag = CyberRules.dragOf(state, me, tree: tree);
    final canHack = CyberRules.canHack(state, me, tree: tree);
    String nameOf(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final resistant = research.completed.contains(CyberRules.attributionTech);

    // The author is stored with the hack; `cryptography` lets the victim read it (no deep diplomacy needed, only the incident needs it).
    final culprit = CyberRules.culpritSeenBy(state, me);
    final hackedBy = culprit == null ? null : nameOf(culprit);

    // Only the rivals the player knows (with fog of war: those it sees, `EraRules.visibleRivals`): the others are not listed, so the panel
    // does not tell whether they are online. The state is the real one: `Perception.of` keeps every research record whole.
    final known = CyberRules.knownRivals(state, me);
    final targets = <CyberTarget>[];
    for (final id in state.playerManager.playerIds) {
      if (id == me || state.isEliminated(id) || !known.contains(id)) continue;
      final theirs = state.researchOf(id);
      if (!theirs.completed.contains(CyberRules.onlineTech)) continue;
      // What a hack does to a target is the hacker's to see: the last hack on it (`hackedBy`) shows to the player that made it only.
      final hackLeft = CyberRules.isHacked(theirs, state.turn) && theirs.hackedBy == me ? theirs.hackedUntil - state.turn : 0;
      final lines = <CyberResearchLine>[];
      if (hackLeft > 0 && canHack) {
        for (final a in theirs.active.values) {
          final tech = tree.byId(a.techId);
          if (tech == null) continue;
          final total = ResearchRules.turnsFor(state, id, tech, tree: tree);
          final percent = total <= 0 ? 100 : (100 * (total - a.turnsLeft) / total).round().clamp(0, 100);
          lines.add(CyberResearchLine(tech.name, percent, a.turnsLeft));
        }
      }
      targets.add(CyberTarget(
        id: id,
        name: nameOf(id),
        why: CyberRules.check(state, me, id, tree: tree),
        cooldownLeft: CyberRules.cooldownLeft(state, id),
        hackLeft: hackLeft,
        research: lines,
      ));
    }

    return CyberView(
      hasDataCentre: state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.dataCentre),
      knowsHack: research.completed.any((id) => CyberRules.enablesHack(id, tree: tree)),
      price: CyberRules.priceOf(tree: tree),
      drag: drag,
      roundsLeft: drag > 0 ? research.hackedUntil - state.turn : 0,
      dragIfHacked: CyberRules.baseDragPermille * (CyberRules.maxResistance - CyberRules.resistanceOf(research, tree: tree)) ~/ CyberRules.maxResistance,
      hackedBy: hackedBy,
      resistant: resistant,
      targets: targets,
    );
  }

  /// The line of the research views and the round report for a player whose research is slowed, or null: "Research slowed 30 % for 6 more
  /// rounds, by Borealis" (the culprit only with `cryptography`).
  static String? slowedLine(GameState state, String me, {TechTree tree = TechTree.standard}) {
    final v = of(state, me, tree: tree);
    if (v.drag <= 0) return null;
    final by = v.hackedBy == null ? '' : ', by ${v.hackedBy}';
    return 'Research slowed ${percent(v.drag)} for ${v.roundsLeft} more ${v.roundsLeft == 1 ? 'round' : 'rounds'}$by';
  }

  /// Why [error] stops a hack, in a few words.
  static String whyText(ActionError error, CyberTarget target) => switch (error) {
        ActionError.hackUnavailable => 'Needs a data centre and Cyber warfare',
        ActionError.hackTargetInvalid => 'An ally cannot be hacked',
        ActionError.notOnline => 'Offline',
        ActionError.hackCooldown => 'Again in ${target.cooldownLeft} ${target.cooldownLeft == 1 ? 'round' : 'rounds'}',
        ActionError.notEnoughResources => 'Cannot pay',
        _ => 'Not now',
      };
}

/// The Cyber panel of the data centre (arsenal concept 6.4, stage 4): the players that can be hacked, the price and the cooldown, what a
/// hack on you does and who did it (when you have cryptography), and, while a hack of yours runs, what the research of its target is doing.
class CyberWindow extends ConsumerWidget {
  const CyberWindow({super.key});

  static Future<void> show(BuildContext context) => HudWindow.show(context, const CyberWindow());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final view = CyberView.of(state, me);
    final have = state.getPlayerResources(me);

    Widget price() {
      final spans = <InlineSpan>[];
      for (final e in view.price.entries.where((e) => e.value > 0)) {
        if (spans.isNotEmpty) spans.add(const TextSpan(text: ', '));
        final short = have.getAmount(e.key) < e.value;
        spans.add(TextSpan(
          text: '${shortCost(e.value)} ${e.key.name}',
          style: TextStyle(color: short ? HudStyle.bad : HudStyle.muted, fontWeight: short ? FontWeight.w700 : FontWeight.w400),
        ));
      }
      return Text.rich(TextSpan(children: spans), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5));
    }

    Widget own() {
      if (view.drag > 0) {
        return HudCard(
          key: const ValueKey('cyberOwn'),
          accent: HudStyle.bad,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(CyberView.slowedLine(state, me)!,
                key: const ValueKey('cyberSlowed'),
                style: const TextStyle(color: HudStyle.bad, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              view.hackedBy != null
                  ? 'Cryptography named the culprit.'
                  : (view.resistant ? 'The culprit is not known.' : 'Research Cryptography to halve a hack and to see who did it.'),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
            ),
          ]),
        );
      }
      return HudCard(
        key: const ValueKey('cyberOwn'),
        accent: HudStyle.good,
        child: Text(
          'Your research runs at full speed. A hack on you would slow it by ${CyberView.percent(view.dragIfHacked)} for '
          '${CyberRules.hackDuration} rounds${view.resistant ? '' : ' (Cryptography halves it)'}.',
          key: const ValueKey('cyberFull'),
          style: const TextStyle(color: HudStyle.text, fontSize: 13),
        ),
      );
    }

    Widget target(CyberTarget t) {
      final why = t.why;
      return HudCard(
        key: ValueKey('cyberTarget-${t.id}'),
        accent: t.hackLeft > 0 ? HudStyle.gold : HudStyle.rim,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(t.name, style: const TextStyle(color: HudStyle.text, fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            FilledButton.tonal(
              key: ValueKey('cyberHack-${t.id}'),
              onPressed: t.canHack
                  ? () {
                      final result = ref.read(gameControllerProvider).dispatch(Hack(me, t.id));
                      if (!result.ok) {
                        ScaffoldMessenger.maybeOf(context)
                          ?..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text(CyberView.whyText(result.error!, t))));
                      }
                    }
                  : null,
              child: const Text('Hack'),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
            t.hackLeft > 0
                ? 'Hacked: its research is slowed for ${t.hackLeft} more ${t.hackLeft == 1 ? 'round' : 'rounds'}'
                : (why == null ? 'Ready: ${CyberRules.hackDuration} rounds of slower research' : CyberView.whyText(why, t)),
            key: ValueKey('cyberStatus-${t.id}'),
            style: TextStyle(color: t.hackLeft > 0 ? HudStyle.gold : (why == null ? HudStyle.good : HudStyle.muted), fontSize: 12.5),
          ),
          for (final line in t.research)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(children: [
                const Icon(Icons.science_outlined, size: 14, color: HudStyle.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('Research of ${t.name}: ${line.text}',
                      key: ValueKey('cyberResearch-${t.id}-${line.tech}'), style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                ),
              ]),
            ),
        ]),
      );
    }

    return HudWindow(
      title: 'Cyber',
      icon: Icons.security,
      maxWidth: 560,
      child: ListView(
        key: const ValueKey('cyberWindow'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        children: [
          own(),
          if (!view.canHack)
            HudCard(
              key: const ValueKey('cyberMissing'),
              accent: HudStyle.gold,
              child: Text(
                [
                  if (!view.knowsHack) 'Research Cyber warfare to hack.',
                  if (!view.hasDataCentre) 'Build a data centre (Computers) in one of your cities: a hack is made from it.',
                ].join(' '),
                style: const TextStyle(color: HudStyle.text, fontSize: 13),
              ),
            )
          else ...[
            const Text('Hack the research of', style: TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 2),
            Wrap(children: [
              const Text('One hack costs ', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              price(),
            ]),
            const SizedBox(height: 8),
            if (view.targets.isEmpty)
              const Text('Nobody else is online: only a player with Networks can be hacked.',
                  key: ValueKey('cyberNobody'), style: TextStyle(color: HudStyle.muted, fontSize: 12.5))
            else
              for (final t in view.targets) target(t),
            const SizedBox(height: 6),
            Text(
              'A hack slows the universities of its target by ${CyberView.percent(CyberRules.baseDragPermille)} for ${CyberRules.hackDuration} rounds '
              '(half with Cryptography, less with Firewalls); the same player can be hacked again after ${CyberRules.hackCooldown} rounds, and hacks do not stack.',
              style: const TextStyle(color: HudStyle.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
