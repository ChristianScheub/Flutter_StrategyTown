/// What the computer players see of the engine: the game rules, their data and the port they fill. Not the services:
/// no controller, no notifier, no selection and no state management can be reached from here (concept of the central
/// AI, 11.3). Only for the computer players; the app and the tools use `game_core.dart`.
library;

export 'src/commands/commands.dart';
export 'src/models/models.dart';
export 'src/rules/rules.dart';

// The port of the computer players, the session of a turn and the round.
export 'src/ports/computer_players.dart';
export 'src/ports/computer_round.dart';
export 'src/ports/player_session.dart';
export 'src/ports/unit_lock.dart';

// What the three libraries above do not export.
export 'src/models/buildings/buildings_by_owner.dart';
export 'src/models/engine_log.dart';
export 'src/models/game/type_counts.dart';
export 'src/models/list_changes.dart';
export 'src/models/same_entry.dart';
export 'src/models/units/civilian/lumberjack.dart';
export 'src/models/units/civilian/miner.dart';
export 'src/rules/army_strengths.dart';
export 'src/rules/event_report.dart';
export 'src/rules/map_scan.dart';
export 'src/rules/rule_helpers.dart';
export 'src/rules/tile_area.dart';
export 'src/rules/unit_strength.dart';
