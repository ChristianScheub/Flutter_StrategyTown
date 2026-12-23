import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The colours of the countries of a scenario, chosen so that one can tell them apart on the map: every country has its own, and
/// countries that lie beside each other differ as much as they can. None is blue like the sea or like the player's own land.
abstract final class FactionColors {
  /// The clearest ones first: they go to the countries that need them most. Those that could be taken for the ground (browns,
  /// greys, olive) come last.
  static const List<Color> palette = [
    Color(0xFFE53935), Color(0xFFFFD600), Color(0xFF8E24AA), Color(0xFFFB8C00), Color(0xFFF5F0E6),
    Color(0xFFE91E63), Color(0xFF00BFA5), Color(0xFFE040FB), Color(0xFF8B0000), Color(0xFFFF8A80),
    Color(0xFFC6FF00), Color(0xFFCE93D8), Color(0xFF880E4F), Color(0xFFFFF176), Color(0xFFE65100),
    Color(0xFF4A148C), Color(0xFFF06292), Color(0xFF00E676), Color(0xFFFF5722), Color(0xFFB388FF),
    Color(0xFFFFCC80), Color(0xFFAD1457), Color(0xFF80CBC4), Color(0xFFFFAB00), Color(0xFFD500F9),
    Color(0xFFC62828), Color(0xFF1DE9B6), Color(0xFFFF80AB), Color(0xFF7E57C2), Color(0xFFF8BBD0),
    Color(0xFF00897B), Color(0xFFFFB74D), Color(0xFFAEEA00), Color(0xFFA1673F), Color(0xFFD84315),
    Color(0xFFC2185B), Color(0xFF6D4C41), Color(0xFF3A2A35), Color(0xFF9E9E9E), Color(0xFFBCAAA4),
    Color(0xFF616161), Color(0xFFAFB42B),
  ];

  /// A colour for each of the countries, [neighbours] saying which lie beside each other. The countries with the most neighbours
  /// choose first; each takes a colour no other has (while there are enough) that is far from its neighbours'.
  static List<Color> assign(List<Set<int>> neighbours) {
    final n = neighbours.length;
    final order = [for (var i = 0; i < n; i++) i]..sort((a, b) {
        final d = neighbours[b].length.compareTo(neighbours[a].length);
        return d != 0 ? d : a.compareTo(b);
      });
    final chosen = List<int?>.filled(n, null);
    final uses = List<int>.filled(palette.length, 0);
    for (final i in order) {
      var best = 0;
      var bestScore = double.negativeInfinity;
      for (var c = 0; c < palette.length; c++) {
        var near = 1.0;
        for (final j in neighbours[i]) {
          final other = chosen[j];
          if (other != null) near = math.min(near, distance(palette[c], palette[other]));
        }
        // Far enough is far enough (then the clearer colour wins); a colour taken before only when all are.
        final score = math.min(near, 0.28) - 0.004 * c - uses[c];
        if (score > bestScore) {
          bestScore = score;
          best = c;
        }
      }
      chosen[i] = best;
      uses[best]++;
    }
    return [for (final c in chosen) palette[c!]];
  }

  /// How different two colours look (their distance in the OKLab space: about 0.1 is clearly different, 0.3 very).
  static double distance(Color a, Color b) {
    final p = _oklab(a), q = _oklab(b);
    final dl = p.$1 - q.$1, da = p.$2 - q.$2, db = p.$3 - q.$3;
    return math.sqrt(dl * dl + da * da + db * db);
  }

  static (double, double, double) _oklab(Color c) {
    double linear(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    final r = linear(c.r), g = linear(c.g), b = linear(c.b);
    double root(double v) => math.pow(v, 1 / 3).toDouble();
    final l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return (
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
      0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    );
  }
}
