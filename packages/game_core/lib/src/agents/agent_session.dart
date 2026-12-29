/// The session of a turn lives in the engine (`ports/player_session.dart`). The computer players keep their old name for
/// it until they are a package of their own.
library;

import 'package:game_core/ai_support.dart';

export 'package:game_core/ai_support.dart' show PlayerSession;

typedef AgentSession = PlayerSession;
