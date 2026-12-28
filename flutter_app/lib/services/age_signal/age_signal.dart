// The stores' apps ask the store for the player's age group when they start, as California's Digital Age Assurance Act
// (AB 1043, amended by AB 1856) asks of every app from 1.1.2027 and Texas' App Store Accountability Act (SB 2420) asks
// since 2026. Only the asking happens: the native side drops the
// answer where it arrives (AgeSignal.kt, AgeSignal.swift), so it never reaches Dart, and nothing is stored, logged or
// sent. The game neither waits for it nor changes with it. What the owner has to do: docs/store/altersabfrage.md.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../store/full_version.dart';

const _channel = MethodChannel('rivalburg/age');

/// Asks once. Only the builds for the stores do ([storeBuild]); the web version and the test APK do not ask, and the
/// privacy policy of the store builds is the one that says so (section "privacyStore" of the translations).
Future<void> askStoreForAgeGroup({bool storeBuild = sellsFullVersion}) async {
  final mobile = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  if (!storeBuild || kIsWeb || !mobile) return;
  try {
    await _channel.invokeMethod<void>('ask');
  } catch (_) {
    // No store, no plugin, no answer: the game goes on the same, and there is nothing to report.
  }
}
