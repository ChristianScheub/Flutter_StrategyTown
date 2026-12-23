import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/model_icon.dart';

/// The boxes the models really paint, in units of the icon size. The map draws
/// them for a tile, so a flat model (a cannon) is tiny in a square icon; the
/// box lets the portrait enlarge and centre it. Measured once per type, when
/// first shown, so a changed model needs no table.
abstract final class CodexFrames {
  static const _size = 96.0, _side = 288;
  static const _whole = Rect.fromLTWH(0, 0, 1, 1);
  static final _boxes = <Object, Rect>{};
  static final _pending = <Object, Future<Rect>>{};

  static Rect? of(Object type) => _boxes[type];

  static Future<Rect> measure({UnitType? unit, BuildingType? building}) {
    final Object key = unit ?? building!;
    return _pending[key] ??= _measure(unit, building).then((box) => _boxes[key] = box);
  }

  static Future<Rect> _measure(UnitType? unit, BuildingType? building) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(_size, _size);
      paintModelIcon(canvas, const Size.square(_size), unit: unit, building: building);
      final picture = recorder.endRecording();
      final image = await picture.toImage(_side, _side);
      final data = await image.toByteData();
      picture.dispose();
      image.dispose();
      if (data == null) return _whole;
      var left = _side, top = _side, right = -1, bottom = -1;
      for (var y = 0; y < _side; y++) {
        for (var x = 0; x < _side; x++) {
          // Faint pixels are the shadow under the model: it may be cut off.
          if (data.getUint8((y * _side + x) * 4 + 3) < 90) continue;
          if (x < left) left = x;
          if (x > right) right = x;
          if (y < top) top = y;
          if (y > bottom) bottom = y;
        }
      }
      if (right < 0) return _whole;
      return Rect.fromLTRB(
          (left - _size) / _size, (top - _size) / _size, (right + 1 - _size) / _size, (bottom + 1 - _size) / _size);
    } catch (_) {
      return _whole; // a model that cannot be made out of context
    }
  }
}

/// The portrait of a unit or a building.
class CodexArt extends StatefulWidget {
  final UnitType? unit;
  final BuildingType? building;
  final double size;

  const CodexArt.unit(UnitType this.unit, {super.key, required this.size}) : building = null;
  const CodexArt.building(BuildingType this.building, {super.key, required this.size}) : unit = null;

  @override
  State<CodexArt> createState() => _CodexArtState();
}

class _CodexArtState extends State<CodexArt> {
  Object get _type => widget.unit ?? widget.building!;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(CodexArt old) {
    super.didUpdateWidget(old);
    if (old.unit != widget.unit || old.building != widget.building) _measure();
  }

  void _measure() {
    if (CodexFrames.of(_type) != null) return;
    CodexFrames.measure(unit: widget.unit, building: widget.building).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(
          child: CustomPaint(painter: _ArtPainter(widget.unit, widget.building, CodexFrames.of(_type))),
        ),
      );
}

class _ArtPainter extends CustomPainter {
  final UnitType? unit;
  final BuildingType? building;
  final Rect? box;

  _ArtPainter(this.unit, this.building, this.box);

  @override
  void paint(Canvas canvas, Size size) {
    final r = box ?? CodexFrames._whole;
    // Small models are enlarged, but not without limit.
    final k = (1 / r.longestSide).clamp(0.6, 2.2);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-r.center.dx * size.width, -r.center.dy * size.height);
    try {
      paintModelIcon(canvas, size, unit: unit, building: building);
    } catch (_) {
      // stays empty, as ModelIcon does
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.unit != unit || old.building != building || old.box != box;
}
