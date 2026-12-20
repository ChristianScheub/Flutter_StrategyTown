#!/usr/bin/env python3
"""Numbers behind the scale discussion in ConceptScenarioEngine.md (section 6.3 and Appendix).

Run: python3 docs/concept/scenario_engine/analysis/scale_numbers.py
Pure arithmetic, no inputs.
"""
EARTH_EQUATOR_KM = 40_075.0   # circumference at the equator
EARTH_HEIGHT_KM = 20_004.0    # pole to pole along a meridian (half of ~40,008 km)

# The AI packs a tile position into one int: (x + 16384) * 32768 + (y + 16384).
KEY_OFFSET = 16_384
KEY_RANGE = 32_768            # one axis holds 0 .. 32,767 after the offset
max_coord = KEY_OFFSET - 1    # |x| < 16384  -> [-16383, 16383]
axis_tiles = 2 * max_coord + 1

print("Engine ceiling (AI key packing, TileMap._inKeyRange abs() < 16384)")
print(f"  coordinates per axis : [{-max_coord:,}, {max_coord:,}]  = {axis_tiles:,} tiles")
print(f"  equator at that width: {EARTH_EQUATOR_KM / axis_tiles:.2f} km per tile")
print(f"  whole-Earth raster   : {axis_tiles:,} x {axis_tiles // 2:,} = {axis_tiles * (axis_tiles // 2):,} tiles")

print()
print("Dense raster memory (two Uint8List of width*height: kind + region byte)")
for name, w, h in [("Europe today (592 x 517)", 592, 517),
                   ("Earth at 8 km/tile", int(EARTH_EQUATOR_KM / 8), int(EARTH_HEIGHT_KM / 8)),
                   ("Earth at ceiling", axis_tiles, axis_tiles)]:
    cells = w * h
    print(f"  {name:28s} {w:>6,} x {h:>6,} = {cells:>15,} cells -> {2 * cells / 2**20:>10,.1f} MiB dense")

print()
print("Chunked storage: 256 x 256 chunks, RLE-compressed, bounded decoded cache")
chunk = 256 * 256
for name, w, h in [("Earth at 8 km/tile", int(EARTH_EQUATOR_KM / 8), int(EARTH_HEIGHT_KM / 8)),
                   ("Earth at ceiling", axis_tiles, axis_tiles // 2)]:
    chunks = -(-w // 256) * -(-h // 256)
    print(f"  {name:28s} {chunks:>9,} chunks; 64 decoded chunks cached = {64 * chunk * 2 / 2**20:.1f} MiB")

print()
print("Bundle budget (proposal): about 5 MB per map; 20 maps = 100 MB on mobile (every asset is bundled)")
print(f"  decision point (proposal): total assets above 50 MB -> download on first use or coarser maps")
