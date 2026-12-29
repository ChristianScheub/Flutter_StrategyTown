import 'dart:async';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'l10n/app_texts.dart';
import 'screens/start/start_screen.dart';
import 'services/age_signal/age_signal.dart';
import 'services/developer_mode.dart';
import 'services/map_assets.dart';
import 'services/store/full_version.dart';
import 'services/music/audio_music_device.dart';
import 'services/music/music_director.dart';
import 'services/music/music_host.dart';
import 'theme/app_theme.dart';
import 'ui_scene/realistic/scene_warm_up.dart';
import 'package:game_ai/game_ai.dart';

Future<void> main() async {
  // `--dart-define=EVENT_LOG=true` traces every command and its consequences ([EVENT] lines) and every computer turn
  // ([AI] lines) to the console. Off by default: the lines cost time in every round and nothing in the app reads them.
  // The game is the same with or without them.
  const eventLog = bool.fromEnvironment('EVENT_LOG');
  GameEventLog.enabled = eventLog;
  GameEventLog.printTogether = true;
  CentralPlayers.verbose = eventLog;
  // The texts of the app (every language is in one file); the menus draw with them from their first frame.
  WidgetsFlutterBinding.ensureInitialized();
  await AppTexts.load();
  Campaign.install();
  CentralAi.install();
  await DeveloperMode.load();
  await FullVersion.startStore();
  runApp(
    ProviderScope(
      overrides: [...appOverrides, musicDeviceProvider.overrideWithValue(AudioMusicDevice())],
      child: const MyApp(),
    ),
  );
  // Once the first screen is there, so that a window of the system lies over the game and nothing waits for it.
  unawaited(WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) => askStoreForAgeGroup()));
  // Loads the models of the realistic map in the background while the player is in the menus (only when that map style is chosen).
  SceneWarmUp.startIfRealistic();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rivalburg',
      localizationsDelegates: AppTexts.delegates,
      supportedLocales: AppTexts.locales,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      builder: (context, child) => MusicHost(child: child!),
      home: const StartScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}