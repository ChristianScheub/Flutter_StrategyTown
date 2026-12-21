// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../ui3d/hud/hud_style.dart';

/// The options of a set-up that every kind of game has: a row for each [SetupOption] it shows, with a line of help under
/// it. Stateless: it shows [setup] and tells [onChanged] the set-up with the choice made, so the screen that holds the
/// draft decides what to do with it. The rows of the rivals and of the start distance belong to the free game and are
/// drawn by its screen.
///
/// An option in [hidden] has no row and keeps the value the set-up has (what a hidden option must be is the business of
/// the policy that hides it, `SetupPolicy` in PR 7); one in [fixed] has its row with the value, but cannot be changed (a
/// scenario sets it). [rival] and [rivals] are the words for the other players in the help texts ("country", "countries" in
/// a game of countries).
class GameOptionsPanel extends StatelessWidget {
  const GameOptionsPanel(
      {super.key,
      required this.setup,
      required this.onChanged,
      this.hidden = const {},
      this.fixed = const {},
      this.rival = 'rival',
      this.rivals = 'rivals'});

  final GameSetup setup;
  final ValueChanged<GameSetup> onChanged;
  final Set<SetupOption> hidden;
  final Set<SetupOption> fixed;
  final String rival, rivals;

  static const Map<MapSize, String> _zoomLabel = {MapSize.small: 'Close', MapSize.medium: 'Medium', MapSize.large: 'Wide'};
  static const Map<MapSize, String> _zoomArea = {MapSize.small: 'small', MapSize.medium: 'medium', MapSize.large: 'large'};

  bool _shows(SetupOption o) => !hidden.contains(o);
  ValueChanged<T>? _guard<T>(SetupOption o, ValueChanged<T> change) => fixed.contains(o) ? null : change;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_shows(SetupOption.citySpacing)) ...[
        const OptionLabel('City spacing'),
        OptionSeg<CitySpacing>(
          keyPrefix: 'spacing',
          values: CitySpacing.values,
          label: (c) => c.label,
          value: setup.citySpacing,
          onChanged: _guard(SetupOption.citySpacing, (c) => onChanged(setup.copyWith(citySpacing: c))),
        ),
        optionHelp(
            setup.citySpacing == CitySpacing.close
                ? 'Cities may stand close together, as long as they do not share land.'
                : 'Two cities need at least ${setup.citySpacing.gap} tiles between them, for you and for every $rival. '
                    'Each city gets more land of its own, and you will settle fewer.',
            key: const ValueKey('spacing-help')),
      ],
      if (_shows(SetupOption.startZoom)) ...[
        const OptionLabel('Starting zoom'),
        OptionSeg<MapSize>(
          keyPrefix: 'zoom',
          values: MapSize.values,
          label: (m) => _zoomLabel[m]!,
          value: setup.mapSize,
          onChanged: _guard(SetupOption.startZoom, (m) => onChanged(setup.copyWith(mapSize: m))),
        ),
        optionHelp('You see a ${_zoomArea[setup.mapSize]} area at first.'),
      ],
      if (_shows(SetupOption.researchVictory)) ...[
        const OptionLabel('Research victory'),
        OptionSeg<bool>(
          keyPrefix: 'researchVictory',
          values: const [false, true],
          label: (on) => on ? 'On' : 'Off',
          value: setup.researchVictory,
          onChanged: _guard(SetupOption.researchVictory, (on) => onChanged(setup.copyWith(researchVictory: on))),
        ),
      ],
      if (_shows(SetupOption.fogOfWar)) ...[
        const OptionLabel('Fog of war'),
        OptionSeg<bool>(
          keyPrefix: 'fog',
          values: const [false, true],
          label: (on) => on ? 'On' : 'Off',
          value: setup.fogOfWar,
          onChanged: _guard(SetupOption.fogOfWar, (on) => onChanged(setup.copyWith(fogOfWar: on))),
        ),
        optionHelp(
            setup.fogOfWar
                ? 'You see $rivals only where your units and buildings see. The computer players see you the same way.'
                : 'Off: you see every $rival, and the computer players know where your cities are.',
            key: const ValueKey('fog-help')),
      ],
      if (_shows(SetupOption.worldStyle)) ...[
        const OptionLabel('World'),
        OptionSeg<WorldStyle>(
          keyPrefix: 'world',
          values: WorldStyle.values,
          label: (m) => m.label,
          value: setup.worldStyle,
          onChanged: _guard(SetupOption.worldStyle, (m) => onChanged(setup.copyWith(worldStyle: m))),
        ),
        optionHelp(
            setup.worldStyle == WorldStyle.realistic
                ? 'Seas with coasts, bays and islands, and long rivers with fords. Mountains and forests lie in clusters.'
                : 'Classic: many small lakes and ponds, no seas and no rivers. Mountains and forests lie in clusters.',
            key: const ValueKey('world-help')),
      ],
      if (_shows(SetupOption.diplomacy)) ...[
        const OptionLabel('Diplomacy'),
        OptionSeg<DiplomacyMode>(
          keyPrefix: 'diplomacy',
          values: DiplomacyMode.values,
          label: (m) => m.label,
          value: setup.diplomacy,
          onChanged: _guard(SetupOption.diplomacy, (m) => onChanged(setup.copyWith(diplomacy: m))),
        ),
        optionHelp(
            setup.diplomacy == DiplomacyMode.deep
                ? 'Conquests, declared wars, broken treaties and troops on foreign land are remembered and fade over time. '
                    'Every computer player holds an opinion of every other player, and a reputation follows those who break their word.'
                : 'Classic: the computer players answer by the strength of the armies; only a left alliance is remembered.',
            key: const ValueKey('diplomacy-help')),
      ],
      if (_shows(SetupOption.events)) ...[
        const OptionLabel('Random events'),
        OptionSeg<EventFrequency>(
          keyPrefix: 'events',
          values: EventFrequency.values,
          label: (f) => f.label,
          value: setup.events,
          onChanged: _guard(SetupOption.events, (f) => onChanged(setup.copyWith(events: f))),
        ),
        optionHelp(
            setup.events.isOn
                ? '${setup.events.description} Drought, rich harvest, plague, flood, fog, ruins with a find and a magic sword. '
                    'Every player gets the same lot, and a weather report warns you three rounds ahead. '
                    'Floods and the receding water of a drought begin at round 60 or in era 2.'
                : 'Off: no random events. The game plays as it always did.',
            key: const ValueKey('events-help')),
      ],
      if (_shows(SetupOption.sky) && _shows(SetupOption.events) && setup.events.isOn) ...[
        const OptionLabel('Sky events'),
        OptionSeg<EventFrequency>(
          keyPrefix: 'sky',
          values: EventFrequency.values,
          label: (f) => f.label,
          value: setup.sky,
          onChanged: _guard(SetupOption.sky, (f) => onChanged(setup.copyWith(sky: f))),
        ),
        optionHelp(
            setup.sky.isOn
                ? 'Meteorites: four rings are marked on the map two rounds ahead; units in a ring lose most of their health, '
                    'buildings half, and each crater holds iron. Never the capital. From round 60 or era 2.'
                : 'Off: nothing falls from the sky (the default).',
            key: const ValueKey('sky-help')),
      ],
    ]);
  }
}

/// The small heading above a row of an option.
class OptionLabel extends StatelessWidget {
  const OptionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      );
}

/// The line of help under a row of an option ([key] is on the text, where the tests read it).
Widget optionHelp(String text, {Key? key}) =>
    Padding(padding: const EdgeInsets.only(top: 6), child: Text(text, key: key, style: const TextStyle(fontSize: 14, color: HudStyle.muted)));

/// A row of choices, one of them marked. With [onChanged] null the row only shows the value.
class OptionSeg<T> extends StatelessWidget {
  const OptionSeg({super.key, required this.keyPrefix, required this.values, required this.label, required this.value, required this.onChanged});

  final String keyPrefix;
  final List<T> values;
  final String Function(T) label;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onChanged == null ? .6 : 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HudStyle.radius),
          child: Container(
            decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(HudStyle.radius)),
            child: Row(children: [
              for (final v in values)
                Expanded(
                  child: InkWell(
                    key: ValueKey('$keyPrefix-${label(v)}'),
                    onTap: onChanged == null ? null : () => onChanged!(v),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      color: v == value ? const Color(0x33E3C27E) : const Color(0xFF1D2736),
                      child: Text(label(v), style: TextStyle(color: v == value ? HudStyle.gold : HudStyle.text)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}
