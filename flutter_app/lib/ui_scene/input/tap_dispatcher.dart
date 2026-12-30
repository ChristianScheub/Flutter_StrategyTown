// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import '../../ui3d/hud/model_icon.dart';
import '../../ui3d/input/tap_resolver.dart';
import '../../ui3d/render/air_bases_view.dart';
import '../../ui3d/render/gather_marks.dart';
import '../camera/map_camera.dart';
import '../map_render_input.dart';
import '../models/objects_layer.dart' show ObjectsLayer;
import '../models/objects/sight_plan.dart';
import 'object_picker.dart';
import 'tap_logic.dart';
import '../../l10n/engine_texts.dart';

/// Turns a tap on the realistic map into the calls the classic map makes
/// (`onTileTap`, `onUnitTap`, `onBuildingTap`, `onTroopTap`) with the classic
/// rules ([TapResolver]); the tile comes from a ray to the ground, the object
/// from a ray against the models.
class TapDispatcher {
  final MapRenderInput input;
  final SceneMapCamera camera;

  const TapDispatcher(this.input, this.camera);

  /// What a tap at [screen] asks for; null if it hit nothing (the sky).
  MapTap? resolve(Offset screen) {
    final under = _airBaseTap(screen) ?? _resolve(screen);
    return _gatherTap(screen, under) ?? under;
  }

  /// A tap on a "+" or tick of a group: the tile it belongs to. Null: it is not on one, and means what it would reach
  /// without the marks ([under], see [GatherMarks.within]).
  MapTap? _gatherTap(Offset screen, MapTap? under) {
    final m = input.map;
    if (m.gather.isEmpty) return null;
    final within = GatherMarks.within(under,
        marked: m.gather.keys,
        targets: input.attackTargets ?? const <Position>{},
        units: m.units,
        buildings: m.buildings,
        ground: (p) => m.map.getTileAt(p.x, p.y).type,
        enemyUnits: m.enemyUnits,
        enemyBuildings: m.enemyBuildings);
    if (within == 0) return null;
    final hit = GatherMarks.hit([
      for (final p in m.gather.keys)
        if (markOf(camera, p) case final at?) (at - screen, p),
    ], within: within);
    return hit == null ? null : TapTile(hit);
  }

  /// Where the mark of the tile [p] is drawn on the realistic map (null: not in view).
  static Offset? markOf(SceneMapCamera camera, Position p) {
    final ground = camera.heightAt?.call(p.x.toDouble(), p.y.toDouble()) ?? 0;
    final count = camera.screenOf(Offset(p.x.toDouble(), p.y.toDouble()), ground + ObjectsLayer.badgeLift, at: camera.aim);
    return count == null ? null : GatherMarks.above(count, camera.zoom);
  }

  /// A tap on the number of aircraft of a base (48 dp), see [AirBaseView.tap]. Null: it is not on one.
  MapTap? _airBaseTap(Offset screen) {
    final m = input.map;
    final ground = camera.heightAt;
    final hit = AirBaseView.hit([
      for (final base in m.airBases)
        if (camera.screenOf(Offset(base.at.x.toDouble(), base.at.y.toDouble()),
                (ground?.call(base.at.x.toDouble(), base.at.y.toDouble()) ?? 0) + ObjectsLayer.airBadgeLift,
                at: camera.aim)
            case final home?)
          (home - screen, base),
    ]);
    if (hit == null) return null;
    final owner = hit.lead.ownerID;
    return AirBaseView.tap(hit,
        under: camera.tileAt(screen),
        picksTile: m.picksTile,
        moves: m.validMovePositions,
        targets: input.attackTargets,
        buildingId: [...m.buildings, ...?m.enemyBuildings]
            .where((b) => b.type == BuildingType.airfield && b.position == hit.at && b.ownerID == owner)
            .firstOrNull
            ?.id,
        carrierId: [...m.units, ...?m.enemyUnits]
            .where((u) => u.spec.hangar > 0 && u.position == hit.at && u.ownerID == owner)
            .firstOrNull
            ?.id);
  }

  MapTap? _resolve(Offset screen) {
    final tile = camera.tileAt(screen);
    if (tile == null) return null;
    final m = input.map;
    final ray = camera.rayAt(screen);
    final height = camera.heightAt ?? (double _, double _) => 0.0;
    final steps = unitSteps([...m.buildings, ...?m.enemyBuildings]);
    final parapets = wallUnitTiles(
      units: m.units,
      enemyUnits: m.enemyUnits ?? const [],
      inSight: m.inSight,
    ).intersection({
      for (final b in [...m.buildings, ...?m.enemyBuildings])
        if (b.type == BuildingType.wall) b.position,
    });
    final candidates = pickCandidates(
      units: m.units,
      buildings: m.buildings,
      enemyUnits: m.enemyUnits ?? const [],
      enemyBuildings: m.enemyBuildings ?? const [],
      inSight: m.inSight,
      passengers: input.passengers,
    );
    // A tap on a drawn figure means that unit and its tile, also where a building (see-through then) is in front of
    // it or its feet reach over the tile in front.
    final figure = ObjectPicker.pick(ray, onFloors(figureCandidates(candidates), steps, height, parapets: parapets), height);
    final object = figure ?? ObjectPicker.pick(ray, onFloors(candidates, steps, height, parapets: parapets), height);
    return resolverFor(
      units: m.units,
      buildings: m.buildings,
      enemyUnits: m.enemyUnits,
      enemyBuildings: m.enemyBuildings,
      selectedUnitId: m.selectedUnitId,
      validMoves: m.validMovePositions,
      picksTile: m.picksTile,
      boards: m.boards,
      gathers: m.gathers,
    ).resolve(object: object, tile: figure?.position ?? tile);
  }

  /// Sends [tap] to the game. [onTile] sees every tile tap first (the founding note).
  void dispatch(BuildContext context, MapTap tap, {void Function(Position)? onTile}) {
    final m = input.map;
    final at = switch (tap) {
      TapTile(:final position) || ChooseAt(:final position) => position,
      TapUnit(:final id) => m.units.where((u) => u.id == id).firstOrNull?.position,
      TapBuilding() => null,
    };
    if (at != null) m.onTapAt?.call(at);
    switch (tap) {
      case TapTile(:final position):
        onTile?.call(position);
        m.onTileTap(position);
      case TapUnit(:final id):
        m.onUnitTap(id);
      case TapBuilding(:final id):
        m.onBuildingTap(id);
      case ChooseAt(:final position):
        _choose(context, position, onTile);
    }
  }

  /// "Aircraft (6)" under an airfield with aircraft.
  String? _aircraftNote(BuildContext context, Building b) {
    if (b.type != BuildingType.airfield) return null;
    final base = input.map.airBases.where((a) => a.at == b.position && a.lead.ownerID == b.ownerID).firstOrNull;
    return base == null ? null : context.t('air:inHangar', args: {'count': base.count});
  }

  void _choose(BuildContext context, Position position, void Function(Position)? onTile) {
    final m = input.map;
    final buildings = m.buildings.where((b) => b.position == position).toList();
    final units = m.units.where((u) => u.position == position).toList();
    final onTroop = input.onTroopTap;
    final plan = planChoice(
        buildings: buildings, units: units, passengers: input.passengers, hasTroopCallback: onTroop != null);
    if (plan is SelectTroop) {
      onTroop!(position, plan.type);
      return;
    }
    final troops = <UnitType, List<Unit>>{};
    final aboard = <Unit>[];
    for (final u in units) {
      if (input.passengers.contains(u.id)) {
        aboard.add(u);
      } else {
        (troops[u.type] ??= []).add(u);
      }
    }
    Widget row(BuildContext context, Widget icon, String title, String kind, VoidCallback pick, {String? note}) =>
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Navigator.of(context).pop();
            pick();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF263040),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: HudStyle.rim),
            ),
            child: Row(children: [
              SizedBox.square(dimension: 40, child: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600, fontSize: 15)),
                  if (note != null) Text(note, style: const TextStyle(color: HudStyle.gold, fontSize: 12)),
                ]),
              ),
              Text(kind, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
            ]),
          ),
        );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('tapDispatcher:title')),
        content: SizedBox(
          width: 340,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final b in buildings)
                row(context, ModelIcon.building(b.type, ownerId: b.ownerID), b.type.nameIn(context), context.t('tapDispatcher:building'), () => m.onBuildingTap(b.id),
                    note: _aircraftNote(context, b)),
              for (final MapEntry(key: type, value: list) in troops.entries.toList()
                ..sort((a, b) => b.value.length.compareTo(a.value.length)))
                if (onTroop == null)
                  for (final u in list)
                    row(context, ModelIcon.unit(u.type), m.unitName?.call(u.type, [u]) ?? u.type.nameIn(context), context.t('tapDispatcher:unit'), () => m.onUnitTap(u.id))
                else if (list.length == 1)
                  row(context, ModelIcon.unit(type), m.unitName?.call(type, list) ?? type.nameIn(context), context.t('tapDispatcher:unit'), () => m.onUnitTap(list.single.id))
                else
                  row(context, ModelIcon.unit(type), '${list.length} ${m.unitName?.call(type, list) ?? type.nameIn(context, count: list.length)}', context.t('tapDispatcher:troop'),
                      () => onTroop(position, type),
                      note: context.t('tapDispatcher:ready', args: {'ready': list.where((u) => u.canAct).length, 'total': list.length})),
              for (final u in aboard)
                row(context, ModelIcon.unit(u.type), m.unitName?.call(u.type, [u]) ?? u.type.nameIn(context), context.t('tapDispatcher:onBoard'), () => m.onUnitTap(u.id)),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
            onPressed: () {
              Navigator.of(context).pop();
              onTile?.call(position);
              m.onTileTap(position);
            },
            child: Text(context.t('tapDispatcher:justTile')),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(96, HudStyle.touch)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t('common:cancel')),
          ),
        ],
      ),
    );
  }
}
