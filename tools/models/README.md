# Draft models: source and build

The draft models in `flutter_app/assets/models/` (`tower.glb`, `library.glb`,
`city_center.glb`) are made by `build_core.py` (using `modelkit.py`), a Blender script (run with the
Python package `bpy`). The script builds the geometry and procedural textures and
exports one glb per building. One unit is one map tile; the owner colour lives in
the material named `owner_cloth`.

## Build

```sh
pip install bpy numpy pillow
python3 build_core.py -- <out dir>
```

The output directory receives the glb files and a `tex/` folder with the textures
the glb files use. Copy the glb files you want into `flutter_app/assets/models/`
and keep `manifest.json` there in step with them (see `docs/realistic-map/MODELS.md`).

The script is deterministic (fixed random seeds), so a rebuild with the same
version of `bpy` gives the same files.

## Files

- `build_land.py` (kit `landkit.py`): the 24 land units in the realistic look (see `docs/realistic-map/MODELS.md`). `python3 build_land.py -- <out dir> [model id ...]`.
- `modelkit.py`: the shared kit (procedural textures with normal maps, material helper, mesh helpers for boxes, roofs, columns, doors, windows, flags, towers' battlements, glb export). Import it with `from modelkit import *`.
- `build_core.py`: the first draft buildings (tower, library, city centre). A new family is a new `build_<family>.py` next to it that imports the kit, calls `make_textures()` once, builds its models and exports them.
- `preview.py`: renders a contact sheet of a glb for a quick look: `python3 preview.py -- model.glb sheet.png` (four views, CPU, a few seconds).
- `build_vegetation.py`: the vegetation (spruces, pine, oaks, birches, bushes, grass, reed, ferns, flowers, rocks, snow versions) with generated alpha-masked leaf and needle cards, bark and rock textures with normal maps. `python3 build_vegetation.py -- <out dir> [name prefix ...]`. The glb files go to `flutter_app/assets/models/vegetation/` (loaded by path from `vegetation_table.dart`, not through the manifest).
- `build_navy.py` with `navykit.py`: aircraft carrier, destroyer, galley, the three submarines, the unmanned submarine and the sea drone (`manifest_navy.json`), one shared atlas; `preview_navy.py` renders them on water.
