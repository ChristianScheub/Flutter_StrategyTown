import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

class NuclearLaunchDialog extends StatelessWidget {
  const NuclearLaunchDialog({
    super.key,
    required this.target,
    required this.deepDiplomacy,
  });

  final Position target;
  final bool deepDiplomacy;

  static Future<bool> show(
    BuildContext context,
    Position target, {
    required bool deepDiplomacy,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => NuclearLaunchDialog(
          target: target,
          deepDiplomacy: deepDiplomacy,
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Launch nuclear warhead?'),
        content: Text(
          'Target (${target.x}, ${target.y}). The blast hits every side within '
          'two tiles, including your own. Units keep 10% of their health and '
          'buildings keep 20%.'
          '${deepDiplomacy ? '\n\nEvery rival will condemn the launch. Players caught in the blast will hold an additional grievance.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Launch warhead'),
          ),
        ],
      );
}
