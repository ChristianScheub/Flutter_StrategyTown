"""Small shared kit of the strategic buildings (build_strategic.py) and the map marks (build_marks.py).

All surfaces come from ONE material ('atlas': 16 weathered, muted materials of 128 px in a 512 px colour atlas and a
256 px normal atlas), so a model has at most two parts: atlas and `owner_cloth`. That keeps draw calls and graphics
memory low. Every face gets its own cut of its material's cell, at about 400 px per tile unit."""
import math, random
import numpy as np
from PIL import Image
from modelkit import *
from mathutils import Matrix

CELL, PAD, DENSITY = 128, 6, 400.0
NAMES = ['concrete', 'concrete_d', 'gravel', 'stone', 'brick', 'planks', 'shingle', 'sheet',
         'paint', 'metal', 'iron', 'olive', 'rust', 'canvas', 'bronze', 'glass']
SMOOTH = {'paint', 'metal', 'iron', 'rust'}

def _grain(seed, base, amp=.16, fine=.08, cells=8):
    f = fbm(CELL, seed, cells, 4); g = noise(CELL, 64, seed + 9)
    img = col(base)[None, None] * (1 - amp / 2 + amp * f)[..., None] * (1 - fine / 2 + fine * g)[..., None]
    return img, .5 + .25 * f + .15 * g

def _lines(img, h, n, axis, width, dark, depth=.3):
    t = (np.mgrid[0:CELL, 0:CELL][axis].astype(np.float32) / CELL * n) % 1
    m = np.clip(1 - np.minimum(t, 1 - t) / width, 0, 1)
    return img * (1 - dark * m)[..., None], h - depth * m

def _courses(img, h, rows, per_row, dark, seed, depth=.35):
    ys, xs = np.mgrid[0:CELL, 0:CELL].astype(np.float32) / CELL
    ri = np.floor(ys * rows).astype(int)
    x = xs * per_row + (ri % 2) * .5
    bi = np.floor(x).astype(int) % per_row
    tint = .86 + .28 * ((np.sin((ri * 37 + bi * 11 + seed) * 12.9898) * 43758.5453) % 1)
    fx, fy = x % 1, (ys * rows) % 1
    d = np.minimum(np.minimum(fx, 1 - fx) / per_row, np.minimum(fy, 1 - fy) / rows)
    m = np.clip(1 - d / .012, 0, 1)
    return img * (tint * (1 - dark * m))[..., None], h - depth * m + .1 * tint

def _cell(name, i):
    seed = 300 + i * 17
    base = dict(concrete=0x9C988E, concrete_d=0x6F6C66, gravel=0x857B69, stone=0x8E887C, brick=0x7E5243, planks=0x6B5540,
                shingle=0x4C4642, sheet=0x767B7C, paint=0xB9B7AE, metal=0x7E8386, iron=0x3D3F41, olive=0x626448,
                rust=0x57423A, canvas=0x8C7D62, bronze=0x6E5A38, glass=0x2A343C)[name]
    img, h = _grain(seed, base)
    if name == 'concrete': img, h = _lines(img, h, 1, 0, .02, .14); img, h = _lines(img, h, 1, 1, .02, .14)
    elif name == 'gravel':
        s = noise(CELL, 72, seed + 3); img = img * (1 + (s - .5) * .11)[..., None]; h = .5 + (s - .5) * .25
    elif name == 'stone': img, h = _courses(img, h, 4, 3, .42, seed)
    elif name == 'brick': img, h = _courses(img, h, 9, 4, .28, seed)
    elif name == 'planks':
        img, h = _courses(img, h, 1, 7, .5, seed)
        img = img * (.9 + .2 * noise(CELL, 24, seed + 1)[:1, :].repeat(CELL, 0))[..., None]
    elif name == 'shingle': img, h = _courses(img, h, 8, 6, .45, seed)
    elif name == 'sheet':
        x = np.mgrid[0:CELL, 0:CELL][1].astype(np.float32) / CELL
        w = np.sin(x * 2 * math.pi * 12); img = img * (.92 + .1 * w)[..., None]; h = .5 + .4 * w
    elif name == 'paint':
        streak = noise(CELL, 20, seed + 5)[:1, :].repeat(CELL, 0); img = img * (.93 + .1 * streak)[..., None]
    elif name == 'olive': img, h = _lines(img, h, 2, 0, .015, .18)
    elif name == 'rust':
        s = np.clip((fbm(CELL, seed + 2, 6, 3) - .5) * 2, 0, 1)[..., None] * .6
        img = col(base)[None, None] * (1 - s) + col(0x2C2927)[None, None] * s
    elif name == 'canvas': img, h = _lines(img, h, 16, 0, .2, .08, .1)
    elif name == 'glass': img, h = _lines(img, h, 1, 1, .03, .2)
    if name in SMOOTH:
        # Painted and bare metal is smooth: hardly any tone noise and no relief (a grain here reads as crumpled).
        if name != 'rust':
            f = fbm(CELL, seed, 3, 2)
            img = col(base)[None, None] * (.97 + .06 * f)[..., None]
        h = np.full((CELL, CELL), .5, np.float32)
    return np.clip(img, 0, 1), h

def textures():
    colour = np.zeros((CELL * 4, CELL * 4, 3), np.float32)
    height = np.zeros((CELL * 4, CELL * 4), np.float32)
    for i, n in enumerate(NAMES):
        y, x = i // 4 * CELL, i % 4 * CELL
        colour[y:y + CELL, x:x + CELL], height[y:y + CELL, x:x + CELL] = _cell(n, i)
    Image.fromarray((colour * 255).astype(np.uint8)).save(f'{TEX}/atlas_c.png')
    Image.fromarray(normal_from_height(height, 1.1)).resize((256, 256), Image.BILINEAR).save(f'{TEX}/atlas_n.png')

_offsets = random.Random(5)
def begin(name):
    reset(); MATS.clear(); _offsets.seed(5)
    return Mesh(name)

def paint(M, faces, c):
    """gives [faces] the material [c] of the atlas, or 'owner' for the owner colour"""
    bm = M.bm; bm.normal_update()
    faces = [f for f in faces if f.is_valid]
    if c == 'owner':
        tag(M, faces, mat('owner_cloth', None, (.18, .42, .9), .7))
        return faces
    mi = M.mi(mat('atlas', 'atlas', rough=.85))
    i = NAMES.index(c)
    x0, y0, inner = i % 4 * CELL + PAD, i // 4 * CELL + PAD, CELL - 2 * PAD
    uv = bm.loops.layers.uv.verify()
    for f in faces:
        f.material_index = mi
        n = f.normal
        t1 = n.cross(Vector((0, 0, 1)))
        if t1.length < .05: t1 = Vector((1, 0, 0))
        t1.normalize(); t2 = n.cross(t1).normalized()
        pts = [(l.vert.co.dot(t1), -l.vert.co.dot(t2)) for l in f.loops]
        lo = [min(p[k] for p in pts) for k in (0, 1)]
        size = [max(p[k] for p in pts) - lo[k] for k in (0, 1)]
        scale = [min(DENSITY, inner / max(s, 1e-5)) for s in size]
        off = [_offsets.random() * (inner - size[k] * scale[k]) for k in (0, 1)]
        if c in SMOOTH:  # every face from the middle of the cell, so a rounded surface shows no patchwork
            off = [(inner - size[k] * scale[k]) / 2 for k in (0, 1)]
        for l, p in zip(f.loops, pts):
            px = x0 + off[0] + (p[0] - lo[0]) * scale[0]
            py = y0 + off[1] + (p[1] - lo[1]) * scale[1]
            l[uv].uv = (px / (CELL * 4), 1 - py / (CELL * 4))
    return faces

def block(M, c, s, col_, bevel=.006, rot=0.0, tilt=0.0):
    """box with centre c and size s; rot turns it about the vertical axis, tilt about its own x axis first"""
    bm = M.bm
    before = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res['verts']
    T = Matrix.Translation(c) @ Matrix.Rotation(rot, 4, 'Z') @ Matrix.Rotation(tilt, 4, 'X')
    for v in verts:
        v.co.x *= s[0]; v.co.y *= s[1]; v.co.z *= s[2]
    if bevel and min(s) > 2.5 * bevel:
        bmesh.ops.bevel(bm, geom=list({e for v in verts for e in v.link_edges}), offset=bevel, segments=1, affect='EDGES')
    faces = [f for f in bm.faces if f not in before]
    for v in {v for f in faces for v in f.verts}:
        v.co = T @ v.co
    return paint(M, faces, col_)

def lathe(M, prof, col_, seg=12, at=(0, 0, 0), axis=None, cap_bottom=False, cap_top=True, phase=0.0):
    """surface of revolution; prof = [(radius, height), ...] along [axis] (default up) starting at [at]"""
    bm = M.bm
    q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized()) if axis else None
    def P(r, i, h):
        t = 2 * math.pi * i / seg + phase
        p = Vector((r * math.cos(t), r * math.sin(t), h))
        if q: p = q @ p
        return p + Vector(at)
    rings = [[bm.verts.new(P(r, i, h)) for i in range(seg)] for r, h in prof]
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            faces.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    if cap_top: faces.append(bm.faces.new(rings[-1]))
    if cap_bottom: faces.append(bm.faces.new(rings[0][::-1]))
    paint(M, faces, col_)
    if col_ in SMOOTH and seg >= 8:
        _smooth(faces)
    return faces

def _smooth(faces):
    """smooth shading for a turned surface; edges sharper than 40 degrees stay hard"""
    for f in faces:
        f.smooth = True
    for e in {e for f in faces for e in f.edges}:
        if len(e.link_faces) != 2 or e.calc_face_angle(0) > .7:
            e.smooth = False

def rod(M, p0, p1, r, col_, seg=6, r1=None):
    d = Vector(p1) - Vector(p0)
    return lathe(M, [(r, 0), (r if r1 is None else r1, d.length)], col_, seg=seg, at=p0, axis=d, cap_bottom=True)

def cyl_(M, at, r, h, col_, seg=12):
    return lathe(M, [(r, 0), (r, h)], col_, seg=seg, at=at)

def ring(M, at, r_in, r_out, h, col_, seg=16, phase=0.0):
    """annulus block standing at [at]"""
    bm = M.bm
    def V(r, i, z):
        t = 2 * math.pi * i / seg + phase
        return bm.verts.new((at[0] + r * math.cos(t), at[1] + r * math.sin(t), at[2] + z))
    ob = [V(r_out, i, 0) for i in range(seg)]; ot = [V(r_out, i, h) for i in range(seg)]
    ib = [V(r_in, i, 0) for i in range(seg)]; it = [V(r_in, i, h) for i in range(seg)]
    fs = []
    for i in range(seg):
        j = (i + 1) % seg
        fs += [bm.faces.new([ob[i], ob[j], ot[j], ot[i]]), bm.faces.new([ib[j], ib[i], it[i], it[j]]),
               bm.faces.new([ot[i], ot[j], it[j], it[i]])]
    paint(M, fs, col_)

def quad(M, pts, col_, two_sided=True):
    bm = M.bm
    faces = [bm.faces.new([bm.verts.new(p) for p in pts])]
    if two_sided:
        n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[0])).normalized() * .002
        faces.append(bm.faces.new([bm.verts.new(Vector(p) - n) for p in pts[::-1]]))
    return paint(M, faces, col_)

def gable(M, cx, cy, z, w, d, h, roof, wall, over=.015, rot=0.0):
    """gable roof with its ridge along local x over a w x d base at height z"""
    T = Matrix.Translation((cx, cy, z)) @ Matrix.Rotation(rot, 4, 'Z')
    W, D = w / 2 + over, d / 2 + over
    P = lambda x, y, zz: T @ Vector((x, y, zz))
    for s in (-1, 1):
        quad(M, [P(-W, s * D, -.008), P(W, s * D, -.008), P(W, 0, h), P(-W, 0, h)][::-s], roof, two_sided=False)
        bm = M.bm
        tri = [P(s * w / 2, -d / 2, 0), P(s * w / 2, d / 2, 0), P(s * w / 2, 0, h - .012)]
        paint(M, [bm.faces.new([bm.verts.new(p) for p in (tri if s > 0 else tri[::-1])])], wall)

def pennant(M, x, y, z, h=.22, w=.085, ht=.05):
    """thin pole with a small owner coloured pennant"""
    rod(M, (x, y, z), (x, y, z + h), .0055, 'iron', 5)
    cols = 4
    pts = []
    for i in range(cols + 1):
        u = i / cols
        wy = y + math.sin(u * 5.0) * .012 * u
        pts.append(((x + .005 + u * w, wy, z + h - ht * .4 * u), (x + .005 + u * w, wy, z + h - ht * (1 - .4 * u))))
    for i in range(cols):
        quad(M, [pts[i][0], pts[i + 1][0], pts[i + 1][1], pts[i][1]], 'owner')

def yard(M, r=.45, col_='gravel', seed=3, h=.016):
    """the trodden ground a building stands on: a rough square of tiles with a ragged edge"""
    rnd = random.Random(seed)
    n = 4
    bm = M.bm
    def corner(i, j):
        x, y = -r + 2 * r * i / n, -r + 2 * r * j / n
        if (i in (0, n)) and (j in (0, n)): x *= .9; y *= .9
        if i in (0, n): x += rnd.uniform(-.018, .012)
        if j in (0, n): y += rnd.uniform(-.018, .012)
        return (x, y)
    g = [[corner(i, j) for j in range(n + 1)] for i in range(n + 1)]
    V = [[bm.verts.new((*g[i][j], h)) for j in range(n + 1)] for i in range(n + 1)]
    faces = [bm.faces.new([V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]]) for i in range(n) for j in range(n)]
    edge = [(i, 0) for i in range(n)] + [(n, j) for j in range(n)] + [(i, n) for i in range(n, 0, -1)] + [(0, j) for j in range(n, 0, -1)]
    low = {e: bm.verts.new((g[e[0]][e[1]][0] * 1.02, g[e[0]][e[1]][1] * 1.02, 0)) for e in edge}
    for a, b in zip(edge, edge[1:] + edge[:1]):
        faces.append(bm.faces.new([low[a], low[b], V[b[0]][b[1]], V[a[0]][a[1]]]))
    paint(M, faces, col_)

def done(M, name):
    bm = M.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(M.name); bm.to_mesh(me); bm.free()
    for m in M.mats: me.materials.append(m)
    ob = bpy.data.objects.new(M.name, me); bpy.context.scene.collection.objects.link(ob)
    export(ob, name)
