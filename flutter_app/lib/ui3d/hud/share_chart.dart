import 'package:flutter/material.dart';

import 'package:game_core/game_core.dart';

/// Stacked shares of every player over the rounds (each round adds up to
/// the full height); the own player is outlined. The chart of the Empire
/// window (Timeline) and of the end of a game.
class SharePainter extends CustomPainter {
  SharePainter({
    required this.history,
    required this.ids,
    required this.colors,
    required this.value,
    required this.own,
    this.metric,
  });

  final List<RoundStats> history;
  final List<String> ids;
  final Map<String, Color> colors;

  /// What of a player's round is compared.
  final int Function(PlayerRoundStats) value;

  /// What [value] stands for (only to see that it changed).
  final Object? metric;
  final String own;

  @override
  void paint(Canvas canvas, Size size) {
    final n = history.length;
    if (n < 2 || size.width <= 0) return;
    // Bottom edge of each player's band per round, from the top player down.
    final tops = List.generate(ids.length + 1, (_) => List<double>.filled(n, 0));
    for (var r = 0; r < n; r++) {
      final players = history[r].players;
      final total = players.values.fold(0, (a, p) => a + value(p));
      var acc = 0.0;
      for (var i = 0; i < ids.length; i++) {
        tops[i][r] = acc;
        final p = players[ids[i]];
        if (total > 0 && p != null) acc += value(p) / total;
      }
      tops[ids.length][r] = total > 0 ? acc : 1;
    }
    double x(int r) => size.width * r / (n - 1);
    for (var i = 0; i < ids.length; i++) {
      final path = Path()..moveTo(x(0), tops[i][0] * size.height);
      for (var r = 1; r < n; r++) {
        path.lineTo(x(r), tops[i][r] * size.height);
      }
      for (var r = n - 1; r >= 0; r--) {
        path.lineTo(x(r), tops[i + 1][r] * size.height);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = colors[ids[i]]!.withValues(alpha: ids[i] == own ? 0.95 : 0.78));
      if (ids[i] == own) {
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = const Color(0xFFEFE8DA));
      }
    }
    // Faint lines every quarter.
    final grid = Paint()
      ..color = const Color(0x33EFE8DA)
      ..strokeWidth = 1;
    for (var q = 1; q < 4; q++) {
      final y = size.height * q / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(SharePainter old) =>
      !identical(old.history, history) || old.metric != metric || old.own != own || old.ids.length != ids.length;
}
