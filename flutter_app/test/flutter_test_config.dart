import 'dart:async';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';

/// Run before the tests of every file: they have the texts of the app, as the app has them from its start, and keep
/// their saves in the (mock) preferences.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppTexts.use(File(AppTexts.asset).readAsStringSync());
  SaveStore.pinned = const PrefsSaveStore();
  await testMain();
}
