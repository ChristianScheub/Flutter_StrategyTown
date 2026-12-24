"""The economy buildings of the realistic map in the eras of the game (see build_eras.py for the eras and the shared
parts). Run: python3 build_eras_economy.py -- <out dir> [model id ...]. Writes `manifest_eras_economy.json`."""
import math, random
from build_eras import *

GROUND = {1: 'dirt', 3: 'cobble', 4: 'cobble', 5: 'concrete_dark', 6: 'composite_d'}


def ground(M, m, w=.9, d=.86):
    B(M, 0, 0, 0, w, d, .012, m)


def rock(M, x, y, z, r, seed, m='econ_rock', sz=.9):
    """a jagged boulder"""
    bm = M.bm
    rnd = random.Random(seed)
    seg, rows = 9, 5
    rings = []
    for k in range(1, rows):
        a = -math.pi / 2 + math.pi * k / rows
        rings.append([bm.verts.new((x + r * math.cos(a) * math.cos(2 * math.pi * i / seg) * rnd.uniform(.78, 1.18),
                                    y + r * math.cos(a) * math.sin(2 * math.pi * i / seg) * rnd.uniform(.78, 1.1),
                                    max(0.0, z + r * sz * math.sin(a) * rnd.uniform(.85, 1.12)))) for i in range(seg)])
    top = bm.verts.new((x, y, z + r * sz)); bottom = bm.verts.new((x, y, max(0.0, z - r * sz)))
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        faces += [bm.faces.new([a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]]) for i in range(seg)]
    faces += [bm.faces.new([rings[-1][i], rings[-1][(i + 1) % seg], top]) for i in range(seg)]
    faces += [bm.faces.new([rings[0][(i + 1) % seg], rings[0][i], bottom]) for i in range(seg)]
    tag(M, faces, M_(m))


def log(M, x, y, z, length, r=.022, along_x=True, m='wood'):
    bm = M.bm
    ax = (1, 0) if along_x else (0, 1)
    side = (0, 1) if along_x else (1, 0)
    ring = lambda s: [bm.verts.new((x + ax[0] * s + side[0] * r * math.cos(math.pi / 3 * i),
                                    y + ax[1] * s + side[1] * r * math.cos(math.pi / 3 * i),
                                    z + r + r * math.sin(math.pi / 3 * i))) for i in range(6)]
    a, b = ring(-length / 2), ring(length / 2)
    tag(M, [bm.faces.new([a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i]]) for i in range(6)], M_(m))
    tag(M, [bm.faces.new(a[::-1]), bm.faces.new(b)], M_('econ_planks'))


def log_pile(M, x, y, length=.2, along_x=True, rows=3, z=.012):
    r = .022
    for row in range(rows):
        for i in range(rows - row):
            off = (i - (rows - row - 1) / 2) * r * 2
            log(M, x + (0 if along_x else off), y + (off if along_x else 0), z + row * r * 1.7, length, r, along_x)


def barrel(M, x, y, z=.012):
    cyl(M, (x, y, z), .026, .065, M_('wood'), 8)
    cyl(M, (x, y, z + .045), .028, .006, M_('iron'), 8)


def wheel(M, x, y, z, r, m='wood', spokes=6, w=.02):
    """a wheel in the plane of the front (axle along y): rim pieces and spokes"""
    for i in range(spokes * 2):
        a = math.pi * i / spokes
        strut(M, (x + r * math.cos(a), y, z + r * math.sin(a)),
              (x + r * math.cos(a + math.pi / spokes), y, z + r * math.sin(a + math.pi / spokes)), .008 if r < .08 else .012, m)
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        strut(M, (x, y, z), (x + r * math.cos(a), y, z + r * math.sin(a)), .006, m)
    tube_y(M, x, y, z, .018, w, 'iron')


def strut(M, p0, p1, r, m, seg=5):
    """a straight round bar between two points"""
    bm = M.bm
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    u = d.cross(Vector((0, 1, 0)) if abs(d.y) < .9 else Vector((1, 0, 0))).normalized()
    v = d.cross(u)
    ring = lambda c: [bm.verts.new(c + (u * math.cos(2 * math.pi * i / seg) + v * math.sin(2 * math.pi * i / seg)) * r)
                      for i in range(seg)]
    a, b = ring(p0), ring(p1)
    faces = [bm.faces.new([a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]]) for i in range(seg)]
    faces += [bm.faces.new(a[::-1]), bm.faces.new(b)]
    tag(M, faces, M_(m))


def headframe(M, x, y, h, m, r=.01):
    """a winding tower over a shaft with its wheel on top"""
    for sx in (-1, 1):
        for sy in (-1, 1):
            strut(M, (x + sx * .08, y + sy * .06, 0), (x + sx * .035, y + sy * .03, h), r, m)
    for z in (h * .4, h * .75):
        k = .08 - .045 * z / h
        for sy in (-1, 1):
            strut(M, (x - k, y + sy * k * .75, z), (x + k, y + sy * k * .75, z), r * .7, m)
    B(M, x, y, h, .11, .09, .016, m)
    wheel(M, x, y, h + .055, .045, 'iron', spokes=4)


def water(M, x, y, w, d):
    B(M, x, y, 0, w, d, .02, 'stone_dark', bevel=0)
    B(M, x, y, .02, w - .03, d - .03, .004, 'water', bevel=0)


def waterwheel(M, x, y, r, m='wood'):
    """an undershot wheel standing in a channel along y, axle along x"""
    n = 10
    for side in (-.028, .028):
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            strut(M, (x + side, y + r * math.cos(a), r * .9 + r * math.sin(a)), (x + side, y + r * math.cos(b), r * .9 + r * math.sin(b)), .008, m)
            if i % 2 == 0:
                strut(M, (x + side, y, r * .9), (x + side, y + r * math.cos(a), r * .9 + r * math.sin(a)), .006, m)
    for i in range(n):
        a = 2 * math.pi * i / n
        B(M, x, y + r * math.cos(a), r * .9 + r * math.sin(a) - .007, .07, .014, .014, m, bevel=0)
    strut(M, (x - .07, y, r * .9), (x + .07, y, r * .9), .014, 'iron')


def truck(M, x, y, m, length=.2):
    vehicle(M, x, y, m, length)


def solar_hall(M, x, y, w, d, h, strip_z=.05):
    """the plain hall of the digital era: composite, a band of glass, a pitched solar roof and a line of light"""
    B(M, x, y, .012, w, d, h, 'composite')
    band(M, x, y, w, d, .012 + strip_z, .045, 'glass_blue', out=.003)
    band(M, x, y, w, d, .012 + h - .03, .007, 'light', out=.004)
    solid(M, x, y, .012 + h, w + .02, d + .02, w + .02, .02, .08, 'solar', top='composite', shift=(0, (d + .02) / 2 - .012))


def chimney_stack(M, x, y, h, m='brick_dk'):
    solid(M, x, y, 0, .08, .08, .055, .055, h, m)
    B(M, x, y, h, .07, .07, .022, 'stone_dark', bevel=0)


# ------------------------------------------------------------------ mine
def build_mine(e, M):
    for x, y, r, s in ((-.22, .18, .2, 1), (.04, .22, .23, 2), (.27, .17, .18, 3), (-.36, .06, .1, 4), (.38, .05, .08, 5)):
        rock(M, x, y, r * .6, r, 100 + s)
    B(M, 0, -.035, 0, .13, .03, .16, 'shadow', bevel=0)
    frame = {1: 'wood', 3: 'wood', 4: 'brick', 5: 'concrete', 6: 'composite'}[e]
    for x in (-.085, .085):
        B(M, x, -.055, 0, .04, .05, .18, frame)
    B(M, 0, -.055, .18, .22, .06, .04, frame)
    if e == 1:
        for x in (-.02, .02):
            strut(M, (x, -.05, .012), (x, -.3, .012), .006, 'wood')
        B(M, -.28, -.2, 0, .2, .17, .11, 'ant_mud')
        gable(M, -.28, -.2, .11, .2, .17, .065, 'terracotta', 'ant_mud')
        on_face(M, -.28, -.2, .2, .17, '-y', 0, 0, .06, .08, 'dark')
        for x, y in ((.16, -.19), (.23, -.23), (.2, -.14)):
            cyl(M, (x, y, 0), .03, .045, M_('ant_mud'), 8)
            rock(M, x, y, .052, .022, int(x * 100), 'stone_dark')
        for x in (.31, .37):
            B(M, x, -.33, 0, .016, .016, .12, 'wood', bevel=0)
        B(M, .34, -.33, .11, .11, .016, .016, 'wood', bevel=0)
    elif e == 3:
        for x in (-.025, .025):
            strut(M, (x, -.05, .012), (x, -.36, .012), .006, 'iron')
        B(M, 0, -.2, .025, .08, .09, .05, 'wood')
        rock(M, 0, -.2, .09, .035, 7, 'stone_dark')
        B(M, -.29, -.19, 0, .2, .2, .14, 'render')
        hip(M, -.29, -.19, .14, .2, .2, .1, 'roof_slate')
        on_face(M, -.29, -.19, .2, .2, '-y', 0, 0, .06, .09, 'wood')
        # a treadwheel hoist
        for x in (.2, .36):
            strut(M, (x, -.2, 0), (.28, -.2, .26), .014, 'wood')
        wheel(M, .28, -.23, .13, .09, 'wood')
        strut(M, (.28, -.2, .26), (.12, -.14, .3), .012, 'wood')
    elif e == 4:
        for x in (-.025, .025):
            strut(M, (x, -.05, .012), (x, -.4, .012), .006, 'iron')
        for y in (-.18, -.3):
            B(M, 0, y, .025, .085, .09, .05, 'iron')
            rock(M, 0, y, .085, .032, int(-y * 100), 'dark')
        headframe(M, -.29, -.06, .42, 'iron')
        B(M, .29, -.17, 0, .24, .2, .19, 'brick')
        gable(M, .29, -.17, .19, .24, .2, .09, 'roof_slate', 'brick')
        windows(M, .29, -.17, .24, .2, .07, 3, .032, .065, frame='stone_light', faces=('-y',))
        chimney_stack(M, .4, .0, .5)
    elif e == 5:
        headframe(M, -.27, -.08, .54, 'steel', .012)
        B(M, .27, -.16, 0, .3, .24, .15, 'sheet')
        solid(M, .27, -.16, .15, .32, .26, .32, .01, .06, 'sheet')
        on_face(M, .27, -.16, .3, .24, '-y', -.04, 0, .11, .11, 'dark')
        windows(M, .27, -.16, .3, .24, .09, 2, .04, .03, faces=('+x',))
        solid(M, .0, -.2, .02, .07, .28, .07, .03, .03, 'dark', shift=(0, -.1))
        strut(M, (-.2, -.06, .26), (.16, -.1, .17), .022, 'sheet')
        truck(M, -.16, -.34, 'hazard', .2)
        for x, y in ((.1, -.36), (.17, -.37), (.135, -.33)):
            rock(M, x, y, .03, .045, int(x * 90), 'stone_dark', sz=.7)
    else:
        headframe(M, -.28, -.07, .58, 'composite', .013)
        cyl(M, (-.28, -.07, .66), .03, .02, M_('light'), 8)
        solar_hall(M, .28, -.15, .3, .24, .19)
        on_face(M, .28, -.15, .3, .24, '-y', -.05, .012, .1, .1, 'dark', out=.008)
        strut(M, (-.2, -.06, .3), (.15, -.09, .2), .028, 'composite_d')
        truck(M, -.16, -.33, 'composite', .22)
        B(M, -.16, -.33, .095, .06, .05, .012, 'light', bevel=0)
        for x, y in ((.09, -.35), (.16, -.37), (.125, -.32)):
            rock(M, x, y, .03, .045, int(x * 90), 'stone_dark', sz=.7)
        cyl(M, (.42, -.34, 0), .03, .09, M_('composite_d'), 8)
        ball(M, .42, -.34, .09, .035, 'composite')


# ------------------------------------------------------------------ lumber camp
def build_lumber(e, M):
    if e == 1:
        B(M, -.13, .14, 0, .34, .26, .15, 'econ_planks')
        gable(M, -.13, .14, .15, .34, .26, .11, 'econ_thatch', 'econ_planks', over=.045)
        on_face(M, -.13, .14, .34, .26, '-y', 0, 0, .09, .11, 'dark')
        log_pile(M, .25, .1, .24, along_x=False)
        for x in (-.02, .14):
            strut(M, (x, -.3, 0), (x + .06, -.2, .09), .009, 'wood')
            strut(M, (x + .06, -.3, 0), (x, -.2, .09), .009, 'wood')
        log(M, .09, -.25, .07, .3, .024)
        cyl(M, (-.27, -.2, 0), .04, .06, M_('wood'), 9)
        B(M, -.27, -.2, .06, .012, .012, .06, 'wood', bevel=0)
        B(M, -.245, -.2, .11, .05, .014, .03, 'iron', bevel=0)
    elif e == 3:
        B(M, -.14, .14, 0, .34, .26, .04, 'stone')
        B(M, -.14, .14, .04, .32, .24, .15, 'timber')
        hip(M, -.14, .14, .19, .32, .24, .13, 'roof_slate', over=.04)
        on_face(M, -.14, .14, .32, .24, '-y', 0, .04, .08, .11, 'wood')
        chimney(M, -.05, .15, .24, .1, 'stone')
        log_pile(M, .26, .13, .26, along_x=False, rows=4)
        # a timber cart
        for y in (-.29, -.2):
            wheel(M, .0, y, .05, .048, 'wood', spokes=4)
        log(M, .07, -.245, .075, .3, .024)
        log(M, .07, -.215, .075, .3, .02)
        log_pile(M, -.29, -.22, .16)
    elif e == 4:
        B(M, -.14, .15, 0, .36, .26, .18, 'brick')
        gable(M, -.14, .15, .18, .36, .26, .11, 'roof_slate', 'brick')
        windows(M, -.14, .15, .36, .26, .07, 3, .034, .065, frame='stone_light', faces=('-y',))
        chimney_stack(M, .1, .3, .46)
        log_pile(M, .29, .06, .28, along_x=False, rows=4)
        # a steam crane
        B(M, .0, -.23, .03, .16, .1, .04, 'iron')
        cyl(M, (-.04, -.23, .07), .033, .08, M_('iron'), 9)
        cyl(M, (-.04, -.23, .15), .012, .06, M_('dark'), 6)
        for x in (-.05, .05):
            tube_y(M, x, -.29, .03, .03, .016, 'dark')
        strut(M, (.04, -.23, .07), (.24, -.2, .28), .012, 'iron')
        strut(M, (.24, -.2, .28), (.24, -.2, .12), .003, 'iron')
        log(M, .24, -.2, .07, .2, .022)
        log_pile(M, -.29, -.2, .18)
    elif e == 5:
        ground(M, 'dirt')
        B(M, -.16, .17, .012, .38, .26, .16, 'sheet')
        solid(M, -.16, .17, .172, .4, .28, .4, .01, .07, 'red')
        on_face(M, -.16, .17, .38, .26, '-y', -.05, .012, .14, .12, 'dark')
        log_pile(M, .29, .12, .3, along_x=False, rows=4)
        truck(M, -.08, -.17, 'green', .24)
        for dz in (.0, .03):
            log(M, -.04, -.17, .078 + dz, .18, .02)
        cyl(M, (.28, -.22, .012), .035, .07, M_('hazard'), 8)
        strut(M, (.28, -.22, .08), (.2, -.2, .3), .016, 'hazard')
        strut(M, (.2, -.2, .3), (.06, -.17, .22), .012, 'hazard')
        log_pile(M, -.29, -.33, .18)
    else:
        ground(M, 'composite_d')
        solar_hall(M, -.16, .17, .38, .27, .17)
        on_face(M, -.16, .17, .38, .27, '-y', -.05, .012, .13, .11, 'dark', out=.008)
        log_pile(M, .29, .12, .3, along_x=False, rows=4)
        # a gantry crane over the timber yard
        for x in (-.04, .4):
            for y in (-.34, -.12):
                strut(M, (x, y, .012), (x, -.23, .3), .012, 'composite')
        B(M, .18, -.23, .29, .47, .05, .035, 'composite')
        B(M, .18, -.255, .3, .45, .004, .008, 'light', bevel=0)
        B(M, .2, -.23, .24, .07, .07, .05, 'hazard')
        strut(M, (.2, -.23, .24), (.2, -.23, .12), .004, 'iron')
        log(M, .2, -.23, .09, .22, .024)
        log_pile(M, .16, -.34, .22, rows=2)
        truck(M, -.25, -.22, 'composite', .2)


# ------------------------------------------------------------------ warehouse
def build_warehouse(e, M):
    ground(M, GROUND[e])
    if e == 1:
        B(M, 0, .08, .012, .66, .38, .2, 'ant_stone')
        gable(M, 0, .08, .212, .66, .38, .12, 'terracotta', 'ant_stone', over=.035)
        for x in (-.28, -.14, 0, .14, .28):
            solid(M, x, -.125, .012, .045, .06, .035, .03, .18, 'ant_stone_d', shift=(0, .012))
        for x in (-.21, -.07, .07, .21):
            on_face(M, 0, .08, .66, .38, '-y', x, .012, .065, .11, 'dark')
        for i in range(6):
            x = -.3 + i * .065
            cyl(M, (x, -.27, .012), .022, .05, M_('ant_mud'), 7)
            cyl(M, (x, -.27, .062), .01, .024, M_('ant_mud'), 7)
        for x, z in ((.19, .012), (.26, .012), (.225, .072)):
            B(M, x, -.3, z, .065, .065, .06, 'sack', bevel=.015)
    elif e == 3:
        B(M, 0, .09, .012, .52, .36, .34, 'render')
        band(M, 0, .09, .52, .36, .012, .08, 'stone_light')
        band(M, 0, .09, .52, .36, .34, .022, 'stone_light', out=.014)
        for z in (.13, .24):
            windows(M, 0, .09, .52, .36, z, 5, .034, .05, faces=('+x', '-x'))
            for x in (-.17, .17):
                on_face(M, 0, .09, .52, .36, '-y', x, z, .045, .06, 'wood')
        for z in (.012, .13, .24):
            on_face(M, 0, .09, .52, .36, '-y', 0, z, .09, .085, 'wood')
        gable(M, 0, .09, .362, .52, .36, .18, 'roof_slate', 'render', over=.02, along_x=False)
        B(M, 0, -.13, .45, .03, .14, .025, 'wood')
        strut(M, (0, -.19, .45), (0, -.19, .2), .003, 'iron')
        B(M, 0, -.19, .15, .055, .055, .05, 'sack', bevel=.012)
        for x, y in ((-.34, -.22), (-.28, -.27), (.3, -.24), (.36, -.18)):
            barrel(M, x, y)
    elif e == 4:
        B(M, -.02, .1, .012, .66, .34, .4, 'brick')
        for z in (.14, .27, .4):
            band(M, -.02, .1, .66, .34, z, .016, 'stone_light')
        for z in (.05, .175, .305):
            windows(M, -.02, .1, .66, .34, z, 7, .032, .058, frame='stone_light', faces=('-y', '+x', '-x'))
        for z in (.012, .15, .28):
            on_face(M, -.02, .1, .66, .34, '-y', 0, z, .085, .1, 'wood', out=.012, thick=.016)
        hip(M, -.02, .1, .412, .66, .34, .1, 'roof_slate', over=.02, ridge=.75)
        B(M, -.02, -.11, .45, .03, .12, .025, 'iron')
        cyl(M, (.37, -.16, .012), .03, .05, M_('iron'), 8)
        strut(M, (.37, -.16, .05), (.37, -.16, .3), .012, 'iron')
        strut(M, (.37, -.16, .3), (.2, -.2, .26), .01, 'iron')
        for x, y in ((-.34, -.2), (-.27, -.24), (-.33, -.3)):
            barrel(M, x, y)
        for x, z in ((.08, .012), (.15, .012), (.115, .075)):
            crate(M, x, -.27, .062, z)
    elif e == 5:
        B(M, -.03, .12, .012, .72, .34, .22, 'sheet')
        solid(M, -.03, .12, .232, .74, .36, .74, .03, .06, 'sheet')
        for x in (-.24, -.03, .18):
            on_face(M, -.03, .12, .72, .34, '-y', x + .03, .05, .13, .12, 'dark')
            on_face(M, -.03, .12, .72, .34, '-y', x + .03, .17, .15, .012, 'hazard', out=.01)
        B(M, -.03, -.07, .012, .72, .05, .038, 'concrete')
        truck(M, -.22, -.24, 'white', .22)
        truck(M, .06, -.24, 'blue', .22)
        for x, z, m in ((.3, .012, 'red'), (.3, .09, 'olive'), (.42, .012, 'blue')):
            B(M, x, -.25, z, .1, .2, .075, m)
    else:
        B(M, -.1, .14, .012, .5, .34, .5, 'composite')
        for z in (.1, .22, .34, .46):
            band(M, -.1, .14, .5, .34, z, .02, 'glass_blue', out=.003)
        for x in (-.2, -.02, .16):
            on_face(M, -.1, .14, .5, .34, '-y', x + .02, .012, .018, .49, 'composite_d', out=.012, thick=.014)
        band(M, -.1, .14, .5, .34, .49, .008, 'light', out=.008)
        flat(M, -.1, .14, .512, .52, .36, rim='composite', floor='composite_d')
        panels(M, -.1, .14, .522, .44, .28, rows=3)
        for x in (-.24, .02):
            on_face(M, -.1, .14, .5, .34, '-y', x + .06, .012, .11, .09, 'dark', out=.016)
        B(M, .3, .08, .012, .17, .3, .15, 'composite')
        flat(M, .3, .08, .162, .19, .32, rim='composite', floor='turf')
        truck(M, -.24, -.18, 'composite', .2)
        truck(M, .0, -.18, 'composite', .2)
        for x, y, z, m in ((.24, -.24, .012, 'composite_d'), (.24, -.24, .09, 'glass_blue'), (.37, -.24, .012, 'composite_d')):
            B(M, x, y, z, .1, .18, .075, m)
        for y in (-.33,):
            for x in (-.34, -.17, 0):
                B(M, x, y, .012, .05, .05, .02, 'dark')
                B(M, x, y, .032, .04, .04, .022, 'hazard')


# ------------------------------------------------------------------ sawmill
def saw_bench(M, x, y, m='wood'):
    for dx in (-.09, .09):
        B(M, x + dx, y, .012, .02, .09, .06, m, bevel=0)
    B(M, x, y, .072, .24, .1, .016, m)
    log(M, x - .02, y, .088, .2, .022)
    tube_y(M, x + .07, y, .105, .045, .006, 'steel', seg=14)


def build_sawmill(e, M):
    ground(M, 'dirt' if e in (1, 3) else GROUND[e])
    if e in (1, 3):
        water(M, .35, -.02, .16, .82)
        waterwheel(M, .31, .03, .13)
        wall = 'ant_stone' if e == 1 else 'timber'
        roof = 'terracotta' if e == 1 else 'roof_slate'
        B(M, -.02, .13, .012, .46, .3, .2, wall)
        if e == 3:
            B(M, -.02, .13, .012, .47, .31, .07, 'stone')
            hip(M, -.02, .13, .212, .46, .3, .16, roof, over=.04, ridge=.55)
            windows(M, -.02, .13, .46, .3, .12, 3, .036, .055, frame='wood', faces=('-y',))
            chimney(M, -.14, .14, .28, .1, 'stone')
        else:
            gable(M, -.02, .13, .212, .46, .3, .11, roof, wall, over=.04)
            for x in (-.18, -.02, .14):
                on_face(M, -.02, .13, .46, .3, '-y', x + .02, .012, .085, .13, 'dark')
        saw_bench(M, -.06, -.16)
        log_pile(M, -.33, -.05, .24, along_x=False)
        for i in range(4):
            B(M, -.12, -.33, .012 + i * .018, .26, .08 - i * .008, .014, 'econ_planks', bevel=0)
    elif e == 4:
        B(M, -.04, .13, .012, .58, .32, .2, 'brick')
        windows(M, -.04, .13, .58, .32, .08, 6, .034, .08, frame='stone_light', faces=('-y', '+x', '-x'))
        for i in range(3):
            x = -.233 + i * .193
            solid(M, x, .13, .212, .193, .34, .004, .34, .09, 'roof_slate', shift=(.0945, 0))
            B(M, x + .094, .13, .22, .006, .3, .065, 'glass', bevel=0)
        chimney_stack(M, .36, .24, .58)
        saw_bench(M, -.14, -.15, 'iron')
        log_pile(M, .26, -.14, .24, along_x=False, rows=4)
        for i in range(5):
            B(M, -.2, -.33, .012 + i * .018, .28, .09 - i * .006, .014, 'econ_planks', bevel=0)
        strut(M, (.08, -.3, .012), (.08, -.3, .22), .012, 'iron')
        strut(M, (.08, -.3, .22), (.22, -.2, .2), .01, 'iron')
    elif e == 5:
        B(M, -.08, .15, .012, .56, .32, .2, 'sheet')
        solid(M, -.08, .15, .212, .58, .34, .58, .02, .07, 'sheet')
        on_face(M, -.08, .15, .56, .32, '-y', -.1, .012, .18, .14, 'dark')
        windows(M, -.08, .15, .56, .32, .11, 2, .06, .04, faces=('+x',))
        cyl(M, (.31, .24, .012), .06, .2, M_('sheet'), 10)
        solid(M, .31, .24, .212, .1, .1, .03, .03, .07, 'sheet')
        strut(M, (.31, .24, .28), (.2, .2, .22), .016, 'sheet')
        strut(M, (-.18, .0, .09), (-.18, -.3, .05), .03, 'dark')
        log(M, -.18, -.2, .09, .17, .024, along_x=False)
        log_pile(M, -.34, -.22, .24, along_x=False, rows=4)
        for x in (.0, .12):
            for i in range(4):
                B(M, x, -.3, .012 + i * .022, .09, .18, .018, 'econ_planks', bevel=0)
        truck(M, .28, -.14, 'hazard', .2)
    else:
        solar_hall(M, -.08, .15, .56, .32, .22)
        on_face(M, -.08, .15, .56, .32, '-y', -.1, .012, .16, .13, 'dark', out=.008)
        cyl(M, (.32, .24, .012), .065, .3, M_('composite'), 12)
        cyl(M, (.32, .24, .24), .068, .012, M_('light'), 12)
        ball(M, .32, .24, .312, .065, 'composite_d', seg=12)
        strut(M, (.32, .2, .29), (.2, .2, .25), .016, 'composite_d')
        B(M, -.18, -.16, .012, .08, .32, .07, 'composite_d')
        log(M, -.18, -.2, .082, .18, .024, along_x=False)
        B(M, -.18, -.1, .082, .13, .07, .08, 'composite')
        B(M, -.18, -.136, .12, .1, .004, .012, 'light', bevel=0)
        log_pile(M, -.35, -.22, .24, along_x=False, rows=4)
        for x in (.0, .12):
            for i in range(4):
                B(M, x, -.3, .012 + i * .022, .09, .18, .018, 'econ_planks', bevel=0)
        truck(M, .3, -.12, 'composite', .2)


# ------------------------------------------------------------------ mill
class Part(Mesh):
    """a part with its own node (the sails): its mesh is built around its hub"""
    def __init__(self, name, at):
        super().__init__(name)
        self.at = at

    def finish_at(self):
        ob = self.finish()
        ob.location = self.at
        return ob


def build_mill(e, M):
    if e == 1:
        ground(M, 'dirt')
        water(M, .3, -.02, .18, .82)
        waterwheel(M, .26, .02, .15)
        B(M, -.08, .08, .012, .36, .34, .24, 'ant_stone')
        gable(M, -.08, .08, .252, .36, .34, .13, 'terracotta', 'ant_stone', over=.035, along_x=False)
        on_face(M, -.08, .08, .36, .34, '-y', 0, .012, .09, .13, 'dark')
        windows(M, -.08, .08, .36, .34, .16, 2, .032, .045, faces=('-x',))
        for x, y in ((-.3, -.23), (-.17, -.28)):
            cyl(M, (x, y, .012), .06, .03, M_('stone_dark'), 12)
            cyl(M, (x, y, .042), .016, .016, M_('wood'), 6)
        for x, z in ((.0, .012), (.07, .012), (.035, .07)):
            B(M, x, -.25, z, .06, .06, .058, 'sack', bevel=.015)
    elif e == 3:
        ground(M, 'cobble', .6, .6)
        solid(M, 0, 0, .012, .34, .34, .2, .2, .43, 'render')
        band(M, 0, 0, .31, .31, .06, .02, 'stone_light', out=.012)
        solid(M, 0, 0, .442, .24, .24, .05, .05, .15, 'roof_slate')
        on_face(M, 0, 0, .33, .33, '-y', 0, .012, .07, .12, 'wood')
        for z in (.2, .3):
            on_face(M, 0, 0, .27, .27, '+x', 0, z, .035, .05, 'glass', out=.0)
        strut(M, (0, 0, .47), (0, -.17, .47), .022, 'wood')
        S = Part('sails', Vector((0, -.19, .47)))
        tube_y(S, 0, 0, 0, .035, .05, 'wood')
        for k in range(4):
            a = math.pi / 2 * k
            d, t = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            strut(S, (0, 0, 0), d * .38, .011, 'wood')
            for off in (-.04, .04):
                strut(S, d * .08 + t * off, d * .37 + t * off, .005, 'wood')
            for i in range(4):
                u = .1 + i * .087
                strut(S, d * u - t * .042, d * u + t * .042, .004, 'wood')
            c = d * .225 + Vector((0, .004, 0))
            box(S, tuple(c), (.28 if k % 2 == 0 else .065, .003, .065 if k % 2 == 0 else .28), M_('sail'), bevel=0)
        return [S]
    elif e == 4:
        ground(M, 'cobble')
        B(M, -.06, .08, .012, .42, .32, .48, 'brick')
        for z in (.15, .29, .48):
            band(M, -.06, .08, .42, .32, z, .016, 'stone_light')
        for z in (.05, .19, .33):
            windows(M, -.06, .08, .42, .32, z, 4, .036, .07, frame='stone_light', faces=('-y', '+x', '-x'))
        gable(M, -.06, .08, .492, .42, .32, .12, 'roof_slate', 'brick', along_x=False)
        B(M, -.06, -.1, .49, .1, .05, .08, 'wood')
        chimney_stack(M, .31, .22, .76)
        B(M, .3, -.02, .012, .17, .22, .16, 'brick_dk')
        gable(M, .3, -.02, .172, .17, .22, .06, 'roof_slate', 'brick_dk', along_x=False)
        for x, y in ((-.25, -.23), (-.18, -.26), (-.22, -.31)):
            B(M, x, y, .012, .06, .06, .055, 'sack', bevel=.015)
        for x in (.12, .2):
            tube_y(M, x, -.27, .05, .038, .014, 'wood')
        B(M, .16, -.27, .06, .17, .07, .04, 'wine')
    elif e == 5:
        ground(M, 'concrete_dark')
        x, y, w, d = -.08, .1, .42, .28
        B(M, x, y, .012, w, d, .62, 'render_w')
        B(M, x, y, .012, w + .012, d + .012, .09, 'concrete')
        for z in (.13, .23, .33, .43, .53):
            windows(M, x, y, w, d, z, 5, .042, .056, faces=('-y', '+x', '-x'))
        band(M, x, y, w, d, .618, .022, 'concrete_dark', out=.012)
        flat(M, x, y, .64, w + .02, d + .02)
        B(M, x - .09, y, .65, .17, .2, .13, 'render_w')
        windows(M, x - .09, y, .17, .2, .69, 2, .04, .05, faces=('-y',))
        flat(M, x - .09, y, .78, .19, .22)
        cyl(M, (.33, .2, .012), .085, .4, M_('concrete'), 12)
        cyl(M, (.33, .2, .412), .088, .016, M_('concrete_dark'), 12)
        cyl(M, (.33, .01, .012), .065, .3, M_('concrete'), 12)
        cyl(M, (.33, .01, .312), .068, .014, M_('concrete_dark'), 12)
        strut(M, (.33, .2, .43), (x + w / 2 - .03, y, .72), .022, 'sheet')
        strut(M, (.33, .01, .33), (x + w / 2, y - .04, .46), .016, 'sheet')
        B(M, x, -.1, .012, .3, .11, .11, 'sheet')
        flat(M, x, -.1, .122, .32, .13)
        on_face(M, x, -.1, .3, .11, '-y', -.05, .012, .09, .08, 'dark')
        truck(M, .14, -.3, 'white', .22)
        for dx in (-.34, -.28):
            B(M, dx, -.26, .012, .055, .055, .05, 'sack', bevel=.012)
    else:
        ground(M, 'composite_d')
        for x in (-.28, -.13):
            cyl(M, (x, .2, .012), .068, .34, M_('composite'), 12)
            cyl(M, (x, .2, .24), .071, .012, M_('light'), 12)
            ball(M, x, .2, .352, .068, 'composite_d', seg=12)
        solar_hall(M, -.15, -.07, .44, .25, .19)
        on_face(M, -.15, -.07, .44, .25, '-y', -.08, .012, .1, .1, 'dark', out=.008)
        solid(M, .24, .06, .012, .09, .09, .035, .035, .7, 'composite')
        B(M, .24, .06, .7, .07, .13, .07, 'composite')
        panels(M, .26, -.29, .012, .24, .16, rows=2)
        truck(M, -.2, -.33, 'composite', .2)
        S = Part('sails', Vector((.24, -.025, .735)))
        tube_y(S, 0, 0, 0, .03, .035, 'composite_d')
        for k in range(3):
            a = math.pi / 2 + 2 * math.pi * k / 3
            d, t = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            pts = [d * .02 + t * .025, d * .12 + t * .032, d * .34 + t * .006, d * .34 - t * .004, d * .02 - t * .018]
            bm = S.bm
            front = [bm.verts.new(p + Vector((0, -.006, 0))) for p in pts]
            back = [bm.verts.new(p + Vector((0, .006, 0))) for p in pts]
            faces = [bm.faces.new(front), bm.faces.new(back[::-1])]
            faces += [bm.faces.new([front[(i + 1) % 5], front[i], back[i], back[(i + 1) % 5]]) for i in range(5)]
            tag(S, faces, M_('composite'))
        return [S]


# ------------------------------------------------------------------ masons' lodge
def blocks(M, x, y, m, n=(3, 2), s=.07):
    for i in range(n[0]):
        for j in range(n[1]):
            B(M, x + i * (s + .008), y + j * (s * .8), .012, s, s * .7, s * .55, m)
    B(M, x + (s + .008) * .5, y + s * .4, .012 + s * .55, s, s * .7, s * .55, m)


def build_masons(e, M):
    ground(M, 'dirt' if e in (1, 3) else GROUND[e])
    if e == 1:
        B(M, -.16, .26, .012, .46, .08, .2, 'ant_stone')
        for x in (-.37, -.16, .05):
            column(M, x, .04, .012, .19, .02, 'column')
        solid(M, -.16, .15, .202, .52, .34, .52, .012, .09, 'terracotta', shift=(0, .15))
        blocks(M, -.36, -.24, 'marble')
        cyl(M, (-.02, -.26, .012), .03, .06, M_('marble'), 10)
        cyl(M, (.06, -.31, .012), .03, .09, M_('marble'), 10)
        for x in (.2, .4):
            strut(M, (x, .1, 0), (.3, -.02, .44), .013, 'wood')
        strut(M, (.3, .22, 0), (.3, -.02, .44), .01, 'wood')
        strut(M, (.3, -.02, .44), (.3, -.18, .36), .006, 'rope')
        B(M, .3, -.18, .25, .08, .07, .065, 'marble')
    elif e == 3:
        B(M, -.17, .15, .012, .42, .3, .22, 'render')
        band(M, -.17, .15, .42, .3, .012, .05, 'stone_light')
        hip(M, -.17, .15, .232, .42, .3, .16, 'roof_slate', over=.035)
        on_face(M, -.17, .15, .42, .3, '-y', -.08, .012, .09, .15, 'wood')
        windows(M, -.05, .15, .16, .3, .1, 2, .032, .065, frame='stone_light', faces=('-y',))
        chimney(M, -.28, .16, .3, .12, 'stone')
        for x in (.19, .39):
            strut(M, (x, .12, 0), (.29, .12, .48), .016, 'wood')
        wheel(M, .29, .09, .16, .12, 'wood')
        strut(M, (.29, .12, .48), (.29, -.14, .52), .013, 'wood')
        strut(M, (.29, -.14, .52), (.29, -.14, .28), .003, 'rope')
        B(M, .29, -.14, .2, .085, .085, .08, 'stone_light')
        blocks(M, -.36, -.25, 'stone_light')
        blocks(M, .02, -.33, 'stone_light', (2, 2))
    elif e == 4:
        B(M, -.17, .16, .012, .44, .3, .22, 'brick')
        gable(M, -.17, .16, .232, .44, .3, .13, 'roof_slate', 'brick')
        windows(M, -.17, .16, .44, .3, .09, 4, .036, .08, frame='stone_light', faces=('-y',))
        chimney_stack(M, -.42, .32, .5)
        B(M, .29, .1, .012, .14, .14, .06, 'iron')
        cyl(M, (.29, .14, .072), .045, .1, M_('iron'), 10)
        cyl(M, (.29, .14, .17), .016, .08, M_('dark'), 6)
        strut(M, (.29, .08, .07), (.22, -.2, .46), .016, 'iron')
        strut(M, (.29, .14, .25), (.22, -.2, .46), .005, 'iron')
        strut(M, (.22, -.2, .46), (.22, -.2, .22), .003, 'iron')
        B(M, .22, -.2, .15, .085, .085, .07, 'stone_light')
        blocks(M, -.36, -.23, 'stone_light')
        blocks(M, -.02, -.34, 'brick', (3, 2), .055)
    elif e == 5:
        B(M, -.22, .2, .012, .36, .24, .18, 'concrete')
        flat(M, -.22, .2, .192, .38, .26)
        band(M, -.22, .2, .36, .24, .09, .045, 'glass', out=.003)
        cyl(M, (.08, .28, .012), .065, .36, M_('sheet'), 12)
        solid(M, .08, .28, .372, .1, .1, .02, .02, .06, 'sheet')
        for x in (.0, .42):
            for y in (-.28, .06):
                strut(M, (x, y, .012), (x, y, .3), .012, 'hazard')
            strut(M, (x, -.28, .3), (x, .06, .3), .012, 'hazard')
        B(M, .21, -.11, .3, .45, .05, .04, 'hazard')
        strut(M, (.21, -.11, .3), (.21, -.11, .18), .003, 'iron')
        B(M, .21, -.11, .09, .16, .09, .08, 'concrete')
        for x, y in ((.1, -.27), (.31, -.27), (.31, -.02)):
            for i in range(3):
                B(M, x, y, .012 + i * .034, .15, .07, .03, 'concrete', bevel=0)
        truck(M, -.22, -.14, 'hazard', .22)
        for x in (-.34, -.26, -.18):
            B(M, x, -.31, .012, .06, .09, .05, 'concrete_dark')
    else:
        solar_hall(M, -.21, .19, .38, .26, .2)
        on_face(M, -.21, .19, .38, .26, '-y', 0, .012, .12, .12, 'dark', out=.008)
        cyl(M, (.08, .29, .012), .065, .4, M_('composite'), 12)
        cyl(M, (.08, .29, .3), .068, .012, M_('light'), 12)
        ball(M, .08, .29, .412, .065, 'composite_d', seg=12)
        # a gantry that prints parts, with two robot arms
        for x in (.0, .42):
            for y in (-.3, .08):
                B(M, x, y, .012, .025, .025, .33, 'composite')
            B(M, x, -.11, .34, .03, .42, .025, 'composite')
        B(M, .21, -.13, .36, .46, .05, .045, 'composite')
        B(M, .21, -.157, .375, .42, .004, .01, 'light', bevel=0)
        B(M, .2, -.13, .3, .06, .07, .06, 'hazard')
        strut(M, (.2, -.13, .3), (.2, -.13, .2), .008, 'composite_d')
        for i, w in enumerate((.18, .165, .15)):
            B(M, .2, -.13, .012 + i * .05, w, w * .65, .046, 'composite' if i % 2 == 0 else 'composite_d')
        for x in (.07, .34):
            cyl(M, (x, -.28, .012), .03, .045, M_('composite_d'), 8)
            strut(M, (x, -.28, .055), (x, -.24, .15), .012, 'hazard')
            strut(M, (x, -.24, .15), ((x + .2) / 2, -.17, .13), .009, 'hazard')
        for x, y in ((-.34, -.15), (-.18, -.15), (-.26, -.3)):
            for i in range(3):
                B(M, x, y, .012 + i * .03, .14, .09, .024, 'composite', bevel=0)
        truck(M, -.06, -.33, 'composite', .18)


# ------------------------------------------------------------------ granary
def build_granary(e, M):
    ground(M, GROUND[e], .8, .8)
    if e == 1:
        for x in (-.21, -.07, .07, .21):
            for y in (-.07, .07, .21):
                B(M, x, y, .012, .045, .045, .07, 'ant_stone_d')
        B(M, 0, .07, .082, .52, .36, .03, 'ant_stone')
        B(M, 0, .07, .112, .48, .32, .2, 'ant_lime')
        gable(M, 0, .07, .312, .48, .32, .11, 'terracotta', 'ant_lime', over=.045)
        for x in (-.17, -.06, .06, .17):
            on_face(M, 0, .07, .48, .32, '-y', x, .23, .025, .045, 'dark')
        on_face(M, 0, .07, .48, .32, '-y', 0, .112, .08, .1, 'wood')
        for i in range(4):
            B(M, 0, -.13 - i * .035, .012, .1, .038, .1 - i * .025, 'ant_stone', bevel=0)
        for x, y in ((-.29, -.25), (-.22, -.3), (.23, -.28), (.3, -.22)):
            cyl(M, (x, y, .012), .028, .065, M_('ant_mud'), 8)
            cyl(M, (x, y, .077), .012, .025, M_('ant_mud'), 8)
    elif e == 3:
        cyl(M, (0, .04, .012), .21, .06, M_('stone_dark'), 16)
        cyl(M, (0, .04, .072), .19, .3, M_('render'), 16)
        cyl(M, (0, .04, .22), .198, .018, M_('stone_light'), 16)
        cyl(M, (0, .04, .372), .205, .025, M_('stone_light'), 16)
        lathe_cone(M, 0, .04, .397, .225, .045, .17, 'roof_slate', 16)
        cyl(M, (0, .04, .567), .048, .06, M_('render'), 8)
        lathe_cone(M, 0, .04, .627, .065, .004, .07, 'roof_slate', 8)
        B(M, 0, -.15, .012, .1, .04, .17, 'stone_light')
        B(M, 0, -.175, .012, .065, .012, .13, 'wood', bevel=0)
        for x in (-.1, .1):
            B(M, x, -.14, .27, .032, .02, .04, 'dark', bevel=0)
        for x, z in ((-.3, .012), (-.23, .012), (-.265, .072), (.29, .012)):
            B(M, x, -.27, z, .062, .062, .058, 'sack', bevel=.015)
    elif e == 4:
        B(M, 0, .07, .012, .4, .34, .5, 'brick')
        for x in (-.2, -.067, .067, .2):
            on_face(M, 0, .07, .4, .34, '-y', x * .93, .012, .022, .49, 'brick_dk', out=.012, thick=.016)
        for z in (.12, .23, .34, .44):
            for x in (-.125, 0, .125):
                on_face(M, 0, .07, .4, .34, '-y', x, z, .025, .045, 'dark')
            windows(M, 0, .07, .4, .34, z, 4, .025, .045, faces=('+x', '-x'))
        band(M, 0, .07, .4, .34, .5, .022, 'stone_light', out=.014)
        gable(M, 0, .07, .522, .4, .34, .14, 'roof_slate', 'brick', along_x=False)
        on_face(M, 0, .07, .4, .34, '-y', 0, .012, .08, .09, 'wood', out=.016)
        B(M, 0, -.12, .56, .05, .07, .05, 'wood')
        for x, y in ((-.28, -.24), (-.2, -.28), (.24, -.25)):
            B(M, x, y, .012, .062, .062, .058, 'sack', bevel=.015)
        for x in (.27, .34):
            tube_y(M, x, -.16, .04, .032, .014, 'wood')
        B(M, .305, -.16, .05, .13, .07, .035, 'wine')
    elif e == 5:
        for x in (-.2, 0, .2):
            for y in (.0, .2):
                cyl(M, (x, y, .012), .098, .48, M_('concrete'), 12)
                cyl(M, (x, y, .492), .1, .014, M_('concrete_dark'), 12)
        B(M, 0, .1, .506, .52, .09, .065, 'sheet')
        B(M, .32, .1, .012, .09, .12, .66, 'sheet')
        flat(M, .32, .1, .672, .11, .14)
        B(M, -.08, -.21, .012, .3, .14, .13, 'sheet')
        solid(M, -.08, -.21, .142, .32, .16, .32, .01, .045, 'sheet')
        on_face(M, -.08, -.21, .3, .14, '-y', 0, .012, .09, .09, 'dark')
        truck(M, .24, -.25, 'red', .2)
    else:
        for x, h in ((-.23, .5), (0, .62), (.23, .5)):
            cyl(M, (x, .12, .012), .105, h, M_('composite'), 14)
            for z in (.16, .32):
                cyl(M, (x, .12, z), .108, .014, M_('glass_blue'), 14)
            cyl(M, (x, .12, h - .04), .108, .01, M_('light'), 14)
            ball(M, x, .12, h + .012, .105, 'composite_d', seg=14, squash=.55)
        B(M, 0, -.02, .5, .5, .04, .035, 'composite_d')
        solar_hall(M, -.08, -.22, .36, .17, .12, .035)
        on_face(M, -.08, -.22, .36, .17, '-y', 0, .012, .09, .075, 'dark', out=.008)
        truck(M, .25, -.25, 'composite', .2)


def lathe_cone(M, x, y, z, r0, r1, h, m, seg=12):
    bm = M.bm
    a = [bm.verts.new((x + r0 * math.cos(2 * math.pi * i / seg), y + r0 * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)]
    b = [bm.verts.new((x + r1 * math.cos(2 * math.pi * i / seg), y + r1 * math.sin(2 * math.pi * i / seg), z + h)) for i in range(seg)]
    faces = [bm.faces.new([a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]]) for i in range(seg)]
    faces.append(bm.faces.new(b))
    tag(M, faces, M_(m))


# ------------------------------------------------------------------ market (from era III on: the base model)
def car(M, x, y, m):
    B(M, x, y, .022, .05, .095, .028, m)
    B(M, x, y + .008, .05, .046, .05, .022, 'glass', bevel=.006)


def build_market(e, M):
    ground(M, {4: 'cobble', 5: 'asphalt', 6: 'composite_d'}[e])
    if e == 4:
        # a hall of iron and glass on a brick base, stalls before it
        B(M, 0, .12, .012, .7, .36, .1, 'brick')
        B(M, 0, .12, .112, .68, .34, .13, 'glass')
        for i in range(8):
            x = -.34 + i * .097
            for y in (-.052, .292):
                B(M, x, y, .112, .012, .012, .13, 'iron', bevel=0)
        band(M, 0, .12, .68, .34, .242, .016, 'iron')
        gable(M, 0, .12, .258, .68, .34, .11, 'roof_slate', 'glass', over=.02)
        B(M, 0, .12, .35, .46, .09, .055, 'glass')
        gable(M, 0, .12, .405, .46, .09, .035, 'roof_slate', 'glass', over=.012)
        B(M, 0, -.07, .012, .13, .04, .2, 'stone_light')
        on_face(M, 0, -.07, .13, .04, '-y', 0, .012, .08, .14, 'dark')
        gable(M, 0, -.07, .212, .13, .04, .05, 'roof_slate', 'stone_light', along_x=False, over=.012)
        for x, m in ((-.28, 'wine'), (.28, 'olive')):
            for dx in (-.07, .07):
                B(M, x + dx, -.25, .012, .012, .012, .11, 'iron', bevel=0)
            B(M, x, -.25, .012, .15, .08, .05, 'wood')
            solid(M, x, -.25, .12, .17, .12, .17, .012, .035, m, shift=(0, .05))
        for x in (-.1, .1):
            crate(M, x, -.3, .055, .012)
    elif e == 5:
        # a supermarket with a glass front, a canopy and its car park
        B(M, 0, .18, .012, .76, .34, .19, 'render_w')
        on_face(M, 0, .18, .76, .34, '-y', 0, .012, .64, .11, 'glass')
        for i in range(-3, 4):
            on_face(M, 0, .18, .76, .34, '-y', i * .1, .012, .008, .11, 'concrete_dark', out=.008)
        band(M, 0, .18, .76, .34, .15, .035, 'red', out=.004)
        flat(M, 0, .18, .202, .78, .36)
        for x in (-.22, .12):
            B(M, x, .2, .21, .11, .09, .045, 'sheet')
        B(M, 0, -.02, .135, .6, .09, .016, 'concrete')
        for x in (-.27, -.09, .09, .27):
            B(M, x, -.055, .012, .012, .012, .125, 'steel', bevel=0)
        for i in range(8):
            x = -.34 + i * .097
            B(M, x - .048, -.27, .012, .006, .13, .002, 'white', bevel=0)
            if i not in (2, 5):
                car(M, x, -.27, ('blue', 'white', 'red', 'concrete_dark')[i % 4])
        B(M, .4, -.12, .012, .012, .012, .24, 'steel', bevel=0)
        B(M, .4, -.12, .25, .07, .014, .07, 'red')
    else:
        # a large market hall under a vaulted roof of glass and solar panels, open to the front, stalls under it
        x0, x1, y0, y1, eave, rise = -.4, .4, -.14, .36, .22, .2
        B(M, 0, y1 - .02, .012, x1 - x0, .03, eave, 'composite')
        band(M, 0, y1 - .02, x1 - x0, .03, .1, .06, 'glass_blue', out=.004)
        for x in (x0, -.2, 0, .2, x1):
            for y in (y0, y1):
                B(M, x, y, .012, .022, .022, eave, 'composite', bevel=0)
        for s_ in (x0, x1):
            B(M, s_, (y0 + y1) / 2, .012, .02, y1 - y0, .09, 'composite_d', bevel=0)
        n = 8
        arc = [(y0 + (y1 - y0) * k / n, eave + rise * math.sin(math.pi * k / n) ** .8) for k in range(n + 1)]
        for k in range(n):
            (ya, za), (yb, zb) = arc[k], arc[k + 1]
            bm = M.bm
            v = [bm.verts.new((x0 - .025, ya, za)), bm.verts.new((x1 + .025, ya, za)),
                 bm.verts.new((x1 + .025, yb, zb)), bm.verts.new((x0 - .025, yb, zb))]
            u = [bm.verts.new((p.co.x, p.co.y, p.co.z - .014)) for p in v]
            faces = [bm.faces.new(v), bm.faces.new(u[::-1])]
            faces += [bm.faces.new([v[(a + 1) % 4], v[a], u[a], u[(a + 1) % 4]]) for a in range(4)]
            tag(M, faces, M_('solar' if k in (2, 3, 5) else 'glass_blue'))
            for x in (x0 - .02, -.2, 0, .2, x1 + .02):
                strut(M, (x, ya, za + .004), (x, yb, zb + .004), .007, 'composite', 4)
        B(M, 0, (y0 + y1) / 2, eave + rise - .002, x1 - x0 + .06, .02, .014, 'composite', bevel=0)
        B(M, 0, y0, eave - .008, x1 - x0 + .05, .012, .012, 'light', bevel=0)
        for x, m in ((-.3, 'green'), (-.1, 'hazard'), (.1, 'red'), (.3, 'glass_blue')):
            B(M, x, y0 + .06, .012, .14, .09, .06, 'composite_d')
            B(M, x, y0 + .06, .072, .12, .07, .022, m, bevel=0)
            B(M, x, y0 + .19, .012, .14, .08, .07, 'composite')
        truck(M, -.22, -.31, 'composite', .24)
        truck(M, .12, -.31, 'composite_d', .2)
        for x in (.34, .42):
            B(M, x, -.28, .012, .065, .065, .055, 'composite')
        for x in (-.4, .42):
            B(M, x, -.4, .012, .09, .09, .03, 'composite')
            ball(M, x, -.4, .042, .042, 'green', seg=8, rings=2, squash=.9)

# ------------------------------------------------------------------ the list
ECONOMY = {
    'mine': ('mine', 1, build_mine, False),
    'lumber_camp': ('lumberCamp', 1, build_lumber, False),
    'warehouse': ('warehouse', 1, build_warehouse, False),
    'sawmill': ('sawmill', 1, build_sawmill, False),
    'mill': ('mill', 1, build_mill, False),
    'masonsLodge': ('masonsLodge', 1, build_masons, False),
    'granary': ('granary', 1, build_granary, False),
    'market': ('market', 1, build_market, False),
}

if __name__ == '__main__':
    run(ECONOMY, 'manifest_eras_economy.json', lambda base: (4, 5, 6) if base == 'market' else ERAS)
