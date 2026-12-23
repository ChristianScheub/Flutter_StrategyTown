"""Draft models of the jets. Run: python3 build_jets.py -- <out dir> [name ...]

jet_fighter (F-16), strike_fighter (F-15E), stealth_fighter (F-22), jet_bomber (B-47), stealth_bomber
(B-2), heavy_bomber (B-52) and awacs (E-3), each with the proportions of that aircraft. Modelled in
metres, nose towards -y, gear up (they fly)."""
import math
from airkit import *          # imports bpy first
from mathutils import Vector, Matrix


def mirrored(fn):
    for s in (-1, 1):
        fn(s)


def wing(b, stations, paint, n=5):
    """both halves of a flying surface: stations (x >= 0, y leading edge, z, chord, thickness) root to tip"""
    for s in (-1, 1):
        b.foil([(s * x, y, z, c, t) for x, y, z, c, t in stations], paint, n=n)


def fin(b, stations, paint, x=0.0, cant=0.0):
    """vertical fin: stations (z, y leading edge, chord, thickness); cant leans it outwards"""
    z0 = stations[0][0]
    rings = []
    for z, y, c, t in stations:
        xx = x + cant * (z - z0)
        rings.append([(xx, y, z), (xx + t / 2, y + c * .3, z), (xx + t / 3, y + c * .7, z), (xx, y + c, z),
                      (xx - t / 3, y + c * .7, z), (xx - t / 2, y + c * .3, z)])
    b.loft(rings, paint)


def nozzle(b, x, y, z, r, n=12):
    """jet exhaust: petals ring and the dark inside"""
    b.turned([(-.45, r * 1.04), (.35, r * .82), (.36, r * .68), (.05, r * .62)], (x, y, z), 'steel_dark', axis='y', n=n)
    b.turned([(.06, r * .62), (.07, r * .2)], (x, y, z), 'black', axis='y', n=n)


def intake(b, x, y, z, r, n=12, paint='metal'):
    """round engine mouth: lip and dark inside"""
    b.turned([(.12, r), (0, r * .9), (.02, r * .72)], (x, y, z), paint, axis='y', n=n)
    b.turned([(.02, r * .72), (.03, r * .12)], (x, y, z), 'black', axis='y', n=n)


def store(b, x, y, z, length, r, paint='white', fins=True, n=7):
    """missile or bomb under a wing"""
    b.turned([(-length / 2, r * .1), (-length * .34, r), (length * .4, r), (length / 2, r * .55)], (x, y, z), paint, axis='y', n=n)
    if fins:
        b.box((x, y + length * .4, z), (r * 5, length * .14, r * .25), 'steel_dark', bevel=0)
        b.box((x, y + length * .4, z), (r * .25, length * .14, r * 5), 'steel_dark', bevel=0)


def canopy(b, st, frames=(1,)):
    """bubble canopy: stations (y, half width, sill z, height), with frame hoops at the given stations"""
    rings = []
    for y, w, z, h in st:
        rings.append([(w * math.cos(math.pi * i / 8), y, z + h * math.sin(math.pi * i / 8)) for i in range(8, -1, -1)])
    b.loft(rings, 'glass', 'glass')
    for k in frames:
        r = rings[k]
        for a, c in zip(r[:-1], r[1:]):
            b.rod(a, c, .045, 'grey_dark', 3)


def band(b, st, x=0.0, n=16):
    """owner colour as a narrow ring: two hull stations (y, half width, z top, z bottom, squareness)"""
    b.hull(st, 'white', x=x, n=n, kind='owner', cap0=False, cap1=False)


def flash(b, x, y, z, length, height, cant=0.0):
    """owner colour as a small fin flash"""
    b.box((x, y, z), (.02, length, height), 'white', bevel=0, kind='owner', rot=Matrix.Rotation(cant, 3, 'Y'))


# ------------------------------------------------------------------ jet fighter: F-16, 15 m, single engine, chin intake
def jet_fighter():
    b = Part('jet_fighter')
    b.hull([(-7.6, .03, .03, -.03, 2), (-6.8, .28, .30, -.26, 2), (-5.2, .55, .55, -.45, 2.2), (-3.4, .78, .68, -.5, 2.4),
            (-1.0, 1.15, .72, -.6, 2.0), (2.0, 1.05, .70, -.66, 2.2), (4.6, .72, .66, -.6, 2.4), (6.6, .60, .60, -.55, 2)],
           'grey', n=18)
    # chin intake under the cockpit and its duct
    b.hull([(-3.55, .62, -.42, -1.12, 3), (-1.6, .72, -.3, -1.15, 3), (1.2, .7, -.25, -.95, 3), (3.0, .4, -.3, -.7, 2.6)], 'grey', n=14)
    b.hull([(-3.60, .50, -.52, -1.02, 3), (-3.56, .50, -.52, -1.02, 3)], 'black', n=14)
    canopy(b, [(-5.3, .06, .50, .04), (-4.6, .40, .52, .48), (-3.6, .48, .58, .64), (-2.4, .42, .62, .46), (-1.2, .10, .68, .12)], (3,))
    b.hull([(-1.3, .34, .92, .5, 2.4), (.8, .26, .9, .5, 2.4), (3.5, .12, .7, .4, 2.2)], 'grey_dark', n=10)
    # strakes and cropped delta wing with wingtip missiles
    wing(b, [(.6, -4.6, .12, 5.4, .12), (1.1, -2.6, .10, 4.4, .16)], 'grey')
    wing(b, [(.9, -1.5, .05, 4.6, .24), (4.7, 1.45, .0, 1.35, .09)], 'grey')
    wing(b, [(.6, 4.7, -.05, 2.0, .14), (2.8, 6.4, -.25, .8, .06)], 'grey')
    mirrored(lambda s: (store(b, s * 4.85, 2.0, 0, 2.9, .11),
                        b.box((s * 2.9, 1.3, -.22), (.10, 1.6, .28), 'grey_dark', bevel=0),
                        store(b, s * 2.9, 1.0, -.55, 3.2, .17, 'olive_dark'),
                        b.foil([(s * .55, 4.9, -.45, 1.5, .08), (s * .85, 5.6, -1.1, .7, .05)], 'grey', up=(1, 0, 0), n=4)))
    # centre line tank
    store(b, 0, .2, -1.3, 4.6, .34, 'grey_dark', fins=False, n=10)
    b.box((0, .2, -.98), (.14, 1.4, .3), 'grey_dark', bevel=0)
    fin(b, [(.6, 2.9, 3.4, .18), (1.3, 4.2, 2.3, .14), (3.5, 6.2, 1.0, .07)], 'grey')
    flash(b, 0, 6.45, 2.75, .65, .22)
    b.box((0, 6.55, 2.75), (.11, .55, .16), 'white', bevel=0, kind='owner')
    nozzle(b, 0, 6.95, .02, .58, 14)
    b.rod((0, -7.55, 0), (0, -8.3, 0), .025, 'steel_dark', 4)
    build('jet_fighter', [b], .043, soot=[((0, 7.2, 0), 1.4)])


# ------------------------------------------------------------------ strike fighter: F-15E, 19.4 m, twin tails, side intakes, bombs
def strike_fighter():
    b = Part('strike_fighter')
    b.hull([(-9.6, .03, .02, -.02, 2), (-8.6, .34, .34, -.30, 2), (-6.8, .62, .72, -.50, 2.2), (-4.6, .70, .90, -.55, 2.6),
            (-2.0, .75, .80, -.6, 3), (2.0, .7, .62, -.6, 3), (5.0, .5, .5, -.45, 3), (8.2, .12, .36, -.2, 2)], 'grey_dark', n=16)
    canopy(b, [(-7.4, .08, .62, .06), (-6.6, .46, .70, .54), (-5.4, .55, .80, .74), (-4.0, .54, .86, .66), (-2.6, .46, .80, .50),
               (-1.6, .14, .74, .14)], (2, 4))

    def side(s):
        # intake box with the raked mouth, engine tunnel, conformal tank, nozzle
        b.hull([(-4.3, .55, .42, -.50, 5), (-2.4, .68, .55, -.68, 4.5), (1.5, .72, .48, -.68, 3.6), (5.2, .66, .46, -.56, 2.6),
                (7.2, .60, .52, -.52, 2)], 'grey_dark', x=s * 1.28, n=16)
        b.hull([(-4.36, .44, .30, -.38, 5), (-4.32, .44, .30, -.38, 5)], 'black', x=s * 1.28, n=16)
        b.hull([(-2.4, .10, -.25, -.45, 3), (-1.2, .34, -.02, -.66, 3.4), (3.0, .34, -.02, -.62, 3.4), (4.6, .08, -.2, -.4, 3)],
               'grey_dark', x=s * 2.15, n=10)
        nozzle(b, s * 1.28, 7.6, 0, .60, 12)
        # tail boom, twin fin, stabilator
        b.hull([(4.5, .26, .38, -.2, 3), (7.2, .22, .34, -.14, 3), (9.2, .05, .2, .0, 2)], 'grey_dark', x=s * 2.2, n=8)
        fin(b, [(.35, 4.1, 3.3, .2), (1.4, 5.3, 2.4, .15), (3.9, 7.5, 1.15, .08)], 'grey_dark', x=s * 2.2)
        b.foil([(s * 2.4, 6.6, .05, 2.8, .14), (s * 4.5, 8.9, .05, 1.0, .06)], 'grey_dark', n=4)
        b.box((s * 2.2, 7.75, 2.95), (.22, .85, .36), 'white', bevel=0, kind='owner')
        # weapons: bombs under the conformal tanks, two pylons under the wing
        for y in (-.9, 1.3):
            store(b, s * 2.35, y, -.9, 1.9, .2, 'olive_dark', fins=False)
            b.box((s * 2.3, y, -.68), (.14, .8, .24), 'grey_dark', bevel=0)
        b.box((s * 3.9, 1.3, -.02), (.12, 1.6, .34), 'grey', bevel=0)
        store(b, s * 3.9, .8, -.45, 4.4, .36, 'grey', fins=False, n=8)
        store(b, s * 5.0, 2.0, -.02, 2.9, .11, fins=False)
    mirrored(side)
    wing(b, [(1.2, -2.0, .28, 6.2, .34), (3.4, .1, .26, 4.5, .24), (6.5, 2.7, .2, 1.6, .09)], 'grey_dark')
    store(b, 0, .2, -1.05, 5.2, .40, 'grey', fins=False, n=10)
    b.box((0, .2, -.7), (.18, 1.6, .34), 'grey_dark', bevel=0)
    build('strike_fighter', [b], .037, soot=[((-1.28, 8, 0), 1.4), ((1.28, 8, 0), 1.4)])


# ------------------------------------------------------------------ stealth fighter: F-22, 18.9 m, faceted chines, diamond wings
def stealth_fighter():
    b = Part('stealth_fighter')
    b.hull([(-9.4, .02, .01, -.01, 1.4), (-7.6, .68, .46, -.34, 1.35), (-5.2, 1.12, .84, -.55, 1.5), (-3.0, 1.50, .82, -.66, 1.7),
            (0, 2.0, .66, -.64, 2.2), (3.6, 2.05, .54, -.55, 2.6), (6.0, 1.7, .42, -.42, 3)], 'grey_dark', n=20)
    canopy(b, [(-6.9, .06, .56, .03), (-6.0, .42, .66, .48), (-4.8, .56, .74, .62), (-3.4, .44, .76, .42), (-2.2, .08, .76, .06)], ())

    def side(s):
        # caret intake beside the cockpit
        b.hull([(-4.2, .42, .30, -.55, 6), (-1.0, .55, .36, -.66, 5), (2.0, .4, .3, -.55, 3)], 'grey_dark', x=s * 1.55, n=12)
        b.hull([(-4.26, .33, .20, -.45, 6), (-4.22, .33, .20, -.45, 6)], 'black', x=s * 1.55, n=12)
        # flat vectoring nozzle
        b.box((s * .80, 6.3, -.02), (1.2, 1.0, .62), 'steel_dark', bevel=.14)
        b.box((s * .80, 6.83, -.02), (.92, .03, .34), 'black', bevel=0)
        # tail boom, canted fin, stabilator
        b.hull([(3.8, .34, .34, -.3, 2.4), (7.0, .28, .2, -.18, 2.4), (8.0, .05, .08, -.06, 2)], 'grey_dark', x=s * 1.85, n=8)
        fin(b, [(.35, 2.9, 3.9, .2), (3.2, 5.9, 1.6, .08)], 'grey_dark', x=s * 1.9, cant=s * .5)
        b.box((s * 2.93, 6.5, 2.4), (.24, .95, .42), 'white', bevel=0, kind='owner', rot=Matrix.Rotation(s * .47, 3, 'Y'))
        b.foil([(s * 2.0, 5.0, 0, 3.6, .14), (s * 4.4, 7.2, 0, 1.6, .06), (s * 4.45, 8.2, 0, .5, .03)], 'grey_dark', n=4)
    mirrored(side)
    wing(b, [(1.7, -2.6, .05, 7.6, .36), (6.8, 2.2, .0, 1.7, .08)], 'grey_dark')
    # leading edge treatment a shade lighter
    wing(b, [(1.75, -2.66, .05, .5, .13), (6.82, 2.14, .0, .24, .05)], 'grey')
    b.rod((0, -9.35, 0), (0, -9.8, 0), .02, 'steel_dark', 4)
    build('stealth_fighter', [b], .037, soot=[((-.8, 7, 0), 1.2), ((.8, 7, 0), 1.2)])


# ------------------------------------------------------------------ jet bomber: B-47, 33 m, thin swept wing with podded engines
def jet_bomber():
    b = Part('jet_bomber')
    b.hull([(-16.5, .12, .1, -.1, 2), (-15.4, .75, .75, -.75, 2), (-13.0, 1.15, 1.25, -1.2, 2.2), (-9.0, 1.3, 1.45, -1.45, 2.4),
            (4.0, 1.25, 1.4, -1.45, 2.4), (10.0, .85, 1.2, -.75, 2.2), (16.0, .35, .85, .05, 2)], 'silver', n=18)
    canopy(b, [(-13.6, .1, 1.1, .05), (-12.6, .55, 1.25, .62), (-9.8, .6, 1.38, .66), (-8.4, .14, 1.42, .08)], (1, 2))
    b.turned([(-.6, .06), (-.35, .52), (.25, .62)], (0, -15.95, 0), 'glass', axis='y', n=10, kind='glass')   # glazed nose
    wing(b, [(1.0, -5.0, 1.25, 6.4, .7), (8.0, .2, .95, 4.2, .4), (17.5, 7.2, .55, 1.9, .16)], 'silver')
    wing(b, [(.7, 11.6, .9, 3.6, .24), (5.2, 15.4, 1.1, 1.5, .1)], 'silver')
    fin(b, [(1.0, 9.0, 6.0, .34), (2.4, 11.6, 4.0, .26), (6.6, 15.0, 2.0, .12)], 'silver')
    flash(b, 0, 15.9, 5.4, 1.1, .42)
    b.box((0, 15.95, 5.4), (.22, .9, .3), 'white', bevel=0, kind='owner')

    def side(s):
        # inner twin pod and outer single engine on their pylons
        for x, y, z, double in ((5.6, -4.2, -.55, True), (11.4, .9, -.35, False)):
            xs = (-.55, .55) if double else (0,)
            for dx in xs:
                cx = s * (x + dx)
                b.turned([(.12, .66), (.9, .74), (3.0, .70), (4.4, .46)], (cx, y, z), 'silver', axis='y', n=12)
                intake(b, cx, y, z, .66)
                nozzle(b, cx, y + 4.7, z, .42, 10)
            b.foil([(s * x, y + 1.4, z + .5, 2.6, .28), (s * x, y + 3.0, z + 1.55, 2.0, .2)], 'silver', up=(1, 0, 0), n=4)
        # external tank at mid span
        store(b, s * 8.6, 1.0, -.35, 6.0, .62, 'silver', fins=False, n=10)
        b.box((s * 8.6, 1.6, .45), (.18, 1.6, .9), 'silver', bevel=0)
    mirrored(side)
    b.rod((-.18, 16.0, .45), (-.18, 17.0, .45), .08, 'steel_dark', 6)            # tail guns
    b.rod((.18, 16.0, .45), (.18, 17.0, .45), .08, 'steel_dark', 6)
    b.box((0, -2.0, -1.45), (1.5, 6.5, .06), 'olive_dark', bevel=0)              # bomb bay doors
    build('jet_bomber', [b], .025, soot=[((-5.6, 1, -.55), 2.0), ((5.6, 1, -.55), 2.0), ((-11.4, 6, -.35), 1.6), ((11.4, 6, -.35), 1.6)],
          ao_dist=2.4)


# ------------------------------------------------------------------ stealth bomber: B-2 flying wing, 52 m span
def stealth_bomber():
    b = Part('stealth_bomber')
    # (x, leading edge, trailing edge, thickness): straight swept leading edge, saw-tooth trailing edge
    plan = [(0, -10.5, 10.5, 2.5), (2.6, -8.7, 8.0, 2.2), (5.6, -6.6, 5.6, 1.5), (8.6, -4.55, 9.0, 1.0), (13.0, -1.5, 5.4, .75),
            (17.6, 1.7, 8.8, .6), (26.0, 7.55, 9.7, .12)]
    for s in (-1, 1):
        b.foil([(s * x, le, 0, te - le, th) for x, le, te, th in plan], 'grey_dark', n=6)
    # the crew hump with four windows, the two engine humps with their intakes and exhaust slots
    b.hull([(-10.3, .1, .4, -.2, 2), (-8.0, 1.5, 1.7, 0, 1.8), (-4.0, 2.2, 2.1, 0, 2), (2.0, 1.4, 1.5, 0, 2), (7.0, .1, .7, 0, 2)],
           'grey_dark', n=14)
    mirrored(lambda s: (b.box((s * .55, -8.05, 1.55), (.9, .9, .06), 'glass', bevel=0, rot=Matrix.Rotation(.36, 3, 'X'), kind='glass'),
                        b.box((s * 1.45, -7.3, 1.42), (.6, .8, .06), 'glass', bevel=0,
                              rot=Matrix.Rotation(s * .5, 3, 'Y') @ Matrix.Rotation(.34, 3, 'X'), kind='glass'),
                        b.hull([(-5.6, 1.15, 1.40, .1, 3), (-3.6, 1.35, 1.72, .1, 2.6), (1.0, 1.2, 1.25, .1, 2.2), (4.4, .9, .55, .1, 2)],
                               'grey_dark', x=s * 4.3, n=14),
                        b.hull([(-5.66, .85, 1.24, .72, 5), (-5.62, .85, 1.24, .72, 5)], 'black', x=s * 4.3, n=12),
                        b.box((s * 4.4, 4.5, .58), (1.7, 1.6, .1), 'black', bevel=0),
                        # leading edge band and control surface seams
                        b.rod((s * .2, -10.42, 0), (s * 25.9, 7.62, 0), .09, 'black', 4),
                        b.box((s * 15.4, 3.9, .34), (2.6, .4, .05), 'white', bevel=0, kind='owner')))
    build('stealth_bomber', [b], .0175, soot=[((-4.4, 5.5, .6), 3.0), ((4.4, 5.5, .6), 3.0)], ao_dist=2.0)


# ------------------------------------------------------------------ heavy bomber: B-52, 56 m span, eight engines in four pods
def heavy_bomber():
    b = Part('heavy_bomber')
    b.hull([(-24.0, .25, .2, -.5, 2), (-22.6, 1.2, 1.0, -1.5, 2.4), (-19.0, 1.55, 1.9, -1.8, 3), (-12.0, 1.6, 2.0, -1.8, 4),
            (6.0, 1.55, 2.0, -1.8, 4), (16.0, .95, 1.75, -.7, 3), (23.0, .5, 1.5, .1, 2.4)], 'olive', n=18)
    # white-grey underside radome and the stepped cockpit windows
    b.turned([(-.7, .3), (-.3, 1.0), (.9, 1.2)], (0, -23.3, -.55), 'grey_dark', axis='y', n=12)
    canopy(b, [(-22.0, .3, .72, .1), (-21.0, .95, 1.1, .7), (-19.8, 1.0, 1.55, .55), (-18.9, .2, 1.85, .1)], (1, 2))
    wing(b, [(1.3, -10.0, 1.8, 11.0, 1.2), (11.0, -2.6, 1.6, 7.2, .7), (28.0, 10.6, 1.0, 2.6, .2)], 'olive')
    wing(b, [(.8, 16.0, 1.3, 6.0, .4), (9.0, 22.2, 1.4, 2.4, .14)], 'olive')
    fin(b, [(1.6, 12.5, 9.5, .55), (4.0, 17.0, 6.0, .4), (11.0, 21.4, 3.0, .18)], 'olive')
    flash(b, 0, 22.9, 9.2, 1.7, .7)
    b.box((0, 23.0, 9.2), (.34, 1.4, .5), 'white', bevel=0, kind='owner')

    def side(s):
        for x, y, z in ((9.6, -9.0, -.6), (17.6, -2.7, -.55)):
            for dx in (-.85, .85):
                cx = s * (x + dx)
                b.turned([(.12, .80), (1.3, .92), (4.2, .80), (5.6, .56)], (cx, y, z), 'olive', axis='y', n=10)
                intake(b, cx, y, z, .80, 10)
                nozzle(b, cx, y + 5.9, z, .52, 8)
            b.foil([(s * x, y + 2.2, z + .6, 3.6, .4), (s * x, y + 4.4, z + 2.0, 3.0, .3)], 'olive', up=(1, 0, 0), n=4)
        # external tank near the tip
        store(b, s * 23.0, 5.4, .1, 7.0, .65, 'olive', fins=False, n=8)
        b.box((s * 23.0, 6.6, .9), (.2, 1.8, .9), 'olive', bevel=0)
    mirrored(side)
    mirrored(lambda s: b.rod((s * .15, 23.0, .7), (s * .15, 24.3, .7), .1, 'steel_dark', 5))
    b.box((0, -3.0, -1.82), (1.9, 11.0, .06), 'black', bevel=0)
    for y in (-14.0, 7.5):
        b.box((0, y, -1.82), (1.7, 2.2, .06), 'grey_dark', bevel=0)
    build('heavy_bomber', [b], .0172, soot=[((s * x, y, z), 2.6) for s in (-1, 1) for x, y, z in ((9.6, -3, -.6), (17.6, 3.3, -.55))],
          ao_dist=3.0)


# ------------------------------------------------------------------ AWACS: E-3, a four-engine jet airliner with the rotating dome
def awacs():
    b = Part('awacs')
    b.hull([(-22.5, .2, .1, -.3, 2), (-21.2, 1.1, .95, -1.15, 2), (-18.5, 1.75, 1.8, -1.75, 2), (-13.0, 1.9, 2.1, -2.0, 2),
            (8.0, 1.9, 2.1, -2.0, 2), (15.0, 1.25, 1.9, -.9, 2), (22.0, .35, 1.6, .55, 2)], 'grey', n=20)
    b.turned([(-.9, .15), (-.5, .75), (.4, 1.05)], (0, -21.7, -.12), 'grey_dark', axis='y', n=12)                # nose radome
    mirrored(lambda s: (b.box((s * .48, -20.42, 1.33), (.85, .08, .6), 'glass', bevel=0, kind='glass',
                              rot=Matrix.Rotation(s * -.25, 3, 'Z') @ Matrix.Rotation(-.9, 3, 'X')),
                        b.box((s * 1.21, -19.9, 1.14), (.06, .8, .5), 'glass', bevel=0, kind='glass',
                              rot=Matrix.Rotation(s * -.3, 3, 'Z'))))
    wing(b, [(1.6, -7.5, -.9, 10.0, 1.0), (8.0, -2.3, -.55, 5.6, .55), (22.2, 8.4, .35, 2.2, .18)], 'grey')
    wing(b, [(.9, 15.5, 1.0, 5.5, .35), (7.6, 21.0, 1.45, 2.0, .12)], 'grey')
    fin(b, [(1.7, 12.8, 8.0, .5), (3.6, 16.2, 5.4, .36), (9.6, 21.0, 2.3, .16)], 'grey')
    flash(b, 0, 21.9, 8.3, 1.3, .55)
    b.box((0, 22.0, 8.3), (.3, 1.1, .4), 'white', bevel=0, kind='owner')
    mirrored(lambda s: [(b.turned([(.14, .86), (1.0, 1.02), (3.2, .9), (4.6, .55)], (s * x, y, z), 'white', axis='y', n=12),
                         intake(b, s * x, y, z, .86), nozzle(b, s * x, y + 4.9, z, .52, 10),
                         b.foil([(s * x, y + 1.6, z + .8, 3.0, .34), (s * x, y + 3.6, z + 1.55, 2.6, .26)], 'grey', up=(1, 0, 0), n=4))
                        for x, y, z in ((7.6, -5.9, -2.0), (13.6, -1.2, -1.45))])
    # the rotating dome on two struts: dark with a light band
    mirrored(lambda s: b.foil([(s * .85, 3.6, 1.7, 2.4, .32), (s * 1.5, 4.6, 4.3, 1.5, .24)], 'grey', up=(1, 0, 0), n=4))
    b.turned([(-.72, 1.2), (-.45, 4.4), (-.12, 4.85), (.12, 4.85), (.45, 4.4), (.72, 1.2)], (0, 5.3, 4.95), 'black', n=28)
    b.turned([(-.14, 4.87), (.14, 4.87)], (0, 5.3, 4.95), 'white', n=28)        # pale rim of the dome
    for y, z in ((-10.0, 2.1), (-4.0, 2.1), (12.0, 2.0)):
        b.foil([(0, y, z - .2, 1.2, .1), (0, y + .6, z + .8, .5, .06)], 'grey_dark', up=(1, 0, 0), n=4)
    build('awacs', [b], .0195, soot=[((s * x, y, z), 2.0) for s in (-1, 1) for x, y, z in ((7.6, -.6, -2.0), (13.6, 4.1, -1.45))],
          ao_dist=3.0)


build_all({'jet_fighter': jet_fighter, 'strike_fighter': strike_fighter, 'stealth_fighter': stealth_fighter,
           'jet_bomber': jet_bomber, 'stealth_bomber': stealth_bomber, 'heavy_bomber': heavy_bomber, 'awacs': awacs})
