"""Draft models of the missiles. Run: python3 build_missiles.py -- <out dir> [name ...]

v2_rocket stands on its launch table, cruise_missile leaves the inclined rail of a launcher truck,
ballistic_missile is raised on a four-axle transporter-erector, icbm stands in its opened silo,
nuclear_warhead is three re-entry vehicles on a transport trailer. All stand on the ground (the manifest
takes back the lift the game gives air units with groundOffset -0.1). Modelled in metres."""
import math
from airkit import *          # imports bpy first
from mathutils import Vector, Matrix

RX = lambda a: Matrix.Rotation(a, 3, 'X')


def mirrored(fn):
    for s in (-1, 1):
        fn(s)


def wheel(b, x, y, z, r, w=.42):
    b.turned([(-w / 2, r * .78), (-w * .3, r), (w * .3, r), (w / 2, r * .78)], (x, y, z), 'rubber', axis='x', n=12)
    b.turned([(-w / 2 - .02, r * .5), (w / 2 + .02, r * .5)], (x, y, z), 'olive_dark', axis='x', n=8)


def fins(b, y_or_none, base, root, tip, span, thick, paint, angles, center=(0, 0)):
    """tail fins of an upright missile: base z, root chord, tip chord, span from the axis surface r"""
    r = y_or_none
    for a in angles:
        d = Vector((math.cos(a), math.sin(a), 0)); t = Vector((-math.sin(a), math.cos(a), 0)) * thick / 2
        c = Vector((center[0], center[1], 0))
        ring = lambda rad, z0, z1, k: [c + d * rad + t * k + Vector((0, 0, z0)), c + d * rad + t * k + Vector((0, 0, z1)),
                                       c + d * rad - t * k + Vector((0, 0, z1)), c + d * rad - t * k + Vector((0, 0, z0))]
        b.loft([ring(r * .7, base, base + root, 1.0), ring(r + span, base - root * .06, base - root * .06 + tip, .55)], paint)


def truck(b, y0, y1, axles, half=1.35, deck=1.55):
    """a military flatbed: chassis from y0 (front) to y1, cab at the front, wheels at the given y"""
    b.box((0, (y0 + y1) / 2, deck - .35), (1.5, y1 - y0 - .2, .4), 'steel_dark', bevel=0)
    b.box((0, (y0 + y1) / 2 + 1.1, deck - .02), (half * 2, y1 - y0 - 2.6, .22), 'olive', bevel=.05)
    # cab: sloped front, framed windscreen and side windows
    cab = [(y0, .55, deck + .75), (y0 + .25, .5, deck + 1.0), (y0 + .65, .5, deck + 1.55), (y0 + 2.2, .5, deck + 1.55)]
    b.hull([(y0, half * .94, deck + .55, deck - .5, 7), (y0 + .25, half, deck + .72, deck - .5, 7),
            (y0 + .75, half, deck + 1.55, deck - .5, 7), (y0 + 2.2, half, deck + 1.55, deck - .5, 7)], 'olive', n=16)
    mirrored(lambda s: (b.box((s * half * .47, y0 + .46, deck + 1.13), (half * .72, .08, .62), 'glass', bevel=0,
                              rot=RX(-.54), kind='glass'),
                        b.box((s * (half + .005), y0 + 1.35, deck + 1.05), (.05, .8, .55), 'glass', bevel=0, kind='glass'),
                        b.box((s * (half + .02), y0 + 1.95, deck + .35), (.04, .05, 1.6), 'olive_dark', bevel=0),
                        b.box((s * half * .72, y0 - .02, deck - .02), (.34, .08, .2), 'silver', bevel=0),
                        b.box((s * (half - .05), y0 + .9, deck - .72), (.45, 1.1, .12), 'olive_dark', bevel=0),
                        b.rod((s * (half + .25), y0 + .5, deck + .9), (s * (half + .25), y0 + .5, deck + 1.35), .05, 'black', 4)))
    b.box((0, y0 - .06, deck - .42), (half * 2, .22, .36), 'olive_dark', bevel=.06)
    b.box((0, y0 - .03, deck + .12), (half * 1.1, .05, .42), 'black', bevel=0)
    for y in axles:
        mirrored(lambda s: (wheel(b, s * (half - .1), y, .62, .62),
                            b.box((s * (half - .08), y, 1.3), (.6, 1.35, .08), 'olive_dark', bevel=0)))
    mirrored(lambda s: b.box((s * (half - .15), y1 - 1.6 if y1 - y0 > 9 else (y0 + y1) / 2 + .4, deck - .55), (.3, 1.2, .5),
                             'olive_dark', bevel=.08))


def missile_body(b, pos, axis_rot, st, paint, n=14):
    """body of revolution along a tilted axis: stations (distance from the base, radius)"""
    base = Vector(pos); ax = axis_rot @ Vector((0, 0, 1))
    u = Vector((1, 0, 0)); v = ax.cross(u)
    rings = [[base + ax * d + (u * math.cos(2 * math.pi * i / n) + v * math.sin(2 * math.pi * i / n)) * r for i in range(n)]
             for d, r in st]
    b.loft(rings, paint)
    return lambda d, x=0.0, w=0.0: base + ax * d + u * x + v * w


# ------------------------------------------------------------------ V2: 14 m, 1.65 m, on its firing table
def v2():
    b = Part('v2_rocket')
    r = .825
    prof = [(1.25, .42), (2.0, .62), (3.2, .77), (4.6, r), (7.6, r), (9.4, .76), (11.0, .60), (12.4, .40), (13.6, .19), (14.3, .045)]
    n = 20
    # paint quarters of the test rounds, muted: each height band alternates light and dark round the body
    for (z0, r0), (z1, r1) in zip(prof[:-1], prof[1:]):
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            quad = int((i + .5) / (n / 4)) % 2
            paint = 'white' if (z0 >= 4.5 and z0 < 7.5 and quad) else 'black' if (z0 >= 4.5 and z0 < 7.5) else 'olive'
            q = [b.bm.verts.new((r0 * math.cos(a0), r0 * math.sin(a0), z0)), b.bm.verts.new((r0 * math.cos(a1), r0 * math.sin(a1), z0)),
                 b.bm.verts.new((r1 * math.cos(a1), r1 * math.sin(a1), z1)), b.bm.verts.new((r1 * math.cos(a0), r1 * math.sin(a0), z1))]
            b.face(q, paint)
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts, dist=.001)
    b.turned([(.95, .50), (1.25, .42)], (0, 0, 0), 'steel_dark', n=16)
    b.turned([(14.3, .045), (14.75, .012)], (0, 0, 0), 'steel_dark', n=6)
    # four swept fins with control vanes
    angles = [math.pi / 4 + i * math.pi / 2 for i in range(4)]
    for a in angles:
        d = Vector((math.cos(a), math.sin(a), 0)); t = Vector((-math.sin(a), math.cos(a), 0))
        outline = [(.55, 4.9), (1.02, 3.7), (1.78, 1.9), (1.78, .95), (1.2, .95), (.95, 1.35), (.45, 1.5)]
        rings = [[d * rad + t * off + Vector((0, 0, z)) for rad, z in outline] for off in (-.05, .05)]
        b.loft(rings, 'olive' if int(a / (math.pi / 2)) % 2 else 'white')
        b.box(tuple(d * 1.5 + Vector((0, 0, .9))), (.36, .07, .22), 'steel_dark', bevel=0, rot=Matrix.Rotation(a, 3, 'Z'))
    # rings, hatches
    for z, rad in ((4.55, r + .012), (7.55, r + .012), (10.3, .68)):
        b.turned([(z - .05, rad), (z + .05, rad)], (0, 0, 0), 'olive_dark', n=20)
    b.box((0, -.80, 8.4), (.5, .05, .7), 'olive_dark', bevel=0, rot=RX(-.06))
    # owner colour: one narrow band below the nose section
    b.turned([(9.55, .755), (9.85, .73)], (0, 0, 0), 'white', n=20, kind='owner')
    # firing table: steel ring on four jacks, flame deflector, concrete slab, cable mast
    b.box((0, 0, .09), (5.2, 5.2, .18), 'concrete', bevel=.06)
    n2 = 16
    for i in range(n2):
        a0, a1 = 2 * math.pi * i / n2, 2 * math.pi * (i + 1) / n2
        b.rod((1.55 * math.cos(a0), 1.55 * math.sin(a0), .95), (1.55 * math.cos(a1), 1.55 * math.sin(a1), .95), .13, 'olive_dark', 6)
    for a in angles:
        d = Vector((math.cos(a), math.sin(a), 0))
        b.rod(tuple(d * 1.55 + Vector((0, 0, .95))), tuple(d * 2.0 + Vector((0, 0, .2))), .11, 'olive_dark', 6)
        b.box(tuple(d * 2.0 + Vector((0, 0, .24))), (.45, .45, .14), 'steel_dark', bevel=.03)
        b.rod(tuple(d * 1.55 + Vector((0, 0, .95))), tuple(d * .75 + Vector((0, 0, 1.1))), .09, 'olive_dark', 6)
    b.turned([(.18, .85), (.62, .2), (.8, .03)], (0, 0, 0), 'steel_dark', n=12)
    mast = [(2.25, .7, z) for z in (.18, 8.2)]
    b.rod(mast[0], mast[1], .09, 'olive_dark', 6)
    for z in (1.6, 3.2, 4.8, 6.4):
        b.rod((2.25, .7, z), (2.05, .65, z + 1.6), .035, 'olive_dark', 4)
    b.rod((2.25, .7, 8.1), (.55, .25, 9.0), .035, 'black', 4)
    for x, y in ((-2.1, 1.7), (-1.75, 2.1), (-2.15, 2.1)):
        b.turned([(.18, .26), (1.0, .26), (1.06, .18)], (x, y, 0), 'olive', n=10)
    build('v2_rocket', [b], .054, soot=[((0, 0, .6), 1.8)], ao_dist=1.5, lift=0)


# ------------------------------------------------------------------ cruise missile: 6 m, on the inclined rail of a three-axle launcher
def cruise():
    b = Part('cruise_missile')
    truck(b, -5.4, 4.4, (-4.0, 1.3, 2.75), half=1.3)
    rot = RX(math.pi / 2 - .36)
    rail_base = Vector((0, 3.9, 2.0))
    ax = rot @ Vector((0, 0, 1))
    # launch rail and its ram
    for x in (-.45, .45):
        b.rod(tuple(rail_base + Vector((x, 0, 0))), tuple(rail_base + ax * 6.6 + Vector((x, 0, 0))), .12, 'olive_dark', 6)
        b.rod((x, 1.0, 1.65), tuple(rail_base + ax * 3.6 + Vector((x * .7, 0, -.1))), .11, 'steel_dark', 6)
    for d in (.3, 1.8, 3.3, 4.8, 6.3):
        b.box(tuple(rail_base + ax * d), (1.0, .16, .14), 'olive_dark', bevel=0, rot=RX(-.36))
    off = Vector((0, .16, .44))                        # above the rail
    at = missile_body(b, rail_base + off + ax * .5, rot,
                      [(0, .22), (.45, .36), (4.9, .36), (5.5, .32), (5.95, .19), (6.15, .03)], 'grey', n=16)
    missile_body(b, rail_base + off + ax * .02, rot, [(0, .27), (.48, .33)], 'steel_dark', n=12)        # booster
    up = ax.cross(Vector((1, 0, 0))); up = up if up.z > 0 else -up
    x = Vector((1, 0, 0))
    mid = rail_base + off + ax * .5

    def surface(d0, chord_root, chord_tip, span, direction, sweep, thick=.05):
        n_ = direction.cross(ax).normalized() * thick / 2
        def ring(dist, lead, chord, k):
            c = mid + ax * (d0 - lead) + direction * dist
            return [c, c - ax * chord * .5 + n_ * k, c - ax * chord, c - ax * chord * .5 - n_ * k]
        b.loft([ring(.25, 0, chord_root, 1), ring(span, sweep, chord_tip, .5)], 'grey_dark')

    for s in (-1, 1):
        surface(3.3, .75, .42, 1.75, x * s, .28)
    for direction in (x, -x, up, -up):
        surface(.75, .55, .3, .9, direction, .25)
    # intake under the body
    b.box(tuple(mid + ax * 1.9 - up * .42), (.34, .8, .22), 'steel_dark', bevel=.07, rot=RX(-.36))
    missile_body(b, mid + ax * 4.35, rot, [(0, .366), (.14, .366)], 'grey_dark', n=16)
    # owner colour: one narrow band ahead of the wing
    base = mid + ax * 3.75
    u = Vector((1, 0, 0)); v = ax.cross(u)
    rings = [[base + ax * d + (u * math.cos(2 * math.pi * i / 16) + v * math.sin(2 * math.pi * i / 16)) * .368 for i in range(16)]
             for d in (0, .2)]
    b.loft(rings, 'white', 'owner', False, False)
    # outriggers
    mirrored(lambda s: (b.rod((s * .9, 3.6, 1.15), (s * 1.9, 3.6, .2), .11, 'olive_dark', 6),
                        b.box((s * 1.9, 3.6, .09), (.55, .55, .14), 'steel_dark', bevel=.03)))
    build('cruise_missile', [b], .072, ao_dist=1.2, lift=0)


# ------------------------------------------------------------------ ballistic missile: 9 m theatre missile raised on an 8x8 erector
def ballistic():
    b = Part('ballistic_missile')
    truck(b, -6.2, 5.4, (-4.7, -3.1, 1.6, 3.2), half=1.45)
    lean = .10
    rot = RX(-lean)                                    # nearly upright, leaning a little towards the cab
    base = Vector((0, 4.9, 1.95))
    at = missile_body(b, base, rot, [(.25, .46), (.55, .58), (6.3, .58), (7.4, .46), (8.4, .27), (9.2, .04)], 'grey', n=18)
    missile_body(b, base, rot, [(0, .36), (.3, .30)], 'steel_dark', n=12)
    for d in (1.6, 6.2):
        missile_body(b, base + (rot @ Vector((0, 0, d))), rot, [(0, .595), (.12, .595)], 'grey_dark', n=18)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-math.sin(a), math.cos(a), 0)) * .035
        ring = lambda rad, z0, z1: [at(0) + rot @ (out * rad + side + Vector((0, 0, z0))), at(0) + rot @ (out * rad + side + Vector((0, 0, z1))),
                                    at(0) + rot @ (out * rad - side + Vector((0, 0, z1))), at(0) + rot @ (out * rad - side + Vector((0, 0, z0)))]
        b.loft([ring(.45, .35, 1.7), ring(1.15, .25, .95)], 'grey_dark')
    missile_body(b, base + (rot @ Vector((0, 0, 5.55))), rot, [(0, .592), (.26, .592)], 'white', n=18)
    # recolour the last loft as the owner band
    owner = material('owner')
    if owner not in b.mats:
        b.mats.append(owner)
    b.bm.faces.ensure_lookup_table()
    for f in b.bm.faces[-20:]:
        f.material_index = b.mats.index(owner)
        for l in f.loops:
            l[b.col] = (1, 1, 1, 1)
    # erector arm, rams, launch table and jacks
    for x in (-.42, .42):
        b.rod((x, 4.35, 1.7), (x, 4.35 - 5.6 * math.sin(lean), 1.7 + 5.6 * math.cos(lean)), .13, 'olive_dark', 6)
        b.rod((x * 1.4, 1.9, 1.7), (x, 4.0, 4.9), .12, 'steel_dark', 6)
        b.rod((x * 1.4, 1.9, 1.7), (x * 1.4, 3.0, 3.2), .17, 'olive', 8)
    for d in (2.4, 5.0):
        b.box((0, 4.45 - d * math.sin(lean), 1.8 + d * math.cos(lean)), (1.25, .18, .2), 'olive_dark', bevel=0)
    b.turned([(1.55, .85), (1.8, .85), (1.92, .5)], (0, 4.9, 0), 'olive_dark', n=16)
    mirrored(lambda s: (b.rod((s * .9, 4.9, 1.3), (s * 1.95, 5.1, .2), .14, 'olive_dark', 6),
                        b.box((s * 1.95, 5.1, .1), (.7, .7, .16), 'steel_dark', bevel=.04),
                        b.box((s * 1.2, -.7, 1.95), (.55, 2.6, .55), 'olive', bevel=.1),
                        b.box((s * 1.485, -.7, 1.95), (.03, 2.2, .3), 'olive_dark', bevel=0)))
    build('ballistic_missile', [b], .074, soot=[((0, 4.9, 1.9), 1.4)], ao_dist=1.4, lift=0)


# ------------------------------------------------------------------ ICBM: a three-stage missile standing out of its opened silo
def icbm():
    b = Part('icbm')
    # concrete apron (octagon), collar with the dark shaft, the sliding door on its rails
    def octagon(r, z, k=8):
        return [(r * math.cos(2 * math.pi * (i + .5) / k), r * math.sin(2 * math.pi * (i + .5) / k), z) for i in range(k)]
    b.loft([octagon(6.2, 0), octagon(6.0, .3)], 'concrete')
    b.turned([(.3, 2.55), (1.0, 2.45), (1.0, 1.85), (.55, 1.8)], (0, 0, 0), 'concrete_dark', n=20)
    b.turned([(.32, 1.83), (.34, 1.83)], (0, 0, 0), 'black', n=20)
    b.box((4.0, 0, .75), (2.6, 4.6, .7), 'concrete', bevel=.18)
    for i in range(5):
        b.box((4.0, -1.8 + i * .9, 1.12), (2.62, .2, .06), 'hazard' if i % 2 == 0 else 'black', bevel=0)
    mirrored(lambda s: b.box((2.6, s * 2.45, .36), (6.0, .22, .14), 'steel_dark', bevel=0))
    for i in range(12):
        a = 2 * math.pi * i / 12
        b.box((2.2 * math.cos(a), 2.2 * math.sin(a), 1.06), (.34, .34, .12), 'steel_dark', bevel=.03, rot=Matrix.Rotation(a, 3, 'Z'))
    # the missile: three stages with interstage rings
    b.turned([(.5, 1.0), (6.9, 1.0)], (0, 0, 0), 'white', n=20)
    b.turned([(6.9, 1.02), (7.25, 1.02)], (0, 0, 0), 'steel_dark', n=20)
    b.turned([(7.25, .98), (7.6, .84), (11.2, .84)], (0, 0, 0), 'white', n=20)
    b.turned([(11.2, .87), (11.55, .87)], (0, 0, 0), 'steel_dark', n=20)
    b.turned([(11.55, .83), (11.9, .70), (13.9, .70)], (0, 0, 0), 'grey', n=20)
    b.turned([(13.9, .72), (14.15, .72)], (0, 0, 0), 'black', n=20)
    b.turned([(14.15, .70), (15.3, .55), (16.2, .34), (16.6, .08)], (0, 0, 0), 'olive_dark', n=20)
    for a in (-math.pi / 2, math.pi / 6, math.pi * 5 / 6):       # raceways
        b.box((1.02 * math.cos(a), 1.02 * math.sin(a), 4.0), (.16, .12, 5.6), 'grey_dark', bevel=0, rot=Matrix.Rotation(a, 3, 'Z'))
    for z in (2.2, 4.6, 9.2):
        rad = 1.012 if z < 6.9 else .852
        b.turned([(z, rad), (z + .07, rad)], (0, 0, 0), 'grey_dark', n=20)
    b.turned([(9.9, .853), (10.3, .853)], (0, 0, 0), 'white', n=20, kind='owner')
    # access hut, vents and a lamp post
    b.box((-3.9, 2.4, .85), (1.7, 1.5, 1.1), 'concrete_dark', bevel=.1)
    b.box((-3.9, 1.63, .68), (.6, .05, .8), 'steel_dark', bevel=0)
    for x, y in ((-3.6, -3.0), (-2.6, -3.9)):
        b.turned([(.3, .35), (.9, .3), (.95, .45), (1.1, .1)], (x, y, 0), 'steel_dark', n=10)
    b.rod((3.3, -3.6, .3), (3.3, -3.6, 3.2), .09, 'steel_dark', 6)
    b.box((3.3, -3.6, 3.3), (.5, .3, .2), 'silver', bevel=.04)
    build('icbm', [b], .057, ao_dist=1.8, lift=0, soot=[((0, 0, 1.0), 2.2)])


# ------------------------------------------------------------------ nuclear warhead: three re-entry vehicles on a transport trailer
def warhead():
    b = Part('nuclear_warhead')
    # trailer with drawbar and two axles
    b.box((0, .3, 1.15), (3.2, 5.4, .3), 'olive', bevel=.08)
    b.box((0, .3, .92), (2.0, 5.0, .2), 'steel_dark', bevel=0)
    mirrored(lambda s: (b.rod((s * .9, -2.3, 1.0), (0, -4.1, .8), .11, 'olive_dark', 6),
                        wheel(b, s * 1.6, 1.0, .6, .6), wheel(b, s * 1.6, 2.35, .6, .6),
                        b.box((s * 1.62, 1.68, 1.28), (.55, 2.9, .09), 'olive_dark', bevel=0),
                        b.box((s * 1.5, .3, 1.42), (.08, 5.4, .14), 'olive_dark', bevel=0),
                        b.rod((s * 1.1, -2.1, 1.0), (s * 1.1, -2.1, .12), .09, 'steel_dark', 6),
                        b.box((s * 1.1, -2.1, .09), (.4, .4, .12), 'steel_dark', bevel=.03)))
    b.turned([(-.1, .2), (.1, .2)], (0, -4.15, .8), 'steel_dark', axis='y', n=10)
    # the three cones in their cradles
    k = .85
    z = lambda h: 1.3 + (h - 1.3) * k
    for x, y in ((-.72, 1.1), (.72, 1.1), (0, -.85)):
        cone = lambda prof, paint: b.turned([(z(h), r * k) for h, r in prof], (x, y, 0), paint, n=18)
        cone([(1.3, .80), (1.52, .76)], 'olive_dark')
        cone([(1.52, .66), (1.62, .69), (1.74, .66)], 'steel_dark')
        cone([(1.74, .65), (3.55, .24), (3.95, .15), (4.08, .05)], 'black')
        cone([(3.55, .245), (3.95, .155)], 'metal')
        cone([(2.02, .60), (2.11, .58)], 'hazard_dark')
        for i in range(3):
            a = 2 * math.pi * i / 3 + .5
            b.rod((x + .78 * k * math.cos(a), y + .78 * k * math.sin(a), z(1.45)),
                  (x + .52 * k * math.cos(a), y + .52 * k * math.sin(a), z(2.35)), .045, 'silver', 5)
    # control box, placards and the warning triangle
    b.box((0, 2.7, 1.65), (1.5, .55, .7), 'olive', bevel=.08)
    b.box((0, 2.99, 1.7), (.7, .03, .4), 'hazard', bevel=0)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        b.box((.1 * math.cos(a), 3.01, 1.7 + .1 * math.sin(a)), (.1, .02, .1), 'black', bevel=0, rot=Matrix.Rotation(a, 3, 'Y'))
    # owner colour: a narrow strip on the trailer's sides
    mirrored(lambda s: b.box((s * 1.605, -1.0, 1.15), (.02, 1.6, .16), 'white', bevel=0, kind='owner'))
    build('nuclear_warhead', [b], .1, ao_dist=1.0, lift=0)


build_all({'v2_rocket': v2, 'cruise_missile': cruise, 'ballistic_missile': ballistic, 'icbm': icbm, 'nuclear_warhead': warhead})
