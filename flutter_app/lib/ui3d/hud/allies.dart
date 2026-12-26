import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../l10n/app_texts.dart';
import '../render/scene_painter.dart' show OwnerColors;

/// The player's allies in a campaign mission: their own colours everywhere things are coloured by their owner (no enemy
/// gets one of them) and the word "Ally" beside their name. Free games, where alliances come and go, are not touched.
abstract final class Allies {
  /// The first ally's colour and a much lighter one for a second.
  static const List<Color> shades = [Color(0xFF1AA39A), Color(0xFFA7F0E8)];

  static List<String> of(GameState state, String me) {
    final id = state.scenario?.id;
    if (id == null || Campaign.byId(id) == null) return const [];
    return state.diplomacy.alliesOf(me).where((a) => a != me).toList()..sort();
  }

  /// [countries] (the colours a scenario gives its countries) with the allies' own colours in it.
  static Map<String, Color> colours(GameState state, String me, Map<String, Color> countries) {
    final allies = of(state, me);
    if (allies.isEmpty) return countries;
    // The same map while nothing changed: the map layers compare it by identity.
    final key = '${allies.join(',')}|${countries.entries.map((e) => '${e.key}:${e.value.toARGB32()}').join(',')}';
    if (key != _key) {
      _key = key;
      _colours = {
        for (final e in countries.entries)
          if (!shades.contains(e.value)) e.key: e.value,
        for (var i = 0; i < allies.length; i++) allies[i]: shades[i % shades.length],
      };
    }
    return _colours;
  }

  static String _key = '';
  static Map<String, Color> _colours = const {};

  /// The colour of [owner]'s marks on the small maps, which otherwise show every other country as [rival].
  static Color mark(String owner, Color rival) {
    final c = OwnerColors.assigned[owner];
    return c != null && shades.contains(c) ? c : rival;
  }

  /// [name], marked when [id] is an ally of [me].
  static String named(GameState state, String me, String id, String name) =>
      of(state, me).contains(id) ? tr('allies:marked', args: {'name': name}) : name;
}
