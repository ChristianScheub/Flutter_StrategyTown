"""The older aircraft in the look of the newer kit (airkit.py): scoutPlane, fighter, bomber, transportPlane,
patrolBomber and paratrooper. Run: python3 build_air.py -- <out dir> [name ...]

scout_plane (two-seat biplane of 1916-18, after the Bristol F.2), fighter (Spitfire), bomber (B-17),
transport_plane (C-47), patrol_bomber (PBY Catalina flying boat) and paratrooper (round khaki canopy).
Modelled in metres with the nose towards -y (+z in the glb), the centreline flies airkit.H above the origin.
Propellers are thin blades on their own nodes ('propeller', 'propeller_2' ... 'propeller_4', spun by the game
about their local z). One material 'airframe' (vertex colours on the kit's atlas) and 'owner_cloth' for small
marks only: a band round the rear fuselage, the roundel centres, the fin tip, two gores of the parachute."""
import math
import airkit
from airkit import PAINT, Part, srgb, build, build_all       # imports bpy first
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils import noise as mnoise

PAINT.update({
    'doped': srgb(104, 98, 70), 'linen': srgb(178, 166, 132), 'wood': srgb(110, 78, 48), 'raf_green': srgb(78, 90, 64),
    'raf_earth': srgb(126, 106, 76), 'sky': srgb(160, 168, 166), 'od': srgb(98, 96, 70), 'ngrey': srgb(142, 146, 148),
    'alu': srgb(160, 162, 164), 'sea_blue': srgb(80, 98, 116), 'pale': srgb(184, 188, 184), 'canvas_k': srgb(146, 136, 102),
    'canvas_l': srgb(158, 148, 114), 'skin': srgb(166, 124, 96), 'uniform': srgb(96, 94, 66), 'leather': srgb(84, 58, 38),
    'ring': srgb(188, 184, 168),
})

# parts flagged `plain` (fabric, figure, wood) take one plain texel of the atlas: no rivets or panel seams
_kit_uvs = airkit._uvs


def _uvs(part, per_metre):
    _kit_uvs(part, per_metre)
    if getattr(part, 'plain', False):
        for f in part.bm.faces:
            for l in f.loops:
                l[part.uv].uv = (.0605, .9395)


airkit._uvs = _uvs


# ------------------------------------------------------------------ helpers
def recolor(part, f, paint):
    for l in f.loops:
        l[part.col] = (*PAINT[paint], 1)


def camo(part, faces, second, scale=.45, threshold=.02, seed=0.0, under=None):
    """disruptive pattern on the upward faces; `under` paints the belly"""
    part.bm.normal_update()
    for f in faces:
        if f.material_index and part.mats[f.material_index].name == 'owner_cloth':
            continue
        c = f.calc_center_median() + part.origin
        n = f.normal
        if under and n.z < -.35:
            recolor(part, f, under)
        elif second and mnoise.noise(Vector((c.x * scale + seed, c.y * scale * .8, c.z * scale * .5))) > threshold:
            recolor(part, f, second)


def added(part, fn):
    """the faces that fn() adds to the part, with outward normals"""
    n = len(part.bm.faces)
    fn()
    faces = list(part.bm.faces)[n:]
    import bmesh
    bmesh.ops.recalc_face_normals(part.bm, faces=faces)
    return faces


def subdiv(stations, k):
    """k steps between neighbouring stations (tuples of numbers)"""
    out = [stations[0]]
    for a, b in zip(stations, stations[1:]):
        for i in range(1, k + 1):
            out.append(tuple(x + (y - x) * i / k for x, y in zip(a, b)))
    return out


def body(part, st, paint, x=0.0, n=16, **kw):
    """st: (y, half width, z top, z bottom, squareness)"""
    return added(part, lambda: part.hull(st, paint, x=x, n=n, **kw))


def wing(part, st, paint, n=5, kind='paint'):
    """one surface from tip to tip; st: (x >= 0, y leading edge, z, chord, thickness) from the root out"""
    full = [(-x, y, z, c, t) for x, y, z, c, t in reversed(st) if x > 0] + list(st)
    return added(part, lambda: part.foil(full, paint, n=n, kind=kind))


def fin(part, st, paint, x=0.0, kind='paint'):
    """st: (z, y leading edge, chord, thickness)"""
    rings = []
    for z, y, c, t in st:
        rings.append([(x, y, z), (x + t / 2, y + c * .25, z), (x + t * .35, y + c * .65, z), (x, y + c, z),
                      (x - t * .35, y + c * .65, z), (x - t / 2, y + c * .25, z)])
    return added(part, lambda: part.loft(rings, paint, kind))


def disc(part, tree, x, y, r, paint, lift, kind='paint', n=12, inner=0.0):
    """a marking laid onto the surface below (x, y): a disc, or a ring from `inner` to r"""
    def on(px, py):
        hit = tree.ray_cast(Vector((px, py, 20)), Vector((0, 0, -1)))
        z = hit[0].z if hit[0] is not None else tree.ray_cast(Vector((x, y, 20)), Vector((0, 0, -1)))[0].z
        return Vector((px, py, z + lift))
    outer = [part.bm.verts.new(on(x + r * math.cos(2 * math.pi * i / n), y + r * math.sin(2 * math.pi * i / n)) - part.origin)
             for i in range(n)]
    if inner:
        ins = [part.bm.verts.new(on(x + inner * math.cos(2 * math.pi * i / n), y + inner * math.sin(2 * math.pi * i / n)) - part.origin)
               for i in range(n)]
        for i in range(n):
            j = (i + 1) % n
            part.face([ins[i], outer[i], outer[j], ins[j]], paint, kind)
    else:
        c = part.bm.verts.new(on(x, y) - part.origin)
        for i in range(n):
            part.face([c, outer[i], outer[(i + 1) % n]], paint, kind)


def tree_of(part):
    part.bm.verts.index_update()
    return BVHTree.FromPolygons([v.co + part.origin for v in part.bm.verts],
                                [[v.index for v in f.verts] for f in part.bm.faces])


def roundels(part, spots, r):
    """roundel on each wing: pale ring round an owner centre"""
    tree = tree_of(part)
    for x, y in spots:
        disc(part, tree, x, y, r, 'ring', .035, inner=r * .62)
        disc(part, tree, x, y, r * .62, 'ring', .04, kind='owner')


def band(part, y0, y1, st, n=16, x=0.0):
    """narrow owner ring round the fuselage between y0 and y1, `st` = the fuselage stations"""
    def at(y):
        for a, b in zip(st, st[1:]):
            if a[0] <= y <= b[0]:
                k = (y - a[0]) / (b[0] - a[0])
                return tuple(p + (q - p) * k for p, q in zip(a, b))
        return st[-1]
    rings = []
    for y in (y0, y1):
        _, w, zt, zb, e = at(y)
        rings.append((y, w * 1.025 + .012, zt + .025 + (zt - zb) * .004, zb - .025, e))
    part.hull(rings, 'ring', x=x, n=n, kind='owner', cap0=False, cap1=False)


def canopy(part, st, frames=(), fr=.03, paint='grey_dark'):
    """glazing: stations (y, half width, sill z, height), with frame hoops at the given stations"""
    rings = [[(w * math.cos(math.pi * i / 8), y, z + h * math.sin(math.pi * i / 8)) for i in range(8, -1, -1)]
             for y, w, z, h in st]
    added(part, lambda: part.loft(rings, 'glass', 'glass'))
    for k in frames:
        r = rings[k]
        for a, c in zip(r[:-1], r[1:]):
            part.rod(a, c, fr, paint, 3)
    for i in (2, 4, 6):                                                     # longitudinal frames
        for a, b in zip(rings[:-1], rings[1:]):
            part.rod(a[i], b[i], fr * .7, paint, 3)


def prop(name, hub, radius, blades, chord, spinner, paint='black', tip='hazard', phase=0.0, spin_paint='steel_dark'):
    """a propeller node: thin twisted blades in the x-z plane (the game spins it about the flight axis)"""
    p = Part(name, origin=hub)
    hub = Vector(hub)
    for k in range(blades):
        a = phase + 2 * math.pi * k / blades
        d = Vector((math.sin(a), 0, math.cos(a))); c = Vector((math.cos(a), 0, -math.sin(a)))
        rings = []
        for s, w, pitch, th in ((.08, .45, 60, .5), (.28, .85, 48, .35), (.55, 1.0, 34, .22), (.82, .9, 26, .18),
                                (.91, .76, 23, .16), (1.0, .28, 21, .12)):
            o = hub + d * (radius * s)
            q = math.radians(pitch)
            u = c * math.cos(q) + Vector((0, 1, 0)) * math.sin(q)          # chord line, pitched
            v = d.cross(u).normalized()
            h = u * (chord * w / 2); t = v * (chord * th / 4)
            rings.append([o - h, o - h * .3 + t, o + h * .5 + t * .7, o + h, o + h * .5 - t * .4, o - h * .3 - t * .6])
        p.loft(rings[:5], paint)
        p.loft(rings[4:], tip)
    p.turned([(-spinner * 1.8, spinner * .08), (-spinner * 1.4, spinner * .55), (-spinner * .6, spinner * .92),
              (spinner * .5, spinner)], hub, spin_paint, axis='y', n=10)
    return p


def radial_engine(part, x, y, z, r, length, paint, cowl='metal', y_tail=None):
    """cowled radial engine facing forward at y (front), with its nacelle drawn out to y_tail"""
    part.turned([(0, r * .80), (length * .10, r * .97), (length * .32, r * 1.0)], (x, y, z), cowl, axis='y', n=14)
    part.turned([(length * .32, r * 1.0), (length, r * .94)], (x, y, z), paint, axis='y', n=14)
    part.turned([(.02, r * .78), (.04, r * .30)], (x, y, z), 'black', axis='y', n=12)          # dark mouth
    part.turned([(-.06, r * .10), (.0, r * .26), (.08, r * .28)], (x, y, z), 'steel_dark', axis='y', n=8)
    for k in range(9):                                                                          # cylinders
        a = 2 * math.pi * k / 9
        part.rod((x + math.cos(a) * r * .28, y + .03, z + math.sin(a) * r * .28),
                 (x + math.cos(a) * r * .72, y + .03, z + math.sin(a) * r * .72), r * .09, 'metal', 4)
    if y_tail is not None:
        body(part, [(y + length, r * .92, z + r * .92, z - r * .92, 2), ((y + length + y_tail) / 2, r * .7, z + r * .66, z - r * .72, 2),
                    (y_tail, r * .12, z + r * .18, z - r * .06, 2)], paint, x=x, n=12)


# ------------------------------------------------------------------ scout: two-seat biplane, 1916-18, 12 m span
def scout_plane():
    b = Part('scout_plane'); b.plain = True
    st = [(-3.05, .42, .46, -.46, 3.2), (-2.3, .46, .50, -.55, 3.2), (-1.0, .46, .52, -.60, 3.4), (.6, .42, .50, -.52, 3.4),
          (2.2, .28, .40, -.30, 3.2), (3.7, .12, .30, -.08, 2.8), (4.5, .04, .24, .04, 2.4)]
    fus = body(b, subdiv(st, 2), 'doped', n=16)
    camo(b, fus, None, under='linen')
    # engine cowling, radiator, exhaust stacks
    body(b, [(-3.75, .26, .26, -.28, 2.4), (-3.55, .40, .42, -.44, 3), (-3.05, .44, .48, -.48, 3.2)], 'alu', n=16)
    b.turned([(-3.79, .12), (-3.76, .22), (-3.74, .23)], (0, 0, 0), 'black', axis='y', n=12)
    for s in (-1, 1):
        for y in (-2.9, -2.6, -2.3, -2.0):
            b.rod((s * .40, y, .22), (s * .50, y + .12, .26), .06, 'rust', 6)
        b.rod((s * .50, -1.85, .26), (s * .52, -.3, .20), .07, 'rust', 6)
    # two open cockpits: dark opening, leather rim, pilot and observer, windscreen, ring-mounted gun
    for y, z in ((-.55, .52), (1.0, .49)):
        b.turned([(-.02, .34), (.035, .34), (.05, .27)], (0, y, z), 'leather', axis='z', n=10)
        b.turned([(.05, .27), (.051, .03)], (0, y, z), 'black', axis='z', n=10)
        b.turned([(.0, .12), (.22, .17), (.34, .10)], (0, y + .02, z), 'uniform', axis='z', n=8)
        b.turned([(.30, .09), (.40, .15), (.52, .14), (.60, .05)], (0, y + .02, z), 'leather', axis='z', n=8)
    b.box((0, -.98, .64), (.42, .03, .22), 'sensor', bevel=0)
    b.rod((0, 1.0, .5), (.1, 1.32, .92), .025, 'steel_dark', 4)
    b.rod((.02, 1.08, .72), (.16, 1.55, 1.05), .045, 'black', 6)
    b.rod((.14, -2.3, .56), (.14, -1.0, .66), .04, 'black', 6)                 # synchronised gun

    # wings: the upper one larger and above the cockpit, rounded tips, a cut-out behind the centre section
    def wing_st(half, y, z, chord, dih):
        pts = [(0, 0, 1), (.25, 0, 1), (.55, 0, 1), (.80, 0, 1), (.91, .03, .93), (.97, .09, .76), (1.0, .24, .42)]
        return [(half * s, y + dy * chord, z + dih * half * s, chord * k, .13 * k + .03) for s, dy, k in pts]
    for half, y, z, chord, dih in ((6.0, -2.0, 1.45, 1.75, .045), (5.6, -1.45, -.62, 1.65, .06)):
        st_w = subdiv(wing_st(half, y, z, chord, dih), 2)
        faces = wing(b, st_w, 'doped', n=6)
        camo(b, faces, None, under='linen')
        for f in faces:                                                       # ribs under the doped linen
            c = f.calc_center_median()
            if abs(f.normal.z) > .7 and int(abs(c.x) / .375) % 2 == 0:
                recolor(b, f, 'linen' if f.normal.z < 0 else 'od')
    upper = lambda x: 1.45 + .045 * x
    lower = lambda x: -.62 + .06 * x
    for s in (-1, 1):
        for x in (2.55, 4.55):
            for y in (-1.6, -.65):
                b.rod((s * x, y + .25, lower(x)), (s * x, y - .15, upper(x)), .045, 'wood', 6)
        for y in (-1.6, -.65):                                                # centre section struts
            b.rod((s * .42, y + .2, .46), (s * .62, y - .2, upper(.6)), .04, 'wood', 6)
        for x0, x1 in ((.45, 2.55), (2.55, 4.55)):                            # flying and landing wires
            b.rod((s * x0, -1.45, lower(x0)), (s * x1, -1.75, upper(x1)), .012, 'steel_dark', 3)
            b.rod((s * x0, -1.75, upper(x0)), (s * x1, -1.35, lower(x1)), .012, 'steel_dark', 3)
    # tail: tailplane, rounded fin and rudder, skid
    camo(b, wing(b, [(0, 3.35, .24, 1.25, .09), (1.2, 3.42, .24, 1.15, .08), (1.9, 3.6, .24, .9, .06), (2.2, 3.85, .24, .5, .04)],
                 'doped'), None, under='linen')
    fin(b, [(.28, 3.5, .9, .08), (.9, 3.95, .75, .07), (1.3, 3.95, .95, .07), (1.6, 4.2, .72, .05)], 'doped', x=0)
    fin(b, [(1.60, 4.2, .72, .06), (1.82, 4.35, .50, .05), (1.95, 4.55, .20, .02)], 'ring', kind='owner')
    b.rod((0, 4.0, .1), (0, 4.45, -.42), .045, 'wood', 5)
    # undercarriage: vee struts, axle, two wheels with tyre and linen cover
    for s in (-1, 1):
        for y in (-2.55, -1.25):
            b.rod((s * .38, y, -.48), (s * .92, -1.95, -1.62), .05, 'wood', 6)
        b.turned([(-.09, .30), (-.06, .43), (.06, .43), (.09, .30)], (s * 1.02, -1.95, -1.62), 'rubber', axis='x', n=16)
        b.turned([(-.10, .05), (-.095, .30), (.095, .30), (.10, .05)], (s * 1.02, -1.95, -1.62), 'linen', axis='x', n=12)
    b.rod((-1.0, -1.95, -1.62), (1.0, -1.95, -1.62), .045, 'steel_dark', 6)
    roundels(b, [(-4.6, -1.0), (4.6, -1.0)], .62)
    band(b, 1.75, 2.2, st)
    p = prop('propeller', (0, -3.92, 0), 1.42, 2, .30, .16, paint='wood', tip='brass', phase=.55)
    build('scout_plane', [b, p], .055, ao_dist=.9)


# ------------------------------------------------------------------ fighter: Spitfire, 11.2 m span, 9.1 m long
def fighter():
    b = Part('fighter')
    st = [(-3.55, .34, .36, -.36, 2), (-2.9, .42, .46, -.52, 2.2), (-1.7, .46, .50, -.66, 2.2), (-.3, .48, .52, -.72, 2.3),
          (1.0, .42, .50, -.62, 2.2), (2.4, .30, .40, -.42, 2.2), (3.8, .16, .30, -.20, 2.2), (4.7, .07, .22, -.04, 2.2),
          (5.15, .015, .16, .08, 2)]
    faces = body(b, subdiv(st, 3), 'raf_green', n=18)
    camo(b, faces, 'raf_earth', scale=.55, threshold=.05, seed=3.1, under='sky')
    # elliptical wing
    half = 5.6
    wst = []
    for s in (.0, .08, .2, .32, .44, .56, .68, .78, .86, .92, .96, .99, 1.0):
        chord = 2.55 * math.sqrt(max(1 - s ** 2.2, .012))
        le = -1.35 + (2.55 - chord) * .38
        wst.append((half * s, le, -.42 + .105 * half * s, chord, .30 * (1 - s) + .035))
    faces = wing(b, subdiv(wst, 2), 'raf_green', n=9)
    camo(b, faces, 'raf_earth', scale=.55, threshold=.02, seed=3.1, under='sky')
    for s in (-1, 1):                                                        # radiators, cannon barrels, ailerons
        b.box((s * 1.45, .35, -.55), (.62, 1.0, .26), 'sky', bevel=.07)
        b.box((s * 1.45, -.14, -.56), (.52, .03, .17), 'black', bevel=0)
        b.rod((s * 1.85, -1.95, -.22), (s * 1.85, -1.0, -.22), .045, 'steel_dark', 6)
        for i, y in enumerate((-3.0, -2.7, -2.4, -2.1, -1.8, -1.5)):         # exhaust stubs
            b.rod((s * .41, y, .17), (s * .52, y + .16, .14), .055, 'rust' if i % 2 else 'steel_dark', 5)
    # tail: elliptical tailplane, rounded fin
    faces = wing(b, [(0, 3.45, .16, 1.30, .11), (.7, 3.52, .16, 1.18, .09), (1.3, 3.72, .17, .90, .07), (1.62, 3.98, .17, .50, .04),
                     (1.7, 4.2, .17, .15, .02)], 'raf_green')
    camo(b, faces, 'raf_earth', scale=.6, threshold=.0, seed=3.1, under='sky')
    camo(b, fin(b, [(.20, 3.35, 1.90, .12), (.8, 3.95, 1.34, .09), (1.35, 4.2, 1.08, .07)], 'raf_green'), 'raf_earth', scale=.6, seed=7)
    fin(b, [(1.35, 4.2, 1.08, .085), (1.62, 4.42, .80, .065), (1.80, 4.72, .36, .03)], 'ring', kind='owner')
    # sliding hood
    canopy(b, [(-1.45, .20, .48, .12), (-.95, .33, .50, .42), (-.25, .35, .51, .52), (.45, .30, .49, .40), (1.35, .08, .44, .06)],
           (1, 2, 3), fr=.028, paint='raf_green')
    b.rod((0, .55, .86), (0, .65, 1.45), .018, 'steel_dark', 3)              # aerial mast
    band(b, 2.3, 2.75, st, n=18)
    roundels(b, [(-3.9, -.45), (3.9, -.45)], .62)
    p = prop('propeller', (0, -3.6, 0), 1.65, 3, .30, .34, phase=.3, spin_paint='sky')
    build('fighter', [b, p], .059, soot=[((.5, -1.2, .1), .7), ((-.5, -1.2, .1), .7)], ao_dist=.8)


# ------------------------------------------------------------------ bomber: B-17, 31.6 m span, 22.7 m long
def bomber():
    b = Part('bomber')
    st = [(-9.6, .80, .80, -.90, 2.2), (-7.8, 1.10, 1.12, -1.20, 2.3), (-5.5, 1.20, 1.30, -1.28, 2.3), (-1.0, 1.20, 1.32, -1.28, 2.4),
          (2.5, 1.05, 1.18, -1.10, 2.3), (6.0, .76, .96, -.66, 2.2), (9.0, .50, .76, -.28, 2.2), (11.2, .30, .66, -.04, 2)]
    faces = body(b, subdiv(st, 2), 'alu', n=16)
    camo(b, faces, None)
    for f in faces:                                                       # olive anti-glare panel
        c_ = f.calc_center_median()
        if -9.7 < c_.y < -7.9 and f.normal.z > .8:
            recolor(b, f, 'od')
    # glazed nose and cockpit
    body(b, [(-11.45, .08, .02, -.18, 2), (-11.15, .48, .40, -.58, 2), (-10.45, .70, .66, -.82, 2), (-9.6, .80, .80, -.90, 2.2)],
         'glass', n=16, kind='glass')
    for y, w, zt, zb in ((-11.14, .49, .41, -.59), (-10.45, .71, .67, -.83), (-9.62, .81, .81, -.91)):
        zc, hh = (zt + zb) / 2, (zt - zb) / 2
        pts = [(w * math.cos(2 * math.pi * i / 12), y, zc + hh * math.sin(2 * math.pi * i / 12)) for i in range(13)]
        for a, c in zip(pts, pts[1:]):
            b.rod(a, c, .045, 'ngrey', 3)
    canopy(b, [(-8.0, .28, 1.03, .10), (-7.2, .62, 1.12, .62), (-6.2, .66, 1.20, .66), (-5.5, .52, 1.22, .42), (-4.9, .2, 1.24, .1)],
           (1, 2, 3), fr=.06, paint='ngrey')
    # side windows, chin and dorsal and ball turrets, tail gunner
    for y in (-8.6, -3.8, 1.4, 2.4):
        for s in (-1, 1):
            w = 1.09 if y < -8 else 1.14 if y > 2 else 1.20
            b.box((s * w, y, .35), (.06, .55, .38), 'sensor', bevel=0)
    for y, z, up in ((-4.0, 1.30, 1), (3.6, 1.10, 1), (.8, -1.20, -1), (-9.3, -.86, -1)):
        b.turned([(0, .60), (up * .26, .54), (up * .46, .34), (up * .56, .08)], (0, y, z), 'glass', axis='z', n=12, kind='glass')
        for s in (-1, 1):
            b.rod((s * .16, y, z + up * .36), (s * .16, y - 1.05 if y < 0 else y + 1.05, z + up * .38), .05, 'black', 4)
    body(b, [(11.2, .30, .66, -.04, 2), (11.9, .24, .58, .06, 2), (12.1, .10, .44, .20, 2)], 'glass', n=10, kind='glass')
    for s in (-1, 1):
        b.rod((s * .1, 11.9, .3), (s * .1, 13.0, .3), .05, 'black', 4)
    # wing
    wst = [(0, -3.6, -.40, 5.8, .80), (4.0, -3.15, -.14, 5.0, .66), (8.0, -2.65, .12, 4.0, .48), (12.0, -2.15, .38, 2.9, .32),
           (14.5, -1.75, .54, 2.2, .20), (15.4, -1.40, .60, 1.55, .12), (15.8, -.95, .62, .7, .05)]
    faces = wing(b, subdiv(wst, 2), 'alu', n=7)
    camo(b, faces, 'ngrey', scale=.3, threshold=.3, seed=1.3)
    wz = lambda x: -.40 + .066 * abs(x)
    wle = lambda x: -3.6 + .12 * abs(x)
    props = []
    for i, x in enumerate((-4.2, 4.2, -8.4, 8.4)):
        z = wz(x) - .28
        radial_engine(b, x, wle(x) - 1.75, z, .72, 1.9, 'alu', 'metal', y_tail=wle(x) + 4.0)
        b.box((x, wle(x) + .9, z - .55), (.5, 1.0, .28), 'ngrey', bevel=.08)            # turbo-supercharger
        props.append(prop('propeller' if i == 0 else f'propeller_{i + 1}', (x, wle(x) - 1.83, z), 1.75, 3, .36, .20,
                          phase=.4 + i * .5))
    for s in (-1, 1):                                                                    # main wheels half out of the nacelles
        b.turned([(-.22, .42), (-.12, .62), (.12, .62), (.22, .42)], (s * 4.2, -1.2, -1.02), 'rubber', axis='x', n=12)
    # tail: broad tailplane, the big fin with its long dorsal fillet
    faces = wing(b, [(0, 8.0, .55, 3.1, .36), (3.0, 8.5, .58, 2.5, .24), (5.6, 9.1, .60, 1.7, .14), (6.5, 9.5, .61, 1.0, .06)], 'alu')
    camo(b, faces, 'ngrey', scale=.3, threshold=.3, seed=2)
    fin(b, [(.75, 3.6, 8.0, .28), (1.45, 6.9, 4.8, .30), (2.4, 8.1, 3.6, .25), (4.0, 9.2, 2.5, .18), (5.0, 9.9, 1.75, .12)], 'alu')
    fin(b, [(5.0, 9.9, 1.75, .15), (5.45, 10.3, 1.25, .12), (5.72, 10.8, .55, .05)], 'ring', kind='owner')
    band(b, 5.2, 6.3, st)
    roundels(b, [(-11.6, -.6), (11.6, -.6)], 1.05)
    build('bomber', [b] + props, .0222, soot=[((s * x, .2, -.4), 1.6) for s in (-1, 1) for x in (4.2, 8.4)], ao_dist=2.2)


# ------------------------------------------------------------------ transport: C-47, 29 m span, 19.6 m long
def transport_plane():
    b = Part('transport_plane')
    st = [(-9.7, .10, .05, -.20, 2), (-9.2, .66, .55, -.62, 2), (-7.9, 1.12, 1.05, -1.00, 2.2), (-6.0, 1.30, 1.35, -1.25, 2.3),
          (-1.0, 1.30, 1.36, -1.30, 2.4), (3.0, 1.15, 1.26, -1.05, 2.3), (6.2, .76, 1.04, -.52, 2.2), (8.8, .34, .86, -.02, 2.2),
          (10.0, .06, .66, .38, 2)]
    faces = body(b, subdiv(st, 3), 'od', n=18)
    camo(b, faces, 'olive_dark', scale=.22, threshold=.24, seed=4.7, under='ngrey')
    canopy(b, [(-8.6, .40, .62, .10), (-8.0, .74, .74, .50), (-7.2, .82, .90, .54), (-6.6, .62, 1.06, .30), (-6.2, .2, 1.20, .1)],
           (1, 2, 3), fr=.06, paint='olive_dark')
    for s in (-1, 1):                                                        # row of cabin windows
        for k in range(7):
            y = -4.6 + k * 1.05
            b.box((s * (1.295 if y < 2 else 1.22), y, .48), (.05, .46, .36), 'sensor', bevel=0)
    b.box((-1.20, 3.6, -.12), (.10, 1.9, 1.55), 'black', bevel=0)            # open jump door on the port side
    b.box((-1.26, 4.75, -.12), (.06, .34, 1.55), 'olive_dark', bevel=0)
    # low wing: straight centre section, swept outer panels
    wst = [(0, -3.0, -.85, 4.4, .60), (3.6, -3.0, -.85, 4.4, .58), (8.0, -1.9, -.42, 3.1, .38), (12.0, -.95, -.02, 2.0, .22),
           (13.7, -.50, .15, 1.45, .14), (14.45, -.05, .21, .75, .06)]
    faces = wing(b, subdiv(wst, 2), 'od', n=7)
    camo(b, faces, 'olive_dark', scale=.22, threshold=.2, seed=4.7, under='ngrey')
    props = []
    for i, x in enumerate((-2.9, 2.9)):
        radial_engine(b, x, -5.2, -.75, .76, 2.0, 'od', 'olive_dark', y_tail=1.6)
        b.turned([(-.22, .40), (-.12, .60), (.12, .60), (.22, .40)], (x, -2.2, -1.48), 'rubber', axis='x', n=12)
        props.append(prop('propeller' if i == 0 else 'propeller_2', (x, -5.28, -.75), 1.75, 3, .36, .22, phase=.35 + i))
    faces = wing(b, [(0, 6.9, .55, 2.7, .30), (2.4, 7.3, .58, 2.15, .22), (4.2, 7.9, .60, 1.4, .12), (4.8, 8.4, .61, .7, .05)], 'od')
    camo(b, faces, 'olive_dark', scale=.25, threshold=.2, seed=2, under='ngrey')
    fin(b, [(.80, 5.0, 5.0, .26), (1.5, 6.9, 3.3, .24), (3.2, 7.7, 2.45, .18), (4.3, 8.3, 1.75, .12)], 'od')
    fin(b, [(4.3, 8.3, 1.75, .15), (4.75, 8.75, 1.2, .11), (5.0, 9.2, .55, .05)], 'ring', kind='owner')
    b.rod((0, -5.4, 1.34), (0, -5.3, 2.15), .03, 'steel_dark', 3)
    b.rod((0, -5.3, 2.15), (0, 8.9, 3.9), .012, 'steel_dark', 3)             # aerial wire to the fin
    band(b, 5.0, 6.0, st, n=18)
    roundels(b, [(-10.6, -.3), (10.6, -.3)], 1.0)
    build('transport_plane', [b] + props, .0242, soot=[((s * 2.9, -2.4, -.7), 1.8) for s in (-1, 1)], ao_dist=2.2)


# ------------------------------------------------------------------ patrol bomber: PBY Catalina, 31.7 m span, 19.5 m long
def patrol_bomber():
    b = Part('patrol_bomber')
    # flying boat hull: broad planing bottom with a keel step, deep bow, tail swept up
    st = [(-9.4, .10, .50, -.10, 2), (-8.7, .66, 1.00, -.70, 2.4), (-6.8, 1.15, 1.25, -1.40, 2.6), (-3.5, 1.35, 1.30, -1.62, 3.0),
          (-.5, 1.35, 1.28, -1.62, 3.0), (1.2, 1.22, 1.24, -1.20, 2.8), (4.0, .82, 1.10, -.55, 2.5), (7.0, .42, .98, .02, 2.3),
          (9.6, .10, .92, .55, 2)]
    faces = body(b, subdiv(st, 3), 'sea_blue', n=18)
    for f in faces:
        c = f.calc_center_median()
        if c.z < .12 - .02 * max(0, c.y) or f.normal.z < -.5:
            recolor(b, f, 'pale')
    for s in (-1, 1):                                                        # chine strake
        for a, c in zip(st[1:6], st[2:7]):
            b.rod((s * a[1] * .93, a[0], a[3] * .55), (s * c[1] * .93, c[0], c[3] * .55), .06, 'ngrey', 3)
    # bow turret, cockpit, waist blisters
    b.turned([(0, .62), (.34, .56), (.58, .34), (.68, .06)], (0, -8.3, .86), 'glass', axis='z', n=12, kind='glass')
    b.rod((0, -8.5, 1.30), (0, -9.7, 1.34), .05, 'black', 4)
    canopy(b, [(-7.0, .35, 1.18, .08), (-6.3, .72, 1.16, .56), (-5.3, .78, 1.20, .58), (-4.5, .55, 1.24, .28), (-4.1, .2, 1.27, .06)],
           (1, 2, 3), fr=.06, paint='sea_blue')
    for s in (-1, 1):
        b.turned([(0, .72), (s * .22, .66), (s * .40, .46), (s * .50, .10)], (s * .92, 3.3, .46), 'glass', axis='x', n=14, kind='glass')
        b.turned([(-s * .04, .80), (s * .05, .80), (s * .06, .72)], (s * .92, 3.3, .46), 'sea_blue', axis='x', n=14)
        for y in (-3.6, -2.4):
            b.turned([(0, .17), (s * .04, .16)], (s * 1.34, y, .45), 'sensor', axis='x', n=8)
    # parasol wing on a streamlined pylon, with two struts each side
    fin(b, [(1.1, -3.3, 3.4, .60), (2.45, -2.9, 2.6, .50)], 'sea_blue')
    wst = [(0, -3.6, 2.60, 4.5, .62), (3.0, -3.6, 2.62, 4.5, .60), (7.0, -3.4, 2.66, 4.0, .48), (11.5, -3.0, 2.70, 3.0, .32),
           (14.4, -2.65, 2.73, 2.2, .18), (15.85, -2.2, 2.74, 1.1, .08)]
    faces = wing(b, subdiv(wst, 2), 'sea_blue', n=7)
    camo(b, faces, None, under='pale')
    props = []
    for i, x in enumerate((-2.9, 2.9)):
        radial_engine(b, x, -5.5, 2.62, .74, 1.95, 'sea_blue', 'sea_blue', y_tail=-.6)
        props.append(prop('propeller' if i == 0 else 'propeller_2', (x, -5.58, 2.62), 1.75, 3, .36, .22, phase=.35 + i))
    for s in (-1, 1):
        for y0, y1 in ((-2.4, -2.5), (-.3, -.6)):
            b.rod((s * 1.20, y0, -.25), (s * 5.2, y1, 2.48), .09, 'sea_blue', 6)
        # stabilising float hung below the outer wing
        body(b, [(-3.4, .03, .55, .48, 2), (-2.9, .30, .74, .16, 2.4), (-1.6, .42, .76, .04, 2.6), (-.3, .26, .74, .24, 2.4),
                 (.5, .03, .70, .64, 2)], 'pale', x=s * 12.0, n=12)
        for y in (-2.4, -1.0):
            b.rod((s * 12.0, y, .7), (s * 12.0, y + .1, 2.65), .09, 'sea_blue', 6)
        b.rod((s * 12.0, -1.6, .72), (s * 10.6, -1.8, 2.6), .06, 'sea_blue', 5)
        b.box((s * 7.6, -2.2, 2.20), (.10, 2.0, .34), 'ngrey', bevel=0)      # pylon with a depth charge
        b.turned([(-1.1, .05), (-.85, .28), (.8, .28), (1.1, .10)], (s * 7.6, -2.3, 1.80), 'olive_dark', axis='y', n=8)
    # tail: fin with the tailplane halfway up
    fin(b, [(.9, 5.2, 4.3, .34), (2.0, 7.0, 2.9, .28), (3.9, 8.0, 2.05, .18), (4.9, 8.5, 1.55, .12)], 'sea_blue')
    fin(b, [(4.9, 8.5, 1.55, .15), (5.35, 8.95, 1.05, .11), (5.6, 9.4, .45, .05)], 'ring', kind='owner')
    faces = wing(b, [(0, 7.3, 2.25, 2.5, .28), (2.6, 7.6, 2.27, 2.1, .20), (4.3, 8.1, 2.28, 1.35, .11), (4.8, 8.5, 2.29, .7, .05)],
                 'sea_blue')
    camo(b, faces, None, under='pale')
    band(b, 4.9, 5.9, st, n=18)
    roundels(b, [(-11.6, -1.3), (11.6, -1.3)], 1.05)
    build('patrol_bomber', [b] + props, .0222, ao_dist=2.2, lift=.40 - .35 * .0222)


# ------------------------------------------------------------------ paratrooper: round khaki canopy, two owner gores
def paratrooper():
    b = Part('paratrooper'); b.plain = True
    R, gores, sub = 3.1, 20, 3
    zs, drop = 2.7, 1.8                                                      # skirt height and depth of the dome
    levels = (8, 24, 40, 56, 70, 82, 90)

    def pt(i, deg, inset):
        a = 2 * math.pi * i / (gores * sub)
        p = math.radians(deg)
        k = i % sub
        bulge = 1 + (0 if k == 0 else .045 * math.sin(math.radians(deg)))    # cloth bellies out between the lines
        scallop = 0.0 if k == 0 else .14 * (deg / 90) ** 6
        r = R * math.sin(p) * bulge - inset
        return Vector((r * math.cos(a), r * math.sin(a), zs + drop * math.cos(p) + scallop - inset))
    n = gores * sub
    outer = [[b.bm.verts.new(pt(i, d, 0)) for i in range(n)] for d in levels]
    inner = [[b.bm.verts.new(pt(i, d, .05)) for i in range(n)] for d in levels]
    for i in range(n):
        j = (i + 1) % n
        g = i // sub
        own = g in (3, 13)
        paint = 'canvas_k' if g % 2 else 'canvas_l'
        for k in range(len(levels) - 1):
            kind = 'owner' if own and k >= 3 else 'paint'
            b.face([outer[k][i], outer[k + 1][i], outer[k + 1][j], outer[k][j]], paint, kind)
            b.face([inner[k][j], inner[k + 1][j], inner[k + 1][i], inner[k][i]], paint, kind)
        for k in (0, -1):                                                    # hems at the vent and the skirt
            b.face([outer[k][i], outer[k][j], inner[k][j], inner[k][i]], 'uniform')
    # suspension lines to two risers, risers to the shoulders
    for i in range(0, n, sub):
        p = pt(i, 90, .03)
        s = -1 if p.x < 0 else 1
        b.rod(p, (s * .34, .02, -.20), .022, 'ring', 3)
    for s in (-1, 1):
        b.rod((s * .34, .02, -.20), (s * .24, .02, -.85), .05, 'uniform', 4)
    # the soldier: helmet, head, smock, harness, packs, arms up to the risers, legs together, jump boots, rifle
    b.turned([(-2.02, .24), (-1.75, .29), (-1.35, .33), (-1.00, .36), (-.88, .24), (-.82, .12)], (0, 0, 0), 'uniform', axis='z', n=12)
    b.turned([(-.86, .09), (-.72, .20), (-.56, .20), (-.46, .12)], (0, -.02, 0), 'skin', axis='z', n=10)
    b.turned([(-.62, .30), (-.56, .29), (-.40, .24), (-.28, .06)], (0, 0, 0), 'od', axis='z', n=12)
    b.box((0, .36, -1.40), (.56, .32, .70), 'canvas_k', bevel=.09)            # main pack
    b.box((0, -.36, -1.62), (.54, .26, .34), 'canvas_k', bevel=.08)           # reserve
    b.box((0, -.02, -1.92), (.62, .50, .16), 'leather', bevel=.05)            # belt
    for s in (-1, 1):
        b.rod((s * .16, -.33, -1.0), (s * .20, -.34, -1.9), .04, 'canvas_l', 4)
        b.rod((s * .34, 0, -1.05), (s * .52, -.10, -.86), .12, 'uniform', 6)  # upper arm
        b.rod((s * .52, -.10, -.86), (s * .27, .0, -.50), .09, 'uniform', 6)  # forearm
        b.turned([(-.09, .05), (0, .10), (.09, .05)], (s * .27, .0, -.48), 'skin', axis='z', n=6)
        b.rod((s * .18, 0, -1.95), (s * .20, -.16, -2.70), .16, 'uniform', 8, r1=.13)
        b.rod((s * .20, -.16, -2.70), (s * .19, -.04, -3.36), .13, 'uniform', 8, r1=.11)
        b.rod((s * .19, -.04, -3.30), (s * .19, -.04, -3.58), .13, 'leather', 8)
        b.box((s * .19, -.14, -3.60), (.22, .42, .16), 'leather', bevel=.06)
    b.rod((.42, -.20, -.95), (.46, -.14, -2.45), .055, 'steel_dark', 5)       # rifle
    b.rod((.45, -.16, -1.95), (.48, -.12, -2.55), .09, 'wood', 6)
    build('paratrooper', [b], .042, ao_dist=1.2, lift=.425)


build_all(dict(scout_plane=scout_plane, fighter=fighter, bomber=bomber, transport_plane=transport_plane,
               patrol_bomber=patrol_bomber, paratrooper=paratrooper))
