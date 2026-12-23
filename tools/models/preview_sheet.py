"""Contact sheet of many models from the game's camera angle, with the shared textures of the manifest put back in.
Run: python3 preview_sheet.py -- <models dir> <out.png> <id> [id ...]   (CPU, a few seconds per model)"""
import json, math, os, struct, sys
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw

args = sys.argv[sys.argv.index('--') + 1:]
folder, out, ids = args[0], args[1], args[2:]
manifest = json.load(open(os.path.join(folder, 'manifest.json')))
TILE = int(os.environ.get('TILE', 360))
OWNER = tuple((int(os.environ.get('OWNER', '2F6FD0')[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4))

def texture(tid, kind):
    """the image inside textures/<kind>_<tid>.glb, written to a temporary file"""
    b = open(os.path.join(folder, 'textures', f'{kind}_{tid}.glb'), 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    doc = json.loads(b[20:20 + n]); binary = b[28 + n:]
    v = doc['bufferViews'][doc['images'][0]['bufferView']]
    path = f'{out}.{kind}_{tid}.img'
    open(path, 'wb').write(binary[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
    return path

def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = False
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.55, 0.65, 0.8, 1); bg.inputs['Strength'].default_value = 0.75
    sun = bpy.data.lights.new('s', 'SUN'); sun.energy = 3.2; sun.color = (1, .95, .86); sun.angle = .05
    so = bpy.data.objects.new('s', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(48), 0, math.radians(40))
    return sc

tiles = []
for mid in ids:
    sc = setup()
    entry = next((m for m in manifest['models'] if m['id'] == mid), None)
    file = entry['file'] if entry else mid + '.glb'
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, file))
    slots = manifest.get('textures', {}).get(file, {})
    for m in bpy.data.materials:
        nt = m.node_tree; bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if bsdf is None: continue
        s = slots.get(m.name.split('.')[0], {})
        base = bsdf.inputs['Base Color']
        if 'base' in s:
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(texture(s['base'], 'base'))
            src = t.outputs['Color']
            if base.is_linked:  # vertex colours multiply the texture
                mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
                mix.inputs['Factor'].default_value = 1
                nt.links.new(base.links[0].from_socket, mix.inputs[6]); nt.links.new(src, mix.inputs[7]); src = mix.outputs[2]
            nt.links.new(src, base)
        if 'normal' in s:
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(texture(s['normal'], 'normal'))
            t.image.colorspace_settings.name = 'Non-Color'
            nm = nt.nodes.new('ShaderNodeNormalMap')
            nt.links.new(t.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
        if m.name.startswith('owner_cloth'):
            for l in list(base.links): nt.links.remove(l)
            base.default_value = (*OWNER, 1)
    objs = [o for o in sc.objects if o.type == 'MESH']
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(v) for o in objs for v in o.bound_box]
    mn = Vector([min(p[i] for p in pts) for i in range(3)]); mx = Vector([max(p[i] for p in pts) for i in range(3)])
    c = (mn + mx) / 2; r = max((mx - mn).length, .3)
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, min(0, mn.z)))
    g = bpy.data.materials.new('g'); g.use_nodes = True
    b = g.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (0.09, 0.14, 0.055, 1); b.inputs['Roughness'].default_value = 1
    bpy.context.active_object.data.materials.append(g)
    cam = bpy.data.cameras.new('c'); cam.lens = 85
    co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
    a, e = math.radians(30), math.radians(42)
    co.location = c + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * r * 2.35
    co.rotation_euler = (c - co.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x = sc.render.resolution_y = TILE
    sc.render.filepath = f'{out}.tmp.png'; bpy.ops.render.render(write_still=True)
    im = Image.open(f'{out}.tmp.png').convert('RGB')
    ImageDraw.Draw(im).text((6, 4), mid, fill=(255, 255, 255))
    tiles.append(im)
cols = int(os.environ.get('COLS', 5))
sheet = Image.new('RGB', (TILE * cols, TILE * ((len(tiles) + cols - 1) // cols)), (20, 20, 20))
for i, t in enumerate(tiles): sheet.paste(t, ((i % cols) * TILE, (i // cols) * TILE))
sheet.save(out)
for f in os.listdir(os.path.dirname(os.path.abspath(out))):
    if f.startswith(os.path.basename(out) + '.'): os.remove(os.path.join(os.path.dirname(os.path.abspath(out)), f))
