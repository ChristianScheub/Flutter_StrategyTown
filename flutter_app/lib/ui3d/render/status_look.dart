// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Color, IconData, Icons;
import 'package:game_core/game_core.dart';

/// How a diplomatic status looks and is called: the colour and the sign of the name signs on the map, of the legend of the borders
/// and of the diplomacy window, in one place. A land that is the player's own, and one that a right of passage opens, have their own
/// look besides the four statuses.
abstract final class StatusLook {
  static const own = (color: Color(0xFF5B9BE6), icon: Icons.flag, word: 'Your land');
  static const passage = (color: Color(0xFFB8892E), icon: Icons.arrow_forward, word: 'Right of passage');

  static const peace = (color: Color(0xFF7D8DA1), icon: Icons.spa_outlined, word: 'At peace');
  static const war = (color: Color(0xFFD9534F), icon: Icons.gpp_maybe, word: 'At war');
  static const pact = (color: Color(0xFF3FA7A0), icon: Icons.handshake_outlined, word: 'Pact');
  static const alliance = (color: Color(0xFF5DB65D), icon: Icons.shield, word: 'Alliance');

  /// The look of [status] (null: the player's own land); a right of passage ([open] by a deal) shows as its own look.
  static ({Color color, IconData icon, String word}) of(DiplomaticStatus? status, {bool passage = false}) {
    if (passage && status != null) return StatusLook.passage;
    return switch (status) {
      null => own,
      DiplomaticStatus.peace => peace,
      DiplomaticStatus.war => war,
      DiplomaticStatus.pact => pact,
      DiplomaticStatus.alliance => alliance,
    };
  }
}
