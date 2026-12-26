import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';

/// The name of a place a mission speaks of, on the tile where its sign stands.
typedef PlaceSign = ({Position at, String name});

/// The signs of the named places, drawn the same way on every map. They are only drawn: they take no tap.
abstract final class PlaceSigns {
  /// The places of the mission of [state]; [nameOf] writes the name.
  static List<PlaceSign> of(GameState state, String Function(String mission, String place) nameOf) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null || progress.verdict != null) return const [];
    return [
      for (final p in ObjectiveLibrary.of(scenario!.id).places)
        (at: Position(x: p.x, y: p.y), name: nameOf(scenario.id, p.id)),
    ];
  }

  static const _fontSize = 12.0, _gap = 3.0, _lift = 14.0;

  /// Where signs of [sizes] go whose places are at [feet] on the screen: just above the place where that is free, else
  /// the nearest free spot above, below or beside it. They keep clear of [taken] and of each other.
  static List<Rect> layout(List<Size> sizes, List<Offset> feet, List<Rect> taken) {
    final room = [...taken];
    return [
      for (var i = 0; i < sizes.length; i++)
        () {
          final size = sizes[i];
          final home = Rect.fromLTWH(feet[i].dx - size.width / 2, feet[i].dy - _lift - size.height, size.width, size.height);
          final up = size.height + _gap, side = size.width / 2 + 24;
          Rect? free;
          for (var ring = 0; ring < 8 && free == null; ring++) {
            for (final move in [
              Offset(0, -ring * up),
              Offset(0, ring * up + _lift),
              Offset(-ring * side, -ring * up / 2),
              Offset(ring * side, -ring * up / 2),
            ]) {
              final at = home.shift(move);
              if (!room.any(at.overlaps)) {
                free = at;
                break;
              }
            }
          }
          room.add(free ?? home);
          return free ?? home;
        }(),
    ];
  }

  /// Draws the signs of [names] at [feet] (screen points) in the size the phone's text setting asks for.
  static void paint(Canvas canvas, List<String> names, List<Offset> feet,
      {required TextScaler scaler, List<Rect> keepClear = const []}) {
    if (names.isEmpty) return;
    final texts = [
      for (final name in names)
        TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
              text: name,
              style: TextStyle(
                  fontFamily: 'Roboto', fontSize: scaler.scale(_fontSize), fontWeight: FontWeight.w700, color: const Color(0xFFFFE3A6), height: 1.1)),
        )..layout(),
    ];
    final rects = layout([for (final t in texts) Size(t.width + 16, t.height + 8)], feet, keepClear);
    for (var i = 0; i < texts.length; i++) {
      final box = RRect.fromRectAndRadius(rects[i], const Radius.circular(8));
      canvas.drawRRect(box, Paint()..color = const Color(0xE6101722));
      canvas.drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xB3E3C27E));
      texts[i].paint(canvas, rects[i].topLeft + const Offset(8, 4));
      texts[i].dispose();
    }
  }
}
