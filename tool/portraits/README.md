# Chapter portraits

The figure in the middle of each campaign chapter card. Own work: every solid
is built by these scripts, there are no foreign models or textures.

Render again (Python 3.13 and `pip install bpy`, no Blender window, no GPU):

    python tool/portraits/render.py flutter_app/assets/chapters          # all chapters
    python tool/portraits/render.py flutter_app/assets/chapters caesar   # one of them

- `kit.py` — solids and paint, muted as the figures on the map.
- `figure.py` — the shared body: head, torso, arms, cloak.
- `chapters.py` — one function per chapter id.
- `render.py` — the one camera and light for all of them.

No political or war propaganda signs, and no likeness traced from photos.
