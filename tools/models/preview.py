"""Renders a contact sheet of a glb (four views) for a quick look. Run: python3 preview.py -- <model.glb> <out.png>"""
import math, sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:]
glb, out = args[0], args[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24
sc.render.resolution_x = 480; sc.render.resolution_y = 480
sc.cycles.use_denoising = False
world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.55, 0.65, 0.78, 1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 4
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), 0, math.radians(35))
# ground
bpy.ops.mesh.primitive_plane_add(size=4, location=(0, 0, 0))
gm = bpy.data.materials.new('g'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.30, 0.45, 0.2, 1)
bpy.context.active_object.data.materials.append(gm)
objs = [o for o in sc.objects if o.type == 'MESH' and o.name != 'Plane']
mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
for o in objs:
    for v in o.bound_box:
        w = o.matrix_world @ Vector(v)
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
c = (mn + mx) / 2; r = max((mx - mn).length, 0.5)
cam = bpy.data.cameras.new('c'); cam.lens = 50
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
from PIL import Image
tiles = []
for k, yaw in enumerate((20, 110, 200, 290)):
    a = math.radians(yaw); el = math.radians(32)
    co.location = c + Vector((math.sin(a) * math.cos(el), -math.cos(a) * math.cos(el), math.sin(el))) * r * 1.5
    d = c - co.location
    co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = f'{out}.{k}.png'; bpy.ops.render.render(write_still=True)
    tiles.append(Image.open(f'{out}.{k}.png').convert('RGB'))
sheet = Image.new('RGB', (960, 960))
for i, t in enumerate(tiles): sheet.paste(t, ((i % 2) * 480, (i // 2) * 480))
sheet.save(out)
import os
for k in range(4): os.remove(f'{out}.{k}.png')
