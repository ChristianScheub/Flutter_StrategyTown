import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// Every model at time [t], drawn anew or (with [cached]) from the pictures
/// of [models] made before.
Future<List<int>> _sheet(ModelPainter models, double t, {required bool cached}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 1000, 820), Paint()..color = Ui3dTheme.grass);
  models.beginFrame();
  const cell = 100.0;
  var i = 0;
  for (final type in BuildingType.values) {
    for (final level in [1, 4]) {
      var b = Building.create(type, const Position(x: 0, y: 0), ownerID: 'me');
      b = b.copyWith(level: level, currentHealth: level == 4 ? (b.maxHealth * 0.6).round() : null);
      final at = Offset(50.3 + (i % 10) * cell, 80.7 + (i ~/ 10) * cell * 0.9);
      final owner = level == 1 ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first;
      final links = type == BuildingType.wall && level == 4
          ? const [WallLink(1, 0, 0.5, 0), WallLink(0, 1, 0.72, 3.5)]
          : const <WallLink>[];
      if (cached) {
        models.cachedBuilding(canvas, b, at, owner, t, links: links);
      } else {
        models.building(canvas, b, at, owner, t, links: links);
      }
      i++;
    }
  }
  var k = 0;
  for (final type in UnitType.values) {
    if (type == UnitType.virtualTower) continue;
    final u = TestUnit(
        id: 'u$k', position: const Position(x: 0, y: 0), ownerID: 'me', type: type, actionsLeft: k % 2,
        hp: k % 3 == 0 ? 3 : null);
    final at = Offset(30.2 + (k % 16) * 60, 560.4 + (k ~/ 16) * 110);
    final owner = k.isEven ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors[1];
    if (cached) {
      models.cachedUnit(canvas, u, at, u.isAir ? 26 : 0, owner, t);
    } else {
      models.unit(canvas, u, at, u.isAir ? 26 : 0, owner, t);
    }
    k++;
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(1000, 820);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  test('a model drawn from its pictures looks exactly like one drawn anew, moving parts included', () async {
    final fresh = ModelPainter();
    final cached = ModelPainter();
    // The first frame records; the later ones play back at other times.
    for (final t in [0.4, 1.7, 3.05]) {
      final a = await _sheet(fresh, t, cached: false);
      final b = await _sheet(cached, t, cached: true);
      var diff = 0;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) diff++;
      }
      expect(diff, 0, reason: 'at t=$t');
    }
    fresh.dispose();
    cached.dispose();
  });

  test('the moving parts move: frames at other times differ', () async {
    final models = ModelPainter();
    final a = await _sheet(models, 0.4, cached: true);
    final b = await _sheet(models, 1.7, cached: true);
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) diff++;
    }
    expect(diff, greaterThan(0));
    models.dispose();
  });

  test('objects of a scene keep their recorded model and look the same over frames', () async {
    final field = TerrainField(FakeMap().tileAt);
    final units = [
      for (var i = 0; i < 6; i++)
        TestUnit(id: 'u$i', position: Position(x: i % 3, y: i ~/ 3), ownerID: i.isEven ? 'me' : 'them',
            type: UnitType.values[(i * 3) % 10]),
    ];
    final buildings = [Building.create(BuildingType.barracks, const Position(x: 2, y: 2), ownerID: 'me')];
    final scene = SceneLayout.build(field: field, units: units, buildings: buildings);
    Future<List<int>> frame(ModelPainter models, double t, {required bool cached}) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.translate(300, 100);
      models.beginFrame();
      for (final o in scene) {
        final owner = o.own ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first;
        if (cached) {
          models.cachedObject(canvas, o, owner, t);
        } else if (o.building case final b?) {
          models.building(canvas, b, o.ground, owner, t, links: o.links);
        } else {
          models.unit(canvas, o.unit!, o.ground, o.lift, owner, t);
        }
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(600, 300);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      picture.dispose();
      image.dispose();
      return bytes!.buffer.asUint8List();
    }

    final fresh = ModelPainter(), cached = ModelPainter();
    for (final t in [0.2, 0.9, 2.4]) {
      expect(await frame(cached, t, cached: true), await frame(fresh, t, cached: false), reason: 'at t=$t');
    }
    expect(scene.where((o) => o.drawn != null), isNotEmpty);
    fresh.dispose();
    cached.dispose();
  });
}
