"""Shared kit of the realistic navy models (build_navy.py): one 512 px colour atlas for the whole family, a mesh
builder that maps every part into a region of it, occlusion and waterline grime baked into vertex colours, and smooth
shading with hard edges above 35 degrees. A model has two materials: 'navy_atlas' and 'owner_cloth' (a small pennant).

1 = one map tile. Blender Z-up, bow at -Y (+Z in the glb), starboard +X, waterline at z = 0.
"""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import modelkit
from modelkit import fbm, reset, MATS, export

S = 512
# regions of the atlas, in pixels: x, y (from the top), width, height
REGIONS = dict(deck=(0, 0, 512, 192), hull=(0, 192, 512, 96), paint=(0, 288, 256, 96), windows=(256, 288, 256, 32),
               nonskid=(256, 320, 128, 64), jet=(384, 320, 128, 64), dark=(0, 384, 64, 64), rust=(64, 384, 64, 64),
               wood=(128, 384, 256, 64), linen=(384, 384, 128, 128), sub=(0, 448, 256, 64), bronze=(256, 448, 128, 64))
# the flight deck's painted plan: ship coordinates covered by the 'deck' region (u runs bow to stern, v port to starboard)
DECK_Y = (-.50, .50)
DECK_X = (-.20, .17)


def deck_px(x, y):
    rx, ry, w, h = REGIONS['deck']
    return (rx + (y - DECK_Y[0]) / (DECK_Y[1] - DECK_Y[0]) * w, ry + (x - DECK_X[0]) / (DECK_X[1] - DECK_X[0]) * h)


def _noise_fill(rgb, key, seed, amp=.10, cells=10):
    x, y, w, h = REGIONS[key]
    n = fbm(S, seed, cells, 4)[y:y + h, x:x + w]
    rgb[y:y + h, x:x + w] = np.array(_c(key if key in BASE else 'paint'), np.float32) * (1 - amp + 2 * amp * n)[..., None]


BASE = dict(deck=0x56595B, hull=0x767D82, paint=0x868C8F, windows=0x5F666A, nonskid=0x55595C, jet=0x8E9498,
            dark=0x1D1F21, rust=0x5A332A, wood=0x5C4B38, linen=0xB9AD8F, sub=0x2E3437, bronze=0x6B5430)


def _c(key):
    h = BASE[key]
    return ((h >> 16) & 255, (h >> 8) & 255, h & 255)


def make_atlas(path):
    rng = np.random.default_rng(7)
    rgb = np.zeros((S, S, 3), np.float32)
    for i, key in enumerate(REGIONS):
        _noise_fill(rgb, key, 100 + i * 13, amp=.09 if key != 'linen' else .06)
    im = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im, 'RGBA')

    def streaks(key, n, color, length, width=1):
        x, y, w, h = REGIONS[key]
        for _ in range(n):
            px, py = rng.uniform(x, x + w), rng.uniform(y, y + h * .7)
            L = rng.uniform(.3, 1) * length
            d.line([(px, py), (px + rng.uniform(-1, 1), min(py + L, y + h - 1))], fill=color, width=width)

    def seams(key, sx, sy, color=(20, 22, 24, 70), stagger=True):
        x, y, w, h = REGIONS[key]
        for j, py in enumerate(range(y + sy, y + h, sy)):
            d.line([(x, py), (x + w, py)], fill=color)
        for j, py in enumerate(range(y, y + h, sy)):
            off = (j % 2) * sx // 2 if stagger else 0
            for px in range(x + off, x + w, sx):
                d.line([(px, py), (px, min(py + sy, y + h - 1))], fill=color)

    # ---- flight deck: tyre marks, stains, then the painted plan
    for _ in range(260):
        cx, cy = rng.uniform(-.15, .12), rng.uniform(-.46, .46)
        px, py = deck_px(cx, cy)
        L = rng.uniform(4, 34)
        d.line([(px, py), (px + L, py + rng.uniform(-2, 2))], fill=(14, 15, 16, int(rng.uniform(25, 80))), width=1)
    for _ in range(90):
        px, py = deck_px(rng.uniform(-.14, .12), rng.uniform(-.45, .45))
        r = rng.uniform(1, 5)
        d.ellipse([px - r, py - r * .7, px + r, py + r * .7], fill=(20, 20, 20, int(rng.uniform(20, 55))))
    seams('deck', 34, 24, (25, 27, 29, 45))
    white = (206, 208, 200, 240)

    def line(a, b, w=2, fill=white, dash=None):
        pa, pb = np.array(deck_px(*a)), np.array(deck_px(*b))
        if dash is None:
            d.line([tuple(pa), tuple(pb)], fill=fill, width=w)
            return
        L = np.linalg.norm(pb - pa)
        t = 0.0
        while t < L:
            d.line([tuple(pa + (pb - pa) * t / L), tuple(pa + (pb - pa) * min(t + dash, L) / L)], fill=fill, width=w)
            t += dash * 1.8
    # angled landing strip: runs from the stern towards the port bow
    a0, a1 = (-.012, .47), (-.125, -.07)
    for off in (-.042, .042):
        line((a0[0] + off, a0[1]), (a1[0] + off, a1[1]), 2)
    line(a0, a1, 2, dash=9)
    for k in range(4):  # arresting wires
        y = .39 - k * .035
        cx = a0[0] + (a1[0] - a0[0]) * (a0[1] - y) / (a0[1] - a1[1])
        line((cx - .042, y - .004), (cx + .042, y + .004), 1, (150, 150, 145, 190))
    for x, y0, y1 in ((-.028, -.47, -.14), (.036, -.47, -.14), (-.15, -.02, .17), (-.105, -.02, .17)):  # catapults
        line((x, y0), (x, y1), 3, (16, 17, 18, 230))
        line((x - .006, y0), (x - .006, y1), 1, (130, 130, 126, 150))
        line((x + .006, y0), (x + .006, y1), 1, (130, 130, 126, 150))
    for x, y0, y1 in ((.085, -.27, -.17), (.085, -.11, -.01), (.085, .24, .34), (-.165, .25, .35)):  # lifts
        pts = [deck_px(x, y0), deck_px(x + .058, y0), deck_px(x + .058, y1), deck_px(x, y1)]
        d.polygon(pts, fill=(92, 96, 98, 120))
        d.line(pts + [pts[0]], fill=(170, 168, 120, 190), width=1)
    line((-.07, -.485), (.07, -.485), 2)
    for x in (.072, -.06):  # safety line along the parking areas
        line((x, -.46), (x, -.16) if x < 0 else (x, .46), 1, (168, 150, 80, 170), dash=6)
    # hull number near the bow, readable from the stern
    num = Image.new('RGBA', (60, 40), (0, 0, 0, 0))
    nd = ImageDraw.Draw(num)
    nd.text((4, -2), '74', font=ImageFont.load_default(size=36), fill=white)
    num = num.rotate(90, expand=True)
    px, py = deck_px(.004, -.40)
    im.paste(num, (int(px - num.width / 2), int(py - num.height / 2)), num)

    # ---- hull side: red bottom, black boot topping, grey plating with seams, streaks, portholes
    x, y, w, h = REGIONS['hull']
    seams('hull', 26, 18)
    streaks('hull', 150, (60, 44, 34, 75), 34)
    streaks('hull', 90, (185, 188, 190, 40), 22)
    for px in range(x + 40, x + w - 40, 17):
        d.rectangle([px, y + 22, px + 3, y + 25], fill=(28, 32, 36, 210))
    d.rectangle([x, y + h - 26, x + w, y + h - 17], fill=(24, 26, 28, 255))  # boot topping at the waterline
    d.rectangle([x, y + h - 17, x + w, y + h], fill=(92, 46, 38, 255))
    streaks('hull', 40, (190, 190, 180, 40), 8)

    # ---- superstructure paint, window band, non-skid, aircraft
    seams('paint', 30, 24, (30, 34, 36, 60))
    streaks('paint', 60, (52, 44, 36, 60), 26)
    x, y, w, h = REGIONS['paint']
    for _ in range(70):
        px, py = rng.uniform(x, x + w - 6), rng.uniform(y + 4, y + h - 10)
        d.rectangle([px, py, px + 3, py + 6], fill=(40, 44, 48, 170))
    x, y, w, h = REGIONS['windows']
    for px in range(x + 2, x + w - 8, 11):
        d.rectangle([px, y + 9, px + 8, y + 22], fill=(22, 30, 38, 255))
        d.line([(px, y + 9), (px + 8, y + 9)], fill=(150, 165, 175, 200))
    seams('nonskid', 22, 22, (20, 22, 24, 60))
    seams('jet', 24, 16, (40, 44, 48, 70))
    # ---- wood planks, sail cloth, submarine casing
    seams('wood', 56, 8, (35, 24, 14, 190))
    streaks('wood', 80, (30, 20, 12, 70), 6)
    x, y, w, h = REGIONS['linen']
    for px in range(x + 10, x + w, 21):
        d.line([(px, y), (px, y + h)], fill=(110, 100, 80, 90))
    streaks('linen', 40, (120, 104, 74, 45), 40, 3)
    seams('sub', 20, 16, (8, 10, 12, 90))
    streaks('sub', 60, (96, 72, 56, 55), 24)
    streaks('rust', 30, (120, 70, 40, 90), 20)
    im.save(path)


def atlas_material():
    path = f'{modelkit.TEX}/navy_atlas_c.png'
    make_atlas(path)
    m = bpy.data.materials.new('navy_atlas'); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = .68
    if 'Specular IOR Level' in bsdf.inputs: bsdf.inputs['Specular IOR Level'].default_value = .25
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path)
    col = nt.nodes.new('ShaderNodeVertexColor'); col.layer_name = 'Color'
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1.0
    nt.links.new(t.outputs['Color'], mix.inputs['A'])
    nt.links.new(col.outputs['Color'], mix.inputs['B'])
    nt.links.new(mix.outputs['Result'], bsdf.inputs['Base Color'])
    return m


def owner_material():
    m = bpy.data.materials.new('owner_cloth'); m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Base Color'].default_value = (.12, .3, .75, 1)
    bsdf.inputs['Roughness'].default_value = .7
    m.use_backface_culling = False
    return m


class Ship:
    """collects faces with their atlas coordinates; `finish` makes the one mesh, bakes and exports"""

    def __init__(self, name):
        reset(); MATS.clear()
        self.name = name
        self.mats = [atlas_material(), owner_material()]
        self.verts, self.faces, self.uvs, self.fmat = [], [], [], []

    def v(self, p):
        self.verts.append(tuple(p))
        return len(self.verts) - 1

    def scale_since(self, mark, origin, f):
        """scales the vertices added after `mark = len(ship.verts)` about `origin`"""
        o = Vector(origin)
        for i in range(mark, len(self.verts)):
            self.verts[i] = tuple(o + (Vector(self.verts[i]) - o) * f)

    def face(self, ids, region, st=None, owner=False):
        """`st` = per-corner (s, t) in 0..1 of the region; None: planar by the face normal, about 3 units per width"""
        pts = [Vector(self.verts[i]) for i in ids]
        if st is None:
            n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
            axis = max(range(3), key=lambda k: abs(n[k]))
            i, j = [(1, 2), (0, 2), (1, 0)][axis]
            c = sum(pts, Vector()) / len(pts)
            x, y, w, h = REGIONS[region]
            du, dv = 420 / w, 420 / h
            st = [((c[i] * du * .7) % .6 + .2 + (p[i] - c[i]) * du, (c[j] * dv * .7) % .5 + .25 + (p[j] - c[j]) * dv)
                  for p in pts]
        x, y, w, h = REGIONS[region]
        uv = []
        for s, t in st:
            s = min(max(s, 0.0), 1.0); t = min(max(t, 0.0), 1.0)
            uv.append(((x + .5 + s * (w - 1)) / S, 1 - (y + .5 + (1 - t) * (h - 1)) / S))
        self.faces.append(list(ids)); self.uvs.append(uv); self.fmat.append(1 if owner else 0)

    # -------------------------------------------------- shapes
    def prism(self, outline, z0, z1, side, top=None, bottom=None, top_st=None, inset=0.0):
        """extruded polygon (x, y); `inset` chamfers the upper edge"""
        n = len(outline)
        cx = sum(p[0] for p in outline) / n; cy = sum(p[1] for p in outline) / n
        rings = [(outline, z0), (outline, z1 - inset)]
        if inset:
            rings.append(([(x - inset * np.sign(x - cx), y - inset * np.sign(y - cy)) for x, y in outline], z1))
        ids = [[self.v((x, y, z)) for x, y in o] for o, z in rings]
        for A, B in zip(ids, ids[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.face([A[i], A[j], B[j], B[i]], side)
        last = ids[-1]
        st = [top_st(self.verts[i]) for i in last] if top_st else None
        self.face(last, top or side, st)
        self.face(ids[0][::-1], bottom or side)

    def box(self, c, s, region, taper=1.0, rake=0.0, chamfer=.0025):
        cx, cy, cz = c; sx, sy, sz = s[0] / 2, s[1] / 2, s[2] / 2
        k = min(chamfer, sx * .4, sy * .4, sz * .4)

        def ring(tx, ty, dy, z):
            a, b = sx * tx, sy * ty
            return [(cx + px, cy + dy + py, z) for px, py in
                    ((-a + k, -b), (a - k, -b), (a, -b + k), (a, b - k), (a - k, b), (-a + k, b), (-a, b - k), (-a, -b + k))]
        rings = [ring(1, 1, 0, cz - sz), ring(taper, taper, rake, cz + sz - k),
                 ring(taper * (1 - k / sx), taper * (1 - k / sy), rake, cz + sz)]
        ids = [[self.v(p) for p in r] for r in rings]
        for A, B in zip(ids, ids[1:]):
            for i in range(8):
                j = (i + 1) % 8
                self.face([A[i], A[j], B[j], B[i]], region)
        self.face(ids[-1], region); self.face(ids[0][::-1], region)

    def tube(self, p0, p1, r0, r1, region, seg=6, caps=True):
        p0, p1 = Vector(p0), Vector(p1)
        a = (p1 - p0).normalized()
        h = Vector((0, 0, 1)) if abs(a.z) < .9 else Vector((1, 0, 0))
        u = a.cross(h).normalized(); w = a.cross(u).normalized()
        dirs = [u * math.cos(2 * math.pi * k / seg) + w * math.sin(2 * math.pi * k / seg) for k in range(seg)]
        A = [self.v(p0 + d * r0) for d in dirs]; B = [self.v(p1 + d * r1) for d in dirs]
        for k in range(seg):
            j = (k + 1) % seg
            self.face([A[k], A[j], B[j], B[k]], region)
        if caps:
            self.face(A[::-1], region); self.face(B, region)

    def plate(self, pts, region, st=None, owner=False):
        self.face([self.v(p) for p in pts], region, st, owner)

    def solid(self, pts, thick, region):
        """thin plate of polygon `pts` with thickness along its normal (wings, fins, antennas)"""
        P = [Vector(p) for p in pts]
        n = (P[1] - P[0]).cross(P[2] - P[0]).normalized() * thick / 2
        a = [self.v(p - n) for p in P]; b = [self.v(p + n) for p in P]
        self.face(a[::-1], region); self.face(b, region)
        for i in range(len(P)):
            j = (i + 1) % len(P)
            self.face([a[i], a[j], b[j], b[i]], region)

    # -------------------------------------------------- finish
    def finish(self, ao_dist=.05, waterline=.02):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.verts, [], self.faces)
        for m in self.mats: me.materials.append(m)
        uvl = me.uv_layers.new(name='UVMap')
        for p, uv, mi in zip(me.polygons, self.uvs, self.fmat):
            p.material_index = mi
            p.use_smooth = True
            for li, c in zip(p.loop_indices, uv):
                uvl.data[li].uv = c
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        me.set_sharp_from_angle(angle=math.radians(35))
        me.update()
        # ambient occlusion per corner (rays against the model itself and the sea), plus grime at the waterline
        bvh = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [list(p.vertices) for p in me.polygons])
        dirs = []
        for k in range(24):
            z = 1 - (k + .5) / 24; r = math.sqrt(max(0, 1 - z * z)); a = k * 2.39996
            dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
        cache = {}
        values = []
        for p in me.polygons:
            n = p.normal
            t = n.orthogonal().normalized(); b = n.cross(t)
            c = p.center
            for vi in p.vertices:
                co = me.vertices[vi].co
                key = (vi, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    o = co.lerp(c, .12) + n * .0012
                    hit = 0.0
                    for d in dirs:
                        wd = t * d.x + b * d.y + n * d.z
                        h = bvh.ray_cast(o, wd, ao_dist)
                        if h[0] is not None:
                            hit += 1 - h[3] / ao_dist
                        elif wd.z < -.05 and o.z / -wd.z < ao_dist:
                            hit += .6 * (1 - o.z / -wd.z / ao_dist)
                    ao = 1 - min(.62, hit / len(dirs) * 1.5)
                    if waterline and co.z < waterline and abs(n.z) < .9:
                        ao *= .78 + .22 * max(0, co.z) / waterline
                    cache[key] = ao
                values.append(cache[key])
        col = me.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
        for i, a in enumerate(values):
            col.data[i].color = (a, a, a, 1)
        me.color_attributes.active_color = col
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        export(ob, self.name)
