// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../troops/troop.dart';
import 'combat_3d.dart' show CombatPreview;
import 'fire_stats.dart';
import 'building_fall.dart';
import 'hud_style.dart';
import 'model_icon.dart';
import 'rank_widgets.dart';
import '../../utils/amounts.dart';

/// A selected troop (all my units of one kind on one tile): how many there
/// are and can still act, how many the next order goes to, and what tapping
/// the map does with them. One tap on a target or a tile gives the order to
/// all of them, so a large army is moved like one unit.
class TroopPanel3D extends StatelessWidget {
  final Troop troop;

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

  const TroopPanel3D({
    super.key,
    required this.troop,
    required this.count,
    required this.onCount,
    required this.onSingle,
    required this.onClose,
    this.mastery,
    this.onMastery,
  });

  @override
  Widget build(BuildContext context) {
    final ready = troop.ready.length;
    final chosen = troop.chosen(count).length;
    final health = troop.maxHealth == 0 ? 0.0 : troop.health / troop.maxHealth;
    return HudPanel(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            ModelIcon.unit(troop.type, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${troop.size} ${troopName(troop.type, troop.size)}',
                    style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '$ready of ${troop.size} ready',
                        style: TextStyle(color: ready > 0 ? HudStyle.gold : HudStyle.muted, fontWeight: FontWeight.w600)),
                    TextSpan(
                        text:
                            '  ·  health ${shortAmount(troop.health)}/${shortAmount(troop.maxHealth)} (${(health * 100).round()} %)'),
                  ]),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
                ),
                // What the whole troop strikes and holds with.
                if (troop.lead?.isCombatUnit ?? false) ...[
                  const SizedBox(height: 3),
                  FireStats.troop(troop.units, color: HudStyle.muted),
                ],
              ]),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: onClose,
              icon: const Icon(Icons.close, color: HudStyle.muted),
              constraints: const BoxConstraints(minWidth: HudStyle.touch, minHeight: HudStyle.touch),
            ),
          ]),
          const SizedBox(height: 8),
          if (troop.lead != null && VeteranRules.canRank(troop.lead!)) ...[
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 8),
              child: RankSummary(
                  title: 'Ranks of the troop',
                  counts: troop.units.fold(const RankCounts(), (c, u) => c.plus(VeteranRules.rankOf(u)))),
            ),
          ],
          if (mastery != null && onMastery != null)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 8),
              child: _MasteryLink(status: mastery!, onTap: onMastery!),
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
              const Text('Units to send', style: TextStyle(color: HudStyle.muted, fontSize: 12.5)),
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
              SizedBox(
                width: 64,
                child: Text('$chosen / $ready',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 13.5)),
              ),
              const SizedBox(width: 6),
            ]),
          ],
          const SizedBox(height: 4),
          Row(children: [
            Icon(ready > 0 ? Icons.touch_app : Icons.hourglass_bottom, size: 16, color: HudStyle.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ready == 0
                    ? 'All of them have acted this turn.'
                    : troop.lead?.isCombatUnit ?? false
                        ? 'Tap a red target to attack, a green tile to move.'
                        : 'Tap a green tile to move.',
                style: const TextStyle(color: HudStyle.muted, fontSize: 12),
              ),
            ),
            // What a single unit can do besides (build, harvest, ...).
            if (ready > 0)
              TextButton.icon(
                onPressed: onSingle,
                style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                icon: const Icon(Icons.person_outline, size: 18),
                label: const Text('Unit actions'),
              ),
          ]),
        ],
      ),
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
        m.isEmpty ? 'none' : [for (final e in m.entries) '${e.value} ${troopName(e.key, e.value)}'].join(', ');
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
              child: Text(helpers.any((h) => h.$2) ? 'Attack with ${a.attackerName}' : 'Attack with $used ${troopName(type, used)}',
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
                  '${b != null ? '${a.unitsBefore > 0 ? ' and ' : ''}${CombatPreview.buildingName(b.type)}' : ''}',
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
            ),
          ]),
          if (helpers.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Also attack with', style: TextStyle(color: HudStyle.muted, fontSize: 12)),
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
            _row('Destroyed', a.killed == 0 ? 'none' : list(a.losses),
                color: a.killed > 0 ? HudStyle.good : HudStyle.text),
            _row('Their strength', '${strength(a.healthBefore)} % → ${strength(a.healthAfter)} %',
                detail: 'health ${a.healthBefore} → ${a.healthAfter}'),
            // Defenders in a tower, barracks or on a wall defend better.
            if (b != null && GarrisonRules.of(b).$1 > 0)
              _row('Garrison', '+${GarrisonRules.of(b).$1} defence',
                  detail: 'for ${GarrisonRules.of(b).$2 < a.unitsBefore ? GarrisonRules.of(b).$2 : a.unitsBefore} '
                      'in the ${CombatPreview.buildingName(b.type)} Lv ${b.level}',
                  color: HudStyle.gold),
          ],
          // The building only when it is hit (units on its tile are hit first).
          if (buildingHit)
            _row(
                CombatPreview.buildingName(b.type),
                a.buildingDestroyed
                    ? 'destroyed'
                    : a.buildingCaptured
                        ? 'captured'
                        : '${shortAmount(b.currentHealth)} → ${shortAmount(a.buildingHealthAfter)}',
                color: a.buildingDestroyed || a.buildingCaptured ? HudStyle.good : null),
          // What a capture changes: level, radius, buildings, loot.
          for (final f in a.captureFacts) _row('', f, color: HudStyle.gold),
          // A tower, fortress or city: where its breach is.
          if (b != null && BuildingFall.applies(b) && !a.buildingCaptured && !a.buildingDestroyed)
            _row(
                'Breach',
                a.breachAfter
                    ? (a.breachBefore ? 'open: a melee unit can take it' : 'opens: a melee unit can take it next')
                    : 'below ${shortAmount(BuildingFall.breachBelow(b))} health',
                color: a.breachAfter ? HudStyle.gold : null),
          if (used == 0)
            _row('Not possible', 'none of them can reach or hit this', color: HudStyle.bad)
          else
            _row('Your losses', 'none (no counter-attack)', color: HudStyle.text),
          if (used < a.asked)
            _row('Not needed', '${a.asked - used} stay ready${a.unitsAfter == 0 && b == null ? ' (tile cleared)' : ''}'),
          if (weak)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0x33E3C27E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: HudStyle.rim),
              ),
              child: const Text('Little effect for a whole troop: bring more troops or pick a weaker target.',
                  style: TextStyle(color: HudStyle.gold, fontSize: 12)),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                child: const Text('Cancel'),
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
                label: Text('${a.buildingCaptured ? 'Capture' : 'Attack'} · $used ${used == 1 ? 'unit' : 'units'}', style: const TextStyle(fontWeight: FontWeight.w700)),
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
class TroopMoveCard extends StatelessWidget {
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
  final VoidCallback onMove;
  final VoidCallback? onSelectThere;
  final VoidCallback onCancel;

  const TroopMoveCard({
    super.key,
    required this.type,
    required this.movers,
    required this.chosen,
    required this.there,
    this.building,
    this.exposed = false,
    this.displaced = const [],
    required this.onMove,
    required this.onSelectThere,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final names = [for (final (t, n) in there) '$n ${troopName(t, n)}'].join(', ');
    return HudPanel(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.flag_outlined, size: 18, color: HudStyle.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Move $movers ${troopName(type, movers)} here?',
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ]),
          const SizedBox(height: 6),
          if (movers < chosen)
            Text('Only $movers of $chosen can get there this turn; ${chosen - movers} stay.',
                style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
          if (there.isNotEmpty)
            Text('Your $names already stand there.', style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          if (building != null)
            Text('Your $building is there.', style: const TextStyle(color: HudStyle.muted, fontSize: 12.5)),
          for (final u in displaced)
            Text('This move takes the seat of ${u.spec.name} at (${u.position.x}, ${u.position.y}).',
                style: const TextStyle(color: HudStyle.bad, fontSize: 12.5)),
          if (exposed)
            const Text('Next to the enemy: they can be attacked there in their turn.',
                style: TextStyle(color: HudStyle.bad, fontSize: 12.5)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                child: const Text('Cancel'),
              ),
            ),
            if (onSelectThere != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onSelectThere,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
                  child: const Text('Select them'),
                ),
              ),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: onMove,
                style: FilledButton.styleFrom(
                  backgroundColor: HudStyle.gold,
                  foregroundColor: const Color(0xFF1A1408),
                  minimumSize: const Size(0, HudStyle.touch),
                ),
                child: Text('Move ($movers)', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// "Infantry 4 -> level 5 buy": a way into the mastery panel from the troop.
class _MasteryLink extends StatelessWidget {
  final MasteryStatus status;
  final VoidCallback onTap;
  const _MasteryLink({required this.status, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final next = status.nextLevel;
    final text = next == null || !status.canBuy
        ? '${status.name} mastery ${status.level}${status.reason == null ? '' : ' \u00b7 ${status.reason}'}'
        : '${status.name} ${status.level} \u2192 level $next: buy';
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
