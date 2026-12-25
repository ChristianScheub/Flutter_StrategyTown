"""Icon draft A: one map tile with the game's own city centre and trees, rendered with Cycles.

Run with Blender's Python module (pip install bpy), after building the models into a folder:
    cd tools/models
    python3 build_core.py -- <models> && python3 build_vegetation.py -- <veg>
    python3 ../../docs/store/icons/src/render_tile.py -- <models> <veg> <out.png> [size] [samples]
The output is the tile alone on transparency; compose.py puts it on the background.
"""
import math, sys, random
import bpy, bmesh
from mathutils import Vector

a = sys.argv[sys.argv.index('--') + 1:]
models, veg, out = a[0], a[1], a[2]
size = int(a[3]) if len(a) > 3 else 1024
samples = int(a[4]) if len(a) > 4 else 96

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def lin(h):
    def f(c):
        c /= 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16)) for i in (0, 2, 4)) + (1,)

def mat(name, colour, rough=.9):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(colour)
    b.inputs['Roughness'].default_value = rough
    return m

def load(path, pos=(0, 0, 0), scale=1.0, yaw=0.0):
    before = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in sc.objects if o not in before]
    root = bpy.data.objects.new('root', None); sc.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
    root.location = pos; root.scale = (scale,) * 3; root.rotation_euler = (0, 0, math.radians(yaw))
    return new

def box(name, sx, sy, z0, z1, m, bevel=.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co.x *= sx; v.co.y *= sy; v.co.z = z1 if v.co.z > 0 else z0
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    me.materials.append(m)
    if bevel:
        mod = o.modifiers.new('b', 'BEVEL'); mod.width = bevel; mod.segments = 3
    return o

# The tile: a grass cap over two layers of earth.
T = 1.34
box('grass', T, T, -.075, 0.0, mat('grass', '7fa650'), .018)
box('earth', T - .015, T - .015, -.22, -.07, mat('earth', '9a6a45'), .012)
box('rock', T - .03, T - .03, -.34, -.215, mat('rock', '6d4c39'), .012)

city = load(f'{models}/city_center.glb', scale=1.0)
# The model's own flag cloth goes: the larger pennant below replaces it.
for o in city:
    if o.type == 'MESH':
        bm = bmesh.new(); bm.from_mesh(o.data)
        cloth = [f for f in bm.faces if o.material_slots[f.material_index].material.name.startswith('owner_cloth')]
        bmesh.ops.delete(bm, geom=cloth, context='FACES')
        bm.to_mesh(o.data); bm.free()

# The model's two merlons at each corner overlap with coplanar tops (black in Cycles): one block covers both.
stone = next(o for o in city if o.type == 'MESH').material_slots[0].material
for cx in (-.202, .202):
    for cy in (-.202, .202):
        o = box('cap', .106, .106, .992, 1.097, mat('merlon', '98938a'), .005)
        o.location = (cx, cy, 0)

r = random.Random(7)
for name, x, y, s in (('spruce_a', -.55, .52, .50), ('spruce_a', -.57, .24, .36), ('oak_a', -.30, .58, .42),
                      ('oak_b', .57, .54, .36), ('oak_a', -.56, -.55, .28), ('bush_a', .58, -.56, .45)):
    try:
        load(f'{veg}/{name}.glb', (x, y, 0), s, r.uniform(0, 360))
    except Exception as e:
        print('skip', name, e)

# A larger pennant than the model's own, so the player's colour still reads at 48 px.
def poly(name, pts, m, thick=.014):
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); me.materials.append(m)
    mod = o.modifiers.new('s', 'SOLIDIFY'); mod.thickness = thick; mod.offset = 0
    return o

gold = mat('gold', 'f0b43a', .7)
ux, uy = .7071, .7071  # the screen's horizontal in the world
poly('pennant', [(0, 0, 1.76), (0, 0, 1.47), (ux * .19, uy * .19, 1.50), (ux * .44, uy * .44, 1.60),
                 (ux * .2, uy * .2, 1.69)], gold)
box('pole', .022, .022, 1.0, 1.78, mat('pole', '4a3426'))

cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2.36
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
el, yaw = math.radians(33), math.radians(45)
target = Vector((0, 0, .42))
co.location = target + Vector((math.sin(yaw) * math.cos(el), -math.cos(yaw) * math.cos(el), math.sin(el))) * 8
co.rotation_euler = (target - co.location).to_track_quat('-Z', 'Y').to_euler()

w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes['Background']
bg.inputs['Color'].default_value = (.55, .66, .85, 1); bg.inputs['Strength'].default_value = 1.15
sun = bpy.data.lights.new('sun', 'SUN'); sun.energy = 5.2; sun.angle = math.radians(12); sun.color = (1.0, .88, .70)
so = bpy.data.objects.new('sun', sun); sc.collection.objects.link(so)
so.rotation_euler = (math.radians(46), 0, math.radians(-8))

sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x = sc.render.resolution_y = size
sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
