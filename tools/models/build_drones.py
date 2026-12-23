"""Draft models of the drones and the airship. Run: python3 build_drones.py -- <out dir> [name ...]

combat_drone (MQ-9: straight long wing, V tail, pusher propeller, missiles), recon_drone (RQ-4: very long
wing, bulbous nose, engine on the back), drone_swarm (a formation of small delta drones) and airship (a
rigid wartime airship with its gondolas). Modelled in metres, nose towards -y."""
import math
from airkit import *          # imports bpy first
from mathutils import Vector, Matrix


def mirrored(fn):
    for s in (-1, 1):
        fn(s)


def wing(b, stations, paint, n=5):
    for s in (-1, 1):
        b.foil([(s * x, y, z, c, t) for x, y, z, c, t in stations], paint, n=n)


def vee(b, stations, paint):
    """V tail: stations (x, y leading edge, z, chord, thickness)"""
    for s in (-1, 1):
        b.foil([(s * x, y, z, c, t) for x, y, z, c, t in stations], paint, up=(-s * .7, 0, .7), n=4)


def propeller(b, x, y, z, r, blades=3, chord=.16, phase=.3):
    """a still propeller with its spinner"""
    b.turned([(-.14, chord * .35), (0, chord * .9), (.16, chord * .9)], (x, y, z), 'steel_dark', axis='y', n=8)
    for k in range(blades):
        a = phase + 2 * math.pi * k / blades
        d = Vector((math.sin(a), 0, math.cos(a))); c = Vector((math.cos(a), 0, -math.sin(a))) * chord / 2
        o = Vector((x, y + .06, z))
        t = Vector((0, chord * .12, 0))
        ring = lambda s, w: [o + d * (r * s) - c * w, o + d * (r * s) + t, o + d * (r * s) + c * w, o + d * (r * s) - t]
        b.loft([ring(.08, .5), ring(.6, 1.0), ring(1.0, .45)], 'black')


def band(b, st, x=0.0, n=16):
    b.hull(st, 'white', x=x, n=n, kind='owner', cap0=False, cap1=False)


# ------------------------------------------------------------------ combat drone: MQ-9 Reaper, 20 m span, 11 m long
def combat_drone():
    b = Part('combat_drone')
    b.hull([(-5.5, .08, .06, -.12, 2), (-5.1, .46, .48, -.45, 2), (-4.0, .62, .80, -.52, 2), (-2.7, .55, .56, -.52, 2.4),
            (1.5, .52, .50, -.52, 3), (3.6, .48, .46, -.46, 3), (4.9, .30, .30, -.28, 2)], 'grey', n=18)
    # sensor ball under the nose
    b.turned([(-.34, .08), (-.28, .28), (0, .38), (.2, .26)], (0, -4.2, -.78), 'grey_dark', n=12)
    mirrored(lambda s: b.turned([(-.04, .09), (0, .09)], (s * .12, -4.56, -.86), 'sensor', axis='y', n=8, kind='glass'))
    wing(b, [(.45, -.9, .06, 1.7, .26), (10.2, -.25, .42, .70, .09)], 'grey')
    vee(b, [(.35, 3.3, .3, 1.35, .14), (2.9, 4.25, 2.4, .65, .07)], 'grey')
    fin(b, -.3, 3.6, -1.35)
    # intake on the back, pusher propeller at the tail
    b.hull([(1.6, .22, .66, .4, 4), (2.2, .32, .80, .4, 3.4), (4.4, .26, .56, .3, 3)], 'grey', n=12)
    b.hull([(1.56, .16, .62, .46, 4), (1.59, .16, .62, .46, 4)], 'black', n=12)
    propeller(b, 0, 5.05, 0, 1.45, 4, .26)

    def side(s):
        for x, kind in ((1.7, 'bomb'), (3.0, 'missile'), (4.1, 'missile')):
            z = -.28 if x < 2 else -.18
            b.box((s * x, -.2, z + .06), (.09, .8, .26), 'grey_dark', bevel=0)
            if kind == 'bomb':
                b.turned([(-1.1, .04), (-.75, .24), (.75, .24), (1.05, .1)], (s * x, -.2, z - .3), 'olive_dark', axis='y', n=10)
                for sz in ((.62, .04), (.04, .62)):
                    b.box((s * x, .72, z - .3), (sz[0], .26, sz[1]), 'steel_dark', bevel=0)
            else:
                for dx in (-.16, .16):
                    b.rod((s * x + dx, -.95, z - .22), (s * x + dx, .55, z - .22), .085, 'olive_dark', 7)
                    b.turned([(-.14, .02), (0, .085)], (s * x + dx, -.95, z - .22), 'sensor', axis='y', n=6, kind='glass')
                    b.box((s * x + dx, .4, z - .22), (.32, .2, .02), 'steel_dark', bevel=0)
                    b.box((s * x + dx, .4, z - .22), (.02, .2, .32), 'steel_dark', bevel=0)
    mirrored(side)
    b.foil([(0, -1.4, .45, .5, .05), (0, -1.15, .95, .22, .03)], 'grey_dark', up=(1, 0, 0), n=4)
    band(b, [(2.7, .53, .52, -.52, 3), (2.95, .525, .515, -.515, 3)])
    build('combat_drone', [b], .040, soot=[((0, 4.8, .4), 1.0)])


def fin(b, z_top, y, z_low):
    """ventral fin under the tail"""
    b.foil([(0, y, z_top, 1.1, .1), (0, y + .5, z_low, .55, .06)], 'grey', up=(1, 0, 0), n=4)


# ------------------------------------------------------------------ recon drone: RQ-4 Global Hawk, 35 m span, 13.5 m long
def recon_drone():
    b = Part('recon_drone')
    # the bulbous nose over the antenna bay, slim body behind
    b.hull([(-7.0, .1, .2, -.1, 2), (-6.5, .62, 1.0, -.45, 2), (-5.2, .84, 1.50, -.62, 2.2), (-3.6, .80, 1.20, -.72, 2.4),
            (-2.0, .72, .72, -.74, 2.6), (2.5, .66, .66, -.70, 2.6), (5.2, .42, .52, -.3, 2.2), (6.6, .14, .34, 0, 2)],
           'white', n=20)
    b.hull([(-5.6, .42, -.5, -.86, 2), (-4.4, .55, -.55, -.98, 2.4), (-2.6, .3, -.6, -.82, 2)], 'grey_dark', n=12)   # radar fairing
    b.turned([(-.34, .06), (-.26, .26), (0, .34), (.18, .22)], (0, -5.75, -.82), 'grey_dark', n=10)
    b.turned([(-.04, .1), (0, .1)], (0, -6.06, -.9), 'sensor', axis='y', n=8, kind='glass')
    wing(b, [(.6, -1.3, -.25, 1.9, .34), (5.5, -.55, .05, 1.35, .2), (17.6, 1.35, .75, .55, .07)], 'white')
    vee(b, [(.3, 3.9, .45, 2.0, .18), (3.2, 5.7, 2.9, .9, .08)], 'white')
    # engine pod on the back with its round intake
    b.turned([(-.2, .60), (.1, .72), (2.4, .70), (3.4, .48)], (0, 1.3, 1.25), 'white', axis='y', n=16)
    b.turned([(-.14, .42), (-.2, .60)], (0, 1.3, 1.25), 'metal', axis='y', n=16)
    b.turned([(-.13, .42), (-.12, .08)], (0, 1.3, 1.25), 'black', axis='y', n=16)
    b.turned([(3.4, .48), (3.75, .38), (3.76, .3), (3.5, .28)], (0, 1.3, 1.25), 'steel_dark', axis='y', n=12)
    b.turned([(3.51, .28), (3.52, .06)], (0, 1.3, 1.25), 'black', axis='y', n=12)
    b.hull([(1.6, .24, .7, .3, 3), (3.8, .24, .7, .3, 3)], 'grey', n=10)
    for y, x in ((-2.4, 0), (4.8, 0)):
        b.foil([(x, y, .6, .5, .05), (x, y + .25, 1.1, .22, .03)], 'grey_dark', up=(1, 0, 0), n=4)
    b.box((0, -3.0, 1.18), (.5, .9, .06), 'grey_dark', bevel=0, rot=Matrix.Rotation(-.22, 3, 'X'))
    band(b, [(3.3, .60, .61, -.56, 2.5), (3.65, .572, .597, -.505, 2.4)])
    build('recon_drone', [b], .027, soot=[((0, 5.2, 1.25), 1.1)], ao_dist=1.6)


# ------------------------------------------------------------------ drone swarm: seven small delta drones in a loose formation
def drone_swarm():
    b = Part('drone_swarm')

    def one(x, y, z, lead=False):
        c = Vector((x, y, z))
        # body
        rings = []
        for dy, r in ((-1.75, .03), (-1.45, .19), (-.5, .24), (.95, .2), (1.2, .1)):
            rings.append([c + Vector((r * math.cos(2 * math.pi * i / 8), dy, r * math.sin(2 * math.pi * i / 8))) for i in range(8)])
        b.loft(rings, 'grey')
        for s in (-1, 1):
            st = [(.15, -.9, 0, 2.0, .12), (1.35, .45, 0, .75, .06)]
            b.foil([(x + s * px, y + py, z + pz, ch, th) for px, py, pz, ch, th in st], 'grey', n=3)
            b.box((x + s * 1.37, y + .85, z + .08), (.05, .6, .55), 'grey_dark', bevel=0)
        b.turned([(-.02, .09), (.05, .05)], (x, y - 1.6, z - .08), 'sensor', axis='y', n=6, kind='glass')
        propeller(b, x, y + 1.3, z, .5, 2, .11, phase=x + y)
        if lead:
            b.box((x, y + .15, z + .245), (.14, .55, .02), 'white', bevel=0, kind='owner')
        else:
            b.box((x, y + .15, z + .245), (.09, .3, .02), 'white', bevel=0, kind='owner')

    one(0, -4.2, .5, True)
    one(-2.7, -1.6, .1)
    one(2.6, -1.9, .9)
    one(-5.2, 1.4, .8)
    one(.2, .9, -.6)
    one(5.3, 1.0, .0)
    one(2.4, 4.0, .45)
    build('drone_swarm', [b], .068, ao_dist=.7)


# ------------------------------------------------------------------ airship: a rigid wartime airship, gondolas and engine cars
def airship():
    b = Part('airship')
    stations = [(-64, .3), (-61, 4.0), (-55, 6.9), (-45, 8.9), (-30, 9.8), (0, 10.0), (20, 9.4), (38, 7.4), (50, 5.0), (60, 2.3),
                (65, .25)]
    n = 24
    # the fabric sags a little between the girders
    b.loft([[(r * (1 if i % 2 == 0 else .972) * math.cos(2 * math.pi * i / n), y,
              r * (1 if i % 2 == 0 else .972) * math.sin(2 * math.pi * i / n)) for i in range(n)] for y, r in stations], 'silver')
    for y, r in stations[2:-2]:                                                   # ring girders
        b.turned([(-.14, r * 1.018), (.14, r * 1.018)], (0, y, 0), 'metal', axis='y', n=24)
    b.turned([(-2.1, .45), (-.6, 2.6), (.8, 4.0)], (0, -62.0, 0), 'grey_dark', axis='y', n=24)     # nose cap
    # cruciform tail with its control surfaces
    for a in (0, math.pi / 2, math.pi, -math.pi / 2):
        d = Vector((math.cos(a), 0, math.sin(a))); t = Vector((-math.sin(a), 0, math.cos(a))) * .22
        def quad(pts, paint):
            b.loft([[d * r + Vector((0, y, 0)) + t * k for r, y in pts] for k in (-1, 1)], paint)
        quad([(6.6, 38), (15.5, 52), (15.5, 59), (2.6, 59)], 'grey')
        quad([(2.6, 59.4), (15.5, 59.4), (14.0, 64), (1.0, 64)], 'grey_dark')
    # forward control car and the rear engine car, windows and struts
    for y, length, w in ((-38, 11, 1.7), (16, 8, 1.4)):
        b.hull([(y - length / 2, .3, -11.0, -12.0, 3), (y - length / 2 + 1.4, w, -10.6, -12.9, 4), (y + length / 2 - 1.5, w, -10.6, -12.9, 4),
                (y + length / 2, .4, -11.2, -12.2, 3)], 'grey_dark', n=12)
        for s in (-1, 1):
            b.box((s * (w - .04), y - length * .12, -11.3), (.1, length * .5, .62), 'glass', bevel=0, kind='glass')
            for yy in (y - length * .3, y + length * .3):
                b.rod((s * w * .8, yy, -10.8), (s * 3.0, yy, -9.0), .14, 'steel_dark', 4)
        propeller(b, 0, y + length / 2 + .3, -11.7, 2.7, 2, .55, phase=.9)
    # wing engine cars
    for y in (-8, 34):
        for s in (-1, 1):
            r = 9.8 if y < 0 else 7.6
            x = s * (r + 2.4); z = -5.2
            b.turned([(-2.4, .3), (-1.4, 1.15), (1.2, 1.05), (2.4, .35)], (x, y, z), 'grey_dark', axis='y', n=10)
            b.rod((x, y - 1, z + .4), (s * r * .83, y - 1, -r * .42), .14, 'steel_dark', 4)
            b.rod((x, y + 1, z + .4), (s * r * .83, y + 1, -r * .42), .14, 'steel_dark', 4)
            propeller(b, x, y + 2.6, z, 2.4, 2, .5, phase=y * .3 + s)
    # keel and owner colour: a narrow band before the tail
    b.hull([(-30, .9, -9.2, -10.2, 3), (24, .9, -8.6, -9.7, 3)], 'grey', n=8)
    b.loft([[(r * 1.006 * math.cos(2 * math.pi * i / n), y, r * 1.006 * math.sin(2 * math.pi * i / n)) for i in range(n)]
            for y, r in ((30.0, 8.34), (32.2, 8.08))], 'white', 'owner', False, False)
    build('airship', [b], .0071, ao_dist=6.0)


build_all({'combat_drone': combat_drone, 'recon_drone': recon_drone, 'drone_swarm': drone_swarm, 'airship': airship})
