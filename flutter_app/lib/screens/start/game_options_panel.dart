// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';
import '../../ui3d/hud/hud_style.dart';

/// The options of a set-up that every kind of game has: a row for each [SetupOption] it shows, with a line of help under
/// it. Stateless: it shows [setup] and tells [onChanged] the set-up with the choice made, so the screen that holds the
/// draft decides what to do with it. The rows of the rivals and of the start distance belong to the free game and are
/// drawn by its screen.
///
/// An option in [hidden] has no row and keeps the value the set-up has (what a hidden option must be is the business of
/// the policy that hides it, `SetupPolicy` in PR 7); one in [fixed] has its row with the value, but cannot be changed (a
/// scenario sets it). [noun] names the other players in the help texts (a key of the "noun" texts: "country" in a game of
/// countries).
class GameOptionsPanel extends StatelessWidget {
  const GameOptionsPanel(
      {super.key,
      required this.setup,
      required this.onChanged,
      this.hidden = const {},
      this.fixed = const {},
      this.noun = 'rival',
      this.maxCityGap});

  final GameSetup setup;
  final ValueChanged<GameSetup> onChanged;
  final Set<SetupOption> hidden;
  final Set<SetupOption> fixed;
  final String noun;

  /// The widest city spacing offered (null: all of them): on a drawn map, what its start places allow.
  final int? maxCityGap;

  bool _shows(SetupOption o) => !hidden.contains(o);
  ValueChanged<T>? _guard<T>(SetupOption o, ValueChanged<T> change) => fixed.contains(o) ? null : change;

  @override
  Widget build(BuildContext context) {
    final rival = context.t('noun:$noun', count: 1, fallback: noun);
    final rivals = context.t('noun:$noun', count: 2, fallback: noun);
    String onOff(bool on) => context.t(on ? 'common:on' : 'common:off');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_shows(SetupOption.citySpacing)) ...[
        OptionLabel(context.t('gameOptions:citySpacing')),
        OptionSeg<CitySpacing>(
          keyPrefix: 'spacing',
          values: [for (final c in CitySpacing.values) if (maxCityGap == null || c.gap <= maxCityGap!) c],
          id: (c) => c.label,
          label: (c) => c.nameIn(context),
          value: setup.citySpacing,
          onChanged: _guard(SetupOption.citySpacing, (c) => onChanged(setup.copyWith(citySpacing: c))),
        ),
        optionHelp(
            setup.citySpacing == CitySpacing.close
                ? context.t('gameOptions:citySpacingClose')
                : context.t('gameOptions:citySpacingGap', context: noun, args: {'gap': setup.citySpacing.gap, 'rival': rival}),
            key: const ValueKey('spacing-help')),
        // On the player's map: say why the wider ones are not there.
        if (maxCityGap != null && CitySpacing.values.any((c) => c.gap > maxCityGap!))
          optionHelp(context.t('editor:spacingHidden'), key: const ValueKey('spacing-hidden')),
      ],
      if (_shows(SetupOption.researchVictory)) ...[
        OptionLabel(context.t('gameOptions:researchVictory')),
        OptionSeg<bool>(
          keyPrefix: 'researchVictory',
          values: const [false, true],
          id: (on) => on ? 'On' : 'Off',
          label: onOff,
          value: setup.researchVictory,
          onChanged: _guard(SetupOption.researchVictory, (on) => onChanged(setup.copyWith(researchVictory: on))),
        ),
      ],
      if (_shows(SetupOption.fogOfWar)) ...[
        OptionLabel(context.t('gameOptions:fogOfWar')),
        OptionSeg<bool>(
          keyPrefix: 'fog',
          values: const [false, true],
          id: (on) => on ? 'On' : 'Off',
          label: onOff,
          value: setup.fogOfWar,
          onChanged: _guard(SetupOption.fogOfWar, (on) => onChanged(setup.copyWith(fogOfWar: on))),
        ),
        optionHelp(
            setup.fogOfWar
                ? context.t('gameOptions:fogOn', context: noun, args: {'rivals': rivals})
                : context.t('gameOptions:fogOff', context: noun, args: {'rival': rival}),
            key: const ValueKey('fog-help')),
      ],
      if (_shows(SetupOption.events)) ...[
        OptionLabel(context.t('gameOptions:randomEvents')),
        OptionSeg<EventFrequency>(
          keyPrefix: 'events',
          values: EventFrequency.values,
          id: (f) => f.label,
          label: (f) => f.nameIn(context),
          value: setup.events,
          onChanged: _guard(SetupOption.events, (f) => onChanged(setup.copyWith(events: f))),
        ),
        optionHelp(
            setup.events.isOn
                ? context.t('gameOptions:eventsOn', args: {'frequency': setup.events.descriptionIn(context)})
                : context.t('gameOptions:eventsOff'),
            key: const ValueKey('events-help')),
      ],
      if (_shows(SetupOption.sky) && _shows(SetupOption.events) && setup.events.isOn) ...[
        OptionLabel(context.t('gameOptions:skyEvents')),
        OptionSeg<EventFrequency>(
          keyPrefix: 'sky',
          values: EventFrequency.values,
          id: (f) => f.label,
          label: (f) => f.nameIn(context),
          value: setup.sky,
          onChanged: _guard(SetupOption.sky, (f) => onChanged(setup.copyWith(sky: f))),
        ),
        optionHelp(
            context.t(setup.sky.isOn ? 'gameOptions:skyOn' : 'gameOptions:skyOff'),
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
  const OptionSeg(
      {super.key,
      required this.keyPrefix,
      required this.values,
      required this.id,
      required this.label,
      required this.value,
      required this.onChanged,
      this.muted = false});

  final String keyPrefix;
  final List<T> values;

  /// The name of a choice in its widget key: the same in every language.
  final String Function(T) id;
  final String Function(T) label;
  /// The marked choice (null: none).
  final T? value;
  final ValueChanged<T>? onChanged;

  /// A row that only the full version has: greyed in its colours, so that the names stay readable.
  final bool muted;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onChanged == null && !muted ? .6 : 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(HudStyle.radius),
          child: Container(
            decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(HudStyle.radius)),
            child: Row(children: [
              for (final v in values)
                Expanded(
                  child: InkWell(
                    key: ValueKey('$keyPrefix-${id(v)}'),
                    onTap: onChanged == null ? null : () => onChanged!(v),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      color: v == value
                          ? const Color(0x33E3C27E)
                          : Color(muted ? 0xFF18212F : 0xFF1D2736),
                      // With large text a long name gets a little smaller, not cut.
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label(v),
                              style: TextStyle(color: v == value ? HudStyle.gold : (muted ? HudStyle.muted : HudStyle.text)))),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}
