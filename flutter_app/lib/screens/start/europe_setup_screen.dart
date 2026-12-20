// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import '../../ui3d/hud/hud_style.dart';
import 'playstyles.dart';
import 'start_backdrop.dart';

/// The set-up of the Europe scenario: the country you play (the list is sorted by name; the
/// others are computer players), one difficulty for all of them, and the options a free game has
/// too. Pops with the chosen [GameSetup] when the player presses Start.
class EuropeSetupScreen extends StatefulWidget {
  final GameSetup initial;
  const EuropeSetupScreen({super.key, required this.initial});

  /// The set-up of the last visit made fit for this screen: the scenario, a country of the list
  /// (Germany when there is none or it is unknown) and one level that can be played.
  static GameSetup normalize(GameSetup s) {
    final known = europeNations.any((n) => n.id == s.nation);
    // A level that was chosen earlier and cannot be played now falls back to Easy (the chips show it).
    final level = s.levels.firstOrNull;
    final playable = LevelInfo.available.any((l) => l.level.name == level);
    return s.copyWith(
      scenario: TileMap.europeScenario,
      nation: known ? s.nation : europe2020.defaultFaction,
      levels: [playable ? level! : 'easy'],
    );
  }

  @override
  State<EuropeSetupScreen> createState() => _EuropeSetupScreenState();
}

class _EuropeSetupScreenState extends State<EuropeSetupScreen> {
  late GameSetup _setup = EuropeSetupScreen.normalize(widget.initial);

  EuropeNation get _nation => europeNations.firstWhere((n) => n.id == _setup.nation, orElse: () => europeNations.firstWhere((n) => n.id == europe2020.defaultFaction));
  String get _level => _setup.levels.first;

  Widget _panel(Widget child) => Container(
      decoration: HudStyle.box(),
      padding: EdgeInsets.all(MediaQuery.of(context).size.width < 520 ? 12 : 20),
      child: child);

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 13, color: HudStyle.muted, letterSpacing: .8)),
      );

  Widget _help(String t, {Key? key}) =>
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(t, key: key, style: const TextStyle(fontSize: 14, color: HudStyle.muted)));

  void _set(GameSetup next) => setState(() => _setup = next);

  Widget _countries({required bool scroll}) {
    final rows = [
      for (final n in europeNations)
        InkWell(
          key: ValueKey('nation-${n.id}'),
          onTap: () => _set(_setup.copyWith(nation: n.id)),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: n.id == _nation.id ? const Color(0x33E3C27E) : Colors.transparent,
            child: Row(children: [
              Icon(n.id == _nation.id ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  size: 18, color: n.id == _nation.id ? HudStyle.gold : HudStyle.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(n.name, overflow: TextOverflow.ellipsis, style: TextStyle(color: n.id == _nation.id ? HudStyle.gold : HudStyle.text, fontSize: 16))),
              Text('${1 + n.cities} cities', style: const TextStyle(color: HudStyle.muted, fontSize: 13)),
            ]),
          ),
        ),
    ];
    final list = scroll
        ? ListView(key: const ValueKey('nation-list'), children: rows)
        : SizedBox(height: 300, child: ListView(key: const ValueKey('nation-list'), children: rows));
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Your country', style: TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w600)),
      _help('The other ${europeNations.length - 1} countries are computer players. Cities by the size of the economy.'),
      const SizedBox(height: 8),
      if (scroll) Expanded(child: list) else list,
    ]));
  }

  Widget _options() {
    final info = LevelInfo.of(_level);
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      const Text('Computer players', style: TextStyle(color: HudStyle.gold, fontSize: 17, fontWeight: FontWeight.w600)),
      _label('Difficulty'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final l in LevelInfo.available)
          ChoiceChip(
            key: ValueKey('level-${l.level.name}'),
            label: Text(l.level.label),
            selected: l.level.name == _level,
            onSelected: (_) => _set(_setup.copyWith(levels: [l.level.name])),
          ),
      ]),
      _help('All computer players play on this level. ${info.blurb}', key: const ValueKey('level-help')),
      _label('City spacing'),
      _Seg<CitySpacing>(
        keyPrefix: 'spacing',
        values: CitySpacing.values,
        label: (c) => c.label,
        value: _setup.citySpacing,
        onChanged: (c) => _set(_setup.copyWith(citySpacing: c)),
      ),
      _help(
          _setup.citySpacing == CitySpacing.close
              ? 'New cities may stand close together, as long as they do not share land.'
              : 'A new city needs at least ${_setup.citySpacing.gap} tiles between it and any other city.',
          key: const ValueKey('spacing-help')),
      _label('Starting zoom'),
      _Seg<MapSize>(
        keyPrefix: 'zoom',
        values: MapSize.values,
        label: (m) => const {MapSize.small: 'Close', MapSize.medium: 'Medium', MapSize.large: 'Wide'}[m]!,
        value: _setup.mapSize,
        onChanged: (m) => _set(_setup.copyWith(mapSize: m)),
      ),
      _label('Fog of war'),
      _Seg<bool>(
        keyPrefix: 'fog',
        values: const [false, true],
        label: (on) => on ? 'On' : 'Off',
        value: _setup.fogOfWar,
        onChanged: (on) => _set(_setup.copyWith(fogOfWar: on)),
      ),
      _help(
          _setup.fogOfWar
              ? 'You see other countries only where your units and buildings see.'
              : 'Off: you see every country, and the computer players know where your cities are.',
          key: const ValueKey('fog-help')),
      _label('Diplomacy'),
      _Seg<DiplomacyMode>(
        keyPrefix: 'diplomacy',
        values: DiplomacyMode.values,
        label: (m) => m.label,
        value: _setup.diplomacy,
        onChanged: (m) => _set(_setup.copyWith(diplomacy: m)),
      ),
      _label('Random events'),
      _Seg<EventFrequency>(
        keyPrefix: 'events',
        values: EventFrequency.values,
        label: (f) => f.label,
        value: _setup.events,
        onChanged: (f) => _set(_setup.copyWith(events: f)),
      ),
      if (_setup.events.isOn) ...[
        _label('Sky events'),
        _Seg<EventFrequency>(
          keyPrefix: 'sky',
          values: EventFrequency.values,
          label: (f) => f.label,
          value: _setup.sky,
          onChanged: (f) => _set(_setup.copyWith(sky: f)),
        ),
      ],
    ]));
  }

  Widget _startButton() => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('You play ${_nation.name}: the capital and ${_nation.cities} more cities',
              key: const ValueKey('you-play'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: HudStyle.muted)),
        ),
        SizedBox(
          height: 56,
          child: FilledButton(
            key: const ValueKey('start-game'),
            onPressed: () => Navigator.pop(context, _setup),
            child: const Text('Start game', style: TextStyle(fontSize: 18)),
          ),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: HudStyle.theme(Theme.of(context)),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 900 && c.maxHeight >= 560;
        final header = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(children: [
            OutlinedButton(key: const ValueKey('back'), onPressed: () => Navigator.pop(context), child: const Text('‹ Back')),
            const SizedBox(width: 12),
            const Expanded(child: Text('Europe', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500))),
          ]),
        );
        final body = wide
            ? Padding(
                padding: const EdgeInsets.fromLTRB(36, 8, 36, 36),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _countries(scroll: true)),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 380,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: SingleChildScrollView(child: _options())),
                      const SizedBox(height: 12),
                      _startButton(),
                    ]),
                  ),
                ]),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(children: [_countries(scroll: false), const SizedBox(height: 10), _options()]),
                  ),
                ),
              );
        return Scaffold(
          backgroundColor: const Color(0xFF101826),
          bottomNavigationBar: wide ? null : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 10), child: _startButton())),
          body: Stack(children: [
            const Positioned.fill(child: StartBackdrop()),
            Positioned.fill(child: Container(color: const Color(0x80080C13))),
            SafeArea(child: Column(children: [header, Expanded(child: body)])),
          ]),
        );
      }),
    );
  }
}

class _Seg<T> extends StatelessWidget {
  final String keyPrefix;
  final List<T> values;
  final String Function(T) label;
  final T value;
  final ValueChanged<T> onChanged;
  const _Seg({required this.keyPrefix, required this.values, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(HudStyle.radius),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: HudStyle.rim), borderRadius: BorderRadius.circular(HudStyle.radius)),
          child: Row(children: [
            for (final v in values)
              Expanded(
                child: InkWell(
                  key: ValueKey('$keyPrefix-${label(v)}'),
                  onTap: () => onChanged(v),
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
      );
}
