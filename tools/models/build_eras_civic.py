"""The civic, military and coastal buildings of the realistic map in the eras of the game (see build_eras.py for the eras
and the shared parts). Run: python3 build_eras_civic.py -- <out dir> [model id ...]. Writes `manifest_eras_civic.json`.

The base models are the middle ages, except the library, university and great library (their classical fronts are era III
here) and the arena (the amphitheatre is era I)."""
import math
from build_eras import *
from build_eras_economy import ground, strut, truck, solar_hall, chimney_stack, water, wheel, barrel, blocks, lathe_cone

GROUND = {1: 'ant_stone', 2: 'cobble', 3: 'cobble', 4: 'cobble', 5: 'concrete_dark', 6: 'composite_d'}


def cone(M, x, y, z, r, h, m, seg=10):
    lathe_cone(M, x, y, z, r, .004, h, m, seg)


def drum(M, x, y, z, r, h, m, seg=12):
    cyl(M, (x, y, z), r, h, M_(m), seg)


def ring_wall(M, cx, cy, r0, r1, z, h0, h1, m, seg=18, top=None, a0=0.0, a1=2 * math.pi):
    """a ring (or part of one) between the radii r0 and r1; h0 inner and h1 outer height: the slope of stands and roofs"""
    bm = M.bm
    full = a1 - a0 > 6.2
    n = seg if full else seg + 1
    ang = [a0 + (a1 - a0) * i / seg for i in range(n)]
    ring = lambda r, zz: [bm.verts.new((cx + r * math.cos(a), cy + r * math.sin(a), zz)) for a in ang]
    ib, it, ob, ot = ring(r0, z), ring(r0, z + h0), ring(r1, z), ring(r1, z + h1)
    sides, tops = [], []
    for i in range(seg):
        j = (i + 1) % n
        sides.append(bm.faces.new([ob[i], ob[j], ot[j], ot[i]]))
        sides.append(bm.faces.new([ib[j], ib[i], it[i], it[j]]))
        tops.append(bm.faces.new([it[i], ot[i], ot[j], it[j]]))
    if not full:
        sides.append(bm.faces.new([ib[0], ob[0], ot[0], it[0]]))
        sides.append(bm.faces.new([ob[-1], ib[-1], it[-1], ot[-1]]))
    tag(M, sides, M_(m))
    tag(M, tops, M_(top or m))


def gun(M, x, y, z, length, a, up=.0, m='iron', r=.012):
    strut(M, (x, y, z), (x + length * math.cos(a), y + length * math.sin(a), z + up), r, m)


def steps(M, x, y, w, n=3, m='marble', z=.012):
    for i in range(n):
        B(M, x, y - i * .025, z, w - 0 * i, .028, (n - i) * .016, m, bevel=0)


def colonnade(M, xs, y, z, h, r=.018, m='marble'):
    for x in xs:
        column(M, x, y, z, h, r, m)


# ------------------------------------------------------------------ defensive tower (walls run into its body)
def build_tower(e, M):
    if e == 1:
        B(M, 0, 0, 0, .56, .56, .08, 'ant_stone_d')
        solid(M, 0, 0, .08, .47, .47, .42, .42, .78, 'ant_stone')
        for face in FACES:
            on_face(M, 0, 0, .45, .45, face, 0, .46, .045, .1, 'dark', out=.005)
        B(M, 0, 0, .86, .54, .54, .035, 'wood')
        for sx in (-1, 0, 1):
            for sy in (-1, 0, 1):
                if sx or sy:
                    B(M, sx * .245, sy * .245, .895, .026, .026, .14, 'wood', bevel=0)
        for s in (-1, 1):
            B(M, 0, s * .255, .93, .5, .012, .045, 'econ_planks', bevel=0)
            B(M, s * .255, 0, .93, .012, .5, .045, 'econ_planks', bevel=0)
        solid(M, 0, 0, 1.035, .66, .66, .03, .03, .22, 'terracotta')
        on_face(M, 0, 0, .46, .46, '-y', 0, .08, .11, .17, 'wood', out=.006)
        mast(M, 0, 0, 1.22, .22)
    elif e == 3:
        solid(M, 0, 0, 0, .62, .62, .5, .5, .14, 'stone_dark')
        drum(M, 0, 0, .14, .235, .68, 'render', 16)
        for z in (.45, .8):
            drum(M, 0, 0, z, .248, .025, 'stone_light', 16)
        for i in range(8):
            a = math.pi / 4 * i
            box(M, (.236 * math.cos(a), .236 * math.sin(a), .62), (.016, .045, .09), M_('dark'), bevel=0, rot=a)
        drum(M, 0, 0, .825, .28, .09, 'stone_light', 16)
        for i in range(8):
            a = math.pi / 4 * i + .39
            box(M, (.27 * math.cos(a), .27 * math.sin(a), .87), (.03, .06, .045), M_('dark'), bevel=0, rot=a)
        lathe_cone(M, 0, 0, .915, .31, .06, .25, 'roof_slate', 16)
        drum(M, 0, 0, 1.165, .055, .07, 'render', 8)
        cone(M, 0, 0, 1.235, .075, .09, 'copper', 8)
        mast(M, 0, 0, 1.3, .2)
    elif e == 4:
        solid(M, 0, 0, 0, .66, .66, .58, .58, .06, 'stone_dark')
        lathe_cone(M, 0, 0, .06, .3, .25, .7, 'brick', 18)
        drum(M, 0, 0, .76, .285, .045, 'stone_light', 18)
        drum(M, 0, 0, .805, .265, .08, 'brick_dk', 18)
        for i in range(8):
            a = math.pi / 4 * i
            box(M, (.268 * math.cos(a), .268 * math.sin(a), .845), (.012, .07, .04), M_('dark'), bevel=0, rot=a)
            box(M, (.272 * math.cos(a + .39), .272 * math.sin(a + .39), .45), (.012, .04, .09), M_('dark'), bevel=0, rot=a + .39)
        drum(M, 0, 0, .885, .09, .06, 'iron', 10)
        ball(M, 0, 0, .945, .08, 'iron', seg=10, squash=.6)
        gun(M, 0, 0, .955, .26, -math.pi / 2, .02, 'iron', .022)
        on_face(M, 0, 0, .55, .55, '-y', 0, .06, .11, .17, 'dark', out=.012, thick=.03)
        mast(M, -.18, .1, .885, .34)
    elif e == 5:
        B(M, 0, 0, 0, .6, .6, .08, 'concrete_dark')
        solid(M, 0, 0, .08, .48, .48, .4, .4, .7, 'concrete')
        for face in FACES:
            for z in (.28, .52):
                on_face(M, 0, 0, .45, .45, face, 0, z, .14, .028, 'dark', out=.008)
        B(M, 0, 0, .78, .56, .56, .04, 'concrete_dark')
        B(M, 0, 0, .82, .44, .44, .12, 'glass')
        for sx in (-1, 1):
            for sy in (-1, 1):
                B(M, sx * .215, sy * .215, .82, .03, .03, .12, 'concrete', bevel=0)
        B(M, 0, 0, .94, .54, .54, .045, 'concrete')
        drum(M, .12, -.1, .985, .045, .05, 'dark', 10)
        strut(M, (.12, -.1, 1.035), (.12, -.16, 1.07), .03, 'sheet')
        gun(M, -.12, .08, 1.01, .24, -2.2, .05, 'dark', .01)
        B(M, -.12, .08, .985, .07, .07, .04, 'olive')
        mast(M, 0, .16, .985, .3)
    else:
        solid(M, 0, 0, 0, .62, .62, .5, .5, .1, 'composite_d')
        solid(M, 0, 0, .1, .44, .44, .3, .3, .72, 'composite')
        for z in (.3, .5, .68):
            s = .44 - .14 * (z - .1) / .72
            B(M, 0, 0, z, s + .012, s + .012, .03, 'glass_blue', bevel=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                strut(M, (sx * .27, sy * .27, .05), (sx * .15, sy * .15, .6), .025, 'composite_d')
        drum(M, 0, 0, .82, .27, .05, 'composite', 14)
        drum(M, 0, 0, .87, .235, .012, 'light', 14)
        drum(M, 0, 0, .882, .2, .07, 'glass_blue', 14)
        drum(M, 0, 0, .952, .24, .03, 'composite', 14)
        drum(M, 0, -.02, .982, .09, .06, 'composite_d', 10)
        gun(M, 0, -.04, 1.012, .24, -math.pi / 2, .03, 'composite_d', .024)
        ball(M, -.11, .09, .982, .065, 'composite', seg=10, rings=3)
        mast(M, .12, .1, .982, .34)


# ------------------------------------------------------------------ library
def build_library(e, M):
    ground(M, GROUND[e])
    if e == 1:
        B(M, 0, .04, .012, .78, .54, .05, 'marble')
        B(M, 0, .11, .062, .66, .34, .3, 'ant_lime')
        colonnade(M, [-.3 + i * .12 for i in range(6)], -.13, .062, .3, .022)
        B(M, 0, .0, .362, .72, .34, .045, 'marble')
        gable(M, 0, .09, .407, .72, .48, .14, 'terracotta', 'marble', over=.03)
        B(M, 0, -.17, .362, .26, .06, .045, 'marble')
        gable(M, 0, -.17, .407, .26, .06, .09, 'terracotta', 'marble', along_x=False, over=.02)
        on_face(M, 0, .11, .66, .34, '-y', 0, .062, .11, .18, 'dark')
        for x in (-.21, .21):
            on_face(M, 0, .11, .66, .34, '-y', x, .12, .075, .1, 'dark')
        steps(M, 0, -.24, .4)
        for x in (-.33, .33):
            B(M, x, -.28, .012, .07, .07, .08, 'marble')
            cyl(M, (x, -.28, .092), .018, .09, M_('copper'), 8)
            ball(M, x, -.28, .2, .022, 'copper', seg=8, squash=1)
    elif e == 2:
        B(M, 0, .06, .012, .66, .36, .36, 'stone')
        for x in (-.33, -.11, .11, .33):
            for s in (-1, 1):
                solid(M, x, .06 + s * .2, .012, .05, .08, .04, .035, .3, 'stone_dark', shift=(0, -s * .022))
        for x in (-.22, 0, .22):
            on_face(M, 0, .06, .66, .36, '-y', x, .1, .07, .18, 'glass')
            solid(M, x, -.125, .28, .07, .012, .006, .012, .055, 'glass')
            on_face(M, 0, .06, .66, .36, '+y', x, .1, .07, .18, 'glass')
        gable(M, 0, .06, .372, .66, .36, .26, 'roof_slate', 'stone', over=.02)
        drum(M, -.36, -.14, .012, .09, .52, 'stone', 10)
        cone(M, -.36, -.14, .532, .115, .24, 'roof_slate', 10)
        B(M, .16, -.14, .012, .14, .05, .2, 'stone_light')
        on_face(M, .16, -.14, .14, .05, '-y', 0, .012, .07, .13, 'wood')
        gable(M, .16, -.14, .212, .14, .05, .08, 'roof_slate', 'stone', along_x=False, over=.014)
    elif e == 4:
        B(M, 0, .05, .012, .76, .46, .04, 'stone_dark')
        B(M, 0, .05, .052, .72, .42, .32, 'brick')
        for x in (-.31, -.19, -.07, .07, .19, .31):
            on_face(M, 0, .05, .72, .42, '-y', x, .1, .06, .2, 'stone_light', out=.003)
            on_face(M, 0, .05, .72, .42, '-y', x, .11, .042, .18, 'glass', out=.007)
        windows(M, 0, .05, .72, .42, .12, 3, .05, .18, frame='stone_light', faces=('+x', '-x'))
        band(M, 0, .05, .72, .42, .372, .03, 'stone_light', out=.016)
        hip(M, 0, .05, .402, .72, .42, .1, 'roof_slate', over=.02, ridge=.7)
        B(M, 0, .05, .45, .34, .22, .1, 'glass')
        for x in (-.17, -.085, 0, .085, .17):
            for y in (-.06, .16):
                B(M, x, y, .45, .012, .012, .1, 'iron', bevel=0)
        hip(M, 0, .05, .55, .34, .22, .09, 'glass', over=.012)
        cyl(M, (0, .05, .63), .012, .09, M_('iron'), 6)
        B(M, 0, -.18, .012, .18, .05, .3, 'stone_light')
        on_face(M, 0, -.18, .18, .05, '-y', 0, .052, .085, .17, 'dark')
        gable(M, 0, -.18, .312, .18, .05, .07, 'roof_slate', 'stone_light', along_x=False, over=.016)
        steps(M, 0, -.23, .24, 2, 'stone_light')
        for x in (-.34, .34):
            B(M, x, -.3, .012, .012, .012, .16, 'iron', bevel=0)
            ball(M, x, -.3, .172, .022, 'lamp', seg=8, squash=1)
    elif e == 5:
        B(M, 0, .06, .012, .7, .42, .44, 'concrete')
        for i in range(10):
            x = -.3 + i * .067
            on_face(M, 0, .06, .7, .42, '-y', x, .08, .03, .33, 'glass')
            B(M, x + .033, -.175, .06, .016, .05, .39, 'concrete', bevel=0)
        for z in (.12, .24, .36):
            windows(M, 0, .06, .7, .42, z, 3, .1, .05, faces=('+x', '-x'))
        flat(M, 0, .06, .452, .74, .46)
        B(M, .15, .1, .46, .2, .16, .07, 'concrete_dark')
        B(M, 0, -.24, .012, .4, .14, .025, 'concrete')
        B(M, 0, -.21, .13, .26, .1, .018, 'concrete_dark')
        for x in (-.11, .11):
            B(M, x, -.25, .012, .014, .014, .12, 'steel', bevel=0)
    else:
        for i, (dx, dy, w) in enumerate(((0, 0, .66), (.07, -.04, .6), (-.06, .02, .56), (.04, -.02, .48), (-.02, .02, .36))):
            z = .012 + i * .13
            B(M, dx, .06 + dy, z, w - .05, w * .62 - .05, .1, 'glass_blue', bevel=0)
            B(M, dx, .06 + dy, z + .1, w, w * .62, .03, 'composite')
            B(M, dx, .06 + dy - w * .31 - .002, z + .112, w * .94, .006, .008, 'light', bevel=0)
            if i % 2 == 0:
                B(M, dx - w * .2, .06 + dy - w * .31 + .03, z + .13, w * .35, .04, .022, 'green', bevel=0)
        solid(M, -.02, .08, .662, .3, .18, .3, .02, .08, 'solar', top='composite', shift=(0, .07))
        for x in (-.3, .3):
            B(M, x, -.27, .012, .1, .1, .03, 'composite')
            ball(M, x, -.27, .042, .045, 'green', seg=8, rings=2, squash=.9)
        B(M, 0, -.27, .012, .24, .1, .006, 'composite', bevel=0)


# ------------------------------------------------------------------ university
def build_university(e, M):
    ground(M, GROUND[e], .94, .9)
    if e == 1:
        # a stoa round a court with a round temple
        for x, y, w, d in ((0, .33, .84, .18), (-.35, -.03, .16, .52), (.35, -.03, .16, .52)):
            B(M, x + (math.copysign(.04, x) if x else 0), y + (.03 if not x else 0), .012, w - (.07 if x else 0), d - .06, .22, 'ant_lime')
            gable(M, x, y, .232, w, d, .08, 'terracotta', 'ant_lime', along_x=w > d, over=.02)
        colonnade(M, [-.25 + i * .1 for i in range(6)], .24, .012, .22, .016)
        for y in (-.24, -.12, 0, .12):
            for x in (-.27, .27):
                column(M, x, y, .012, .22, .016)
        drum(M, 0, -.03, .012, .15, .045, 'marble', 16)
        for i in range(10):
            a = 2 * math.pi * i / 10
            column(M, .12 * math.cos(a), -.03 + .12 * math.sin(a), .057, .22, .014)
        drum(M, 0, -.03, .277, .145, .04, 'marble', 16)
        lathe_cone(M, 0, -.03, .317, .17, .02, .12, 'terracotta', 16)
        ball(M, 0, -.03, .44, .028, 'gold', seg=8, squash=1)
        for x in (-.2, .2):
            cyl(M, (x, -.33, .012), .016, .12, M_('marble'), 8)
    elif e == 2:
        # a college: four wings round a court, a gate tower in front
        for x, y, w, d in ((0, .31, .84, .2), (-.34, -.04, .18, .5), (.34, -.04, .18, .5)):
            B(M, x, y, .012, w, d, .22, 'stone')
            gable(M, x, y, .232, w, d, .12, 'roof_red', 'stone', along_x=w > d, over=.015)
            if w > d:
                windows(M, x, y, w, d, .09, 7, .035, .08, frame='stone_light', faces=('-y',))
            else:
                windows(M, x, y, w, d, .09, 2, .035, .08, frame='stone_light', faces=('+x', '-x'))
        for x in (-.24, .24):
            B(M, x, -.31, .012, .2, .09, .17, 'stone')
            gable(M, x, -.31, .182, .2, .09, .06, 'roof_red', 'stone', over=.012)
        B(M, 0, -.31, .012, .2, .18, .48, 'stone')
        on_face(M, 0, -.31, .2, .18, '-y', 0, .012, .085, .14, 'dark')
        windows(M, 0, -.31, .2, .18, .25, 1, .06, .1, frame='stone_light', faces=('-y', '+x', '-x'))
        band(M, 0, -.31, .2, .18, .49, .03, 'stone_light', out=.014)
        for sx in (-1, 1):
            for sy in (-1, 1):
                drum(M, sx * .1, -.31 + sy * .09, .52, .028, .09, 'stone_light', 8)
                cone(M, sx * .1, -.31 + sy * .09, .61, .036, .08, 'roof_slate', 8)
        hip(M, 0, -.31, .52, .15, .13, .14, 'roof_slate', over=.01)
        B(M, 0, 0, .012, .4, .36, .006, 'turf', bevel=0)
    elif e == 4:
        B(M, 0, .2, .012, .82, .28, .3, 'brick')
        for x in (-.32, .32):
            B(M, x, -.08, .012, .18, .3, .25, 'brick')
            gable(M, x, -.08, .262, .18, .3, .1, 'roof_slate', 'brick', along_x=False, over=.015)
            windows(M, x, -.08, .18, .3, .07, 2, .035, .07, frame='stone_light', faces=('-y', '+x', '-x'))
            windows(M, x, -.08, .18, .3, .17, 2, .035, .06, frame='stone_light', faces=('-y',))
        for z in (.07, .19):
            windows(M, 0, .2, .82, .28, z, 9, .034, .075, frame='stone_light', faces=('-y',))
        band(M, 0, .2, .82, .28, .312, .022, 'stone_light', out=.012)
        gable(M, 0, .2, .334, .82, .28, .13, 'roof_slate', 'brick')
        B(M, 0, .06, .012, .2, .08, .46, 'brick_dk')
        gable(M, 0, .06, .472, .2, .08, .11, 'roof_slate', 'stone_light', along_x=False, over=.018)
        on_face(M, 0, .06, .2, .08, '-y', 0, .012, .09, .14, 'dark')
        on_face(M, 0, .06, .2, .08, '-y', 0, .32, .09, .09, 'stone_light')
        on_face(M, 0, .06, .2, .08, '-y', 0, .332, .066, .066, 'render_w', out=.007)
        on_face(M, 0, .06, .2, .08, '-y', 0, .36, .007, .03, 'dark', out=.009)
        cyl(M, (0, .2, .45), .05, .12, M_('stone_light'), 8)
        cone(M, 0, .2, .57, .07, .12, 'copper', 8)
        for x in (-.3, .3):
            chimney(M, x, .24, .42, .11)
        B(M, 0, -.17, .012, .42, .26, .006, 'turf', bevel=0)
        B(M, 0, -.17, .012, .05, .28, .008, 'stone_light', bevel=0)
    elif e == 5:
        B(M, -.06, -.02, .012, .7, .3, .17, 'concrete')
        band(M, -.06, -.02, .7, .3, .055, .075, 'glass', out=.003)
        for i in range(-4, 5):
            on_face(M, -.06, -.02, .7, .3, '-y', i * .08, .055, .012, .075, 'concrete', out=.008)
        flat(M, -.06, -.02, .182, .73, .33)
        B(M, .18, .24, .012, .34, .2, .68, 'render_w')
        for i in range(6):
            band(M, .18, .24, .34, .2, .06 + i * .105, .048, 'glass', out=.003)
        flat(M, .18, .24, .692, .36, .22)
        B(M, .24, .26, .7, .1, .08, .06, 'concrete_dark')
        B(M, -.24, .24, .012, .3, .2, .13, 'brick')
        flat(M, -.24, .24, .142, .32, .22)
        windows(M, -.24, .24, .3, .2, .06, 4, .045, .06, faces=('-y', '-x'))
        B(M, -.06, -.3, .012, .5, .18, .006, 'turf', bevel=0)
        for x in (-.26, .14):
            ball(M, x, -.3, .012, .05, 'green', seg=8, rings=2, squash=1)
        B(M, -.06, -.3, .018, .05, .18, .004, 'concrete', bevel=0)
    else:
        ring_wall(M, 0, .02, .2, .36, .012, .24, .24, 'composite', seg=24, top='composite_d')
        ring_wall(M, 0, .02, .358, .366, .08, .09, .09, 'glass_blue', seg=24)
        ring_wall(M, 0, .02, .194, .202, .08, .09, .09, 'glass_blue', seg=24)
        ring_wall(M, 0, .02, .36, .368, .215, .012, .012, 'light', seg=24)
        ring_wall(M, 0, .02, .23, .33, .252, .012, .035, 'solar', seg=24, a0=-.3, a1=math.pi + .3)
        B(M, 0, .02, .012, .2, .2, .18, 'glass_blue')
        ball(M, 0, .02, .19, .14, 'glass_blue', seg=14, rings=3, squash=.8)
        for i in range(6):
            a = math.pi * i / 6
            box(M, (0, .02, .3), (.01, .01, .012), M_('composite'), bevel=0, rot=a)
        B(M, .25, .31, .012, .15, .13, .56, 'composite')
        for z in (.14, .27, .4, .5):
            band(M, .25, .31, .15, .13, z, .035, 'glass_blue', out=.003)
        solid(M, .25, .31, .572, .17, .15, .17, .01, .06, 'solar', top='composite', shift=(0, .06))
        B(M, 0, -.39, .012, .1, .14, .006, 'composite', bevel=0)
        for x in (-.32, .32):
            for y in (-.34,):
                B(M, x, y, .012, .1, .1, .03, 'composite')
                ball(M, x, y, .042, .048, 'green', seg=8, rings=2, squash=.9)


# ------------------------------------------------------------------ great library (a wonder)
def build_great(e, M):
    ground(M, GROUND[e], .94, .9)
    if e == 1:
        for i, (w, d) in enumerate(((.86, .68), (.8, .62), (.74, .56))):
            B(M, 0, .06, .012 + i * .03, w, d, .03, 'marble')
        B(M, 0, .1, .102, .5, .34, .34, 'ant_lime')
        colonnade(M, [-.3 + i * .1 for i in range(7)], -.17, .102, .34, .022)
        for y in (-.05, .07, .19, .3):
            for x in (-.3, .3):
                column(M, x, y, .102, .34, .022)
        B(M, 0, .06, .442, .68, .54, .05, 'marble')
        band(M, 0, .06, .68, .54, .475, .016, 'gold', out=.006)
        gable(M, 0, .06, .492, .68, .54, .18, 'terracotta', 'marble', over=.035, along_x=False)
        B(M, 0, -.23, .66, .045, .045, .09, 'gold')
        for x in (-.39, .39):
            B(M, x, .14, .012, .14, .4, .2, 'ant_lime')
            gable(M, x, .14, .212, .14, .4, .07, 'terracotta', 'ant_lime', along_x=False, over=.015)
        on_face(M, 0, .1, .5, .34, '-y', 0, .102, .12, .2, 'dark')
        steps(M, 0, -.29, .34)
        for x in (-.3, .3):
            B(M, x, -.33, .012, .08, .08, .1, 'marble')
            ball(M, x, -.33, .112, .035, 'gold', seg=8, squash=1.3)
    elif e == 2:
        B(M, 0, .08, .012, .42, .6, .46, 'stone')
        for y in (-.16, -.02, .12, .26):
            for s in (-1, 1):
                solid(M, s * .25, y, .012, .08, .05, .035, .04, .36, 'stone_dark', shift=(-s * .022, 0))
                on_face(M, 0, .08, .42, .6, '+x' if s > 0 else '-x', y - .08 + .07, .14, .06, .22, 'glass')
        gable(M, 0, .08, .472, .42, .6, .3, 'roof_slate', 'stone', along_x=False, over=.02)
        for x in (-.25, .25):
            B(M, x, -.24, .012, .17, .17, .76, 'stone')
            band(M, x, -.24, .17, .17, .5, .022, 'stone_light', out=.012)
            band(M, x, -.24, .17, .17, .76, .028, 'stone_light', out=.016)
            windows(M, x, -.24, .17, .17, .58, 1, .05, .12, frame='stone_light', faces=('-y', '+x', '-x'))
            solid(M, x, -.24, .8, .17, .17, .008, .008, .34, 'roof_slate')
        on_face(M, 0, -.21, .32, .02, '-y', 0, .012, .13, .2, 'stone_light', out=.004)
        on_face(M, 0, -.21, .32, .02, '-y', 0, .012, .09, .17, 'dark', out=.008)
        B(M, 0, -.215, .3, .14, .012, .14, 'stone_light')
        B(M, 0, -.222, .318, .1, .006, .104, 'glass', bevel=.02)
        cyl(M, (0, .08, .72), .03, .16, M_('stone_light'), 8)
        cone(M, 0, .08, .88, .05, .2, 'copper', 8)
    elif e == 4:
        B(M, 0, .08, .012, .84, .56, .05, 'stone_dark')
        B(M, 0, .1, .062, .76, .46, .32, 'brick')
        windows(M, 0, .1, .76, .46, .14, 9, .04, .15, frame='stone_light', faces=('+x', '-x'))
        for x in (-.32, -.24, .24, .32):
            on_face(M, 0, .1, .76, .46, '-y', x, .11, .045, .19, 'stone_light', out=.003)
            on_face(M, 0, .1, .76, .46, '-y', x, .12, .03, .17, 'glass', out=.007)
        band(M, 0, .1, .76, .46, .38, .035, 'stone_light', out=.018)
        flat(M, 0, .1, .415, .78, .48, rim='stone_light', floor='roof_slate')
        B(M, 0, -.17, .062, .36, .1, .02, 'stone_light')
        colonnade(M, [-.15, -.09, -.03, .03, .09, .15], -.2, .082, .26, .015, 'stone_light')
        B(M, 0, -.16, .342, .36, .12, .04, 'stone_light')
        gable(M, 0, -.16, .382, .36, .12, .11, 'roof_slate', 'stone_light', along_x=False, over=.01)
        drum(M, 0, .12, .42, .2, .15, 'stone_light', 18)
        for i in range(12):
            a = 2 * math.pi * i / 12
            box(M, (.202 * math.cos(a), .12 + .202 * math.sin(a), .5), (.012, .04, .09), M_('glass'), bevel=0, rot=a)
        drum(M, 0, .12, .57, .215, .025, 'stone', 18)
        ball(M, 0, .12, .595, .19, 'copper', seg=18, rings=5, squash=.95)
        drum(M, 0, .12, .755, .05, .07, 'stone_light', 10)
        cone(M, 0, .12, .825, .065, .09, 'gold', 10)
        steps(M, 0, -.26, .42, 3, 'stone_light')
    elif e == 5:
        # a broad block with a front of tall fins like books on a shelf, one stack tower behind
        B(M, 0, .03, .012, .86, .6, .06, 'concrete_dark')
        x, y, w, d = 0, .05, .78, .46
        B(M, x, y, .072, w, d, .34, 'concrete')
        on_face(M, x, y, w, d, '-y', 0, .09, w - .06, .29, 'glass', out=.003)
        for i in range(14):
            fx = -.36 + i * .0554
            B(M, fx, y - d / 2 - .032, .072, .016, .06, .36, 'render_w', bevel=0)
        B(M, x, y - d / 2 - .03, .432, w + .04, .09, .035, 'concrete')
        for z in (.13, .23, .33):
            windows(M, x, y, w, d, z, 4, .07, .05, faces=('+x', '-x'))
        flat(M, x, y, .412, w + .03, d + .03)
        B(M, -.17, .14, .42, .26, .2, .34, 'render_w')
        for i in range(8):
            on_face(M, -.17, .14, .26, .2, '-y', -.105 + i * .03, .45, .012, .28, 'glass')
        flat(M, -.17, .14, .76, .28, .22)
        solid(M, .18, .06, .42, .24, .2, .02, .02, .11, 'glass')
        on_face(M, x, y - .03, w, d, '-y', 0, .072, .12, .13, 'dark', out=.004)
        B(M, 0, -.245, .2, .24, .08, .018, 'concrete_dark')
        steps(M, 0, -.29, .4, 3, 'concrete')
        for x in (-.38, .4):
            B(M, x, -.34, .012, .012, .012, .26, 'steel', bevel=0)
    else:
        B(M, 0, .06, .012, .86, .68, .06, 'composite')
        band(M, 0, .06, .86, .68, .035, .012, 'light', out=.003)
        base = .66
        for i in range(6):
            s = base - i * .1
            z = .072 + i * .11
            solid(M, 0, .08, z, s, s * .8, s - .07, (s - .07) * .8, .09, 'glass_blue', top='composite')
            B(M, 0, .08, z + .09, s - .05, (s - .05) * .8, .02, 'composite')
            B(M, 0, .08 - (s - .05) * .4 - .002, z + .095, (s - .05) * .9, .006, .008, 'light', bevel=0)
        solid(M, 0, .08, .732, .1, .08, .008, .008, .16, 'glass_blue')
        ball(M, 0, .08, .89, .03, 'light', seg=8, squash=1)
        for x in (-.37, .37):
            solid(M, x, -.02, .072, .07, .07, .03, .03, .5, 'composite')
            drum(M, x, -.02, .572, .035, .018, 'light', 8)
            ball(M, x, -.02, .59, .03, 'composite_d', seg=8, squash=1)
        for x in (-.28, .28):
            B(M, x, -.34, .012, .16, .1, .03, 'composite')
            for dx in (-.04, .04):
                ball(M, x + dx, -.34, .042, .038, 'green', seg=8, rings=2, squash=1)
        B(M, 0, -.36, .012, .2, .14, .006, 'composite', bevel=0)


# ------------------------------------------------------------------ arena
def build_arena(e, M):
    ground(M, {2: 'dirt', 3: 'cobble', 4: 'cobble', 5: 'concrete_dark', 6: 'composite_d'}[e], .94, .92)
    if e == 2:
        # a tilting ground: palisade, wooden stands and tents
        B(M, 0, 0, .012, .7, .44, .006, 'arena_sand', bevel=0)
        B(M, 0, 0, .018, .5, .014, .05, 'wood', bevel=0)
        for i in range(25):
            x = -.42 + i * .035
            for y in (-.27, .27):
                cyl(M, (x, y, .012), .012, .075, M_('wood'), 5)
        for i in range(14):
            y = -.24 + i * .037
            for x in (-.42, .42):
                cyl(M, (x, y, .012), .012, .075, M_('wood'), 5)
        for k in range(3):
            B(M, 0, .31 + k * .045, .012, .56, .05, .06 + k * .05, 'econ_planks', bevel=0)
        for x in (-.28, 0, .28):
            B(M, x, .42, .012, .016, .016, .3, 'wood', bevel=0)
        solid(M, 0, .37, .28, .64, .2, .64, .01, .06, 'roof_red', shift=(0, .07))
        for x, y, m in ((-.3, -.37, 'linen'), (0, -.37, 'wine'), (.3, -.37, 'linen')):
            drum(M, x, y, .012, .07, .08, m, 8)
            cone(M, x, y, .092, .085, .09, m, 8)
            mast(M, x, y, .18, .09, .05)
    elif e == 3:
        # a closed round house with a roofed gallery
        B(M, 0, 0, .012, .24, .14, .006, 'arena_sand', bevel=0)
        drum(M, 0, 0, .012, .22, .008, 'arena_sand', 20)
        ring_wall(M, 0, 0, .24, .4, .012, .12, .26, 'econ_planks', seg=20)
        ring_wall(M, 0, 0, .385, .41, .012, .34, .34, 'render', seg=20, top='stone_light')
        ring_wall(M, 0, 0, .28, .43, .34, .11, .035, 'roof_slate', seg=20)
        ring_wall(M, 0, 0, .405, .42, .17, .018, .018, 'stone_light', seg=20)
        for i in range(20):
            a = 2 * math.pi * (i + .5) / 20
            r = .41 * math.cos(math.pi / 20)
            for z in (.11, .26):
                box(M, (r * math.cos(a), r * math.sin(a), z), (.01, .045, .075), M_('dark'), bevel=0, rot=a)
            column(M, .25 * math.cos(a), .25 * math.sin(a), .13, .22, .008, 'wood', 5)
        B(M, 0, -.41, .012, .16, .07, .34, 'render')
        on_face(M, 0, -.41, .16, .07, '-y', 0, .012, .08, .14, 'dark')
        gable(M, 0, -.41, .352, .16, .07, .08, 'roof_slate', 'render', along_x=False, over=.016)
        mast(M, 0, -.41, .43, .15)
    elif e == 4:
        # a brick ground with a pitch and iron roofed stands
        B(M, 0, 0, .012, .5, .36, .006, 'turf', bevel=0)
        for x in (-.25, 0, .25):
            B(M, x, 0, .018, .006, .36, .002, 'white', bevel=0)
        for s in (-1, 1):
            for k in range(3):
                B(M, 0, s * (.21 + k * .04), .012, .6, .042, .05 + k * .045, 'concrete', bevel=0)
            B(M, 0, s * .355, .012, .66, .045, .24, 'brick')
            for x in (-.3, -.1, .1, .3):
                B(M, x, s * .23, .012, .012, .012, .27, 'iron', bevel=0)
            solid(M, 0, s * .29, .27, .66, .18, .66, .005, .05, 'roof_slate', shift=(0, s * .08))
        for s in (-1, 1):
            B(M, s * .37, 0, .012, .08, .52, .17, 'brick')
            windows(M, s * .37, 0, .08, .52, .07, 5, .04, .07, frame='stone_light', faces=('+x' if s > 0 else '-x',))
        for x in (-.28, -.14, 0, .14, .28):
            on_face(M, 0, -.355, .66, .045, '-y', x, .06, .05, .11, 'dark')
        for s in (-1, 1):
            B(M, s * .25, 0, .018, .006, .12, .06, 'white', bevel=0)
        chimney_stack(M, -.39, .38, .5)
        mast(M, .39, -.37, .012, .5)
    elif e == 5:
        # a concrete bowl with four floodlight masts
        drum(M, 0, 0, .012, .2, .006, 'turf', 24)
        B(M, 0, 0, .018, .006, .34, .002, 'white', bevel=0)
        ring_wall(M, 0, 0, .2, .38, .012, .06, .27, 'concrete', seg=24, top='concrete_dark')
        ring_wall(M, 0, 0, .26, .265, .012, .13, .13, 'blue', seg=24)
        ring_wall(M, 0, 0, .32, .325, .012, .21, .21, 'white', seg=24)
        ring_wall(M, 0, 0, .375, .39, .012, .3, .3, 'concrete', seg=24)
        for i in range(24):
            a = 2 * math.pi * (i + .5) / 24
            r = .39 * math.cos(math.pi / 24)
            box(M, (r * math.cos(a), r * math.sin(a), .17), (.012, .04, .16), M_('glass'), bevel=0, rot=a)
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * .38, sy * .37
                strut(M, (x, y, 0), (x * .96, y * .96, .62), .012, 'steel')
                box(M, (x * .95, y * .95, .65), (.11, .02, .07), M_('lamp'), bevel=0, rot=math.atan2(y, x) + math.pi / 2)
        mast(M, 0, -.42, .012, .42, .09)
    else:
        # a bowl wrapped in glass under a floating ring roof
        drum(M, 0, 0, .012, .2, .006, 'turf', 24)
        ring_wall(M, 0, 0, .2, .36, .012, .06, .24, 'composite_d', seg=24, top='composite')
        ring_wall(M, 0, 0, .37, .39, .012, .28, .28, 'glass_blue', seg=24)
        ring_wall(M, 0, 0, .388, .4, .09, .014, .014, 'composite', seg=24)
        ring_wall(M, 0, 0, .388, .4, .19, .014, .014, 'composite', seg=24)
        ring_wall(M, 0, 0, .24, .43, .39, .02, .045, 'composite', seg=24, top='composite')
        ring_wall(M, 0, 0, .236, .246, .395, .012, .012, 'light', seg=24)
        ring_wall(M, 0, 0, .3, .39, .436, .006, .012, 'solar', seg=24)
        for i in range(8):
            a = 2 * math.pi * i / 8 + .2
            strut(M, (.45 * math.cos(a), .45 * math.sin(a), 0), (.4 * math.cos(a), .4 * math.sin(a), .42), .014, 'composite')
        for i in range(3):
            a = 2 * math.pi * i / 3 - .5
            x, y = .41 * math.cos(a), .41 * math.sin(a)
            strut(M, (x, y, .42), (x * 1.02, y * 1.02, .6), .007, 'composite_d')
            ball(M, x * 1.02, y * 1.02, .6, .022, 'light', seg=8, squash=1)
        B(M, 0, -.4, .012, .18, .06, .13, 'composite')
        on_face(M, 0, -.4, .18, .06, '-y', 0, .012, .12, .09, 'dark')
        B(M, 0, -.43, .142, .22, .05, .014, 'light', bevel=0)
        mast(M, -.2, -.42, .012, .34, .09)


# ------------------------------------------------------------------ fortress (from era II on: the base model)
def bastion(M, sx, sy, r, h, m, top):
    """a pointed bastion at a corner"""
    bm = M.bm
    pts = [(sx * (r - .14), sy * r), (sx * (r + .1), sy * (r + .1)), (sx * r, sy * (r - .14)), (sx * (r - .12), sy * (r - .12))]
    a = [bm.verts.new((x, y, .012)) for x, y in pts]
    b = [bm.verts.new((x * .965, y * .965, .012 + h)) for x, y in pts]
    tag(M, [bm.faces.new([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]]) for i in range(4)], M_(m))
    tag(M, [bm.faces.new(b)], M_(top))


def build_fortress(e, M):
    ground(M, {3: 'dirt', 4: 'dirt', 5: 'concrete_dark', 6: 'composite_d'}[e], .94, .94)
    if e == 3:
        r = .33
        for x, y, w, d in ((0, r, .5, .09), (0, -r, .5, .09), (-r, 0, .09, .5), (r, 0, .09, .5)):
            solid(M, x, y, .012, w + (.02 if w > d else .05), d + (.05 if w > d else .02), w, d, .17, 'brick')
            B(M, x, y, .182, w, d, .025, 'stone_light', bevel=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                bastion(M, sx, sy, r, .2, 'brick', 'stone_light')
                gun(M, sx * .34, sy * .34, .235, .12, math.atan2(sy, sx), 0, 'iron', .016)
        B(M, 0, .08, .012, .32, .18, .2, 'render')
        hip(M, 0, .08, .212, .32, .18, .13, 'roof_slate', over=.02)
        windows(M, 0, .08, .32, .18, .1, 5, .03, .055, frame='stone_light', faces=('-y',))
        for x in (-.17, .17):
            B(M, x, -.13, .012, .12, .14, .14, 'render')
            hip(M, x, -.13, .152, .12, .14, .09, 'roof_slate', over=.015)
        B(M, 0, -.34, .012, .13, .12, .26, 'stone_light')
        on_face(M, 0, -.34, .13, .12, '-y', 0, .012, .07, .13, 'dark')
        hip(M, 0, -.34, .272, .13, .12, .1, 'roof_slate', over=.015)
        mast(M, 0, .08, .33, .26, .1)
    elif e == 4:
        r = .34
        for i in range(6):
            a, b = math.pi / 3 * i, math.pi / 3 * (i + 1)
            pass
        ring_wall(M, 0, 0, .3, .45, .012, .19, .13, 'brick', seg=6, top='sod')
        ring_wall(M, 0, 0, .29, .31, .012, .23, .23, 'brick_dk', seg=6, top='stone_light')
        for i in range(6):
            a = math.pi / 3 * (i + .5)
            for off in (-.09, .09):
                x = .39 * math.cos(a) - off * math.sin(a)
                y = .39 * math.sin(a) + off * math.cos(a)
                box(M, (x, y, .115), (.016, .03, .045), M_('dark'), bevel=0, rot=a)
            gun(M, .3 * math.cos(a), .3 * math.sin(a), .26, .15, a, .0, 'iron', .016)
        drum(M, 0, 0, .012, .17, .28, 'brick', 16)
        drum(M, 0, 0, .292, .185, .035, 'stone_light', 16)
        for i in range(10):
            a = 2 * math.pi * i / 10
            box(M, (.171 * math.cos(a), .171 * math.sin(a), .19), (.012, .035, .075), M_('dark'), bevel=0, rot=a)
        drum(M, 0, 0, .327, .1, .07, 'iron', 14)
        ball(M, 0, 0, .397, .095, 'iron', seg=14, squash=.55)
        for dy in (-.025, .025):
            strut(M, (0, dy, .375), (0 + dy * .3, -.24, .385), .016, 'iron')
        B(M, 0, -.42, .012, .14, .07, .17, 'stone_light')
        on_face(M, 0, -.42, .14, .07, '-y', 0, .012, .07, .12, 'dark')
        chimney_stack(M, -.13, .17, .48)
        mast(M, .12, .1, .327, .34, .1)
    elif e == 5:
        for x, y, w, d in ((0, .37, .74, .09), (-.37, 0, .09, .66), (.37, 0, .09, .66), (-.24, -.37, .26, .09), (.24, -.37, .26, .09)):
            solid(M, x, y, .012, w, d, w - .03, d - .03, .15, 'concrete')
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * .35, sy * .35
                solid(M, x, y, .012, .2, .2, .16, .16, .21, 'concrete_dark')
                for face in (('+x' if sx > 0 else '-x'), ('+y' if sy > 0 else '-y')):
                    on_face(M, x, y, .18, .18, face, 0, .14, .09, .025, 'dark', out=.006)
                drum(M, x, y, .222, .065, .045, 'olive', 10)
                for d_ in (-.018, .018):
                    a = math.atan2(sy, sx)
                    gun(M, x - d_ * math.sin(a), y + d_ * math.cos(a), .248, .16, a, .02, 'dark', .009)
        B(M, 0, .06, .012, .36, .28, .2, 'concrete')
        on_face(M, 0, .06, .36, .28, '-y', 0, .012, .09, .11, 'dark')
        for x in (-.12, .12):
            on_face(M, 0, .06, .36, .28, '-y', x, .12, .08, .025, 'dark')
        flat(M, 0, .06, .212, .4, .32)
        B(M, -.08, .1, .22, .14, .12, .1, 'concrete_dark')
        cyl(M, (-.08, .1, .32), .007, .24, M_('steel'), 5)
        strut(M, (.09, .08, .22), (.09, .08, .3), .012, 'steel')
        ball(M, .09, .08, .3, .065, 'sheet', seg=12, squash=.45)
        truck(M, -.12, -.2, 'olive', .2)
        truck(M, .14, -.22, 'olive', .18)
        for i in range(5):
            B(M, -.11 + i * .055, -.43, .012, .05, .035, .03, 'sandbag', bevel=.01)
        mast(M, .12, .14, .22, .4, .1)
    else:
        for x, y, w, d in ((0, .37, .74, .08), (-.37, 0, .08, .66), (.37, 0, .08, .66), (-.24, -.37, .26, .08), (.24, -.37, .26, .08)):
            solid(M, x, y, .012, w, d, w - .025, d - .025, .17, 'composite')
            B(M, x, y, .182, w - .05, d - .05, .012, 'light', bevel=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * .36, sy * .36
                solid(M, x, y, .012, .19, .19, .12, .12, .34, 'composite_d')
                drum(M, x, y, .352, .085, .03, 'composite', 12)
                ball(M, x, y, .382, .06, 'composite', seg=12, squash=.75)
                a = math.atan2(sy, sx)
                gun(M, x, y, .41, .14, a, .02, 'composite_d', .014)
                drum(M, x, y, .3, .072, .014, 'light', 12)
        B(M, 0, .08, .012, .36, .28, .24, 'composite')
        band(M, 0, .08, .36, .28, .09, .05, 'glass_blue', out=.003)
        flat(M, 0, .08, .252, .39, .31, rim='composite', floor='composite_d')
        solid(M, 0, .1, .262, .2, .18, .13, .12, .2, 'composite')
        drum(M, 0, .1, .462, .09, .018, 'light', 12)
        ball(M, 0, .1, .48, .08, 'composite', seg=12, squash=.9)
        cyl(M, (0, .1, .55), .008, .16, M_('steel'), 5)
        for x in (-.08, .08):
            B(M, x, -.37, .012, .04, .1, .24, 'composite_d')
            B(M, x, -.37, .252, .045, .105, .012, 'light', bevel=0)
        truck(M, -.13, -.2, 'composite', .2)
        truck(M, .14, -.2, 'composite_d', .2)
        mast(M, .13, .15, .262, .42, .1)


# ------------------------------------------------------------------ harbour: the quay behind, the pier to the sea (-y)
def quay(M, m, edge, pier, pw=.2):
    B(M, 0, .17, 0, .9, .52, .045, m)
    B(M, 0, -.09, 0, .9, .02, .055, edge)
    B(M, .02, -.27, .022, pw, .36, .024, pier)
    for y in (-.14, -.3, -.44):
        for x in (.02 - pw / 2, .02 + pw / 2):
            cyl(M, (x, y, 0), .016, .065, M_('wood' if pier in ('econ_planks', 'wood') else 'concrete_dark'), 6)


def boat(M, x, y, m, length=.22, w=.08):
    solid(M, x, y, .0, w * .6, length * .8, w, length, .05, m)
    B(M, x, y, .05, w * .7, length * .6, .006, 'econ_planks', bevel=0)


def build_harbour(e, M):
    if e == 1:
        quay(M, 'ant_stone', 'ant_stone_d', 'econ_planks')
        B(M, -.18, .23, .045, .42, .26, .17, 'ant_lime')
        gable(M, -.18, .23, .215, .42, .26, .1, 'terracotta', 'ant_lime', over=.035)
        for x in (-.32, -.18, -.04):
            on_face(M, -.18, .23, .42, .26, '-y', x + .18, .045, .08, .11, 'dark')
        for i in range(7):
            x = -.4 + i * .055
            cyl(M, (x, .0, .045), .02, .05, M_('ant_mud'), 7)
            cyl(M, (x, .0, .095), .009, .022, M_('ant_mud'), 7)
        for x in (.2, .34):
            strut(M, (x, .12, .045), (.27, .06, .36), .012, 'wood')
        strut(M, (.27, .06, .36), (.27, -.14, .3), .009, 'wood')
        strut(M, (.27, -.14, .3), (.27, -.14, .16), .003, 'rope')
        B(M, .27, -.14, .11, .07, .07, .05, 'sack', bevel=.012)
        boat(M, -.22, -.3, 'wood', .28, .09)
        B(M, -.22, -.3, .05, .012, .012, .25, 'pole', bevel=0)
        B(M, -.22, -.3, .16, .14, .006, .11, 'sail', bevel=0)
    elif e == 3:
        quay(M, 'cobble', 'stone', 'econ_planks')
        B(M, -.2, .24, .045, .38, .26, .24, 'render')
        band(M, -.2, .24, .38, .26, .285, .02, 'stone_light', out=.012)
        hip(M, -.2, .24, .305, .38, .26, .14, 'roof_slate', over=.025)
        windows(M, -.2, .24, .38, .26, .19, 4, .035, .06, frame='stone_light', faces=('-y', '+x'))
        for x in (-.11, .01):
            on_face(M, -.2, .24, .38, .26, '-y', x + .05, .045, .08, .1, 'wood')
        for x, y in ((-.38, .0), (-.32, .03), (-.26, -.01), (.38, .3)):
            barrel(M, x, y, .045)
        # a treadwheel crane
        drum(M, .26, .14, .045, .075, .2, 'econ_planks', 10)
        cone(M, .26, .14, .245, .095, .1, 'roof_slate', 10)
        strut(M, (.26, .14, .28), (.16, -.16, .42), .014, 'wood')
        strut(M, (.16, -.16, .42), (.16, -.16, .2), .003, 'rope')
        crate(M, .16, -.16, .065, .14)
        boat(M, -.23, -.3, 'wood', .3, .11)
        for x, h in ((-.34, .3), (-.2, .38)):
            pass
        B(M, -.23, -.34, .05, .012, .012, .34, 'pole', bevel=0)
        B(M, -.23, -.34, .17, .18, .006, .16, 'sail', bevel=0)
        B(M, -.23, -.23, .05, .01, .01, .24, 'pole', bevel=0)
        B(M, -.23, -.23, .14, .13, .006, .11, 'sail', bevel=0)
    elif e == 4:
        quay(M, 'cobble', 'brick_dk', 'econ_planks')
        B(M, -.2, .25, .045, .44, .26, .3, 'brick')
        for z in (.1, .21):
            windows(M, -.2, .25, .44, .26, z, 6, .03, .065, frame='stone_light', faces=('-y', '+x'))
        gable(M, -.2, .25, .345, .44, .26, .1, 'roof_slate', 'brick', over=.015)
        chimney_stack(M, -.39, .34, .55)
        # an iron crane
        drum(M, .27, .1, .045, .06, .05, 'stone_dark', 10)
        strut(M, (.27, .1, .09), (.27, .1, .36), .022, 'iron')
        strut(M, (.27, .1, .36), (.1, -.19, .4), .014, 'iron')
        strut(M, (.27, .1, .2), (.1, -.19, .4), .006, 'iron')
        B(M, .31, .16, .3, .08, .08, .06, 'iron')
        strut(M, (.1, -.19, .4), (.1, -.19, .2), .003, 'iron')
        crate(M, .1, -.19, .075, .13)
        for x, y in ((.35, .28), (.28, .31), (-.36, .03), (-.29, .01)):
            crate(M, x, y, .065, .045)
        solid(M, -.24, -.3, 0, .08, .28, .13, .36, .06, 'iron')
        B(M, -.24, -.28, .06, .09, .14, .055, 'render_w')
        cyl(M, (-.24, -.26, .11), .025, .13, M_('wine'), 8)
        cyl(M, (-.24, -.26, .225), .027, .025, M_('dark'), 8)
    elif e == 5:
        quay(M, 'concrete', 'concrete_dark', 'concrete')
        B(M, -.24, .28, .045, .36, .22, .14, 'sheet')
        solid(M, -.24, .28, .185, .38, .24, .38, .01, .05, 'sheet')
        on_face(M, -.24, .28, .36, .22, '-y', 0, .045, .12, .1, 'dark')
        for i, (x, y, z, m) in enumerate(((-.34, .05, .045, 'red'), (-.34, .05, .11, 'blue'), (-.2, .05, .045, 'olive'),
                                          (-.06, .05, .045, 'blue'), (-.06, .05, .11, 'white'))):
            B(M, x, y, z, .12, .08, .063, m)
        for x in (.12, .38):
            for y in (-.04, .26):
                strut(M, (x, y, .045), (x, y, .42), .014, 'hazard')
        for x in (.12, .38):
            B(M, x, .11, .42, .03, .34, .03, 'hazard')
        B(M, .25, -.06, .45, .3, .06, .035, 'hazard')
        B(M, .25, -.2, .45, .05, .3, .03, 'hazard')
        B(M, .25, .2, .45, .09, .09, .07, 'white')
        strut(M, (.25, -.3, .45), (.25, -.3, .2), .003, 'iron')
        B(M, .25, -.3, .14, .12, .08, .063, 'red')
        solid(M, -.25, -.3, 0, .09, .3, .15, .38, .06, 'red')
        B(M, -.25, -.18, .06, .11, .09, .09, 'white')
        for y in (-.37, -.3):
            B(M, -.25, y, .06, .11, .06, .045, 'blue' if y < -.33 else 'olive')
    else:
        quay(M, 'composite', 'composite_d', 'composite')
        B(M, .02, -.27, .047, .012, .34, .005, 'light', bevel=0)
        solar_hall(M, -.24, .28, .36, .2, .16)
        on_face(M, -.24, .28, .36, .2, '-y', 0, .045, .11, .09, 'dark', out=.008)
        for x, y, z, m in ((-.34, .05, .045, 'glass_blue'), (-.34, .05, .11, 'composite_d'), (-.2, .05, .045, 'composite'),
                           (-.06, .05, .045, 'composite_d'), (-.06, .05, .11, 'glass_blue')):
            B(M, x, y, z, .12, .08, .063, m)
        # a tall automated crane
        for x in (.12, .38):
            for y in (-.04, .24):
                strut(M, (x, y, .045), (x, y, .52), .014, 'composite')
        B(M, .25, .1, .52, .3, .32, .035, 'composite')
        B(M, .25, -.14, .555, .07, .62, .035, 'composite')
        B(M, .25, -.14, .547, .012, .6, .006, 'light', bevel=0)
        B(M, .25, .2, .59, .11, .11, .07, 'glass_blue')
        strut(M, (.25, -.33, .55), (.25, -.33, .22), .003, 'composite_d')
        B(M, .25, -.33, .16, .12, .08, .063, 'glass_blue')
        solid(M, -.25, -.3, 0, .09, .3, .16, .39, .06, 'composite')
        B(M, -.25, -.19, .06, .11, .09, .08, 'composite')
        B(M, -.25, -.19, .12, .116, .096, .018, 'glass_blue', bevel=0)
        for y in (-.38, -.31):
            B(M, -.25, y, .06, .11, .06, .045, 'composite_d')
        truck(M, .0, .2, 'composite', .17)


# ------------------------------------------------------------------ lighthouse
def keeper(M, e):
    x, y = -.27, -.08
    wall = {1: 'ant_lime', 3: 'render_w', 4: 'brick', 5: 'render_w', 6: 'composite'}[e]
    B(M, x, y, .045, .2, .18, .12, wall)
    on_face(M, x, y, .2, .18, '-y', 0, .045, .05, .08, 'dark')
    if e == 1:
        gable(M, x, y, .165, .2, .18, .065, 'terracotta', wall)
    elif e in (3, 4):
        hip(M, x, y, .165, .2, .18, .08, 'roof_slate')
    elif e == 5:
        flat(M, x, y, .165, .22, .2)
    else:
        solid(M, x, y, .165, .22, .2, .22, .01, .05, 'solar', top='composite', shift=(0, .09))


def build_lighthouse(e, M):
    rock_m = {1: 'ant_stone_d', 3: 'stone_dark', 4: 'stone_dark', 5: 'concrete_dark', 6: 'composite_d'}[e]
    solid(M, 0, 0, 0, .86, .8, .76, .7, .045, rock_m)
    keeper(M, e)
    x, y = .1, .06
    if e == 1:
        z = .045
        for w, h in ((.34, .34), (.25, .28), (.17, .18)):
            B(M, x, y, z, w, w, h, 'ant_stone')
            for face in FACES:
                on_face(M, x, y, w, w, face, 0, z + h * .45, .03, .055, 'dark')
            z += h
            B(M, x, y, z, w + .04, w + .04, .022, 'marble')
            z += .022
        for sx in (-1, 1):
            for sy in (-1, 1):
                column(M, x + sx * .055, y + sy * .055, z, .11, .012)
        B(M, x, y, z + .02, .05, .05, .05, 'fruit_orange')
        B(M, x, y, z + .11, .17, .17, .016, 'marble')
        solid(M, x, y, z + .126, .19, .19, .01, .01, .08, 'terracotta')
        return
    if e == 3:
        lathe_cone(M, x, y, .045, .17, .11, .68, 'render_w', 14)
        for z in (.3, .52):
            drum(M, x, y, z, .17 - (z - .045) * .088 + .008, .018, 'stone_light', 14)
        top, lantern, roof = .725, 'lamp', 'copper'
    elif e == 4:
        z = .045
        radii = (.17, .156, .142, .128, .114, .1)
        for i in range(5):
            lathe_cone(M, x, y, z, radii[i], radii[i + 1], .155, 'brick' if i % 2 == 0 else 'render_w', 14)
            z += .155
        top, lantern, roof = .82, 'lamp', 'iron'
    elif e == 5:
        lathe_cone(M, x, y, .045, .13, .09, .86, 'concrete', 14)
        for z in (.3, .58):
            drum(M, x, y, z, .13 - (z - .045) * .046 + .006, .09, 'red', 14)
        top, lantern, roof = .905, 'lamp', 'sheet'
    else:
        lathe_cone(M, x, y, .045, .15, .065, .9, 'composite', 14)
        for z in (.25, .45, .65):
            r = .15 - (z - .045) * .094
            drum(M, x, y, z, r + .006, .05, 'glass_blue', 14)
            drum(M, x, y, z + .05, r + .008, .007, 'light', 14)
        top, lantern, roof = .945, 'light', 'composite'
    for z in (.2, .48):
        on_face(M, x, y, .28, .28, '-y', 0, z, .03, .06, 'dark', out=-.004 - z * .08)
    drum(M, x, y, top, .14, .022, 'iron' if e < 6 else 'composite_d', 14)
    ring_wall(M, x, y, .128, .138, top + .022, .045, .045, 'iron' if e < 6 else 'composite', seg=14)
    drum(M, x, y, top + .022, .085, .11, lantern, 10)
    for i in range(5):
        a = 2 * math.pi * i / 5
        B(M, x + .087 * math.cos(a), y + .087 * math.sin(a), top + .022, .012, .012, .11, 'iron' if e < 6 else 'composite', bevel=0)
    drum(M, x, y, top + .132, .1, .016, roof, 10)
    if e == 5:
        cyl(M, (x, y, top + .148), .006, .13, M_('steel'), 5)
        B(M, x, y, top + .24, .12, .014, .03, 'white')
    elif e == 6:
        ball(M, x, y, top + .148, .085, 'composite', seg=12, squash=.6)
        cyl(M, (x, y, top + .19), .005, .14, M_('steel'), 5)
    else:
        lathe_cone(M, x, y, top + .148, .095, .006, .1, roof, 10)


# ------------------------------------------------------------------ dam (from era II on: the base model)
def build_dam(e, M):
    face = {3: 'brick', 4: 'ashlar', 5: 'concrete', 6: 'composite'}[e]
    face = 'stone' if face == 'ashlar' else face
    water(M, 0, .25, .9, .3)
    B(M, 0, .25, .024, .86, .27, .15, 'water', bevel=0)
    water(M, 0, -.29, .9, .22)
    h = {3: .24, 4: .32, 5: .38, 6: .4}[e]
    solid(M, 0, .02, 0, .9, .26, .9, .13, h, face)
    B(M, 0, .03, h, .9, .16, .025, {3: 'stone_light', 4: 'stone_light', 5: 'concrete_dark', 6: 'composite_d'}[e])
    top = h + .025
    for s in (-1, 1):
        B(M, s * .43, .1, 0, .06, .34, h + .01, face)
    if e == 3:
        for x in (-.18, 0, .18):
            B(M, x, -.09, .03, .11, .06, .15, 'dark', bevel=0)
            solid(M, x, -.13, 0, .08, .13, .08, .01, .09, 'foam', shift=(0, .055))
        for x in (-.27, -.09, .09, .27):
            solid(M, x, -.1, 0, .045, .11, .035, .05, h - .03, 'stone_light', shift=(0, .03))
        B(M, -.26, .03, top, .2, .15, .13, 'render')
        hip(M, -.26, .03, top + .13, .2, .15, .09, 'roof_slate', over=.02)
        on_face(M, -.26, .03, .2, .15, '-y', 0, top, .045, .08, 'wood')
        for x in (0, .18):
            wheel(M, x, -.0, top + .055, .045, 'iron', spokes=4)
        waterwheel_x = .33
        B(M, waterwheel_x, -.17, 0, .14, .14, .14, 'brick')
        hip(M, waterwheel_x, -.17, .14, .14, .14, .08, 'roof_slate', over=.02)
    elif e == 4:
        for i in range(7):
            x = -.36 + i * .12
            solid(M, x, -.085, 0, .04, .1, .03, .03, h - .02, 'stone_light', shift=(0, .035))
        for x in (-.06, .06, .18):
            B(M, x, -.06, h - .1, .06, .03, .07, 'dark', bevel=0)
            solid(M, x, -.14, 0, .05, .14, .05, .01, .07, 'foam', shift=(0, .06))
        B(M, -.24, -.19, 0, .34, .16, .17, 'brick')
        gable(M, -.24, -.19, .17, .34, .16, .08, 'roof_slate', 'brick', over=.015)
        windows(M, -.24, -.19, .34, .16, .06, 4, .035, .075, frame='stone_light', faces=('-y',))
        chimney_stack(M, -.4, -.12, .42)
        for x in (-.12, .12, .3):
            B(M, x, .03, top, .09, .09, .1, 'stone_light')
            solid(M, x, .03, top + .1, .1, .1, .008, .008, .06, 'roof_slate')
        for i in range(13):
            B(M, -.42 + i * .07, -.045, top, .008, .008, .045, 'iron', bevel=0)
    elif e == 5:
        for x in (-.06, .08, .22):
            solid(M, x, -.1, .02, .09, .14, .09, .02, h - .1, 'foam', shift=(0, .06))
            for dx in (-.055, .055):
                solid(M, x + dx, -.095, 0, .022, .15, .022, .02, h - .03, 'concrete_dark', shift=(0, .06))
        B(M, -.27, -.19, 0, .32, .17, .16, 'render_w')
        band(M, -.27, -.19, .32, .17, .05, .06, 'glass', out=.003)
        flat(M, -.27, -.19, .16, .34, .19)
        for x in (-.36, -.27, -.18):
            cyl(M, (x, -.19, .17), .025, .04, M_('sheet'), 8)
        B(M, .33, .02, top, .11, .11, .11, 'concrete')
        flat(M, .33, .02, top + .11, .13, .13)
        for x in (.32, .4):
            for y in (-.22,):
                strut(M, (x - .03, y, 0), (x, y, .46), .007, 'steel')
                strut(M, (x + .03, y, 0), (x, y, .46), .007, 'steel')
                B(M, x, y, .43, .1, .008, .008, 'steel', bevel=0)
        for i in range(12):
            B(M, -.4 + i * .072, -.045, top, .007, .007, .04, 'steel', bevel=0)
        truck(M, -.1, .03, 'white', .13)
    else:
        for x in (-.02, .14, .3):
            solid(M, x, -.1, .02, .1, .15, .1, .02, h - .12, 'glass_blue', shift=(0, .065))
            for dx in (-.065, .065):
                solid(M, x + dx, -.095, 0, .025, .16, .025, .02, h, 'composite', shift=(0, .065))
                B(M, x + dx, -.03, h, .027, .027, .012, 'light', bevel=0)
        solar_hall(M, -.27, -.2, .32, .15, .14, .04)
        B(M, -.02, -.05, h - .06, .86, .012, .012, 'light', bevel=0)
        for x in (-.3, .0, .28):
            B(M, x, .03, top, .11, .11, .09, 'composite')
            band(M, x, .03, .11, .11, top + .03, .035, 'glass_blue', out=.003)
            solid(M, x, .03, top + .09, .13, .13, .13, .008, .04, 'solar', top='composite', shift=(0, .055))
        cyl(M, (.39, .03, top), .012, .2, M_('composite'), 6)
        ball(M, .39, .03, top + .2, .035, 'composite', seg=10, squash=.8)


# ------------------------------------------------------------------ what only the digital era renews
def build_airfield(e, M):
    ground(M, 'turf', .96, .94)
    B(M, 0, -.2, .012, .94, .22, .006, 'asphalt', bevel=0)
    for i in range(9):
        B(M, -.4 + i * .1, -.2, .018, .05, .012, .002, 'white', bevel=0)
    for y in (-.3, -.1):
        for i in range(12):
            B(M, -.43 + i * .078, y, .018, .014, .014, .012, 'light', bevel=0)
    B(M, 0, .17, .012, .94, .46, .008, 'composite_d', bevel=0)
    B(M, -.24, .24, .02, .38, .26, .09, 'composite')
    solid(M, -.24, .24, .11, .38, .26, .38, .19, .06, 'composite_d')
    solid(M, -.24, .24, .17, .38, .19, .38, .07, .035, 'composite_d')
    on_face(M, -.24, .24, .38, .26, '-y', 0, .02, .28, .085, 'dark')
    on_face(M, -.24, .24, .38, .26, '-y', 0, .108, .3, .008, 'light', out=.009)
    solar_hall(M, .12, .31, .2, .15, .12, .03)
    solid(M, .36, .22, .02, .12, .12, .07, .07, .36, 'composite')
    solid(M, .36, .22, .38, .1, .1, .18, .18, .07, 'glass_blue', top='composite')
    B(M, .36, .22, .45, .2, .2, .022, 'composite')
    ball(M, .36, .22, .472, .045, 'composite', seg=10)
    mast(M, .42, .14, .45, .2, .08)
    # an uncrewed aircraft on the apron
    for x, y in ((.05, .05), (-.26, .02)):
        B(M, x, y, .048, .16, .03, .026, 'composite')
        B(M, x + .01, y, .06, .04, .2, .008, 'composite', bevel=0)
        B(M, x - .07, y, .064, .025, .07, .006, 'composite', bevel=0)
        B(M, x + .085, y, .05, .02, .018, .02, 'dark', bevel=0)
        for dy in (-.022, .022):
            B(M, x, y + dy, .02, .008, .008, .03, 'dark', bevel=0)
    drum(M, .28, .03, .02, .09, .004, 'composite', 16)
    drum(M, .28, .03, .024, .06, .002, 'composite_d', 16)
    truck(M, .28, .03, 'composite', .12)


def build_flak(e, M):
    ground(M, 'composite_d', .8, .8)
    solid(M, 0, 0, .012, .56, .56, .44, .44, .12, 'composite_d')
    solid(M, 0, 0, .132, .36, .36, .28, .28, .44, 'composite')
    for z in (.24, .4):
        band(M, 0, 0, .36 - .08 * (z - .132) / .44, .36 - .08 * (z - .132) / .44, z, .035, 'glass_blue', out=.004)
    for face in FACES:
        on_face(M, 0, 0, .45, .45, face, 0, .012, .1, .09, 'dark', out=.04)
    drum(M, 0, 0, .572, .27, .045, 'composite', 14)
    drum(M, 0, 0, .617, .24, .012, 'light', 14)
    ring_wall(M, 0, 0, .25, .28, .617, .05, .05, 'composite_d', seg=14)
    # two missile cells and a laser turret
    for s in (-1, 1):
        B(M, s * .14, .04, .63, .1, .13, .1, 'composite_d', rot=s * .35)
        for dz in (.655, .7):
            for dx in (-.022, .022):
                cyl(M, (s * .14 + dx, -.035, dz), .014, .012, M_('dark'), 7)
    drum(M, 0, -.03, .63, .07, .09, 'composite', 10)
    ball(M, 0, -.03, .72, .065, 'composite', seg=10, squash=.8)
    gun(M, 0, -.07, .745, .2, -math.pi / 2, .09, 'composite_d', .026)
    B(M, 0, .16, .63, .03, .03, .2, 'composite_d')
    B(M, 0, .16, .82, .17, .025, .09, 'solar')
    for x, y in ((-.31, -.3), (.31, -.3), (.31, .3), (-.31, .3)):
        B(M, x, y, .012, .03, .03, .15, 'composite')
        B(M, x, y, .162, .035, .035, .012, 'light', bevel=0)
    truck(M, -.02, -.33, 'composite', .17)
    mast(M, -.19, .15, .66, .24, .09)


def build_silo(e, M):
    ground(M, 'composite_d', .94, .92)
    solid(M, -.06, .02, .012, .54, .54, .46, .46, .07, 'composite')
    ring_wall(M, -.06, .02, .12, .19, .082, .04, .03, 'composite_d', seg=16, top='composite')
    ring_wall(M, -.06, .02, .19, .2, .082, .012, .012, 'light', seg=16)
    drum(M, -.06, .02, .082, .12, .004, 'dark', 16)
    drum(M, -.06, .02, .086, .065, .2, 'composite', 14)
    drum(M, -.06, .02, .19, .067, .025, 'dark', 14)
    lathe_cone(M, -.06, .02, .286, .065, .008, .15, 'composite', 14)
    for s in (-1, 1):
        solid(M, -.06 + s * .25, .02, .082, .1, .36, .1, .36, .09, 'composite_d', shift=(s * .06, 0))
    solar_hall(M, .3, .27, .24, .2, .1, .025)
    B(M, .33, -.08, .012, .08, .08, .26, 'composite_d')
    B(M, .33, -.09, .272, .16, .03, .13, 'composite')
    on_face(M, .33, -.09, .16, .03, '-y', 0, .285, .13, .1, 'solar')
    truck(M, .22, -.3, 'composite', .2)
    truck(M, -.06, -.34, 'composite_d', .2)
    for x, y in ((-.43, -.41), (-.43, .41), (.43, -.41), (-.43, 0), (.0, .41)):
        B(M, x, y, .012, .02, .02, .13, 'composite')
        B(M, x, y, .142, .026, .026, .014, 'light', bevel=0)
    for y in (-.205, .205):
        B(M, -.43, y, .1, .006, .41, .006, 'composite_d', bevel=0)
    mast(M, -.36, .3, .012, .46, .1)


# ------------------------------------------------------------------ the list
CIVIC = {
    'tower': ('defensiveTower', 1, build_tower, True),
    'library': ('library', 1, build_library, False),
    'university': ('university', 1, build_university, False),
    'greatLibrary': ('greatLibrary', 1, build_great, False),
    'arena': ('arena', 1, build_arena, True),
    'fortress': ('fortress', 1, build_fortress, True),
    'harbour': ('harbour', 1, build_harbour, False),
    'lighthouse': ('lighthouse', 1, build_lighthouse, False),
    'dam': ('dam', 1, build_dam, False),
    'airfield': ('airfield', 1, build_airfield, True),
    'flakTower': ('flakTower', 1, build_flak, True),
    'missile_silo': ('missileSilo', 1, build_silo, True),
}

_OWN = {'library': (1, 2, 4, 5, 6), 'university': (1, 2, 4, 5, 6), 'greatLibrary': (1, 2, 4, 5, 6),
        'arena': (2, 3, 4, 5, 6), 'fortress': (3, 4, 5, 6), 'dam': (3, 4, 5, 6),
        'airfield': (6,), 'flakTower': (6,), 'missile_silo': (6,)}

if __name__ == '__main__':
    run(CIVIC, 'manifest_eras_civic.json', lambda base: _OWN.get(base, ERAS))
