"""The older ships in the look of the newer kit (navykit.py): fishing boat, scout boat, galleon, warship (a
two-decker ship of the line), heavy cruiser, flak cruiser, minelayer and minesweeper.
Run: python3 build_ships.py -- <out dir> [name ...]

The kit's atlas is used as it is (one 'navy_atlas' material, shared with build_navy.py); the woods, paints
and sail cloths of the older ships are tints of its regions, multiplied into the occlusion vertex colours.
The owner colour ('owner_cloth') is only a masthead pennant and a small ensign at the stern.
1 = one map tile, Blender Z-up with the bow at -Y (+Z in the glb), starboard +X, waterline at z = 0."""
import math, sys
from contextlib import contextmanager
import navykit
from navykit import Ship                    # imports bpy, which provides mathutils
from mathutils import Vector

# region and tint (linear) of every surface
MAT = dict(
    oak=('wood', (1, .92, .85)), oak_light=('linen', (.42, .26, .13)), tar=('wood', (.22, .22, .24)),
    black=('dark', (1, 1, 1)), ochre=('linen', (.62, .38, .12)), red_wood=('linen', (.22, .06, .04)),
    deck=('linen', (.50, .38, .24)), teak=('linen', (.40, .32, .22)), sail=('linen', (1, .97, .90)),
    tan_sail=('linen', (.42, .17, .08)), rope=('dark', (1, .9, .75)), gilt=('bronze', (1, .95, .75)),
    glass=('windows', (.8, .8, .8)), copper=('rust', (1, 1, 1)), spar=('wood', (1, .9, .8)),
    net=('rust', (.55, .75, .60)), cork=('linen', (.55, .32, .14)), white=('linen', (.85, .88, .88)),
    hull=('hull', (.90, .94, .97)), paint=('paint', (1, 1, 1)), paint_dark=('paint', (.55, .60, .66)),
    plate=('nonskid', (1, 1, 1)), gun=('dark', (1, 1, 1)), mine=('dark', (.9, .9, .9)),
    canvas=('linen', (.50, .46, .36)), buoy=('linen', (.45, .13, .05)))

_kit_export = navykit.export

# modelled size -> size on the map
FIT = dict(fishing_boat=.89, scout_boat=.85, galleon=.93, warship=.91, cruiser=.96, flak_cruiser=.96, minelayer=.95,
           minesweeper=.93)


class Vessel(Ship):
    """a Ship whose faces carry a tint"""

    def __init__(self, name):
        super().__init__(name)
        self.tints, self._tint = [], (1, 1, 1)

    def face(self, ids, region, st=None, owner=False):
        tint = self._tint
        if region in MAT and not owner:
            region, tint = MAT[region]
        self.tints.append((1, 1, 1) if owner else tint)
        super().face(ids, region, st, owner)

    def finish(self, **kw):
        k = FIT[self.name]                      # the hull with its spars, centred on the tile
        ys = [v[1] for v in self.verts]
        mid = (min(ys) + max(ys)) / 2
        self.verts = [(x * k, (y - mid) * k, z * k) for x, y, z in self.verts]

        def tinted(ob, name):
            col = ob.data.color_attributes['Color']
            for p, t in zip(ob.data.polygons, self.tints):
                for li in p.loop_indices:
                    a = col.data[li].color
                    col.data[li].color = (a[0] * t[0], a[1] * t[1], a[2] * t[2], 1)
            tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            print(f'{name}: triangles {tris}')
            _kit_export(ob, name)
        navykit.export = tinted
        super().finish(**kw)


# ------------------------------------------------------------------ general helpers
def lerp_table(st, y):
    for a, b in zip(st, st[1:]):
        if a[0] <= y <= b[0] and b[0] > a[0]:
            return [p + (q - p) * (y - a[0]) / (b[0] - a[0]) for p, q in zip(a, b)]
    return list(st[0] if y < st[0][0] else st[-1])


def wire(K, p0, p1, r=.0009, mat='rope'):
    K.tube(p0, p1, r, r, mat, 3, caps=False)


def pennant(K, x, y, z, length=.085, h=.020):
    """owner streamer flying aft from a masthead"""
    pts = [(x, y + length * k / 4, z - h * .28 * k / 4 + .004 * math.sin(k * 1.9)) for k in range(5)]
    for k in range(4):
        a, b = pts[k], pts[k + 1]
        K.plate([(a[0] + .004 * math.sin(k * 1.6), a[1], a[2]), (b[0] + .004 * math.sin((k + 1) * 1.6), b[1], b[2]),
                 (b[0] + .004 * math.sin((k + 1) * 1.6), b[1], b[2] - h * (1 - .8 * (k + 1) / 4)),
                 (a[0] + .004 * math.sin(k * 1.6), a[1], a[2] - h * (1 - .8 * k / 4))], 'dark', owner=True)


def ensign(K, y, z, length=.045, h=.030, staff=.055):
    """small owner flag on a staff at the stern"""
    wire(K, (0, y, z), (0, y + .012, z + staff), .0016, 'spar')
    top = (0, y + .012, z + staff)
    K.plate([top, (.003, top[1] + length, top[2] - .006), (-.002, top[1] + length * .95, top[2] - h - .006),
             (0, top[1] - .005, top[2] - h)], 'dark', owner=True)


# ------------------------------------------------------------------ wooden hulls
def wooden_hull(K, st, strakes, deck='deck', bulwark=.020, keel=-.030, rail='spar', transom='oak'):
    """st: (y, half beam, height of the rail, half beam at the rail as a fraction); strakes: the materials
    of the planking from the waterline up (equal heights); below it the bottom. Returns a function y -> station."""
    y0, y1 = st[0][0], st[-1][0]
    n = len(strakes)
    rings = []
    for y, w, top, th in st:
        half = [(0.0, keel), (w * .55, keel * .8), (w * .86, -.012), (w * .97, .006)]
        for k in range(1, n + 1):
            f = k / n
            x = w * (1 - (1 - th) * max(0, f - .35) / .65) if f > .35 else w * (.97 + .03 * f / .35)
            half.append((x, .006 + (top - .006) * f))
        rings.append(half)

    def st_uv(p, v):
        return ((p[1] - y0) / (y1 - y0), v)
    ids = {sg: [[K.v((sg * x, st[i][0], z)) for x, z in r] for i, r in enumerate(rings)] for sg in (-1, 1)}
    mats = ['copper', 'copper', 'black'] + list(strakes)
    for sg in (-1, 1):
        for A, B in zip(ids[sg], ids[sg][1:]):
            for j in range(len(A) - 1):
                q = [A[j], A[j + 1], B[j + 1], B[j]]
                if sg < 0:
                    q = q[::-1]
                v = (j % 8) / 8
                sts = [st_uv(K.verts[i], v + (.125 if i in (A[j + 1], B[j + 1]) else 0)) for i in q]
                K.face(q, mats[j], sts)
    for end, i in ((0, 0), (1, -1)):                      # stem and transom, strake by strake
        for j in range(len(mats)):
            a, b = ids[-1][i], ids[1][i]
            q = [a[j], b[j], b[j + 1], a[j + 1]]
            if not end:
                q = q[::-1]
            if Vector(K.verts[q[0]]) == Vector(K.verts[q[1]]):
                continue
            K.face(q, mats[j] if not end or j < 3 else transom, [(0, 0), (.4, 0), (.4, .125), (0, .125)])
    # rail cap, inner bulwark and deck
    inner = []
    for y, w, top, th in st:
        xt = w * th if strakes else w
        inner.append([(max(xt - .009, .001), y, top), (max(xt - .009, .001), y, top - bulwark)])
    for sg in (-1, 1):
        iv = [[K.v((sg * p[0], p[1], p[2])) for p in r] for r in inner]
        for k in range(len(st) - 1):
            a, b = ids[sg][k][-1], ids[sg][k + 1][-1]
            K.face([a, b, iv[k + 1][0], iv[k][0]], rail)
            K.face([iv[k][0], iv[k + 1][0], iv[k + 1][1], iv[k][1]], 'oak')
    for k in range(len(st) - 1):
        a, b = inner[k][1], inner[k + 1][1]
        K.plate([(-a[0], a[1], a[2]), (a[0], a[1], a[2]), (b[0], b[1], b[2]), (-b[0], b[1], b[2])], deck,
                [(0, (a[1] - y0) / (y1 - y0)), (1, (a[1] - y0) / (y1 - y0)), (1, (b[1] - y0) / (y1 - y0)), (0, (b[1] - y0) / (y1 - y0))])

    def at(y):
        _, w, top, th = lerp_table(st, y)
        return w, top, w * th
    return at


def smooth_st(st, k=2):
    """k steps between the stations with a Catmull-Rom curve (steps in the deck stay sharp)"""
    out = []
    for i in range(len(st) - 1):
        a, b = st[i], st[i + 1]
        p, q = st[max(i - 1, 0)], st[min(i + 2, len(st) - 1)]
        if b[0] - a[0] < .004:
            out.append(a)
            continue
        for s in range(k):
            t = s / k
            vals = [.5 * (2 * a[c] + (b[c] - p[c]) * t + (2 * p[c] - 5 * a[c] + 4 * b[c] - q[c]) * t * t
                          + (-p[c] + 3 * a[c] - 3 * b[c] + q[c]) * t ** 3) for c in (1, 2, 3)]
            if abs(a[2] - p[2]) > .02 and p[0] > a[0] - .004 or abs(q[2] - b[2]) > .02 and q[0] < b[0] + .004:
                vals[1] = a[2] + (b[2] - a[2]) * t                       # no overshoot next to a step
            out.append((a[0] + (b[0] - a[0]) * t, max(vals[0], .002), vals[1], vals[2]))
    out.append(st[-1])
    return out


# ------------------------------------------------------------------ rig
def mast(K, y, z0, z_top, r=.009, top=None, mat='spar'):
    """pole mast; `top` = height of the platform of the lower mast"""
    if top:
        K.tube((0, y, z0), (0, y, top + .025), r, r * .85, mat, 8)
        K.tube((0, y - r, top), (0, y - r, z_top), r * .62, r * .32, mat, 6)
        K.box((0, y - r * .4, top), (r * 4.6, r * 3.4, .007), 'tar', chamfer=.001)
    else:
        K.tube((0, y, z0), (0, y, z_top), r, r * .5, mat, 8)


def shrouds(K, y, z, x, z_rail, n=3, spread=.018, ratlines=3):
    for sg in (-1, 1):
        top = (sg * .008, y, z)
        feet = [(sg * x, y + .006 + spread * k, z_rail) for k in range(n)]
        for f in feet:
            wire(K, top, f, .001)
        for i in range(1, ratlines + 1):
            f = i / (ratlines + 1)
            a, b = Vector(feet[0]).lerp(Vector(top), f), Vector(feet[-1]).lerp(Vector(top), f)
            wire(K, a, b, .0006)


def square_sail(K, y, z_yard, drop, head, foot, belly=.022, mat='sail', nu=6, nv=4):
    """a set square sail: yard, head narrower than the arched foot, bellied towards the bow"""
    K.tube((-head / 2 - .016, y, z_yard), (0, y, z_yard), .0022, .0038, 'spar', 6, caps=False)
    K.tube((0, y, z_yard), (head / 2 + .016, y, z_yard), .0038, .0022, 'spar', 6, caps=False)
    ids = []
    for j in range(nv + 1):
        t = j / nv                                              # 0 at the foot
        w = foot + (head - foot) * t
        row = []
        for i in range(nu + 1):
            u = i / nu - .5
            arch = drop * .09 * (1 - 4 * u * u) * (1 - t)
            b = belly * (1 - 4 * u * u * .8) * math.sin(math.pi * (.08 + .75 * (1 - t)))
            row.append(K.v((u * w, y - .003 - b * (1 - t * t), z_yard - drop * (1 - t) - .002 + arch)))
        ids.append(row)
    for j in range(nv):
        for i in range(nu):
            K.face([ids[j][i], ids[j][i + 1], ids[j + 1][i + 1], ids[j + 1][i]], mat,
                   [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)])


def cloth(K, corners, belly, mat='sail', n=5, normal=(1, 0, 0)):
    """sail between four corners (lower fore, lower aft, upper aft, upper fore); upper corners may coincide"""
    a, b, c, d = [Vector(p) for p in corners]
    nrm = Vector(normal).normalized()
    ids = []
    tri = (c - d).length < 1e-5
    for j in range(n + 1):
        t = j / n
        if tri and j == n:
            ids.append([K.v(c)] * (n + 1))
            continue
        lo, hi = a.lerp(d, t), b.lerp(c, t)
        ids.append([K.v(lo.lerp(hi, i / n) + nrm * belly * math.sin(math.pi * i / n) * math.sin(math.pi * (.15 + .75 * t)))
                    for i in range(n + 1)])
    for j in range(n):
        for i in range(n):
            q = [ids[j][i], ids[j][i + 1], ids[j + 1][i + 1], ids[j + 1][i]]
            st = [(i / n, j / n), ((i + 1) / n, j / n), ((i + 1) / n, (j + 1) / n), (i / n, (j + 1) / n)]
            if tri and j == n - 1:
                q, st = q[:3], st[:3]
            K.face(q, mat, st)


def gunports(K, at, ys, z, lids=True, gun=.014):
    """square ports with a muzzle; the lid is open above"""
    for y in ys:
        w = at(y)[0]
        for sg in (-1, 1):
            x = sg * (at(y)[0] * .998 + .0012)
            K.plate([(x, y - .008, z - .008), (x, y + .008, z - .008), (x, y + .008, z + .008), (x, y - .008, z + .008)], 'black')
            K.tube((x, y, z - .001), (x + sg * gun, y, z - .001), .0038, .0030, 'gun', 5)
            if lids:
                K.plate([(x, y - .0085, z + .009), (x, y + .0085, z + .009), (x + sg * .009, y + .0085, z + .015),
                         (x + sg * .009, y - .0085, z + .015)], 'red_wood')


def windows(K, y, z, width, n, h=.018, face=1, gilt=True):
    """a row of stern windows on the plane y"""
    w = width / n
    for i in range(n):
        x = -width / 2 + w * (i + .5)
        K.plate([(x - w * .33, y + .0015 * face, z), (x + w * .33, y + .0015 * face, z),
                 (x + w * .33, y + .0015 * face, z + h), (x - w * .33, y + .0015 * face, z + h)], 'glass',
                [(.1, 0), (.14, 0), (.14, 1), (.1, 1)])
    if gilt:
        for zz in (z - .005, z + h + .005):
            K.box((0, y + .002 * face, zz), (width + .008, .005, .0045), 'gilt', chamfer=.0008)


def rowboat(K, x, y, z, length, width=.030):
    out = [(x, y - length / 2), (x + width * .42, y - length * .22), (x + width / 2, y + length * .18), (x + width * .34, y + length / 2),
           (x - width * .34, y + length / 2), (x - width / 2, y + length * .18), (x - width * .42, y - length * .22)]
    K.prism(out, z, z + width * .45, 'oak_light', top='canvas', inset=width * .12)


def barrel(K, x, y, z, r=.010, h=.022):
    K.tube((x, y, z), (x, y, z + h / 2), r * .85, r, 'oak_light', 8, caps=False)
    K.tube((x, y, z + h / 2), (x, y, z + h), r, r * .85, 'oak_light', 8)


def hatch(K, y, z, w, l):
    K.box((0, y, z + .004), (w, l, .008), 'oak', chamfer=.001)
    K.box((0, y, z + .0095), (w * .8, l * .8, .003), 'black', chamfer=.0006)


# ------------------------------------------------------------------ fishing boat: a two-masted sailing drifter
def fishing_boat():
    K = Vessel('fishing_boat')
    st = smooth_st([(-.275, .006, .105, .9), (-.235, .045, .094, .95), (-.16, .082, .080, .96), (-.04, .100, .070, .95),
                    (.09, .100, .068, .95), (.19, .086, .074, .95), (.255, .058, .084, .95)], 3)
    at = wooden_hull(K, st, ['tar', 'tar', 'tar', 'ochre', 'oak'], bulwark=.018, keel=-.030, transom='tar')
    deck = lambda y: at(y)[1] - .018
    wire(K, (0, -.276, -.01), (0, -.276, .122), .004, 'spar')                  # stem post
    K.box((0, .268, .02), (.006, .026, .085), 'oak', chamfer=.001)             # rudder
    wire(K, (0, .262, .08), (0, .19, .085), .003, 'spar')                      # tiller
    # fish hold, net heap with cork floats, barrels, capstan
    hatch(K, -.035, deck(-.035), .074, .075)
    z = deck(.085)                                                            # drift net heaped low, corks on it
    heap = [(-.052, .040), (-.012, .026), (.036, .044), (.050, .082), (.030, .126), (-.020, .132), (-.058, .100)]
    K.prism(heap, z, z + .012, 'net', inset=.008)
    top = [(x * .62, .082 + (y - .082) * .6) for x, y in heap]
    K.prism(top, z + .011, z + .021, 'net', inset=.010)
    for k in range(3):                                                        # the head rope in loops over it
        y = .056 + .026 * k
        pts = [(-.052, y, z + .010), (-.026, y + .010, z + .023), (.008, y - .006, z + .024), (.046, y + .006, z + .011)]
        for p0, p1 in zip(pts, pts[1:]):
            wire(K, p0, p1, .0016, 'rope')
        for p0 in pts[1:3]:
            K.tube((p0[0] - .004, p0[1], p0[2] + .002), (p0[0] + .004, p0[1] + .002, p0[2] + .002), .0036, .0036, 'cork', 5)
    for x, y in ((-.052, -.105), (-.030, -.125), (.050, -.090)):
        barrel(K, x, y, deck(y))
    K.tube((.035, -.150, deck(-.15)), (.035, -.150, deck(-.15) + .022), .010, .007, 'oak', 8)
    K.box((0, .165, deck(.165) + .022), (.062, .058, .044), 'oak_light')       # deckhouse
    K.box((0, .165, deck(.165) + .048), (.072, .068, .008), 'tar')
    K.plate([(-.012, .1350, deck(.165) + .004), (.012, .1350, deck(.165) + .004), (.012, .1350, deck(.165) + .036),
             (-.012, .1350, deck(.165) + .036)], 'black')
    # fore mast with a standing lug sail in tanned canvas, mizzen aft, bowsprit and jib
    mast(K, -.105, deck(-.105), .475, .0095)
    wire(K, (.012, -.175, .385), (.012, .055, .455), .0038, 'spar')
    cloth(K, [(.012, -.160, .140), (.012, .030, .130), (.012, .052, .452), (.012, -.170, .384)], .030, 'tan_sail', 6)
    wire(K, (0, -.262, .100), (0, -.345, .130), .004, 'spar')
    cloth(K, [(-.004, -.340, .128), (-.004, -.135, .125), (-.004, -.107, .430), (-.004, -.107, .430)], .016, 'tan_sail', 5)
    mast(K, .212, deck(.212), .330, .006)
    wire(K, (-.010, .175, .260), (-.010, .285, .315), .0028, 'spar')
    cloth(K, [(-.010, .178, .130), (-.010, .285, .128), (-.010, .283, .312), (-.010, .176, .262)], -.016, 'tan_sail', 4)
    wire(K, (0, .262, .083), (0, .292, .130), .0025, 'spar')
    for p in ((0, -.345, .130), (.085, -.02, .072), (-.085, -.02, .072)):
        wire(K, (0, -.105, .465), p)
    pennant(K, 0, -.105, .480, .07, .018)
    ensign(K, .250, .084, .040, .026, .048)
    K.finish()


# ------------------------------------------------------------------ scout boat: a gaff cutter
def scout_boat():
    K = Vessel('scout_boat')
    st = smooth_st([(-.250, .004, .092, .95), (-.190, .040, .076, .97), (-.085, .074, .061, .97), (.04, .082, .056, .97),
                    (.15, .072, .060, .95), (.235, .046, .070, .95)], 3)
    at = wooden_hull(K, st, ['oak', 'oak', 'oak', 'white', 'oak_light'], bulwark=.012, keel=-.030)
    deck = lambda y: at(y)[1] - .012
    K.box((0, .262, .025), (.006, .030, .080), 'oak', chamfer=.001)
    wire(K, (0, .250, .082), (0, .150, .074), .003, 'spar')
    K.box((0, .040, deck(.04) + .014), (.064, .105, .028), 'oak_light', taper=.9)
    K.box((0, .040, deck(.04) + .031), (.066, .105, .007), 'canvas')
    for sg in (-1, 1):
        for y in (.012, .066):
            K.box((sg * .0315, y, deck(.04) + .016), (.003, .020, .012), 'black', chamfer=.0005)
    hatch(K, -.115, deck(-.115), .044, .050)
    for sg in (-1, 1):
        K.tube((sg * .040, -.040, deck(-.04) + .012), (sg * .040, -.005, deck(-.04) + .012), .006, .005, 'gun', 7)   # swivel guns
        wire(K, (sg * .040, -.022, deck(-.04)), (sg * .040, -.022, deck(-.04) + .012), .003, 'black')
    barrel(K, -.035, .130, deck(.13)); barrel(K, .034, .145, deck(.145))
    zm, ym = .640, -.050
    mast(K, ym, deck(ym), zm, .009, top=.455)
    wire(K, (0, -.245, .088), (0, -.385, .128), .0052, 'spar')                   # bowsprit
    wire(K, (0, ym + .006, .150), (0, .285, .158), .0042, 'spar')                # boom
    wire(K, (0, ym + .006, .385), (0, .165, .500), .0035, 'spar')                # gaff
    cloth(K, [(0, ym + .008, .154), (0, .278, .162), (0, .163, .496), (0, ym + .008, .384)], .030, 'sail', 7)
    cloth(K, [(0, ym + .008, .400), (0, .158, .508), (.0, ym + .004, .600), (0, ym + .004, .600)], .012, 'sail', 5)
    cloth(K, [(.004, -.240, .120), (.004, -.075, .120), (.004, ym - .01, .450), (.004, ym - .01, .450)], .022, 'sail', 5)
    cloth(K, [(-.004, -.378, .138), (-.004, -.215, .140), (-.004, ym - .014, .560), (-.004, ym - .014, .560)], .026, 'sail', 5)
    wire(K, (0, ym, .625), (0, -.385, .128)); wire(K, (0, ym, .625), (0, .250, .075)); wire(K, (0, -.385, .128), (0, -.246, .02))
    wire(K, (0, .165, .500), (0, ym, .620), .0007); wire(K, (0, .278, .162), (0, .165, .500), .0007)
    shrouds(K, ym, .455, .080, .058, 3, .016, 4)
    pennant(K, 0, ym - .009, zm + .008, .085, .019)
    ensign(K, .232, .070, .040, .027, .046)
    K.finish()


# ------------------------------------------------------------------ galleon
def galleon():
    K = Vessel('galleon')
    st = smooth_st([
        (-.345, .012, .150, .9), (-.315, .060, .160, .80), (-.292, .078, .168, .76), (-.291, .079, .186, .74),
        (-.215, .112, .176, .74), (-.190, .118, .172, .74), (-.189, .118, .130, .80),                # break of the forecastle
        (-.060, .132, .118, .80), (.070, .130, .122, .80), (.084, .129, .123, .80), (.085, .129, .178, .72),  # waist, quarterdeck
        (.215, .112, .196, .68), (.230, .109, .198, .67), (.231, .109, .248, .62),                   # poop
        (.345, .074, .286, .58)], 2)
    at = wooden_hull(K, st, ['oak', 'black', 'oak', 'oak', 'black', 'oak_light', 'red_wood'], bulwark=.022)
    deck = lambda y: at(y)[1] - .022
    gunports(K, at, [-.14 + .056 * i for i in range(6)], .062)
    gunports(K, at, [.135, .19, .25], .112, lids=False, gun=.010)
    for y, z in ((-.25, .110),):
        gunports(K, at, [y], z, lids=False, gun=.010)
    # stern: gallery windows, gilt mouldings, lanterns, rudder; beakhead at the bow
    w, top, xt = at(.345)
    windows(K, .346, .128, .102, 5, .026)
    windows(K, .346, .190, .084, 4, .024)
    K.box((0, .346, .268), (.040, .006, .020), 'gilt')
    for x in (-.030, .030):
        wire(K, (x, .342, top), (x, .358, top + .034), .002, 'spar')
        K.box((x, .358, top + .044), (.012, .012, .018), 'gilt', taper=.6)
    K.box((0, .356, .040), (.008, .030, .130), 'oak', chamfer=.001)
    for sg in (-1, 1):                                                                     # quarter galleries
        K.box((sg * (at(.30)[0] * .97), .300, .165), (.024, .068, .040), 'oak_light', taper=.8)
        K.box((sg * (at(.30)[0] * .97), .300, .192), (.028, .074, .010), 'gilt', taper=.7)
        K.box((sg * (at(.30)[0] * .97 + .012), .300, .166), (.002, .048, .018), 'glass', chamfer=.0003)
    K.solid([(0, -.335, .092), (0, -.455, .160), (0, -.445, .178), (0, -.335, .146)], .016, 'red_wood')
    K.tube((0, -.445, .166), (0, -.465, .196), .007, .003, 'gilt', 6)
    for sg in (-1, 1):
        wire(K, (sg * .052, -.310, .150), (0, -.440, .170), .0032, 'oak_light')
        K.box((sg * .070, -.296, .148), (.010, .014, .016), 'black')                        # hawse holes / cathead
        wire(K, (sg * .080, -.262, .170), (sg * .122, -.285, .178), .0042, 'spar')
        wire(K, (sg * .118, -.283, .174), (sg * .118, -.283, .110), .003, 'black')          # anchor
        wire(K, (sg * .100, -.283, .118), (sg * .136, -.283, .118), .003, 'black')
    # decks: hatches, boat, rails
    hatch(K, -.110, deck(-.11), .070, .055)
    rowboat(K, 0, -.005, deck(0) + .006, .115, .050)
    hatch(K, .055, deck(.055), .050, .030)
    for y in (-.189, .085, .231):
        _, top_, xt_ = at(y + (.002 if y > 0 else -.002))
        z = top_
        for k in range(7):
            x = -xt_ + .01 + (2 * xt_ - .02) * k / 6
            wire(K, (x, y, z - .022), (x, y, z + .004), .0018, 'oak_light')
        wire(K, (-xt_, y, z + .004), (xt_, y, z + .004), .0026, 'gilt')
    # bowsprit with spritsail, fore and main with courses, topsails and topgallant, lateen mizzen
    wire(K, (0, -.300, .165), (0, -.520, .300), .0068, 'spar')
    square_sail(K, -.455, .240, .085, .130, .145, .016, nu=5, nv=3)
    for y, z0, plat, ztop, sails in (
            (-.205, .150, .435, .715, [(.425, .220, .185, .225, .030), (.610, .135, .120, .165, .024)]),
            (.015, .098, .490, .800, [(.480, .265, .220, .268, .034), (.690, .155, .140, .195, .028), (.785, .070, .085, .120, .014)])):
        mast(K, y, z0, ztop, .011, top=plat)
        for zy, drop, head, foot, belly in sails:
            square_sail(K, y - .017, zy, drop, head, foot, belly)
        _, rail_z, xt_ = at(y + .02)
        shrouds(K, y, plat, at(y + .02)[0], rail_z - .02, 4, .016, 4)
        for sg in (-1, 1):
            wire(K, (sg * .006, y - .01, ztop - .05), (sg * .040, y, plat), .0007)
    y = .200
    mast(K, y, deck(y), .590, .008, top=.415)
    wire(K, (.010, .075, .265), (.010, .345, .575), .0042, 'spar')
    cloth(K, [(.010, .115, .305), (.010, .345, .325), (.010, .342, .568), (.010, .342, .568)], .022, 'sail', 6)
    shrouds(K, y, .415, at(.22)[0], at(.22)[1] - .02, 3, .014, 3)
    # stays
    wire(K, (0, -.205, .690), (0, -.515, .298)); wire(K, (0, -.205, .450), (0, -.400, .228))
    wire(K, (0, .015, .780), (0, -.205, .450)); wire(K, (0, .015, .500), (0, -.200, .172))
    wire(K, (0, .200, .570), (0, .015, .500)); wire(K, (0, .200, .585), (0, .340, .268))
    pennant(K, 0, .004, .806, .13, .022)
    pennant(K, 0, -.216, .720, .065, .015)
    ensign(K, .338, .270, .055, .040, .075)
    K.finish()


# ------------------------------------------------------------------ warship: a two-decker ship of the line
def warship():
    K = Vessel('warship')
    st = smooth_st([
        (-.340, .010, .158, .9), (-.310, .066, .165, .80), (-.250, .106, .166, .78), (-.180, .124, .160, .78),
        (-.060, .132, .154, .78), (.080, .132, .154, .78), (.170, .124, .160, .77), (.171, .124, .186, .75),
        (.260, .110, .195, .73), (.345, .082, .206, .70)], 3)
    at = wooden_hull(K, st, ['tar', 'ochre', 'tar', 'ochre', 'tar', 'tar'], bulwark=.020)
    deck = lambda y: at(y)[1] - .020
    gunports(K, at, [-.232 + .048 * i for i in range(11)], .0436)
    gunports(K, at, [-.208 + .048 * i for i in range(11)], .0935, lids=False, gun=.012)
    w, top, xt = at(.345)
    windows(K, .346, .085, .120, 6, .022)
    windows(K, .346, .140, .108, 5, .022)
    for x in (-.035, 0, .035):
        wire(K, (x, .343, top), (x, .354, top + .024), .0017, 'spar')
        K.box((x, .354, top + .030), (.009, .009, .013), 'gilt', taper=.65)
    K.box((0, .356, .030), (.008, .028, .120), 'tar', chamfer=.001)
    K.solid([(0, -.335, .090), (0, -.420, .135), (0, -.400, .160), (0, -.335, .150)], .014, 'tar')
    K.tube((0, -.405, .145), (0, -.428, .178), .007, .004, 'white', 6)                     # figurehead
    for sg in (-1, 1):
        wire(K, (sg * .086, -.270, .158), (sg * .130, -.295, .168), .0042, 'tar')
        wire(K, (sg * .126, -.293, .164), (sg * .126, -.293, .100), .003, 'black')
        wire(K, (sg * .108, -.293, .106), (sg * .144, -.293, .106), .003, 'black')
    hatch(K, -.150, deck(-.15), .070, .060)
    rowboat(K, -.026, -.020, deck(0) + .010, .125, .040)
    rowboat(K, .026, -.020, deck(0) + .010, .105, .036)
    for y in (-.09, .05):
        K.box((0, y, deck(y) + .008), (.130, .008, .006), 'spar')
    hatch(K, .115, deck(.115), .056, .040)
    K.tube((0, .235, deck(.235)), (0, .235, deck(.235) + .020), .008, .008, 'oak', 8)     # wheel
    K.tube((0, .248, deck(.248) + .022), (0, .254, deck(.248) + .022), .016, .016, 'oak_light', 10)
    for y in (-.25, -.12, -.06, .06, .12, .27):                                            # carronades
        for sg in (-1, 1):
            x = sg * (at(y)[2] - .022)
            K.tube((x, y, deck(y) + .009), (x + sg * .024, y, deck(y) + .011), .0055, .0042, 'gun', 6)
    # bowsprit, headsails, three masts with courses, topsails and topgallants, spanker
    wire(K, (0, -.300, .160), (0, -.545, .300), .0068, 'spar')
    for y, z0, plat, ztop, sails in (
            (-.195, .130, .420, .735, [(.405, .175, .190, .220, .026), (.585, .150, .140, .185, .026), (.690, .082, .092, .132, .016)]),
            (.015, .120, .455, .815, [(.440, .200, .215, .248, .030), (.645, .170, .158, .212, .030), (.758, .090, .104, .150, .018)]),
            (.215, .165, .395, .665, [(.530, .115, .120, .160, .022), (.622, .070, .082, .114, .014)])):
        mast(K, y, z0, ztop, .011, top=plat)
        for zy, drop, head, foot, belly in sails:
            square_sail(K, y - .017, zy, drop, head, foot, belly)
        shrouds(K, y, plat, at(y + .02)[0], at(y + .02)[1] - .018, 4, .015, 4)
    wire(K, (0, .222, .345), (0, .360, .420), .0032, 'spar'); wire(K, (0, .222, .215), (0, .385, .222), .0036, 'spar')
    cloth(K, [(0, .224, .220), (0, .378, .228), (0, .357, .416), (0, .224, .343)], .022, 'sail', 5)
    cloth(K, [(.004, -.420, .230), (.004, -.270, .215), (.004, -.208, .560), (.004, -.208, .560)], .022, 'sail', 5)
    cloth(K, [(-.004, -.530, .295), (-.004, -.350, .260), (-.004, -.208, .680), (-.004, -.208, .680)], .026, 'sail', 5)
    wire(K, (0, -.205, .720), (0, -.540, .298)); wire(K, (0, -.205, .440), (0, -.380, .210))
    wire(K, (0, .015, .800), (0, -.195, .430)); wire(K, (0, .215, .650), (0, .015, .470)); wire(K, (0, .215, .655), (0, .345, .200))
    pennant(K, 0, .004, .822, .135, .022)
    ensign(K, .340, .195, .060, .042, .075)
    K.finish()


# ------------------------------------------------------------------ steel ships
def steel_hull(K, st, deck='teak', keel=-.030):
    """st: (y, half beam at the waterline, at the deck, deck height); a step in the height makes a break deck"""
    y0, y1 = st[0][0], st[-1][0]
    rings = []
    for y, w, wt, top in st:
        half = [(w * .55, keel), (w * .93, -.014), (w, .002), (w + (wt - w) * .45, top * .55), (wt, top)]
        rings.append([(-x, y, z) for x, z in reversed(half)] + [(x, y, z) for x, z in half])
    ids = [[K.v(p) for p in r] for r in rings]

    def uv(i):
        p = K.verts[i]
        return ((p[1] - y0) / (y1 - y0), (p[2] + .030) / .125)
    for A, B in zip(ids, ids[1:]):
        for j in range(len(A) - 1):
            q = [A[j], A[j + 1], B[j + 1], B[j]]
            K.face(q, 'hull', [uv(i) for i in q])
        a, b = K.verts[A[0]], K.verts[B[0]]
        K.face([A[0], B[0], B[-1], A[-1]], deck,
               [(0, (a[1] - y0) / (y1 - y0)), (0, (b[1] - y0) / (y1 - y0)), (1, (b[1] - y0) / (y1 - y0)), (1, (a[1] - y0) / (y1 - y0))])
    for ring in (ids[0], ids[-1][::-1]):
        K.face(ring, 'hull', [((K.verts[i][0] + .1) * 2, (K.verts[i][2] + .030) / .125) for i in ring])

    def at(y):
        _, w, wt, top = lerp_table(st, y)
        return wt, top
    return at


def railing(K, at, y_from, y_to, n, h=.011):
    for sg in (-1, 1):
        pts = []
        for i in range(n + 1):
            y = y_from + (y_to - y_from) * i / n
            x, z = at(y)
            pts.append((sg * max(x - .003, .001), y, z))
        for p in pts:
            K.tube(p, (p[0], p[1], p[2] + h), .0007, .0007, 'paint', 3, caps=False)
        for a, b in zip(pts, pts[1:]):
            wire(K, (a[0], a[1], a[2] + h), (b[0], b[1], b[2] + h), .0007, 'paint')


def turret(K, y, z, facing, s=1.0, guns=2, barbette=.012, length=.085):
    """gun turret: barbette, faceted house with sloped face, barrels; facing -1 towards the bow"""
    f = facing
    K.tube((0, y, z - .004), (0, y, z + barbette), .030 * s, .029 * s, 'paint', 12)
    zb = z + barbette
    w, back, front = .033 * s, .034 * s, .032 * s
    low = [(-w * .55, y + f * front), (w * .55, y + f * front), (w, y + f * front * .4), (w, y - f * back * .7),
           (w * .7, y - f * back), (-w * .7, y - f * back), (-w, y - f * back * .7), (-w, y + f * front * .4)]
    A = [K.v((x, yy, zb)) for x, yy in low]
    B = [K.v((x * .86, y + (yy - y) * (.66 if (yy - y) * f > 0 else .94), zb + .026 * s)) for x, yy in low]
    for i in range(8):
        j = (i + 1) % 8
        K.face([A[i], A[j], B[j], B[i]], 'paint')
    K.face(B, 'paint'); K.face(A[::-1], 'paint')
    K.box((0, y - f * back * .45, zb + .028 * s), (w * 2.25, .008 * s, .008 * s), 'paint_dark', chamfer=.001)
    for i in range(guns):
        x = (i - (guns - 1) / 2) * .0185 * s
        K.tube((x, y + f * front * .65, zb + .012 * s), (x, y + f * front * 1.25, zb + .014 * s), .0058 * s, .0046 * s, 'paint', 6)
        K.tube((x, y + f * front * 1.2, zb + .014 * s), (x, y + f * (front + length * s), zb + .017 * s), .0034 * s, .0026 * s, 'gun', 6)


def funnel(K, y, z, h, rx, ry, rake=.018):
    n = 14

    def ring(t, k=1.0):
        return [(rx * k * math.cos(2 * math.pi * i / n), y + rake * t + ry * k * math.sin(2 * math.pi * i / n), z + h * t)
                for i in range(n)]
    for (t0, k0, t1, k1, m) in ((0, 1.08, .82, .96, 'paint'), (.82, 1.03, .88, 1.03, 'paint_dark'), (.88, .94, 1.0, .92, 'black')):
        A = [K.v(p) for p in ring(t0, k0)]; B = [K.v(p) for p in ring(t1, k1)]
        for i in range(n):
            j = (i + 1) % n
            K.face([A[i], A[j], B[j], B[i]], m)
        K.face(B, 'black' if m == 'black' else m)
    wire(K, (0, y - ry * 1.05, z + .01), (0, y - ry * 1.02 + rake * .7, z + h * .75), .0022, 'paint')   # steam pipe


def aa(K, x, y, z, guns=2, r=.012):
    """light flak in its tub, muzzles outboard and up"""
    sx = 1 if x > 0 else -1 if x < 0 else 0
    K.tube((x, y, z - .003), (x, y, z + .007), r, r * 1.05, 'paint', 8, caps=False)
    K.tube((x, y, z - .003), (x, y, z + .001), r, r, 'plate', 8)
    K.box((x, y, z + .006), (.010, .010, .008), 'paint_dark', chamfer=.001)
    d = Vector((sx if sx else 0, 0 if sx else -1, .65)).normalized()
    side = Vector((0, 1, 0)) if sx else Vector((1, 0, 0))
    for i in range(guns):
        p = Vector((x, y, z + .009)) + side * (i - (guns - 1) / 2) * .0045
        K.tube(p, p + d * .027, .0016, .0012, 'gun', 4)


def director(K, x, y, z, s=1.0):
    K.tube((x, y, z), (x, y, z + .010 * s), .008 * s, .008 * s, 'paint', 8)
    K.box((x, y, z + .017 * s), (.022 * s, .020 * s, .014 * s), 'paint', taper=.8)
    K.box((x, y - .002, z + .019 * s), (.042 * s, .006 * s, .006 * s), 'paint_dark', chamfer=.001)


def tripod(K, y, z, h, spread=.026):
    K.tube((0, y, z), (0, y, z + h), .0036, .0022, 'paint', 6)
    for x in (-spread, spread):
        K.tube((x, y + .030, z), (0, y, z + h * .7), .0025, .002, 'paint', 4)


def radar(K, x, y, z, w, h):
    """bedspring aerial: an open frame"""
    for k in range(4):
        wire(K, (x - w / 2, y, z + h * k / 3), (x + w / 2, y, z + h * k / 3), .0009, 'paint_dark')
    for k in range(6):
        wire(K, (x - w / 2 + w * k / 5, y, z), (x - w / 2 + w * k / 5, y, z + h), .0009, 'paint_dark')


def foredeck(K, at, y):
    """anchor chains, capstans and breakwater on the bow"""
    for sg in (-1, 1):
        a = (sg * .012, y + .045, at(y + .045)[1] + .0015)
        b = (sg * at(y - .02)[0] * .6, y - .02, at(y - .02)[1] + .0015)
        wire(K, a, b, .0016, 'black')
        K.tube((a[0], a[1], a[2]), (a[0], a[1], a[2] + .008), .006, .005, 'paint_dark', 8)
        K.solid([(0, y + .072, at(y + .072)[1]), (sg * at(y + .09)[0] * .75, y + .098, at(y + .098)[1]),
                 (sg * at(y + .09)[0] * .75, y + .098, at(y + .098)[1] + .012), (0, y + .072, at(y + .072)[1] + .012)], .003, 'paint')


def raft(K, x, y, z):
    K.tube((x, y - .016, z), (x, y + .016, z), .0048, .0048, 'canvas', 6)


def steel_flags(K, y, z, stern_y, stern_z):
    pennant(K, 0, y, z, .075, .018)
    ensign(K, stern_y, stern_z, .044, .028, .050)


# ------------------------------------------------------------------ cruiser: a heavy cruiser of the thirties
def cruiser():
    K = Vessel('cruiser')
    st = [(-.450, .002, .006, .098), (-.415, .016, .030, .090), (-.350, .037, .052, .080), (-.270, .058, .070, .072),
          (-.150, .076, .086, .068), (.000, .083, .092, .066), (.130, .081, .092, .066), (.131, .081, .092, .050),
          (.260, .072, .084, .048), (.360, .058, .070, .048), (.420, .044, .056, .050)]
    at = steel_hull(K, st)
    zt = lambda y: at(y)[1]
    foredeck(K, at, -.415)
    turret(K, -.265, zt(-.265), -1, 1.05, 3, .008)
    turret(K, -.180, zt(-.18), -1, 1.05, 3, .030)
    turret(K, .282, zt(.282), 1, 1.05, 3, .032, .066)
    turret(K, .352, zt(.352), 1, 1.05, 3, .008, .066)
    z = zt(-.05)
    K.box((0, -.035, z + .012), (.108, .185, .024), 'paint')                            # deckhouse
    K.box((0, -.090, z + .037), (.078, .060, .028), 'paint', taper=.9)                  # bridge tower
    K.box((0, -.096, z + .056), (.082, .048, .012), 'glass', chamfer=.001)
    K.box((0, -.096, z + .064), (.094, .056, .005), 'paint', chamfer=.001)
    K.box((0, -.088, z + .082), (.044, .038, .034), 'paint', taper=.85)
    K.box((0, -.092, z + .104), (.056, .044, .010), 'glass', chamfer=.001)
    K.box((0, -.092, z + .111), (.064, .050, .004), 'paint', chamfer=.001)
    director(K, 0, -.092, z + .113, 1.0)
    director(K, 0, -.128, z + .050, .8)
    tripod(K, -.058, z + .090, .150)
    wire(K, (-.040, -.058, z + .200), (.040, -.058, z + .200), .0016, 'paint')
    radar(K, 0, -.060, z + .236, .040, .022)
    funnel(K, -.012, z + .022, .105, .024, .034)
    funnel(K, .075, z + .022, .095, .022, .030)
    K.box((0, .032, z + .032), (.050, .040, .020), 'paint')
    tripod(K, .118, z + .010, .165, .022)
    wire(K, (0, -.058, z + .232), (0, .118, z + .172), .0006, 'black')
    K.box((0, .148, zt(.148) + .020), (.070, .042, .040), 'paint', taper=.92)           # hangar
    director(K, 0, .150, zt(.148) + .040, .9)
    # catapult with its floatplane across the quarterdeck
    zc = zt(.196) + .018
    K.tube((0, .200, zt(.200)), (0, .200, zc), .010, .009, 'paint', 8)
    K.box((0, .200, zc + .003), (.150, .012, .007), 'paint_dark', chamfer=.001)
    zp = zc + .020
    K.tube((-.040, .200, zp), (.008, .200, zp + .001), .0025, .0070, 'white', 7)
    K.tube((.008, .200, zp + .001), (.038, .200, zp), .0070, .0055, 'white', 7)
    K.solid([(.004, .156, zp + .006), (.022, .156, zp + .006), (.026, .244, zp + .006), (.008, .244, zp + .006)], .0026, 'white')
    K.solid([(-.038, .184, zp), (-.030, .184, zp), (-.028, .216, zp), (-.036, .216, zp)], .002, 'white')
    K.solid([(-.040, .200, zp), (-.028, .200, zp), (-.036, .200, zp + .020), (-.042, .200, zp + .020)], .002, 'white')
    K.tube((-.012, .200, zp - .014), (.034, .200, zp - .014), .0030, .0036, 'white', 6)
    for sg in (-1, 1):
        for y in (-.045, .012, .068):                                                 # secondary guns
            K.tube((sg * .066, y, z), (sg * .066, y, z + .014), .011, .010, 'paint', 10)
            K.tube((sg * .070, y, z + .010), (sg * .098, y - .004, z + .015), .0024, .0019, 'gun', 5)
        aa(K, sg * .048, -.118, z + .026, 4, .012)
        aa(K, sg * .045, .140, zt(.14) + .026, 2)
        rowboat(K, sg * .038, .040, z + .028, .072, .022)
        for y in (-.20, -.11, .34):
            raft(K, sg * (at(y)[0] - .012), y, zt(y) + .006)
    for y in (-.335, .405):
        aa(K, 0, y, zt(y) + .006, 2, .010)
    wire(K, (-.030, .190, zt(.19)), (-.075, .220, zt(.22) + .055), .0025, 'paint')  # aircraft crane
    wire(K, (-.075, .220, zt(.245) + .055), (-.030, .210, zc + .045), .0012, 'black')
    railing(K, at, -.43, .128, 22)
    railing(K, at, .135, .418, 12)
    steel_flags(K, -.058, z + .262, .408, zt(.408))
    K.finish()


# ------------------------------------------------------------------ flak cruiser: many twin dual purpose turrets
def flak_cruiser():
    K = Vessel('flak_cruiser')
    st = [(-.445, .002, .006, .096), (-.405, .018, .033, .088), (-.330, .042, .058, .076), (-.220, .066, .078, .068),
          (-.090, .080, .090, .065), (.090, .082, .092, .064), (.150, .080, .091, .064), (.151, .080, .091, .050),
          (.290, .068, .082, .048), (.420, .046, .058, .048)]
    at = steel_hull(K, st, deck='plate')
    zt = lambda y: at(y)[1]
    foredeck(K, at, -.412)
    for y, lift_, f in ((-.285, .006, -1), (-.215, .028, -1), (-.145, .050, -1), (.215, .052, 1), (.290, .030, 1), (.362, .006, 1)):
        turret(K, y, zt(y), f, .80, 2, lift_, .074)
    z = zt(-.03)
    K.box((0, -.010, z + .012), (.104, .190, .024), 'paint')
    K.box((0, -.072, z + .040), (.074, .056, .034), 'paint', taper=.9)
    K.box((0, -.078, z + .062), (.078, .046, .012), 'glass', chamfer=.001)
    K.box((0, -.078, z + .070), (.090, .054, .005), 'paint', chamfer=.001)
    K.box((0, -.072, z + .086), (.040, .036, .028), 'paint', taper=.85)
    director(K, 0, -.074, z + .100, 1.15)
    tripod(K, -.042, z + .070, .200, .030)
    for h, w in ((.180, .070), (.232, .046)):
        wire(K, (-w / 2, -.042, z + h), (w / 2, -.042, z + h), .0016, 'paint')
    K.box((0, -.042, z + .200), (.026, .024, .004), 'paint', chamfer=.001)
    radar(K, 0, -.046, z + .268, .075, .038)
    funnel(K, .000, z + .022, .098, .023, .030, .022)
    funnel(K, .076, z + .022, .090, .021, .027, .022)
    K.box((0, .133, z + .030), (.060, .042, .036), 'paint', taper=.9)
    director(K, 0, .133, z + .050, 1.1)
    tripod(K, .166, zt(.14) - .002, .150, .020)
    radar(K, 0, .164, zt(.14) + .150, .040, .022)
    wire(K, (0, -.042, z + .260), (0, .166, zt(.14) + .145), .0006, 'black')
    for sg in (-1, 1):
        for y, zz in ((-.095, .026), (-.030, .026), (.040, .026), (.100, .026)):
            aa(K, sg * .064, y, z + zz, 4 if y in (-.030, .040) else 2, .013)
        aa(K, sg * .040, .180, zt(.18) + .010, 4, .013)
        aa(K, sg * .040, -.350, zt(-.35) + .006, 2, .010)
        rowboat(K, sg * .036, .040, z + .030, .066, .020)
        for y in (-.19, -.09, .20, .31):
            raft(K, sg * (at(y)[0] - .011), y, zt(y) + .006)
    aa(K, 0, .405, zt(.405) + .006, 4, .012)
    railing(K, at, -.425, .148, 22)
    railing(K, at, .155, .418, 11)
    steel_flags(K, -.042, z + .318, .410, zt(.41))
    K.finish()


# ------------------------------------------------------------------ minelayer: mine deck with rails and stern chutes
def mine(K, x, y, z):
    K.box((x, y, z + .004), (.017, .017, .008), 'paint_dark', chamfer=.001)          # sinker
    K.tube((x, y, z + .008), (x, y, z + .012), .0055, .0095, 'mine', 8, caps=False)
    K.tube((x, y, z + .012), (x, y, z + .020), .0095, .0095, 'mine', 8, caps=False)
    K.tube((x, y, z + .020), (x, y, z + .025), .0095, .0045, 'mine', 8)
    for dx, dy in ((0, 0), (.006, .004), (-.006, -.004)):
        K.tube((x + dx, y + dy, z + .023), (x + dx * 1.5, y + dy * 1.5, z + .031), .0012, .0008, 'gun', 3)


def minelayer():
    K = Vessel('minelayer')
    st = [(-.340, .002, .005, .092), (-.305, .016, .029, .085), (-.240, .038, .053, .076), (-.150, .058, .070, .071),
          (-.060, .066, .078, .069), (-.059, .066, .078, .048), (.080, .070, .082, .046), (.220, .064, .078, .045),
          (.335, .052, .066, .045)]
    at = steel_hull(K, st, deck='plate')
    zt = lambda y: at(y)[1]
    foredeck(K, at, -.310)
    turret(K, -.200, zt(-.2), -1, .78, 2, .010, .070)
    z = zt(-.1)
    K.box((0, -.095, z + .022), (.084, .070, .044), 'paint')
    K.box((0, -.103, z + .050), (.076, .046, .013), 'glass', chamfer=.001)
    K.box((0, -.103, z + .059), (.090, .056, .005), 'paint', chamfer=.001)
    director(K, 0, -.100, z + .062, .85)
    tripod(K, -.064, z + .040, .175, .022)
    wire(K, (-.030, -.064, z + .165), (.030, -.064, z + .165), .0015, 'paint')
    radar(K, 0, -.068, z + .200, .030, .018)
    funnel(K, -.030, zt(0), .110, .021, .030)
    K.box((0, .020, zt(.02) + .012), (.050, .030, .024), 'paint')
    deck = zt(.1)
    for sg in (-1, 1):
        for dx in (-.009, .009):                                                     # rails down to the stern chutes
            x = sg * .040 + dx
            wire(K, (x, -.035, zt(-.035) + .0025), (x, .315, zt(.315) + .0025), .0017, 'black')
            wire(K, (x, .315, zt(.315) + .0025), (x, .352, zt(.33) - .012), .0017, 'black')
        for k in range(10):
            y = .032 + .031 * k
            mine(K, sg * .040, y, zt(y) + .002)
        aa(K, sg * .048, -.020, zt(0) + .020, 2, .011)
        raft(K, sg * (at(-.14)[0] - .011), -.14, zt(-.14) + .006)
    aa(K, 0, .012, zt(.012) + .026, 2, .012)
    wire(K, (0, .0, deck), (0, .0, deck + .085), .0033, 'paint')                      # loading derrick
    wire(K, (0, .0, deck + .070), (.045, .115, deck + .058), .0028, 'paint')
    wire(K, (0, .0, deck + .085), (.045, .115, deck + .058), .0008, 'black')
    railing(K, at, -.318, -.062, 10)
    railing(K, at, -.055, .330, 13)
    steel_flags(K, -.064, z + .222, .328, zt(.328))
    K.finish()


# ------------------------------------------------------------------ minesweeper: sweep deck with winch, floats and otters
def float_(K, x, y, z):
    """oropesa float: a slim torpedo body with a fin and a small flag staff"""
    K.tube((x, y - .030, z), (x, y - .016, z), .0025, .0095, 'buoy', 8)
    K.tube((x, y - .016, z), (x, y + .014, z), .0095, .0090, 'buoy', 8, caps=False)
    K.tube((x, y + .014, z), (x, y + .032, z), .0090, .0020, 'buoy', 8)
    K.solid([(x, y + .014, z), (x, y + .032, z), (x, y + .032, z + .018), (x, y + .024, z + .018)], .002, 'black')


def minesweeper():
    K = Vessel('minesweeper')
    st = [(-.330, .002, .005, .096), (-.296, .017, .031, .089), (-.230, .042, .058, .080), (-.130, .064, .077, .074),
          (-.030, .072, .084, .072), (-.029, .072, .084, .046), (.100, .074, .086, .044), (.230, .066, .080, .043),
          (.310, .054, .068, .043)]
    at = steel_hull(K, st, deck='plate')
    zt = lambda y: at(y)[1]
    foredeck(K, at, -.300)
    z = zt(-.1)
    K.tube((0, -.185, zt(-.185) - .003), (0, -.185, zt(-.185) + .012), .024, .023, 'paint', 12)    # bow gun with shield
    K.box((0, -.190, zt(-.185) + .025), (.036, .026, .028), 'paint', taper=.75)
    K.tube((0, -.200, zt(-.185) + .024), (0, -.258, zt(-.185) + .030), .0036, .0028, 'gun', 6)
    K.box((0, -.078, z + .022), (.090, .078, .044), 'paint')
    K.box((0, -.090, z + .052), (.080, .048, .014), 'glass', chamfer=.001)
    K.box((0, -.090, z + .062), (.094, .060, .005), 'paint', chamfer=.001)
    director(K, 0, -.085, z + .065, .8)
    tripod(K, -.042, z + .040, .185, .022)
    wire(K, (-.032, -.042, z + .175), (.032, -.042, z + .175), .0015, 'paint')
    funnel(K, .012, zt(.012), .112, .022, .030)
    for sg in (-1, 1):
        rowboat(K, sg * .050, .010, zt(.01) + .030, .070, .022)
        for y in (-.010, .030):
            wire(K, (sg * .070, y, zt(y)), (sg * .060, y, zt(y) + .050), .0018, 'paint')
        aa(K, sg * .036, .070, zt(.07) + .022, 2, .012)
    zd = zt(.15)
    for x in (-.040, .040):                                                          # sweep winch
        K.box((x, .135, zd + .018), (.010, .034, .036), 'paint_dark')
    K.tube((-.036, .135, zd + .022), (.036, .135, zd + .022), .016, .016, 'rust', 12)
    for x in (-.026, .026):
        K.tube((x - .003, .135, zd + .022), (x + .003, .135, zd + .022), .022, .022, 'paint_dark', 12)
    for sg in (-1, 1):
        float_(K, sg * .048, .205, zd + .016)
        for y in (.188, .222):
            K.box((sg * .048, y, zd + .004), (.022, .007, .008), 'paint', chamfer=.001)
        # davit over the quarter, the otter board hanging from it, sweep wire streamed astern
        foot = (sg * .052, .272, zd)
        head = (sg * .100, .300, zd + .085)
        K.tube(foot, (sg * .068, .283, zd + .075), .0042, .0035, 'paint', 6)
        wire(K, (sg * .068, .283, zd + .075), head, .0033, 'paint')
        wire(K, head, (sg * .100, .300, zd + .032), .0008, 'black')
        K.box((sg * .100, .300, zd + .018), (.006, .034, .028), 'paint_dark', chamfer=.001)
        wire(K, (sg * .030, .148, zd + .028), head, .0009, 'black')
        wire(K, head, (sg * .135, .400, .002), .0009, 'black')
        float_(K, sg * .137, .405, .004)
        K.tube((sg * .030, .300, zd), (sg * .030, .300, zd + .016), .008, .007, 'paint_dark', 8)
        raft(K, sg * (at(-.13)[0] - .011), -.130, zt(-.13) + .006)
    wire(K, (0, .045, zd), (0, .045, zd + .115), .0032, 'paint')
    wire(K, (0, .045, zd + .100), (0, .185, zd + .058), .0025, 'paint')
    wire(K, (0, .045, zd + .115), (0, .185, zd + .058), .0008, 'black')
    railing(K, at, -.306, -.032, 11)
    railing(K, at, -.024, .306, 13)
    steel_flags(K, -.042, z + .228, .302, zt(.302))
    K.finish()


BUILDERS = dict(fishing_boat=fishing_boat, scout_boat=scout_boat, galleon=galleon, warship=warship, cruiser=cruiser,
                flak_cruiser=flak_cruiser, minelayer=minelayer, minesweeper=minesweeper)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name, fn in BUILDERS.items():
        if not args or name in args:
            fn()
    print('done')
