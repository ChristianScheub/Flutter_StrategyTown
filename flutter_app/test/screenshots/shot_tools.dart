import 'dart:io';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the pictures go (`--dart-define=SCREENSHOT_DIR=...`).
const outDir = String.fromEnvironment('SCREENSHOT_DIR', defaultValue: '../docs/pr-screenshots');

const desktop = Size(1280, 720);
const phone = Size(390, 800);

/// A tall desktop window for the diplomacy lists (several players one below the other).
const tall = Size(1280, 1000);

final _fontDir = '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/fl/flutter'}/bin/cache/artifacts/material_fonts';

/// The test engine draws every text with the Ahem font (squares). Load the
/// real Roboto and the icon font, so that the pictures look like the app.
Future<void> loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File(f.startsWith('/') ? f : '$_fontDir/$f').readAsBytesSync())));
    }
    await loader.load();
  }

  await family('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Light.ttf',
    'Roboto-Italic.ttf',
    'Roboto-Black.ttf',
  ]);
  await family('MaterialIcons', ['MaterialIcons-Regular.otf']);
  final emoji = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
  if (emoji.existsSync()) {
    await family('NotoColorEmoji', [emoji.path]);
  }
  // Arrows and a few symbols that Roboto does not have (the system font on a device).
  final symbols = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  if (symbols.existsSync()) {
    await family('DejaVuSans', [symbols.path]);
  }
  // The title of the start screen asks for a serif face.
  final serif = File('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf');
  if (serif.existsSync()) {
    final loader = FontLoader('Georgia')..addFont(Future.value(ByteData.sublistView(serif.readAsBytesSync())));
    await loader.load();
  }
}

final shotKey = GlobalKey();

/// Sets the window to [size] (logical pixels, device ratio 1).
void useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Wraps [app] so that [shoot] can take a picture of it.
Widget shootable(Widget app) => RepaintBoundary(key: shotKey, child: app);

/// Lets the app run for [seconds] of animation time (the map's clock never
/// stops, so pumpAndSettle cannot be used) and gives the renderer's
/// asynchronous work real time between the frames.
Future<void> settle(WidgetTester tester, {int frames = 20, int realMs = 60}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: realMs)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Writes the picture of the current screen to `$outDir/[name].png`.
Future<void> shoot(WidgetTester tester, String name, {double ratio = 1}) async {
  final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final file = File('$outDir/$name.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!);
}
