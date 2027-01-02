// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_labels.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';
import 'foreign_card_3d.dart';
import 'hud_style.dart';

/// Whose tile or troops these are: the country's flag and name and how it stands to the player, the same line on every
/// card. With [onOpen] a tap opens diplomacy with this country. The country's colour is on the flag only: a red
/// country at peace must not look like war.
class OwnerLine extends StatelessWidget {
  final GameState state;
  final String owner;

  /// The level a computer player plays on (null: a person, or unknown).
  final AiDifficulty? aiLevel;

  /// Null: nothing to open, and no arrow.
  final VoidCallback? onOpen;

  final bool big;

  const OwnerLine({super.key, required this.state, required this.owner, this.aiLevel, this.onOpen, this.big = false});

  /// Whether the diplomacy window lists [id]. [game] is the whole game, as that window reads it.
  static bool listed(GameState game, String id) =>
      id != game.currentPlayerId && game.playerManager.playerIds.contains(id) && !game.isEliminated(id);

  /// How wide the line is with the name and the relation in one row (the level of a computer player may go below).
  static double oneRowWidth(BuildContext context, GameState state, String owner, {bool big = false}) {
    double text(String value, double size, FontWeight weight) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: DefaultTextStyle.of(context).style.merge(TextStyle(fontSize: size, fontWeight: weight))),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final (relation, _, _, _) = ForeignCard3D.relation(state, owner, context: context);
    // Frame, padding and flag; name; the chip with its icon; the arrow.
    return 55 + text(playerNameIn(state, owner), big ? 16 : 15, FontWeight.w800) + 6 + 32 + text(relation, 12, FontWeight.w700) + 26;
  }

  /// At least this high, for a finger.
  static const double minHeight = 48;

  @override
  Widget build(BuildContext context) {
    final color = ForeignCard3D.colorOf(state, owner);
    final name = playerNameIn(state, owner);
    final (relation, relationColor, relationIcon, relationTip) = ForeignCard3D.relation(state, owner, context: context);
    final ai = aiLevel;
    Widget chip(String text, Color c, {required Key key, required String tip, IconData? icon}) => Tooltip(
          message: tip,
          child: Container(
            key: key,
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: c.withValues(alpha: 0.7)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
              Flexible(child: Text(text, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700))),
            ]),
          ),
        );

    final line = Material(
      key: ValueKey('ownerLine-$owner'),
      color: const Color(0x14FFFFFF),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: HudStyle.rim)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
            child: Row(children: [
              // The owner's colour as on the map: a pennant on a dark disc.
              Container(
                key: ValueKey('owner-$owner'),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1A2230),
                  border: Border.all(color: color, width: 2.2),
                ),
                child: Icon(Icons.flag_rounded, size: 18, color: color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 3, children: [
                  Text(name, style: TextStyle(color: HudStyle.text, fontWeight: FontWeight.w800, fontSize: big ? 16 : 15)),
                  chip(relation, relationColor, key: ValueKey('relation-$owner'), tip: relationTip, icon: relationIcon),
                  if (ai != null)
                    chip(context.t('foreign:aiLevel', args: {'level': ai.nameIn(context)}), HudStyle.gold,
                        key: ValueKey('ai-$owner'), tip: aiDifficultyDescription(ai)),
                ]),
              ),
              if (onOpen != null) const Icon(Icons.chevron_right, size: 26, color: HudStyle.text),
            ]),
          ),
        ),
      ),
    );
    return onOpen == null
        ? line
        : Tooltip(message: context.t('foreign:openDiplomacy', args: {'name': name}), child: Semantics(button: true, child: line));
  }
}
