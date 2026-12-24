import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_test/flutter_test.dart';

/// The texts of the app and real fonts. Every font family the app names has to be here: the test engine's own font
/// draws squares, which are wider than letters and invent layout overflows.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppTexts.use(File(AppTexts.asset).readAsStringSync());
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('$dir/$f').readAsBytesSync())));
    }
    await loader.load();
  }

  await family('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Light.ttf', 'Roboto-Italic.ttf', 'Roboto-Black.ttf']);
  await family('Georgia', ['Roboto-Bold.ttf']); // the start title asks for it; Android and web fall back to Roboto
  // A style that names no family falls back to the test engine's square font: give that name real letters too.
  await family('FlutterTest', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await family('MaterialIcons', ['MaterialIcons-Regular.otf']);
  await testMain();
}
