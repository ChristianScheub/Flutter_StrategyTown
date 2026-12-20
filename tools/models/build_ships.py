"""Draft ship models (package C8): fishing boat, scout boat, galleon, warship, cruiser, flak cruiser,
minelayer and minesweeper. Run: python3 build_ships.py -- <out dir>

Units: 1 = one map tile. Blender is Z-up; the glTF export maps the bow (-Y here) to +Z, so the
ships face +z in the glb. Keel at z = -0.02, waterline at z = 0. Hulls are lofted from stations
along the length (Hull.stations) with a cross-section per station; sails and flags use the
material 'owner_cloth' for the owner colour stripe.
"""
import math
from modelkit import *  # kit: reset, MATS, mat, save, col, fbm, R, TEX, Mesh, box, export
import bpy, bmesh
from mathutils import Vector


# ------------------------------------------------------------------ textures (own set, not the kit's)
def tex_planks(name, base, seed, rows=20):
    """horizontal planks (rows run along texture x = ship length), butt joints, grain"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    row = np.floor(ys * rows).astype(int)
    fy = (ys * rows) % 1
    tint = .8 + .3 * ((np.sin(row * 12.9898 + seed) * 43758.5453) % 1)
    jo = ((np.sin(row * 78.233 + seed) * 43758.5453) % 1).astype(np.float32)
    fx = (xs * 2 + jo) % 1
    seam = np.clip(1 - np.minimum(fy, 1 - fy) / .07, 0, 1)
    joint = np.clip(1 - np.minimum(fx, 1 - fx) / .012, 0, 1)
    grain = fbm(R, seed, 5, 4)
    fib = .5 + .5 * np.sin((ys * 300 + grain * 8) * 2 * np.pi)
    img = col(base)[None, None, :] * (tint * (.82 + .3 * grain) * (.92 + .12 * fib))[..., None]
    img = img * (1 - seam[..., None] * .55) * (1 - joint[..., None] * .45)
    h = .6 - seam * .5 - joint * .3 + .08 * fib
    save(name, np.clip(img, 0, 1), h, .6)


def tex_steel(name, base, seed):
    """riveted steel plates with rivet heads"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    rows = 10
    row = np.floor(ys * rows).astype(int)
    px = (xs * 6 + (row % 2) * .5) % 1
    py = (ys * rows) % 1
    seam = np.maximum(np.clip(1 - np.minimum(px, 1 - px) / .02, 0, 1),
                      np.clip(1 - np.minimum(py, 1 - py) / .025, 0, 1))
    rivet = np.zeros((R, R), np.float32)
    for cx, cy in ((.14, .3), (.14, .7), (.86, .3), (.86, .7)):
        rivet += np.clip(1 - np.hypot(px - cx, py - cy) / .035, 0, 1)
    grain = fbm(R, seed, 8)
    img = col(base)[None, None, :] * (.85 + .3 * grain)[..., None]
    img = img * (1 - seam[..., None] * .45) + rivet[..., None] * .15
    h = .55 - seam * .5 + rivet * .4 + .05 * grain
    save(name, np.clip(img, 0, 1), h, .5)


def tex_canvas(name, seed):
    """sail cloth: fine weave and slight unevenness"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    w = np.sin(xs * 2 * np.pi * 24) * np.sin(ys * 2 * np.pi * 24)
    g = fbm(R, seed, 6, 3)
    img = col(0xE9E0C8)[None, None, :] * (.94 + .03 * w + .2 * (g - .5))[..., None]
    save(name, np.clip(img, 0, 1), .5 + .06 * w, .3)


def make_ship_textures():
    tex_planks('planks_light', 0x9C7A4E, 31)
    tex_planks('planks_dark', 0x4A3A2C, 37)
    tex_steel('steel', 0x7E868D, 43)
    tex_steel('steel_dark', 0x4C5257, 47)
    tex_canvas('canvas', 53)


# ------------------------------------------------------------------ materials
def ship_mats():
    def cloth(name, tex=None, color=(1, 1, 1), rough=.8):
        m = mat(name, tex, color, rough)
        m.use_backface_culling = False  # sails, flags and nets are seen from both sides
        return m
    return dict(
        hull_wood=mat('hull_wood', 'planks_light', rough=.85),
        hull_dark=mat('hull_dark', 'planks_dark', rough=.85),
        deck=mat('deck', 'planks_light', rough=.9),
        hull_steel=mat('hull_steel', 'steel', rough=.5),
        steel=mat('steel', 'steel', rough=.5),
        antifoul=mat('antifoul', None, (.42, .18, .12), .7),
        paint=mat('paint_grey', None, (.62, .66, .68), .55),
        dark=mat('dark', None, (.09, .09, .1), .5),
        gun=mat('gun', None, (.2, .2, .22), .4),
        gold=mat('gold', None, (.8, .62, .2), .35),
        pole=mat('pole', None, (.3, .2, .12), .8),
        rope=mat('rope', None, (.35, .28, .18), .9),
        red=mat('red_band', None, (.55, .1, .08), .6),
        buoy=mat('buoy', None, (.9, .45, .1), .6),
        net=cloth('net', None, (.72, .64, .46), .9),
        canvas=cloth('canvas', 'canvas', rough=.9),
        owner=cloth('owner_cloth', None, (.18, .42, .9), .7),
    )


def begin(name):
    reset(); MATS.clear()
    return Mesh(name), ship_mats()


def finish_ship(M, smooth=()):
    """Builds the object; polygons whose material is in `smooth` get smooth shading (the hulls)."""
    bm = M.bm
    # centre the hull footprint on the origin (bowsprit or ram may stick out to one side)
    ys = [v.co.y for v in bm.verts]
    shift = (min(ys) + max(ys)) / 2
    for v in bm.verts: v.co.y -= shift
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(M.name); bm.to_mesh(me); bm.free()
    for m in M.mats: me.materials.append(m)
    ob = bpy.data.objects.new(M.name, me); bpy.context.scene.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth = me.materials[p.material_index].name in smooth
    return ob


# ------------------------------------------------------------------ uv functions (world units)
def uv_side(p): return (p.y, p.z)
def uv_deck(p): return (p.y, p.x)
def uv_cloth(p): return (p.x * 2, p.z * 2)


# ------------------------------------------------------------------ mesh helpers
def face(M, vs, m, uvfn=None):
    try:
        f = M.bm.faces.new(vs)
    except ValueError:  # the same face twice
        return None
    f.material_index = M.mi(m)
    if uvfn:
        layer = M.bm.loops.layers.uv.verify()
        for l in f.loops: l[layer].uv = uvfn(l.vert.co)
    return f


def centroid(vs):
    return sum((v.co for v in vs), Vector((0, 0, 0))) / len(vs)


def rod(M, p0, p1, r0, r1, m, seg=8):
    """closed tube from p0 (radius r0) to p1 (radius r1); any direction"""
    bm = M.bm
    p0 = Vector(p0); p1 = Vector(p1)
    a = (p1 - p0).normalized()
    h = Vector((0, 0, 1)) if abs(a.z) < .9 else Vector((1, 0, 0))
    u = a.cross(h).normalized(); v = a.cross(u).normalized()
    A, B = [], []
    for k in range(seg):
        t = 2 * math.pi * k / seg
        d = u * math.cos(t) + v * math.sin(t)
        A.append(bm.verts.new(tuple(p0 + d * r0)))
        B.append(bm.verts.new(tuple(p1 + d * r1)))
    for k in range(seg):
        k2 = (k + 1) % seg
        face(M, [A[k], A[k2], B[k2], B[k]], m)
    c0 = bm.verts.new(tuple(p0)); c1 = bm.verts.new(tuple(p1))
    for k in range(seg):
        k2 = (k + 1) % seg
        face(M, [c0, A[k2], A[k]], m)
        face(M, [c1, B[k], B[k2]], m)


def grid(M, origin, U, V, nu, nv, bdir, bulge, mat_for, uvfn=None):
    """rectangular cloth: origin + U*i/nu + V*j/nv, bulging along bdir (sine profile).
    mat_for(v_fraction) picks the material of each row (owner stripe or canvas)."""
    bm = M.bm
    origin = Vector(origin); U = Vector(U); V = Vector(V); bdir = Vector(bdir)
    P = {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            p = origin + U * (i / nu) + V * (j / nv) + bdir * (bulge * math.sin(math.pi * i / nu) * math.sin(math.pi * j / nv))
            P[i, j] = bm.verts.new(tuple(p))
    for i in range(nu):
        for j in range(nv):
            face(M, [P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]], mat_for((j + .5) / nv), uvfn)


def tri_sail(M, A, B, C, n, nrm, bulge, mat_for, uvfn=None):
    """triangular sail with corners A, B, C; billows along nrm; mat_for(fraction along C-A) picks the stripe"""
    bm = M.bm
    A = Vector(A); B = Vector(B); C = Vector(C); nrm = Vector(nrm).normalized()
    P = {}
    for i in range(n + 1):
        for j in range(n + 1 - i):
            a = 1 - (i + j) / n; b = i / n; c = j / n
            P[i, j] = bm.verts.new(tuple(A * a + B * b + C * c + nrm * (bulge * 27 * a * b * c)))
    for i in range(n):
        for j in range(n - i):
            face(M, [P[i, j], P[i + 1, j], P[i, j + 1]], mat_for((3 * j + 1) / (3 * n)), uvfn)
            if i + j < n - 1:
                face(M, [P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]], mat_for((3 * j + 2) / (3 * n)), uvfn)


def stripe(m, lo=.3, hi=.5):
    """sail material by height: owner colour band between lo and hi, canvas elsewhere"""
    return lambda f: m['owner'] if lo <= f <= hi else m['canvas']


def square_sail(M, m, y, zb, zt, hw, band=(.3, .5), bulge=.018):
    grid(M, (-hw, y, zb), (2 * hw, 0, 0), (0, 0, zt - zb), 6, 4, (0, -1, 0), bulge, stripe(m, *band), uv_cloth)
    rod(M, (-hw - .012, y, zb), (hw + .012, y, zb), .005, .005, m['pole'], 6)
    rod(M, (-hw - .012, y, zt), (hw + .012, y, zt), .005, .005, m['pole'], 6)


def mast(M, m, y, z0, z1, r=.012, mat_key='pole'):
    rod(M, (0, y, z0), (0, y, z1), r, r * .6, m[mat_key], 8)


def pennant(M, m, y, z_top, length=.07, h=.05):
    """owner-colour flag streaming from the top of a mast towards +x"""
    grid(M, (0, y, z_top), (length, 0, 0), (0, 0, -h), 3, 2, (0, 1, 0), .006, lambda f: m['owner'], uv_cloth)


def stay(M, m, p0, p1):
    rod(M, p0, p1, .0022, .0022, m['rope'], 4)


# ------------------------------------------------------------------ hull
def section(w, z0, z1, n=5):
    """cross-section ring from the port deck edge, down past the keel, up to the starboard deck edge"""
    half = [(w * (k / n) ** .8, z0 + (z1 - z0) * (k / n) ** 2.0) for k in range(n + 1)]
    return [(-x, z) for x, z in reversed(half[1:])] + [half[0]] + [(x, z) for x, z in half[1:]]


class Hull:
    """length L along y (bow at -L/2), beam B, deck height hd at midships, sheer and keel lift at the ends"""

    def __init__(self, L, B, hd, sheer=.03, keel=.10, wexp=.45):
        self.L, self.B, self.hd, self.sheer, self.keel, self.wexp = L, B, hd, sheer, keel, wexp

    def s_of(self, y): return (y + self.L / 2) / self.L
    def w(self, s): return max(self.B / 2 * math.sin(math.pi * s) ** self.wexp, .004)
    def z0(self, s): return -.02 + self.keel * abs(2 * s - 1) ** 4
    def z1(self, s): return self.hd + self.sheer * (2 * s - 1) ** 2
    def deck_at(self, y): return self.z1(self.s_of(y))
    def half_at(self, y): return self.w(self.s_of(y))

    def side_x(self, y, z):
        """x of the hull skin at height z (for ports and guns)"""
        s = self.s_of(y); z0 = self.z0(s); z1 = self.z1(s)
        t = math.sqrt(max(0, min(1, (z - z0) / (z1 - z0))))
        return self.w(s) * t ** .8

    def stations(self, N=30):
        out = []
        for i in range(N + 1):
            s = i / N
            out.append((-self.L / 2 + s * self.L, self.w(s), self.z0(s), self.z1(s)))
        return out


def loft(M, stations, pick, uvfn, n=5):
    """outer skin through the stations; pick(centroid) gives the material; returns the rings (shared verts)"""
    bm = M.bm
    rings = []
    for (y, w, z0, z1) in stations:
        rings.append([bm.verts.new((x, y, z)) for x, z in section(w, z0, z1, n)])
    for A, B in zip(rings, rings[1:]):
        for j in range(len(A) - 1):
            quad = [A[j], A[j + 1], B[j + 1], B[j]]
            face(M, quad, pick(centroid(quad)), uvfn)
    for ring in (rings[0], rings[-1]):  # bow and stern caps
        ctr = bm.verts.new((0, ring[0].co.y, sum(v.co.z for v in ring) / len(ring)))
        for j in range(len(ring) - 1):
            tri = [ctr, ring[j], ring[j + 1]]
            face(M, tri, pick(centroid(tri)), uvfn)
    return rings


def deck(M, rings, m, uvfn=uv_deck):
    for a, b in zip(rings, rings[1:]):
        face(M, [a[0], a[-1], b[-1], b[0]], m, uvfn)


def open_floor(M, H, m, drop=.045, fx=.8, N=30):
    """floor of an open boat, a little below the gunwale, so the open top looks filled"""
    rows = []
    for k in range(N + 1):
        s = k / N; y = -H.L / 2 + s * H.L
        w = H.w(s) * fx; z = H.z1(s) - drop
        rows.append((bmv(M, (-w, y, z)), bmv(M, (w, y, z))))
    for a, b in zip(rows, rows[1:]):
        face(M, [a[0], a[1], b[1], b[0]], m, uv_deck)


def bmv(M, p): return M.bm.verts.new(tuple(p))


# ------------------------------------------------------------------ common parts
def ports(M, m, H, rows, y_from, y_to, step=.05, gun_len=.03):
    """gun ports along both sides at the given heights, each with a short barrel"""
    y = y_from
    while y <= y_to + 1e-6:
        for z in rows:
            for sg in (-1, 1):
                x = sg * H.side_x(y, z)
                box(M, (x + sg * .002, y, z), (.008, .024, .02), m['dark'], bevel=0)
                rod(M, (x + sg * .004, y, z), (x + sg * gun_len, y, z), .004, .0035, m['gun'], 6)
        y += step


def funnel(M, m, y, z0, h, r):
    rod(M, (0, y, z0), (0, y, z0 + h), r, r * .85, m['dark'], 12)
    rod(M, (0, y, z0 + h - .018), (0, y, z0 + h), r * 1.05, r * 1.05, m['red'], 12)


def turret(M, m, y, z0, facing):
    """twin gun turret; facing -1 points the barrels to the bow, +1 to the stern"""
    rod(M, (0, y, z0), (0, y, z0 + .02), .036, .036, m['steel'], 12)
    box(M, (0, y, z0 + .035), (.06, .07, .03), m['steel'], bevel=0)
    for x in (-.012, .012):
        rod(M, (x, y + facing * .03, z0 + .04), (x, y + facing * .10, z0 + .04), .0048, .0042, m['gun'], 8)


def bridge(M, m, H, y0, y1, z0, h):
    box(M, (0, (y0 + y1) / 2, z0 + h / 2), (H.B * .6, y1 - y0, h), m['paint'], bevel=0)
    box(M, (0, (y0 + y1) / 2, z0 + h + .012), (H.B * .48, (y1 - y0) * .8, .024), m['paint'], bevel=0)
    for x in (-H.B * .3, H.B * .3):  # bridge windows
        box(M, (x, y0 - .003, z0 + h * .6), (.02, .004, .02), m['dark'], bevel=0)


def aa_mount(M, m, x, y, z0):
    sg = 1 if x > 0 else -1
    rod(M, (x, y, z0), (x, y, z0 + .02), .012, .012, m['gun'], 6)
    for dy in (-.006, .006):
        rod(M, (x, y + dy, z0 + .02), (x + sg * .02, y + dy, z0 + .05), .0035, .0035, m['gun'], 6)


def steel_hull(M, m, H):
    """steel hull: grey plating above the waterline, anti-fouling red below"""
    pick = lambda c: m['antifoul'] if c.z < 0 else m['hull_steel']
    rings = loft(M, H.stations(), pick, uv_side)
    deck(M, rings, m['steel'])
    return rings


# ------------------------------------------------------------------ the eight models
def build_fishing_boat():
    M, m = begin('fishing_boat')
    H = Hull(.56, .22, .12, sheer=.02, keel=.08)
    pick = lambda c: m['owner'] if c.z > H.z1(H.s_of(c.y)) - .035 else m['hull_wood']
    loft(M, H.stations(), pick, uv_side)
    open_floor(M, H, m['deck'])
    # mast stub with a boom
    z1 = H.deck_at(-.05)
    mast(M, m, -.05, z1 - .02, z1 + .18, .01)
    rod(M, (0, -.05, z1 + .17), (0, .10, z1 + .03), .006, .005, m['pole'], 6)
    # trawl net on a stern gallows: two posts, a top bar, a lattice panel
    y_n = .20; zs = H.deck_at(y_n)
    for sg in (-1, 1):
        rod(M, (sg * .09, y_n, zs), (sg * .09, y_n, zs + .16), .006, .005, m['pole'], 6)
    rod(M, (-.09, y_n, zs + .16), (.09, y_n, zs + .16), .006, .005, m['pole'], 6)
    for k in range(8):
        x = -.09 + .18 * k / 7
        rod(M, (x, y_n, zs), (x, y_n, zs + .16), .0025, .0025, m['net'], 5)
    for k in range(4):
        z = zs + .16 * k / 4
        rod(M, (-.09, y_n, z), (.09, y_n, z), .0025, .0025, m['net'], 5)
    finish_ship(M, smooth=('hull_wood',))
    export(bpy.data.objects[M.name], 'fishing_boat')


def build_scout_boat():
    M, m = begin('scout_boat')
    H = Hull(.52, .17, .085, sheer=.02, keel=.08)
    rings = loft(M, H.stations(), lambda c: m['hull_wood'], uv_side)
    deck(M, rings, m['deck'])
    # small cabin
    box(M, (0, .06, H.hd + .03), (.10, .20, .05), m['deck'], bevel=0)
    for y in (.0, .12):
        box(M, (.051, y, H.hd + .04), (.004, .03, .02), m['dark'], bevel=0)
        box(M, (-.051, y, H.hd + .04), (.004, .03, .02), m['dark'], bevel=0)
    # one tall mast, boom, pennant
    top = H.hd + .55
    mast(M, m, .0, H.hd - .01, top, .010)
    rod(M, (0, 0, H.hd + .05), (0, .24, H.hd + .04), .005, .004, m['pole'], 6)
    # mainsail (fore-and-aft, in the plane x = 0), owner colour stripe across its middle
    tri_sail(M, (0, .0, H.hd + .05), (0, .24, H.hd + .05), (0, .0, top - .02), 8, (1, 0, 0), .035,
             stripe(m, .3, .5), uv_cloth)
    # jib from the mast to the stem
    tri_sail(M, (.004, .0, H.hd + .03), (.004, -.22, H.hd + .04), (.004, .0, top - .08), 6, (1, 0, 0), .03,
             lambda f: m['canvas'], uv_cloth)
    stay(M, m, (0, 0, top), (0, -.22, H.hd + .04))
    finish_ship(M, smooth=('hull_wood',))
    export(bpy.data.objects[M.name], 'scout_boat')


def build_galleon():
    M, m = begin('galleon')
    H = Hull(.78, .26, .15, sheer=.05, keel=.10)
    rings = loft(M, H.stations(), lambda c: m['hull_wood'], uv_side)
    deck(M, rings, m['deck'])
    # stern castle with gilded trim and windows
    box(M, (0, .22, .235), (.16, .22, .15), m['deck'], bevel=0)
    box(M, (0, .27, .36), (.13, .12, .10), m['deck'], bevel=0)
    box(M, (0, .22, .316), (.18, .22, .012), m['gold'], bevel=0)
    box(M, (0, .27, .41), (.11, .10, .012), m['gold'], bevel=0)
    for x in (-.05, .05):
        box(M, (x, .10, .235), (.03, .004, .04), m['dark'], bevel=0)
    # bowsprit and three masts with square sails
    rod(M, (0, -.33, .19), (0, -.47, .23), .012, .006, m['pole'], 6)
    specs = [
        (-.18, .16, .74, [(.22, .42, .11), (.44, .60, .09)]),
        (.02, .16, .80, [(.22, .44, .13), (.46, .64, .11), (.66, .76, .07)]),
        (.22, .41, .70, [(.46, .62, .07)]),
    ]
    for y, zb, top, sails in specs:
        mast(M, m, y, zb - .02, top, .012)
        rod(M, (-.07, y, top - .14), (.07, y, top - .14), .004, .004, m['pole'], 6)
        for lo, hi, hw in sails:
            square_sail(M, m, y - .01, lo, hi, hw)
    fy, ft = specs[1][0], specs[1][2]
    grid(M, (0, fy, ft), (.12, 0, 0), (0, 0, -.06), 4, 2, (0, 1, 0), .008, lambda f: m['owner'], uv_cloth)
    stay(M, m, (0, specs[0][0], specs[0][2]), (0, -.47, .23))
    stay(M, m, (0, specs[1][0], specs[1][2]), (0, .30, .36))
    stay(M, m, (0, specs[2][0], specs[2][2]), (0, .37, .30))
    finish_ship(M, smooth=('hull_wood',))
    export(bpy.data.objects[M.name], 'galleon')


def build_warship():
    M, m = begin('warship')
    H = Hull(.82, .25, .16, sheer=.05, keel=.10)
    rings = loft(M, H.stations(), lambda c: m['hull_dark'], uv_side)
    deck(M, rings, m['deck'])
    # two gun decks: a row of ports each
    ports(M, m, H, rows=(.075, .13), y_from=-.28, y_to=.26, step=.045)
    # forecastle and quarterdeck
    box(M, (0, -.25, H.deck_at(-.25) + .025), (.16, .16, .05), m['deck'], bevel=0)
    box(M, (0, .20, H.deck_at(.20) + .035), (.19, .22, .07), m['deck'], bevel=0)
    for x in (-.05, 0, .05):
        box(M, (x, .315, .215), (.03, .005, .025), m['dark'], bevel=0)
    rod(M, (0, -.31, .19), (0, -.45, .22), .011, .006, m['pole'], 6)
    specs = [
        (-.20, .18, .70, [(.24, .44, .10), (.46, .60, .085)]),
        (-.01, .18, .80, [(.24, .45, .12), (.47, .64, .10), (.66, .76, .07)]),
        (.20, .25, .62, [(.36, .52, .07)]),
    ]
    for y, zb, top, sails in specs:
        mast(M, m, y, zb - .02, top, .011)
        rod(M, (-.06, y, top - .12), (.06, y, top - .12), .004, .004, m['pole'], 6)
        for lo, hi, hw in sails:
            square_sail(M, m, y - .01, lo, hi, hw)
    fy, ft = specs[1][0], specs[1][2]
    grid(M, (0, fy, ft), (.12, 0, 0), (0, 0, -.07), 4, 2, (0, 1, 0), .008, lambda f: m['owner'], uv_cloth)
    stay(M, m, (0, specs[0][0], specs[0][2]), (0, -.45, .22))
    stay(M, m, (0, specs[1][0], specs[1][2]), (0, .32, .30))
    finish_ship(M, smooth=('hull_dark',))
    export(bpy.data.objects[M.name], 'warship')


def build_cruiser(flak=False):
    name = 'flak_cruiser' if flak else 'cruiser'
    M, m = begin(name)
    H = Hull(.84, .20, .10, sheer=.03, keel=.10)
    steel_hull(M, m, H)
    # turrets: fore two, aft two
    for y in (-.27, -.19):
        turret(M, m, y, H.deck_at(y), -1)
    for y in (.27, .35):
        turret(M, m, y, H.deck_at(y), 1)
    # bridge and funnels
    bridge(M, m, H, -.10, .06, H.hd, .10)
    funnel(M, m, .10, H.hd, .13, .024)
    funnel(M, m, .19, H.hd, .13, .024)
    if flak:
        # lattice mast with a radar dish, many anti-aircraft mounts
        zb = H.hd + .20; zt = .52
        for sg in (-1, 1):
            rod(M, (sg * .025, -.02, zb), (sg * .008, -.02, zt), .004, .003, m['paint'], 5)
        for k in range(4):
            z = zb + (zt - zb) * (k + 1) / 5
            rod(M, (-.025, -.02, z), (.025, -.02, z), .0025, .0025, m['paint'], 5)
        box(M, (0, -.02, zt + .02), (.12, .01, .035), m['paint'], bevel=0)
        for y in (-.13, .03, .24):
            for sg in (-1, 1):
                aa_mount(M, m, sg * .09, y, H.deck_at(y))
        for sg in (-1, 1):
            aa_mount(M, m, sg * .04, -.02, H.hd + .22)
    else:
        mast(M, m, -.02, H.hd + .20, .50, .010, 'paint')
        rod(M, (-.05, -.02, .40), (.05, -.02, .40), .004, .004, m['paint'], 6)
    pennant(M, m, -.02, .52 if flak else .50, .08 if flak else .07)
    finish_ship(M, smooth=('hull_steel', 'antifoul'))
    export(bpy.data.objects[M.name], name)


def build_minelayer():
    M, m = begin('minelayer')
    H = Hull(.64, .18, .09, sheer=.02, keel=.08)
    steel_hull(M, m, H)
    bridge(M, m, H, -.12, .02, H.hd, .08)
    funnel(M, m, .08, H.hd, .10, .02)
    # stern ramp sloping down to the water
    ramp = [(-.07, .24, H.hd), (.07, .24, H.hd), (.07, .36, H.hd - .06), (-.07, .36, H.hd - .06)]
    face(M, [bmv(M, p) for p in ramp], m['steel'], uv_side)
    # mine rails and mines
    for sg in (-1, 1):
        rod(M, (sg * .05, -.02, H.hd + .012), (sg * .05, .22, H.hd + .012), .006, .006, m['paint'], 6)
        for k in range(5):
            y = .0 + .045 * k
            c = (sg * .05, y, H.hd + .03)
            box(M, c, (.04, .04, .04), m['dark'], bevel=0)
    # small derrick mast and a bow gun
    mast(M, m, -.05, H.hd + .08, H.hd + .24, .008, 'paint')
    rod(M, (0, -.05, H.hd + .23), (0, .12, H.hd + .08), .005, .004, m['paint'], 6)
    pennant(M, m, -.05, H.hd + .24, .05, .035)
    box(M, (0, -.22, H.deck_at(-.22) + .02), (.07, .07, .04), m['steel'], bevel=0)
    rod(M, (0, -.22, H.deck_at(-.22) + .03), (0, -.30, H.deck_at(-.22) + .04), .008, .006, m['gun'], 8)
    finish_ship(M, smooth=('hull_steel', 'antifoul'))
    export(bpy.data.objects[M.name], 'minelayer')


def build_minesweeper():
    M, m = begin('minesweeper')
    H = Hull(.62, .18, .085, sheer=.02, keel=.08)
    steel_hull(M, m, H)
    bridge(M, m, H, -.12, .02, H.hd, .08)
    funnel(M, m, .10, H.hd, .09, .018)
    # bow ram below the stem
    rod(M, (0, -.31, .03), (0, -.40, .03), .026, .006, m['antifoul'], 8)
    # sweeping booms out from the bow quarters, with a sweep wire and floats
    for sg in (-1, 1):
        p0 = (sg * .09, -.10, H.hd + .03)
        p1 = (sg * .27, -.28, .04)
        rod(M, p0, p1, .007, .005, m['paint'], 6)
        for t in (.35, .7):
            q = Vector(p0).lerp(Vector(p1), t)
            rod(M, tuple(q), tuple(q + Vector((0, 0, .02))), .011, .011, m['buoy'], 6)
    rod(M, (-.27, -.28, .04), (.27, -.28, .04), .002, .002, m['rope'], 4)
    # stern winch drum, mast and derrick
    rod(M, (-.06, .15, H.hd + .04), (.06, .15, H.hd + .04), .03, .03, m['steel'], 10)
    mast(M, m, .0, H.hd + .04, H.hd + .27, .008, 'paint')
    rod(M, (0, .0, H.hd + .25), (0, .18, H.hd + .07), .005, .004, m['paint'], 6)
    pennant(M, m, .0, H.hd + .27, .05, .035)
    finish_ship(M, smooth=('hull_steel', 'antifoul'))
    export(bpy.data.objects[M.name], 'minesweeper')


if __name__ == '__main__':
    make_ship_textures()
    for fn in (build_fishing_boat, build_scout_boat, build_galleon, build_warship,
               build_cruiser, lambda: build_cruiser(True), build_minelayer, build_minesweeper):
        fn()
    print('done')
