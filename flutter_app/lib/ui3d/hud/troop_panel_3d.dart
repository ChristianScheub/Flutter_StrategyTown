// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../troops/troop.dart';
import 'combat_3d.dart' show CombatPreview;
import 'hud_style.dart';
import 'model_icon.dart';

/// The name of [type], for [count] of them ("1 Knight", "33 Knights").
String troopName(UnitType type, int count) {
  final name = UnitSpecs.of(type).name;
  if (count == 1) return name;
  return name.endsWith('s') || name.endsWith('y') ? name : '${name}s';
}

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

  const TroopPanel3D({
    super.key,
    required this.troop,
    required this.count,
    required this.onCount,
    required this.onSingle,
    required this.onClose,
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
                        text: '$ready ready',
                        style: TextStyle(color: ready > 0 ? HudStyle.gold : HudStyle.muted, fontWeight: FontWeight.w600)),
                    TextSpan(text: '  ·  health ${(health * 100).round()} %'),
                  ]),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 12.5),
                ),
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
                  divisions: ready - 1,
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
                ready > 0
                    ? 'Tap a red target to attack, a green tile to move.'
                    : 'All of them have acted this turn.',
                style: const TextStyle(color: HudStyle.muted, fontSize: 12),
              ),
            ),
            TextButton.icon(
              onPressed: onSingle,
              style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
              icon: const Icon(Icons.person_outline, size: 18),
              label: const Text('One unit'),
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

  const TroopAttackCard({
    super.key,
    required this.attack,
    required this.type,
    required this.defenderName,
    required this.defenderColor,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final a = attack;
    final used = a.attackers.length;
    final lost = a.healthBefore - a.healthAfter;
    final percent = a.healthBefore == 0 ? 0 : (lost * 100 / a.healthBefore).round();
    final b = a.building;
    final weak = a.unitsBefore > 0 && a.killed == 0 && percent < 10;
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
              child: Text('Attack with $used ${troopName(type, used)}',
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
          const SizedBox(height: 8),
          if (a.unitsBefore > 0) ...[
            _row('Destroyed', a.killed == 0 ? 'none' : list(a.losses),
                color: a.killed > 0 ? HudStyle.good : HudStyle.gold),
            _row('Their health', '${a.healthBefore} → ${a.healthAfter}  (−$percent %)'),
          ],
          // The building only when it is hit (units on its tile are hit first).
          if (b != null && (a.buildingDestroyed || a.buildingCaptured || a.buildingHealthAfter != b.currentHealth))
            _row(
                CombatPreview.buildingName(b.type),
                a.buildingDestroyed
                    ? 'destroyed'
                    : a.buildingCaptured
                        ? 'captured'
                        : '${b.currentHealth} → ${a.buildingHealthAfter}',
                color: a.buildingDestroyed || a.buildingCaptured ? HudStyle.good : null),
          _row('Your losses', 'none (attacks get no answer)', color: HudStyle.good),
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
              child: const Text('Little effect: the target is much stronger. Bring more troops or pick a weaker target.',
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
                icon: const Icon(Icons.gps_fixed, size: 18),
                label: Text('Attack ($used)', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 104, child: Text(label, style: const TextStyle(color: HudStyle.muted, fontSize: 13))),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(color: color ?? HudStyle.text, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ]),
      );
}
