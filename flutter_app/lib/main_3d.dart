// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart' show CentralAi;
import 'package:game_scenarios/game_scenarios.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'l10n/app_texts.dart';
import 'services/map_assets.dart';
import 'services/store/full_version.dart';
import 'theme/app_theme.dart';
import 'ui3d/widgets/game_3d_screen.dart';

/// Starts the game with the 3D map: `flutter run -t lib/main_3d.dart`.
/// The normal entry point (`lib/main.dart`) is unchanged.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTexts.load();
  Campaign.install();
  CentralAi.install();
  await FullVersion.startStore();
  runApp(ProviderScope(overrides: appOverrides, child: const StrategyTown3DApp()));
}

class StrategyTown3DApp extends StatelessWidget {
  const StrategyTown3DApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rivalburg 3D',
      localizationsDelegates: AppTexts.delegates,
      supportedLocales: AppTexts.locales,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const Game3DScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
