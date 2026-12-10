// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'auto_harvest_service.dart';

/// Shows what happened to the auto-harvest orders as one short snack bar
/// (the game screen's usual way to tell the player something).
void showAutoHarvestNotices(BuildContext context, List<AutoNotice> notices) {
  if (notices.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  const shown = 4;
  final lines = [
    for (final n in notices.take(shown)) n.text,
    if (notices.length > shown) '… and ${notices.length - shown} more',
  ];
  messenger.showSnackBar(SnackBar(
    duration: const Duration(seconds: 3),
    content: Text(lines.join('\n')),
  ));
}
