import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:flutter_city_frontend/ui3d/render/building_eras.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Every building in every era it can have. Set `UI3D_ERA_GALLERY=<directory>`
/// to get the sheets: rows are buildings, columns the eras I to VI.
void main() {
  const names = {
    BuildingType.cityCenter: 'Stadtzentrum',
    BuildingType.housing: 'Wohnhäuser',
    BuildingType.farm: 'Farm',
    BuildingType.mine: 'Mine',
    BuildingType.lumberCamp: 'Holzfällerlager',
    BuildingType.sawmill: 'Sägewerk',
    BuildingType.mill: 'Mühle',
    BuildingType.masonsLodge: 'Steinmetz',
    BuildingType.warehouse: 'Lagerhaus',
    BuildingType.granary: 'Speicher',
    BuildingType.market: 'Markt',
    BuildingType.harbour: 'Hafen',
    BuildingType.lighthouse: 'Leuchtturm',
    BuildingType.dam: 'Staudamm',
    BuildingType.library: 'Bibliothek',
    BuildingType.university: 'Universität',
    BuildingType.greatLibrary: 'Große Bibliothek',
    BuildingType.arena: 'Arena',
    BuildingType.barracks: 'Kaserne',
    BuildingType.defensiveTower: 'Wehrturm',
    BuildingType.wall: 'Mauer',
    BuildingType.fortress: 'Festung',
    BuildingType.flakTower: 'Flakturm',
    BuildingType.airfield: 'Flugplatz',
    BuildingType.missileSilo: 'Raketensilo',
    BuildingType.missileDefence: 'Raketenabwehr',
    BuildingType.laserDefence: 'Laserabwehr',
    BuildingType.manhattanProject: 'Manhattan-Projekt',
    BuildingType.spaceCentre: 'Raumfahrtzentrum',
    BuildingType.dataCentre: 'Datenzentrum',
  };

  test('the sheets name every building type', () => expect(names.keys.toSet(), BuildingType.values.toSet()));

  test('every building can be drawn in every era', () async {
    final models = ModelPainter();
    final out = Platform.environment['UI3D_ERA_GALLERY'];
    if (out != null) {
      final font = await File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf').readAsBytes();
      await (FontLoader('Sheet')..addFont(Future.value(ByteData.sublistView(font)))).load();
      Directory(out).createSync(recursive: true);
    }
    const zoom = 3.2, cellW = 340.0, cellH = 310.0, left = 70.0, head = 50.0, perSheet = 5;
    void text(Canvas canvas, String s, Offset at, {double size = 22, Color color = const Color(0xFF1C1C1C), bool turned = false}) {
      final p = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: 'Sheet', fontSize: size, color: color)),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(at.dx, at.dy);
      if (turned) canvas.rotate(-1.5707963);
      p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
      canvas.restore();
      p.dispose();
    }

    final types = names.keys.toList();
    for (var page = 0; page * perSheet < types.length; page++) {
      final rows = types.skip(page * perSheet).take(perSheet).toList();
      final size = Size(left + 6 * cellW, head + rows.length * cellH);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & size, Paint()..color = Ui3dTheme.grass);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, head), Paint()..color = const Color(0xFFE9E4D6));
      canvas.drawRect(Rect.fromLTWH(0, 0, left, size.height), Paint()..color = const Color(0xFFE9E4D6));
      for (var e = 1; e <= 6; e++) {
        final era = EraRules.info(e);
        const german = ['Antike', 'Mittelalter', 'Schießpulver', 'Industrialisierung', 'Moderne', 'Digital'];
        text(canvas, '${era.roman}  ${german[e - 1]}', Offset(left + (e - 0.5) * cellW, head / 2), size: 24);
      }
      for (var r = 0; r < rows.length; r++) {
        final type = rows[r];
        text(canvas, names[type]!, Offset(left / 2, head + (r + 0.5) * cellH), turned: true);
        for (var e = 1; e <= 6; e++) {
          final cell = Rect.fromLTWH(left + (e - 1) * cellW, head + r * cellH, cellW, cellH);
          canvas.drawRect(cell.deflate(0.5), Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0x55000000));
          if (e < BuildingEras.unlockEra(type)) {
            text(canvas, 'noch nicht baubar', cell.center, size: 18, color: const Color(0xAA1C1C1C));
            continue;
          }
          final b = Building.create(type, const Position(x: 0, y: 0), ownerID: 'me');
          canvas.save();
          canvas.clipRect(cell);
          canvas.translate(cell.center.dx, cell.bottom - 78);
          canvas.scale(zoom);
          models.building(canvas, b, Offset.zero, Ui3dTheme.ownColor, 1.3, era: e);
          canvas.restore();
        }
      }
      final picture = recorder.endRecording();
      if (out != null) {
        final image = await picture.toImage(size.width.round(), size.height.round());
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/eras-${'${page + 1}'.padLeft(2, '0')}.png').writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
      }
      picture.dispose();
    }
    if (out != null) {
      // All buildings in one matrix as small as on the map at normal zoom
      // (a cell is about 100 pixels).
      const cell = 108.0, label = 130.0, top = 24.0;
      final size = Size(label + 6 * cell, top + types.length * cell);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Offset.zero & size, Paint()..color = Ui3dTheme.grass);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, top), Paint()..color = const Color(0xFFE9E4D6));
      canvas.drawRect(Rect.fromLTWH(0, 0, label, size.height), Paint()..color = const Color(0xFFE9E4D6));
      for (var e = 1; e <= 6; e++) {
        text(canvas, EraRules.romanOf(e), Offset(label + (e - 0.5) * cell, top / 2), size: 15);
      }
      for (var r = 0; r < types.length; r++) {
        final type = types[r];
        text(canvas, names[type]!, Offset(label / 2, top + (r + 0.5) * cell), size: 12);
        for (var e = BuildingEras.unlockEra(type); e <= 6; e++) {
          final at = Rect.fromLTWH(label + (e - 1) * cell, top + r * cell, cell, cell);
          canvas.save();
          canvas.clipRect(at);
          canvas.translate(at.center.dx, at.bottom - 24);
          canvas.scale(1.25);
          models.building(canvas, Building.create(type, const Position(x: 0, y: 0), ownerID: 'me'), Offset.zero,
              Ui3dTheme.ownColor, 1.3, era: e);
          canvas.restore();
        }
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.round(), size.height.round());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/matrix-small.png').writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }
    if (out != null) {
      // The small pictures of the build buttons (34 logical pixels, on a
      // screen with twice as many real ones).
      const icon = 34.0, cell = 44.0, label = 100.0, top = 18.0, dpr = 2.0;
      final size = Size(label + 6 * cell, top + types.length * cell);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(dpr);
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF1B232C));
      for (var e = 1; e <= 6; e++) {
        text(canvas, EraRules.romanOf(e), Offset(label + (e - 0.5) * cell, top / 2), size: 11, color: const Color(0xFFFFFFFF));
      }
      for (var r = 0; r < types.length; r++) {
        final type = types[r];
        text(canvas, names[type]!, Offset(label / 2, top + (r + 0.5) * cell), size: 9, color: const Color(0xFFFFFFFF));
        for (var e = BuildingEras.unlockEra(type); e <= 6; e++) {
          canvas.save();
          canvas.translate(label + (e - 1) * cell + (cell - icon) / 2, top + r * cell + (cell - icon) / 2);
          debugDrawModelIcon(canvas, const Size(icon, icon), building: type, era: e);
          canvas.restore();
        }
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage((size.width * dpr).round(), (size.height * dpr).round());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/hud-icons.png').writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }
    models.dispose();
  });
}
