// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../troops/troop.dart';
import 'combat_3d.dart' show CombatPreview;
import 'fire_stats.dart';
import 'building_fall.dart';
import 'game_hud_3d.dart' show ScrollsItself;
import 'hud_style.dart';
import 'scroll_hint.dart';
import 'selection_bar.dart';
import 'model_icon.dart';
import 'rank_widgets.dart';
import '../../utils/amounts.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/engine_labels.dart';

/// A selected troop (all my units of one kind on one tile): how many there
/// are and can still act, how many the next order goes to, and what tapping
/// the map does with them. One tap on a target or a tile gives the order to
/// all of them, so a large army is moved like one unit.
class TroopPanel3D extends StatefulWidget with ScrollsItself {
  final Troop troop;

  /// What its units are called where that is not their kind's name (a unit of a mission).
  final String? kind;

  /// How many units the next order goes to (null: all ready ones).
  final int? count;
  final ValueChanged<int?> onCount;

  /// Choose one unit of the troop instead.
  final VoidCallback onSingle;
  final VoidCallback onClose;

  /// The mastery of the troop's line (null: it has none) and how to open the
  /// purchase of its next level.
  final MasteryStatus? mastery;
  final VoidCallback? onMastery;

  /// The player has neither a library nor a university: a blocked mastery says both.
  final bool lacksBoth;

  /// How many targets the chosen units can attack now, and what a tap on the chip does (look at the first of them).
  final int targets;
  final VoidCallback? onTargets;

  /// What the troop is under way for (an attack order), over its bar, and "Stop" for it in the bar.
  final Widget? status;
  final VoidCallback? onStop;

  const TroopPanel3D({
    super.key,
    required this.troop,
    this.kind,
    required this.count,
    required this.onCount,
    required this.onSingle,
    required this.onClose,
    this.mastery,
    this.onMastery,
    this.lacksBoth = false,
    this.targets = 0,
    this.onTargets,
    this.status,
    this.onStop,
  });

  @override
  State<TroopPanel3D> createState() => _TroopPanel3DState();
}

class _TroopPanel3DState extends State<TroopPanel3D> {
  /// Everything about the troop is unfolded above the bar.
  bool _info = false;

  @override
  Widget build(BuildContext context) {
    final troop = widget.troop;
    final count = widget.count;
    final onCount = widget.onCount;
    final mastery = widget.mastery;
    final onMastery = widget.onMastery;
    final ready = troop.ready.length;
    final chosen = troop.chosen(count).length;
    final health = troop.maxHealth == 0 ? 0.0 : troop.health / troop.maxHealth;
    final health_ = (health * 100).round();
    final infoPanel = Container(
      key: const ValueKey('infoPanel'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      margin: const EdgeInsets.only(bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: context.t('troopPanel:readyOf', args: {'ready': ready, 'size': troop.size}),
                  style: TextStyle(color: ready > 0 ? HudStyle.gold : HudStyle.muted, fontWeight: FontWeight.w600)),
              TextSpan(
                  text: context.t('troopPanel:healthPercent',
                      args: {'health': shortAmount(troop.health), 'max': shortAmount(troop.maxHealth), 'percent': health_})),
            ]),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
          ),
          // What the whole troop strikes and holds with.
          if (troop.lead?.isCombatUnit ?? false) ...[
            const SizedBox(height: 3),
            FireStats.troop(troop.units, color: HudStyle.muted),
          ],
          const SizedBox(height: 8),
          if (troop.lead != null && VeteranRules.canRank(troop.lead!)) ...[
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 8),
              child: RankSummary(
                  title: context.t('troopPanel:ranks'),
                  counts: troop.units.fold(const RankCounts(), (c, u) => c.plus(VeteranRules.rankOf(u)))),
            ),
          ],
          if (mastery != null && onMastery != null)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 8),
              child: _MasteryLink(status: mastery, lacksBoth: widget.lacksBoth, onTap: onMastery),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: health,
                minHeight: 5,
                backgroundColor: const Color(0x33FFFFFF),
                color: health > 0.5 ? HudStyle.good : HudStyle.bad,
              ),
            ),
          ),
          if (ready > 1) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Slider(
                  value: chosen.toDouble(),
                  min: 1,
                  max: ready.toDouble(),
                  // Steps only for a few; many units slide freely.
                  divisions: ready <= 12 ? ready - 1 : null,
                  label: '$chosen',
                  activeColor: HudStyle.gold,
                  onChanged: (v) => onCount(v.round() >= ready ? null : v.round()),
                ),
              ),
              const SizedBox(width: 6),
            ]),
          ],
          const SizedBox(height: 4),
          Text(
            ready == 0
                ? context.t('troopPanel:allActed')
                : troop.lead?.isCombatUnit ?? false
                    ? context.t('troopPanel:tapRedGreen')
                    : context.t('troopPanel:tapGreen'),
            style: const TextStyle(color: HudStyle.muted, fontSize: 12),
          ),
        ],
      ),
    );
    Widget step(IconData icon, String key, String tip, int? to) => IconButton(
          key: ValueKey(key),
          tooltip: tip,
          onPressed: to == null ? null : () => onCount(to >= ready ? null : to),
          icon: Icon(icon),
          color: HudStyle.gold,
          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.status != null) Flexible(child: ScrollHint(child: widget.status!)),
        if (_info) Flexible(child: ScrollHint(child: infoPanel)),
        // How many of the ready ones go (on a low screen or with large text an order under way takes its place).
        if (ready > 1 &&
            (widget.status == null ||
                MediaQuery.sizeOf(context).height >= 560 && MediaQuery.textScalerOf(context).scale(10) < 15))
          Container(
            key: const ValueKey('troopStepper'),
            decoration: HudStyle.box(color: HudStyle.panelSolid),
            padding: const EdgeInsets.only(left: 12, right: 4),
            margin: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              Expanded(
                child: Text(context.t('troopPanel:unitsToSend'),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              step(Icons.remove_circle_outline, 'troopLess', context.t('troopPanel:less'), chosen > 1 ? chosen - 1 : null),
              Text('$chosen / $ready',
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 13.5)),
              step(Icons.add_circle_outline, 'troopMore', context.t('troopPanel:more'), chosen < ready ? chosen + 1 : null),
            ]),
          ),
        SelectionBar(
          portrait: SizedBox.square(dimension: 38, child: ModelIcon.unit(troop.type, size: 38)),
          name: '${troop.size} ${widget.kind ?? troop.type.nameIn(context, count: troop.size)}',
          under: Text(
              ready == 0
                  ? context.t('troopPanel:noneReady')
                  : context.t('troopPanel:readyShort', args: {'ready': ready, 'percent': health_}),
              style: TextStyle(color: ready > 0 ? HudStyle.gold : HudStyle.muted, fontSize: 12)),
          buttonsWidth: (narrow) =>
              (widget.targets > 0 ? BarChip.widthOf(context, narrow) : 0) +
              BarButton.widthOf(context) * ((ready > 0 ? 2 : 1) + (widget.onStop == null ? 0 : 1)),
          buttons: (narrow) => [
            if (widget.targets > 0 && widget.onTargets != null)
              BarChip(
                key: const ValueKey('troopTargets'),
                icon: Icons.gps_fixed,
                label: context.t('combatVerdict:targets', count: widget.targets),
                color: HudStyle.bad,
                narrow: narrow,
                onTap: widget.onTargets!,
              ),
            if (widget.onStop != null)
              BarButton(
                key: const ValueKey('troop-stop'),
                icon: Icons.stop_rounded,
                label: context.t('travelButton:stop'),
                onTap: widget.onStop!,
              ),
            // What a single unit can do besides (build, harvest, ...).
            if (ready > 0)
              BarButton(
                key: const ValueKey('troopSingle'),
                icon: Icons.person_outline,
                label: context.t('troopPanel:single'),
                tooltip: context.t('troopPanel:unitActions'),
                onTap: widget.onSingle,
              ),
            BarButton(
              key: const ValueKey('info'),
              icon: Icons.info_outline,
              label: context.t('actionPanel:info'),
              lit: _info,
              onTap: () => setState(() => _info = !_info),
            ),
          ],
          onClose: widget.onClose,
        ),
      ],
    );
  }
}

/// What a troop's attack would do, before it is given: worked out with the
/// game's own rule (see [TroopAttack]), so the numbers are exact.
class TroopAttackCard extends StatelessWidget {
  final TroopAttack attack;
  final UnitType type;

  /// The name of the player who owns the target.
  final String defenderName;
  final Color defenderColor;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  /// Other troops that can hit the target this turn ("Also attack with"),
  /// whether each joins, and the switch for each (C5).
  final List<(String, bool)> helpers;
  final ValueChanged<int>? onHelper;

  const TroopAttackCard({
    super.key,
    required this.attack,
    required this.type,
    required this.defenderName,
    required this.defenderColor,
    required this.onConfirm,
    required this.onCancel,
    this.helpers = const [],
    this.onHelper,
  });

  @override
  Widget build(BuildContext context) {
    final a = attack;
    final used = a.attackers.length;
    final lost = a.healthBefore - a.healthAfter;
    final percent = a.healthBefore == 0 ? 0 : (lost * 100 / a.healthBefore).round();
    int strength(int hp) => a.maxHealthBefore == 0 ? 0 : (hp * 100 / a.maxHealthBefore).round();
    final b = a.building;
    final buildingHit = b != null && (a.buildingDestroyed || a.buildingCaptured || a.buildingHealthAfter != b.currentHealth);
    // Little effect: under a tenth of the defenders or their health.
    final weak = used > 0 &&
        (a.unitsBefore > 0
            ? a.killed * 10 < a.unitsBefore && percent < 10
            : b != null && !a.buildingDestroyed && !a.buildingCaptured && (b.currentHealth - a.buildingHealthAfter) * 10 < b.maxHealth);
    String list(Map<UnitType, int> m) =>
        m.isEmpty ? context.t('troopPanel:none') : [for (final e in m.entries) '${e.value} ${e.key.nameIn(context, count: e.value)}'].join(', ');
    return HudPanel(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.gps_fixed, size: 18, color: HudStyle.bad),
            const SizedBox(width: 8),
            Expanded(
              child: Text(helpers.any((h) => h.$2) ? context.t('troopPanel:attackWithNamed', args: {'name': a.attackerName}) : context.t('troopPanel:attackWith', args: {'used': used, 'troop': type.nameIn(context, count: used)}),
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            Container(
                width: 10, height: 10, decoration: BoxDecoration(color: defenderColor, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Expanded(
              child: Text('$defenderName: ${a.unitsBefore > 0 ? list(a.before) : ''}'
                  '${b != null ? '${a.unitsBefore > 0 ? context.t('troopPanel:and') : ''}${CombatPreview.buildingName(b.type)}' : ''}',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          ]),
          if (helpers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(context.t('troopPanel:alsoAttack'), style: TextStyle(color: HudStyle.muted, fontSize: 12)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (i, h) in helpers.indexed)
                // A switch per troop: + to add it, a tick once it joins.
                FilterChip(
                  key: ValueKey('helper-$i'),
                  avatar: Icon(h.$2 ? Icons.check_circle : Icons.add_circle_outline,
                      size: 18, color: h.$2 ? const Color(0xFF1B1408) : HudStyle.gold),
                  showCheckmark: false,
                  label: Text(h.$1,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: h.$2 ? FontWeight.w700 : FontWeight.w500,
                          color: h.$2 ? const Color(0xFF1B1408) : HudStyle.text)),
                  selected: h.$2,
                  selectedColor: HudStyle.gold,
                  backgroundColor: const Color(0x14FFFFFF),
                  side: BorderSide(color: h.$2 ? HudStyle.gold : HudStyle.muted.withValues(alpha: 0.6)),
                  shape: const StadiumBorder(),
                  onSelected: onHelper == null ? null : (_) => onHelper!(i),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                ),
            ]),
          ],
          const SizedBox(height: 8),
          if (a.unitsBefore > 0) ...[
            _row(context.t('troopPanel:destroyed'), a.killed == 0 ? context.t('troopPanel:none') : list(a.losses),
                color: a.killed > 0 ? HudStyle.good : HudStyle.text),
            _row(context.t('troopPanel:theirStrength'), context.t('troopPanel:strengthValue', args: {'before': strength(a.healthBefore), 'after': strength(a.healthAfter)}),
                detail: context.t('troopPanel:healthChange', args: {'before': a.healthBefore, 'after': a.healthAfter})),
            // Defenders in a tower, barracks or on a wall defend better.
            if (b != null && GarrisonRules.of(b).$1 > 0)
              _row(context.t('troopPanel:garrison'), context.t('troopPanel:garrisonDefence', args: {'bonus': GarrisonRules.of(b).$1}),
                  detail: context.t('troopPanel:garrisonFor', args: {'n': GarrisonRules.of(b).$2 < a.unitsBefore ? GarrisonRules.of(b).$2 : a.unitsBefore, 'building': CombatPreview.buildingName(b.type), 'level': b.level}),
                  color: HudStyle.gold),
          ],
          // The building only when it is hit (units on its tile are hit first).
          if (buildingHit)
            _row(
                CombatPreview.buildingName(b.type),
                a.buildingDestroyed
                    ? context.t('troopPanel:destroyedValue')
                    : a.buildingCaptured
                        ? context.t('troopPanel:captured')
                        : '${shortAmount(b.currentHealth)} → ${shortAmount(a.buildingHealthAfter)}',
                color: a.buildingDestroyed || a.buildingCaptured ? HudStyle.good : null),
          // What a capture changes: level, radius, buildings, loot.
          for (final f in a.captureFacts) _row('', f, color: HudStyle.gold),
          // A tower, fortress or city: where its breach is.
          if (b != null && BuildingFall.applies(b) && !a.buildingCaptured && !a.buildingDestroyed)
            _row(
                context.t('troopPanel:breach'),
                a.breachAfter
                    ? (a.breachBefore ? context.t('troopPanel:breachOpen') : context.t('troopPanel:breachOpens'))
                    : context.t('troopPanel:breachBelow', args: {'value': shortAmount(BuildingFall.breachBelow(b))}),
                color: a.breachAfter ? HudStyle.gold : null),
          if (used == 0)
            _row(context.t('troopPanel:notPossible'), context.t('troopPanel:noneReach'), color: HudStyle.bad)
          else
            _row(context.t('troopPanel:yourLosses'), context.t('troopPanel:noCounter'), color: HudStyle.text),
          if (used < a.asked)
            _row(context.t('troopPanel:notNeeded'), context.t('troopPanel:staysReady', args: {'n': a.asked - used}) + (a.unitsAfter == 0 && b == null ? context.t('troopPanel:tileCleared') : '')),
          if (weak)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0x33E3C27E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: HudStyle.rim),
              ),
              child: Text(context.t('troopPanel:littleEffect'),
                  style: TextStyle(color: HudStyle.gold, fontSize: 12)),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                child: Text(context.t('common:cancel')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: used == 0 ? null : onConfirm,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB5434F),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, HudStyle.touch),
                ),
                icon: Icon(a.buildingCaptured ? Icons.flag_rounded : Icons.gps_fixed, size: 18),
                label: Text(context.t('troopPanel:attackCount', count: used, args: {'action': a.buildingCaptured ? context.t('troopPanel:capture') : context.t('troopPanel:attack')}), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color, String? detail}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 112, child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(value,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: color ?? HudStyle.text, fontWeight: FontWeight.w600, fontSize: 13)),
              if (detail != null)
                Text(detail, style: const TextStyle(color: HudStyle.muted, fontSize: 11)),
            ]),
          ),
        ]),
      );
}

/// A troop move that asks first: not all chosen units can get there this
/// turn, or my other units stand there (tapping them may have meant to select
/// them).
class TroopMoveCard extends StatelessWidget with ScrollsItself {
  /// What the units are called where that is not their kind's name.
  final String? kind;
  final UnitType type;
  final int movers;
  final int chosen;

  /// My troops on the destination: kind and number.
  final List<(UnitType, int)> there;

  /// My building on the destination (its name), if any.
  final String? building;

  /// The troop would stand next to the enemy.
  final bool exposed;
  final List<Unit> displaced;

  /// The ship or transport plane the units board there (null: an ordinary move).
  final Unit? carrier;

  /// The rounds the way to a ship farther off takes (null: they board at once).
  final int? rounds;
  final VoidCallback onMove;
  final VoidCallback? onSelectThere;
  final VoidCallback onCancel;

  const TroopMoveCard({
    super.key,
    required this.type,
    this.kind,
    required this.movers,
    required this.chosen,
    required this.there,
    this.building,
    this.exposed = false,
    this.displaced = const [],
    this.carrier,
    this.rounds,
    required this.onMove,
    required this.onSelectThere,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final names = [for (final (t, n) in there) '$n ${t.nameIn(context, count: n)}'].join(', ');
    final ship = carrier;
    final plane = ship != null && !ship.isNaval;
    final stay = chosen - movers;
    final cancel = OutlinedButton(
      onPressed: onCancel,
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
      child: Text(context.t('common:cancel')),
    );
    final select = onSelectThere == null
        ? null
        : OutlinedButton(
            onPressed: onSelectThere,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
            child: Text(context.t('troopPanel:selectThem')),
          );
    final mainLabel = context.t(
        ship == null ? 'troopPanel:moveButton' : plane ? 'troopPanel:boardPlaneButton' : 'troopPanel:boardButton',
        args: {'movers': movers});
    final main = FilledButton(
      onPressed: onMove,
      style: FilledButton.styleFrom(
        backgroundColor: HudStyle.gold,
        foregroundColor: const Color(0xFF1A1408),
        minimumSize: const Size(0, HudStyle.touch),
      ),
      child: Text(mainLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
    // The words scroll where the screen is low; the buttons stay in view.
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      Row(children: [
        const Icon(Icons.flag_outlined, size: 18, color: HudStyle.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(context.t(
              ship == null ? 'troopPanel:moveHere' : plane ? 'troopPanel:boardPlaneHere' : 'troopPanel:boardHere',
              args: {'movers': movers, 'troop': kind ?? type.nameIn(context, count: movers)}),
              style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ]),
      const SizedBox(height: 6),
      if (movers < chosen)
        Text(
            ship == null
                ? context.t('troopPanel:onlyOf', args: {'movers': movers, 'chosen': chosen, 'stay': stay})
                : [
                    context.t(plane ? 'troopPanel:fitPlane' : 'troopPanel:fitShip', count: movers, args: {'chosen': chosen}),
                    context.t(plane ? 'troopPanel:staysBehind' : 'troopPanel:staysAshore', count: stay),
                  ].join(' '),
            style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
      if (rounds != null)
        Text(context.t('troopPanel:wayShip', count: rounds), style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
      if (there.isNotEmpty)
        Text(context.t('troopPanel:alreadyThere', args: {'names': names}), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      if (building != null)
        Text(context.t('troopPanel:buildingThere', args: {'building': building ?? ''}), style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
      for (final u in displaced)
        Text(context.t('troopPanel:seat', args: {'name': (u.type == type ? kind : null) ?? u.type.nameIn(context), 'x': u.position.x, 'y': u.position.y}),
            style: const TextStyle(color: HudStyle.bad, fontSize: 12.5)),
      if (exposed)
        Text(context.t('troopPanel:nextToEnemy'),
            style: TextStyle(color: HudStyle.bad, fontSize: 12.5)),
      ],
    );
    return HudPanel(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: ScrollHint(child: words)),
          const SizedBox(height: 10),
          CardButtons(cancel: cancel, other: select, main: main, labels: [
            context.t('common:cancel'),
            if (select != null) context.t('troopPanel:selectThem'),
            mainLabel,
          ]),
        ],
      ),
    );
  }
}

/// The buttons of a card: side by side; where a word of a label would have to
/// be broken, one below the other, the main one on top and "Cancel" last.
class CardButtons extends StatelessWidget {
  final Widget cancel;
  final Widget? other;
  final Widget main;

  /// The labels of the buttons, for measuring their longest words.
  final List<String> labels;

  const CardButtons({super.key, required this.cancel, this.other, required this.main, required this.labels});

  /// The room a button takes besides its label.
  static const double _padding = 40;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final count = other == null ? 2 : 3;
        final each = (box.maxWidth - 8 * (count - 1)) / count - _padding;
        final style = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700);
        final painter = TextPainter(textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context));
        var fits = true;
        for (final word in labels.expand((l) => l.split(' '))) {
          painter
            ..text = TextSpan(text: word, style: style)
            ..layout();
          if (painter.width > each) fits = false;
        }
        painter.dispose();
        if (!fits) {
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            main,
            if (other != null) ...[const SizedBox(height: 4), other!],
            const SizedBox(height: 4),
            cancel,
          ]);
        }
        return Row(children: [
          Expanded(child: cancel),
          if (other != null) ...[const SizedBox(width: 8), Expanded(child: other!)],
          const SizedBox(width: 8),
          Expanded(child: main),
        ]);
      });
}

/// "Infantry 4 -> level 5 buy": a way into the mastery panel from the troop.
class _MasteryLink extends StatelessWidget {
  final MasteryStatus status;
  final bool lacksBoth;
  final VoidCallback onTap;
  const _MasteryLink({required this.status, required this.lacksBoth, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final next = status.nextLevel;
    final text = next == null || !status.canBuy
        ? (status.reason == null
            ? context.t('troopPanel:masteryLevel', args: {'name': masteryLineName(status.line), 'level': status.level})
            : context.t('troopPanel:masteryLevelReason', args: {'name': masteryLineName(status.line), 'level': status.level, 'reason': lacksBoth && status.blocker == ActionError.noLibrary ? context.t('mastery:needsLibraryUniversity') : masteryReason(status) ?? ''}))
        : context.t('troopPanel:masteryBuy', args: {'name': masteryLineName(status.line), 'level': status.level, 'next': next});
    return InkWell(
      key: const ValueKey('troopMasteryLink'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: HudStyle.touch),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0x1A5B9BE6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: HudStyle.own.withValues(alpha: 0.8)),
        ),
        child: Row(children: [
          const Icon(Icons.shield, size: 20, color: HudStyle.gold),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: HudStyle.text, fontSize: 14, fontWeight: FontWeight.w700))),
          const Icon(Icons.chevron_right, color: HudStyle.own),
        ]),
      ),
    );
  }
}
