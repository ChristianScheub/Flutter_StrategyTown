import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/start/start_screen.dart';
import 'services/map_assets.dart';
import 'theme/app_theme.dart';
import 'ui_scene/realistic/scene_warm_up.dart';

void main() {
  // Trace every command and its consequences to the console ([EVENT] lines).
  GameEventLog.enabled = true;
  GameEventLog.printTogether = true;
  runApp(
    ProviderScope(
      overrides: appOverrides,
      child: const MyApp(),
    ),
  );
  // Loads the models of the realistic map in the background while the player is in the menus (only when that map style is chosen).
  SceneWarmUp.startIfRealistic();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Sim City',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const StartScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}