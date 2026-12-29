/// The one door from the screens to the computer players. It only answers; it never moves anything.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'package:game_ai/game_ai.dart';

export 'package:game_ai/game_ai.dart' show AiForecast, AiInsight, DealWeights, SayOccasion;

/// What a screen may ask about the computer players of the running game.
final computerPlayersProvider =
    Provider<AiInsight>((ref) => AiInsight.of(ref.read(gameStateProvider.notifier).computerPlayers));
