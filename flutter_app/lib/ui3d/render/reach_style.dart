import 'dart:ui' show Color;

import 'defense_view.dart';

/// The looks of the reaches, the same on both map styles, in the legend and in
/// the cards. A reach must never be taken for a land, so none of them wears a
/// player's colour; one's own and the enemy's also differ in shape.
class ReachStyle {
  ReachStyle._();

  static const int ownArgb = 0xFF9EF2FF;
  static const int ownRadarArgb = 0xFFFF7AE0;

  /// The same as the realistic map has to be given it: its light lifts a colour towards white.
  static const int ownRadarLitArgb = 0xFFFF3CD2;

  /// The amber of enemy fire.
  static const int enemyArgb = 0xFFFFB020;
  static const int darkArgb = 0xFF10202A;

  static int argb(ReachKind kind, bool enemy) =>
      enemy ? enemyArgb : (kind == ReachKind.radar ? ownRadarArgb : ownArgb);

  static Color color(ReachKind kind, bool enemy) => Color(argb(kind, enemy));

  static const Color dark = Color(darkArgb);
}
