// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services/map_assets.dart';
import 'theme/app_theme.dart';
import 'ui3d/widgets/game_3d_screen.dart';

/// Starts the game with the 3D map: `flutter run -t lib/main_3d.dart`.
/// The normal entry point (`lib/main.dart`) is unchanged.
void main() {
  runApp(ProviderScope(overrides: appOverrides, child: const StrategyTown3DApp()));
}

class StrategyTown3DApp extends StatelessWidget {
  const StrategyTown3DApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strategy Town 3D',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const Game3DScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
