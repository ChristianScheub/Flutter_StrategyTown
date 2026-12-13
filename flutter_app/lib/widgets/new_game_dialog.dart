import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Asks how a new game should be: how many opponents (up to 8) and how
/// strong each one plays, how much of the map is shown at the start and how
/// far away the opponents start.
class NewGameDialog extends StatefulWidget {
  final GameSetup initial;
  final bool cancellable;

  /// The round of the game being played, which a new game ends; null when
  /// no game runs yet (the first start).
  final int? runningRound;

  const NewGameDialog({super.key, required this.initial, this.cancellable = true, this.runningRound});

  /// Shows the dialog and returns the chosen setup (null if it was cancelled).
  static Future<GameSetup?> show(BuildContext context, GameSetup initial,
      {bool cancellable = true, int? runningRound}) {
    return showDialog<GameSetup>(
      context: context,
      barrierDismissible: cancellable,
      builder: (_) => NewGameDialog(initial: initial, cancellable: cancellable, runningRound: runningRound),
    );
  }

  @override
  State<NewGameDialog> createState() => _NewGameDialogState();
}

class _NewGameDialogState extends State<NewGameDialog> {
  late GameSetup _setup = widget.initial;

  static final _levels = AiDifficulty.values.where((l) => l.available).toList();

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            child,
          ],
        ),
      );

  void _setLevel(int index, String level) {
    final next = [..._setup.levels]..[index] = level;
    setState(() => _setup = _setup.copyWith(levels: next));
  }

  /// Below this width (a phone) every control is a finger high.
  static const double _phoneWidth = 600;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < _phoneWidth;
    final target = phone ? const BoxConstraints(minWidth: 44, minHeight: 44) : null;
    final segments = phone
        ? const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, 44)),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;
    final running = widget.runningRound;
    return AlertDialog(
      title: const Text('New game'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('Opponents', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  IconButton(
                    key: const ValueKey('fewer-opponents'),
                    constraints: target,
                    tooltip: 'Fewer opponents',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _setup.opponents > GameSetup.minOpponents
                        ? () => setState(() => _setup = _setup.withOpponents(_setup.opponents - 1))
                        : null,
                  ),
                  SizedBox(
                    width: 24,
                    child: Text('${_setup.opponents}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                  ),
                  IconButton(
                    key: const ValueKey('more-opponents'),
                    constraints: target,
                    tooltip: 'More opponents',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _setup.opponents < GameSetup.maxOpponents
                        ? () => setState(() => _setup = _setup.withOpponents(_setup.opponents + 1))
                        : null,
                  ),
                ],
              ),
              for (var i = 0; i < _setup.opponents; i++)
                Row(
                  children: [
                    Text('Computer ${i + 1}'),
                    const Spacer(),
                    DropdownButton<String>(
                      value: _levels.any((l) => l.name == _setup.levels[i])
                          ? _setup.levels[i]
                          : _levels.first.name,
                      items: [
                        for (final l in _levels)
                          DropdownMenuItem(value: l.name, child: Text(l.label)),
                      ],
                      onChanged: (v) => v == null ? null : _setLevel(i, v),
                    ),
                  ],
                ),
              _section(
                'Map shown at the start',
                SegmentedButton<MapSize>(
                  key: const ValueKey('map-size'),
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final m in MapSize.values) ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {_setup.mapSize},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(mapSize: v.first)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_setup.mapSize.description,
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
              _section(
                'Distance between the start positions',
                SegmentedButton<StartDistance>(
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final d in StartDistance.values) ButtonSegment(value: d, label: Text(d.label)),
                  ],
                  selected: {_setup.distance},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(distance: v.first)),
                ),
              ),
              _section(
                'Distance between cities',
                SegmentedButton<CitySpacing>(
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final c in CitySpacing.values) ButtonSegment(value: c, label: Text(c.label)),
                  ],
                  selected: {_setup.citySpacing},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(citySpacing: v.first)),
                ),
              ),
              _section(
                'Diplomacy',
                SegmentedButton<DiplomacyMode>(
                  key: const ValueKey('diplomacy-mode'),
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final m in DiplomacyMode.values) ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {_setup.diplomacy},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(diplomacy: v.first)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    _setup.diplomacy == DiplomacyMode.deep
                        ? 'Deeds are remembered and fade; computer players hold opinions and a reputation counts.'
                        : 'Classic: answers by army strength; only a left alliance is remembered.',
                    key: const ValueKey('diplomacy-help'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
              _section(
                'World',
                SegmentedButton<WorldStyle>(
                  key: const ValueKey('world-style'),
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final m in WorldStyle.values) ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {_setup.worldStyle},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(worldStyle: v.first)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    _setup.worldStyle == WorldStyle.realistic
                        ? 'Seas with coasts, bays and islands, and long rivers with fords.'
                        : 'Classic: many small lakes, no seas, no rivers.',
                    key: const ValueKey('world-help'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
              _section(
                'Random events',
                SegmentedButton<EventFrequency>(
                  key: const ValueKey('events-mode'),
                  style: segments,
                  showSelectedIcon: false,
                  segments: [
                    for (final f in EventFrequency.values) ButtonSegment(value: f, label: Text(f.label)),
                  ],
                  selected: {_setup.events},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(events: v.first)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    _setup.events.isOn
                        ? '${_setup.events.description} Same lot for all, warned three rounds ahead.'
                        : 'Off: no random events.',
                    key: const ValueKey('events-help'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ),
              if (_setup.events.isOn) ...[
                _section(
                  'Sky events',
                  SegmentedButton<EventFrequency>(
                    key: const ValueKey('sky-mode'),
                    style: segments,
                    showSelectedIcon: false,
                    segments: [
                      for (final f in EventFrequency.values) ButtonSegment(value: f, label: Text(f.label)),
                    ],
                    selected: {_setup.sky},
                    onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(sky: v.first)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                      _setup.sky.isOn
                          ? 'Meteorites: rings on the map two rounds ahead, then craters with iron.'
                          : 'Off: nothing falls from the sky.',
                      key: const ValueKey('sky-help'),
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ),
              ],
              if (running != null)
                Padding(
                  key: const ValueKey('new-game-warning'),
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFFF8A7A)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Your current game (round $running) will end.',
                          style: const TextStyle(fontSize: 13, color: Color(0xFFFF8A7A))),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.cancellable)
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, _setup),
            child: Text(running != null ? 'Start new game' : 'Start')),
      ],
    );
  }
}
