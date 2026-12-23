"""Preview of a navy model on dark water from the game's camera angle: python3 preview_navy.py -- <model.glb> <out.png>
Writes <out.png> (three views) and <out>_100.png (the game view about 100 px wide)."""
import math, os, sys
import bpy
from mathutils import Vector
from PIL import Image

args = sys.argv[sys.argv.index('--') + 1:]
glb, out = args[0], args[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 32
sc.cycles.use_denoising = False
world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.55, 0.65, 0.80, 1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.6; sun.angle = .05
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(48), 0, math.radians(40))
objs = [o for o in sc.objects if o.type == 'MESH']
mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
for o in objs:
    for v in o.bound_box:
        w = o.matrix_world @ Vector(v)
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
gm = bpy.data.materials.new('sea'); gm.use_nodes = True
b = gm.node_tree.nodes['Principled BSDF']
b.inputs['Base Color'].default_value = (0.012, 0.07, 0.17, 1); b.inputs['Roughness'].default_value = .45
bpy.context.active_object.data.materials.append(gm)
c = (mn + mx) / 2; r = max(mx.x - mn.x, mx.y - mn.y, .3)
cam = bpy.data.cameras.new('c'); cam.lens = 85
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co


def shot(yaw, el, w, h, dist):
    a = math.radians(yaw); e = math.radians(el)
    co.location = c + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * r * dist
    co.rotation_euler = (c - co.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = out + '.tmp.png'; bpy.ops.render.render(write_still=True)
    im = Image.open(out + '.tmp.png').convert('RGB'); os.remove(out + '.tmp.png')
    return im


game = shot(35, 52, 1200, 800, 3.2)
bow = shot(52, 24, 600, 420, 2.4)
port = shot(-110, 30, 600, 420, 2.4)
sheet = Image.new('RGB', (1200, 1220))
sheet.paste(game, (0, 0)); sheet.paste(bow, (0, 800)); sheet.paste(port, (600, 800))
sheet.save(out)
box = game.crop((150, 100, 1050, 700))
box.resize((100, 67), Image.LANCZOS).save(out[:-4] + '_100.png')
