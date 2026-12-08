import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// Asks how a new game should be: how many opponents (up to 8) and how
/// strong each one plays, how much of the map is shown at the start and how
/// far away the opponents start.
class NewGameDialog extends StatefulWidget {
  final GameSetup initial;
  final bool cancellable;

  const NewGameDialog({super.key, required this.initial, this.cancellable = true});

  /// Shows the dialog and returns the chosen setup (null if it was cancelled).
  static Future<GameSetup?> show(BuildContext context, GameSetup initial,
      {bool cancellable = true}) {
    return showDialog<GameSetup>(
      context: context,
      barrierDismissible: cancellable,
      builder: (_) => NewGameDialog(initial: initial, cancellable: cancellable),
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

  @override
  Widget build(BuildContext context) {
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
                    tooltip: 'Fewer opponents',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _setup.opponents > GameSetup.minOpponents
                        ? () => setState(() => _setup = _setup.withOpponents(_setup.opponents - 1))
                        : null,
                  ),
                  Text('${_setup.opponents}', style: const TextStyle(fontSize: 18)),
                  IconButton(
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
                  showSelectedIcon: false,
                  segments: [
                    for (final d in StartDistance.values) ButtonSegment(value: d, label: Text(d.label)),
                  ],
                  selected: {_setup.distance},
                  onSelectionChanged: (v) => setState(() => _setup = _setup.copyWith(distance: v.first)),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.cancellable)
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _setup), child: const Text('Start')),
      ],
    );
  }
}
