// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import 'building_fall.dart';
import 'hud_style.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/engine_texts.dart';

/// What one attack of the selected unit would do to one target.
class CombatOdds {
  final Position at;
  final String name;
  final String emoji;

  /// What the target is, for its drawn icon (one of the two is set).
  final UnitType? unitType;
  final BuildingType? buildingType;
  final int healthBefore;
  final int healthAfter;
  final int maxHealth;

  /// The target would be gone (unit killed, building destroyed).
  final bool destroyed;

  /// The building would change hands.
  final bool captured;

  /// The defence the target has from a tower, barracks or wall it stands in.
  final int garrison;
  final double interception;

  /// A building that falls by damage (tower, fortress, flak tower, city): what
  /// the attack does to it, the health below which it is in breach (a melee
  /// unit can take it), whether it is in breach before and after, and what a
  /// capture changes (level, loot, ...).
  final BuildingAttackKind? kind;
  final int? breachBelow;
  final bool breachBefore, breachAfter;
  final List<String> facts;

  /// The attacker can take buildings over (a melee unit).
  final bool canTake;

  /// [name] in the language of the app.
  String nameIn(BuildContext context) => unitType?.nameIn(context) ?? buildingType?.nameIn(context) ?? name;

  const CombatOdds({
    required this.at,
    required this.name,
    required this.emoji,
    this.unitType,
    this.buildingType,
    required this.healthBefore,
    required this.healthAfter,
    required this.maxHealth,
    this.destroyed = false,
    this.captured = false,
    this.garrison = 0,
    this.interception = 1.0,
    this.kind,
    this.breachBelow,
    this.breachBefore = false,
    this.breachAfter = false,
    this.facts = const [],
    this.canTake = false,
  });

  int get damage => healthBefore - healthAfter;
}

/// Works out what attacking would do. It asks the game's own attack rule on
/// the current state and compares before and after: the rule returns a new
/// state and the game's state is not touched, so the numbers are exactly
/// what an attack would do (combat has no luck in it).
abstract final class CombatPreview {
  /// Every tile [attacker] could attack right now, by the game's own rule
  /// (range, actions left, war, what stands there). The map marks these.
  static Set<Position> targets(GameState state, Unit attacker) => targetsOfAll(state, [attacker]);

  /// What [targets] gives for each of [attackers], in one set and in the order of adding them one after another. A stack
  /// stands on one tile: the game (thousands of units and buildings) is gone through once for each tile and range in it,
  /// not once for each unit.
  static Set<Position> targetsOfAll(GameState state, Iterable<Unit> attackers) {
    final out = <Position>{};
    final inRange = <(Position, int, String), List<Position>>{};
    for (final attacker in attackers) {
      final cap = attacker.combatCapability;
      if (cap == null || !attacker.isCombatUnit || !attacker.canAct || attacker.ownerID != state.currentPlayerId) continue;
      final me = attacker.ownerID, from = attacker.position;
      // (what stands out of range needs no look by the rules)
      final places = inRange[(from, cap.attackRange, me)] ??= [
        for (final u in state.units)
          if (u.ownerID != me && cap.canAttackAt(from, u.position)) u.position,
        for (final b in state.buildings)
          if (b.ownerID != me && cap.canAttackAt(from, b.position)) b.position,
      ];
      for (final p in places) {
        if (!out.contains(p) && CombatRules.canAttack(state, attacker, p)) out.add(p);
      }
    }
    return out;
  }

  /// The targets [attacker] could hit right now, at most [limit] of them,
  /// closest first.
  static List<CombatOdds> of(GameState state, Unit attacker, {int limit = 4}) {
    final places = targets(state, attacker).toList()
      ..sort((a, b) => _distance(a, attacker.position).compareTo(_distance(b, attacker.position)));
    final odds = <CombatOdds>[];
    for (final at in places.take(limit)) {
      final o = _odds(state, attacker, at);
      if (o != null) odds.add(o);
    }
    return odds;
  }

  static int _distance(Position a, Position b) => (a.x - b.x).abs() + (a.y - b.y).abs();

  static CombatOdds? _odds(GameState state, Unit attacker, Position at) {
    final result = CombatRules.attack(state, attacker.ownerID, attacker.id, at);
    if (!result.ok) return null;
    final after = result.state;
    final unit = CombatRules.targetAt(state, attacker, at);
    if (unit != null) {
      final left = after.units.where((u) => u.id == unit.id).firstOrNull;
      return CombatOdds(
        at: at,
        name: unit.type.nameIn(null),
        emoji: unit.emoji,
        unitType: unit.type,
        healthBefore: unit.currentHealth,
        healthAfter: left?.currentHealth ?? 0,
        maxHealth: unit.maxHealth,
        destroyed: left == null,
        garrison: GarrisonRules.bonus(state, unit),
        interception: StrikeRules.interceptionFactor(state, at, attacker, unit.ownerID),
      );
    }
    final building = CombatRules.hostileBuildingAt(state, attacker.ownerID, at);
    if (building == null) return null;
    final left = after.buildings.where((b) => b.id == building.id).firstOrNull;
    final plan = CombatRules.buildingAttackPreview(state, attacker, at);
    final captured = left != null && left.ownerID == attacker.ownerID;
    return CombatOdds(
      at: at,
      name: buildingName(building.type),
      emoji: '🏰',
      buildingType: building.type,
      healthBefore: building.currentHealth,
      healthAfter: left?.currentHealth ?? 0,
      maxHealth: building.maxHealth,
      destroyed: left == null,
      captured: captured,
      kind: plan?.kind,
      interception: StrikeRules.interceptionFactor(state, at, attacker, building.ownerID),
      breachBelow: BuildingFall.applies(building) ? BuildingFall.breachBelow(building) : null,
      breachBefore: plan?.breachBefore ?? false,
      breachAfter: plan?.breachAfter ?? false,
      facts: captured ? BuildingFall.captureFacts(state, building, attacker.ownerID) : const [],
      canTake: CombatRules.isMeleeCapturer(attacker),
    );
  }

  static String buildingName(BuildingType type) => type.nameIn(null);
}

/// A small card over the action panel: what the selected unit could attack
/// from where it stands and what each attack would do.
class CombatPreviewCard extends StatelessWidget {
  final Unit attacker;
  final List<CombatOdds> odds;
  final ValueChanged<Position>? onLookAt;

  const CombatPreviewCard({super.key, required this.attacker, required this.odds, this.onLookAt});

  @override
  Widget build(BuildContext context) {
    final combat = attacker.combatCapability;
    return HudPanel(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.gps_fixed, size: 14, color: HudStyle.bad),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.t('combatPreview:canAttack', args: {'name': attacker.type.nameIn(context)}),
                  style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
              if (combat != null)
                Text('⚔ ${shortAmount(combat.attackValue)}  🛡 ${shortAmount(combat.defenseValue)}',
                    style: const TextStyle(color: HudStyle.muted, fontSize: 11.5)),
            ]),
            if (attacker.spec.expendable)
              Text(context.t('combatPreview:range', args: {'range': combat!.attackRange}),
                  style: const TextStyle(color: HudStyle.muted, fontSize: 10.5)),
            if (odds.any((o) => o.interception < 1.0))
              Text(context.t('combatPreview:shield'),
                  style: TextStyle(color: HudStyle.muted, fontSize: 10.5)),
            const SizedBox(height: 4),
            for (final o in odds) _row(context, o),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(context.t('combatPreview:tapHint'),
                  style: TextStyle(color: HudStyle.muted, fontSize: 10.5)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, CombatOdds o) {
    final outcome = o.destroyed
        ? context.t('combatPreview:destroyed')
        : o.captured
            ? context.t('combatPreview:captured')
            : '−${o.damage}';
    final outcomeColor = o.destroyed || o.captured ? HudStyle.gold : HudStyle.bad;
    return InkWell(
      onTap: onLookAt == null ? null : () => onLookAt!(o.at),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 26, child: _icon(o.unitType, o.buildingType, o.emoji, HudStyle.bad, 24)),
          SizedBox(
            width: 92,
            child: Text(o.garrison > 0 ? '${o.nameIn(context)} 🛡+${o.garrison}' : o.nameIn(context),
                overflow: TextOverflow.ellipsis, style: const TextStyle(color: HudStyle.text, fontSize: 12)),
          ),
          if (o.interception < 1.0)
            Tooltip(
              message: context.t('combatPreview:interception', args: {'percent': ((1 - o.interception) * 100).round()}),
              child: const Icon(Icons.shield, size: 14, color: HudStyle.muted),
            ),
          Expanded(child: HealthForecast(odds: o)),
          const SizedBox(width: 8),
          SizedBox(
            width: 66,
            child: Text(outcome,
                textAlign: TextAlign.right,
                style: TextStyle(color: outcomeColor, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}

/// A health bar showing what is left after the attack and, striped, what
/// the attack would take away.
class HealthForecast extends StatelessWidget {
  final CombatOdds odds;

  const HealthForecast({super.key, required this.odds});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 8,
        child: CustomPaint(painter: _ForecastPainter(odds)),
      );
}

class _ForecastPainter extends CustomPainter {
  final CombatOdds odds;

  _ForecastPainter(this.odds);

  @override
  void paint(Canvas canvas, Size size) {
    final max = odds.maxHealth <= 0 ? 1 : odds.maxHealth;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    canvas.drawRRect(r, Paint()..color = const Color(0x40FFFFFF));
    canvas.save();
    canvas.clipRRect(r);
    final before = size.width * (odds.healthBefore / max).clamp(0.0, 1.0);
    final after = size.width * (odds.healthAfter / max).clamp(0.0, 1.0);
    final ratio = odds.healthAfter / max;
    final keep = ratio > 0.5 ? HudStyle.good : (ratio > 0.25 ? const Color(0xFFE8C25A) : HudStyle.bad);
    canvas.drawRect(Rect.fromLTWH(0, 0, after, size.height), Paint()..color = keep);
    // The part the attack takes: red with light stripes.
    final lost = Rect.fromLTRB(after, 0, before, size.height);
    canvas.drawRect(lost, Paint()..color = const Color(0xFFB3392F));
    final stripe = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 2;
    canvas.clipRect(lost);
    for (var x = lost.left - size.height; x < lost.right; x += 5) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ForecastPainter old) =>
      old.odds.healthBefore != odds.healthBefore ||
      old.odds.healthAfter != odds.healthAfter ||
      old.odds.maxHealth != odds.maxHealth;
}

/// What happened in one attack, found by comparing two states.
class Clash {
  final String attacker;
  final String attackerEmoji;
  final String defender;
  final String defenderEmoji;

  /// The unit or building that was hit.
  final String? defenderId;

  /// What met, for the drawn icons (null: the emoji is shown).
  final UnitType? attackerType;
  final UnitType? defenderUnit;
  final BuildingType? defenderBuilding;
  final int damage;
  final bool destroyed;
  final bool captured;
  final bool ownAttack;

  const Clash({
    required this.attacker,
    required this.attackerEmoji,
    required this.defender,
    required this.defenderEmoji,
    this.defenderId,
    this.attackerType,
    this.defenderUnit,
    this.defenderBuilding,
    required this.damage,
    required this.destroyed,
    required this.captured,
    required this.ownAttack,
  });

  /// The attack the current player just made with [attackerId], if the step
  /// from [before] to [after] was one: the unit used its actions without
  /// moving and something hostile in its reach lost health, died or changed
  /// hands.
  static Clash? between(GameState before, GameState after, String? attackerId) {
    if (attackerId == null || before.currentPlayerId != after.currentPlayerId || before.turn != after.turn) {
      return null;
    }
    final me = after.currentPlayerId;
    final was = before.units.where((u) => u.id == attackerId).firstOrNull;
    if (was == null || was.ownerID != me || !was.isCombatUnit) return null;
    final now = after.units.where((u) => u.id == attackerId).firstOrNull;
    if (now == null || now.position != was.position || now.actionsLeft >= was.actionsLeft) return null;
    final reach = was.combatCapability!;
    final byId = {for (final u in after.units) u.id: u};
    for (final u in before.units) {
      if (!DiplomacyRules.atWar(before, me, u.ownerID) || !reach.canAttackAt(was.position, u.position)) continue;
      final left = byId[u.id];
      if (left != null && left.currentHealth >= u.currentHealth) continue;
      return Clash(
        attacker: was.type.nameIn(null),
        attackerEmoji: was.emoji,
        attackerType: was.type,
        defender: u.type.nameIn(null),
        defenderEmoji: u.emoji,
        defenderId: u.id,
        defenderUnit: u.type,
        damage: u.currentHealth - (left?.currentHealth ?? 0),
        destroyed: left == null,
        captured: false,
        ownAttack: true,
      );
    }
    final buildings = {for (final b in after.buildings) b.id: b};
    for (final b in before.buildings) {
      if (!DiplomacyRules.atWar(before, me, b.ownerID) || !reach.canAttackAt(was.position, b.position)) continue;
      final left = buildings[b.id];
      final captured = left != null && left.ownerID == me;
      if (left != null && !captured && left.currentHealth >= b.currentHealth) continue;
      return Clash(
        attacker: was.type.nameIn(null),
        attackerEmoji: was.emoji,
        attackerType: was.type,
        defender: CombatPreview.buildingName(b.type),
        defenderEmoji: '🏰',
        defenderId: b.id,
        defenderBuilding: b.type,
        damage: left == null ? b.currentHealth : (captured ? 0 : b.currentHealth - left.currentHealth),
        destroyed: left == null,
        captured: captured,
        ownAttack: true,
      );
    }
    return null;
  }
}

/// A short combat scene in the middle of the screen: both sides slide in,
/// the blades cross with a flash, the result stamps in, and it all fades away
/// by itself after under two seconds. It never blocks the map.
class ClashBanner extends StatefulWidget {
  final Clash clash;

  const ClashBanner({super.key, required this.clash});

  static const Duration duration = Duration(milliseconds: 1900);

  @override
  State<ClashBanner> createState() => _ClashBannerState();
}

class _ClashBannerState extends State<ClashBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: ClashBanner.duration)..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.clash;
    final result = c.destroyed
        ? context.t('combatPreview:destroyedBig')
        : c.captured
            ? context.t('combatPreview:capturedBig')
            : '−${c.damage}';
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * ClashBanner.duration.inMilliseconds / 1000;
        final come = Curves.easeOutBack.transform((t / 0.32).clamp(0.0, 1.0));
        final hit = ((t - 0.3) / 0.25).clamp(0.0, 1.0);
        final stamp = Curves.elasticOut.transform(((t - 0.42) / 0.5).clamp(0.0, 1.0));
        final go = Curves.easeIn.transform(((t - 1.5) / 0.4).clamp(0.0, 1.0));
        final opacity = ((t / 0.15).clamp(0.0, 1.0) * (1 - go)).clamp(0.0, 1.0);
        if (opacity <= 0.001 || _c.isCompleted) return const SizedBox.shrink();
        final flash = hit > 0 && hit < 1 ? (1 - hit) : 0.0;
        return Opacity(
          opacity: opacity,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            decoration: BoxDecoration(
              color: Color.lerp(HudStyle.panelSolid, const Color(0xFF6B2A22), flash * 0.6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Color.lerp(HudStyle.rim, HudStyle.bad, 0.4 + 0.6 * flash)!),
              boxShadow: [
                const BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 4)),
                BoxShadow(color: HudStyle.bad.withValues(alpha: 0.5 * flash), blurRadius: 30, spreadRadius: 4),
              ],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Transform.translate(
                offset: Offset(-60 * (1 - come) + 6 * flash, 0),
                child: _side(_icon(c.attackerType, null, c.attackerEmoji, HudStyle.own, 36), c.attackerType?.nameIn(context) ?? c.attacker, HudStyle.own),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.scale(
                    scale: 1 + 0.5 * flash,
                    child: const Text('⚔️', style: TextStyle(fontSize: 26)),
                  ),
                  Transform.scale(
                    scale: stamp,
                    child: Text(result,
                        style: TextStyle(
                          color: c.destroyed || c.captured ? HudStyle.gold : HudStyle.bad,
                          fontWeight: FontWeight.w900,
                          fontSize: c.destroyed || c.captured ? 14 : 18,
                          letterSpacing: 1,
                        )),
                  ),
                ]),
              ),
              Transform.translate(
                offset: Offset(60 * (1 - come) + 10 * flash, 0),
                child: Opacity(
                  opacity: c.destroyed ? (1 - 0.7 * stamp.clamp(0.0, 1.0)) : 1,
                  child: _side(_icon(c.defenderUnit, c.defenderBuilding, c.defenderEmoji, HudStyle.bad, 36),
                      c.defenderUnit?.nameIn(context) ?? c.defenderBuilding?.nameIn(context) ?? c.defender,
                      HudStyle.bad),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _side(Widget icon, String name, Color color) => SizedBox(
        width: 84,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1E2836),
              border: Border.all(color: color, width: 2),
            ),
            child: icon,
          ),
          const SizedBox(height: 4),
          Text(name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: HudStyle.text, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// The drawn model of a unit or building in [owner]'s colour, or [emoji]
/// when neither is known.
Widget _icon(UnitType? unit, BuildingType? building, String emoji, Color owner, double size) {
  if (unit != null) return ModelIcon.unit(unit, owner: owner, size: size);
  if (building != null) return ModelIcon.building(building, owner: owner, size: size);
  return Text(emoji, style: TextStyle(fontSize: size * 0.6));
}
