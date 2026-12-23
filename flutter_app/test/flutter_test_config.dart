import 'dart:async';
import 'dart:io';

import 'package:flutter_city_frontend/l10n/app_texts.dart';

/// Run before the tests of every file: they have the texts of the app, as the app has them from its start.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppTexts.use(File(AppTexts.asset).readAsStringSync());
  await testMain();
}
