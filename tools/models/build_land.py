"""The land units of the arsenal (24 models) in the realistic look approved on the two references (main battle tank and
rifle section). Run: python3 build_land.py -- <out dir> [model id ...]

Each model is built in metres from real dimensions and scaled to the map (vehicles: at most 0.45 long; a person of 1.80 m
is 0.285, like the other people of the map). One shared atlas, baked vertex shading, the player colour only as a
pennant, a narrow band or an armband (material owner_cloth). See landkit.py."""
import math, sys
from modelkit import reset
from landkit import *

# ------------------------------------------------------------------ main battle tank
# hull 7.9 m long, 3.7 m wide, turret roof 2.45 m; gun 5.3 m; seven road wheels a side in a continuous track.
def track(M, x):
    """one track: links along the belt, road wheels, idler, sprocket and return rollers"""
    s = 1 if x > 0 else -1
    wheels = [(-2.55 + i * .84, .42, .36) for i in range(7)]
    idler, sprocket = (-3.45, .66, .30), (3.42, .70, .33)
    # belt path (y, z), anticlockwise: ground run, up round the sprocket, top run, down round the idler
    path = [(wheels[0][0], .03), (wheels[-1][0], .03)]
    path += [(sprocket[0] + (sprocket[2] + .05) * math.cos(a), sprocket[1] + (sprocket[2] + .05) * math.sin(a))
             for a in (math.radians(d) for d in (-60, -30, 0, 30, 60, 90))]
    path += [(1.5, 1.01), (0, 1.03), (-1.5, 1.01)]
    path += [(idler[0] + (idler[2] + .05) * math.cos(a), idler[1] + (idler[2] + .05) * math.sin(a))
             for a in (math.radians(d) for d in (90, 130, 170, 210, 240))]
    path.append(path[0])
    pitch = .34
    for (y0, z0), (y1, z1) in zip(path[:-1], path[1:]):
        d = math.hypot(y1 - y0, z1 - z0)
        n = max(1, round(d / pitch))
        ang = math.atan2(z1 - z0, y1 - y0)
        for k in range(n):
            t = (k + .5) / n
            faces = M.box((x, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), (.62, d / n * .84, .055), 'track', rot=(ang, 0, 0))
            bmesh.ops.delete(M.bm, geom=[f for f in faces if f.normal.x * s < -.9], context='FACES_ONLY')   # hidden side
    for y, z, r in wheels:
        M.rod((x - .22, y, z), (x + .22, y, z), r, 'rubber', seg=10, caps=True)
        M.rod((x + s * .215, y, z), (x + s * .235, y, z), r * .74, 'paint_dark', seg=9)
        M.rod((x + s * .23, y, z), (x + s * .30, y, z), r * .24, 'paint', r1=r * .16, seg=6)
    for y, z, r in (idler, sprocket):
        M.rod((x - .2, y, z), (x + .2, y, z), r, 'steel', seg=12)
        M.rod((x + s * .2, y, z), (x + s * .27, y, z), r * .45, 'paint_dark', seg=10)

def main_battle_tank():
    M = Model('main_battle_tank', .45 / 9.8)
    for x in (-1.5, 1.5):
        track(M, x)
    # hull: lower tub between the tracks, upper hull over them
    M.side([(-3.55, .55), (-2.9, .40), (3.3, .40), (3.8, .75), (3.8, 1.10), (-3.55, 1.10)], -1.18, 1.18, 'paint_dark', .03)
    M.side([(-3.95, 1.06), (-2.15, 1.55), (1.55, 1.58), (3.75, 1.62), (3.95, 1.52), (3.95, 1.06)], -1.78, 1.78, 'paint', .045)
    for s in (-1, 1):
        for i in range(6):                                                    # side skirts with gaps
            y = -3.3 + i * 1.18
            M.box((s * 1.86, y + .56, .98), (.05, 1.13, .46 if i else .40), 'paint')
        M.box((s * 1.55, -3.82, 1.02), (.55, .18, .05), 'rubber', rot=(math.radians(20), 0, 0))     # mud flap
        M.box((s * 1.55, 3.98, .92), (.58, .05, .34), 'rubber')
        M.rod((s * 1.45, -3.72, 1.18), (s * 1.45, -3.86, 1.18), .11, 'gunmetal', seg=12)              # head lamps
        M.rod((s * 1.45, -3.86, 1.18), (s * 1.45, -3.875, 1.18), .08, 'glass', seg=8)
        M.rod((s * 1.2, -3.66, 1.3), (s * 1.2, -3.7, 1.04), .035, 'steel', seg=8)                     # lamp guard
        M.cable([(s * 1.68, -2.0, 1.60), (s * 1.66, .4, 1.63), (s * 1.6, 1.6, 1.63)], .03, 'gunmetal')  # tow cable
        M.box((s * 1.45, 2.55, 1.70), (.55, 1.15, .18), 'paint_dark')                       # stowage boxes
    for i in range(6):                                                        # engine deck grille
        M.box((0, 2.35 + i * .23, 1.625), (1.55, .075, .03), 'gunmetal')
        M.box((0, 3.97, 1.14 + i * .068), (1.6, .03, .022), 'gunmetal')
    for s in (-1, 1):
        M.rod((s * .55, 2.0, 1.62), (s * .55, 2.0, 1.67), .34, 'paint_dark', seg=10)                   # fan covers
        M.box((s * .9, -3.78, 1.03), (.1, .12, .2), 'steel', bevel=.02)                                # tow hooks
    M.rod((0, -2.55, 1.46), (0, -2.55, 1.56), .34, 'paint', seg=12, bevel=.02)                         # driver's hatch
    for x in (-.2, 0, .2):
        M.box((x, -2.93, 1.44), (.14, .09, .09), 'glass')
    M.box((-.95, -2.7, 1.40), (.95, .42, .09), 'paint_dark', rot=(math.radians(15), 0, 0), bevel=.02)   # spare links box
    for i in range(4):
        M.box((-1.28 + i * .22, -2.72, 1.47), (.17, .36, .05), 'track', rot=(math.radians(15), 0, 0))

    # turret: wedge shaped front, long bustle
    def ring(z, k, front):
        pts = [(-.34, front), (.34, front), (1.50, -.55), (1.55, .9), (1.28, 2.15), (-1.28, 2.15), (-1.55, .9), (-1.50, -.55)]
        return [(x * k, y * (k if y > 0 else 1) + .12, z) for x, y in pts]
    M.rod((0, .25, 1.56), (0, .25, 1.70), 1.18, 'gunmetal', seg=16)
    M.loft([ring(1.68, .93, -1.55), ring(1.98, 1.0, -1.95), ring(2.36, .88, -1.45), ring(2.45, .80, -1.25)], 'paint', bevel=.035)
    for s in (-1, 1):
        M.box((s * .895, -1.015, 2.02), (.07, 1.40, .46), 'paint', rot=(0, 0, -s * math.radians(38)))  # add on armour, flush on the cheek
        M.box((s * 1.47, .55, 2.05), (.06, 1.05, .34), 'paint_dark')
        for i in range(3):                                                    # smoke launchers
            for j in (0, 1):
                a = Vector((s * 1.45, -.45 + i * .17, 1.95 + j * .15))
                M.rod(a, a + Vector((s * .25, -.08, .12)), .055, 'gunmetal', seg=6)
        M.cable([(s * 1.45, 1.35, 2.28), (s * 1.42, 2.42, 2.28), (s * .2, 2.52, 2.28)], .028, 'steel')   # bustle rack
        M.cable([(s * 1.42, 1.35, 1.95), (s * 1.40, 2.45, 1.95), (s * .2, 2.55, 1.95)], .028, 'steel')
        for y in (1.6, 2.42):
            M.rod((s * 1.42, y, 1.93), (s * 1.42, y, 2.30), .022, 'steel', seg=6)
        M.rod((s * 1.15, 2.45, 2.08), (s * .2, 2.5, 2.08), .16, 'canvas', seg=10)           # rolled tarpaulins
        for x in (.45, .85):
            M.rod((s * x, 2.48, 2.08), (s * (x + .06), 2.48, 2.08), .175, 'leather', seg=8)
    M.box((0, 2.50, 2.0), (.3, .22, .36), 'paint_dark', bevel=.04)                                      # jerry can
    # roof fittings
    M.rod((-.62, .65, 2.44), (-.62, .65, 2.56), .36, 'paint', seg=12, bevel=.025)                       # commander's cupola
    for i in range(6):
        a = 2 * math.pi * i / 6
        M.box((-.62 + .31 * math.cos(a), .65 + .31 * math.sin(a), 2.60), (.13, .1, .09), 'glass', rot=(0, 0, a + math.pi / 2))
    M.rod((-.62, .65, 2.56), (-.62, .65, 2.62), .22, 'paint_dark', seg=10)
    M.rod((.62, .75, 2.44), (.62, .75, 2.52), .30, 'paint', seg=12, bevel=.02)                          # loader's hatch
    M.box((.72, -.55, 2.60), (.42, .55, .28), 'paint', bevel=.05)                                        # gunner's sight
    M.box((.72, -.84, 2.61), (.32, .03, .17), 'glass')
    M.rod((-.55, .05, 2.45), (-.55, .05, 2.78), .12, 'paint_dark', seg=12)                               # panoramic sight
    M.box((-.55, .05, 2.86), (.30, .30, .2), 'paint', bevel=.05)
    M.box((-.55, -.11, 2.87), (.18, .03, .11), 'glass')
    M.rod((-.28, .42, 2.56), (-.28, .42, 2.82), .045, 'gunmetal', seg=8)                                 # roof machine gun
    M.box((-.28, .36, 2.90), (.11, .55, .16), 'gunmetal', bevel=.02)
    M.rod((-.28, .1, 2.91), (-.28, -.75, 2.91), .032, 'gunmetal', seg=8)
    M.box((-.14, .42, 2.86), (.16, .3, .17), 'paint_dark', bevel=.02)
    for x, y in ((-1.05, 1.75), (1.05, 1.75)):                                                           # antennas
        M.rod((x, y, 2.42), (x, y, 2.55), .06, 'gunmetal', seg=8)
        M.rod((x, y, 2.55), (x * 1.04, y + .25, 3.75), .016, 'gunmetal', seg=5)
    # gun: mantlet, thermal sleeve in sections, bore evacuator, muzzle
    M.box((0, -1.88, 2.02), (.66, .46, .50), 'paint_dark', bevel=.09)
    M.rod((0, -2.05, 2.02), (0, -2.65, 2.02), .19, 'paint', r1=.155, seg=16)
    M.rod((0, -2.65, 2.02), (0, -5.85, 2.02), .105, 'paint_dark', seg=12)
    for y0, y1 in ((-2.72, -3.45), (-4.55, -5.20), (-5.25, -5.72)):
        M.rod((0, y0, 2.02), (0, y1, 2.02), .128, 'paint', seg=12)
    M.rod((0, -3.55, 2.02), (0, -4.45, 2.02), .175, 'paint', seg=12, bevel=.05)
    M.rod((0, -5.80, 2.02), (0, -5.95, 2.02), .128, 'gunmetal', seg=12)
    M.rod((0, -5.93, 2.02), (0, -5.951, 2.02), .07, 'rubber', seg=8)
    # the player: a small pennant on one antenna and a narrow band on each side of the turret
    M.box((1.085, 2.19, 3.52), (.018, .48, .27), 'owner')
    for s in (-1, 1):
        M.box((s * 1.505, .55, 2.29), (.02, .95, .10), 'owner')
    M.export()


# ------------------------------------------------------------------ running gear and fittings
def tracked(M, x, ys, r=.36, z=.42, idler=None, sprocket=None, width=.55, top=1.02, pitch=.34):
    """one track centred at x with road wheels at `ys`; idler in front, sprocket behind"""
    s = 1 if x > 0 else -1
    idler = idler or (ys[0] - r - .42, z + .24, r * .82)
    sprocket = sprocket or (ys[-1] + r + .42, z + .28, r * .9)
    path = [(ys[0], .03), (ys[-1], .03)]
    path += [(sprocket[0] + (sprocket[2] + .05) * math.cos(a), sprocket[1] + (sprocket[2] + .05) * math.sin(a))
             for a in (math.radians(d) for d in (-60, -20, 25, 90))]
    path += [(0, top + .01)]
    path += [(idler[0] + (idler[2] + .05) * math.cos(a), idler[1] + (idler[2] + .05) * math.sin(a))
             for a in (math.radians(d) for d in (90, 140, 190, 240))]
    path.append(path[0])
    for (y0, z0), (y1, z1) in zip(path[:-1], path[1:]):
        d = math.hypot(y1 - y0, z1 - z0)
        n = max(1, round(d / pitch))
        ang = math.atan2(z1 - z0, y1 - y0)
        for k in range(n):
            t = (k + .5) / n
            faces = M.box((x, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t), (width, d / n * .86, .055), 'track', rot=(ang, 0, 0))
            bmesh.ops.delete(M.bm, geom=[f for f in faces if f.normal.x * s < -.9], context='FACES_ONLY')
    w = width * .36
    for y in ys:
        M.rod((x - w, y, z), (x + w, y, z), r, 'rubber', seg=10)
        M.rod((x + s * w, y, z), (x + s * (w + .03), y, z), r * .72, 'paint_dark', seg=9)
        M.rod((x + s * (w + .02), y, z), (x + s * (w + .09), y, z), r * .24, 'paint', r1=r * .15, seg=6)
    for y, zz, rr in (idler, sprocket):
        M.rod((x - w * .9, y, zz), (x + w * .9, y, zz), rr, 'steel', seg=10)
        M.rod((x + s * w * .9, y, zz), (x + s * (w * .9 + .07), y, zz), rr * .45, 'paint_dark', seg=8)

def tyre(M, x, y, r, w=.34):
    """one road wheel of a truck or gun, axle along x"""
    s = 1 if x > 0 else -1
    M.rod((x - w / 2, y, r), (x + w / 2, y, r), r, 'rubber', seg=12, bevel=r * .12)
    M.rod((x + s * w * .42, y, r), (x + s * w * .56, y, r), r * .55, 'paint_dark', seg=10)
    M.rod((x + s * w * .5, y, r), (x + s * w * .72, y, r), r * .2, 'paint', r1=r * .12, seg=8)

def barrel(M, a, b, r, tile='paint_dark', brake=True, sleeve=None, seg=12):
    """gun tube from breech a to muzzle b, optional muzzle brake and a sleeve over fraction `sleeve`"""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    M.rod(a, b, r * 1.15, tile, r1=r, seg=seg)
    if sleeve:
        M.rod(a, a.lerp(b, sleeve), r * 1.6, 'paint', r1=r * 1.45, seg=seg)
    if brake:
        M.rod(b - d * r * 4, b, r * 1.75, 'gunmetal', seg=seg, bevel=r * .3)
    M.rod(b + d * .001, b + d * .012, r * .65, 'rubber', seg=8)                                   # the open bore

def pennant(M, x, y, z, h=1.1):
    """antenna with the player's small pennant"""
    M.rod((x, y, z), (x, y + .12, z + h), .018, 'gunmetal', seg=4)
    M.box((x, y + .35, z + h - .13), (.02, .46, .25), 'owner')

def band(M, x, y, z, length=.9, height=.11):
    """the player's narrow painted band on a flank (both sides, at +-x)"""
    for s in (-1, 1):
        M.box((s * x, y, z), (.02, length, height), 'owner')

def lamps(M, x, y, z):
    for s in (-1, 1):
        M.rod((s * x, y, z), (s * x, y - .12, z), .1, 'gunmetal', seg=8)
        M.rod((s * x, y - .12, z), (s * x, y - .135, z), .075, 'glass', seg=8)

def tarp(M, x0, x1, y, z, r=.14):
    M.rod((x0, y, z), (x1, y, z), r, 'canvas', seg=10, bevel=.03)
    for t in (.25, .75):
        x = x0 + (x1 - x0) * t
        M.rod((x - .03, y, z), (x + .03, y, z), r * 1.08, 'leather', seg=10)

def hatch(M, x, y, z, r=.3):
    M.rod((x, y, z), (x, y, z + .08), r, 'paint', seg=12, bevel=.02)
    M.rod((x, y, z + .08), (x, y, z + .12), r * .65, 'paint_dark', seg=10)
    M.box((x, y - r * .8, z + .1), (r * .4, .1, .09), 'glass')

# ------------------------------------------------------------------ people
def oval(cx, cy, z, rx, ry, n=8):
    return [(cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n), z) for i in range(n)]

def limb(M, pts, radii, tile, seg=6):
    for (p, q), (r, r1) in zip(zip(pts[:-1], pts[1:]), zip(radii[:-1], radii[1:])):
        M.rod(p, q, r, tile, r1=r1, seg=seg, caps=False)
    for p, r in zip(pts[1:-1], radii[1:-1]):
        M.ball(p, (r, r, r), tile, seg=seg, rings=3)

def rifle(M, a, b, wood='wood', scope=False, silencer=False):
    """a rifle from the butt a to the muzzle b"""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    L = (b - a).length
    at = lambda t: a + d * (t * L)
    rot = d.to_track_quat('X', 'Z').to_euler()
    M.box(at(.11), (.22 * L, .05, .11), wood, rot=rot)
    M.box(at(.31), (.21 * L, .06, .09), 'gunmetal', rot=rot)
    M.box(at(.34) - Vector((0, 0, .09)), (.055, .04, .12), 'gunmetal', rot=rot)
    M.rod(at(.40), at(.68), .034, wood, seg=6)
    M.rod(at(.66), at(1.0), .016, 'gunmetal', seg=5)
    if scope:
        M.rod(at(.26) + Vector((0, 0, .08)), at(.46) + Vector((0, 0, .08)), .026, 'gunmetal', seg=6)
    if silencer:
        M.rod(at(.82), at(1.02), .032, 'gunmetal', seg=6)

def headgear(M, kind, z=1.66):
    if kind == 'helmet':
        M.ball((0, .0, z + .035), (.132, .15, .118), 'helmet', seg=10, rings=6, cut=-.05)
        M.loft([oval(0, 0, z + .018, .145, .166, 10), oval(0, 0, z + .04, .132, .15, 10)], 'helmet')
    elif kind == 'morion':
        M.ball((0, 0, z + .04), (.115, .13, .12), 'steel', seg=10, rings=6, cut=-.05)
        M.loft([oval(0, 0, z + .02, .17, .2, 10), oval(0, 0, z + .045, .115, .13, 10)], 'steel')
        M.side([(-.11, z + .11), (0, z + .21), (.11, z + .11)], -.01, .01, 'steel')
    elif kind == 'galea':
        M.ball((0, 0, z + .035), (.115, .128, .12), 'brass', seg=10, rings=6, cut=-.1)
        M.box((0, .12, z - .02), (.17, .07, .03), 'brass', rot=(math.radians(-30), 0, 0))     # neck guard
        for s in (-1, 1):
            M.box((s * .09, -.05, z - .035), (.022, .08, .11), 'brass')                        # cheek guards
        for i, (y, h) in enumerate(((-.07, .09), (-.02, .13), (.04, .13), (.09, .09))):
            M.ball((0, y, z + .14 + h / 2), (.028, .045, h / 1.6), 'red', seg=6, rings=4)       # horsehair crest
    elif kind == 'cap':
        M.ball((0, .0, z + .08), (.115, .135, .055), 'coat', seg=10, rings=5)
        M.box((0, -.12, z + .07), (.12, .09, .018), 'coat')
    elif kind == 'fedora':
        M.loft([oval(0, 0, z + .065, .18, .2, 12), oval(0, 0, z + .08, .175, .195, 12)], 'coat')
        M.loft([oval(0, 0, z + .08, .105, .12, 12), oval(0, 0, z + .19, .09, .105, 12)], 'coat')
        M.loft([oval(0, 0, z + .085, .109, .124, 12), oval(0, 0, z + .115, .106, .121, 12)], 'gunmetal')
    elif kind == 'hood':
        M.ball((0, .015, z + .02), (.11, .12, .135), 'coat', seg=10, rings=7)
        M.box((0, -.095, z + .02), (.11, .02, .035), 'skin')
    elif kind == 'leather':
        M.ball((0, 0, z + .04), (.11, .125, .11), 'leather', seg=10, rings=5, cut=-.1)
    else:
        M.ball((0, .02, z + .035), (.098, .108, .1), 'boot', seg=10, rings=5, cut=-.2)           # hair

def figure(M, at=(0, 0, 0), yaw=0.0, legs='walk', stride=1.0, coat='uniform', pants='trousers', head='helmet',
           hands='port', weapon='rifle', pack=True, armband=True, shin=None, skirt=None, gear=None):
    """one person of about 1.1k triangles. legs: walk, stand, kneel, sit, none. hands: 'port', 'aim', 'down' or a pair
    of points (right, left). `gear(M)` adds more in the person's own frame."""
    before = set(M.bm.verts)
    drop = {'kneel': -.42, 'sit': -.40}.get(legs, 0)
    if legs != 'none':
        for s in (-1, 1):
            if legs == 'walk':
                fwd = (-.24 if s < 0 else .17) * stride
                ankle, knee, hip = (s * .13, fwd, .12), (s * .125, fwd * .55 - .05, .50), (s * .105, 0, .93)
            elif legs == 'stand':
                ankle, knee, hip = (s * .15, 0, .12), (s * .13, -.01, .50), (s * .105, 0, .93)
            elif legs == 'kneel':
                if s < 0:
                    ankle, knee, hip = (s * .14, -.25, .10), (s * .13, -.33, .50), (s * .105, 0, .51)
                else:
                    ankle, knee, hip = (s * .13, .48, .10), (s * .12, .04, .09), (s * .105, 0, .51)
            else:
                ankle, knee, hip = (s * .14, -.45, .14), (s * .13, -.43, .56), (s * .11, 0, .53)
            limb(M, [ankle, knee, hip], [.072, .09, .112], pants if shin is None else shin)
            if shin is not None:
                M.rod(Vector(knee).lerp(Vector(hip), .3), hip, .1, pants, r1=.115, seg=6, caps=False)
            x, y, z = ankle
            M.loft([oval(x, y - .05, z - .12, .068, .15, 8), oval(x, y - .02, z - .03, .066, .10, 8),
                    oval(x, y, z + .12, .074, .078, 8)], 'boot')
    z0 = drop
    M.loft([oval(0, 0, .86 + z0, .17, .115), oval(0, 0, 1.05 + z0, .155, .105), oval(0, -.01, 1.27 + z0, .20, .13),
            oval(0, 0, 1.42 + z0, .235, .118), oval(0, 0, 1.51 + z0, .16, .088), oval(0, 0, 1.545 + z0, .07, .065)], coat)
    if skirt:
        M.loft([oval(0, 0, skirt + z0, .23, .17), oval(0, 0, 1.06 + z0, .165, .115)], coat)
    M.loft([oval(0, 0, 1.02 + z0, .175, .125), oval(0, 0, 1.09 + z0, .172, .123)], 'leather')
    if pack:
        M.box((0, .20, 1.27 + z0), (.30, .16, .32), 'canvas', bevel=.05)
        M.rod((-.19, .20, 1.48 + z0), (.19, .20, 1.48 + z0), .065, 'canvas', seg=8)
        for x in (-.12, .12):
            M.cable([(x, -.11, 1.08 + z0), (x * 1.05, -.14, 1.30 + z0), (x * .9, -.09, 1.49 + z0), (x, .11, 1.3 + z0)], .02, 'leather')
            M.box((x * .9, -.14, 1.06 + z0), (.11, .08, .12), 'canvas')
    M.rod((0, 0, 1.51 + z0), (0, -.005, 1.60 + z0), .056, 'skin', seg=6, caps=False)
    M.ball((0, -.01, 1.66 + z0), (.09, .10, .115), 'skin', seg=8, rings=6)
    headgear(M, head, 1.66 + z0)
    if hands == 'port':
        a, b = Vector((.27, -.21, .97 + z0)), Vector((-.29, -.255, 1.48 + z0))
        pts = [(a.lerp(b, .25), Vector((.35, -.02, 1.16 + z0))), (a.lerp(b, .53), Vector((-.31, -.17, 1.14 + z0)))]
    elif hands == 'aim':
        a, b = Vector((.16, -.12, 1.42 + z0)), Vector((-.02, -1.08, 1.45 + z0))
        pts = [(a.lerp(b, .2), Vector((.36, -.04, 1.28 + z0))), (a.lerp(b, .5), Vector((-.2, -.3, 1.2 + z0)))]
    elif hands == 'down':
        a = b = None
        pts = [(Vector((.30, -.03, .86 + z0)), Vector((.28, .02, 1.13 + z0))), (Vector((-.30, -.03, .86 + z0)), Vector((-.28, .02, 1.13 + z0)))]
    else:
        a = b = None
        pts = [(Vector(p), Vector(((s * .34 + p[0] * .3), p[1] * .35, (p[2] + 1.3 + z0) / 2 - .08))) for s, p in zip((1, -1), hands)]
    for s, (hand, elbow) in zip((1, -1), pts):
        shoulder = Vector((s * .205, 0, 1.425 + z0))
        M.ball(shoulder, (.08, .082, .072), coat, seg=6, rings=4)
        wrist = hand.lerp(elbow, .1)
        limb(M, [tuple(shoulder), tuple(elbow), tuple(wrist)], [.072, .055, .038], coat)
        M.ball(tuple(hand), (.04, .048, .046), 'skin', seg=6, rings=3)
        if armband and s < 0:
            M.rod(shoulder.lerp(elbow, .42), shoulder.lerp(elbow, .58), .073, 'owner', r1=.067, seg=6, caps=False)
    if weapon == 'rifle' and a is not None:
        rifle(M, a, b)
    if gear:
        gear(M, z0)
    turn = Matrix.Rotation(yaw, 3, 'Z')
    for v in [v for v in M.bm.verts if v not in before]:
        v.co = turn @ v.co + Vector(at)

SECTION = (((0, -.42, 0), 0.0, 1.0), ((-.72, .30, 0), math.radians(14), .7), ((.70, .38, 0), math.radians(-12), .55))

def people_model(name):
    return Model(name, .285 / 1.80)

# ------------------------------------------------------------------ infantry
def special_forces():
    M = people_model('special_forces')
    def gear(M, z0):
        M.box((0, -.125, 1.28 + z0), (.30, .06, .28), 'gunmetal', bevel=.02)                 # plate carrier
        for x in (-.09, 0, .09):
            M.box((x, -.17, 1.18 + z0), (.075, .04, .12), 'coat')
        for x in (-.035, .035):
            M.rod((x, -.08, 1.77 + z0), (x, -.19, 1.77 + z0), .028, 'gunmetal', seg=6)        # night vision
        M.box((0, .19, 1.28 + z0), (.24, .12, .34), 'coat', bevel=.04)
        a, b = Vector((.27, -.22, 1.0 + z0)), Vector((-.22, -.27, 1.43 + z0))
        rifle(M, a, b, wood='gunmetal', scope=True, silencer=True)
    for i, (at, yaw, st) in enumerate(SECTION):
        figure(M, at, yaw, stride=st, coat='coat', pants='coat', head='hood' if i else 'helmet', weapon=None, pack=False, gear=gear)
    M.export()

def marines():
    M = people_model('marines')
    def vest(M, z0):
        M.loft([oval(0, -.015, 1.08 + z0, .19, .14), oval(0, -.02, 1.30 + z0, .215, .155), oval(0, 0, 1.42 + z0, .2, .13)], 'sand')
    for at, yaw, st in SECTION:
        figure(M, at, yaw, stride=st, coat='uniform', gear=vest)
    # an inflatable boat beside the section
    ring = [(1.15, -.9, .2), (1.15, .5, .2), (1.45, 1.0, .24), (1.75, .5, .2), (1.75, -.9, .2), (1.15, -.9, .2)]
    for p, q in zip(ring[:-1], ring[1:]):
        M.rod(p, q, .19, 'paint_dark', seg=10, caps=False)
        M.ball(q, (.19, .19, .19), 'paint_dark', seg=10, rings=5)
    M.box((1.45, -.15, .08), (.5, 1.7, .1), 'rubber')
    M.box((1.45, -.3, .3), (.5, .2, .05), 'wood')
    M.rod((1.25, -.7, .42), (1.65, .6, .42), .022, 'wood', seg=6)
    M.box((1.69, .73, .42), (.12, .28, .025), 'wood', rot=(0, 0, math.radians(-17)))
    M.export()

def partisan():
    M = people_model('partisan')
    def bandolier(M, z0):
        M.cable([(-.19, -.08, 1.45 + z0), (-.03, -.15, 1.28 + z0), (.14, -.11, 1.08 + z0)], .03, 'leather')
    kit = (('leather', 'coat', 'cap', 'port'), ('coat', 'trousers', 'cap', 'port'), ('sand', 'coat', 'hair', 'aim'))
    for (at, yaw, st), (coat, pants, head, hands) in zip(SECTION, kit):
        figure(M, at, yaw, stride=st, coat=coat, pants=pants, head=head, hands=hands, pack=False, skirt=.78, gear=bandolier)
    M.export()

def spy():
    M = people_model('spy')
    def case(M, z0):
        M.box((.33, -.03, .66), (.09, .34, .25), 'leather', bevel=.025)
        M.cable([(.33, -.08, .79), (.31, -.04, .85), (.33, .02, .79)], .012, 'boot')
        M.box((0, -.13, 1.40), (.07, .02, .13), 'ivory')                                      # shirt front
        for s in (-1, 1):
            M.box((s * .065, -.12, 1.44), (.06, .02, .16), 'coat', rot=(0, s * math.radians(28), 0))   # lapels
    figure(M, legs='walk', stride=.45, coat='coat', pants='gunmetal', head='fedora', hands='down', weapon=None,
           pack=False, skirt=.52, gear=case)
    M.export()

def pikeman():
    M = people_model('pikeman')
    def armour(M, z0):
        M.loft([oval(0, -.01, 1.07 + z0, .18, .135), oval(0, -.025, 1.28 + z0, .22, .16), oval(0, 0, 1.45 + z0, .21, .12)], 'steel')
        for s in (-1, 1):
            M.box((s * .10, -.10, .92 + z0), (.15, .05, .24), 'steel', rot=(math.radians(10), 0, 0))
    for i, (at, yaw, st) in enumerate(SECTION):
        hi = Vector((-.07 + .03 * i, -.30, 1.30)); lo = Vector((.10, -.27, .98))
        figure(M, at, yaw, stride=st, coat='leather', pants='red', head='morion', hands=(tuple(lo), tuple(hi)),
               weapon=None, pack=False, gear=armour)
        turn = Matrix.Rotation(yaw, 3, 'Z')
        d = (hi - lo).normalized()
        foot, tip = lo - d * ((lo.z - .05) / d.z), lo + d * 2.5
        for p, q, r, tile in ((foot, tip, .026, 'wood'), (tip, tip + d * .36, .045, 'steel')):
            M.rod(turn @ p + Vector(at), turn @ q + Vector(at), r, tile, r1=r if tile == 'wood' else .004, seg=6)
        if i == 0:
            c = turn @ (tip - d * .35) + Vector(at)
            M.box((c.x, c.y + .2, c.z), (.02, .4, .2), 'owner')
    M.export()

def legionary():
    M = people_model('legionary')
    def kit(M, z0):
        for k in range(4):
            z = 1.14 + k * .085
            M.loft([oval(0, -.01, z, .18 + k * .016, .135), oval(0, -.012, z + .07, .192 + k * .016, .145)], 'steel')
        for s in (-1, 1):
            M.ball((s * .215, 0, 1.45), (.12, .12, .075), 'steel', seg=8, rings=5, cut=-.1)    # shoulder plates
        for x in (-.09, -.03, .03, .09):
            M.box((x, -.125, .93), (.038, .02, .18), 'leather')                                 # apron straps
        # curved shield, close to the left arm: one smooth bent plate, brass rim and boss
        def arc(y0, grow=0.0, n=9):
            out = []
            for i in range(n):
                a = (i / (n - 1) - .5) * (1.3 + grow)
                out.append((-.27 + .34 * math.sin(a), y0 + .34 * (1 - math.cos(a))))
            return out
        def plate(y0, thick, z0, z1, tile, grow=0.0):
            ring = arc(y0, grow) + list(reversed(arc(y0 + thick, grow)))
            M.loft([[(x, y, z0) for x, y in ring], [(x, y, z1) for x, y in ring]], tile)
        plate(-.30, .035, .52, 1.44, 'red')
        for z0, z1 in ((.49, .53), (1.43, 1.47)):
            plate(-.308, .05, z0, z1, 'brass', .02)
        M.ball((-.27, -.31, .98), (.09, .06, .09), 'brass', seg=8, rings=5)
        M.rod((.33, -.14, .08), (.33, -.14, 1.55), .02, 'wood', seg=6)                         # pilum
        M.rod((.33, -.14, 1.55), (.33, -.14, 1.98), .012, 'steel', seg=5)
        M.rod((.33, -.14, 1.98), (.33, -.14, 2.08), .026, 'steel', r1=.002, seg=6)
    for at, yaw, st in SECTION:
        figure(M, at, yaw, stride=st, coat='red', pants='red', shin='skin', head='galea',
               hands=((.33, -.14, 1.12), (-.24, -.24, 1.05)), weapon=None, pack=False, gear=kit)
    M.export()

def machine_gun_team():
    M = people_model('machine_gun_team')
    # water cooled gun on its tripod
    for x, y in ((-.38, -.72), (.38, -.72), (0, .12)):
        M.rod((0, -.42, .55), (x, y, .02), .028, 'gunmetal', seg=6)
    M.box((0, -.38, .66), (.13, .42, .18), 'gunmetal', bevel=.02)
    M.rod((0, -.58, .68), (0, -1.12, .68), .075, 'gunmetal', seg=12)
    M.rod((0, -1.12, .68), (0, -1.30, .68), .025, 'steel', seg=8)
    for x in (-.05, .05):
        M.rod((x, -.16, .66), (x, -.06, .66), .022, 'wood', seg=6)
    M.box((.19, -.38, .48), (.18, .28, .2), 'paint_dark', bevel=.02)                            # ammunition box
    M.cable([(.19, -.38, .58), (.12, -.38, .68), (.06, -.38, .68)], .025, 'brass')
    for y in (.0, .3):
        M.box((.75, y - .7, .12), (.2, .26, .2), 'paint_dark', bevel=.02)
    figure(M, (0, .34, 0), 0, legs='kneel', hands=((.05, -.43, 1.0 - .26), (-.05, -.43, .74)), weapon=None)
    figure(M, (.62, -.12, 0), math.radians(-72), legs='kneel', hands=((.12, -.50, .62), (-.12, -.48, .70)), weapon=None)
    M.export()

# ------------------------------------------------------------------ guns and their crews
def sandbags(M, spots):
    for x, y, z, a in spots:
        M.box((x, y, z), (.46, .24, .15), 'canvas', rot=(0, 0, a), bevel=.065)

def carriage(M, r, half, shield, trail, shield_tile='paint'):
    """two wheels, axle, shield halves and a split trail"""
    for s in (-1, 1):
        tyre(M, s * half, 0, r, .2)
        M.rod((s * .18, .1, r), (s * trail * .55, trail, .12), .085, 'paint', seg=8)
        M.box((s * trail * .55, trail + .08, .1), (.34, .1, .24), 'gunmetal', bevel=.02)
    M.rod((-half, 0, r), (half, 0, r), .07, 'gunmetal', seg=8)
    w, h = shield
    for s in (-1, 1):
        M.loft([[(s * .1, -.22, .38), (s * w, -.18, .38), (s * w, -.14, .38), (s * .1, -.18, .38)],
                [(s * .1, -.06, h), (s * w, -.02, h - .1), (s * w, .02, h - .1), (s * .1, -.02, h)]], shield_tile)

def crew(M, at, yaw, hands, legs='kneel'):
    figure(M, at, yaw, legs=legs, hands=hands, weapon=None, pack=False)

def howitzer():
    M = Model('howitzer', .45 / 5.6)
    carriage(M, .55, .95, (.82, 1.55), 2.6)
    M.box((0, .1, 1.0), (.34, 1.2, .26), 'paint_dark', bevel=.04)                              # cradle
    ang = math.radians(32)
    d = Vector((0, -math.cos(ang), math.sin(ang)))
    breech = Vector((0, .55, .92))
    M.box(breech, (.36, .42, .36), 'gunmetal', rot=(-ang, 0, 0), bevel=.04)
    M.rod(breech + Vector((0, 0, -.2)), breech + d * 1.5 + Vector((0, 0, -.2)), .11, 'paint', seg=10)   # recoil cylinder
    barrel(M, breech, breech + d * 2.55, .115, brake=False, sleeve=.35)
    for x, y in ((1.15, 1.35), (1.36, 1.5), (1.08, 1.68), (1.32, 1.86)):
        M.rod((x, y, 0), (x, y, .42), .075, 'brass', seg=8)
        M.rod((x, y, .42), (x, y, .68), .072, 'gunmetal', r1=.012, seg=8)
    M.box((-1.25, 1.55, .17), (.62, .42, .32), 'wood', bevel=.02)                              # ammunition crate
    crew(M, (-.62, .95, 0), math.radians(12), ((.18, -.45, .85), (-.05, -.42, .95)))
    crew(M, (.66, 1.45, 0), math.radians(-20), ((.1, -.38, .75), (-.14, -.36, .75)))
    M.box((-.95, -.16, 1.34), (.34, .02, .09), 'owner')
    M.export()

def anti_tank_gun():
    M = Model('anti_tank_gun', .45 / 5.8)
    carriage(M, .42, 1.02, (1.0, 1.28), 2.3)
    M.box((0, .15, .86), (.28, .9, .22), 'paint_dark', bevel=.03)
    M.box((0, .72, .88), (.26, .32, .28), 'gunmetal', bevel=.04)
    barrel(M, (0, .6, .9), (0, -3.25, .9), .07, sleeve=.22)
    for x, y in ((-1.2, 1.0), (-1.34, 1.2), (-1.12, 1.3)):
        M.rod((x, y, 0), (x, y, .5), .06, 'brass', seg=8)
        M.rod((x, y, .5), (x, y, .72), .055, 'gunmetal', r1=.008, seg=8)
    crew(M, (-.5, .72, 0), math.radians(8), ((.2, -.42, .9), (.0, -.4, .95)))
    crew(M, (.55, 1.2, 0), math.radians(-14), ((.1, -.38, .75), (-.14, -.36, .8)))
    M.box((.66, -.12, 1.08), (.34, .02, .09), 'owner')
    M.export()

def gas_artillery():
    """a battery of gas projectors: steel tubes dug in at an angle behind sandbags, drums and a masked crew"""
    M = Model('gas_artillery', .45 / 5.2)
    ang = math.radians(48)
    d = Vector((0, -math.cos(ang), math.sin(ang)))
    for i in range(6):
        x = -1.35 + i * .42
        for y in (-.1, .45):
            base = Vector((x + (.2 if y > 0 else 0), y, .02))
            M.rod(base, base + d * 1.0, .14, 'steel', seg=10, caps=False)
            M.rod(base + d * .9, base + d * 1.0, .155, 'gunmetal', seg=10, caps=False)
            M.rod(base, base + d * .93, .105, 'rubber', seg=8)
        M.ball((x, .1, .0), (.3, .5, .12), 'leather', seg=8, rings=4, cut=0)                   # earth round the breeches
    sandbags(M, [(-1.3 + i * .48, -1.0 + .05 * (i % 2), .09, .03 * i) for i in range(6)] +
                [(-1.08 + i * .48, -.98, .23, -.04 * i) for i in range(5)])
    for x, y in ((1.55, .0), (1.88, .15), (1.62, .42)):                                        # gas drums
        M.rod((x, y, 0), (x, y, .55), .15, 'paint', seg=12, bevel=.04)
        M.rod((x, y, .36), (x, y, .43), .156, 'sand', seg=12, caps=False)
    def mask(M, z0):
        M.ball((0, -.10, 1.63 + z0), (.07, .05, .08), 'rubber', seg=8, rings=5)
        M.rod((0, -.13, 1.6 + z0), (0, -.2, 1.55 + z0), .042, 'gunmetal', seg=8)
    figure(M, (-.55, 1.35, 0), math.radians(5), legs='kneel', hands=((.12, -.45, .7), (-.12, -.45, .7)), weapon=None,
           pack=False, coat='coat', gear=mask)
    figure(M, (.6, 1.3, 0), math.radians(-18), legs='stand', hands='down', weapon=None, pack=False, coat='coat', gear=mask)
    M.rod((-1.85, .2, 0), (-1.85, .2, 2.0), .028, 'wood', seg=6)
    M.box((-1.6, .2, 1.83), (.46, .02, .28), 'owner')
    M.export()

# ------------------------------------------------------------------ armour
def hull(M, half_low, half_up, front, rear, z_top, glacis=1.5, z_low=.4):
    """lower tub between the tracks and the upper hull over them, sloped at the front"""
    M.side([(front + .4, .55), (front + 1.0, z_low), (rear - .6, z_low), (rear - .15, .75), (rear - .15, 1.1), (front + .4, 1.1)],
           -half_low, half_low, 'paint_dark', .03)
    M.side([(front, 1.04), (front + glacis, z_top - .04), (rear - .2, z_top), (rear, z_top - .1), (rear, 1.04)],
           -half_up, half_up, 'paint', .045)

def deck(M, y0, z, half, n=5):
    for i in range(n):
        M.box((0, y0 + i * .2, z + .005), (half * 1.5, .1, .03), 'gunmetal')

def turret_ring(M, y, z, r):
    M.rod((0, y, z - .08), (0, y, z + .08), r, 'gunmetal', seg=16)

def light_tank():
    M = Model('light_tank', .37 / 5.4)
    for x in (-.98, .98):
        tracked(M, x, [-1.1 + i * .74 for i in range(4)], r=.33, z=.40, width=.36, top=.98, pitch=.3)
    hull(M, .8, 1.16, -2.3, 2.15, 1.42, glacis=.9)
    for s in (-1, 1):
        M.box((s * 1.02, -.05, 1.08), (.4, 4.1, .05), 'paint_dark', bevel=.015)
        M.box((s * .98, 1.2, 1.55), (.26, .8, .16), 'paint', bevel=.03)
    deck(M, 1.15, 1.42, .75)
    turret_ring(M, -.1, 1.45, .7)
    M.loft([oval(0, -.1, 1.45, .74, .82, 10), oval(0, -.05, 1.98, .56, .66, 10), oval(0, -.04, 2.06, .5, .58, 10)], 'paint', .02)
    M.box((0, -.82, 1.75), (.5, .22, .34), 'paint_dark', bevel=.05)
    barrel(M, (0, -.9, 1.75), (0, -2.3, 1.75), .052, brake=False, sleeve=.3)
    M.rod((.22, -.9, 1.72), (.22, -1.35, 1.72), .024, 'gunmetal', seg=6)
    hatch(M, .12, .12, 2.06, .28)
    lamps(M, .85, -1.75, 1.3)
    tarp(M, -.7, .7, 2.22, 1.25, .11)
    pennant(M, -.45, .4, 1.95, 1.0)
    band(M, 1.175, .4, 1.3, .7, .1)
    M.export()

def heavy_tank():
    M = Model('heavy_tank', .45 / 9.0)
    for x in (-1.5, 1.5):
        tracked(M, x, [-2.0 + i * .66 for i in range(7)], r=.40, z=.46, width=.7, top=1.12)
    hull(M, 1.12, 1.55, -3.2, 3.15, 1.82, glacis=.55)
    M.box((0, -2.62, 1.55), (3.0, .12, .55), 'paint', rot=(math.radians(-12), 0, 0), bevel=.03)   # upright front plate
    for s in (-1, 1):
        M.box((s * 1.72, -.05, 1.18), (.42, 5.9, .07), 'paint_dark', bevel=.02)                 # fenders
        M.cable([(s * 1.45, -1.9, 1.86), (s * 1.42, .9, 1.87)], .035, 'gunmetal')
        M.box((s * 1.32, 2.0, 1.92), (.34, .9, .18), 'paint_dark', bevel=.03)
    deck(M, 1.6, 1.82, 1.2, 6)
    for x in (-.45, .45):
        M.rod((x, 3.2, 1.0), (x, 3.3, 1.9), .17, 'gunmetal', seg=10)                            # exhausts
    turret_ring(M, -.3, 1.86, 1.15)
    def ring(z, k):
        pts = [(-.85, -1.55), (.85, -1.55), (1.28, -.9), (1.3, .3), (.95, 1.05), (.45, 1.35), (-.45, 1.35), (-.95, 1.05), (-1.3, .3), (-1.28, -.9)]
        return [(x * k, y * k - .1, z) for x, y in pts]
    M.loft([ring(1.88, 1.0), ring(2.76, .94), ring(2.84, .86)], 'paint', .05)
    M.box((0, 1.5, 2.3), (1.3, .5, .55), 'paint_dark', bevel=.07)                                # rear bin
    M.box((0, -1.78, 2.28), (1.0, .34, .66), 'paint_dark', bevel=.12)                            # mantlet
    barrel(M, (0, -1.85, 2.28), (0, -5.55, 2.28), .12, sleeve=.3)
    M.rod((-.6, .35, 2.84), (-.6, .35, 3.08), .38, 'paint', seg=14, bevel=.04)                   # cupola
    hatch(M, -.6, .35, 3.08, .27)
    hatch(M, .55, .25, 2.84, .3)
    for s in (-1, 1):
        for y in (-.5, -.1, .3):
            M.box((s * 1.31, y, 2.3), (.07, .34, .42), 'track')                                  # spare links on the turret
        M.rod((s * 1.25, -1.0, 2.55), (s * 1.48, -1.12, 2.72), .08, 'gunmetal', seg=6)
    lamps(M, 1.2, -2.7, 1.9)
    pennant(M, .85, .9, 2.8, 1.1)
    band(M, 1.58, 1.0, 1.55, 1.1, .12)
    M.export()

def tank_destroyer():
    M = Model('tank_destroyer', .45 / 9.2)
    for x in (-1.35, 1.35):
        tracked(M, x, [-1.85 + i * .78 for i in range(5)], r=.42, z=.47, width=.55, top=1.1)
    hull(M, 1.0, 1.45, -3.0, 2.9, 1.3, glacis=.6)
    def ring(z, half, y0, y1):
        return [(-half, y0, z), (half, y0, z), (half, y1, z), (-half, y1, z)]
    M.loft([ring(1.26, 1.62, -2.65, 2.3), ring(2.22, 1.12, -.95, 1.95), ring(2.28, 1.04, -.85, 1.85)], 'paint', .06)
    for s in (-1, 1):
        M.box((s * 1.6, -.05, 1.14), (.34, 5.6, .06), 'paint_dark', bevel=.02)
        for i in range(3):
            M.box((s * 1.66, -1.3 + i * 1.35, .95), (.05, 1.25, .42), 'paint', bevel=.015)      # side plates
    for i in range(4):
        M.box((-.75, -2.25 + i * .33, 1.50 + i * .185), (.62, .26, .07), 'track', rot=(math.radians(29), 0, 0))
    M.ball((.25, -1.72, 1.78), (.46, .42, .42), 'paint_dark', seg=12, rings=8)                   # ball mantlet
    barrel(M, (.25, -1.95, 1.78), (.25, -5.7, 1.78), .1, sleeve=.18)
    hatch(M, -.5, .5, 2.28, .34)
    hatch(M, .5, .95, 2.28, .28)
    M.rod((-.55, -.35, 2.28), (-.55, -.35, 2.52), .11, 'gunmetal', seg=8)
    deck(M, 2.35, 1.3, 1.1, 3)
    tarp(M, -1.1, 1.1, 2.98, 1.0, .15)
    lamps(M, 1.15, -2.62, 1.36)
    pennant(M, .85, 1.7, 2.2, 1.2)
    band(M, 1.46, .9, 1.79, .8, .11)
    M.export()

def self_propelled_gun():
    M = Model('self_propelled_gun', .45 / 9.4)
    for x in (-1.3, 1.3):
        tracked(M, x, [-1.9 + i * .72 for i in range(6)], r=.34, z=.40, width=.45, top=.98)
    hull(M, .98, 1.55, -2.95, 2.95, 1.55, glacis=1.25)
    def ring(z, half, y0, y1, c):
        return [(-half + c, y0, z), (half - c, y0, z), (half, y0 + c, z), (half, y1, z), (-half, y1, z), (-half, y0 + c, z)]
    M.loft([ring(1.56, 1.5, -.35, 2.9, .5), ring(2.55, 1.5, -.2, 2.9, .5), ring(2.95, 1.25, .15, 2.75, .4)], 'paint', .05)
    M.box((0, -.42, 2.15), (.85, .45, .7), 'paint_dark', bevel=.12)
    ang = math.radians(22)
    d = Vector((0, -math.cos(ang), math.sin(ang)))
    breech = Vector((0, -.4, 2.15))
    M.rod(breech, breech + d * 1.5, .2, 'paint', seg=12, bevel=.03)
    barrel(M, breech + d * 1.3, breech + d * 4.9, .125)
    M.rod((0, -2.45, 1.45), breech + d * 2.2, .05, 'gunmetal', seg=6)                             # travel lock
    hatch(M, -.75, .85, 2.95, .34)
    hatch(M, .7, 1.7, 2.95, .34)
    M.box((.75, .65, 3.04), (.4, .5, .2), 'paint', bevel=.04)
    M.rod((-.75, .75, 3.05), (-.75, -.1, 3.2), .035, 'gunmetal', seg=6)
    for s in (-1, 1):
        M.box((s * 1.55, 1.3, 2.0), (.1, 1.0, .5), 'paint_dark', bevel=.03)
        M.box((s * .95, 3.18, .75), (.55, .12, .7), 'gunmetal', rot=(math.radians(25), 0, 0), bevel=.03)   # spades
        tarp(M, s * 1.45 - .4 if s > 0 else s * 1.45, s * 1.45 if s > 0 else s * 1.45 + .4, 2.98, 1.75, .12)
    lamps(M, 1.2, -2.5, 1.45)
    pennant(M, 1.1, 2.5, 2.9, 1.0)
    band(M, 1.56, .45, 2.35, .8, .11)
    M.export()

def mobile_flak():
    M = Model('mobile_flak', .40 / 6.2)
    for x in (-1.2, 1.2):
        tracked(M, x, [-1.45 + i * .74 for i in range(5)], r=.34, z=.40, width=.42, top=.98)
    hull(M, .9, 1.42, -2.85, 2.75, 1.55, glacis=1.2)
    for s in (-1, 1):
        M.box((s * 1.28, 0, 1.08), (.45, 5.2, .06), 'paint_dark', bevel=.02)
    deck(M, 1.6, 1.55, 1.0, 4)
    # open turret: eight sloped plates
    n = 8
    pts = [(math.cos(2 * math.pi * (i + .5) / n), math.sin(2 * math.pi * (i + .5) / n)) for i in range(n)]
    for i in range(n):
        (ax, ay), (bx, by) = pts[i], pts[(i + 1) % n]
        M.loft([[(ax * 1.35, ay * 1.35 + .1, 1.57), (bx * 1.35, by * 1.35 + .1, 1.57), (bx * 1.27, by * 1.27 + .1, 1.57), (ax * 1.27, ay * 1.27 + .1, 1.57)],
                [(ax * 1.12, ay * 1.12 + .1, 2.3), (bx * 1.12, by * 1.12 + .1, 2.3), (bx * 1.04, by * 1.04 + .1, 2.3), (ax * 1.04, ay * 1.04 + .1, 2.3)]], 'paint')
    M.rod((0, .1, 1.55), (0, .1, 1.95), .35, 'gunmetal', seg=12)
    M.box((0, .2, 2.12), (.9, .8, .45), 'paint_dark', bevel=.08)
    ang = math.radians(48)
    d = Vector((0, -math.cos(ang), math.sin(ang)))
    for x in (-.27, -.1, .1, .27):
        a = Vector((x, -.05, 2.2))
        M.rod(a, a + d * .7, .06, 'gunmetal', seg=8)
        M.rod(a + d * .7, a + d * 2.0, .028, 'gunmetal', seg=6)
        M.rod(a + d * 1.9, a + d * 2.08, .05, 'gunmetal', r1=.035, seg=8)
    for x in (-.62, .62):
        M.box((x, .0, 2.12), (.18, .42, .3), 'paint_dark', bevel=.03)
    figure_in_hatch(M, (0, .9, .85), 0)
    lamps(M, 1.05, -2.4, 1.45)
    pennant(M, -1.0, 2.3, 1.55, 1.3)
    band(M, 1.43, 1.9, 1.36, .8, .11)
    M.export()

def figure_in_hatch(M, at, yaw):
    """upper body of a crew member (metres of the vehicle), the hands in front"""
    figure(M, at, yaw, legs='none', hands=((.16, -.36, 1.2), (-.16, -.36, 1.2)), weapon=None, pack=False, armband=False)

def sam_launcher():
    M = Model('sam_launcher', .44 / 7.4)
    for x in (-1.25, 1.25):
        tracked(M, x, [-2.0 + i * .78 for i in range(6)], r=.34, z=.40, width=.42, top=.98)
    hull(M, .92, 1.5, -3.3, 3.2, 1.6, glacis=1.3)
    for s in (-1, 1):
        M.box((s * 1.32, 0, 1.08), (.48, 6.1, .06), 'paint_dark', bevel=.02)
        M.box((s * 1.52, -.4, 1.42), (.06, 1.5, .32), 'paint_dark', bevel=.02)
    for x in (-.55, .55):
        M.box((x, -1.95, 1.62), (.5, .42, .1), 'paint_dark', bevel=.03)
        M.box((x, -2.18, 1.58), (.36, .07, .1), 'glass')
    M.rod((0, .5, 1.58), (0, .5, 1.95), .95, 'paint_dark', seg=18, bevel=.05)
    M.box((0, .8, 2.15), (.85, 1.0, .55), 'paint', bevel=.08)
    ang = math.radians(24)
    d = Vector((0, -math.cos(ang), math.sin(ang))); up = Vector((0, math.sin(ang), math.cos(ang)))
    for x, lift in ((-.78, 0), (0, .34), (.78, 0)):
        c = Vector((x, .45, 2.45)) + up * lift
        M.box(c - up * .22, (.16, 3.3, .14), 'gunmetal', rot=(-ang, 0, 0))
        M.rod(c - d * 1.9, c + d * 1.55, .17, 'steel', seg=12)
        M.rod(c + d * 1.55, c + d * 2.35, .17, 'coat', r1=.01, seg=12)
        M.rod(c - d * 2.05, c - d * 1.9, .12, 'gunmetal', seg=10)
        for t, size in ((-1.55, .42), (.35, .34)):
            for a in range(4):
                side = Vector((1, 0, 0)) * math.cos(math.pi / 4 + a * math.pi / 2) + up * math.sin(math.pi / 4 + a * math.pi / 2)
                p = [c + d * (t - size), c + d * (t + size * .2), c + d * (t - size * .55) + side * .28, c + d * (t - size) + side * .28]
                faces = [M.bm.verts.new(q + side * .15) for q in p]
                M._paint([M.bm.faces.new(faces)], 'steel')
                M._paint([M.bm.faces.new([M.bm.verts.new(q + side * .15 + side.cross(d) * .025) for q in reversed(p)])], 'steel')
    for s in (-1, 1):
        M.rod((s * .5, 1.2, 2.1), (s * .5, .2, 2.55), .07, 'gunmetal', seg=8)
    tarp(M, -1.0, 1.0, 3.3, 1.25, .14)
    lamps(M, 1.2, -2.9, 1.5)
    pennant(M, 1.2, 2.7, 1.6, 1.5)
    band(M, 1.51, 1.8, 1.42, .9, .11)
    M.export()

# ------------------------------------------------------------------ wheeled vehicles
def cab(M, front, z=1.0):
    """forward cab of a military truck with bonnet, windscreen, doors and fenders"""
    M.side([(front, z), (front, z + .72), (front + .95, z + .85), (front + 1.0, z)], -.62, .62, 'paint', .07)   # bonnet
    M.side([(front + 1.0, z), (front + .98, z + .9), (front + 1.2, z + 1.55), (front + 2.15, z + 1.58), (front + 2.2, z)],
           -1.08, 1.08, 'paint', .07)
    for s in (-1, 1):
        M.box((s * .5, front + 1.08, z + 1.22), (.82, .05, .5), 'glass', rot=(math.radians(-19), 0, 0))
        M.box((s * 1.09, front + 1.62, z + 1.18), (.03, .62, .42), 'glass')
        M.box((s * 1.095, front + 1.62, z + .55), (.02, .8, .62), 'paint_dark')                        # door
        M.side([(front - .05, z), (front + .2, z + .32), (front + .9, z + .32), (front + 1.2, z - .05), (front + .95, z - .05),
                (front + .8, z + .18), (front + .3, z + .18), (front + .12, z - .05)], s * .9 - .3, s * .9 + .3, 'paint_dark', .02)
    for i in range(5):
        M.box((-.36 + i * .18, front - .01, z + .36), (.07, .04, .5), 'gunmetal')                      # radiator
    M.box((0, front - .12, z - .12), (2.2, .16, .2), 'gunmetal', bevel=.03)
    lamps(M, .82, front + .12, z + .42)

def truck(M, front=-3.6, rear=3.4):
    for x in (-.98, .98):
        for y in (front + .55, rear - 2.05, rear - .7):
            tyre(M, x, y, .56)
    for s in (-1, 1):
        M.box((s * .5, (front + rear) / 2, .78), (.18, rear - front - .2, .24), 'gunmetal')            # frame
    for y in (front + .55, rear - 2.05, rear - .7):
        M.rod((-.9, y, .56), (.9, y, .56), .09, 'gunmetal', seg=8)
    M.rod((-1.0, front + 2.55, .72), (-1.0, front + 3.3, .72), .26, 'paint_dark', seg=12, bevel=.04)   # fuel tank
    M.box((1.0, front + 2.9, .74), (.34, .7, .42), 'paint_dark', bevel=.04)                            # tool box
    cab(M, front)
    hatch(M, .4, front + 1.7, 2.58, .26)

def rocket_launcher():
    M = Model('rocket_launcher', .43 / 7.4)
    truck(M)
    M.box((0, 1.7, 1.12), (2.2, 2.9, .2), 'paint_dark', bevel=.03)
    for s in (-1, 1):
        M.box((s * 1.0, 3.0, .55), (.14, .14, 1.0), 'gunmetal')                                       # stabiliser jacks
        M.box((s * 1.0, 3.0, .05), (.4, .4, .08), 'gunmetal', bevel=.02)
    M.rod((0, 1.8, 1.2), (0, 1.8, 1.55), .6, 'paint', seg=16, bevel=.04)
    ang = math.radians(20)
    d = Vector((0, -math.cos(ang), math.sin(ang))); up = Vector((0, math.sin(ang), math.cos(ang)))
    base = Vector((0, 2.9, 1.75))
    for j in range(4):
        for i in range(7):
            a = base + Vector((-.81 + i * .27, 0, 0)) + up * (j * .27)
            M.rod(a, a + d * 3.3, .115, 'paint', seg=8, caps=False)
            M.rod(a + d * .05, a + d * 3.22, .085, 'rubber', seg=6)
    for t in (.35, 2.6):
        c = base + d * t + up * .405
        M.box(c - up * .56, (2.05, .14, .1), 'gunmetal', rot=(-ang, 0, 0))
        for s in (-1, 1):
            M.box(c + Vector((s * .99, 0, 0)), (.08, .14, 1.14), 'gunmetal', rot=(-ang, 0, 0))
    for s in (-1, 1):
        M.rod((s * .5, 2.3, 1.4), base + d * 1.5 + Vector((s * .5, 0, -.1)), .08, 'gunmetal', seg=8)
    pennant(M, -1.0, -1.6, 2.55, 1.2)
    band(M, 1.12, -1.98, 1.72, .72, .11)
    M.export()

def mobile_radar():
    M = Model('mobile_radar', .43 / 7.4)
    truck(M)
    M.box((0, .75, 1.85), (2.3, 2.3, 1.45), 'paint', bevel=.1)                                        # operators' shelter
    for s in (-1, 1):
        M.box((s * 1.16, .5, 1.95), (.02, .5, .35), 'glass')
        M.box((s * 1.16, 1.35, 1.72), (.02, .6, 1.05), 'paint_dark')
    M.box((0, .75, 2.62), (1.5, 1.4, .1), 'paint_dark', bevel=.03)
    M.box((0, 2.75, 1.2), (2.1, 1.3, .2), 'paint_dark', bevel=.03)
    M.rod((0, 2.6, 1.3), (0, 2.6, 3.0), .2, 'gunmetal', seg=10)
    M.box((0, 2.6, 3.05), (.5, .5, .3), 'paint_dark', bevel=.05)
    # lattice antenna: a curved grid of ribs
    def pt(u, v):
        return Vector((u * 2.0, 2.2 + .55 * u * u + .12 * v * v, 4.0 + v * .85))
    us = [-1 + i * .25 for i in range(9)]
    vs = [-1 + i * .4 for i in range(6)]
    for u in us:
        M.cable([pt(u, v) for v in (-1, -.4, .4, 1)], .03, 'steel')
    for v in vs:
        M.cable([pt(u, v) for u in us[::2]], .035, 'steel')
    for u in (-.6, .6):
        M.rod((0, 2.6, 3.2), pt(u, -.4), .06, 'gunmetal', seg=6)
        M.rod((0, 2.6, 3.2), pt(u, .4), .05, 'gunmetal', seg=6)
    M.rod((0, 2.55, 3.2), (0, 1.25, 4.0), .035, 'gunmetal', seg=6)
    M.box((0, 1.22, 4.0), (.28, .22, .18), 'gunmetal', bevel=.04)
    M.rod((-.8, 1.5, 2.6), (-.8, 1.5, 2.95), .25, 'paint', r1=.02, seg=10)
    pennant(M, -1.0, -1.6, 2.55, 1.2)
    band(M, 1.17, .7, 2.38, 1.0, .11)
    M.export()

def armoured_car():
    M = Model('armoured_car', .37 / 5.2)
    for x in (-1.05, 1.05):
        for y in (-1.45, 1.4):
            tyre(M, x, y, .62, .4)
    M.side([(-2.45, .85), (-2.1, 1.3), (-1.0, 1.5), (-.6, 2.0), (1.2, 2.0), (2.1, 1.6), (2.45, 1.05), (2.0, .6), (-2.0, .6)],
           -.82, .82, 'paint', .08)
    for s in (-1, 1):
        for y in (-1.45, 1.4):
            M.side([(y - .82, .95), (y - .46, 1.36), (y + .46, 1.36), (y + .82, .95), (y + .7, .92), (y + .4, 1.24), (y - .4, 1.24), (y - .7, .92)],
                   s * 1.08 - .26, s * 1.08 + .26, 'paint_dark', .02)
        M.box((s * .83, .05, 1.05), (.34, 1.5, .5), 'paint_dark', bevel=.05)                          # side lockers
        M.box((s * .835, .25, 1.6), (.03, .5, .4), 'paint_dark')                                       # hatch
        M.box((s * .42, -.82, 1.79), (.4, .05, .11), 'glass', rot=(math.radians(-38), 0, 0))
    turret_ring(M, .25, 2.02, .66)
    def ring(z, k):
        pts = [(-.35, -.82), (.35, -.82), (.72, -.35), (.72, .4), (.42, .78), (-.42, .78), (-.72, .4), (-.72, -.35)]
        return [(x * k, y * k + .25, z) for x, y in pts]
    M.loft([ring(2.02, 1.0), ring(2.55, .78), ring(2.6, .7)], 'paint', .03)
    M.box((0, -.55, 2.27), (.45, .2, .28), 'paint_dark', bevel=.05)
    barrel(M, (0, -.6, 2.28), (0, -1.95, 2.28), .038, brake=False, sleeve=.3, seg=8)
    M.rod((.17, -.6, 2.25), (.17, -1.25, 2.25), .022, 'gunmetal', seg=6)
    hatch(M, -.12, .38, 2.6, .3)
    M.rod((0, 2.45, 1.25), (0, 2.7, 1.25), .46, 'rubber', seg=14, bevel=.07)                           # spare wheel
    lamps(M, .65, -2.2, 1.25)
    M.cable([(-.8, -1.2, 1.55), (-.82, .9, 2.02)], .03, 'gunmetal')
    pennant(M, .62, 1.55, 1.85, 1.3)
    band(M, .845, 1.0, 1.72, .55, .1)
    M.export()

def motorised_infantry():
    M = Model('motorized_infantry', .43 / 7.4)
    truck(M)
    M.box((0, 1.45, 1.1), (2.3, 3.8, .14), 'wood', bevel=.02)
    for s in (-1, 1):
        for z in (1.36, 1.78):
            M.box((s * 1.14, 1.45, z), (.07, 3.8, .24), 'paint')                           # slatted sides
        for y in (-.38, .85, 2.1, 3.3):
            M.box((s * 1.19, y, 1.6), (.06, .1, .82), 'gunmetal')
    M.box((0, 3.36, 1.4), (2.3, .07, .45), 'paint_dark')                                              # tail board
    for y in (-.36, .6):                                                                              # canvas over the front bows
        M.cable([(-1.12, y, 1.9), (-1.05, y, 2.75), (-.6, y, 3.02), (.6, y, 3.02), (1.05, y, 2.75), (1.12, y, 1.9)], .045, 'wood')
    def sheet(y0, y1):
        prof = [(-1.1, 2.3), (-1.06, 2.78), (-.6, 3.06), (.6, 3.06), (1.06, 2.78), (1.1, 2.3)]
        for (x0, z0), (x1, z1) in zip(prof[:-1], prof[1:]):
            M.loft([[(x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0)],
                    [(x0 * 1.04, y0, z0 + .05), (x1 * 1.04, y0, z1 + .05), (x1 * 1.04, y1, z1 + .05), (x0 * 1.04, y1, z0 + .05)]], 'canvas')
    sheet(-.45, .7)
    for s in (-1, 1):
        M.box((s * .86, 1.9, 1.62), (.36, 2.7, .08), 'wood')                                            # benches along the sides
    for y in (1.45, 2.75):
        for s in (-1, 1):
            figure(M, (s * .76, y, 1.16), -s * math.pi / 2, legs='sit', hands=((.08, -.34, .72), (-.08, -.34, .78)),
                   weapon=None, pack=False, armband=(y > 2),
                   gear=lambda M, z0: rifle(M, (.04, -.36, .2), (-.02, -.30, 1.2)))
    pennant(M, -1.0, -1.6, 2.55, 1.2)
    band(M, 1.2, 1.5, 1.62, .9, .11)
    M.export()

def mechanised_infantry():
    M = Model('mechanized_infantry', .45 / 9.0)
    for x in (-1.2, 1.2):
        tracked(M, x, [-2.65 + i * .95 for i in range(5)], r=.36, z=.40, width=.42, top=1.0)
    M.side([(-4.0, 1.0), (-2.7, 2.0), (1.6, 2.05), (1.75, 1.0), (1.3, .42), (-3.3, .42)], -1.0, 1.0, 'paint_dark', .04)
    M.side([(-4.05, 1.08), (-2.7, 2.02), (1.65, 2.08), (1.75, 1.08)], -1.45, 1.45, 'paint', .06)
    for s in (-1, 1):
        for y in (-1.0, -.2, .6):
            M.box((s * 1.46, y, 1.62), (.04, .3, .16), 'gunmetal')                                    # firing ports
        for i in range(4):
            M.box((s * 1.5, -2.55 + i * 1.08, .98), (.05, 1.02, .34), 'paint', bevel=.015)
    turret_ring(M, -1.0, 2.1, .72)
    M.loft([oval(0, -1.0, 2.1, .8, .95, 10), oval(0, -.95, 2.62, .56, .7, 10)], 'paint', .04)
    M.box((0, -1.95, 2.35), (.42, .3, .3), 'paint_dark', bevel=.05)
    barrel(M, (0, -2.0, 2.36), (0, -4.1, 2.36), .048, brake=True, sleeve=.3, seg=8)
    hatch(M, .1, -.85, 2.62, .28)
    hatch(M, -.75, -2.1, 2.08, .3)
    M.box((0, 1.9, .5), (1.9, .75, .1), 'paint_dark', rot=(math.radians(-24), 0, 0), bevel=.03)         # open rear ramp
    lamps(M, 1.15, -3.35, 1.55)
    pennant(M, -1.1, 1.2, 2.05, 1.4)
    band(M, 1.46, .2, 1.9, 1.1, .12)
    # three soldiers dismounting, a little larger than the vehicle's scale so they read on the map
    for at, yaw, st in (((-.85, 2.75, 0), math.radians(150), 1.0), ((.95, 2.55, 0), math.radians(215), .8),
                        ((.15, 3.55, 0), math.radians(180), .6)):
        before = set(M.bm.verts)
        figure(M, (0, 0, 0), yaw, stride=st, pack=False)
        for v in [v for v in M.bm.verts if v not in before]:
            v.co = v.co * 1.12 + Vector(at)
    M.export()

# ------------------------------------------------------------------ the elephant and the catapult
def catapult():
    M = Model('catapult', .43 / 6.4)
    for s in (-1, 1):
        M.box((s * .95, .1, .85), (.3, 4.6, .34), 'wood', bevel=.035)
        for y in (-1.55, 1.75):
            M.rod((s * 1.18, y, .6), (s * 1.42, y, .6), .6, 'wood', seg=16, bevel=.035)                # solid wheels
            M.rod((s * 1.2, y, .6), (s * 1.40, y, .6), .62, 'gunmetal', seg=16, caps=False)
            M.rod((s * 1.42, y, .6), (s * 1.52, y, .6), .16, 'gunmetal', seg=8)
        M.box((s * .95, -.55, 1.85), (.3, .34, 1.9), 'wood', bevel=.035)                               # uprights
        M.rod((s * .95, .95, 1.0), (s * .95, -.45, 2.45), .12, 'wood', seg=8)                          # braces
        M.rod((s * .7, .25, 1.05), (s * 1.3, .25, 1.05), .3, 'leather', seg=10)                        # rope bundles
    for y in (-2.05, -.75, 2.15):
        M.box((0, y, .85), (2.2, .3, .28), 'wood', bevel=.035)
    for y in (-1.55, 1.75):
        M.rod((-1.2, y, .6), (1.2, y, .6), .1, 'wood', seg=8)
    M.rod((-1.15, -.55, 2.75), (1.15, -.55, 2.75), .2, 'wood', seg=10)                                 # stop beam
    M.rod((-.45, -.55, 2.75), (.45, -.55, 2.75), .27, 'leather', seg=12, bevel=.05)
    M.rod((0, .25, 1.05), (0, 2.45, 2.55), .16, 'wood', r1=.11, seg=10)                                # arm, drawn back
    M.ball((0, 2.68, 2.66), (.45, .45, .2), 'wood', seg=12, rings=6, rot=(math.radians(-20), 0, 0))
    M.ball((0, 2.68, 2.92), (.3, .3, .28), 'stone', seg=9, rings=6)
    M.rod((-1.1, 2.0, 1.15), (1.1, 2.0, 1.15), .17, 'wood', seg=10)                                    # winch
    for s in (-1, 1):
        for a in range(4):
            v = Vector((0, math.cos(a * math.pi / 2), math.sin(a * math.pi / 2))) * .48
            M.rod(Vector((s * 1.22, 2.0, 1.15)), Vector((s * 1.22, 2.0, 1.15)) + v, .045, 'wood', seg=6)
    M.cable([(0, 1.65, 2.0), (0, 2.0, 1.3)], .045, 'leather')
    for x, y, z, r in ((1.95, .2, .22, .26), (1.9, .72, .2, .24), (2.25, .5, .2, .23), (2.05, .45, .58, .22)):
        M.ball((x, y, z), (r, r, r * .9), 'stone', seg=8, rings=5)
    figure(M, (-1.9, 2.0, 0), math.radians(90), legs='stand', coat='leather', pants='sand', head='leather',
           hands=((.12, -.5, 1.15), (-.12, -.5, 1.15)), weapon=None, pack=False)
    M.rod((-.95, -2.05, .9), (-.95, -2.05, 3.2), .05, 'wood', seg=6)
    M.box((-.6, -2.05, 2.95), (.65, .03, .4), 'owner')
    M.export()

def war_elephant():
    M = Model('war_elephant', .45 / 5.6)
    def body(y, z, rx, rz, n=14):
        return [(rx * math.cos(2 * math.pi * i / n), y, z + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]
    # trunk of the body along y: rump, high back, shoulders
    M.loft([body(1.75, 1.95, .35, .4), body(1.45, 2.0, .72, .76), body(.8, 1.98, .88, .88), body(0, 1.95, .86, .86),
            body(-.6, 2.05, .9, .98), body(-1.05, 2.1, .72, .82), body(-1.35, 2.2, .45, .55)], 'hide')
    # head with domed forehead, trunk, tusks, ears
    M.ball((0, -1.7, 2.5), (.52, .55, .62), 'hide', seg=14, rings=10)
    M.ball((0, -1.62, 2.92), (.4, .34, .26), 'hide', seg=10, rings=6)
    trunk = [(0, -2.05, 2.35), (0, -2.32, 1.9), (0, -2.42, 1.35), (0, -2.42, .85), (0, -2.55, .5), (0, -2.82, .45)]
    radii = [.3, .23, .18, .14, .11, .075]
    for i in range(5):
        M.rod(trunk[i], trunk[i + 1], radii[i], 'hide', r1=radii[i + 1], seg=10, caps=False)
        M.ball(trunk[i + 1], (radii[i + 1],) * 3, 'hide', seg=10, rings=5)
    for s in (-1, 1):
        M.ball((s * .66, -1.35, 2.35), (.13, .5, .7), 'hide', seg=12, rings=8, rot=(math.radians(10), 0, -s * math.radians(28)))
        tusk = [(s * .26, -2.0, 2.0), (s * .4, -2.35, 1.5), (s * .42, -2.75, 1.33), (s * .34, -3.05, 1.48)]
        for i, (r0, r1) in enumerate(((.1, .085), (.085, .055), (.055, .008))):
            M.rod(tusk[i], tusk[i + 1], r0, 'ivory', r1=r1, seg=8)
        M.ball((s * .4, -2.05, 2.62), (.05, .05, .05), 'boot', seg=6, rings=4)
        for y, lean in ((-.75, -.06), (1.2, .08)):
            limb(M, [(s * .56, y + lean, .16), (s * .55, y - lean * .5, .85), (s * .55, y, 1.75)], [.27, .25, .38], 'hide', seg=10)
            M.rod((s * .56, y + lean, 0), (s * .56, y + lean, .2), .31, 'hide', r1=.27, seg=10)
    M.cable([(0, 1.72, 2.2), (0, 1.95, 1.7), (0, 1.95, 1.05)], .06, 'hide', seg=6)
    M.ball((0, 1.95, .98), (.07, .07, .16), 'boot', seg=6, rings=4)
    # dark red saddle cloth with a brass hem and a thin line in the player's colour
    for y0, y1 in ((-.55, .95),):
        M.loft([body(y0, 1.99, .95, .96), body(y1, 1.99, .95, .93)], 'red')
    for y in (-.56, .96):
        M.loft([body(y - .03, 1.99, .97, .975), body(y + .03, 1.99, .97, .975)], 'brass')
    M.loft([body(.76, 1.99, .975, .968), body(.88, 1.99, .975, .965)], 'owner')
    M.box((0, -1.99, 2.82), (.36, .06, .36), 'brass', rot=(math.radians(-38), 0, 0), bevel=.02)       # forehead plate
    # tower
    M.box((0, .2, 3.0), (1.45, 1.6, .14), 'wood', bevel=.03)
    for s in (-1, 1):
        for y in (-.55, .95):
            M.box((s * .68, y, 3.38), (.12, .12, .74), 'wood', bevel=.015)
        for k in range(5):
            M.box((s * .69, -.33 + k * .265, 3.3), (.07, .22, .52), 'wood', bevel=.012)
            M.box((-.5 + k * .25, .2 + s * .75, 3.3), (.21, .07, .52), 'wood', bevel=.012)
        M.box((s * .73, .2, 3.6), (.09, 1.6, .09), 'brass')
        M.cable([(s * .72, .2, 2.98), (s * .97, .2, 2.0), (s * .6, .2, 1.15)], .05, 'leather')
    for at, yaw, hands in (((-.2, -.05, 2.25), math.radians(25), ((.1, -.5, 1.25), (-.2, -.45, 1.5))),
                           ((.25, .55, 2.25), math.radians(-70), ((.16, -.3, 1.2), (-.1, -.5, 1.45)))):
        figure(M, at, yaw, legs='none', coat='leather', head='galea', hands=hands, weapon=None, pack=False, armband=False)
    M.rod((.55, -.1, 2.9), (.62, -.55, 4.9), .035, 'wood', seg=6)
    M.rod((.62, -.55, 4.9), (.64, -.63, 5.2), .07, 'steel', r1=.003, seg=6)
    figure(M, (0, -1.0, 2.38), 0, legs='none', coat='sand', head='leather', hands=((.2, -.4, 1.1), (-.2, -.4, 1.1)),
           weapon=None, pack=False, armband=True)
    for s in (-1, 1):
        limb(M, [(s * .72, -1.3, 2.75), (s * .66, -1.15, 3.1), (s * .12, -1.0, 3.3)], [.075, .09, .11], 'sand')
    M.export()

MODELS = {f.__name__: f for f in (light_tank, heavy_tank, main_battle_tank, tank_destroyer, self_propelled_gun, howitzer,
                                  anti_tank_gun, gas_artillery, mobile_flak, rocket_launcher, sam_launcher, mobile_radar,
                                  armoured_car, mechanised_infantry, motorised_infantry, spy, pikeman, legionary,
                                  special_forces, partisan, machine_gun_team, marines, war_elephant, catapult)}
# the ids are those of the game's unit types (American spelling)
for british, id_ in (('mechanised_infantry', 'mechanized_infantry'), ('motorised_infantry', 'motorized_infantry')):
    MODELS[id_] = MODELS.pop(british)

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name in (args or MODELS):
        reset()
        MODELS[name]()
    print('done')
