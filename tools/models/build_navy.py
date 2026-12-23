"""Draft models of the later navy: aircraft carrier, destroyer, galley, the three submarines (diesel, nuclear,
missile), the unmanned submarine and the sea drone. Run: python3 build_navy.py -- <out dir> [name ...]

All eight use navykit.py: one shared 512 px atlas (share_textures.py keeps one file of it for the whole family),
occlusion in vertex colours, smooth shading with hard edges, and the owner colour only on a small pennant.
1 = one map tile, Blender Z-up with the bow at -Y (+Z in the glb), starboard +X, waterline at z = 0.
The submarines ride surfaced: the water hides what lies below z = 0.
"""
import math, sys
from navykit import Ship, DECK_X, DECK_Y  # imports bpy, which provides mathutils


# ------------------------------------------------------------------ helpers
def pennant(K, x, y, z, length=.038, h=.016):
    """the owner's mark: a small flag streaming aft from (x, y, z)"""
    K.plate([(x, y, z), (x, y + length, z - h * .25), (x, y + length * .95, z - h * .85), (x, y, z - h)],
            'dark', owner=True)


def wire(K, p0, p1, r=.0008):
    K.tube(p0, p1, r, r, 'dark', 3, caps=False)


def rail(K, pts, h=.011):
    for p in pts:
        K.tube(p, (p[0], p[1], p[2] + h), .0007, .0007, 'paint', 3, caps=False)
    for a, b in zip(pts, pts[1:]):
        wire(K, (a[0], a[1], a[2] + h), (b[0], b[1], b[2] + h), .0007)


def loft(K, rings, regions, st_of=None, cap='hull'):
    """skins rings of equal size; regions(j) names the region of the strip j"""
    ids = [[K.v(p) for p in r] for r in rings]
    n = len(ids[0])
    for A, B in zip(ids, ids[1:]):
        for j in range(n - 1):
            q = [A[j], A[j + 1], B[j + 1], B[j]]
            K.face(q, regions(j), [st_of(K.verts[i]) for i in q] if st_of else None)
    for ring in (ids[0], ids[-1][::-1]):
        K.face(ring, cap, [st_of(K.verts[i]) for i in ring] if st_of else None)
    return ids


def surface_hull(K, st, deck='nonskid'):
    """steel hull from stations (y, half beam at the waterline, at the deck, lowest point, deck height)"""
    y0, y1 = st[0][0], st[-1][0]
    rings = []
    for y, w, wt, zb, top in st:
        half = [(w * .62, zb), (w, -.003), (w + (wt - w) * .25, top * .45), (wt, top)]
        rings.append([(-x, y, z) for x, z in reversed(half)] + [(x, y, z) for x, z in half])
    ids = loft(K, rings, lambda j: 'hull', lambda p: ((p[1] - y0) / (y1 - y0), (p[2] + .030) / .125))
    for A, B in zip(ids, ids[1:]):
        K.face([A[0], B[0], B[-1], A[-1]], deck)


def interp(table, y, col):
    for a, b in zip(table, table[1:]):
        if a[0] <= y <= b[0]:
            return a[col] + (b[col] - a[col]) * (y - a[0]) / (b[0] - a[0])
    return table[-1][col]


def pressure_hull(K, st, seg=18, under='rust', over='sub'):
    """body of revolution, stations (y, radius, height of the axis); antifouling below the waterline"""
    y0, y1 = st[0][0], st[-1][0]
    rings = [[(r * math.sin(2 * math.pi * k / seg), y, zc + r * math.cos(2 * math.pi * k / seg))
              for k in range(seg + 1)] for y, r, zc in st]
    ids = [[K.v(p) for p in ring[:-1]] for ring in rings]
    for A, B in zip(ids, ids[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            q = [A[k], A[j], B[j], B[k]]
            z = sum(K.verts[i][2] for i in q) / 4
            sts = [((K.verts[i][1] - y0) / (y1 - y0), .5 + K.verts[i][2] * 5) for i in q]
            K.face(q, over if z > -.004 else under, sts)
    K.face(ids[0][::-1], over); K.face(ids[-1], over)


def sail(K, y, z0, length, width, h, seg=16, rake=.006):
    """streamlined conning tower, round in front and drawn out aft"""
    def ring(z, sc, dy):
        out = []
        for k in range(seg):
            t = 2 * math.pi * k / seg
            c = math.cos(t)
            ly = c * length * (.42 if c < 0 else .58)
            out.append((math.sin(t) * width / 2 * sc * (1 - .35 * max(0, c) ** 2), y + dy + ly * sc, z))
        return out
    levels = [(z0, 1.12, 0), (z0 + .008, 1.0, 0), (z0 + h - .006, .94, rake), (z0 + h, .86, rake)]
    ids = [[K.v(p) for p in ring(*l)] for l in levels]
    for A, B in zip(ids, ids[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            K.face([A[k], A[j], B[j], B[k]], 'sub')
    K.face(ids[-1], 'nonskid')


def disc(K, x, y, z, r, region, h=.0022, seg=12):
    K.tube((x, y, z - .002), (x, y, z + h), r, r * .9, region, seg)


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
    ix, iy = .120, .125
    island = len(K.verts)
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

    K.scale_since(island, (ix, iy, z), 1.15)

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


def build_submarine():
    """diesel boat of the early 20th century: narrow hull, long flat casing, tower with an open bridge, deck gun"""
    K = Ship('submarine')
    st = [(-.37, .002, .016), (-.345, .014, .006), (-.30, .026, -.004), (-.22, .035, -.010), (-.08, .040, -.010),
          (.10, .038, -.010), (.22, .028, -.008), (.31, .016, -.004), (.37, .003, .004)]
    pressure_hull(K, st, 16)
    deck = [(-.385, .002), (-.33, .013), (-.22, .024), (-.05, .029), (.10, .027), (.24, .017), (.33, .008)]
    outline = [(w, y) for y, w in deck] + [(-w, y) for y, w in reversed(deck)]
    K.prism(outline, .016, .040, 'sub', top='wood')
    for y in [-.30 + .022 * i for i in range(27)]:  # limber holes of the casing
        x = interp(deck, y, 1)
        for sg in (-1, 1):
            K.plate([(sg * (x + .0006), y - .0055, .022), (sg * (x + .0006), y + .0055, .022),
                     (sg * (x + .0006), y + .0055, .031), (sg * (x + .0006), y - .0055, .031)], 'dark')
    # conning tower, bridge rail, gun platform aft, periscopes
    sail(K, .01, .038, .12, .036, .052)
    rail(K, [(sg * .012, y, .090) for sg, y in ((-1, -.01), (-1, -.035), (0, -.046), (1, -.035), (1, -.01))], .009)
    K.tube((0, .075, .040), (0, .075, .068), .006, .005, 'sub', 8)
    disc(K, 0, .078, .068, .022, 'nonskid', .003)
    rail(K, [(.021 * math.sin(a), .078 + .021 * math.cos(a), .070) for a in [-2.0 + .8 * i for i in range(6)]], .010)
    K.tube((0, .078, .070), (0, .078, .082), .004, .003, 'dark', 8)
    K.tube((0, .070, .083), (0, .108, .090), .0021, .0016, 'dark', 6)
    for y, h in ((.005, .085), (.026, .062)):
        K.tube((0, y, .090), (0, y, .090 + h), .0024, .0018, 'dark', 8)
        K.box((0, y - .002, .090 + h), (.0042, .008, .005), 'dark', chamfer=.0006)
    # deck gun
    K.tube((0, -.14, .040), (0, -.14, .054), .010, .007, 'dark', 12)
    K.box((0, -.138, .058), (.013, .020, .012), 'dark', taper=.8)
    K.tube((0, -.146, .061), (0, -.215, .068), .0038, .0026, 'dark', 10)
    # net cutter, jumping wires, anchors, hatches, bollards
    K.solid([(0, -.382, .040), (0, -.352, .040), (0, -.388, .070)], .0022, 'dark')
    wire(K, (0, -.386, .069), (0, -.005, .148))
    wire(K, (0, .33, .040), (0, .04, .130))
    for y in (-.25, -.075, .17, .25):
        disc(K, 0, y, .040, .0075, 'dark')
    for y in (-.31, -.19, .14, .29):
        for sg in (-1, 1):
            K.tube((sg * interp(deck, y, 1) * .6, y, .040), (sg * interp(deck, y, 1) * .6, y, .046), .002, .002, 'dark', 6)
    rail(K, [(0, -.33, .040), (0, -.29, .040), (0, -.25, .040)], .008)
    # bow and stern planes, rudder, screws
    for sg in (-1, 1):
        K.solid([(sg * .016, -.30, .002), (sg * .058, -.285, .002), (sg * .058, -.268, .002), (sg * .02, -.262, .002)],
                .003, 'sub')
        K.solid([(sg * .006, .32, -.002), (sg * .040, .345, -.002), (sg * .040, .365, -.002), (sg * .004, .37, -.002)],
                .003, 'sub')
    K.solid([(0, .355, -.02), (0, .385, -.02), (0, .385, .024), (0, .362, .024)], .004, 'sub')
    pennant(K, 0, .03, .152)
    K.tube((0, .03, .09), (0, .03, .153), .001, .0008, 'dark', 4)
    K.finish()


def cross_tail(K, y, r_root, span, fin_h):
    """rudder above and below, stern planes with end plates"""
    K.solid([(0, y - .075, .012), (0, y - .02, fin_h), (0, y + .012, fin_h), (0, y + .004, .0)], .008, 'sub')
    for sg in (-1, 1):
        K.solid([(sg * r_root, y - .065, -.002), (sg * span, y - .012, -.002), (sg * span, y + .012, -.002),
                 (sg * r_root * .4, y + .006, -.002)], .006, 'sub')
        K.solid([(sg * span, y - .015, -.018), (sg * span, y - .006, .026), (sg * span, y + .012, .026),
                 (sg * span, y + .016, -.018)], .004, 'sub')


def build_nuclear_submarine():
    """modern attack boat: round bow, long parallel body, tall sail with planes, pump jet"""
    K = Ship('nuclear_submarine')
    st = [(-.40, .006, -.012), (-.392, .022, -.012), (-.378, .034, -.012), (-.355, .042, -.012), (-.32, .047, -.012),
          (-.26, .050, -.012), (.10, .050, -.012), (.20, .043, -.010), (.28, .029, -.007), (.35, .015, -.004),
          (.39, .007, -.002)]
    pressure_hull(K, st, 20)
    walk = [(.006, -.37), (.019, -.29), (.019, .12), (.006, .24), (-.006, .24), (-.019, .12), (-.019, -.29), (-.006, -.37)]
    K.prism(walk, .028, .0405, 'sub', top='nonskid', inset=.002)
    sail(K, -.12, .036, .15, .030, .085)
    for sg in (-1, 1):
        K.solid([(sg * .012, -.152, .092), (sg * .066, -.136, .092), (sg * .066, -.118, .092), (sg * .012, -.108, .092)],
                .005, 'sub')
    for y, h, r in ((-.135, .066, .0028), (-.112, .046, .0022), (-.092, .030, .0036)):
        K.tube((0, y, .120), (0, y, .120 + h), r, r * .75, 'dark', 8)
    K.box((0, -.137, .187), (.006, .011, .007), 'dark', chamfer=.001)
    cross_tail(K, .37, .012, .066, .085)
    # pump jet
    K.tube((0, .372, -.002), (0, .408, -.002), .022, .019, 'sub', 16, caps=False)
    K.tube((0, .372, -.002), (0, .425, -.002), .007, .002, 'bronze', 10)
    # hatches, sonar windows, towed array fairing
    for y in (-.30, -.235, -.01, .05, .14):
        disc(K, 0, y, .0405, .0085, 'nonskid')
    for y in (-.265, .09):
        K.box((0, y, .041), (.016, .030, .002), 'dark', chamfer=.0005)
    for sg in (-1, 1):
        for y in (-.20, -.03, .12):
            K.box((sg * .046, y, .009), (.004, .060, .008), 'dark', chamfer=.001)
    K.tube((.018, .02, .030), (.018, .28, .016), .0042, .003, 'sub', 8)
    pennant(K, 0, -.085, .180)
    K.tube((0, -.085, .12), (0, -.085, .181), .001, .0008, 'dark', 4)
    K.finish()


def build_missile_submarine():
    """long ballistic-missile boat: the missile deck rises smoothly behind the sail"""
    K = Ship('missile_submarine')
    st = [(-.46, .006, -.012), (-.452, .024, -.012), (-.437, .038, -.012), (-.41, .048, -.012), (-.36, .054, -.012),
          (-.30, .056, -.012), (.22, .056, -.012), (.31, .046, -.010), (.39, .028, -.006), (.44, .012, -.003),
          (.46, .006, -.002)]
    pressure_hull(K, st, 20)
    hump = [(-.20, .008, .042), (-.15, .030, .058), (-.11, .038, .064), (.20, .038, .064), (.27, .028, .052),
            (.34, .006, .026)]
    rings = [[(-w - .012, y, .020), (-w, y, h - .006), (-w * .7, y, h), (w * .7, y, h), (w, y, h - .006),
              (w + .012, y, .020)] for y, w, h in hump]
    loft(K, rings, lambda j: 'nonskid' if j == 2 else 'sub', cap='sub')
    for i in range(8):  # two rows of flush hatches
        y = -.092 + i * .037
        for sg in (-1, 1):
            disc(K, sg * .0145, y, .064, .0122, 'sub', .0018, 14)
            disc(K, sg * .0145, y, .0656, .0085, 'nonskid', .0008, 12)
    sail(K, -.255, .038, .13, .034, .082)
    for sg in (-1, 1):
        K.solid([(sg * .014, -.285, .096), (sg * .074, -.268, .096), (sg * .074, -.25, .096), (sg * .014, -.238, .096)],
                .0055, 'sub')
    for y, h, r in ((-.268, .060, .0028), (-.245, .042, .0022), (-.225, .026, .0036)):
        K.tube((0, y, .118), (0, y, .118 + h), r, r * .75, 'dark', 8)
    cross_tail(K, .435, .014, .072, .095)
    K.tube((0, .445, -.002), (0, .485, -.002), .006, .002, 'bronze', 10)
    for k in range(7):
        a = 2 * math.pi * k / 7
        K.solid([(0, .465, -.002), (.026 * math.sin(a), .468, -.002 + .026 * math.cos(a)),
                 (.024 * math.sin(a + .45), .472, -.002 + .024 * math.cos(a + .45))], .0014, 'bronze')
    for y in (-.37, -.33, .30):
        disc(K, 0, y, .0445 if y < 0 else .040, .0085, 'nonskid')
    pennant(K, 0, -.218, .178)
    K.tube((0, -.218, .12), (0, -.218, .179), .001, .0008, 'dark', 4)
    K.finish()


def build_unmanned_submarine():
    """large underwater drone: slender matte body, small fin, X tail, ducted screw"""
    K = Ship('unmanned_submarine')
    st = [(-.215, .004, .004), (-.208, .016, .004), (-.192, .023, .004), (-.165, .027, .004), (.11, .027, .004),
          (.16, .019, .004), (.20, .008, .004)]
    pressure_hull(K, st, 18, under='dark')
    for y in (-.155, -.06, .06, .105):  # joints between the modules
        K.tube((0, y - .0016, .004), (0, y + .0016, .004), .0276, .0276, 'dark', 18, caps=False)
    spine = [(.007, -.14), (.009, .09), (-.009, .09), (-.007, -.14)]
    K.prism(spine, .024, .033, 'sub', top='nonskid', inset=.002)
    K.solid([(0, -.055, .030), (0, -.035, .064), (0, -.008, .064), (0, .002, .030)], .006, 'sub')
    K.tube((0, -.02, .064), (0, -.02, .098), .0022, .0017, 'dark', 8)
    K.box((0, -.02, .100), (.006, .009, .006), 'jet', chamfer=.001)
    wire(K, (0, -.008, .062), (0, .004, .092))
    for y in (-.11, .05):
        disc(K, 0, y, .033, .005, 'paint')
    for a in (45, 135, 225, 315):
        dx, dz = math.cos(math.radians(a)), math.sin(math.radians(a))
        P = lambda r, y: (dx * r, y, .004 + dz * r)
        K.solid([P(.014, .14), P(.050, .175), P(.050, .198), P(.008, .196)], .003, 'sub')
    K.tube((0, .198, .004), (0, .228, .004), .019, .016, 'dark', 16, caps=False)
    K.tube((0, .195, .004), (0, .232, .004), .005, .002, 'bronze', 8)
    for a in range(0, 360, 72):
        dx, dz = math.cos(math.radians(a)), math.sin(math.radians(a))
        wire(K, (0, .212, .004), (dx * .017, .214, .004 + dz * .017), .0012)
    pennant(K, 0, -.017, .090, .024, .011)
    K.finish(ao_dist=.03)


def build_sea_drone():
    """unmanned surface boat: low faceted grey hull, angular housing, sensor head and a remote gun"""
    K = Ship('sea_drone')
    st = [(-.205, .001, .004, .018, .050), (-.15, .022, .033, -.012, .044), (-.05, .040, .049, -.018, .036),
          (.09, .045, .050, -.018, .032), (.165, .042, .047, -.012, .032)]
    surface_hull(K, st, 'nonskid')
    for sg in (-1, 1):  # rubbing strake
        for a, b in zip(st, st[1:]):
            K.tube((sg * a[2], a[0], a[4] - .003), (sg * b[2], b[0], b[4] - .003), .0028, .0028, 'dark', 6)
    K.box((0, .02, .050), (.052, .105, .032), 'paint', taper=.62, rake=.014, chamfer=.004)
    K.box((0, -.016, .058), (.034, .006, .008), 'dark', chamfer=.001)
    K.box((0, .045, .076), (.022, .034, .022), 'paint', taper=.55, rake=.006)
    K.tube((0, .048, .087), (0, .048, .122), .0032, .0022, 'paint', 8)
    K.box((0, .048, .126), (.015, .015, .012), 'jet', taper=.8)
    K.box((0, .040, .126), (.007, .002, .005), 'dark', chamfer=0)
    for x, y, h in ((-.014, .062, .075), (.014, .07, .055)):
        wire(K, (x, y, .064), (x * 1.3, y + .02, .064 + h))
    K.tube((0, -.095, .038), (0, -.095, .050), .012, .010, 'paint', 12)
    K.box((0, -.093, .055), (.017, .022, .012), 'dark', taper=.8)
    K.tube((.003, -.10, .056), (.003, -.142, .057), .0022, .0017, 'dark', 8)
    for y in (-.06, .115):
        K.box((0, y, .0355), (.03, .026, .004), 'paint', chamfer=.001)
    for x in (-.022, .022):  # launch tubes and water jets
        K.tube((x, .098, .042), (x, .150, .044), .0072, .0072, 'paint', 10)
        K.tube((x, .097, .042), (x, .099, .042), .0058, .0058, 'dark', 10)
        K.tube((x, .165, .010), (x, .188, .008), .010, .008, 'dark', 10)
    rail(K, [(-.044, .08, .033), (-.042, .16, .033), (.042, .16, .033), (.044, .08, .033)], .009)
    pennant(K, 0, .05, .152, .028, .012)
    K.tube((0, .05, .13), (0, .05, .153), .0008, .0006, 'dark', 4)
    K.finish(ao_dist=.03)


def build_destroyer():
    """modern guided-missile destroyer: long flared hull, gun and launch cells forward, hangar and pad aft"""
    K = Ship('destroyer')
    st = [(-.43, .001, .003, .012, .100), (-.40, .009, .022, -.012, .090), (-.32, .027, .046, -.026, .074),
          (-.20, .042, .055, -.03, .062), (-.02, .050, .058, -.03, .056), (.20, .050, .058, -.03, .052),
          (.34, .045, .054, -.022, .052), (.41, .040, .049, -.010, .052)]
    surface_hull(K, st)
    d = lambda y: interp(st, y, 4)
    # gun
    K.tube((0, -.30, d(-.30) - .004), (0, -.30, d(-.30) + .007), .022, .021, 'paint', 16)
    K.box((0, -.296, d(-.30) + .019), (.030, .040, .024), 'paint', taper=.6, rake=.005, chamfer=.004)
    K.tube((0, -.308, d(-.30) + .022), (0, -.375, d(-.30) + .029), .0036, .0026, 'dark', 10)
    # launch cells: forward and aft
    for y0, rows in ((-.245, 4), (.135, 3)):
        for i in range(rows):
            for j in range(4):
                K.box((-.024 + j * .016, y0 + i * .016, d(y0) + .0004), (.013, .013, .0022), 'dark', chamfer=.0005)
    # forward superstructure with bridge and flat radar faces
    z = d(-.06)
    K.box((0, -.075, z + .018), (.092, .14, .040), 'paint', taper=.9, chamfer=.004)
    K.box((0, -.095, z + .047), (.078, .085, .018), 'paint', taper=.93)
    K.box((0, -.098, z + .062), (.074, .078, .012), 'windows', chamfer=.001)
    K.box((0, -.096, z + .071), (.078, .082, .005), 'paint', chamfer=.001)
    for sg in (-1, 1):
        K.box((sg * .041, -.062, z + .045), (.006, .036, .028), 'nonskid', chamfer=.001)
        K.tube((sg * .044, -.108, z + .055), (sg * .060, -.108, z + .055), .0016, .0016, 'paint', 4)
        K.box((sg * .061, -.108, z + .056), (.008, .014, .006), 'paint', chamfer=.001)
    # tripod mast with yards and radar
    mz = z + .072
    for x, y in ((-.016, -.055), (.016, -.055), (0, -.085)):
        K.tube((x, y, mz), (x * .15, -.062, mz + .085), .0022, .0015, 'paint', 6)
    for h, wd in ((.040, .064), (.064, .046)):
        K.tube((-wd / 2, -.062, mz + h), (wd / 2, -.062, mz + h), .0014, .0014, 'paint', 4)
    K.box((0, -.066, mz + .052), (.020, .022, .004), 'paint', chamfer=.001)
    K.box((0, -.070, mz + .060), (.026, .005, .010), 'nonskid', chamfer=.001)
    K.tube((0, -.062, mz + .085), (0, -.062, mz + .125), .0014, .0008, 'paint', 5)
    disc(K, 0, -.110, z + .074, .008, 'jet', .011)
    # two uptakes
    for y in (.035, .10):
        K.box((0, y, d(y) + .030), (.052, .044, .062), 'paint', taper=.74, rake=.008, chamfer=.004)
        K.box((0, y + .010, d(y) + .066), (.032, .026, .010), 'dark', taper=.9, rake=.002)
    # boats, torpedo tubes, close-in gun
    for sg in (-1, 1):
        K.tube((sg * .045, .045, d(.05) + .010), (sg * .045, .09, d(.05) + .010), .0075, .0075, 'dark', 8)
        for k in (-.006, .0, .006):
            K.tube((sg * .040 + k, .15, d(.16) + .012), (sg * .040 + k, .185, d(.16) + .012), .0027, .0027, 'jet', 6)
    # hangar and flight pad
    K.box((0, .215, d(.21) + .024), (.085, .075, .050), 'paint', taper=.93, chamfer=.004)
    for x in (-.018, .018):
        K.box((x, .2525, d(.25) + .019), (.028, .003, .030), 'dark', chamfer=0)
    K.tube((0, .20, d(.2) + .048), (0, .20, d(.2) + .057), .011, .009, 'paint', 12)
    disc(K, 0, .20, d(.2) + .062, .007, 'jet', .010)
    K.tube((0, .198, d(.2) + .064), (0, .172, d(.2) + .067), .0018, .0014, 'dark', 6)
    pz = d(.33) + .0016
    for a in range(18):
        t0, t1 = 2 * math.pi * a / 18, 2 * math.pi * (a + 1) / 18
        K.plate([(r * math.sin(t), .335 + r * math.cos(t), pz) for r, t in
                 ((.026, t0), (.026, t1), (.0225, t1), (.0225, t0))], 'jet')
    K.plate([(-.0022, .28, pz), (.0022, .28, pz), (.0022, .40, pz), (-.0022, .40, pz)], 'jet')
    # anchors, guard rails, jackstaff
    for sg in (-1, 1):
        K.box((sg * .030, -.352, .050), (.006, .016, .014), 'dark', chamfer=.001)
        rail(K, [(sg * interp(st, y, 2) * .96, y, d(y)) for y in (-.40, -.36, -.32, -.27, -.21, -.155)])
        rail(K, [(sg * interp(st, y, 2) * .96, y, d(y)) for y in (.26, .31, .36, .405)])
    wire(K, (0, -.062, mz + .125), (0, -.41, d(-.41)))
    K.tube((0, .40, d(.4)), (0, .40, d(.4) + .05), .0012, .001, 'paint', 4)
    pennant(K, 0, -.062, mz + .122, .036, .015)
    K.finish()


def build_galley():
    """war galley: long low wooden hull, bronze ram, a bank of oars each side, one linen sail"""
    K = Ship('galley')
    st = [(-.33, .004, .014, .020, .085), (-.28, .030, .046, -.008, .062), (-.18, .052, .068, -.022, .052),
          (.0, .060, .076, -.025, .048), (.16, .056, .072, -.022, .052), (.26, .040, .058, -.012, .066),
          (.33, .014, .028, .006, .094)]
    rings = []
    for y, w, wt, zb, top in st:
        half = [(w * .15, zb), (w * .75, -.006), (w, .012), (wt * .96, top * .7), (wt, top), (wt * .88, top + .002),
                (wt * .84, top - .016)]
        rings.append([(-x, y, z) for x, z in reversed(half)] + [(x, y, z) for x, z in half])
    y0, y1 = st[0][0], st[-1][0]
    ids = loft(K, rings, lambda j: 'dark' if j in (1, 11) else 'wood', cap='wood')
    for A, B in zip(ids, ids[1:]):  # the deck inside the bulwark
        K.face([A[0], B[0], B[-1], A[-1]], 'wood',
               [(.0, 0), (1, 0), (1, 1), (0, 1)])
    d = lambda y: interp(st, y, 4) - .016
    wale = lambda y: interp(st, y, 2)
    for sg in (-1, 1):  # wales along the sides
        for a, b in zip(st, st[1:]):
            K.tube((sg * a[2] * 1.0, a[0], a[4] - .004), (sg * b[2] * 1.0, b[0], b[4] - .004), .004, .004, 'dark', 6)
    # ram
    K.tube((0, -.29, .012), (0, -.385, .006), .018, .011, 'bronze', 12)
    K.box((0, -.384, .008), (.040, .016, .024), 'bronze', chamfer=.003)
    for z in (.017, .008, -.001):  # three blunt prongs
        K.box((0, -.406, z), (.030, .030, .0055), 'bronze', taper=.9, chamfer=.0015)
    # stem and curled stern post
    for pts in ([(.32, .085), (.362, .125), (.374, .175), (.362, .212), (.336, .222), (.320, .206)],
                [(-.325, .075), (-.35, .115), (-.348, .158)]):
        for (ya, za), (yb, zb) in zip(pts, pts[1:]):
            K.tube((0, ya, za), (0, yb, zb), .0085, .007, 'wood', 8)
    for sg in (-1, 1):  # eyes
        x = wale(-.27) * .97
        K.tube((sg * (x - .005), -.27, .040), (sg * (x + .002), -.27, .040), .0085, .0085, 'linen', 10)
        K.tube((sg * (x - .002), -.27, .040), (sg * (x + .0035), -.27, .040), .0036, .0036, 'dark', 8)
    # stern shelter and steering oars
    zs = d(.23)
    for x in (-.03, .03):
        for y in (.19, .26):
            K.tube((x, y, zs), (x, y, zs + .048), .0028, .0028, 'wood', 6)
    K.solid([(-.04, .178, zs + .047), (0, .178, zs + .062), (0, .272, zs + .062), (-.04, .272, zs + .047)], .004, 'rust')
    K.solid([(0, .178, zs + .062), (.04, .178, zs + .047), (.04, .272, zs + .047), (0, .272, zs + .062)], .004, 'rust')
    for sg in (-1, 1):
        K.tube((sg * .044, .24, .085), (sg * .068, .33, -.004), .0034, .0034, 'wood', 6)
        K.box((sg * .070, .337, -.008), (.006, .026, .036), 'wood', chamfer=.001)
    # oars with blades, shields above the oar ports
    for i in range(13):
        y = -.215 + i * .0325
        x = wale(y) * .93
        for sg in (-1, 1):
            tip = (sg * (x + .088), y + .030, .000)
            K.tube((sg * x, y, .026), tip, .0024, .0022, 'wood', 5, caps=False)
            K.solid([(sg * (x + .083), y + .027, .004), (sg * (x + .118), y + .036, -.010),
                     (sg * (x + .114), y + .048, -.010), (sg * (x + .083), y + .036, .004)], .0028, 'wood')
            K.tube((sg * (x + .002), y, .020), (sg * (x + .009), y, .020), .0042, .0042, 'dark', 4)
    for i in range(10):
        y = -.19 + i * .041
        x = wale(y)
        z = interp(st, y, 4) - .002
        for sg in (-1, 1):
            K.tube((sg * (x - .003), y, z), (sg * (x + .006), y, z), .0145, .0135, 'bronze' if i % 3 else 'rust', 9)
            K.tube((sg * (x + .006), y, z), (sg * (x + .010), y, z), .0048, .002, 'dark', 5)
    # mast, yard, sail and rigging
    top = .38
    K.tube((0, -.02, d(-.02)), (0, -.02, top), .0085, .0055, 'wood', 10)
    for z, hw in ((.335, .150), (.160, .136)):
        K.tube((-hw, -.032, z), (hw, -.032, z), .0042, .0042, 'wood', 6)
    nu, nv = 10, 6
    grid = {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            hw = .130 + .012 * v
            grid[i, j] = K.v((-hw + 2 * hw * u, -.036 - .040 * math.sin(math.pi * u) * math.sin(math.pi * (.1 + .8 * v)),
                              .162 + .172 * v))
    for i in range(nu):
        for j in range(nv):
            K.face([grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]], 'linen',
                   [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)])
    for p in ((0, -.345, .150), (0, .345, .210), (-.072, .06, .055), (.072, .06, .055)):
        wire(K, (0, -.02, top - .01), p)
    for sg in (-1, 1):
        wire(K, (sg * .150, -.032, .335), (sg * .070, .15, .058))
    pennant(K, 0, -.02, top + .002, .055, .02)
    K.finish()


MODELS = dict(aircraft_carrier=build_carrier, destroyer=build_destroyer, galley=build_galley,
              submarine=build_submarine, nuclear_submarine=build_nuclear_submarine,
              missile_submarine=build_missile_submarine, unmanned_submarine=build_unmanned_submarine,
              sea_drone=build_sea_drone)

if __name__ == '__main__':
    for name in sys.argv[sys.argv.index('--') + 2:] or MODELS:
        MODELS[name]()
    print('done')
