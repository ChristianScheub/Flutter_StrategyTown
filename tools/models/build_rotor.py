"""Draft models of the helicopters. Run: python3 build_rotor.py -- <out dir> [name ...]

attack_helicopter follows the proportions of an AH-64 (in metres): narrow tandem fuselage with flat
glazing, nose sensor turret, chain gun under the belly, engines on the shoulders, stub wings with rocket
pods and missile racks, wheeled gear, four-blade main rotor with the radar drum on the mast, tail rotor
on the left of a swept fin, stabilator. The main rotor is the part 'propeller', the tail rotor
'propeller_2'."""
import math
from airkit import *          # imports bpy first
from mathutils import Vector, Matrix

S = .045          # tile units per metre (main rotor diameter 14.6 m -> 0.66)


def mirrored(fn):
    for s in (-1, 1):
        fn(s)


def canopy(p, st, frame=.045):
    """flat-glazed canopy: stations (y, half width at sill, sill z, half width at roof, roof z)"""
    rings = [[(-ws, y, zs), (-ws * .93, y, zs + (zr - zs) * .62), (-wr, y, zr), (wr, y, zr), (ws * .93, y, zs + (zr - zs) * .62),
              (ws, y, zs)] for y, ws, zs, wr, zr in st]
    p.loft(rings, 'glass', 'glass')
    for i in range(6):                                                    # long frame bars
        for a, b in zip(rings[:-1], rings[1:]):
            p.rod(a[i], b[i], frame, 'olive_dark', 3)
    for r in rings:                                                       # hoops
        for i in range(5):
            p.rod(r[i], r[i + 1], frame * 1.25, 'olive_dark', 3)


def attack():
    b = Part('attack_helicopter')
    # fuselage: nose, cockpit tub, transmission hump, tail boom
    b.hull([(-6.9, .22, -.05, -.55, 2.4), (-6.45, .46, .12, -.78, 3), (-5.4, .58, .12, -.92, 3.4), (-3.4, .64, .30, -1.0, 3.6),
            (-1.6, .72, .52, -1.0, 3.6), (0.4, .74, .66, -.92, 3.4), (1.9, .56, .62, -.62, 3), (3.0, .34, .52, -.26, 2.6),
            (5.6, .21, .46, -.02, 2.4), (8.0, .15, .46, .12, 2.2)], 'olive', n=16)
    # side equipment bays (the long sponsons beside the cockpit)
    mirrored(lambda s: b.hull([(-4.9, .05, -.45, -.75, 3), (-4.4, .26, -.3, -.92, 4), (-.8, .28, -.3, -.92, 4), (-.2, .06, -.45, -.75, 3)],
                              'olive', x=s * .66, n=8))
    # stepped tandem canopies (gunner in front, pilot behind and higher)
    canopy(b, [(-5.75, .30, .10, .14, .22), (-4.95, .48, .14, .30, .92), (-3.75, .52, .24, .32, 1.04)])
    canopy(b, [(-3.62, .50, .26, .30, 1.08), (-2.85, .54, .36, .34, 1.58), (-1.55, .56, .50, .34, 1.52)])
    b.hull([(-1.55, .52, 1.50, .45, 3), (-.9, .50, 1.36, .5, 3), (.9, .40, 1.18, .4, 2.6), (2.3, .22, .74, .3, 2.4)], 'olive', n=16)
    # nose sensor turret (TADS below, night sight above)
    b.turned([(-.34, .20), (-.26, .34), (.26, .34), (.34, .20)], (0, -7.05, -.34), 'olive_dark', axis='x')
    mirrored(lambda s: b.turned([(0, .17), (.07, .15)], (s * .19, -7.40, -.34), 'sensor', axis='y', n=8, kind='glass'))
    b.turned([(-.16, .14), (-.08, .22), (.16, .22), (.22, .12)], (0, -6.85, .14), 'olive_dark', n=10)
    b.box((0, -7.04, .16), (.26, .10, .16), 'sensor', bevel=.03, kind='glass')
    # chain gun on its mount under the gunner
    b.turned([(-.28, .16), (-.18, .26), (.08, .26)], (0, -3.9, -1.05), 'olive_dark', n=14)
    b.hull([(-4.45, .2, -.86, -1.02, 3), (-4.15, .36, -.86, -1.12, 3), (-3.6, .36, -.86, -1.12, 3), (-3.3, .2, -.86, -1.0, 3)], 'olive_dark', n=10)
    mirrored(lambda s: b.rod((s * .24, -3.9, -1.0), (s * .12, -3.9, -1.42), .06, 'steel_dark', 8))
    b.box((0, -3.95, -1.46), (.22, .95, .24), 'steel_dark', bevel=.05)
    b.rod((0, -4.4, -1.46), (0, -6.0, -1.52), .065, 'black')
    b.rod((0, -5.95, -1.518), (0, -6.25, -1.53), .095, 'black')

    # engines on the shoulders: intake, cowling, upturned exhaust
    def engine(s):
        x = s * 1.08
        b.hull([(-1.35, .34, .92, .24, 3), (-1.0, .42, 1.02, .14, 3.4), (.55, .44, 1.04, .14, 3.4), (1.25, .34, .98, .28, 3)],
               'olive', x=x, n=10)
        b.turned([(-.14, .27), (0, .31), (.06, .25)], (x, -1.38, .58), 'metal', axis='y', n=8)
        b.turned([(0, .22), (.02, .05)], (x, -1.47, .58), 'black', axis='y', n=8)
        b.box((x + s * .16, 1.55, .72), (.46, .78, .50), 'steel_dark', bevel=.14, rot=Matrix.Rotation(.18, 3, 'X'))
        b.box((x + s * .16, 1.96, .81), (.30, .04, .34), 'black', bevel=0, rot=Matrix.Rotation(.18, 3, 'X'))
        b.box((s * .72, -.2, .55), (.34, 1.5, .34), 'olive_dark', bevel=.1)
    mirrored(engine)

    # stub wings with pylons, rocket pod and four missiles
    def wing(s):
        b.foil([(s * .6, -.75, -.10, 1.35, .20), (s * 2.65, -.45, -.30, .95, .12)], 'olive')
        for x, z in ((1.45, -.20), (2.3, -.27)):
            b.box((s * x, -.05, z - .2), (.12, .75, .24), 'olive_dark', bevel=0)
        # 19-tube rocket pod on the inner pylon
        b.turned([(-1.0, .24), (-.9, .31), (.8, .31), (1.0, .20)], (s * 1.45, -.15, -.78), 'olive_dark', axis='y')
        b.turned([(0, .25), (.02, .14)], (s * 1.45, -1.19, -.78), 'black', axis='y')
        # missile rack outboard
        b.box((s * 2.3, -.1, -.66), (.46, .7, .1), 'steel_dark', bevel=0)
        for dx in (-.2, .2):
            for z in (-.82, -1.10):
                x = s * 2.3 + dx
                b.rod((x, -.95, z), (x, .65, z), .095, 'olive_dark')
                b.turned([(-.14, .03), (0, .095)], (x, -.95, z), 'sensor', axis='y', n=5, kind='glass')
                for a in (z > -.9,):              # one tail fin plate per missile, crossed over the pair
                    b.box((x, .50, z), (.34, .22, .018), 'steel_dark', bevel=0,
                          rot=Matrix.Rotation(math.pi / 4 + a * math.pi / 2, 3, 'Y'))
            b.box((s * 2.3 + dx, -.1, -.96), (.04, .5, .24), 'steel_dark', bevel=0)
    mirrored(wing)

    # main gear: braced struts and wheels; tail wheel
    def gear(s):
        b.rod((s * .62, -2.9, -.75), (s * 1.02, -3.25, -1.72), .085, 'olive_dark')
        b.rod((s * .66, -1.9, -.85), (s * 1.02, -3.20, -1.68), .06, 'olive_dark')
        b.turned([(-.14, .22), (-.11, .33), (.11, .33), (.14, .22)], (s * 1.13, -3.28, -1.78), 'rubber', axis='x', n=8)
        b.turned([(-.155, .13), (.155, .13)], (s * 1.13, -3.28, -1.78), 'steel_dark', axis='x', n=6)
    mirrored(gear)
    b.rod((0, 6.6, .08), (0, 7.05, -.55), .06, 'olive_dark')
    b.turned([(-.09, .14), (-.06, .22), (.06, .22), (.09, .14)], (0, 7.08, -.62), 'rubber', axis='x', n=8)

    # swept fin, stabilator, tail rotor gearbox
    fin = lambda st: b.loft([[(x, yl, z), (x + th, yl + c * .3, z), (x + th * .5, yl + c * .75, z), (x, yl + c, z),
                              (x - th * .5, yl + c * .75, z), (x - th, yl + c * .3, z)] for x, yl, z, c, th in st], 'olive')
    fin([(0, 6.7, .30, 1.75, .12), (0, 7.55, 1.35, 1.25, .10), (0, 8.35, 2.35, .95, .07)])
    b.foil([(-1.7, 8.05, .16, .75, .08), (0, 7.75, .20, 1.05, .12), (1.7, 8.05, .16, .75, .08)], 'olive')
    b.turned([(-.05, .26), (.22, .20)], (.08, 8.45, 1.45), 'olive_dark', axis='x', n=12)
    # ventral fairing under the boom end
    b.hull([(6.4, .08, .2, -.05, 2.4), (7.2, .11, .25, -.32, 2.4), (8.1, .06, .3, .1, 2.2)], 'olive', n=12)

    # mast, swashplate, pitch links and the radar drum
    b.turned([(.9, .42), (1.55, .32), (1.7, .2)], (0, 0, 0), 'olive_dark', n=10)
    b.rod((0, 0, 1.6), (0, 0, 2.55), .14, 'metal', 12)
    b.turned([(-.05, .34), (.05, .34)], (0, 0, 1.92), 'steel_dark', n=14)
    for i in range(4):
        a = i * math.pi / 2 + .5
        b.rod((.3 * math.cos(a), .3 * math.sin(a), 1.92), (.34 * math.cos(a), .34 * math.sin(a), 2.45), .035, 'steel_dark', 6)
    b.rod((0, 0, 2.55), (0, 0, 2.95), .09, 'steel_dark')
    b.turned([(-.30, .28), (-.20, .68), (0, .80), (.20, .68), (.33, .30), (.36, .02)], (0, 0, 3.22), 'olive_dark', n=12)

    # fittings: blade antennas, wire cutters, exhaust shields, steps
    for y, z in ((2.6, .72), (4.4, .66)):
        b.foil([(0, y, z - .2, .42, .04), (0, y + .2, z + .14, .2, .03)], 'olive_dark', up=(1, 0, 0), n=4)
    b.rod((0, -6.15, .22), (0, -6.45, .55), .03, 'steel_dark', 6)
    b.rod((0, -1.55, 1.52), (0, -1.75, 1.92), .03, 'steel_dark', 6)
    mirrored(lambda s: b.box((s * .745, .9, -.05), (.03, .6, .5), 'olive_dark', bevel=0))
    # owner colour: one narrow band round the tail boom and a small flash on the fin
    b.hull([(5.12, .234, .494, -.08, 2.4), (5.34, .229, .491, -.065, 2.4)], 'white', kind='owner', n=14, cap0=False, cap1=False)

    main, rm = rotor('propeller', (0, 0, 2.50), 7.3, 4, .60, phase=math.radians(38), droop=.035)
    tail, rt = rotor('propeller_2', (.42, 8.45, 1.45), 1.4, 4, .26, axis='side', phase=math.radians(20), droop=0)
    build('attack_helicopter', [b, main, tail], S, soot=[((-1.25, 2.1, .85), 1.3), ((1.25, 2.1, .85), 1.3)],
          rotations={'propeller': rm, 'propeller_2': rt})


def wheel(b, x, y, z, r=.33):
    b.turned([(-.14, r * .66), (-.10, r), (.10, r), (.14, r * .66)], (x, y, z), 'rubber', axis='x', n=8)
    b.turned([(-.155, r * .4), (.155, r * .4)], (x, y, z), 'steel_dark', axis='x', n=6)


def glazing(b, st, bars=(0, 1, 2, 3, 4, 5, 6), frame=.05, paint='olive_dark'):
    """framed flat glazing: stations (y, [(x, z), ...] the same number of points from left to right)"""
    rings = [[(x, y, z) for x, z in pts] for y, pts in st]
    for ra, rb in zip(rings[:-1], rings[1:]):
        vs = [[b.bm.verts.new(p) for p in r] for r in (ra, rb)]
        for i in range(len(ra) - 1):
            b.face([vs[0][i], vs[0][i + 1], vs[1][i + 1], vs[1][i]], 'glass', 'glass')
        for i in bars:
            if i < len(ra):
                b.rod(ra[i], rb[i], frame, paint, 3)
    for r in rings:
        for i in range(len(r) - 1):
            b.rod(r[i], r[i + 1], frame * 1.2, paint, 3)


# ------------------------------------------------------------------ transport helicopter (CH-47 Chinook): 18.3 m rotors in tandem
def transport():
    b = Part('transport_helicopter')
    b.hull([(-7.7, .45, .05, -.85, 2.6), (-7.3, 1.05, .55, -1.25, 3.2), (-6.0, 1.55, 1.05, -1.4, 3.8), (-4.0, 1.7, 1.2, -1.4, 4.4),
            (3.6, 1.7, 1.2, -1.4, 4.4), (5.0, 1.55, 1.2, -1.0, 3.8), (6.6, 1.15, 1.15, -.25, 3.2), (7.6, .5, 1.05, .35, 2.6)],
           'olive', n=18)
    # cockpit: the framed glass nose with chin windows
    glazing(b, [(-7.74, [(-.55, -.05), (-.3, .12), (0, .14), (.3, .12), (.55, -.05)]),
                (-7.0, [(-1.22, .25), (-.7, .86), (0, .96), (.7, .86), (1.22, .25)]),
                (-6.35, [(-1.50, .40), (-.9, 1.09), (0, 1.17), (.9, 1.09), (1.50, .40)])], frame=.06)
    mirrored(lambda s: glazing(b, [(-7.55, [(s * .55, -.92), (s * .88, -.62)]), (-6.95, [(s * .95, -1.30), (s * 1.42, -.80)])],
                               frame=.04))
    b.turned([(-.1, .16), (.1, .16), (.22, .05)], (0, -7.72, -.55), 'sensor', axis='z', kind='glass')
    # forward pylon (low) and aft pylon (tall) with the rotor shafts
    b.hull([(-7.0, .2, 1.3, .9, 2.6), (-6.2, .62, 1.95, .95, 3), (-4.9, .55, 1.9, 1.0, 3), (-3.6, .25, 1.35, 1.0, 2.6)], 'olive', n=12)
    b.hull([(3.2, .2, 1.5, 1.0, 2.6), (4.6, .55, 2.9, .9, 3), (6.4, .60, 3.05, .7, 3), (7.55, .25, 2.5, 1.0, 2.6)], 'olive', n=12)
    # the dorsal drive shaft tunnel
    b.hull([(-4.2, .3, 1.42, 1.0, 3), (-3.8, .36, 1.5, 1.0, 3), (3.4, .36, 1.5, 1.0, 3), (3.9, .25, 1.6, 1.0, 3)], 'olive_dark', n=10)
    b.turned([(1.8, .42), (2.25, .25)], (0, -5.5, 0), 'olive_dark', n=10)
    b.turned([(2.9, .42), (3.35, .25)], (0, 5.7, 0), 'olive_dark', n=10)
    b.rod((0, -5.5, 2.2), (0, -5.5, 2.5), .15, 'metal', 8)
    b.rod((0, 5.7, 3.3), (0, 5.7, 3.72), .15, 'metal', 8)

    def side(s):
        # engine pods on the aft pylon: intake screen, cowling, exhaust
        x = s * 1.65
        b.turned([(-1.3, .30), (-1.1, .52), (.6, .52), (1.25, .36)], (x, 5.1, 1.35), 'olive_dark', axis='y')
        b.turned([(-.12, .24), (0, .34)], (x, 3.72, 1.35), 'black', axis='y', n=8)
        b.turned([(0, .34), (.35, .30), (.36, .2)], (x, 6.35, 1.35), 'steel_dark', axis='y')
        b.box((s * 1.2, 5.0, 1.2), (.7, 1.0, .18), 'olive_dark', bevel=0)
        # long fuel sponsons
        b.hull([(-4.3, .08, -.75, -1.15, 3), (-3.7, .42, -.55, -1.42, 4), (3.1, .42, -.55, -1.42, 4), (3.7, .08, -.75, -1.15, 3)],
               'olive', x=s * 1.78, n=10)
        # round windows and the crew door
        for y in (-3.6, -2.4, -1.2, 0.0, 1.2, 2.4):
            b.turned([(0, .25), (.05, .22)] if s > 0 else [(-.05, .22), (0, .25)], (s * 1.68, y, .3), 'glass', axis='x', n=8, kind='glass')
        b.box((s * 1.69, -5.1, -.2), (.05, .9, 1.55), 'olive_dark', bevel=0)
        b.box((s * 1.715, -5.1, .25), (.03, .55, .45), 'glass', bevel=0, kind='glass')
        # four-point gear
        for y, x0 in ((-4.6, 1.55), (3.9, 1.75)):
            b.rod((s * 1.35, y, -1.2), (s * x0, y, -2.05), .12, 'olive_dark', 6)
            wheel(b, s * x0, y, -2.1, .42)
    mirrored(side)
    # loading ramp seam, antennas, hoist
    b.box((0, 6.9, -.02), (1.9, .06, .9), 'olive_dark', bevel=0, rot=Matrix.Rotation(-.95, 3, 'X'))
    b.foil([(0, 1.6, 1.45, .5, .05), (0, 1.9, 1.95, .22, .03)], 'olive_dark', up=(1, 0, 0), n=4)
    b.rod((1.75, -5.0, .95), (2.0, -4.6, .95), .07, 'steel_dark', 6)
    b.rod((-.5, -7.3, .5), (-.55, -7.95, .6), .03, 'steel_dark', 4)
    # owner colour: one narrow band on the aft pylon
    b.hull([(5.55, .612, 2.99, .79, 3), (5.80, .617, 3.01, .77, 3)], 'white', kind='owner', n=12, cap0=False, cap1=False)

    front, rf = rotor('propeller', (0, -5.5, 2.45), 9.15, 3, .74, phase=math.radians(12), droop=.03)
    rear, rr = rotor('propeller_2', (0, 5.7, 3.68), 9.15, 3, .74, phase=math.radians(72), droop=.03)
    build('transport_helicopter', [b, front, rear], .033, soot=[((-1.65, 6.7, 1.35), 1.5), ((1.65, 6.7, 1.35), 1.5)],
          rotations={'propeller': rf, 'propeller_2': rr}, ao_dist=1.6)


# ------------------------------------------------------------------ ASW helicopter (SH-60 Seahawk), navy low-visibility grey
def asw():
    b = Part('asw_helicopter')
    b.hull([(-6.5, .25, -.25, -.75, 2.4), (-6.1, .68, .1, -1.0, 2.8), (-5.0, 1.05, .55, -1.12, 3), (-3.2, 1.18, .80, -1.15, 3.6),
            (1.2, 1.18, .80, -1.15, 3.6), (2.6, .8, .72, -.75, 3), (3.8, .42, .66, -.2, 2.6), (7.4, .24, .68, .18, 2.4),
            (8.3, .18, .66, .24, 2.2)], 'navy_grey', n=16)
    # cockpit glazing
    glazing(b, [(-6.15, [(-.62, .04), (-.34, .2), (0, .22), (.34, .2), (.62, .04)]),
                (-5.1, [(-1.0, .25), (-.62, .82), (0, .92), (.62, .82), (1.0, .25)]),
                (-4.2, [(-1.14, .34), (-.72, 1.0), (0, 1.08), (.72, 1.0), (1.14, .34)])], frame=.055, paint='grey_dark')
    # engine deck and two engines with intakes and side exhausts
    b.hull([(-3.3, .35, 1.2, .7, 3), (-2.4, .85, 1.55, .7, 3.4), (.9, .8, 1.5, .7, 3.4), (2.6, .3, 1.0, .6, 2.6)], 'navy_grey', n=12)

    def side(s):
        b.turned([(-1.3, .30), (-1.0, .42), (.9, .42), (1.4, .26)], (s * .68, -1.0, 1.28), 'navy_grey', axis='y')
        b.turned([(-.08, .2), (0, .28)], (s * .68, -2.34, 1.28), 'black', axis='y', n=8)
        b.box((s * 1.02, .42, 1.26), (.34, .6, .34), 'steel_dark', bevel=.08, rot=Matrix.Rotation(-s * .35, 3, 'Z'))
        # sliding cabin door with window, cockpit door seam
        b.box((s * 1.175, -1.35, -.15), (.04, 1.7, 1.35), 'grey_dark', bevel=0)
        b.box((s * 1.2, -1.45, .18), (.03, .75, .5), 'glass', bevel=0, kind='glass')
        b.box((s * 1.13, -3.95, .28), (.04, .65, .5), 'glass', bevel=0, kind='glass')
        # stub pylon with a lightweight torpedo
        b.foil([(s * 1.0, -1.0, .05, .9, .16), (s * 2.15, -.85, -.02, .65, .1)], 'navy_grey', n=4)
        b.box((s * 1.9, -.55, -.2), (.12, .55, .26), 'steel_dark', bevel=0)
        b.turned([(-1.4, .1), (-1.18, .25), (1.05, .25), (1.3, .1)], (s * 1.9, -.5, -.55), 'steel_dark', axis='y')
        b.turned([(-.06, .26), (.06, .26)], (s * 1.9, -1.42, -.55), 'tan', axis='y')
        b.box((s * 1.9, .7, -.5), (.46, .26, .025), 'steel_dark', bevel=0)
        b.box((s * 1.9, .7, -.5), (.025, .26, .46), 'steel_dark', bevel=0)
        # main gear forward
        b.rod((s * .95, -3.3, -.8), (s * 1.45, -3.35, -1.62), .13, 'grey_dark', 6)
        b.rod((s * .95, -2.4, -.9), (s * 1.42, -3.3, -1.55), .08, 'grey_dark', 6)
        wheel(b, s * 1.55, -3.38, -1.68, .42)
    mirrored(side)
    # search radome under the nose, electro-optical turret
    b.turned([(-.40, .28), (-.30, .62), (-.05, .66), (.1, .5)], (0, -4.2, -1.2), 'white', n=14)
    b.turned([(-.2, .06), (-.12, .2), (.12, .2)], (0, -6.15, -1.05), 'grey_dark', n=8)
    b.turned([(-.05, .1), (0, .1)], (0, -6.34, -1.1), 'sensor', axis='y', n=8, kind='glass')
    # sonobuoy launcher on the left side: a grid of tube mouths
    b.box((-1.16, .45, -.3), (.08, 1.35, .9), 'grey_dark', bevel=0)
    for i in range(5):
        for j in range(3):
            b.turned([(-.03, .085), (0, .085)], (-1.205, -.05 + i * .25, -.56 + j * .26), 'black', axis='x', n=5)
    # dipping sonar stowed under the belly, hoist above the door
    b.turned([(-.28, .1), (-.2, .24), (.06, .24)], (0, -.3, -1.22), 'steel_dark', n=10)
    b.rod((1.1, -2.3, .7), (1.55, -2.0, .78), .1, 'grey_dark', 6)
    # tail wheel on a strut under the boom
    b.rod((0, 3.4, -.3), (0, 3.6, -1.6), .11, 'grey_dark', 6)
    wheel(b, 0, 3.62, -1.66, .3)
    # swept tail pylon, stabilator
    fin = lambda st: b.loft([[(x, yl, z), (x + th, yl + c * .3, z), (x + th * .5, yl + c * .75, z), (x, yl + c, z),
                              (x - th * .5, yl + c * .75, z), (x - th, yl + c * .3, z)] for x, yl, z, c, th in st], 'navy_grey')
    fin([(0, 6.9, .5, 1.7, .16), (0, 7.8, 1.6, 1.15, .13), (0, 8.45, 2.45, .85, .08)])
    b.foil([(-2.1, 7.75, .5, .75, .08), (0, 7.45, .55, 1.15, .13), (2.1, 7.75, .5, .75, .08)], 'navy_grey', n=4)
    b.turned([(-.25, .2), (.05, .26)], (-.1, 8.5, 2.05), 'grey_dark', axis='x')
    # mast and hub fairing
    b.turned([(1.45, .5), (1.85, .3)], (0, -.9, 0), 'grey_dark', n=10)
    b.rod((0, -.9, 1.8), (0, -.9, 2.45), .15, 'metal', 8)
    b.turned([(-.05, .34), (.05, .34)], (0, -.9, 2.05), 'steel_dark')
    for y, z in ((3.0, .98), (5.3, .9)):
        b.foil([(0, y, z - .25, .45, .05), (0, y + .2, z + .2, .2, .03)], 'grey_dark', up=(1, 0, 0), n=4)
    # owner colour: one narrow band round the tail boom
    b.hull([(5.6, .333, .679, .0, 2.5), (5.85, .32, .679, .02, 2.5)], 'white', kind='owner', n=14, cap0=False, cap1=False)

    main, rm = rotor('propeller', (0, -.9, 2.5), 8.18, 4, .62, phase=math.radians(40), droop=.03)
    tail, rt = rotor('propeller_2', (-.45, 8.5, 2.05), 1.65, 4, .28, axis='side', phase=math.radians(30), droop=0)
    build('asw_helicopter', [b, main, tail], .038, soot=[((-1.1, .9, 1.3), 1.2), ((1.1, .9, 1.3), 1.2)],
          rotations={'propeller': rm, 'propeller_2': rt})


build_all({'attack_helicopter': attack, 'transport_helicopter': transport, 'asw_helicopter': asw})
