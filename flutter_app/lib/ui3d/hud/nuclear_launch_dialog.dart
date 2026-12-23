import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';

class NuclearLaunchDialog extends StatelessWidget {
  const NuclearLaunchDialog({
    super.key,
    required this.target,
  });

  final Position target;

  static Future<bool> show(BuildContext context, Position target) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => NuclearLaunchDialog(target: target),
      ) ??
      false;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('nuclearLaunchDialog:title')),
        content: Text(
          context.t('nuclearLaunchDialog:body', args: {'x': target.x, 'y': target.y}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t('common:cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('nuclearLaunchDialog:launch')),
          ),
        ],
      );
}
