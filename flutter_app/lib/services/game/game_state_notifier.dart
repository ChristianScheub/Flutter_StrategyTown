import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart' show mapJumpTargetProvider;
import '../../widgets/map_controller.dart';

/// The map on the screen as the app knows it, to read it. It is held in game_core's [mapJumpTargetProvider] (set that
/// one), so that the camera jumps of the engine reach it. A selection and not a provider of its own: that one would ask
/// for a refresh on a timer when the screen that leaves takes its map out.
final ProviderListenable<GameMapController?> gameMapControllerProvider =
    mapJumpTargetProvider.select((map) => map is GameMapController ? map : null);
