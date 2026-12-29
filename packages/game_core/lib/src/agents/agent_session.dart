/// The session of a turn lives in the engine (`ports/player_session.dart`). The computer players keep their old name for
/// it until they are a package of their own.
library;

import '../ports/player_session.dart';

export '../ports/player_session.dart' show PlayerSession;

typedef AgentSession = PlayerSession;
