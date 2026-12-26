/// The world of the game, below the engine: where the land and the water of a map come from.
///
/// Imports nothing of the engine (no `Tile`, no `Position`, no rules): the engine's `TileMap` asks a
/// [WorldSource] for the kind of a tile. See `docs/concept/scenario_engine/ConceptScenarioEngine.md`.
library;

export 'src/maps/europe/europe_data.dart';
export 'src/maps/europe/europe_nation.dart';
export 'src/maps/europe/europe_raster.dart';
export 'src/maps/europe/europe_world.dart';
export 'src/maps/maps.dart';
export 'src/world/drawn_map.dart';
export 'src/world/drawn_world.dart';
export 'src/world/map_bytes_loader.dart';
export 'src/world/map_codec.dart';
export 'src/world/map_not_loaded_error.dart';
export 'src/world/map_shapes.dart';
export 'src/world/map_text.dart';
export 'src/world/map_packer.dart';
export 'src/world/raster_world.dart';
export 'src/world/region.dart';
export 'src/world/region_layer.dart';
export 'src/world/sketch_world.dart';
export 'src/world/relief_layer.dart';
export 'src/world/world_catalog.dart';
export 'src/world/world_frame.dart';
export 'src/world/world_gen.dart';
export 'src/world/world_source.dart';
