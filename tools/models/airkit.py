"""Kit for the arsenal aircraft and missiles (build_rotor.py and the other build_*.py that import it).

The look: a real subject's proportions, smooth shading with hard edges at 35 degrees, matte paint. One
material for almost everything ('airframe') with one small shared atlas (panel seams, rivets, streaks,
512 px colour and 256 px normal map) that is tinted per part with **vertex colours**; ambient occlusion,
dirt on the underside and exhaust soot are baked into the same vertex colours. Besides it only 'glass'
and the owner colour 'owner_cloth' (a narrow band or a small mark).

Model in metres (nose towards -y, z up, z = 0 on the centreline); `export` scales to tile units
(1 = one map tile) and lifts to the flying height. A part named 'propeller' / 'propeller_2' is turned by
the game about its local z axis (glTF), see rotor()."""
import math, os, sys
import numpy as np
from PIL import Image
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from modelkit import OUT, TEX, noise, fbm, normal_from_height

H = 0.4          # flying height of the centreline above the origin (tile units)


def srgb(r, g, b):
    """linear vertex colour from an sRGB triple 0..255"""
    return tuple(((c / 255) / 12.92 if c / 255 <= .04045 else (((c / 255) + .055) / 1.055) ** 2.4) for c in (r, g, b))


# muted service paints
PAINT = {
    'olive': srgb(114, 116, 96), 'olive_dark': srgb(82, 86, 72), 'grey': srgb(132, 138, 142), 'grey_dark': srgb(84, 90, 96),
    'navy_grey': srgb(96, 108, 118), 'white': srgb(196, 196, 190), 'black': srgb(34, 35, 36), 'metal': srgb(112, 110, 106),
    'steel_dark': srgb(62, 62, 62), 'rubber': srgb(26, 26, 26), 'glass': srgb(34, 46, 54), 'sensor': srgb(20, 34, 40),
    'brass': srgb(122, 102, 66), 'concrete': srgb(150, 146, 136), 'concrete_dark': srgb(104, 100, 92), 'hazard': srgb(168, 138, 40), 'hazard_dark': srgb(126, 104, 40),
    'silver': srgb(168, 170, 170), 'red_dull': srgb(128, 56, 44), 'tan': srgb(150, 138, 112), 'rust': srgb(110, 78, 58),
}


# ------------------------------------------------------------------ the shared atlas
def make_atlas(res=512, seed=5):
    """panel seams with rivet rows, faint mottling, streaks and small chips on a near white base
    (the paint colour comes from the vertex colours). Tileable."""
    base, normal = f'{TEX}/airframe_c.jpg', f'{TEX}/airframe_n.jpg'
    if os.path.exists(base) and os.path.exists(normal):
        return base, normal
    r = np.random.default_rng(seed)
    img = .90 + .13 * (fbm(res, seed, 4, 5) - .5) + .05 * (noise(res, 128, seed + 9) - .5)
    h = np.full((res, res), .5, np.float32)
    y = 0
    rows = [56, 72, 48, 80, 64, 56, 72, 64]
    for i, rh in enumerate(rows):
        x = int(r.integers(0, 40))
        cuts = []
        while x < res:
            cuts.append(x); x += int(r.integers(56, 130))
        xs = cuts + [cuts[0] + res]
        for a, b in zip(xs[:-1], xs[1:]):                        # each panel a slightly different shade
            cols = np.arange(a, b) % res
            img[y:y + rh, cols] *= 1 + float(r.uniform(-.035, .025))
        img[y % res, :] *= .55; h[y % res, :] = .1
        for c in cuts:
            img[y:y + rh, c % res] *= .57; h[y:y + rh, c % res] = .1
            for yy in range(y + 6, y + rh - 3, 10):              # rivets along the seams
                img[yy % res, (c + 4) % res] *= .78; h[yy % res, (c + 4) % res] = .9
        for xx in range(3, res, 11):
            img[(y + 4) % res, xx] *= .8; h[(y + 4) % res, xx] = .9
        y += rh
    ys, xs_ = np.mgrid[0:res, 0:res]
    for _ in range(70):                                          # streaks running aft
        cx, cy, ln, wd = r.integers(0, res), r.integers(0, res), r.integers(20, 90), r.integers(1, 4)
        k = ((ys - cy) % res < ln)
        k &= ((xs_ - cx) % res < wd)
        fade = 1 - ((ys - cy) % res) / ln
        img = img * np.where(k, 1 - .24 * fade, 1)
    for _ in range(260):                                         # chips
        cx, cy = int(r.integers(0, res)), int(r.integers(0, res))
        img[cy, cx] = min(1.0, img[cy, cx] * 1.14); img[cy, (cx + 1) % res] *= .72
    img = np.clip(img, 0, 1)
    rgb = np.stack([img, img * .995, img * .975], -1)
    Image.fromarray((rgb * 255).astype(np.uint8)).save(base, quality=88)
    n = normal_from_height(np.asarray(Image.fromarray((h * 255).astype(np.uint8)).resize((256, 256), Image.LANCZOS),
                                      np.float32) / 255, .3)
    Image.fromarray(n).save(normal, quality=88)
    return base, normal


# ------------------------------------------------------------------ materials
MATS = {}


def material(kind):
    name = {'paint': 'airframe', 'glass': 'glass', 'owner': 'owner_cloth'}[kind]
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = {'paint': .62, 'glass': .14, 'owner': .65}[kind]
    if 'Specular IOR Level' in bsdf.inputs: bsdf.inputs['Specular IOR Level'].default_value = .3
    col = nt.nodes.new('ShaderNodeVertexColor'); col.layer_name = 'Col'
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1.0
    nt.links.new(col.outputs['Color'], mix.inputs[7])
    if kind == 'paint':
        base, normal = make_atlas()
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(base)
        nt.links.new(t.outputs['Color'], mix.inputs[6])
        n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(normal)
        n.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 1.0
        nt.links.new(n.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    else:
        mix.inputs[6].default_value = (1, 1, 1, 1) if kind == 'glass' else (.18, .42, .9, 1)
    nt.links.new(mix.outputs[2], bsdf.inputs['Base Color'])
    MATS[name] = m
    return m


# ------------------------------------------------------------------ mesh
class Part:
    """one glTF node. Geometry is added in metres; every face knows its paint colour and material."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name = name; self.origin = Vector(origin); self.bm = bmesh.new(); self.mats = []
        self.col = self.bm.loops.layers.float_color.new('Col')
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.glass = self.bm.faces.layers.int.new('glass')

    def face(self, verts, paint, kind='paint'):
        f = self.bm.faces.new(verts)
        m = material('owner' if kind == 'owner' else 'paint')
        if m not in self.mats: self.mats.append(m)
        f.material_index = self.mats.index(m)
        c = (1, 1, 1) if kind == 'owner' else PAINT[paint]
        f[self.glass] = 1 if kind == 'glass' else 0
        for l in f.loops:
            l[self.col] = (*c, 1)
        return f

    def loft(self, rings, paint, kind='paint', cap0=True, cap1=True):
        """surface through closed rings (same point count)"""
        vs = [[self.bm.verts.new(Vector(p) - self.origin) for p in ring] for ring in rings]
        n = len(rings[0])
        for a, b in zip(vs[:-1], vs[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.face([a[i], a[j], b[j], b[i]], paint, kind)
        if cap0: self.face(vs[0][::-1], paint, kind)
        if cap1: self.face(vs[-1], paint, kind)

    # -------- shapes
    def hull(self, st, paint, x=0.0, n=16, kind='paint', **kw):
        """body along y: stations (y, half width, z top, z bottom[, squareness]) with superellipse
        cross-sections (squareness 2 = ellipse, 4 = rounded box)"""
        rings = []
        for s in st:
            y, w, zt, zb = s[:4]; e = s[4] if len(s) > 4 else 2.6
            zc = (zt + zb) / 2; hh = (zt - zb) / 2
            ring = []
            for i in range(n):
                a = 2 * math.pi * i / n
                ca, sa = math.cos(a), math.sin(a)
                ring.append((x + w * math.copysign(abs(ca) ** (2 / e), ca), y, zc + hh * math.copysign(abs(sa) ** (2 / e), sa)))
            rings.append(ring)
        self.loft(rings, paint, kind, **kw)

    def rod(self, p0, p1, r, paint, n=5, r1=None, kind='paint'):
        p0 = Vector(p0); p1 = Vector(p1); d = (p1 - p0).normalized()
        ref = Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))
        a = d.cross(ref).normalized(); b = d.cross(a).normalized()
        r1 = r if r1 is None else r1
        ring = lambda p, rr: [p + (a * math.cos(2 * math.pi * i / n) + b * math.sin(2 * math.pi * i / n)) * rr for i in range(n)]
        cap = max(r, r1) >= .07                 # thin rods have no visible ends
        self.loft([ring(p0, r), ring(p1, r1)], paint, kind, cap, cap)

    def turned(self, profile, center, paint, axis='z', n=10, kind='paint'):
        """body of revolution: profile [(offset along the axis, radius)]"""
        c = Vector(center)
        ax = {'x': Vector((1, 0, 0)), 'y': Vector((0, 1, 0)), 'z': Vector((0, 0, 1))}[axis]
        a = Vector((0, 1, 0)) if axis == 'x' else Vector((1, 0, 0))
        b = ax.cross(a)
        rings = [[c + ax * o + (a * math.cos(2 * math.pi * i / n) + b * math.sin(2 * math.pi * i / n)) * r for i in range(n)]
                 for o, r in profile]
        self.loft(rings, paint, kind)

    def foil(self, stations, paint, up=(0, 0, 1), n=5, kind='paint'):
        """aerofoil surface (wing, fin, blade) through stations (x, y leading edge, z, chord, thickness)"""
        def shape(t):
            return (0.2969 * math.sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t ** 3 - 0.1015 * t ** 4) / 0.1
        ts = [(1 - math.cos(math.pi * i / n)) / 2 for i in range(n + 1)]
        prof = [(t, shape(t)) for t in ts] + [(t, -shape(t)) for t in reversed(ts)][1:-1]
        u = Vector(up)
        self.loft([[Vector((x, y, z)) + Vector((0, chord * t, 0)) + u * (v * th / 2) for t, v in prof]
                   for x, y, z, chord, th in stations], paint, kind)

    def box(self, c, s, paint, bevel=.03, rot=None, kind='paint'):
        """bevelled box, centre c, size s (metres); rot = a mathutils rotation matrix"""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            v.co.x *= s[0]; v.co.y *= s[1]; v.co.z *= s[2]
        if bevel:
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=min(bevel, min(s) * .3), segments=1, affect='EDGES')
        for v in tmp.verts:
            if rot: v.co = rot @ v.co
            v.co += Vector(c) - self.origin
        vmap = {v: self.bm.verts.new(v.co) for v in tmp.verts}
        for f in tmp.faces:
            self.face([vmap[v] for v in f.verts], paint, kind)
        tmp.free()


# ------------------------------------------------------------------ baking and export
def _uvs(part, per_metre):
    """box projection: the atlas covers 1/per_metre metres"""
    lay = part.uv
    for f in part.bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        if f[part.glass]:                       # a plain texel: no seams on glass
            for l in f.loops:
                l[lay].uv = (.0605, .9395)
            continue
        for l in f.loops:
            p = l.vert.co + part.origin
            u, v = ((p.y, p.z), (p.x, p.y), (p.x, p.z))[ax]
            l[lay].uv = (u * per_metre + ax * .31, v * per_metre + ax * .17)


def _hemi(n=28):
    pts = []
    for i in range(n):
        r = math.sqrt((i + .5) / n); a = i * 2.39996
        pts.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0, 1 - r * r))))
    return pts


def _bake(parts, soot, ao_dist):
    """ambient occlusion, underside dirt and exhaust soot multiplied into the vertex colours"""
    verts, polys = [], []
    for p in parts:
        if p.name.startswith('propeller'):      # turning parts do not shadow the body
            continue
        base = len(verts)
        p.bm.verts.index_update()
        verts += [v.co + p.origin for v in p.bm.verts]
        polys += [[base + v.index for v in f.verts] for f in p.bm.faces]
    tree = BVHTree.FromPolygons(verts, polys)
    rays = _hemi()
    zs = [v.z for v in verts]; zmin, zmax = min(zs), max(zs)
    for p in parts:
        cache = {}
        for f in p.bm.faces:
            n = f.normal.copy()
            mid = f.calc_center_median()
            t = n.orthogonal().normalized(); b = n.cross(t)
            for l in f.loops:
                key = (l.vert, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                k = cache.get(key)
                if k is None:
                    # start a little towards the face middle, so corners do not see their own neighbour
                    co = l.vert.co.lerp(mid, .12) + p.origin
                    o = co + n * .012
                    occ = 0.0
                    for x, y, z in rays:
                        hit = tree.ray_cast(o, t * x + b * y + n * z, ao_dist)
                        if hit[0] is not None:
                            occ += 1 - .6 * hit[3] / ao_dist
                    k = 1 - .68 * occ / len(rays)
                    k *= .84 + .16 * (co.z - zmin) / (zmax - zmin + 1e-6)        # dirt towards the ground side
                    k *= 1 - .12 * max(0.0, -n.z)
                    if f[p.glass]:                      # sky reflection on the glazing
                        k *= 1.0 + 1.1 * max(0.0, n.z) ** 2
                    for sp, rad in soot:
                        d = (co - Vector(sp)).length
                        if d < rad:
                            k *= .2 + .8 * (d / rad)
                    cache[key] = k
                c = l[p.col]
                l[p.col] = (c[0] * k, c[1] * k, c[2] * k, 1)


def build(name, parts, scale, soot=(), ao_dist=1.2, rotations=None, lift=H):
    """bakes and exports the parts as <OUT>/<name>.glb; parts in metres, scaled by `scale` to tile units"""
    for p in parts:
        bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
        p.bm.normal_update()
        _uvs(p, .16)
    _bake(parts, soot, ao_dist)
    objs = []
    tris = 0
    for p in parts:
        bmesh.ops.scale(p.bm, vec=(scale,) * 3, verts=p.bm.verts)
        me = bpy.data.meshes.new(p.name); p.bm.to_mesh(me); p.bm.free()
        for m in p.mats: me.materials.append(m)
        for poly in me.polygons: poly.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(35))
        floats = me.color_attributes['Col']                     # 8 bit is enough and much smaller
        values = [tuple(d.color) for d in floats.data]
        me.color_attributes.remove(floats)
        small = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER')
        for d, v in zip(small.data, values):
            d.color = v
        me.color_attributes.active_color = small
        ob = bpy.data.objects.new(p.name, me); bpy.context.scene.collection.objects.link(ob)
        ob.location = p.origin * scale + Vector((0, 0, lift))
        if rotations and p.name in rotations:
            ob.rotation_euler = rotations[p.name][0]
        objs.append(ob)
        tris += sum(len(q.vertices) - 2 for q in me.polygons)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs: ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=False, export_image_format='AUTO', export_vertex_color='NAME', export_vertex_color_name='Col',
                              export_all_vertex_colors=False)
    size = os.path.getsize(f'{OUT}/{name}.glb')
    print(f'{name}: triangles {tris}, materials {len(MATS)}, nodes {[o.name for o in objs]}, {size // 1024} KB (with atlas)')


def build_all(builders):
    """builders: {file name: function}. Names after the out dir pick models."""
    args = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name, fn in builders.items():
        if args and name not in args:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        MATS.clear()
        fn()


# ------------------------------------------------------------------ rotors
def rotor(name, hub, radius, blades, chord, axis='up', phase=0.0, droop=.02):
    """a turning rotor as its own part. The mesh is made in the local x-z plane (glTF local x-y), the
    node is turned so that the local shaft points up (main rotor) or along x (tail rotor).
    Returns (part, rotation)."""
    p = Part(name, origin=hub)
    hub = Vector(hub)
    for k in range(blades):
        a = phase + 2 * math.pi * k / blades
        d = Vector((math.sin(a), 0, math.cos(a))); c = Vector((math.cos(a), 0, -math.sin(a)))
        rings = []
        for s, w, th, pt in ((.06, .35, .05, 'metal'), (.16, .5, .06, 'metal'), (.20, 1.0, .05, 'black'),
                             (.93, 1.0, .035, 'black'), (1.0, .55, .02, 'black')):
            o = hub + d * (radius * s) + Vector((0, droop * radius * s * s * (1 if axis == 'up' else 0), 0))
            sweep = c * (chord * .35 if s == 1.0 else 0)
            h = c * (chord * w / 2); t = Vector((0, th / 2, 0))
            rings.append([o - h - sweep, o - h * .4 + t - sweep, o + h * .5 + t * .6 - sweep, o + h - sweep,
                          o + h * .5 - t * .5 - sweep, o - h * .4 - t - sweep])
        if axis == 'up':
            p.loft(rings[:3], 'metal')
            p.loft(rings[2:], 'black')
        else:                                   # tail rotor: one full-width blade out of the hub
            sq = lambda s: [hub + d * (radius * s) - c * chord * .5, hub + d * (radius * s) + Vector((0, chord * .09, 0)),
                            hub + d * (radius * s) + c * chord * .5, hub + d * (radius * s) - Vector((0, chord * .09, 0))]
            p.loft([sq(.04), sq(1.0)], 'black')
        if axis == 'up':
            p.rod(hub + d * (radius * .05) + c * chord * .28, hub + d * (radius * .19) + c * chord * .28, chord * .06, 'steel_dark', 6)
    # hub
    p.turned([(-chord * .5, chord * .5), (-chord * .18, chord * .75), (chord * .18, chord * .75), (chord * .5, chord * .35)],
             hub, 'steel_dark', axis='y', n=12)
    rot = (-math.pi / 2, 0, 0) if axis == 'up' else (0, 0, math.pi / 2)
    return p, (rot,)
