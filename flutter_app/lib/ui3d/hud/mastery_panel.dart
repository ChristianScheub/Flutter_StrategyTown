// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import '../../utils/amounts.dart';
import '../../services/settings_service.dart';
import 'era_help.dart';
import 'feel.dart';
import 'hud_style.dart';
import 'model_icon.dart' show ResourceIcon;

/// What the mastery screens read from the game (nothing here changes it).
abstract final class MasteryView {
  /// Universities of [me]: (free, all). A university that researches a
  /// technology or a mastery level is not free.
  static (int, int) slots(GameState state, String me) {
    final r = state.researchOf(me);
    final unis = [for (final b in state.buildings) if (b.ownerID == me && b.type == BuildingType.university) b];
    return (unis.where((u) => !r.busy(u.id)).length, unis.length);
  }

  /// The lines the player can buy now, the one with the most units first
  /// (the recommended one is the first of them), ties by the order of the table.
  static MasteryLine? recommended(GameState state, String me) {
    MasteryLine? best;
    var most = -1;
    for (final s in MasteryRules.overview(state, me)) {
      if (!s.canBuy) continue;
      final n = unitsInLine(state, me, s.line);
      if (n > most) (best, most) = (s.line, n);
    }
    return best;
  }

  /// How many things of [line] [me] has: units, or towers and fortresses.
  static int unitsInLine(GameState state, String me, MasteryLine line) {
    if (line == MasteryLine.fortification) {
      return state.buildings.where((b) => b.ownerID == me && MasteryRules.isTower(b.type)).length;
    }
    final types = MasteryRules.unitsOf(line);
    return state.units.where((u) => u.ownerID == me && types.contains(u.type)).length;
  }

  /// The rows of the table that cannot be bought (none at the moment).
  static List<MasteryLineInfo> locked() => [for (final i in MasteryRules.lines) if (!i.available) i];

  /// Own towers and wall pieces: where fortification mastery works at all.
  static (int, int) fortifications(GameState state, String me) {
    var towers = 0, walls = 0;
    for (final b in state.buildings) {
      if (b.ownerID != me) continue;
      if (MasteryRules.isTower(b.type)) {
        towers++;
      } else if (b.type == BuildingType.wall) {
        walls++;
      }
    }
    return (towers, walls);
  }

  /// "+32 % attack · +32 % health" for what a line gives now, from the logic's values.
  static String effectNow(MasteryStatus s) => effectWords(s.effect, s.line, s.level);

  static String effectWords(MasteryEffect e, MasteryLine line, int level) {
    String pc(double v) => '+${(v * 100).round()} %';
    if (level == 0) return 'No bonus yet';
    return switch (line) {
      MasteryLine.fortification => 'Tower ${pc(e.towerDamage)} damage, health · Wall ${pc(e.wallHealth)} health',
      MasteryLine.siege => '${pc(e.attack)} attack, health, building damage',
      _ => '${pc(e.attack)} attack · ${pc(e.health)} health',
    };
  }

  /// The short reason on a button that cannot be pressed.
  static String shortReason(GameState state, String me, MasteryStatus s) {
    final e = s.blocker;
    if (e == null) return '';
    switch (e) {
      case ActionError.notEnoughResources:
        final have = state.getPlayerResources(me);
        for (final c in s.nextCost.entries) {
          if (have.getAmount(c.key) < c.value) return '${_cap(c.key.name)} missing';
        }
        return 'Not enough';
      case ActionError.masteryCapReached:
        return 'Needs era ${EraRules.romanOf(MasteryRules.tierOf(s.nextLevel ?? 1))}';
      case ActionError.masteryRunning:
        return 'Researching';
      case ActionError.universityBusy:
        return s.waitRounds > 0 ? 'Slot free in ${s.waitRounds} R' : 'Slot busy';
      case ActionError.noLibrary:
        return 'Needs a library';
      case ActionError.noUniversity:
        return 'Needs a university';
      case ActionError.masteryMaxLevel:
        return 'Highest level';
      case ActionError.masteryTailNeedsTen:
        return 'Needs level ${MasteryRules.mainLevels}';
      default:
        return s.reason ?? e.name;
    }
  }

  static String _cap(String s) => s[0].toUpperCase() + s.substring(1);
}

/// The mastery of the lines: level, what it gives, what the next level
/// costs, takes and why it cannot be bought; a tap on the button opens the
/// purchase with its details. A row of the table that is not open
/// ([MasteryLineInfo.available]) is shown locked (none at the moment).
class MasteryPanel extends ConsumerStatefulWidget {
  const MasteryPanel({super.key});

  @override
  ConsumerState<MasteryPanel> createState() => _MasteryPanelState();
}

class _MasteryPanelState extends ConsumerState<MasteryPanel> {
  /// The hint about the research slot (until "Understood").
  bool _tip = false;

  @override
  void initState() {
    super.initState();
    SettingsService.loadCoachSeen('slot').then((seen) {
      if (!seen && mounted) setState(() => _tip = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final lines = [for (final s in MasteryRules.overview(state, me)) if (MasteryRules.info(s.line).available) s];
    final star = MasteryView.recommended(state, me);
    final width = MediaQuery.sizeOf(context).width;
    final cards = [for (final s in lines) _MasteryCard(status: s, star: s.line == star)];
    final lockedInfo = MasteryView.locked();
    final stock = state.getPlayerResources(me);
    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (lockedInfo.isNotEmpty)
          Row(key: const ValueKey('masteryLocked'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lock_outline, size: 20, color: HudStyle.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  [for (final i in lockedInfo) '${i.name}: ${(i.lockedReason ?? 'planned').replaceFirst('Arrives with', 'arrives with')}'].join(' · '),
                  style: const TextStyle(color: HudStyle.text, fontSize: 14)),
            ),
          ]),
        const SizedBox(height: 10),
        // What the next levels do for the army (units of the line, health before and after).
        Container(
          key: const ValueKey('masteryArmy'),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: HudStyle.rim)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('YOUR ARMY', style: TextStyle(color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            for (final s in lines)
              if (s.nextLevel != null && MasteryView.unitsInLine(state, me, s.line) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${s.name}: ${MasteryBuyDialog.armyEffect(state, me, s)}',
                      style: const TextStyle(color: HudStyle.text, fontSize: 13)),
                ),
          ]),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Stock', style: TextStyle(color: HudStyle.muted, fontSize: 14)),
          for (final t in [ResourceType.wood, ResourceType.stone, ResourceType.iron])
            Row(mainAxisSize: MainAxisSize.min, children: [
              ResourceIcon(t, size: 16),
              const SizedBox(width: 4),
              Text('${stock.getAmount(t)}', style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w600)),
            ]),
        ]),
      ]),
    );
    return _FadeEdge(child: SingleChildScrollView(
      key: const ValueKey('masteryPanel'),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_tip)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: CoachCard(
                title: 'Research slot',
                text: 'A mastery level is researched at a university, like a technology. While it runs, that university researches nothing else.',
                onUnderstood: () {
                  SettingsService.saveCoachSeen('slot');
                  setState(() => _tip = false);
                },
              ),
            ),
          ),
        if (width >= 700)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(children: [for (var i = 0; i < cards.length; i += 2) cards[i]])),
            const SizedBox(width: 10),
            Expanded(child: Column(children: [for (var i = 1; i < cards.length; i += 2) cards[i], footer])),
          ])
        else ...[...cards, footer],
      ]),
    ));
  }
}

/// A soft fade at the bottom edge of a scrolling panel: there is more below.
class _FadeEdge extends StatelessWidget {
  final Widget child;
  const _FadeEdge({required this.child});

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: child),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 22,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00131A24), Color(0xE6131A24)],
                ),
              ),
            ),
          ),
        ),
      ]);
}

class _MasteryCard extends ConsumerStatefulWidget {
  final MasteryStatus status;
  final bool star;
  const _MasteryCard({required this.status, required this.star});

  @override
  ConsumerState<_MasteryCard> createState() => _MasteryCardState();
}

class _MasteryCardState extends ConsumerState<_MasteryCard> {
  /// A level was just reached: the new pip fills with a pop and the card glows for a moment.
  bool _flash = false;

  @override
  void didUpdateWidget(covariant _MasteryCard old) {
    super.didUpdateWidget(old);
    if (widget.status.level > old.status.level) {
      Feel.medium();
      _flash = true;
      Future<void>.delayed(const Duration(milliseconds: 1100), () {
        if (mounted) setState(() => _flash = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status, star = widget.star;
    final s = status;
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final stock = state.getPlayerResources(me);
    final canBuy = s.canBuy && s.nextLevel != null;
    final running = s.running;
    final short = MasteryView.shortReason(state, me, s);
    final shown = s.eraCap < MasteryRules.mainLevels ? s.eraCap : MasteryRules.mainLevels;
    final pips = s.level >= MasteryRules.mainLevels
        ? Text('Late phase · level ${s.level}/${MasteryRules.maxLevel}',
            key: ValueKey('late-${s.line.name}'), style: const TextStyle(color: HudStyle.gold, fontSize: 13, fontWeight: FontWeight.w700))
        : Wrap(spacing: 3, children: [
            for (var i = 1; i <= shown; i++)
              AnimatedScale(
                scale: _flash && i == s.level ? 1.5 : 1,
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 400),
                  width: 14,
                  height: 10,
                  decoration: BoxDecoration(
                    color: i <= s.level ? HudStyle.gold : Colors.transparent,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: i <= s.level ? HudStyle.gold : HudStyle.muted),
                  ),
                ),
              ),
          ]);
    return AnimatedContainer(
      key: ValueKey('mastery-${s.line.name}'),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 400),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: _flash ? const Color(0x33E3C27E) : const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _flash || (star && canBuy) ? HudStyle.gold.withValues(alpha: 0.8) : HudStyle.rim, width: _flash ? 2 : 1),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(s.name, style: const TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w800)),
              pips,
              Text('level ${s.level}/${s.eraCap < MasteryRules.mainLevels ? s.eraCap : s.level >= MasteryRules.mainLevels ? MasteryRules.maxLevel : MasteryRules.mainLevels}',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ]),
            const SizedBox(height: 2),
            Text(MasteryView.effectNow(s), style: const TextStyle(color: HudStyle.good, fontSize: 14, fontWeight: FontWeight.w600)),
            if (star && canBuy)
              Text('Recommended: your largest force',
                  key: ValueKey('recommended-${s.line.name}'), style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
            const SizedBox(height: 4),
            if (running != null) ...[
              Text('Level ${running.level} is being researched · ${running.turnsLeft} R left',
                  key: ValueKey('running-${s.line.name}'), style: const TextStyle(color: Color(0xFF64B5F6), fontSize: 13.5, fontWeight: FontWeight.w600)),
            ] else if (s.nextLevel != null)
              Wrap(spacing: 12, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final c in s.nextCost.entries)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    ResourceIcon(c.key, size: 16),
                    const SizedBox(width: 3),
                    Text(shortCost(c.value),
                        style: TextStyle(
                            color: stock.getAmount(c.key) >= c.value ? HudStyle.text : HudStyle.bad,
                            fontWeight: FontWeight.w600,
                            fontSize: 14)),
                  ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.hourglass_bottom, size: 15, color: HudStyle.muted),
                  const SizedBox(width: 3),
                  Text('${s.nextTurns ?? MasteryRules.baseTurnsOf(s.nextLevel!)} R',
                      style: const TextStyle(color: HudStyle.muted, fontSize: 14)),
                ]),
              ]),
          ]),
        ),
        const SizedBox(width: 8),
        if (s.nextLevel != null && running == null)
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 118),
            child: FilledButton(
              key: ValueKey('buy-${s.line.name}'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(118, HudStyle.touch),
                backgroundColor: canBuy ? (star ? HudStyle.gold : const Color(0xFF2A3546)) : const Color(0x22FFFFFF),
                foregroundColor: canBuy ? (star ? const Color(0xFF241A08) : HudStyle.text) : HudStyle.muted,
                side: BorderSide(color: canBuy && !star ? HudStyle.rim : Colors.transparent),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
              onPressed: canBuy ? () => MasteryBuyDialog.show(context, s.line) : null,
              child: Text(canBuy ? '+ Level ${s.nextLevel}' : short,
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ),
          ),
      ]),
    );
  }
}

/// "Infantry: buy level 5?": cost (and what is left), duration, the research
/// slot, and what it does for the army. The buttons stay at the bottom, the
/// rest scrolls.
class MasteryBuyDialog extends ConsumerWidget {
  final MasteryLine line;
  const MasteryBuyDialog({super.key, required this.line});

  static Future<void> show(BuildContext context, MasteryLine line) => showDialog<void>(
        context: context,
        builder: (c) => HudStyle.themed(
          c,
          Dialog(
            backgroundColor: HudStyle.panelSolid,
            insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 520),
              child: MasteryBuyDialog(line: line),
            ),
          ),
        ),
      );

  /// What the level does for the army: the units of the line (their health
  /// before and after, by the rule of the game: scaled by (1 + share after) /
  /// (1 + share before)), or the towers and walls for fortification.
  static String armyEffect(GameState state, String me, MasteryStatus s) {
    final next = s.nextLevel ?? s.level;
    final before = MasteryRules.shareAt(s.level), after = MasteryRules.shareAt(next);
    if (s.line == MasteryLine.fortification) {
      final (towers, walls) = MasteryView.fortifications(state, me);
      if (towers == 0 && walls == 0) return 'You have no towers or walls yet: no effect until you build some.';
      return 'Your $towers ${towers == 1 ? 'tower' : 'towers'} and $walls wall ${walls == 1 ? 'piece' : 'pieces'} '
          'get +${((after - before) * 100).round()} % health'
          '${towers > 0 ? ', the towers +${((after - before) * 100).round()} % damage' : ''}.';
    }
    final units = [for (final u in state.units) if (u.ownerID == me && s.units.contains(u.type)) u];
    if (units.isEmpty) return 'You have no ${s.name.toLowerCase()} units yet: no effect until you train some.';
    final hp = units.fold(0, (a, u) => a + u.maxHealth);
    final hpAfter = (hp * (1 + after) / (1 + before)).round();
    return '${units.length} ${units.length == 1 ? 'unit' : 'units'}: health $hp → $hpAfter, attack +${((after - before) * 100).round()} %.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameStateProvider);
    final me = state.currentPlayerId;
    final s = MasteryRules.status(state, me, line);
    final next = s.nextLevel;
    final stock = state.getPlayerResources(me);
    Widget row(String label, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 84, child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 14))),
            Expanded(child: child),
          ]),
        );
    final (free, all) = MasteryView.slots(state, me);
    final cost = Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final c in s.nextCost.entries)
        Row(mainAxisSize: MainAxisSize.min, children: [
          ResourceIcon(c.key, size: 18),
          const SizedBox(width: 4),
          Text(shortCost(c.value), style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800)),
        ]),
      Text('then ${[for (final c in s.nextCost.entries) shortAmount(stock.getAmount(c.key) - c.value)].join(' · ')}',
          key: const ValueKey('masteryAfter'), style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
    ]);
    return Column(key: const ValueKey('masteryBuy'), mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: Row(children: [
          const Icon(Icons.shield, color: HudStyle.gold),
          const SizedBox(width: 10),
          Expanded(
              child: Text('${s.name}: buy level ${next ?? '-'}?',
                  style: const TextStyle(color: HudStyle.gold, fontSize: 20, fontWeight: FontWeight.w800))),
        ]),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: next == null
              ? const Text('Nothing to buy.')
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  row('Cost', cost),
                  row('Duration', Text('${s.nextTurns ?? MasteryRules.baseTurnsOf(next)} rounds',
                      style: const TextStyle(color: HudStyle.text, fontSize: 16, fontWeight: FontWeight.w800))),
                  row(
                      'Slot',
                      Text(
                          s.canBuy || s.blocker == ActionError.notEnoughResources
                              ? 'A university is free ($free of $all). It researches nothing else meanwhile.'
                              : s.reason ?? '',
                          key: const ValueKey('masterySlot'),
                          style: TextStyle(color: s.canBuy ? HudStyle.good : HudStyle.bad, fontSize: 14, fontWeight: FontWeight.w600))),
                  row('Effect', Text('${s.effectText}.\n${armyEffect(state, me, s)}',
                      key: const ValueKey('masteryEffect'), style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3))),
                ]),
        ),
      ),
      const Divider(height: 1, color: HudStyle.rim),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(key: const ValueKey('masteryCancel'), onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton(
            key: const ValueKey('masteryConfirm'),
            style: FilledButton.styleFrom(
                backgroundColor: HudStyle.gold,
                foregroundColor: const Color(0xFF241A08),
                minimumSize: const Size(0, HudStyle.touch),
                shape: const StadiumBorder()),
            onPressed: next == null || !s.canBuy
                ? null
                : () {
                    final result = ref.read(gameControllerProvider).dispatch(BuyMastery(me, line.name, level: next));
                    final messenger = ScaffoldMessenger.maybeOf(context);
                    Navigator.of(context).pop();
                    if (!result.ok) messenger?.showSnackBar(SnackBar(content: Text('Not possible: ${result.error?.name}')));
                  },
            child: Text('Buy · ${s.nextTurns ?? (next == null ? 0 : MasteryRules.baseTurnsOf(next))} R',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    ]);
  }
}

/// What the words of mastery mean ("?").
abstract final class MasteryHelp {
  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: HudStyle.panelSolid,
          insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ConstrainedBox(
            key: const ValueKey('masteryHelp'),
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
                child: Row(children: [
                  const Expanded(
                      child: Text('Mastery: what the words mean',
                          style: TextStyle(color: HudStyle.text, fontSize: 20, fontWeight: FontWeight.w800))),
                  IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.of(dialogContext).pop()),
                ]),
              ),
              Flexible(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
                  _item('Level', 'Each level of a line adds ${(MasteryRules.perLevel * 100).round()} % attack and health to its units.'),
                  _item('Max level',
                      'Two levels per era you have reached (${MasteryRules.levelsPerEra} x era). Technologies and mastery together add at most +${(MasteryRules.attackCap * 100).round()} % attack.'),
                  _item('Late phase',
                      'From level ${MasteryRules.mainLevels} on a level adds ${(MasteryRules.perTailLevel * 100).round()} %, with no era limit, up to level ${MasteryRules.maxLevel}.'),
                  _item('Research slot', 'A level is researched at a university, like a technology. While it runs, that university researches nothing else.'),
                  _item('Era gift', 'On entering a new era you get one free level in a line you choose. It is instant and needs no slot.'),
                ]),
              ),
            ]),
          ),
        ),
      );

  static Widget _item(String title, String text) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: HudStyle.gold, fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, height: 1.3)),
        ]),
      );
}
