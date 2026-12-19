# Draft models: source and build

The draft models in `flutter_app/assets/models/` (`tower.glb`, `library.glb`,
`city_center.glb`) are made by `build_models.py`, a Blender script (run with the
Python package `bpy`). The script builds the geometry and procedural textures and
exports one glb per building. One unit is one map tile; the owner colour lives in
the material named `owner_cloth`.

## Build

```sh
pip install bpy numpy pillow
python3 build_models.py -- <out dir>
```

The output directory receives the glb files and a `tex/` folder with the textures
the glb files use. Copy the glb files you want into `flutter_app/assets/models/`
and keep `manifest.json` there in step with them (see `docs/realistic-map/MODELS.md`).

The script is deterministic (fixed random seeds), so a rebuild with the same
version of `bpy` gives the same files.
