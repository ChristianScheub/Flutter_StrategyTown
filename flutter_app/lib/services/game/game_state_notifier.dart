import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../widgets/map_controller.dart';

// Provider for the GameMapController
final gameMapControllerProvider = StateProvider<GameMapController?>((ref) {
  return null;
});

// No local GameStateNotifier, using the shared one from game_core
