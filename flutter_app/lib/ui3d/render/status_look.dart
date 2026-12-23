// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Color, IconData, Icons;
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

/// How a diplomatic status looks and is called: the colour and the sign of the name signs on the map, of the legend of the borders
/// and of the diplomacy window, in one place. A land that is the player's own, and one that a right of passage opens, have their own
/// look besides the four statuses.
abstract final class StatusLook {
  static ({Color color, IconData icon, String word}) get own =>
      (color: const Color(0xFF5B9BE6), icon: Icons.flag, word: tr('statusLook:own'));
  static ({Color color, IconData icon, String word}) get passage =>
      (color: const Color(0xFFB8892E), icon: Icons.arrow_forward, word: tr('statusLook:passage'));

  static ({Color color, IconData icon, String word}) get peace =>
      (color: const Color(0xFF7D8DA1), icon: Icons.spa_outlined, word: tr('statusLook:peace'));
  static ({Color color, IconData icon, String word}) get war =>
      (color: const Color(0xFFD9534F), icon: Icons.gpp_maybe, word: tr('statusLook:war'));
  static ({Color color, IconData icon, String word}) get pact =>
      (color: const Color(0xFF3FA7A0), icon: Icons.handshake_outlined, word: tr('statusLook:pact'));
  static ({Color color, IconData icon, String word}) get alliance =>
      (color: const Color(0xFF5DB65D), icon: Icons.shield, word: tr('statusLook:alliance'));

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
