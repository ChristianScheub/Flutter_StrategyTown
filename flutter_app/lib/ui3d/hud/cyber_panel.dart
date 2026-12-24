// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../utils/amounts.dart';
import 'hud_style.dart';
import 'hud_window.dart';
import '../../l10n/engine_texts.dart';

/// The translated text of this panel; without a context (tests, the round report) the English of the translations file.
String _tr(BuildContext? context, String key, {int? count, Map<String, Object> args = const {}}) =>
    context != null
        ? context.t(key, count: count, args: args)
        : AppTexts.forLocale(const Locale('en')).t(key, count: count, variables: {...args});

/// What the research of one university of a hacked player is doing (arsenal concept 6.2.5 rule 3, "cyber espionage"): the technology,
/// how far it has got and how many rounds it still has.
class CyberResearchLine {
  final String tech;
  final int percent;
  final int roundsLeft;
  /// The technology's id, to name it in the language of the app (null: [tech] is shown).
  final String? techId;

  const CyberResearchLine(this.tech, this.percent, this.roundsLeft, {this.techId});

  /// "Hypersonics, 60 %" (the line of the panel, with the rounds left).
  String get text => textIn(null);

  /// [text] in the language of the app.
  String textIn(BuildContext? context) =>
      _tr(context, 'cyber:researchLine', count: roundsLeft, args: {'tech': techId == null ? tech : techNameIn(context, techId!), 'percent': percent, 'count': roundsLeft});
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

  /// The player that hacked the viewer, named only to a viewer with `cryptography` while the hack runs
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
  static String percent(int permille, {BuildContext? context}) {
    final tenths = permille / 10;
    final value = tenths == tenths.roundToDouble() ? '${tenths.round()}' : tenths.toStringAsFixed(1);
    return _tr(context, 'cyber:percent', args: {'value': value});
  }

  static CyberView of(GameState state, String me, {TechTree tree = TechTree.standard}) {
    final research = state.researchOf(me);
    final drag = CyberRules.dragOf(state, me, tree: tree);
    final canHack = CyberRules.canHack(state, me, tree: tree);
    String nameOf(String id) => state.playerManager.getPlayer(id)?.name ?? id;
    final resistant = research.completed.contains(CyberRules.attributionTech);

    // The author is stored with the hack; `cryptography` lets the victim read it.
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
          lines.add(CyberResearchLine(tech.name, percent, a.turnsLeft, techId: tech.id));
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
  static String? slowedLine(GameState state, String me, {TechTree tree = TechTree.standard, BuildContext? context}) {
    final v = of(state, me, tree: tree);
    if (v.drag <= 0) return null;
    final line = _tr(context, 'cyber:slowed',
        count: v.roundsLeft, args: {'percent': percent(v.drag, context: context), 'count': v.roundsLeft});
    final by = v.hackedBy;
    return by == null ? line : _tr(context, 'cyber:slowedBy', args: {'line': line, 'name': by});
  }

  /// Why [error] stops a hack, in a few words.
  static String whyText(ActionError error, CyberTarget target, {BuildContext? context}) => switch (error) {
        ActionError.hackUnavailable => _tr(context, 'cyber:whyUnavailable'),
        ActionError.hackTargetInvalid => _tr(context, 'cyber:whyAlly'),
        ActionError.notOnline => _tr(context, 'cyber:whyOffline'),
        ActionError.hackCooldown =>
          _tr(context, 'cyber:whyCooldown', count: target.cooldownLeft, args: {'count': target.cooldownLeft}),
        ActionError.notEnoughResources => _tr(context, 'cyber:whyCannotPay'),
        _ => _tr(context, 'cyber:whyNotNow'),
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
          text: '${shortCost(e.value)} ${e.key.wordIn(context)}',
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
            Text(CyberView.slowedLine(state, me, context: context)!,
                key: const ValueKey('cyberSlowed'),
                style: const TextStyle(color: HudStyle.bad, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              view.hackedBy != null
                  ? context.t('cyber:culpritNamed')
                  : (view.resistant ? context.t('cyber:culpritUnknown') : context.t('cyber:researchCrypto')),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
            ),
          ]),
        );
      }
      return HudCard(
        key: const ValueKey('cyberOwn'),
        accent: HudStyle.good,
        child: Text(
          context.t('cyber:fullSpeed', count: CyberRules.hackDuration, args: {
            'percent': CyberView.percent(view.dragIfHacked, context: context),
            'count': CyberRules.hackDuration,
            'halves': view.resistant ? '' : context.t('cyber:cryptoHalves'),
          }),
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
                          ..showSnackBar(SnackBar(content: Text(CyberView.whyText(result.error!, t, context: context))));
                      }
                    }
                  : null,
              child: Text(context.t('cyber:hack')),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
            t.hackLeft > 0
                ? context.t('cyber:hackedFor', count: t.hackLeft, args: {'count': t.hackLeft})
                : (why == null
                    ? context.t('cyber:ready', count: CyberRules.hackDuration, args: {'count': CyberRules.hackDuration})
                    : CyberView.whyText(why, t, context: context)),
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
                  child: Text(context.t('cyber:researchOf', args: {'name': t.name, 'line': line.textIn(context)}),
                      key: ValueKey('cyberResearch-${t.id}-${line.tech}'), style: const TextStyle(color: HudStyle.text, fontSize: 12.5)),
                ),
              ]),
            ),
        ]),
      );
    }

    return HudWindow(
      title: context.t('cyber:title'),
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
                  if (!view.knowsHack) context.t('cyber:needTech'),
                  if (!view.hasDataCentre) context.t('cyber:needDataCentre'),
                ].join(' '),
                style: const TextStyle(color: HudStyle.text, fontSize: 13),
              ),
            )
          else ...[
            Text(context.t('cyber:hackThe'), style: const TextStyle(color: HudStyle.gold, fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 2),
            Wrap(children: [
              Text(context.t('cyber:oneHackCosts'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
              price(),
            ]),
            const SizedBox(height: 8),
            if (view.targets.isEmpty)
              Text(context.t('cyber:nobody'),
                  key: ValueKey('cyberNobody'), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5))
            else
              for (final t in view.targets) target(t),
            const SizedBox(height: 6),
            Text(
              context.t('cyber:footer', count: CyberRules.hackDuration, args: {
                'percent': CyberView.percent(CyberRules.baseDragPermille, context: context),
                'count': CyberRules.hackDuration,
                'cooldown': CyberRules.hackCooldown,
              }),
              style: const TextStyle(color: HudStyle.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
