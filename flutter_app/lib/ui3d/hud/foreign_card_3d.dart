import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_texts.dart';
import '../../widgets/building_level_text.dart';
import '../render/defense_view.dart';
import '../render/scene_painter.dart' show OwnerColors;
import 'reach_legend.dart';
import 'fire_stats.dart';
import 'unit_counter_lines.dart';
import 'building_fall.dart';
import 'hud_style.dart';
import 'stealth_lines.dart';
import 'model_icon.dart';
import '../../utils/amounts.dart';
import '../../l10n/player_names.dart';

/// A text of this card. With a [context] it is shown in the language of the app; without one (the static
/// helpers the tests call) it is the English of the file.
String _tr(BuildContext? context, String key, {int? count, Map<String, Object> args = const {}}) => context != null
    ? context.t(key, count: count, args: args)
    : AppTexts.current.t(key, count: count, variables: {...args});

/// What stands on a tile that is not mine: whose it is (name, colour as on
/// the map, war or peace, the computer's level) and, for each building and
/// unit, the same look as my own selection (model, name, health, level,
/// strength).
class ForeignCard3D extends StatelessWidget {
  final GameState state;
  final Position tile;
  final VoidCallback onClose;

  /// The level a computer player plays on (null: a person, or unknown).
  final AiDifficulty? Function(String playerId)? aiLevelOf;

  final bool big;

  const ForeignCard3D({
    super.key,
    required this.state,
    required this.tile,
    required this.onClose,
    this.aiLevelOf,
    this.big = false,
  });

  /// Rows shown per owner before "+ n more".
  static const maxRows = 3;

  /// Small text on the dark panel: lighter than [HudStyle.muted] so it
  /// stays readable at 12 px.
  static const Color soft = Color(0xFFC3CAD3);

  /// The card is not wider than this (on a wide screen it is centred).
  static const double maxWidth = 480;

  /// [owner]'s colour lightened for text on the dark panel.
  static Color textColor(Color owner) => Color.lerp(owner, Colors.white, 0.3)!;

  /// The buildings and units of others on [tile], grouped by owner (the
  /// owner of the building first), buildings before units.
  static Map<String, List<Object>> objectsAt(GameState state, Position tile) {
    final me = state.currentPlayerId;
    final out = <String, List<Object>>{};
    for (final b in state.buildings) {
      if (b.position == tile && b.ownerID != me) (out[b.ownerID] ??= []).add(b);
    }
    // A unit that the player's side has not found is not on the card (6.2.2 rule 7).
    final concealed = StealthRules.concealedFrom(state, Vision.sideOf(state, me));
    for (final u in state.units) {
      if (u.position == tile && u.ownerID != me && !concealed.contains(u.id)) (out[u.ownerID] ??= []).add(u);
    }
    return out;
  }

  /// The colour [ownerId] has on the map.
  static Color colorOf(GameState state, String ownerId) {
    final me = state.currentPlayerId;
    final colors = OwnerColors.of({
      for (final u in state.units)
        if (u.ownerID != me) u.ownerID,
      for (final b in state.buildings)
        if (b.ownerID != me) b.ownerID,
    });
    return colors.of(ownerId, own: ownerId == me);
  }

  /// "At war", "At peace", "Pact · 4 rounds", "Allied" between me and
  /// [other], with its colour, icon and what it means.
  static (String, Color, IconData, String) relation(GameState state, String other, {BuildContext? context}) {
    final me = state.currentPlayerId;
    final status = DiplomacyRules.statusOf(state, me, other);
    final left = state.diplomacy.alliesOf(me).contains(other) && DiplomacyRules.canLeaveEarly(state, me)
        ? 0 : DiplomacyRules.roundsLeft(state, me, other);
    return switch (status) {
      DiplomaticStatus.war => (
          _tr(context, 'foreign:atWar'),
          HudStyle.bad,
          Icons.local_fire_department_rounded,
          _tr(context, 'foreign:atWarTip'),
        ),
      DiplomaticStatus.peace => (
          _tr(context, 'foreign:atPeace'),
          const Color(0xFF9DB6D6),
          Icons.handshake_outlined,
          _tr(context, 'foreign:atPeaceTip'),
        ),
      DiplomaticStatus.pact => (
          left == null ? _tr(context, 'foreign:pact') : _tr(context, 'foreign:pactRounds', count: left),
          const Color(0xFF8CB8F0),
          Icons.description_outlined,
          _tr(context, 'foreign:pactTip'),
        ),
      DiplomaticStatus.alliance => (
          _tr(context, 'foreign:allied'),
          HudStyle.good,
          Icons.favorite_rounded,
          _tr(context, 'foreign:alliedTip'),
        ),
    };
  }

  /// The kind of a unit, shown as its tag.
  static String unitClass(Unit u, {BuildContext? context}) {
    if (u.isAir) return _tr(context, 'foreign:aircraft');
    if (u.isNaval) return _tr(context, 'foreign:ship');
    final c = u.combatCapability;
    if (c == null) return _tr(context, 'foreign:civilian');
    return c.attackRange > 1 ? _tr(context, 'foreign:ranged') : _tr(context, 'foreign:fighter');
  }

  /// One line on what a unit does and how far it gets.
  static String unitRole(Unit u, {BuildContext? context}) {
    final moves = _tr(context, 'foreign:actions', count: u.maxActions);
    final c = u.combatCapability;
    if (c != null) return _tr(context, 'foreign:range', args: {'range': c.attackRange, 'moves': moves});
    final what = switch (u.type) {
      UnitType.settler => _tr(context, 'foreign:roleSettler'),
      UnitType.farmer => _tr(context, 'foreign:roleFarmer'),
      UnitType.lumberjack => _tr(context, 'foreign:roleLumberjack'),
      UnitType.miner => _tr(context, 'foreign:roleMiner'),
      UnitType.architect => _tr(context, 'foreign:roleArchitect'),
      UnitType.fishingBoat => _tr(context, 'foreign:roleFishingBoat'),
      _ => null,
    };
    return what == null ? moves : _tr(context, 'foreign:roleMoves', args: {'what': what, 'moves': moves});
  }

  /// How [b], another player's city, is taken, by the real rules: units on
  /// its tile defend it; an empty city goes to the first melee unit that
  /// enters; rams and cannons bring it down to 1 health but never destroy it
  /// (null: not a city).
  static String? cityRole(GameState state, Building b, {BuildContext? context}) {
    if (b.type != BuildingType.cityCenter) return null;
    final defenders = [
      for (final u in state.units)
        if (u.position == b.position && u.ownerID == b.ownerID && u.isCombatUnit) u
    ];
    final name = CityArea.of(state).nameOf(b.id);
    if (defenders.isEmpty) {
      return _tr(context, 'foreign:noDefenders', args: {'name': name});
    }
    final kinds = <UnitType, int>{};
    for (final u in defenders) {
      kinds[u.type] = (kinds[u.type] ?? 0) + 1;
    }
    final list = [for (final e in kinds.entries) '${e.value} ${e.key.nameIn(context, count: e.value)}'].join(', ');
    return _tr(context, 'foreign:defendedBy', args: {'name': name, 'list': list});
  }

  /// One line on what a building does.
  static String buildingRole(Building b, {BuildContext? context}) {
    final level = BuildingLevelText.now(b);
    if (level != null) return level;
    return switch (b.type) {
      BuildingType.cityCenter => _tr(context, 'foreign:roleCityCenter'),
      BuildingType.farm => _tr(context, 'foreign:roleFarm'),
      BuildingType.lumberCamp => _tr(context, 'foreign:roleLumberCamp'),
      BuildingType.mine => _tr(context, 'foreign:roleMine'),
      BuildingType.barracks => _tr(context, 'foreign:roleBarracks'),
      BuildingType.defensiveTower => _tr(context, 'foreign:roleDefensiveTower'),
      BuildingType.flakTower => _tr(context, 'foreign:roleFlakTower'),
      BuildingType.fortress => _tr(context, 'foreign:roleFortress'),
      BuildingType.wall => _tr(context, 'foreign:roleWall'),
      BuildingType.library => _tr(context, 'foreign:roleLibrary'),
      BuildingType.university => _tr(context, 'foreign:roleUniversity'),
      BuildingType.market => _tr(context, 'foreign:roleMarket'),
      BuildingType.harbour => _tr(context, 'foreign:roleHarbour'),
      BuildingType.airfield => _tr(context, 'foreign:roleAirfield'),
      BuildingType.dam => _tr(context, 'foreign:roleDam'),
      BuildingType.warehouse => _tr(context, 'foreign:roleWarehouse'),
      BuildingType.sawmill => _tr(context, 'foreign:roleSawmill'),
      BuildingType.mill => _tr(context, 'foreign:roleMill'),
      BuildingType.masonsLodge => _tr(context, 'foreign:roleMasonsLodge'),
      BuildingType.housing => _tr(context, 'foreign:roleHousing'),
      BuildingType.greatLibrary => _tr(context, 'foreign:roleGreatLibrary'),
      BuildingType.arena => _tr(context, 'foreign:roleArena'),
      BuildingType.granary => _tr(context, 'foreign:roleGranary'),
      BuildingType.lighthouse => _tr(context, 'foreign:roleLighthouse'),
      BuildingType.laserDefence => _tr(context, 'foreign:roleLaserDefence'),
      BuildingType.missileSilo => _tr(context, 'foreign:roleMissileSilo'),
      BuildingType.manhattanProject => _tr(context, 'foreign:roleManhattanProject'),
      BuildingType.missileDefence => _tr(context, 'foreign:roleMissileDefence'),
      BuildingType.spaceCentre => _tr(context, 'foreign:roleSpaceCentre'),
      BuildingType.dataCentre => _tr(context, 'foreign:roleDataCentre'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final groups = objectsAt(state, tile);
    final grouped = {for (final e in groups.entries) e.key: _grouped(e.value)};
    // With fog of war a building out of sight is shown as it was last seen.
    final sight = state.fogOfWar ? Vision.of(state, state.currentPlayerId, reveal: true) : null;
    int? lastSeen(Object o) => o is Building && sight != null && !sight.sees(o.position)
        ? Perception.lastSeen(state, state.currentPlayerId, o.id) ?? state.turn
        : null;
    final card = Container(
      key: const ValueKey('foreignCard'),
      decoration: HudStyle.box(color: HudStyle.panelSolid),
      padding: EdgeInsets.fromLTRB(12, 10, 6, big ? 12 : 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, e) in groups.entries.indexed) ...[
            if (i > 0) const Divider(height: 16, thickness: 1, color: HudStyle.rim),
            _owner(context, e.key, close: i == 0),
            const SizedBox(height: 6),
            for (final o in grouped[e.key]!.take(maxRows))
              _row(context, o.$1, colorOf(state, e.key), group: o.$2, lastSeen: lastSeen(o.$1)),
            if (grouped[e.key]!.length > maxRows)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Text(
                    context.t('foreign:moreHere', args: {'count': grouped[e.key]!.skip(maxRows).fold<int>(0, (n, o) => n + o.$2.length)}),
                    style: const TextStyle(color: HudStyle.text, fontSize: 13)),
              ),
          ],
        ],
      ),
    );
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: maxWidth), child: card),
    );
  }

  Widget _owner(BuildContext context, String id, {required bool close}) {
    final color = colorOf(state, id);
    final name = playerNameIn(state, id);
    final (rel, relColor, relIcon, relTip) = relation(state, id, context: context);
    final ai = aiLevelOf?.call(id);
    Widget chip(String text, Color c, {Key? key, String? tip, IconData? icon}) {
      final box = Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.withValues(alpha: 0.7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
          Text(text, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );
      return tip == null ? box : Tooltip(message: tip, child: box);
    }

    return Row(children: [
      // The owner's colour as on the map: a pennant on a dark disc.
      Container(
        key: ValueKey('owner-$id'),
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1A2230),
          border: Border.all(color: color, width: 2.2),
        ),
        child: Icon(Icons.flag_rounded, size: 18, color: color),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 3, children: [
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor(color),
                fontWeight: FontWeight.w800,
                fontSize: big ? 16 : 15,
                shadows: const [Shadow(color: Color(0x99000000), blurRadius: 2)],
              )),
          chip(rel, relColor, key: ValueKey('relation-$id'), tip: relTip, icon: relIcon),
          if (ai != null)
            chip(context.t('foreign:aiLevel', args: {'level': ai.nameIn(context)}), HudStyle.gold, key: ValueKey('ai-$id'), tip: aiDifficultyDescription(ai)),
        ]),
      ),
      if (close)
        IconButton(
          tooltip: context.t('common:close'),
          onPressed: onClose,
          icon: const Icon(Icons.close, color: HudStyle.text),
          style: IconButton.styleFrom(minimumSize: const Size(HudStyle.touch, HudStyle.touch)),
        ),
    ]);
  }

  /// One row per building and per kind of unit: a troop of many units of
  /// one kind is one row with their number, not a row for each.
  static List<(Object, List<Unit>)> _grouped(List<Object> objects) {
    final out = <(Object, List<Unit>)>[];
    final byType = <UnitType, List<Unit>>{};
    for (final o in objects) {
      if (o is Unit) {
        final list = byType[o.type];
        if (list == null) {
          final fresh = byType[o.type] = [o];
          out.add((o, fresh));
        } else {
          list.add(o);
        }
      } else {
        out.add((o, const []));
      }
    }
    return out;
  }

  /// [lastSeen]: a building out of sight, remembered from that round.
  Widget _row(BuildContext context, Object o, Color color, {List<Unit> group = const [], int? lastSeen}) {
    final b = o is Building ? o : null;
    final u = o is Unit ? o : null;
    final many = group.length > 1;
    final name = many
        ? '${group.length} ${u!.type.nameIn(context, count: group.length)}'
        : u?.type.nameIn(context) ?? b!.type.nameIn(context);
    final hp = many ? group.fold<int>(0, (n, x) => n + x.currentHealth) : u?.currentHealth ?? b!.currentHealth;
    final maxHp = many ? group.fold<int>(0, (n, x) => n + x.maxHealth) : u?.maxHealth ?? b!.maxHealth;
    final portrait = big ? 52.0 : 46.0;
    final combat = u?.combatCapability;
    final fire = b == null ? null : TowerFire.of(state, b);
    // What the map draws on this tap: the reaches of someone one is at war with (a troop of one kind reaches as one of it).
    final reaches = !DiplomacyRules.atWar(state, state.currentPlayerId, u?.ownerID ?? b!.ownerID)
        ? const <TowerReach>[]
        : u != null
            ? DefenseView.reachesOfUnit(state, u, enemy: true)
            : DefenseView.reachesOf(state, b!, enemy: true);
    return Padding(
      key: ValueKey('foreign-${u?.id ?? b!.id}'),
      padding: const EdgeInsets.only(bottom: 6, right: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: portrait,
          height: portrait,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0xFF324055), Color(0xFF1A2230)]),
            border: Border.all(color: color, width: 2.2),
          ),
          child: u != null
              ? ModelIcon.unit(u.type, owner: color, size: portrait * 0.82)
              : ModelIcon.building(b!.type, ownerId: b.ownerID, owner: color, size: portrait * 0.82),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Flexible(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w700, fontSize: big ? 16 : 15)),
              ),
              const SizedBox(width: 6),
              if (b != null) ...[
                _Tag(context.t('foreign:level', args: {'level': b.level}), HudStyle.gold),
                if (lastSeen != null) ...[const SizedBox(width: 6), _Tag(context.t('foreign:remembered'), soft)],
              ] else
                _Tag(unitClass(u!, context: context), u.isCombatUnit ? HudStyle.bad : soft),
            ]),
            const SizedBox(height: 4),
            if (lastSeen != null) ...[
              Text(
                  lastSeen == state.turn
                      ? context.t('foreign:lastSeenRound')
                      : context.t('foreign:lastSeenIn', args: {'round': lastSeen}),
                  key: const ValueKey('lastSeen'),
                  maxLines: 2,
                  style: const TextStyle(color: soft, fontSize: 12.5)),
              const SizedBox(height: 2),
              Text(context.t('foreign:troopsUnknown'),
                  maxLines: 2, style: const TextStyle(color: soft, fontSize: 12.5)),
            ] else ...[
            Row(children: [
              SizedBox(width: big ? 110 : 96, child: BreachBar(hp: hp, max: maxHp, falls: b != null && BuildingFall.applies(b))),
              const SizedBox(width: 6),
              // A troop: the health of all of it, and how full that is.
              Flexible(
                child: Text(
                    many
                        ? '${shortAmount(hp)}/${shortAmount(maxHp)} · ${maxHp == 0 ? 0 : (hp * 100 / maxHp).round()} %'
                        : '$hp/$maxHp',
                    key: const ValueKey('foreignHealth'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: soft, fontSize: 12.5)),
              ),
            ]),
            const SizedBox(height: 3),
            // Fighters and shooting buildings: attack, defence, range, shots.
            if (combat != null) ...[
              many ? FireStats.troop(group, color: soft) : FireStats.unit(u!, color: soft),
              if (!many && big) UnitCounterLines(spec: u!.spec, color: soft),
              if (!many && big) StealthLines(state: state, unit: u!, mine: false, color: soft),
              // Sheltered by its tower, barracks or wall: harder to hit.
              if (u != null)
                if (GarrisonRules.buildingOf(state, u) case final shelter?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                      context.t('foreign:sheltered', args: {'name': shelter.type.nameIn(context), 'bonus': GarrisonRules.bonus(state, u)}),
                      key: const ValueKey('foreignGarrison'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HudStyle.gold, fontSize: 12.5)),
                ),
            ] else if (fire != null) ...[
              FireStats.tower(fire, color: soft),
              if (BuildingFall.note(b) case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(note,
                      key: const ValueKey('breachNote'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: CombatRules.inBreach(b!) ? HudStyle.bad : soft, fontSize: 12.5)),
                ),
              const SizedBox(height: 2),
              Text(fire.targets, style: const TextStyle(color: soft, fontSize: 12.5)),
            ] else
              // How a city is taken reads in full (up to three lines).
              Text(b != null ? (cityRole(state, b, context: context) ?? buildingRole(b, context: context)) : unitRole(u!, context: context),
                  key: const ValueKey('foreignRole'),
                  maxLines: b != null && cityRole(state, b) != null ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: soft, fontSize: 12.5)),
            if (reaches.isNotEmpty) ReachLines(reaches, color: soft),
            // Their moves are doubled on their land: without this they are taken for slower than they are.
            if (b == null)
              Text(context.t('foreign:ownLandRule'),
                  key: const ValueKey('foreignOwnLand'), style: const TextStyle(color: soft, fontSize: 12.5)),
            if (b?.type == BuildingType.cityCenter)
              if (BuildingFall.note(b) case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(note,
                      key: const ValueKey('breachNote'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: CombatRules.inBreach(b!) ? HudStyle.bad : soft, fontSize: 12.5)),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;

  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

