"""Icon draft A: one map tile with a keep, two houses and the player's pennant, built from the parts of the game's
model kit (tools/models/modelkit.py) and rendered with Cycles.

Run from anywhere with Blender's Python module (pip install bpy numpy pillow):
    python3 docs/store/icons/src/render_tile.py -- <work dir> <out.png> [size] [samples]
The work dir takes the kit's textures. The output is the motif alone on transparency, cropped to a square; icons.mjs puts it on the
background.
"""
import math, sys
from pathlib import Path

sys.dont_write_bytecode = True
a = sys.argv[sys.argv.index('--') + 1:]
work, out = a[0], str(Path(a[1]).resolve())
size = int(a[2]) if len(a) > 2 else 1024
samples = int(a[3]) if len(a) > 3 else 96
sys.argv = [sys.argv[0], '--', work]  # the kit takes its output folder from here
sys.path.insert(0, str(Path(__file__).resolve().parents[4] / 'tools' / 'models'))

import bpy
from mathutils import Vector
from modelkit import *  # noqa: E402,F403

make_textures()
reset(); MATS.clear(); m = base_mats()

def lin(h):
    def f(c):
        c /= 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16)) for i in (0, 2, 4))

def flat(name, colour, rough=.9):
    return mat(name, None, lin(colour), rough)

# Warm, light stone: the kit's grey would sink into a blue background.
def tint(material, colour, amount):
    nt = material.node_tree
    bsdf = nt.nodes['Principled BSDF']
    link = bsdf.inputs['Base Color'].links[0]
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MIX'
    mix.inputs['Factor'].default_value = amount
    mix.inputs['B'].default_value = lin(colour) + (1,)
    nt.links.new(link.from_socket, mix.inputs['A'])
    nt.links.new(mix.outputs['Result'], bsdf.inputs['Base Color'])

# The kit's normal maps are baked for the small in-game view: calm them for the large picture.
for material in m.values():
    for node in material.node_tree.nodes:
        if node.type == 'NORMAL_MAP':
            node.inputs['Strength'].default_value = .2
    material.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .92

tint(m['cobble'], 'cdbb98', .6)
tint(m['timber'], 'f4e6c4', .25)
tint(m['stone'], 'f2dfb6', .6)
tint(m['stone_d'], 'c4a67c', .55)
tint(m['roof_red'], 'd8573a', .45)

M = Mesh('icon')
# The tile: grass over two thin layers of earth.
T = 1.3
box(M, (0, 0, -.035), (T, T, .07), flat('grass', '7fae4c'), bevel=.018)
box(M, (0, 0, -.098), (T - .015, T - .015, .06), flat('earth', 'a87248'), bevel=.01)
box(M, (0, 0, -.152), (T - .03, T - .03, .05), flat('rock', '6d4c39'), bevel=.01)
box(M, (0, 0, .008), (1.12, 1.12, .016), m['cobble'], bevel=.004, uvscale=2.0)

# The keep, set back so both houses stand in front of it.
kx, ky, w = -.1, .1, .56
box(M, (kx, ky, .04), (w + .1, w + .1, .06), m['stone_d'], bevel=.01)
box(M, (kx, ky, .50), (w, w, .9), m['stone'], bevel=.014)
box(M, (kx, ky, .66), (w + .035, w + .035, .04), m['stone_d'], bevel=.006)
box(M, (kx, ky, .985), (w + .11, w + .11, .09), m['stone_d'], bevel=.012)
h = (w + .09) / 2
box(M, (kx, ky, 1.055), (2 * h, 2 * h, .06), m['stone'], bevel=.006)
# Three merlons a side, the corners shared: none overlaps another.
mw = .14
for ix in (-1, 0, 1):
    for iy in (-1, 0, 1):
        if ix or iy:
            box(M, (kx + ix * (h - mw / 2), ky + iy * (h - mw / 2), 1.085 + .065), (mw, mw, .13), m['stone'], bevel=.008)
door(M, kx, ky - w / 2, .07, '-y', .16, .27, m['wood'], m['stone_d'])
for face, fx, fy in (('-y', 0, -w / 2), ('+x', w / 2, 0)):
    window(M, kx + fx, ky + fy, .73, face, .1, .16, m['stone_d'], m['glass'], m['wood'])

# Two large houses.
house(M, .34, -.14, .34, .27, .016, m, False, s=1.55)
house(M, -.27, -.38, .34, .27, .016, m, True, s=1.55)

# The pennant in the player's gold, along the screen's horizontal.
gold = flat('gold', 'f2b53a', .7)
pole = flat('pole', '4a3426')
box(M, (kx, ky, 1.45), (.035, .035, .72), pole, bevel=.004)
ux = uy = .7071
def pennant(pts):
    v = [(kx + ux * d, ky + uy * d, z) for d, z in pts]
    n = len(v)
    back = [(x + uy * .02, y - ux * .02, z) for x, y, z in v]
    front = [M.bm.verts.new(p) for p in v]
    rear = [M.bm.verts.new(p) for p in back]
    faces = [front, rear[::-1]] + [[front[i], rear[i], rear[(i + 1) % n], front[(i + 1) % n]] for i in range(n)]
    for f in faces:
        M.bm.faces.new(f).material_index = M.mi(gold)
pennant([(.0, 1.81), (.0, 1.42), (.3, 1.47), (.66, 1.62), (.3, 1.76)])

ob = M.finish()
sc = bpy.context.scene

cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2.42
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
el, yaw = math.radians(32), math.radians(45)
target = Vector((0, 0, .66))
co.location = target + Vector((math.sin(yaw) * math.cos(el), -math.cos(yaw) * math.cos(el), math.sin(el))) * 8
co.rotation_euler = (target - co.location).to_track_quat('-Z', 'Y').to_euler()

wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True
bg = wd.node_tree.nodes['Background']
bg.inputs['Color'].default_value = (.5, .62, .9, 1); bg.inputs['Strength'].default_value = .8
# A low warm sun from the left front: one lit and one shaded side on every block.
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 5.0; sun.angle = math.radians(8); sun.color = (1.0, .85, .62)
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
so.rotation_euler = (math.radians(52), 0, math.radians(-4))

sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x = sc.render.resolution_y = size
sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = out
bpy.ops.render.render(write_still=True)

# Crop to the motif in a square, so that icons.mjs centres and sizes it exactly.
from PIL import Image
img = Image.open(out).convert('RGBA')
img = img.crop(img.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox())
side = max(img.size)
square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
square.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
square.resize((1024, 1024), Image.LANCZOS).save(out)
