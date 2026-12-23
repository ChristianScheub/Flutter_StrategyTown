"""Surfaces of the town buildings (build_core, build_economy, build_military, build_misc, build_walls).

Every surface comes from ONE material ('town_atlas': 16 muted materials in a 512 px colour atlas with a 256 px normal
atlas, shared by all these buildings), tinted per building part by vertex colours, which also carry the baked ambient
occlusion and ground dirt. So a building has at most two materials: the atlas and `owner_cloth`.

The build scripts still name their materials as before (`mat('roof_red', ...)`); `export` here maps each name to a
cell and a tint (SURFACES). Import after modelkit: `from townkit import *`."""
import math, random
import numpy as np
from PIL import Image
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import modelkit
from modelkit import col, fbm, noise, normal_from_height, TEX

CELL, PAD = 128, 8
INNER = CELL - 2 * PAD          # pixels of one period of a surface; every cell wraps around at its edges
DENSITY = 350.0                 # pixels per tile unit
PERIOD = INNER / DENSITY        # 0.32 units
NAMES = ['ashlar', 'rubble', 'plaster', 'halftimber', 'tile', 'slate', 'thatch', 'planks',
         'shingle', 'cobble', 'brick', 'earth', 'smooth', 'metal', 'crops', 'glass']


def _rnd(*k):
    v = math.sin(sum(x * p for x, p in zip(k, (12.9898, 78.233, 37.719)))) * 43758.5453
    return v % 1


def _grid():
    ys, xs = np.mgrid[0:INNER, 0:INNER].astype(np.float32) / INNER
    return xs, ys


def _tone(seed, amp=.14, fine=.10, cells=5):
    f = fbm(INNER, seed, cells, 4)
    g = noise(INNER, 56, seed + 9)
    return (1 - amp / 2 + amp * f) * (1 - fine / 2 + fine * g), f, g


def _courses(rows, per_row, seed, joint=.010, jitter=.22):
    """running bond: tone of each block and the mask of the joints"""
    xs, ys = _grid()
    ri = np.floor(ys * rows).astype(int) % rows
    x = xs * per_row + (ri % 2) * .5
    bi = np.floor(x).astype(int) % per_row
    v = np.vectorize(lambda r, b: _rnd(r, b, seed))(ri, bi).astype(np.float32)
    fx, fy = x % 1, (ys * rows) % 1
    d = np.minimum(np.minimum(fx, 1 - fx) / per_row, np.minimum(fy, 1 - fy) / rows)
    m = np.clip(1.6 - d / (joint / 2), 0, 1)
    return 1 - jitter / 2 + jitter * v, m, fx, fy, v


def _cell(name):
    seed = 500 + NAMES.index(name) * 23
    xs, ys = _grid()
    tone, f, g = _tone(seed)
    h = .5 + .2 * f + .1 * g
    base = dict(ashlar=0x9B9486, rubble=0x847E72, plaster=0xBDB29C, halftimber=0xB4A88F, tile=0x855444, slate=0x535B63,
                thatch=0x8F7C56, planks=0x7A6348, shingle=0x625041, cobble=0x8A8478, brick=0x855A4A, earth=0x6E5C43,
                smooth=0xC8C3B6, metal=0x6C7074, crops=0x66683A, glass=0x283038)[name]
    img = col(base)[None, None] * tone[..., None]
    if name in ('ashlar', 'brick', 'rubble'):
        rows, per, jit = dict(ashlar=(6, 3, .2), brick=(10, 5, .24), rubble=(5, 4, .34))[name]
        t, m, _, _, _ = _courses(rows, per, seed, joint=.016 if name != 'rubble' else .024, jitter=jit)
        mortar = col(0x777064 if name != 'brick' else 0x9A9184)
        img = img * t[..., None]
        img = img * (1 - .55 * m[..., None]) + mortar * (.55 * m[..., None])
        h = h + .25 * t - .5 * m
    elif name in ('tile', 'slate', 'shingle'):
        rows, per, jit = dict(tile=(8, 9, .22), slate=(8, 7, .2), shingle=(7, 8, .3))[name]
        t, _, fx, fy, _ = _courses(rows, per, seed, jitter=jit)
        lap = np.where(fy > .76, .66 + (1 - fy) * 1.2, .92 + .12 * fy)   # shadow line under the course above
        side = np.clip(1 - np.minimum(fx, 1 - fx) / .09, 0, 1)
        img = img * (t * lap * (1 - .22 * side))[..., None]
        h = .35 + .4 * fy + (.25 * np.sin(fx * math.pi) if name == 'tile' else 0) - .2 * side
    elif name == 'thatch':
        n = 26
        bi = np.floor(xs * n + .35 * np.sin(ys * 2 * math.pi * 5)).astype(int) % n
        v = np.vectorize(lambda b: _rnd(b, seed))(bi).astype(np.float32)
        fy = (ys * 6) % 1
        streak = noise(INNER, 56, seed + 3)[:1, :].repeat(INNER, 0)
        img = img * ((.82 + .34 * v) * (.72 + .34 * fy ** .5) * (.85 + .3 * streak))[..., None]
        h = .3 + .4 * fy + .2 * v
    elif name == 'planks':
        n = 8
        bi = np.floor(xs * n).astype(int); fx = (xs * n) % 1
        v = np.vectorize(lambda b: _rnd(b, seed))(bi).astype(np.float32)
        grain = noise(INNER, 48, seed + 1)[:6, :].mean(0)[None, :].repeat(INNER, 0)
        gap = np.clip(1 - np.minimum(fx, 1 - fx) / .09, 0, 1)
        img = img * ((.82 + .32 * v) * (.82 + .36 * grain) * (1 - .55 * gap))[..., None]
        h = .6 - .5 * gap + .1 * grain
    elif name == 'halftimber':
        # posts every half period, a sill rail and one brace in every second panel
        px, py = (xs * 2) % 1, ys % 1
        beam = (np.minimum(px, 1 - px) < .075) | (np.minimum(py, 1 - py) < .045)
        brace = (np.floor(xs * 2).astype(int) % 2 == 0) & (np.abs(px - (.12 + .76 * (1 - py))) < .065)
        m = (beam | brace).astype(np.float32)
        wood = col(0x4E3F30)[None, None] * (.85 + .3 * g)[..., None]
        img = img * (1 - m[..., None]) + wood * m[..., None]
        h = h + .35 * m
    elif name == 'cobble':
        pts = np.random.default_rng(seed).random((46, 2))
        best = np.full(xs.shape, 9.0); second = best.copy(); idx = np.zeros(xs.shape, int)
        for k, p in enumerate(pts):
            for ox in (-1, 0, 1):
                for oy in (-1, 0, 1):
                    d = np.hypot(xs - (p[0] + ox), ys - (p[1] + oy))
                    near = d < best
                    second = np.where(near, best, np.minimum(second, d)); idx = np.where(near, k, idx)
                    best = np.where(near, d, best)
        edge = np.clip((second - best) / .035, 0, 1).astype(np.float32)
        v = np.vectorize(lambda k: _rnd(k, seed))(idx).astype(np.float32)
        img = img * ((.84 + .3 * v) * (.68 + .32 * edge))[..., None]
        h = .3 + .4 * edge + .1 * f
    elif name == 'earth':
        s = noise(INNER, 40, seed + 4)
        img = img * (1 + (s - .5) * .22)[..., None]
        h = .5 + .3 * (s - .5)
    elif name in ('smooth', 'metal'):
        t2, f2, _ = _tone(seed, amp=.10, fine=.03, cells=3)
        img = col(base)[None, None] * t2[..., None]
        h = np.full(xs.shape, .5, np.float32)
    elif name == 'crops':
        fy = (ys * 7) % 1
        band = np.clip(np.sin(fy * math.pi) * 1.7 - .4, 0, 1)
        leaf = noise(INNER, 48, seed + 2)
        soil = col(0x604C36)[None, None] * tone[..., None]
        plant = col(0x6A7040)[None, None] * (.7 + .6 * leaf)[..., None]
        img = soil * (1 - band[..., None]) + plant * band[..., None]
        h = .3 + .5 * band + .2 * leaf
    elif name == 'glass':
        img = img * (.85 + .4 * (1 - ys))[..., None]
        h = np.full(xs.shape, .5, np.float32)
    return np.clip(img, 0, 1).astype(np.float32), h.astype(np.float32)


def textures():
    colour = np.zeros((CELL * 4, CELL * 4, 3), np.float32)
    height = np.zeros((CELL * 4, CELL * 4), np.float32)
    for i, n in enumerate(NAMES):
        y, x = i // 4 * CELL, i % 4 * CELL
        c, h = _cell(n)
        colour[y:y + CELL, x:x + CELL] = np.pad(c, ((PAD, PAD), (PAD, PAD), (0, 0)), mode='wrap')
        height[y:y + CELL, x:x + CELL] = np.pad(h, PAD, mode='wrap')
    Image.fromarray((colour * 255).astype(np.uint8)).save(f'{TEX}/town_c.png')
    Image.fromarray(normal_from_height(height, 1.3)).resize((256, 256), Image.BILINEAR).save(f'{TEX}/town_n.png')


# ------------------------------------------------------------------ which cell and tint a material name stands for
def _srgb(h):
    return tuple(((h >> s & 255) / 255) ** 2.2 for s in (16, 8, 0))


WHITE = (1.0, 1.0, 1.0)


def _to(cell_base, target):
    """the tint that turns a cell of colour [cell_base] into about [target] (vertex colours are linear)"""
    a, b = _srgb(cell_base), _srgb(target)
    return tuple(min(1.0, y / max(x, 1e-4)) for x, y in zip(a, b))


SURFACES = {
    'stone': ('ashlar', WHITE), 'stone_dark': ('rubble', _to(0x847E72, 0x767064)),
    'timber': ('halftimber', WHITE), 'roof_red': ('tile', WHITE), 'roof_slate': ('slate', WHITE),
    'wood': ('planks', _to(0x7A6348, 0x62503B)), 'cobble': ('cobble', WHITE), 'glass': ('glass', WHITE),
    'pole': ('planks', _to(0x7A6348, 0x55463A)), 'column': ('smooth', _to(0xC8C3B6, 0xB9B09C)),
    'econ_thatch': ('thatch', WHITE), 'econ_planks': ('planks', WHITE), 'econ_brick': ('brick', WHITE),
    'econ_crops': ('crops', WHITE), 'econ_awning': ('smooth', _to(0xC8C3B6, 0xA39373)),
    'econ_rock': ('rubble', _to(0x847E72, 0x7C7568)), 'econ_shingle': ('shingle', WHITE),
    'iron': ('metal', _to(0x6C7074, 0x3E4042)), 'sack': ('plaster', _to(0xBDB29C, 0x9C8A65)),
    'sail': ('plaster', _to(0xBDB29C, 0xB3AB96)), 'shadow': ('smooth', _to(0xC8C3B6, 0x16140F)),
    'water': ('smooth', _to(0xC8C3B6, 0x3C5662)), 'fruit_red': ('smooth', _to(0xC8C3B6, 0x7C3A2E)),
    'fruit_green': ('smooth', _to(0xC8C3B6, 0x5A6B35)), 'fruit_orange': ('smooth', _to(0xC8C3B6, 0x9A6630)),
    'fruit_yellow': ('smooth', _to(0xC8C3B6, 0xA8904A)), 'marble': ('smooth', _to(0xC8C3B6, 0xBDB7A8)),
    'plaster': ('plaster', WHITE), 'brick': ('brick', WHITE), 'dirt': ('earth', WHITE),
    'gold': ('metal', (.55, .36, .11)), 'copper': ('metal', _to(0x6C7074, 0x567065)),
    'steel': ('metal', WHITE), 'sand': ('earth', (1.0, 1.0, 1.0)),
    'stone_light': ('ashlar', WHITE), 'asphalt': ('earth', _to(0x6E5C43, 0x46464A)), 'sheet': ('metal', _to(0x6C7074, 0x767C7E)),
    'red': ('smooth', _to(0xC8C3B6, 0x7A4034)), 'blue': ('smooth', _to(0xC8C3B6, 0x475664)), 'white': ('smooth', _to(0xC8C3B6, 0xC2BDB0)),
    'lamp': ('smooth', _to(0xC8C3B6, 0xC8B880)), 'dark': ('smooth', _to(0xC8C3B6, 0x24242A)), 'brass': ('metal', (.34, .24, .09)),
    'rope': ('plaster', _to(0xBDB29C, 0x7E6C4A)), 'canvas': ('plaster', _to(0xBDB29C, 0x8E7F60)),
    'foam': ('smooth', _to(0xC8C3B6, 0x9FAEB0)), 'arena_sand': ('plaster', _to(0xBDB29C, 0xB29C72)),
    'concrete': ('plaster', _to(0xBDB29C, 0x8D8B84)), 'concrete_dark': ('plaster', _to(0xBDB29C, 0x66655F)),
    'sandbag': ('plaster', _to(0xBDB29C, 0x75695A)), 'wine': ('plaster', _to(0xBDB29C, 0x6E3A38)),
    'linen': ('plaster', _to(0xBDB29C, 0xB5AA90)),
    'tgt_white': ('smooth', _to(0xC8C3B6, 0xBAB4A4)), 'tgt_red': ('smooth', _to(0xC8C3B6, 0x74362C)),
}


def plain_mat(name, tex=None, color=(1, 1, 1), rough=.85, emit=None):
    """the build scripts' `mat`: only the name matters, `export` replaces everything but owner_cloth"""
    if name in modelkit.MATS:
        return modelkit.MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Base Color'].default_value = (*color, 1)
    modelkit.MATS[name] = m
    return m


def _atlas_material():
    m = bpy.data.materials.get('town_atlas')
    if m:
        return m
    m = bpy.data.materials.new('town_atlas')
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = .88
    if 'Specular IOR Level' in bsdf.inputs:
        bsdf.inputs['Specular IOR Level'].default_value = .2
    t = nt.nodes.new('ShaderNodeTexImage')
    t.image = bpy.data.images.load(f'{TEX}/town_c.png', check_existing=True)
    vc = nt.nodes.new('ShaderNodeVertexColor')
    vc.layer_name = 'Col'
    mix = nt.nodes.new('ShaderNodeMix')
    mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1
    nt.links.new(t.outputs['Color'], mix.inputs[6])
    nt.links.new(vc.outputs['Color'], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
    n = nt.nodes.new('ShaderNodeTexImage')
    n.image = bpy.data.images.load(f'{TEX}/town_n.png', check_existing=True)
    n.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(n.outputs['Color'], nm.inputs['Color'])
    nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    return m


def _frame(n):
    """texture directions on a face: u level, v up the face (or along y on a floor)"""
    if abs(n.z) > .99:
        return Vector((1, 0, 0)), Vector((0, 1, 0))
    u = Vector((0, 0, 1)).cross(n).normalized()
    return u, n.cross(u).normalized()


def _cut(bm, names):
    """cuts every atlas face at the grid of the surface period, so that no piece is larger than one cell"""
    stack = [f for f in bm.faces if names[f.material_index] != 'owner_cloth']
    done = 0
    while stack:
        f = stack.pop()
        if not f.is_valid:
            continue
        f.normal_update()
        for axis in _frame(f.normal):
            d = [v.co.dot(axis) for v in f.verts]
            lo, hi = min(d), max(d)
            if hi - lo <= PERIOD + 1e-5:
                continue
            at = (math.floor(lo / PERIOD + 1e-5) + 1) * PERIOD
            if at >= hi - 1e-5:
                at = (lo + hi) / 2
            geom = [f] + list(f.edges) + list(f.verts)
            r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=axis * at, plane_no=axis)
            stack += [g for g in r['geom'] if isinstance(g, bmesh.types.BMFace)]
            done += 1
            break
    return done


def _occlusion(bvh, p, n, dirs):
    hit = 0.0
    o = p + n * .004
    for d in dirs:
        if d.dot(n) < 0:
            d = -d
        r = bvh.ray_cast(o, d, .12)
        if r[0] is not None:
            hit += 1 - r[3] / .12
    return hit / len(dirs)


def surface(ob, bvh):
    """replaces the materials of [ob] (all but owner_cloth) by the atlas, with UVs and vertex colours"""
    me = ob.data
    names = [m.name.split('.')[0] for m in me.materials]
    missing = [n for n in names if n != 'owner_cloth' and n not in SURFACES]
    if missing:
        raise KeyError(f'no surface for {missing}')
    bm = bmesh.new(); bm.from_mesh(me)
    _cut(bm, names)
    bm.normal_update()
    uv = bm.loops.layers.uv.verify()
    colour = bm.loops.layers.float_color.get('Col') or bm.loops.layers.float_color.new('Col')
    rnd = random.Random(7)
    dirs = []
    while len(dirs) < 20:
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
        if .1 < d.length < 1:
            dirs.append(d.normalized())
    owner = next((m for m in me.materials if m.name.split('.')[0] == 'owner_cloth'), None)
    cache = {}
    W = ob.matrix_world
    for f in bm.faces:
        name = names[f.material_index]
        if name == 'owner_cloth':
            for l in f.loops:
                l[colour] = (1, 1, 1, 1)
                l[uv].uv = (0, 0)
            f.material_index = 1
            continue
        cell, tint = SURFACES[name]
        i = NAMES.index(cell)
        u, v = _frame(f.normal)
        pts = [(l.vert.co.dot(u), l.vert.co.dot(v)) for l in f.loops]
        off = []
        for k in (0, 1):
            lo = min(p[k] for p in pts); size = max(p[k] for p in pts) - lo
            start = lo % PERIOD
            off.append(max(0.0, min(start, PERIOD - size)) - lo)
        centre = f.calc_center_median()
        for l, p in zip(f.loops, pts):
            px = i % 4 * CELL + PAD + (p[0] + off[0]) * DENSITY
            py = i // 4 * CELL + CELL - PAD - (p[1] + off[1]) * DENSITY
            l[uv].uv = (px / (CELL * 4), 1 - py / (CELL * 4))
            at = l.vert.co.lerp(centre, .06)
            key = (tuple(round(c, 3) for c in at), tuple(round(c, 1) for c in f.normal))
            if key not in cache:
                ao = _occlusion(bvh, W @ at, f.normal, dirs)
                ground = .80 + .20 * min(1.0, max(0.0, (W @ at).z / .09))
                cache[key] = max(.42, 1 - 1.15 * ao) * ground
            s = cache[key]
            l[colour] = (tint[0] * s, tint[1] * s, tint[2] * s, 1)
        f.material_index = 0
    # round parts (towers, domes, barrels) are shaded smooth, edges above 35 degrees stay hard
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < .6
    bm.to_mesh(me); bm.free()
    slots = [p.material_index for p in me.polygons]     # clearing the slots would reset them
    me.materials.clear()
    me.materials.append(_atlas_material())
    if owner:
        me.materials.append(owner)
    me.polygons.foreach_set('material_index', slots)
    me.color_attributes.active_color_index = 0


def export_objects(objs, name):
    bpy.context.view_layer.update()
    verts, polys = [], []
    for ob in objs:
        base = len(verts)
        verts += [ob.matrix_world @ v.co for v in ob.data.vertices]
        polys += [[base + i for i in p.vertices] for p in ob.data.polygons]
    # the ground under the building occludes too
    b = len(verts)
    verts += [Vector((x, y, -.001)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    polys.append([b, b + 1, b + 2, b + 3])
    bvh = BVHTree.FromPolygons(verts, polys)
    tris = 0
    for ob in objs:
        surface(ob, bvh)
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
    print(f'MODEL {name}: triangles={tris}')
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=f'{modelkit.OUT}/{name}.glb', export_format='GLB', use_selection=True,
                              export_yup=True, export_apply=True, export_image_format='JPEG', export_jpeg_quality=90,
                              export_vertex_color='MATERIAL')


def export(ob, name):
    export_objects([ob], name)


def pennant(M, x, y, z, h, w, ht, m_pole, m_cloth):
    """a thin pole with a small owner-coloured pennant"""
    modelkit.cyl(M, (x, y, z), .006, h, m_pole, 5)
    bm = M.bm
    cols = 3
    pts = []
    for i in range(cols + 1):
        u = i / cols
        wy = y + math.sin(u * 4.5) * .01 * u
        pts.append(((x + .005 + u * w, wy, z + h - ht * .35 * u), (x + .005 + u * w, wy, z + h - ht * (1 - .35 * u))))
    for i in range(cols):
        a, b = pts[i], pts[i + 1]
        for side, quad in ((0, (a[0], b[0], b[1], a[1])), (.002, (a[1], b[1], b[0], a[0]))):
            f = bm.faces.new([bm.verts.new((p[0], p[1] + side, p[2])) for p in quad])
            f.material_index = M.mi(m_cloth)


def flag(M, x, y, z, m_pole, m_cloth, h=.5, w=.26, ht=.15):
    """modelkit's flag call, at about a third of the cloth"""
    pennant(M, x, y, z, h * .7, w * .36, ht * .36, m_pole, m_cloth)


modelkit.mat = plain_mat
mat = plain_mat
textures()
