/// The parts of the world package that need `dart:io` (tools, tests, a backend): not for the app, which would break the web
/// build. See `docs/concept/scenario_engine/ConceptScenarioEngine.md`.
library;

export 'src/world/file_map_loader.dart';
