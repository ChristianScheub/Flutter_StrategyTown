"""Builds the three test buildings (tower, city centre, library) with procedural textures and exports glb.
Units: 1 = one map tile. Owner colour lives in the material named 'owner_cloth'."""
import math, os, sys
import numpy as np
from PIL import Image, ImageFilter
import bpy, bmesh
from mathutils import Vector

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '.'
TEX = os.path.join(OUT, 'tex'); os.makedirs(TEX, exist_ok=True)
rng = np.random.default_rng(11)

# ------------------------------------------------------------------ textures
def noise(res, cells, seed):
    r = np.random.default_rng(seed).random((cells, cells)).astype(np.float32)
    im = Image.fromarray((r * 255).astype(np.uint8)).resize((res, res), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255
def fbm(res, seed, base=6, octv=5):
    t = np.zeros((res, res), np.float32); a = .5; c = base
    for i in range(octv):
        t += a * noise(res, c, seed + i); c *= 2; a *= .5
    return t / (1 - .5 ** octv)
def normal_from_height(h, strength=2.0):
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    n = np.stack([-gx * strength, gy * strength, np.ones_like(h) * .1], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return ((n * .5 + .5) * 255).astype(np.uint8)
def save(name, rgb, h, strength=3.0):
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8)).save(f'{TEX}/{name}_c.png')
    Image.fromarray(normal_from_height(h, strength * 40)).save(f'{TEX}/{name}_n.png')
def col(h): return np.array([(h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255], np.float32)

# Pixels per side of the shared textures (stone, timber, roofs, wood, cobble). A texture covers one world unit: at the closest zoom
# a tile is about 280 device pixels, so 512 gives about 1.8 texels per pixel; 1024 only cost graphics memory and loading time.
R = int(os.environ.get('MODEL_TEX', 512))
def tex_stone(name, rows, cols_per_row, base, seed):
    """ashlar blocks; texture covers 1x1 world unit"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    rowh = 1 / rows
    ri = np.floor(ys / rowh).astype(int)
    bw = 1 / cols_per_row
    off = (ri % 2) * bw * .5
    bx = (xs + off) / bw; bi = np.floor(bx).astype(int)
    fx = bx - bi; fy = (ys / rowh) - ri
    d = np.minimum(np.minimum(fx, 1 - fx) * bw, np.minimum(fy, 1 - fy) * rowh)
    mort = np.clip(1 - d / 0.007, 0, 1)
    rid = (ri * 131 + bi * 17 + seed) % 997
    v = (np.sin(rid * 12.9898) * 43758.5453) % 1
    tint = .78 + .38 * v
    f = fbm(R, seed, 8)
    img = col(base)[None, None, :] * ((.9 + .12 * (tint - .97)) * (.9 + .2 * f))[..., None]
    img = img * (1 - np.clip(1 - d / .02, 0, 1)[..., None] * .22)  # edge darkening
    img = img * (1 - mort[..., None] * .55) + col(0x7d7466) * mort[..., None] * .55
    h = (.6 + .4 * f) * tint - mort * .9
    h = h + np.clip(d / .03, 0, 1) * .5
    save(name, img, h, 0.55)
def tex_plaster_timber(name, panel=.5, seed=3):
    """timber frame on plaster, one panel per `panel` units (texture = 1 unit)"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 7)
    plaster = col(0xEBDDBE)[None, None] * (.86 + .22 * f)[..., None]
    plaster *= (1 - (fbm(R, seed + 9, 20, 3)[..., None] - .5) * .12)
    px = (xs / panel) % 1; py = (ys / panel) % 1
    bw = .085
    beam = (np.minimum(px, 1 - px) < bw) | (np.minimum(py, 1 - py) < bw)
    brace = np.abs((px - py) * .7071) < .055
    beam = beam | brace
    grain = .8 + .35 * noise(R, 4, seed + 2) * (.5 + .5 * np.sin(xs * 900 + noise(R, 12, seed) * 20))
    wood = col(0x4A3220)[None, None] * grain[..., None]
    mask = beam[..., None].astype(np.float32)
    mask = np.asarray(Image.fromarray((mask[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32)[..., None] / 255
    img = plaster * (1 - mask) + wood * mask
    h = .5 + .15 * f + mask[..., 0] * .35
    save(name, img, h, 1.4)
def tex_roof(name, row_h, tile_w, base, var, seed, slate=False):
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    ri = np.floor(ys / row_h).astype(int)
    off = (ri % 2) * tile_w * .5
    bi = np.floor((xs + off) / tile_w).astype(int)
    fy = (ys / row_h) % 1; fx = ((xs + off) / tile_w) % 1
    rid = (ri * 131 + bi * 17 + seed) % 997
    v = (np.sin(rid * 12.9898) * 43758.5453) % 1
    c = col(base)[None, None] * (1 - var + var * 2 * v)[..., None]
    f = fbm(R, seed, 10)
    c = c * (.85 + .25 * f)[..., None]
    shade = np.clip(fy * 1.3, 0, 1) ** .8  # darker at the overlapping lower edge
    shade = np.where(fy > .78, .55 + (1 - fy) / .22 * .45, .75 + shade * .3)
    c = c * shade[..., None]
    side = np.clip(1 - np.minimum(fx, 1 - fx) / .05, 0, 1)
    c = c * (1 - side[..., None] * .3)
    if not slate:
        mid = np.exp(-((fx - .5) / .3) ** 2)  # rounded tile
        h = .4 + mid * .35 + shade * .3
    else:
        h = .5 + shade * .3
    save(name, c, h, 1.2)
def tex_wood(name, seed=5):
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    pw = .0625
    pi = np.floor(xs / pw).astype(int); fx = (xs / pw) % 1
    v = ((np.sin((pi + seed) * 12.9898) * 43758.5453) % 1)
    gr = noise(R, 3, seed + pi.max()) * 0 + fbm(R, seed, 3, 3)
    streak = .5 + .5 * np.sin((ys * 25 + v * 9 + noise(R, 14, seed) * 6) * 3.1)
    c = col(0x7A5232)[None, None] * (.65 + .5 * v[..., None] * .6 + .3 * streak[..., None] * .5)
    gap = np.clip(1 - np.minimum(fx, 1 - fx) / .05, 0, 1)
    c = c * (1 - gap[..., None] * .7)
    save(name, c, .6 - gap * .6 + streak * .1, 1.2)
def tex_cobble(name, seed=21, n=160):
    pts = np.random.default_rng(seed).random((n, 2)).astype(np.float32)
    ys, xs = np.mgrid[0:256, 0:256].astype(np.float32) / 256
    best = np.full((256, 256), 9., np.float32); second = best.copy(); idx = np.zeros((256, 256), int)
    for k, p in enumerate(pts):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                d = np.hypot(xs - (p[0] + ox), ys - (p[1] + oy))
                m = d < best
                second = np.where(m, best, np.minimum(second, d)); idx = np.where(m, k, idx); best = np.where(m, d, best)
    edge = second - best
    v = (np.sin(idx * 12.9898) * 43758.5453) % 1
    f = np.asarray(Image.fromarray((fbm(256, seed, 10, 4) * 255).astype(np.uint8)), np.float32) / 255
    c = col(0xA79C88)[None, None] * (.75 + .4 * v[..., None]) * (.85 + .3 * f[..., None])
    c = c * np.clip(edge / .015, .3, 1)[..., None]
    img = np.clip(c, 0, 1); h = np.clip(edge / .03, 0, 1) * .8 + f * .1
    Image.fromarray((np.asarray(Image.fromarray((img * 255).astype(np.uint8)).resize((R, R), Image.BICUBIC)))).save(f'{TEX}/{name}_c.png')
    hh = np.asarray(Image.fromarray((h * 255).astype(np.uint8)).resize((R, R), Image.BICUBIC), np.float32) / 255
    Image.fromarray(normal_from_height(hh, 60)).save(f'{TEX}/{name}_n.png')


def make_textures():
    """Writes the shared texture set (stone, timber, roofs, wood, cobble) into TEX."""
    tex_stone('stone', 12, 6, 0xC4BAA6, 3)
    tex_stone('stone_dark', 12, 7, 0x9A9080, 8)
    tex_plaster_timber('timber')
    tex_roof('roof_red', .0625, .09, 0xB5472C, .18, 1)
    tex_roof('roof_slate', .06, .11, 0x58728A, .14, 2, True)
    tex_wood('wood')
    tex_cobble('cobble')


# ------------------------------------------------------------------ blender helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
def mat(name, tex=None, color=(1, 1, 1), rough=.85, emit=None):
    key = (name)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = rough
    if 'Specular IOR Level' in bsdf.inputs: bsdf.inputs['Specular IOR Level'].default_value = .25
    if tex:
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{TEX}/{tex}_c.png'); t.image.colorspace_settings.name = 'sRGB'
        t.interpolation = 'Smart'
        nt.links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(f'{TEX}/{tex}_n.png'); n.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 1.0
        nt.links.new(n.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    else:
        bsdf.inputs['Base Color'].default_value = (*color, 1)
    MATS[key] = m; return m

class Mesh:
    def __init__(self, name):
        self.name = name; self.bm = bmesh.new(); self.mats = []
    def mi(self, m):
        if m not in self.mats: self.mats.append(m)
        return self.mats.index(m)
    def finish(self, collection_obj_name=None):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(self.name); bm.to_mesh(me); bm.free()
        for m in self.mats: me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(ob)
        for p in me.polygons: p.use_smooth = False
        return ob

def assign_uv(bm, faces, scale=1.0):
    uv = bm.loops.layers.uv.verify()
    up = Vector((0, 1, 0)) if False else Vector((0, 0, 1))
    for f in faces:
        n = f.normal
        t1 = n.cross(up)
        if t1.length < .05: t1 = Vector((1, 0, 0))
        t1.normalize(); t2 = n.cross(t1).normalized()
        # blender z is up
        for l in f.loops:
            p = l.vert.co
            l[uv].uv = (p.dot(t1) * scale, p.dot(t2) * scale)

def add_box(M, c, s, m, bevel=0.008, uvscale=1.0, rot=0.0):
    """c = centre, s = size (x, y, z) in blender coords (z up)"""
    bm = M.bm
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res['verts']
    for v in verts:
        v.co.x *= s[0]; v.co.y *= s[1]; v.co.z *= s[2]
        if rot:
            x, y = v.co.x, v.co.y; v.co.x = x * math.cos(rot) - y * math.sin(rot); v.co.y = x * math.sin(rot) + y * math.cos(rot)
        v.co += Vector(c)
    faces = list({f for v in verts for f in v.link_faces})
    if bevel:
        edges = list({e for f in faces for e in f.edges})
        r = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect='EDGES')
        faces = [f for f in r['faces']] + faces
        faces = list({f for f in bm.faces if all(v in set(bm.verts) for v in f.verts)} & set(faces)) or faces
    bm.normal_update()
    new = [f for f in bm.faces if f.material_index == 0 and f not in getattr(M, '_done', set())]
    return faces

def tag(M, faces, m, uvscale=1.0):
    mi = M.mi(m)
    bm = M.bm; bm.normal_update()
    faces = [f for f in faces if f.is_valid]
    assign_uv(bm, faces, uvscale)
    for f in faces: f.material_index = mi

def box(M, c, s, m, bevel=.008, uvscale=1.0, rot=0.0):
    bm = M.bm
    before = set(bm.faces)
    add_box(M, c, s, m, bevel, rot=rot)
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def prism_roof(M, cx, cy, z, w, d, h, over, m_roof, m_gable, ridge_x=True, uvscale=1.0):
    """gable roof, ridge along x (ridge_x) or y. base rectangle w x d centred at cx,cy at height z"""
    bm = M.bm
    W = w / 2 + over; D = d / 2 + over
    if ridge_x:
        pts = [(-W, -D, 0), (W, -D, 0), (W, D, 0), (-W, D, 0), (-W, 0, h), (W, 0, h)]
        slope1 = [0, 1, 5, 4]; slope2 = [2, 3, 4, 5]; g1 = [0, 4, 3]; g2 = [1, 2, 5]
    else:
        pts = [(-W, -D, 0), (W, -D, 0), (W, D, 0), (-W, D, 0), (0, -D, h), (0, D, h)]
        slope1 = [0, 1, 4]; slope2 = [3, 5, 2]  # replaced below
        slope1 = [1, 2, 5, 4]; slope2 = [3, 0, 4, 5]; g1 = [0, 1, 4]; g2 = [2, 3, 5]
    vs = [bm.verts.new((cx + p[0], cy + p[1], z + p[2])) for p in pts]
    fs = []
    for idx in (slope1, slope2):
        fs.append(bm.faces.new([vs[i] for i in idx]))
    tag(M, fs, m_roof, uvscale)
    gs = []
    for idx in (g1, g2):
        gs.append(bm.faces.new([vs[i] for i in idx]))
    tag(M, gs, m_gable, 1.0)
    # underside
    bm.faces.new([vs[i] for i in (3, 2, 1, 0)]).material_index = M.mi(m_gable)
    return vs

def hip_roof(M, cx, cy, z, w, d, h, over, m_roof, uvscale=1.0, ridge=.45):
    bm = M.bm; W = w / 2 + over; D = d / 2 + over
    rl = (W * ridge)
    pts = [(-W, -D, 0), (W, -D, 0), (W, D, 0), (-W, D, 0), (-rl, 0, h), (rl, 0, h)]
    vs = [bm.verts.new((cx + p[0], cy + p[1], z + p[2])) for p in pts]
    fs = [bm.faces.new([vs[i] for i in idx]) for idx in ([0, 1, 5, 4], [1, 2, 5], [2, 3, 4, 5], [3, 0, 4])]
    tag(M, fs, m_roof, uvscale)
    bm.faces.new([vs[i] for i in (3, 2, 1, 0)]).material_index = M.mi(m_roof)
    return vs

def cyl(M, c, r, h, m, seg=10, uvscale=1.0):
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    for v in res['verts']: v.co += Vector((c[0], c[1], c[2] + h / 2))
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale); return faces

def crenels(M, cx, cy, z, hw, hd, m, n=4, size=.07, hgt=.09):
    pos = []
    for i in range(n):
        t = -1 + 2 * i / (n - 1) if n > 1 else 0
        pos += [(t * (hw - size * .7), -hd + size * .5), (t * (hw - size * .7), hd - size * .5)]
        pos += [(-hw + size * .5, t * (hd - size * .7)), (hw - size * .5, t * (hd - size * .7))]
    for (x, y) in set((round(a, 4), round(b, 4)) for a, b in pos):
        box(M, (cx + x, cy + y, z + hgt / 2), (size, size, hgt), m, bevel=.004, uvscale=1.0)

def door(M, cx, cy, z, face, w, h, m_wood, m_stone):
    """face: '+y' or '-y' or '+x' / '-x'; door of width w height h set into the wall plane"""
    dx = {'-y': (0, -1), '+y': (0, 1), '-x': (-1, 0), '+x': (1, 0)}[face]
    ang = math.atan2(dx[1], dx[0])
    # build in local space: facing +x, then rotate
    def P(lx, ly, lz): return (cx + lx * math.cos(ang) - ly * math.sin(ang), cy + lx * math.sin(ang) + ly * math.cos(ang), z + lz)
    box(M, P(.012, 0, h / 2), (.03, w + .09, h + .045), m_stone, bevel=.006, rot=ang)   # frame
    box(M, P(.03, 0, h / 2 - .005), (.02, w, h - .02), m_wood, bevel=.004, rot=ang)       # door leaf
def window(M, cx, cy, z, face, w, h, m_stone, m_glass, m_wood):
    dx = {'-y': (0, -1), '+y': (0, 1), '-x': (-1, 0), '+x': (1, 0)}[face]
    ang = math.atan2(dx[1], dx[0])
    def P(lx, ly, lz): return (cx + lx * math.cos(ang) - ly * math.sin(ang), cy + lx * math.sin(ang) + ly * math.cos(ang), z + lz)
    box(M, P(.012, 0, h / 2), (.03, w + .05, h + .05), m_stone, bevel=.005, rot=ang)
    box(M, P(.03, 0, h / 2), (.02, w, h), m_glass, bevel=.002, rot=ang)
    box(M, P(.04, 0, h / 2), (.015, .012, h), m_wood, bevel=.001, rot=ang)
    box(M, P(.04, 0, h / 2), (.015, w, .012), m_wood, bevel=.001, rot=ang)
    box(M, P(.032, w * .72, h / 2), (.02, w * .4, h), m_wood, bevel=.003, rot=ang)  # shutters
    box(M, P(.032, -w * .72, h / 2), (.02, w * .4, h), m_wood, bevel=.003, rot=ang)

def flag(M, x, y, z, m_pole, m_cloth, h=.5, w=.26, ht=.15):
    cyl(M, (x, y, z), .012, h, m_pole, 6)
    bm = M.bm
    cols = 8
    vt = []
    for i in range(cols + 1):
        u = i / cols
        wave = math.sin(u * 5.0) * .03 * u
        vt.append((bm.verts.new((x + .012 + u * w, y + wave, z + h)), bm.verts.new((x + .012 + u * w, y + wave, z + h - ht * (1 - .25 * u)))))
    fs = []
    back = [(bm.verts.new((a.co.x, a.co.y + .004, a.co.z)), bm.verts.new((b.co.x, b.co.y + .004, b.co.z))) for a, b in vt]
    for i in range(cols):
        fs.append(bm.faces.new([vt[i][0], vt[i + 1][0], vt[i + 1][1], vt[i][1]]))
        fs.append(bm.faces.new([back[i][1], back[i + 1][1], back[i + 1][0], back[i][0]]))
    tag(M, fs, m_cloth, 1.0)

def house(M, cx, cy, w, d, z0, m, rot_ridge_x=True, s=1.0):
    """small timber house for the city centre"""
    wall_h = .17 * s
    box(M, (cx, cy, z0 + .02), (w + .02, d + .02, .04), m['stone'], bevel=.004, uvscale=1.0)
    box(M, (cx, cy, z0 + .04 + wall_h / 2), (w, d, wall_h), m['timber'], bevel=.004, uvscale=1.8)
    prism_roof(M, cx, cy, z0 + .04 + wall_h, w, d, .15 * s, .03, m['roof_red'], m['timber'], ridge_x=rot_ridge_x, uvscale=1.6)
    box(M, (cx + w * .22, cy - d * .15, z0 + .04 + wall_h + .15 * s), (.035, .035, .1), m['stone'], bevel=.002)
    door(M, cx, cy - d / 2 - .0, z0 + .04, '-y', .045, .085, m['wood'], m['stone'])

def base_mats():
    return dict(stone=mat('stone', 'stone', rough=.92), stone_d=mat('stone_dark', 'stone_dark', rough=.95), timber=mat('timber', 'timber', rough=.9),
                roof_red=mat('roof_red', 'roof_red', rough=.7), roof_slate=mat('roof_slate', 'roof_slate', rough=.6), wood=mat('wood', 'wood', rough=.85),
                cobble=mat('cobble', 'cobble', rough=.95), glass=mat('glass', None, (.12, .16, .2), .2), pole=mat('pole', None, (.25, .18, .1), .8),
                cloth=mat('owner_cloth', None, (.18, .42, .9), .7), col=mat('column', None, (.93, .9, .82), .6))

def export(ob, name):
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    # blender z-up -> glTF y-up handled by exporter
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_yup=True, export_apply=True, export_image_format='JPEG', export_jpeg_quality=90)

