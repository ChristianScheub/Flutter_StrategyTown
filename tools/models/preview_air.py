"""Review sheet of one glb: a large view from the game's angle, three further views, and the model at
about 100 px. Run: python3 preview_air.py -- <model.glb> <out.png>"""
import math, os, sys
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw

args = sys.argv[sys.argv.index('--') + 1:]
glb, out = args[0], args[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 48
sc.cycles.use_denoising = False
sc.view_settings.view_transform = 'Standard'
world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.55, 0.65, 0.8, 1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.75
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 3.2; sun.color = (1, .95, .86); sun.angle = .05
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(48), 0, math.radians(40))
objs = [o for o in sc.objects if o.type == 'MESH']
bpy.context.view_layer.update()
pts = [o.matrix_world @ Vector(v) for o in objs for v in o.bound_box]
mn = Vector([min(p[i] for p in pts) for i in range(3)]); mx = Vector([max(p[i] for p in pts) for i in range(3)])
c = (mn + mx) / 2; r = (mx - mn).length
bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, 0))
gm = bpy.data.materials.new('g'); gm.use_nodes = True
gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.09, 0.14, 0.055, 1)
gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
bpy.context.active_object.data.materials.append(gm)
cam = bpy.data.cameras.new('c'); cam.lens = 85
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co


def shot(yaw, el, w, h, dist=2.3):
    a = math.radians(yaw); e = math.radians(el)
    co.location = c + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * r * dist
    co.rotation_euler = (c - co.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x = w; sc.render.resolution_y = h
    sc.render.filepath = f'{out}.tmp.png'; bpy.ops.render.render(write_still=True)
    return Image.open(f'{out}.tmp.png').convert('RGB')


sheet = Image.new('RGB', (1200, 1000), (20, 20, 20))
sheet.paste(shot(38, 42, 1200, 640, 2.5 if (mx.z - mn.z) < .6 * r else 3.3), (0, 0))              # the game looks down from the south
for i, (yaw, el) in enumerate(((90, 6), (8, 14), (180, 62))):
    sheet.paste(shot(yaw, el, 360, 360), (i * 360, 640))
small = shot(38, 48, 400, 400, 1.9).resize((100, 100), Image.LANCZOS)
sheet.paste(small, (1090, 770))
d = ImageDraw.Draw(sheet); d.text((1112, 876), 'approx. 100 px', fill=(230, 230, 230))
sheet.save(out)
os.remove(f'{out}.tmp.png')
