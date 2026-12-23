"""Draft models of the later navy: aircraft carrier, destroyer, galley, the three submarines (diesel, nuclear,
missile), the unmanned submarine and the sea drone. Run: python3 build_navy.py -- <out dir> [name ...]

Same frame as build_ships.py (whose helpers and textures this script uses): 1 = one map tile, Blender Z-up with the
bow at -Y (+Z in the glb), waterline at z = 0, one mesh per model, owner colour in the material 'owner_cloth'.
After share_textures.py: the steel, plank and canvas images are the ones build_ships.py made; if another bpy or
Pillow version gives them new ids, point the manifest's "textures" entries at the existing ids and delete the new files.
The submarines are bodies of revolution that ride surfaced: the water hides what lies below z = 0.
"""
import math, sys
from modelkit import *
from navykit import Ship, DECK_X, DECK_Y
from mathutils import Vector
from build_ships import (make_ship_textures, ship_mats, finish_ship, face, rod, grid, mast, pennant, stay,
                         square_sail, Hull, loft, deck, turret, funnel, aa_mount, steel_hull, bmv,
                         uv_side, uv_deck, uv_cloth, centroid)


def begin(name):
    reset(); MATS.clear()
    m = ship_mats()
    m['sub'] = mat('sub_skin', None, (.16, .19, .22), .45)
    m['subdeck'] = mat('sub_deck', None, (.29, .32, .34), .6)
    m['flight'] = mat('flight_deck', None, (.17, .18, .2), .8)
    m['white'] = mat('marking', None, (.9, .9, .86), .7)
    m['yellow'] = mat('yellow', None, (.92, .66, .08), .55)
    m['glass'] = mat('glass', None, (.08, .14, .2), .15)
    return Mesh(name), m


def done(M, name, smooth=()):
    finish_ship(M, smooth=smooth)
    export(bpy.data.objects[M.name], name)


# ------------------------------------------------------------------ helpers
def slab(M, outline, z0, z1, top, side):
    """extruded deck: `outline` is a ring of (x, y) points"""
    lo = [bmv(M, (x, y, z0)) for x, y in outline]
    hi = [bmv(M, (x, y, z1)) for x, y in outline]
    n = len(outline)
    face(M, hi, top, uv_deck)
    face(M, list(reversed(lo)), side)
    for i in range(n):
        j = (i + 1) % n
        face(M, [lo[i], lo[j], hi[j], hi[i]], side)


def block(M, c, s, m, taper=1.0, rake=0.0):
    """box whose top is scaled by `taper` and shifted by `rake` along y"""
    cx, cy, cz = c
    sx, sy, sz = s[0] / 2, s[1] / 2, s[2] / 2
    P = [bmv(M, (cx + a * sx, cy + b * sy, cz - sz)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    Q = [bmv(M, (cx + a * sx * taper, cy + rake + b * sy * taper, cz + sz)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    face(M, P[::-1], m); face(M, Q, m)
    for i in range(4):
        j = (i + 1) % 4
        face(M, [P[i], P[j], Q[j], Q[i]], m)


def plate(M, pts, m):
    """flat polygon seen from both sides (a fin or a marking)"""
    a = [bmv(M, p) for p in pts]
    face(M, a, m)


def fin(M, pts, thick, axis, m):
    """thin solid fin: polygon `pts` extruded by `thick` along axis 0 (x) or 2 (z)"""
    off = Vector((thick / 2, 0, 0)) if axis == 0 else Vector((0, 0, thick / 2))
    a = [bmv(M, Vector(p) - off) for p in pts]
    b = [bmv(M, Vector(p) + off) for p in pts]
    n = len(pts)
    face(M, a[::-1], m); face(M, b, m)
    for i in range(n):
        j = (i + 1) % n
        face(M, [a[i], a[j], b[j], b[i]], m)


def body(M, stations, pick, seg=16):
    """body of revolution along y: stations = [(y, radius, axis height)]; pick(centroid) gives the material"""
    rings = []
    for y, r, zc in stations:
        rings.append([bmv(M, (r * math.sin(2 * math.pi * k / seg), y, zc + r * math.cos(2 * math.pi * k / seg)))
                      for k in range(seg)])
    for A, B in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            q = [A[k], A[j], B[j], B[k]]
            face(M, q, pick(centroid(q)))
    face(M, rings[0][::-1], pick(centroid(rings[0])))
    face(M, rings[-1], pick(centroid(rings[-1])))


def sail_tower(M, m, y, z0, length, width, h, rake=.012, band=True):
    """conning tower (streamlined) with a broad owner-colour band"""
    def ring(z, sc, dy):
        pts = []
        for k in range(12):
            t = 2 * math.pi * k / 12
            c = math.cos(t)
            ly = c * length / 2 * (1.0 if c < 0 else 1.15)  # longer towards the stern
            pts.append(bmv(M, (math.sin(t) * width / 2 * sc, y + dy + ly * sc, z)))
        return pts
    levels = [(z0, 1.0, 0), (z0 + h * .45, .96, rake * .45), (z0 + h * .82, .93, rake * .82), (z0 + h, .9, rake)]
    rings = [ring(*l) for l in levels]
    mats = [m['sub'], m['owner'] if band else m['sub'], m['sub']]
    for i, (A, B) in enumerate(zip(rings, rings[1:])):
        for k in range(12):
            j = (k + 1) % 12
            face(M, [A[k], A[j], B[j], B[k]], mats[i])
    face(M, rings[-1], m['subdeck'])


def rails(M, m, pts, h=.022, r=.0022):
    """guard rail along a polyline of deck points"""
    for p in pts:
        rod(M, p, (p[0], p[1], p[2] + h), r, r, m['paint'], 4)
    for a, b in zip(pts, pts[1:]):
        rod(M, (a[0], a[1], a[2] + h), (b[0], b[1], b[2] + h), r, r, m['paint'], 4)


def small_jet(M, m, x, y, z, ang):
    """parked aircraft, nose towards `ang` (0 = bow)"""
    ca, sa = math.cos(ang), math.sin(ang)
    def P(lx, ly, lz): return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, z + lz)
    rod(M, P(0, -.062, .016), P(0, .04, .016), .003, .012, m['paint'], 6)
    for sg in (-1, 1):
        fin(M, [P(sg * .008, -.012, .015), P(sg * .05, .026, .015), P(sg * .05, .038, .015), P(sg * .008, .03, .015)],
            .004, 2, m['paint'])
    fin(M, [P(0, .012, .022), P(0, .04, .052), P(0, .052, .052), P(0, .044, .022)], .004, 0, m['owner'])
    rod(M, P(0, -.035, .02), P(0, -.012, .024), .006, .006, m['glass'], 5)


# ------------------------------------------------------------------ the models
def carrier_jet(K, x, y, z, ang):
    """parked strike fighter, about 17 m on a 330 m ship (a little larger to read on the map)"""
    ca, sa = math.cos(ang), math.sin(ang)

    def P(lx, ly, lz): return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, z + lz)
    K.tube(P(0, -.036, .0095), P(0, -.018, .0105), .0007, .0042, 'jet', 6, caps=False)
    K.tube(P(0, -.018, .0105), P(0, .024, .0100), .0042, .0050, 'jet', 6, caps=False)
    K.tube(P(0, .024, .0100), P(0, .031, .0100), .0050, .0034, 'dark', 6)
    K.tube(P(0, -.019, .0135), P(0, -.008, .0140), .0018, .0026, 'dark', 5)
    for sg in (-1, 1):
        K.solid([P(sg * .004, -.008, .0095), P(sg * .024, .010, .0095), P(sg * .024, .016, .0095),
                 P(sg * .004, .015, .0095)], .0014, 'jet')
        K.solid([P(sg * .003, .018, .0098), P(sg * .013, .030, .0098), P(sg * .013, .034, .0098),
                 P(sg * .003, .031, .0098)], .0012, 'jet')
        K.solid([P(sg * .0032, .012, .013), P(sg * .0075, .027, .024), P(sg * .0075, .031, .024),
                 P(sg * .0038, .027, .013)], .0012, 'jet')
    for lx, ly in ((0, -.02), (-.006, .01), (.006, .01)):
        K.tube(P(lx, ly, .0), P(lx, ly, .008), .0009, .0009, 'dark', 3, caps=False)


def build_carrier():
    K = Ship('aircraft_carrier')
    deck_z = .105
    # hull: stations along the ship, each a cross-section from the keel to the flight deck with a flared bow
    st = [  # y, half beam at the waterline, at the top, height of the lowest point
        (-.475, .0015, .010, .012), (-.445, .014, .045, -.012), (-.39, .033, .074, -.025), (-.30, .052, .086, -.03),
        (-.16, .064, .090, -.03), (.18, .066, .092, -.03), (.33, .064, .090, -.025), (.43, .056, .084, -.012),
        (.47, .050, .080, -.002)]
    top = deck_z - .012

    def section(y, w, wt, zb):
        half = [(w * .72, zb), (w, -.004), (w * 1.02, .022), (w + (wt - w) * .35, .055), (wt, top)]
        return [(-x, z) for x, z in reversed(half)] + half
    rings = [[K.v((px, s[0], z)) for px, z in section(*s)] for s in st]

    def uv(i): p = K.verts[i]; return ((p[1] + .48) / .96, (p[2] + .030) / .125)
    for A, B in zip(rings, rings[1:]):
        for j in range(len(A) - 1):
            q = [A[j], A[j + 1], B[j + 1], B[j]]
            K.face(q, 'hull', [uv(i) for i in q])
    K.face(rings[0], 'hull', [uv(i) for i in rings[0]])
    K.face(rings[-1][::-1], 'hull', [((K.verts[i][0] + .1) * 2, (K.verts[i][2] + .030) / .125) for i in rings[-1][::-1]])
    for x in (-.035, 0, .035):  # stern boat bay
        K.box((x, .4705, .062), (.024, .004, .022), 'dark')

    # flight deck with the angled landing area to port
    outline = [(-.040, -.485), (.050, -.485), (.082, -.43), (.118, -.33), (.150, -.24), (.152, .40), (.118, .475),
               (-.085, .485), (-.118, .43), (-.150, .26), (-.188, .16), (-.188, -.02), (-.128, -.14), (-.082, -.33)]

    def deck_st(p): return ((p[1] - DECK_Y[0]) / (DECK_Y[1] - DECK_Y[0]), 1 - (p[0] - DECK_X[0]) / (DECK_X[1] - DECK_X[0]))
    K.prism(outline, deck_z - .012, deck_z, 'dark', top='deck', bottom='paint', top_st=deck_st)
    z = deck_z
    # galleries, sponsons with their supports, lift openings in the hull side
    for x, y, w, l in ((.105, -.20, .04, .09), (.108, -.02, .045, .10), (.108, .22, .045, .12), (.104, .39, .03, .07),
                       (-.108, -.10, .045, .07), (-.130, .07, .09, .20), (-.104, .30, .045, .10), (-.092, .42, .03, .06)):
        sg = 1 if x > 0 else -1
        K.box((x, y, z - .024), (w, l, .016), 'paint')
        for k in (-.35, 0, .35):
            K.solid([(sg * .086, y + k * l, .040), (sg * .086, y + k * l, z - .032),
                     (x + sg * w * .4, y + k * l, z - .032)], .006, 'paint')
    for y, sg in ((-.22, 1), (-.06, 1), (.29, 1), (.25, -1)):
        K.box((sg * .0915, y, .062), (.004, .085, .032), 'dark')
    def edge_x(y, sg):
        """x of the flight deck's edge at y on the side sg"""
        for (x0, y0), (x1, y1) in zip(outline, outline[1:] + outline[:1]):
            if (x0 + x1) * sg > 0 and y0 != y1 and min(y0, y1) <= y <= max(y0, y1):
                return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
        return sg * .05
    for y in (-.36, -.30, -.12, .11, .16, .31, .42):  # life rafts, tucked under the deck edge
        for sg in (-1, 1):
            x = edge_x(y, sg) - sg * .001
            K.tube((x, y - .008, z - .010), (x, y + .008, z - .010), .0042, .0042, 'paint', 6)
    for x, y in ((.128, -.215), (-.150, .175), (.128, .405), (-.112, .43)):  # close-in guns and launchers
        K.tube((x, y, z - .016), (x, y, z - .006), .010, .009, 'paint', 10)
        K.box((x, y, z - .001), (.014, .016, .012), 'jet', taper=.75)
        K.tube((x, y - .006, z), (x + (.012 if x > 0 else -.012), y - .020, z + .003), .0017, .0017, 'dark', 5)

    # the island: starboard, aft of midships, stacked decks with window bands, mast and radar
    ix, iy = .122, .125
    K.box((ix, iy, z + .017), (.046, .12, .034), 'paint', taper=.95)
    K.box((ix, iy - .012, z + .041), (.054, .085, .014), 'windows', chamfer=.001)
    K.box((ix, iy - .012, z + .0495), (.060, .092, .004), 'paint', chamfer=.001)
    K.box((ix, iy - .016, z + .060), (.042, .062, .018), 'paint', taper=.95)
    K.box((ix, iy - .020, z + .073), (.046, .060, .010), 'windows', chamfer=.001)
    K.box((ix, iy - .020, z + .080), (.050, .066, .004), 'paint', chamfer=.001)
    K.box((ix + .002, iy + .042, z + .056), (.030, .034, .046), 'paint', taper=.75, rake=.008)  # uptake
    K.box((ix + .002, iy + .052, z + .081), (.020, .024, .006), 'dark')
    for dy in (-.043, .005):  # flat radar faces
        K.box((ix, iy - .016 + dy * .66, z + .062), (.044, .016, .013), 'nonskid', chamfer=.001)
    mx, my, mz = ix, iy - .012, z + .082
    for sg, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        K.tube((mx + sg * .011, my + sy * .011, mz), (mx + sg * .003, my + sy * .003, mz + .075), .0017, .0014, 'paint', 4)
    for h, wd in ((.028, .052), (.052, .038)):
        K.tube((mx - wd / 2, my, mz + h), (mx + wd / 2, my, mz + h), .0013, .0013, 'paint', 4)
        K.box((mx, my, mz + h), (.022, .022, .003), 'paint', chamfer=.0007)
    K.tube((mx, my, mz + .075), (mx, my, mz + .115), .0016, .0009, 'paint', 4)
    K.box((mx, my - .012, mz + .066), (.040, .003, .012), 'nonskid', chamfer=.0007)
    K.tube((ix - .002, iy + .012, z + .082), (ix - .002, iy + .012, z + .094), .007, .007, 'jet', 10)
    K.tube((ix - .002, iy + .012, z + .094), (ix - .002, iy + .012, z + .101), .007, .002, 'jet', 10)
    for dx, dy in ((-.02, .05), (.02, -.035), (.018, .03)):
        K.tube((ix + dx, iy + dy, z + .05), (ix + dx, iy + dy, z + .105), .0007, .0005, 'dark', 3)
    # the owner: one small pennant at the mast
    K.plate([(mx, my + .002, mz + .112), (mx, my + .042, mz + .106), (mx, my + .040, mz + .092), (mx, my + .002, mz + .092)],
            'dark', owner=True)

    # air wing: parked rows with folded-in spacing, two on the catapults
    for k in range(4):
        carrier_jet(K, .106, -.205 + k * .046, z, math.radians(-58))
    for k in range(3):
        carrier_jet(K, .108, .245 + k * .048, z, math.radians(62))
    for k in range(3):
        carrier_jet(K, -.150, .035 + k * .048, z, math.radians(62))
    carrier_jet(K, -.028, -.20, z, 0)
    carrier_jet(K, .036, -.30, z, 0)
    carrier_jet(K, .070, .42, z, math.radians(20))
    # a flight deck tractor or two
    for x, y in ((.072, -.07), (.066, .20), (-.12, -.07)):
        K.box((x, y, z + .005), (.010, .016, .008), 'nonskid')
    K.finish()


def build_destroyer():
    M, m = begin('destroyer')
    H = Hull(.82, .15, .08, sheer=.035, keel=.07, wexp=.36)
    steel_hull(M, m, H)
    d = H.deck_at
    # one large bow gun with a raked shield, then a missile launcher
    rod(M, (0, -.27, d(-.27)), (0, -.27, d(-.27) + .015), .034, .034, m['steel'], 12)
    block(M, (0, -.265, d(-.27) + .035), (.062, .07, .04), m['paint'], taper=.65, rake=.006)
    rod(M, (0, -.29, d(-.27) + .042), (0, -.39, d(-.27) + .052), .006, .0045, m['gun'], 8)
    for x in (-.018, .018):
        box(M, (x, -.18, d(-.18) + .012), (.022, .06, .022), m['dark'], bevel=0)
    # raked bridge and the faceted radar mast
    block(M, (0, -.07, H.hd + .04), (.10, .14, .08), m['paint'], taper=.85, rake=.006)
    block(M, (0, -.08, H.hd + .098), (.085, .085, .038), m['paint'], taper=.82)
    box(M, (0, -.118, H.hd + .10), (.07, .006, .016), m['glass'], bevel=0)
    block(M, (0, -.05, H.hd + .17), (.05, .055, .11), m['paint'], taper=.35, rake=.01)
    for sg in (-1, 1):
        box(M, (sg * .02, -.047, H.hd + .165), (.008, .032, .036), m['dark'], bevel=0)
    mast(M, m, -.04, H.hd + .22, H.hd + .35, .006, 'paint')
    rod(M, (-.055, -.04, H.hd + .29), (.055, -.04, H.hd + .29), .0035, .0035, m['paint'], 5)
    # two funnels with an owner band
    for y, h in ((.05, .12), (.14, .10)):
        block(M, (0, y, H.hd + h / 2), (.05, .058, h), m['paint'], taper=.8, rake=.016)
        box(M, (0, y + .011, H.hd + h * .72), (.0475, .056, .022), m['owner'], bevel=0)
        box(M, (0, y + .016, H.hd + h + .006), (.034, .04, .012), m['dark'], bevel=0)
    # torpedo tubes between the funnels and the after house
    for x in (-.018, 0, .018):
        rod(M, (x - .018, .18, H.hd + .03), (x + .018, .22, H.hd + .03), .008, .008, m['gun'], 6)
    # after house with helicopter pad and depth charge racks: the submarine hunter
    block(M, (0, .25, H.hd + .025), (.085, .05, .05), m['paint'], taper=.9)
    px, py, pz = 0, .31, d(.31) + .003
    for r, mt in ((.034, m['white']), (.026, m['steel'])):
        pts = [(px + r * math.sin(2 * math.pi * k / 12), py + r * math.cos(2 * math.pi * k / 12), pz) for k in range(12)]
        plate(M, pts, mt)
        pz += .0012
    for sg in (-1, 1):
        for k in range(3):
            rod(M, (sg * .008, .35 + k * .013, d(.36) + .008), (sg * .032, .35 + k * .013, d(.36) + .008),
                .0058, .0058, m['dark'], 6)
    pennant(M, m, -.04, H.hd + .35, .08, .048)
    done(M, 'destroyer', smooth=('hull_steel', 'antifoul'))


def build_galley():
    M, m = begin('galley')
    H = Hull(.74, .17, .09, sheer=.06, keel=.05, wexp=.5)
    band = lambda c: m['red'] if c.z > H.z1(H.s_of(c.y)) - .022 else m['hull_wood']
    loft(M, H.stations(), band, uv_side)
    open_z = .03
    rows = []
    for k in range(25):
        s = k / 24; y = -H.L / 2 + s * H.L
        w = H.w(s) * .88; z = H.z1(s) - open_z
        rows.append((bmv(M, (-w, y, z)), bmv(M, (w, y, z))))
    for a, b in zip(rows, rows[1:]):
        face(M, [a[0], a[1], b[1], b[0]], m['deck'], uv_deck)
    # bronze ram at the waterline
    rod(M, (0, -.29, .022), (0, -.455, .012), .028, .004, m['gold'], 8)
    # raised stern with a curled post, curved stem post
    block(M, (0, .27, H.deck_at(.27)), (.10, .11, .05), m['red'], taper=1.08)
    for pts in ([(.36, .14), (.40, .21), (.40, .28), (.37, .31), (.34, .29)],
                [(-.36, .14), (-.39, .20), (-.385, .245)]):
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            rod(M, (0, y0, z0), (0, y1, z1), .012, .009, m['pole'], 6)
    # oars: one bank on each side, dipping into the water; shields above them
    for i in range(12):
        y = -.23 + i * .038
        x = H.half_at(y) * .92
        z = H.deck_at(y) - .028
        for sg in (-1, 1):
            a = (sg * x, y, z); b = (sg * (x + .13), y + .035, -.005)
            rod(M, a, b, .0038, .0034, m['pole'], 4)
            rod(M, b, (sg * (x + .165), y + .044, -.026), .009, .006, m['deck'], 4)
    for i in range(9):
        y = -.21 + i * .048
        x = H.half_at(y)
        z = H.deck_at(y) + .008
        for sg in (-1, 1):
            rod(M, (sg * (x - .006), y, z), (sg * (x + .008), y, z), .021, .021, m['owner' if i % 2 == 0 else 'canvas'], 8)
    # painted eyes at the bow
    for sg in (-1, 1):
        x = H.half_at(-.29)
        rod(M, (sg * (x - .006), -.29, .07), (sg * (x + .004), -.29, .07), .015, .015, m['white'], 8)
        rod(M, (sg * (x - .002), -.29, .07), (sg * (x + .007), -.29, .07), .006, .006, m['dark'], 6)
    # one mast with a broad square sail
    top = .50
    mast(M, m, -.02, H.hd - .04, top, .012)
    square_sail(M, m, -.033, .20, .43, .17, band=(.32, .68), bulge=.035)
    stay(M, m, (0, -.02, top), (0, -.385, .24))
    stay(M, m, (0, -.02, top), (0, .37, .30))
    pennant(M, m, -.02, top, .09, .035)
    done(M, 'galley', smooth=('hull_wood', 'red_band'))


def build_submarine():
    """diesel submarine of the early 20th century: boat-shaped casing, small tower, deck gun, wire stays"""
    M, m = begin('submarine')
    zc = .0
    st = [(-.36, .004, .035), (-.32, .025, .02), (-.24, .05, .006), (-.12, .066, zc), (.02, .068, zc),
          (.16, .058, zc), (.27, .035, .006), (.36, .008, .016)]
    body(M, st, lambda c: m['sub'] if c.z > -.012 else m['antifoul'], 14)
    outline = [(0, -.37), (.03, -.27), (.042, -.08), (.042, .12), (.022, .28), (0, .34), (-.022, .28),
               (-.042, .12), (-.042, -.08), (-.03, -.27)]
    slab(M, outline, .045, .078, m['subdeck'], m['sub'])
    sail_tower(M, m, .02, .075, .15, .062, .10, rake=.004)
    rails(M, m, [(-.028, .07, .175), (-.028, .095, .175), (0, .112, .175), (.028, .095, .175), (.028, .07, .175)], .025)
    for x, h in ((0, .12), (.011, .085)):
        rod(M, (x, .0, .17), (x, .0, .17 + h), .0048, .0042, m['gun'], 6)
    box(M, (0, -.004, .292), (.013, .022, .011), m['gun'], bevel=0)
    # deck gun forward of the tower
    rod(M, (0, -.15, .075), (0, -.15, .10), .014, .011, m['gun'], 8)
    rod(M, (0, -.135, .108), (0, -.225, .122), .0075, .0055, m['gun'], 8)
    # net cutter at the bow and the wire stays from bow and stern to the tower
    rod(M, (0, -.355, .075), (0, -.385, .115), .006, .003, m['gun'], 5)
    stay(M, m, (0, -.385, .115), (0, -.03, .26))
    stay(M, m, (0, .34, .08), (0, .05, .22))
    rails(M, m, [(0, -.30, .078), (0, -.24, .078)], .02)
    pennant(M, m, .0, .29, .07, .042)
    done(M, 'submarine', smooth=('sub_skin', 'antifoul'))


def build_nuclear_submarine():
    """modern attack boat: round teardrop hull, tall thin sail with planes, big cross tail"""
    M, m = begin('nuclear_submarine')
    st = [(-.40, .012, .0), (-.385, .044, .0), (-.35, .066, .0), (-.29, .082, .0), (-.18, .088, .0), (.08, .088, .0),
          (.20, .072, .0), (.30, .045, .0), (.38, .018, .0), (.40, .010, .0)]
    body(M, st, lambda c: m['sub'] if c.z > -.03 else m['antifoul'], 18)
    sail_tower(M, m, -.10, .08, .15, .044, .135, rake=.022)
    for sg in (-1, 1):
        fin(M, [(sg * .012, -.135, .165), (sg * .10, -.105, .165), (sg * .10, -.075, .165), (sg * .012, -.07, .165)],
            .009, 2, m['sub'])
    for x, y, h in ((0, -.10, .07), (.006, -.065, .045)):
        rod(M, (x, y, .215), (x, y, .215 + h), .0048, .004, m['gun'], 6)
    box(M, (0, -.10, .29), (.012, .02, .012), m['gun'], bevel=0)
    # tail: tall rudder, stern planes, pump-jet ring
    fin(M, [(0, .25, .04), (0, .35, .165), (0, .40, .165), (0, .39, .01)], .011, 0, m['sub'])
    fin(M, [(0, .355, .13), (0, .357, .15), (0, .399, .15), (0, .398, .13)], .014, 0, m['owner'])
    for sg in (-1, 1):
        fin(M, [(sg * .02, .26, .012), (sg * .13, .35, .012), (sg * .13, .39, .012), (sg * .02, .385, .012)],
            .01, 2, m['sub'])
        fin(M, [(sg * .13, .34, -.02), (sg * .13, .35, .055), (sg * .13, .39, .055), (sg * .13, .395, -.02)],
            .008, 0, m['sub'])
    rod(M, (0, .39, 0), (0, .425, 0), .032, .028, m['gun'], 12)
    # deck hatches and an owner stripe behind the sail
    for y in (.02, .12):
        rod(M, (0, y, .084), (0, y, .092), .014, .014, m['subdeck'], 8)
    for y in (-.26, -.31):
        box(M, (0, y, .083 - (.004 if y < -.3 else 0)), (.035, .014, .006), m['subdeck'], bevel=0)
    done(M, 'nuclear_submarine', smooth=('sub_skin', 'antifoul'))


def build_missile_submarine():
    """long boat with the raised missile deck behind the sail and open hatches"""
    M, m = begin('missile_submarine')
    st = [(-.45, .014, .0), (-.43, .045, .0), (-.38, .07, .0), (-.28, .082, .0), (.20, .082, .0), (.31, .065, .0),
          (.40, .036, .0), (.46, .010, .0)]
    body(M, st, lambda c: m['sub'] if c.z > -.028 else m['antifoul'], 18)
    # the missile hump
    outline = [(-.045, -.13), (.045, -.13), (.066, -.085), (.066, .23), (.035, .31), (-.035, .31), (-.066, .23),
               (-.066, -.085)]
    slab(M, outline, .03, .122, m['subdeck'], m['sub'])
    for i in range(5):
        y = -.075 + i * .068
        for sg in (-1, 1):
            x = sg * .03
            rod(M, (x, y, .122), (x, y, .128), .025, .025, m['gun'], 10)
            if i == 1 or i == 2:  # open hatch with the warhead showing, lid swung outwards
                rod(M, (x, y, .128), (x, y, .148), .016, .016, m['white'], 8)
                rod(M, (x, y, .148), (x, y, .178), .016, .002, m['red'], 8)
                rod(M, (x + sg * .026, y, .13), (x + sg * .04, y, .166), .022, .022, m['sub'], 10)
            else:
                rod(M, (x, y, .128), (x, y, .134), .02, .018, m['owner'], 10)
    sail_tower(M, m, -.21, .07, .13, .052, .155, rake=.012)
    for sg in (-1, 1):
        fin(M, [(sg * .015, -.245, .18), (sg * .11, -.22, .18), (sg * .11, -.19, .18), (sg * .015, -.175, .18)],
            .01, 2, m['sub'])
    for x, y, h in ((0, -.215, .075), (.007, -.175, .05)):
        rod(M, (x, y, .22), (x, y, .22 + h), .005, .0042, m['gun'], 6)
    fin(M, [(0, .32, .03), (0, .40, .17), (0, .455, .17), (0, .45, .01)], .012, 0, m['sub'])
    fin(M, [(0, .41, .14), (0, .412, .16), (0, .454, .16), (0, .453, .14)], .015, 0, m['owner'])
    for sg in (-1, 1):
        fin(M, [(sg * .02, .33, .012), (sg * .13, .41, .012), (sg * .13, .45, .012), (sg * .02, .445, .012)],
            .01, 2, m['sub'])
    rod(M, (0, .455, 0), (0, .485, 0), .016, .012, m['gun'], 10)
    done(M, 'missile_submarine', smooth=('sub_skin', 'antifoul'))


def build_unmanned_submarine():
    """small yellow-marked underwater drone: torpedo body, sensor dome, X tail, antenna mast"""
    M, m = begin('unmanned_submarine')
    zc = .022
    st = [(-.205, .006, zc), (-.19, .034, zc), (-.155, .052, zc), (-.11, .058, zc), (.09, .058, zc),
          (.16, .037, zc), (.205, .012, zc)]
    def pick(c):
        if c.y < -.155: return m['glass']
        if -.11 < c.y < .09 and c.z > zc + .03: return m['yellow']
        return m['sub']
    body(M, st, pick, 16)
    for y in (-.11, .09):
        body(M, [(y - .009, .0605, zc), (y + .009, .0605, zc)], lambda c: m['owner'], 16)
    # low sensor fairing, mast with beacon, lifting eyes
    block(M, (0, -.015, zc + .07), (.026, .075, .034), m['sub'], taper=.6, rake=.012)
    rod(M, (0, 0, zc + .08), (0, 0, zc + .16), .0045, .0035, m['gun'], 6)
    rod(M, (0, 0, zc + .16), (0, 0, zc + .175), .010, .008, m['red'], 8)
    rod(M, (0, -.015, zc + .08), (0, -.015, zc + .125), .0035, .003, m['gun'], 5)
    for y in (-.08, .06):
        rod(M, (0, y, zc + .055), (0, y, zc + .07), .007, .007, m['gun'], 6)
    # X tail and propeller
    for a in (45, 135, 225, 315):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        base = Vector((0, 0, zc))
        pts = [base + d * .02 + Vector((0, .12, 0)), base + d * .092 + Vector((0, .175, 0)),
               base + d * .092 + Vector((0, .21, 0)), base + d * .012 + Vector((0, .205, 0))]
        a_ = [bmv(M, p) for p in pts]
        n = Vector((-d.z, 0, d.x)) * .007
        b_ = [bmv(M, p + n) for p in pts]
        face(M, a_[::-1], m['yellow']); face(M, b_, m['yellow'])
        for i in range(4):
            j = (i + 1) % 4
            face(M, [a_[i], a_[j], b_[j], b_[i]], m['yellow'])
    for a in (0, 120, 240):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
        rod(M, (0, .22, zc), tuple(Vector((0, .225, zc)) + d * .04), .007, .011, m['gold'], 5)
    rod(M, (0, .20, zc), (0, .235, zc), .012, .006, m['gun'], 8)
    done(M, 'unmanned_submarine', smooth=('sub_skin', 'glass', 'yellow'))


def build_sea_drone():
    """unmanned surface boat: low faceted hull, no cabin windows, sensor ball, missile box, antenna"""
    M, m = begin('sea_drone')
    ring = lambda y, w, z0, zd: [(-w, y, zd), (-w * .8, y, .012), (0, y, z0), (w * .8, y, .012), (w, y, zd)]
    st = [(-.22, .004, .035, .082), (-.14, .05, -.008, .074), (-.03, .085, -.02, .066), (.17, .085, -.018, .062),
          (.20, .075, -.01, .062)]
    rings = [[bmv(M, p) for p in ring(*s)] for s in st]
    for A, B in zip(rings, rings[1:]):
        for j in range(4):
            q = [A[j], A[j + 1], B[j + 1], B[j]]
            face(M, q, m['sub'] if j in (1, 2) else m['paint'])
        face(M, [A[0], A[4], B[4], B[0]], m['subdeck'])
    face(M, rings[0], m['paint']); face(M, rings[-1][::-1], m['paint'])
    # owner stripes along the gunwales and across the foredeck
    for A, B in zip(st, st[1:]):
        for sg in (-1, 1):
            rod(M, (sg * A[1], A[0], A[3]), (sg * B[1], B[0], B[3]), .0075, .0075, m['owner'], 5)
    plate(M, [(-.042, -.13, .0745), (.042, -.13, .0745), (.06, -.095, .072), (-.06, -.095, .072)], m['owner'])
    # low stealth housing with a mast and the sensor ball
    block(M, (0, .035, .088), (.095, .13, .048), m['paint'], taper=.6, rake=.012)
    box(M, (0, -.022, .093), (.05, .006, .012), m['glass'], bevel=0)
    mast(M, m, .06, .10, .21, .006, 'paint')
    rod(M, (0, .06, .21), (0, .06, .228), .018, .018, m['dark'], 10)
    rod(M, (0, .06, .228), (0, .06, .238), .018, .006, m['dark'], 10)
    rod(M, (0, .041, .219), (0, .037, .219), .008, .008, m['glass'], 8)
    rod(M, (-.035, .05, .105), (-.035, .09, .245), .002, .0015, m['gun'], 4)
    # weapon box on the stern, two outboard jets
    block(M, (0, .145, .09), (.072, .06, .04), m['subdeck'], taper=.9, rake=-.008)
    for x in (-.02, .02):
        for z in (.082, .10):
            rod(M, (x, .105, z + .004), (x, .112, z + .002), .0085, .0085, m['red'], 8)
        rod(M, (x * 2.1, .19, .03), (x * 2.1, .232, .025), .017, .012, m['gun'], 8)
    done(M, 'sea_drone')


MODELS = dict(aircraft_carrier=build_carrier, destroyer=build_destroyer, galley=build_galley,
              submarine=build_submarine, nuclear_submarine=build_nuclear_submarine,
              missile_submarine=build_missile_submarine, unmanned_submarine=build_unmanned_submarine,
              sea_drone=build_sea_drone)

if __name__ == '__main__':
    make_ship_textures()
    for name in sys.argv[sys.argv.index('--') + 2:] or MODELS:
        MODELS[name]()
    print('done')
