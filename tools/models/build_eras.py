"""The buildings of the realistic map in the eras of the game. Run:
python3 build_eras.py -- <out dir> [model id ...]

The base models (build_core, build_economy, ..., build_walls) are the look of era II (the middle ages) and stay the
fallback of every era. This script builds the other eras from shared parts: I antiquity (limewash, pale stone, low
terracotta roofs, columns), III early modern (render, quoins, hipped slate roofs, domes, bastion walls), IV industrial
(red brick, slate, chimneys, iron), V modern (concrete, flat roofs, bands of glass, sheet metal), VI digital (pale
composite, blue glass, solar panels, planted roofs). All models use the town atlas (`townkit.py`): no new textures.

Units: 1 = one map tile; Blender z is up and -y is the front (+z in the game). Footprints stay within 0.95 x 0.95.
It also writes `manifest_eras.json` next to this file."""
import json, math, os, sys
from modelkit import *
from townkit import *
import townkit
import modelkit

make_textures()

# ------------------------------------------------------------------ materials of the eras (tints of the town atlas)
_P, _A, _S, _M = 0xBDB29C, 0x9B9486, 0xC8C3B6, 0x6C7074
townkit.SURFACES.update({
    'ant_lime': ('plaster', townkit._to(_P, 0xBCAD8E)), 'ant_mud': ('plaster', townkit._to(_P, 0x9C8260)),
    'ant_stone': ('ashlar', townkit._to(_A, 0x9A8B6D)), 'ant_stone_d': ('rubble', townkit._to(0x847E72, 0x7C6E56)),
    'terracotta': ('tile', townkit._to(0x855444, 0x84533A)),
    'render': ('plaster', townkit._to(_P, 0xB39E78)), 'render_w': ('plaster', townkit._to(_P, 0xB9B2A0)),
    'brick_dk': ('brick', townkit._to(0x855A4A, 0x6C4539)),
    'composite': ('smooth', townkit._to(_S, 0xC0C3C0)), 'composite_d': ('smooth', townkit._to(_S, 0x868C8F)),
    'glass_blue': ('smooth', townkit._to(_S, 0x4E6676)), 'solar': ('slate', townkit._to(0x535B63, 0x27344A)),
    'green': ('crops', (.85, 1.0, .8)), 'hazard': ('smooth', townkit._to(_S, 0x8C7A44)),
    'olive': ('smooth', townkit._to(_S, 0x595C44)), 'turf': ('smooth', townkit._to(_S, 0x59653F)),
    'light': ('smooth', townkit._to(_S, 0x9FBFC2)),
    'sod': ('earth', townkit._to(0x6E5C43, 0x4C4E2E)), 'tuft': ('thatch', townkit._to(0x8F7C56, 0x565C34)),
    'comp_wall': ('plaster', townkit._to(_P, 0x8B9092)), 'comp_wall_d': ('plaster', townkit._to(_P, 0x62686C)),
})


def M_(name):
    """the material of a surface name (`cloth` is the owner colour)"""
    return mat('owner_cloth' if name == 'cloth' else name)


# ------------------------------------------------------------------ shared parts
def B(M, x, y, z, w, d, h, m, bevel=.004, rot=0.0):
    """a box standing on z (not centred in height)"""
    box(M, (x, y, z + h / 2), (w, d, h), M_(m), bevel=bevel, rot=rot)


def solid(M, x, y, z, w0, d0, w1, d1, h, m, top=None, shift=(0.0, 0.0)):
    """a block that narrows from w0 x d0 to w1 x d1 (battered walls, podiums, pyramid roofs)"""
    bm = M.bm
    def ring(w, d, zz, sx, sy):
        return [bm.verts.new((x + sx + px * w / 2, y + sy + py * d / 2, zz)) for px, py in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    a, b = ring(w0, d0, z, 0, 0), ring(w1, d1, z + h, *shift)
    tag(M, [bm.faces.new([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]]) for i in range(4)], M_(m))
    tag(M, [bm.faces.new(b)], M_(top or m))


def gable(M, x, y, z, w, d, h, roof, wall, over=.03, along_x=True):
    prism_roof(M, x, y, z, w, d, h, over, M_(roof), M_(wall), ridge_x=along_x, uvscale=1.5)


def hip(M, x, y, z, w, d, h, roof, over=.03, ridge=.5):
    if w >= d:
        hip_roof(M, x, y, z, w, d, h, over, M_(roof), uvscale=1.5, ridge=ridge)
    else:
        solid(M, x, y, z, w + 2 * over, d + 2 * over, .012, (d - w) + .02, h, roof)


def flat(M, x, y, z, w, d, rim='concrete_dark', floor=None, up=.022):
    """a flat roof: a slab and a low rim around it"""
    B(M, x, y, z, w - .02, d - .02, .008, floor or rim, bevel=0)
    for sx, sy, ww, dd in ((0, -1, w, .016), (0, 1, w, .016), (-1, 0, .016, d - .03), (1, 0, .016, d - .03)):
        B(M, x + sx * (w - .016) / 2, y + sy * (d - .016) / 2, z, ww, dd, up, rim, bevel=0)


FACES = {'-y': (0, -1), '+y': (0, 1), '-x': (-1, 0), '+x': (1, 0)}


def on_face(M, x, y, w, d, face, u, z, ww, hh, m, out=.004, thick=.008):
    """a flat part (window, door, panel) on one face of the block w x d centred at x, y; u runs along the face"""
    nx, ny = FACES[face]
    if nx:
        B(M, x + nx * (w / 2 + out - thick / 2), y + u, z, thick, ww, hh, m, bevel=0)
    else:
        B(M, x + u, y + ny * (d / 2 + out - thick / 2), z, ww, thick, hh, m, bevel=0)


def windows(M, x, y, w, d, z, n, ww=.035, hh=.055, glass='glass', frame=None, faces=('-y', '+x', '-x', '+y'), sill=None):
    """a row of windows at height z on the given faces; side faces get as many as their length allows"""
    for face in faces:
        length = w if face[1] == 'y' else d
        count = n if face[1] == 'y' else max(1, round(n * d / w))
        for i in range(count):
            u = -length / 2 + length * (i + .5) / count
            if frame:
                on_face(M, x, y, w, d, face, u, z - .008, ww + .016, hh + .016, frame, out=.003)
            on_face(M, x, y, w, d, face, u, z, ww, hh, glass, out=.006)
            if sill:
                on_face(M, x, y, w, d, face, u, z - .014, ww + .022, .008, sill, out=.012, thick=.016)


def band(M, x, y, w, d, z, h, m, out=.008):
    """a ring around a block: string course, cornice, ribbon of glass"""
    B(M, x, y, z, w + 2 * out, d + 2 * out, h, m, bevel=0)


def column(M, x, y, z, h, r=.016, m='marble', seg=7):
    cyl(M, (x, y, z), r, h - .016, M_(m), seg)
    B(M, x, y, z + h - .016, r * 2.8, r * 2.8, .016, m, bevel=0)
    B(M, x, y, z, r * 2.8, r * 2.8, .012, m, bevel=0)


def chimney(M, x, y, z, h=.1, m='brick_dk', w=.034):
    B(M, x, y, z, w, w, h, m, bevel=0)
    B(M, x, y, z + h, w + .012, w + .012, .014, 'stone_dark', bevel=0)


def mast(M, x, y, z, h, cloth_w=.075):
    """a pole with a narrow owner-coloured pennant"""
    cyl(M, (x, y, z), .006, h, M_('pole'), 5)
    B(M, x + .006 + cloth_w / 2, y, z + h - .052, cloth_w, .006, .048, 'cloth', bevel=0)


def ball(M, x, y, z, r, m, seg=10, rings=3, squash=1.0):
    """a half sphere (dome)"""
    bm = M.bm
    vs = [[bm.verts.new((x + r * math.cos(.5 * math.pi * k / rings) * math.cos(2 * math.pi * i / seg),
                         y + r * math.cos(.5 * math.pi * k / rings) * math.sin(2 * math.pi * i / seg),
                         z + r * squash * math.sin(.5 * math.pi * k / rings))) for i in range(seg)] for k in range(rings)]
    top = bm.verts.new((x, y, z + r * squash))
    faces = [bm.faces.new([vs[k][i], vs[k][(i + 1) % seg], vs[k + 1][(i + 1) % seg], vs[k + 1][i]])
             for k in range(rings - 1) for i in range(seg)]
    faces += [bm.faces.new([vs[-1][i], vs[-1][(i + 1) % seg], top]) for i in range(seg)]
    tag(M, faces, M_(m))


def panels(M, x, y, z, w, d, rows=2, tilt=.035, m='solar'):
    """rows of tilted solar panels"""
    step = d / rows
    for i in range(rows):
        yy = y - d / 2 + step * (i + .5)
        solid(M, x, yy, z, w, step * .7, w, .006, tilt, m, shift=(0, step * .32))


def crate(M, x, y, s=.055, z=0.0, m='wood', rot=0.0):
    B(M, x, y, z, s, s, s, m, rot=rot)


def vehicle(M, x, y, m='olive', length=.16):
    """a small lorry or carrier, standing along x"""
    for dx in (-length * .32, length * .32):
        for dy in (-.038, .038):
            tube_y(M, x + dx, y + dy, .022, .022, .018, 'dark')
    B(M, x + length * .08, y, .026, length * .7, .072, .045, m)
    B(M, x - length * .36, y, .026, length * .24, .072, .062, m)
    B(M, x - length * .36 - .001, y, .062, length * .24 + .004, .06, .018, 'glass', bevel=0)


def tube_y(M, x, y, z, r, w, m, seg=8):
    """a wheel: a cylinder lying along y"""
    bm = M.bm
    a = [bm.verts.new((x + r * math.cos(2 * math.pi * i / seg), y - w / 2, z + r * math.sin(2 * math.pi * i / seg))) for i in range(seg)]
    b = [bm.verts.new((v.co.x, y + w / 2, v.co.z)) for v in a]
    faces = [bm.faces.new([a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]]) for i in range(seg)]
    faces += [bm.faces.new(a[::-1]), bm.faces.new(b)]
    tag(M, faces, M_(m))


# ------------------------------------------------------------------ city centre
def town_house(M, e, x, y, w=.2, d=.16):
    """a small house around the city centre, in the manner of the era"""
    if e == 1:
        B(M, x, y, .016, w, d, .11, 'ant_lime')
        gable(M, x, y, .126, w, d, .055, 'terracotta', 'ant_lime', along_x=w >= d)
        on_face(M, x, y, w, d, '-y', 0, .016, .04, .07, 'wood')
    elif e == 3:
        B(M, x, y, .016, w, d, .15, 'render_w')
        band(M, x, y, w, d, .16, .012, 'stone_light')
        hip(M, x, y, .172, w, d, .085, 'roof_red')
        windows(M, x, y, w, d, .085, 2, .03, .05, faces=('-y', '+x'))
    elif e == 4:
        B(M, x, y, .016, w, d, .16, 'brick')
        gable(M, x, y, .176, w, d, .08, 'roof_slate', 'brick', over=.02)
        windows(M, x, y, w, d, .095, 2, .03, .048, frame='stone_light', faces=('-y', '+x'))
        chimney(M, x + w * .3, y, .2, .09)
    elif e == 5:
        B(M, x, y, .016, w, d, .15, 'render_w')
        band(M, x, y, w, d, .06, .03, 'glass', out=.003)
        band(M, x, y, w, d, .115, .028, 'glass', out=.003)
        flat(M, x, y, .166, w + .012, d + .012)
    else:
        B(M, x, y, .016, w, d, .11, 'composite')
        band(M, x, y, w, d, .045, .05, 'glass_blue', out=.003)
        flat(M, x, y, .126, w + .02, d + .02, rim='composite', floor='turf', up=.016)


def build_city(e, M):
    paving = {1: 'ant_stone', 3: 'cobble', 4: 'cobble', 5: 'concrete', 6: 'composite_d'}[e]
    B(M, 0, 0, 0, .96, .96, .016, paving)
    for x, y in ((-.33, -.31), (.33, -.31), (-.34, .3), (.33, .31)):
        town_house(M, e, x, y)
    if e == 1:
        # a temple on three steps with a colonnade and a low pediment
        for i, s in enumerate((.56, .52, .48)):
            B(M, 0, .02, .016 + i * .028, s * .9, s, .028, 'ant_stone')
        z = .10
        B(M, 0, .06, z, .24, .28, .30, 'ant_lime')
        on_face(M, 0, .06, .24, .28, '-y', 0, z, .07, .17, 'dark')
        for x in (-.17, -.057, .057, .17):
            column(M, x, -.17, z, .30, .02)
            column(M, x, .24, z, .30, .02)
        for y in (-.035, .1):
            column(M, -.17, y, z, .30, .02)
            column(M, .17, y, z, .30, .02)
        B(M, 0, .035, z + .30, .40, .47, .045, 'marble')
        band(M, 0, .035, .40, .47, z + .345, .016, 'terracotta', out=.012)
        gable(M, 0, .035, z + .361, .40, .47, .13, 'terracotta', 'marble', over=.025, along_x=False)
        B(M, 0, -.225, z + .49, .03, .03, .045, 'gold')
        mast(M, .21, -.33, .016, .62, .1)
    elif e == 3:
        # a town hall with an arcade, quoins, a clock tower and a copper dome
        B(M, 0, .02, .016, .46, .36, .05, 'stone_light')
        B(M, 0, .02, .066, .44, .34, .30, 'render')
        for x in (-.215, .215):
            for y in (-.145, .185):
                B(M, x, y, .066, .04, .04, .30, 'stone_light', bevel=0)
        band(M, 0, .02, .44, .34, .205, .016, 'stone_light')
        band(M, 0, .02, .44, .34, .366, .024, 'stone_light', out=.018)
        for x in (-.13, 0, .13):
            on_face(M, 0, .02, .44, .34, '-y', x, .066, .075, .115, 'stone_light')
            on_face(M, 0, .02, .44, .34, '-y', x, .066, .05, .1, 'dark', out=.007)
        windows(M, 0, .02, .44, .34, .25, 4, .042, .075, frame='stone_light', sill='stone_light')
        hip(M, 0, .02, .39, .44, .34, .14, 'roof_slate', over=.035, ridge=.55)
        B(M, 0, -.02, .39, .15, .15, .27, 'render')
        band(M, 0, -.02, .15, .15, .66, .022, 'stone_light', out=.016)
        on_face(M, 0, -.02, .15, .15, '-y', 0, .555, .065, .065, 'render_w')
        on_face(M, 0, -.02, .15, .15, '-y', .008, .583, .024, .007, 'dark', out=.007)
        on_face(M, 0, -.02, .15, .15, '-y', 0, .583, .007, .028, 'dark', out=.007)
        cyl(M, (0, -.02, .682), .064, .055, M_('stone_light'), 10)
        ball(M, 0, -.02, .737, .08, 'copper', squash=1.1)
        cyl(M, (0, -.02, .815), .017, .05, M_('stone_light'), 8)
        mast(M, 0, -.02, .86, .17)
    elif e == 4:
        # a brick town hall and its tall clock tower with a pointed roof
        B(M, .03, .03, .016, .46, .32, .03, 'stone_dark')
        B(M, .03, .03, .046, .44, .30, .30, 'brick')
        band(M, .03, .03, .44, .30, .19, .016, 'stone_light')
        band(M, .03, .03, .44, .30, .346, .02, 'stone_light', out=.014)
        windows(M, .03, .03, .44, .30, .09, 5, .036, .07, frame='stone_light')
        windows(M, .03, .03, .44, .30, .23, 5, .036, .08, frame='stone_light')
        gable(M, .03, .03, .366, .44, .30, .14, 'roof_slate', 'brick')
        for x in (-.16, .22):
            chimney(M, x, .08, .40, .16)
        x, y = -.08, -.1
        B(M, x, y, .046, .16, .16, .70, 'brick')
        for z in (.36, .56):
            band(M, x, y, .16, .16, z, .016, 'stone_light')
        for face in ('-y', '+x', '-x'):
            on_face(M, x, y, .16, .16, face, 0, .63, .082, .082, 'stone_light')
            on_face(M, x, y, .16, .16, face, 0, .641, .06, .06, 'render_w', out=.007)
            on_face(M, x, y, .16, .16, face, 0, .668, .007, .03, 'dark', out=.009)
        on_face(M, x, y, .16, .16, '-y', 0, .046, .07, .12, 'wood')
        band(M, x, y, .16, .16, .746, .028, 'stone_light', out=.016)
        solid(M, x, y, .774, .19, .19, .008, .008, .24, 'roof_slate')
        mast(M, x, y, .99, .12)
    elif e == 5:
        # a stepped office block: concrete floors with bands of glass, flat roofs, an antenna
        B(M, 0, .01, .016, .50, .42, .15, 'concrete')
        band(M, 0, .01, .50, .42, .045, .09, 'glass', out=.003)
        for i in range(-3, 4):
            on_face(M, 0, .01, .50, .42, '-y', i * .065, .045, .01, .09, 'concrete', out=.01)
        flat(M, 0, .01, .166, .53, .45)
        B(M, .02, .05, .174, .27, .25, .66, 'concrete')
        for i in range(6):
            band(M, .02, .05, .27, .25, .215 + i * .102, .05, 'glass', out=.004)
        for x in (-.115, .155):
            B(M, x, -.075, .174, .022, .022, .66, 'concrete_dark', bevel=0)
        flat(M, .02, .05, .834, .29, .27)
        B(M, -.02, .09, .842, .10, .09, .055, 'concrete_dark')
        cyl(M, (-.02, .09, .897), .006, .15, M_('steel'), 5)
        mast(M, .1, -.02, .842, .2)
    else:
        # a tapering tower of blue glass with pale floor plates and a slanted crown of solar panels
        B(M, 0, .01, .016, .50, .42, .11, 'composite')
        band(M, 0, .01, .50, .42, .035, .065, 'glass_blue', out=.003)
        flat(M, 0, .01, .126, .53, .45, rim='composite', floor='turf', up=.016)
        base, top, z0, h = .30, .19, .134, .80
        solid(M, 0, .04, z0, base, base * .9, top, top * .9, h, 'glass_blue', top='composite')
        for i in range(1, 8):
            t = i / 8
            s = base + (top - base) * t
            B(M, 0, .04, z0 + h * t, s + .022, s * .9 + .022, .012, 'composite', bevel=0)
        solid(M, 0, .04, z0 + h, top + .02, top * .9 + .02, top + .02, .02, .11, 'composite', shift=(0, .08))
        solid(M, 0, .02, z0 + h + .03, top - .03, top * .7, top - .03, .006, .085, 'solar', shift=(0, .065))
        for x in (-.155, .155):
            B(M, x, -.19, .134, .012, .012, .22, 'composite', bevel=0)
            B(M, x, -.19, .354, .02, .02, .014, 'light', bevel=0)
        mast(M, -.05, .1, z0 + h + .1, .16)


# ------------------------------------------------------------------ housing, three tiers
def yard(M, m):
    B(M, 0, 0, 0, .86, .80, .012, m)


def build_housing(e, tier, M):
    if e == 1:
        yard(M, 'dirt')
        if tier == 1:
            # a house with a walled court
            B(M, .06, .09, .012, .46, .30, .17, 'ant_lime')
            gable(M, .06, .09, .182, .46, .30, .09, 'terracotta', 'ant_lime', over=.035)
            on_face(M, .06, .09, .46, .30, '-y', .08, .012, .07, .11, 'wood')
            windows(M, .06, .09, .46, .30, .10, 3, .026, .034, faces=('+x', '-x'))
            windows(M, -.05, .09, .22, .30, .10, 2, .026, .034, faces=('-y',))
            for x, y, w, d in ((-.17, -.30, .42, .025), (.32, -.30, .14, .025), (-.37, -.17, .025, .24)):
                B(M, x, y, .012, w, d, .09, 'ant_mud')
                B(M, x, y, .102, w + .008, d + .008, .012, 'terracotta', bevel=0)
            for x, y in ((-.28, -.18), (-.22, -.21)):
                cyl(M, (x, y, .012), .022, .055, M_('ant_mud'), 7)
        elif tier == 2:
            # two storeys with a wooden gallery over a columned porch
            B(M, .02, .10, .012, .50, .30, .31, 'ant_lime')
            gable(M, .02, .10, .322, .50, .30, .11, 'terracotta', 'ant_lime', over=.035)
            for x in (-.19, -.05, .09, .23):
                column(M, x, -.12, .012, .15, .015)
            B(M, .02, -.085, .162, .52, .11, .02, 'wood')
            solid(M, .02, -.085, .30, .54, .13, .54, .012, .05, 'terracotta', shift=(0, .055))
            for x in (-.22, -.08, .06, .2, .26):
                B(M, x, -.13, .18, .014, .014, .12, 'wood', bevel=0)
            windows(M, .02, .10, .50, .30, .22, 4, .03, .055)
            windows(M, .02, .10, .50, .30, .06, 3, .03, .055, faces=('+x', '-x'))
            on_face(M, .02, .10, .50, .30, '-y', .02, .012, .07, .11, 'wood')
        else:
            # an insula: a tall tenement with shops below and a lower wing
            B(M, -.08, .09, .012, .42, .34, .46, 'ant_mud')
            B(M, -.08, .09, .012, .43, .35, .13, 'ant_stone')
            for z in (.142, .29):
                band(M, -.08, .09, .42, .34, z, .014, 'ant_stone', out=.01)
            for x in (-.2, -.08, .04):
                on_face(M, -.08, .09, .43, .35, '-y', x + .08, .012, .075, .09, 'dark')
            for z in (.19, .34):
                windows(M, -.08, .09, .42, .34, z, 4, .03, .06)
            hip(M, -.08, .09, .472, .42, .34, .10, 'terracotta', over=.035)
            B(M, .26, .14, .012, .24, .26, .27, 'ant_lime')
            gable(M, .26, .14, .282, .24, .26, .075, 'terracotta', 'ant_lime', along_x=False)
            windows(M, .26, .14, .24, .26, .14, 2, .03, .055, faces=('-y', '+x'))
            for x in (.16, .36):
                column(M, x, -.12, .012, .12)
            solid(M, .26, -.07, .14, .26, .15, .26, .012, .04, 'terracotta', shift=(0, .065))
    elif e == 3:
        yard(M, 'cobble')
        if tier == 1:
            B(M, 0, .06, .012, .42, .30, .04, 'stone_light')
            B(M, 0, .06, .052, .40, .28, .22, 'render_w')
            band(M, 0, .06, .40, .28, .262, .02, 'stone_light', out=.012)
            windows(M, 0, .06, .40, .28, .17, 3, .038, .065, frame='wood', sill='stone_light')
            windows(M, 0, .06, .40, .28, .075, 3, .038, .06, frame='wood', faces=('+x', '-x'))
            for x in (-.125, .125):
                on_face(M, 0, .06, .40, .28, '-y', x, .075, .045, .06, 'glass')
            on_face(M, 0, .06, .40, .28, '-y', 0, .052, .085, .12, 'stone_light')
            on_face(M, 0, .06, .40, .28, '-y', 0, .052, .058, .104, 'wood', out=.007)
            hip(M, 0, .06, .282, .40, .28, .14, 'roof_slate', over=.035)
            chimney(M, .1, .07, .35, .11)
            for x in (-.3, -.24, .24, .3):
                cyl(M, (x, -.24, .012), .028, .045, M_('fruit_green'), 6)
        else:
            h = .40 if tier == 2 else .48
            w = .46 if tier == 2 else .66
            B(M, 0, .07, .012, w + .02, .36, .13, 'stone_light')
            B(M, 0, .07, .142, w, .34, h - .13, 'render' if tier == 3 else 'render_w')
            for x in (-w / 2 + .012, w / 2 - .012):
                for y in (-.088, .228):
                    B(M, x, y, .142, .032, .032, h - .13, 'stone_light', bevel=0)
            band(M, 0, .07, w, .34, .142, .016, 'stone_light', out=.014)
            band(M, 0, .07, w, .34, h + .012, .026, 'stone_light', out=.02)
            n = 4 if tier == 2 else 6
            windows(M, 0, .07, w, .34, .19, n, .036, .07, frame='stone_light', sill='stone_light')
            windows(M, 0, .07, w, .34, h - .08, n, .036, .06, frame='stone_light')
            for i in (-2, -1, 1, 2):
                on_face(M, 0, .07, w + .02, .36, '-y', i * w * .2, .045, .045, .06, 'glass')
            on_face(M, 0, .07, w + .02, .36, '-y', 0, .012, .07, .1, 'wood')
            hip(M, 0, .07, h + .038, w, .34, .15, 'roof_slate', over=.03, ridge=.6)
            for x in (-w * .3, w * .3):
                chimney(M, x, .1, h + .1, .12)
            if tier == 3:
                B(M, 0, -.09, h - .02, .17, .045, .09, 'render')
                gable(M, 0, -.09, h + .07, .17, .045, .06, 'roof_slate', 'stone_light', along_x=False, over=.02)
    elif e == 4:
        yard(M, 'cobble')
        if tier == 1:
            B(M, 0, .06, .012, .44, .28, .23, 'brick')
            gable(M, 0, .06, .242, .44, .28, .13, 'roof_slate', 'brick')
            windows(M, 0, .06, .44, .28, .14, 4, .034, .055, frame='stone_light')
            windows(M, 0, .06, .44, .28, .055, 3, .034, .055, frame='stone_light', faces=('+x', '-x'))
            for x in (-.14, .14):
                on_face(M, 0, .06, .44, .28, '-y', x, .055, .06, .055, 'stone_light')
                on_face(M, 0, .06, .44, .28, '-y', x, .06, .048, .045, 'glass', out=.007)
            on_face(M, 0, .06, .44, .28, '-y', 0, .012, .05, .11, 'dark')
            for x in (-.19, .19):
                chimney(M, x, .06, .29, .14)
            B(M, -.1, -.22, .012, .5, .012, .055, 'iron', bevel=0)
        elif tier == 2:
            for i, x in enumerate((-.23, 0, .23)):
                h = .34 + (.02 if i == 1 else 0)
                B(M, x, .07, .012, .228, .30, h, 'brick' if i != 1 else 'brick_dk')
                gable(M, x, .07, .012 + h, .228, .30, .12, 'roof_slate', 'brick', over=.008)
                windows(M, x, .07, .228, .30, .10, 2, .036, .065, frame='stone_light', faces=('-y',))
                windows(M, x, .07, .228, .30, .23, 2, .036, .065, frame='stone_light', faces=('-y',))
                on_face(M, x, .07, .228, .30, '-y', 0, .012, .04, .075, 'dark')
                chimney(M, x + .07, .09, .012 + h + .05, .14)
            windows(M, .23, .07, .228, .30, .2, 2, .03, .055, frame='stone_light', faces=('+x',))
            windows(M, -.23, .07, .228, .30, .2, 2, .03, .055, frame='stone_light', faces=('-x',))
        else:
            B(M, 0, .07, .012, .66, .36, .52, 'brick')
            for z in (.135, .515):
                band(M, 0, .07, .66, .36, z, .018, 'stone_light', out=.012)
            for z in (.045, .175, .295, .41):
                windows(M, 0, .07, .66, .36, z, 7, .032, .062, frame='stone_light')
            hip(M, 0, .07, .532, .66, .36, .11, 'roof_slate', over=.02, ridge=.7)
            for x in (-.24, -.08, .08, .24):
                chimney(M, x, .1, .56, .13)
            on_face(M, 0, .07, .66, .36, '-y', 0, .012, .09, .11, 'dark', out=.008)
            B(M, 0, -.24, .012, .7, .012, .05, 'iron', bevel=0)
    elif e == 5:
        yard(M, 'asphalt' if tier == 3 else 'turf')
        if tier == 1:
            B(M, -.04, .07, .012, .46, .30, .14, 'render_w')
            band(M, -.04, .07, .46, .30, .05, .065, 'glass', out=.002)
            for x in (-.23, -.11, .05, .15):
                on_face(M, -.04, .07, .46, .30, '-y', x + .04, .012, .045, .14, 'render_w', out=.008)
            flat(M, -.04, .07, .152, .52, .36)
            B(M, -.1, .1, .16, .26, .22, .12, 'render_w')
            windows(M, -.1, .1, .26, .22, .19, 3, .05, .055, faces=('-y', '+x'))
            flat(M, -.1, .1, .28, .29, .25)
            B(M, .28, .05, .012, .16, .24, .11, 'concrete')
            flat(M, .28, .05, .122, .18, .26)
            on_face(M, .28, .05, .16, .24, '-y', 0, .012, .12, .08, 'sheet')
            B(M, .05, -.2, .012, .1, .24, .004, 'concrete', bevel=0)
        else:
            blocks = [(0, .07, .62, .26, 4)] if tier == 2 else [(-.2, .08, .28, .34, 7), (.21, .02, .28, .34, 5)]
            for x, y, w, d, floors in blocks:
                h = .02 + floors * .105
                B(M, x, y, .012, w, d, h, 'concrete' if x <= 0 else 'render_w')
                for f in range(floors):
                    z = .045 + f * .105
                    band(M, x, y, w, d, z, .05, 'glass', out=.002)
                    for dx in ([-.2, 0, .2] if w > .4 else [-.065, .065]):
                        on_face(M, x, y, w, d, '-y', dx, z - .012, .09, .036, 'concrete_dark', out=.022, thick=.024)
                flat(M, x, y, .012 + h, w + .014, d + .014)
                B(M, x + .05, y + .02, .02 + h, .09, .08, .05, 'concrete_dark')
            if tier == 2:
                for x in (-.3, -.2, .25):
                    vehicle(M, x, -.25, 'blue' if x < -.25 else 'white' if x < 0 else 'red', .09)
    else:
        yard(M, 'composite_d' if tier == 3 else 'turf')
        if tier == 1:
            B(M, -.03, .08, .012, .44, .28, .14, 'composite')
            band(M, -.03, .08, .44, .28, .04, .08, 'glass_blue', out=.002)
            for x in (-.18, .14):
                on_face(M, -.03, .08, .44, .28, '-y', x + .03, .012, .09, .14, 'composite', out=.008)
            flat(M, -.03, .08, .152, .52, .36, rim='composite', floor='turf', up=.018)
            B(M, -.08, .11, .16, .28, .22, .12, 'composite')
            band(M, -.08, .11, .28, .22, .185, .06, 'glass_blue', out=.002)
            solid(M, -.08, .11, .28, .32, .26, .32, .008, .07, 'solar', top='composite', shift=(0, .12))
            panels(M, .29, -.14, .012, .2, .24, rows=3)
            B(M, -.2, -.2, .012, .09, .16, .004, 'composite', bevel=0)
        else:
            blocks = [(0, .06, .42, .30, 5)] if tier == 2 else [(-.2, .09, .27, .28, 8), (.2, .0, .27, .28, 6)]
            for x, y, w, d, floors in blocks:
                h = floors * .095
                B(M, x, y, .012, w - .03, d - .03, h, 'glass_blue')
                for f in range(floors + 1):
                    z = .012 + f * .095
                    B(M, x, y, z, w, d, .016, 'composite', bevel=0)
                    if 0 < f < floors:
                        sx = -1 if (f % 2) else 1
                        B(M, x + sx * w * .2, y - d / 2 - .015, z + .016, w * .45, .03, .026, 'green', bevel=0)
                solid(M, x, y, .028 + h, w, d, w, .01, .085, 'solar', top='composite', shift=(0, d / 2 - .02))
            if tier == 2:
                for x, y in ((-.31, -.2), (.31, -.2), (.31, .25)):
                    B(M, x, y, .012, .12, .12, .03, 'composite')
                    ball(M, x, y, .042, .05, 'green', seg=8, rings=2, squash=.9)


# ------------------------------------------------------------------ farm: a field on the left, buildings on the right
def field(M, e):
    x0, x1, y0, y1 = -.45, -.01, -.30, .34
    B(M, (x0 + x1) / 2, (y0 + y1) / 2, 0, x1 - x0, y1 - y0, .018, 'dirt')
    if e == 6:
        for i in range(4):
            B(M, x0 + .055 + i * .11, (y0 + y1) / 2, .018, .072, y1 - y0 - .06, .012, 'green', bevel=0)
            B(M, x0 + .11 + i * .11, (y0 + y1) / 2, .018, .008, y1 - y0 - .06, .006, 'composite', bevel=0)
        return
    B(M, (x0 + x1) / 2, (y0 + y1) / 2, .018, x1 - x0 - .03, y1 - y0 - .03, .008, 'econ_crops', bevel=0)
    if e == 1:
        for x in (x0 + .14, x0 + .29):
            B(M, x, (y0 + y1) / 2, .02, .028, y1 - y0, .008, 'water', bevel=0)
        B(M, (x0 + x1) / 2, y0 + .014, .02, x1 - x0, .028, .008, 'water', bevel=0)
    elif e == 3:
        for i in range(9):
            for y in (y0, y1):
                ball(M, x0 + .02 + i * .05, y, .01, .026, 'fruit_green', seg=6, rings=2)
    else:
        for i in range(7):
            x = x0 + i * (x1 - x0) / 6
            for y in (y0, y1):
                B(M, x, y, 0, .012, .012, .07, 'wood' if e == 4 else 'concrete', bevel=0)
        for y in (y0, y1):
            B(M, (x0 + x1) / 2, y, .05, x1 - x0, .006, .006, 'iron', bevel=0)


def silo(M, x, y, r, h, m='sheet', cap='metal'):
    cyl(M, (x, y, 0), r, h, M_(m), 10)
    ball(M, x, y, h, r, 'steel' if cap == 'metal' else cap, seg=10, rings=2, squash=.7)
    for z in (h * .33, h * .66):
        cyl(M, (x, y, z), r + .004, .008, M_('iron'), 10)


def build_farm(e, M):
    field(M, e)
    if e == 1:
        B(M, .22, .12, 0, .30, .24, .16, 'ant_mud')
        gable(M, .22, .12, .16, .30, .24, .08, 'terracotta', 'ant_mud')
        on_face(M, .22, .12, .30, .24, '-y', 0, 0, .09, .11, 'dark')
        for x in (.12, .26, .4):
            column(M, x, -.07, 0, .12, .014, 'wood')
        solid(M, .26, -.04, .12, .32, .10, .32, .012, .035, 'econ_thatch', shift=(0, .045))
        for x, y in ((.14, -.26), (.2, -.29), (.25, -.23)):
            cyl(M, (x, y, 0), .024, .06, M_('ant_mud'), 7)
            cyl(M, (x, y, .06), .012, .022, M_('ant_mud'), 7)
        # a lever to lift water
        B(M, .39, -.22, 0, .02, .02, .17, 'wood', bevel=0)
        solid(M, .33, -.22, .14, .02, .02, .02, .02, .07, 'wood', shift=(.12, 0))
        cyl(M, (.33, -.22, .02), .024, .04, M_('wood'), 8)
    elif e == 3:
        B(M, .22, .09, 0, .32, .34, .04, 'stone_light')
        B(M, .22, .09, .04, .30, .32, .17, 'render')
        hip(M, .22, .09, .21, .30, .32, .17, 'econ_thatch', over=.045)
        on_face(M, .22, .09, .30, .32, '-y', 0, .04, .12, .13, 'wood')
        windows(M, .22, .09, .30, .32, .1, 2, .034, .05, frame='wood', faces=('+x',))
        for x, y in ((.15, -.25), (.33, -.23)):
            solid(M, x, y, 0, .13, .13, .10, .10, .06, 'econ_thatch')
            solid(M, x, y, .06, .10, .10, .01, .01, .09, 'econ_thatch')
        B(M, .4, -.34, 0, .05, .1, .05, 'wood')
    elif e == 4:
        B(M, .21, .12, 0, .34, .30, .22, 'brick')
        gable(M, .21, .12, .22, .34, .30, .14, 'roof_slate', 'brick', along_x=False)
        on_face(M, .21, .12, .34, .30, '-y', 0, 0, .13, .15, 'wood')
        on_face(M, .21, .12, .34, .30, '-y', 0, .14, .17, .016, 'stone_light')
        windows(M, .21, .12, .34, .30, .09, 2, .034, .05, frame='stone_light', faces=('+x',))
        chimney(M, .39, .29, 0, .46, w=.05)
        # a threshing machine
        B(M, .2, -.22, .04, .17, .09, .09, 'wine')
        for x in (.14, .27):
            tube_y(M, x, -.27, .035, .035, .016, 'wood')
            tube_y(M, x, -.17, .035, .035, .016, 'wood')
        cyl(M, (.16, -.22, .13), .012, .07, M_('iron'), 6)
        B(M, .39, -.22, 0, .08, .11, .06, 'econ_thatch')
    elif e == 5:
        B(M, .2, .13, 0, .36, .30, .17, 'sheet')
        solid(M, .2, .13, .17, .38, .32, .38, .15, .07, 'red')
        solid(M, .2, .13, .24, .38, .15, .38, .01, .045, 'red')
        on_face(M, .2, .13, .36, .30, '-y', -.04, 0, .15, .13, 'dark')
        windows(M, .2, .13, .36, .30, .09, 2, .03, .04, faces=('+x',))
        silo(M, .41, -.09, .045, .28)
        silo(M, .31, -.09, .045, .24)
        # a tractor
        B(M, .15, -.25, .05, .12, .065, .045, 'green')
        B(M, .185, -.25, .095, .055, .06, .055, 'glass')
        B(M, .185, -.25, .15, .065, .07, .008, 'white', bevel=0)
        for y in (-.29, -.21):
            tube_y(M, .19, y, .042, .042, .022, 'dark')
            tube_y(M, .10, y, .026, .026, .018, 'dark')
    else:
        # a vertical farm: five glazed growing floors, a roof glasshouse, tanks, pipes and solar
        x, y, w, d = .23, .13, .32, .32
        B(M, x, y, 0, w + .05, d + .05, .04, 'composite_d')
        for f in range(5):
            z = .04 + f * .095
            B(M, x, y, z, w - .06, d - .06, .08, 'glass_blue', bevel=0)
            B(M, x, y, z + .08, w, d, .015, 'composite', bevel=0)
            B(M, x, y - d / 2 + .02, z, w - .03, .035, .03, 'green', bevel=0)
            B(M, x + w / 2 - .02, y, z, .035, d - .03, .03, 'green', bevel=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                B(M, x + sx * (w / 2 - .008), y + sy * (d / 2 - .008), .04, .016, .016, .475, 'composite', bevel=0)
        gable(M, x, y, .515, w - .06, d - .06, .07, 'glass_blue', 'glass_blue', over=0, along_x=False)
        B(M, x, y, .583, .014, d - .05, .01, 'composite', bevel=0)
        cyl(M, (x - w / 2 - .012, y + .08, 0), .012, .52, M_('steel'), 6)
        silo(M, .41, -.14, .042, .20, 'composite', 'composite')
        silo(M, .31, -.15, .042, .17, 'composite', 'composite')
        panels(M, .12, -.27, 0, .22, .14, rows=2)
        B(M, -.23, .02, .09, .06, .06, .012, 'dark')
        for dx, dy in ((-.04, -.04), (.04, -.04), (-.04, .04), (.04, .04)):
            B(M, -.23 + dx, .02 + dy, .096, .034, .034, .004, 'composite', bevel=0)


# ------------------------------------------------------------------ barracks: a long hall behind, a yard in front
def build_barracks(e, M):
    ground = {1: 'dirt', 3: 'cobble', 4: 'cobble', 5: 'asphalt', 6: 'composite_d'}[e]
    B(M, 0, 0, 0, .94, .90, .012, ground)
    if e == 1:
        B(M, .02, .22, .012, .76, .28, .19, 'ant_lime')
        B(M, .02, .22, .012, .77, .29, .055, 'ant_stone')
        gable(M, .02, .22, .202, .76, .28, .10, 'terracotta', 'ant_lime', over=.035)
        for i in range(8):
            column(M, -.33 + i * .1, .025, .012, .17, .015)
        solid(M, .02, .06, .182, .80, .10, .80, .012, .045, 'terracotta', shift=(0, .045))
        windows(M, .02, .22, .76, .28, .1, 6, .028, .05, faces=('-y',))
        for x, y, w, d in ((-.43, -.17, .03, .52), (.43, -.17, .03, .52), (-.25, -.42, .34, .03), (.25, -.42, .34, .03)):
            B(M, x, y, .012, w, d, .09, 'ant_stone')
        for x in (-.09, .09):
            B(M, x, -.42, .012, .05, .05, .15, 'ant_stone')
        mast(M, .0, -.2, .012, .42, .09)
        for x in (-.27, -.21, -.15):
            tube_y(M, x, -.12, .08, .034, .012, 'brass')
            B(M, x, -.11, .012, .008, .008, .07, 'wood', bevel=0)
        for x in (.2, .3):
            cyl(M, (x, -.2, .012), .014, .13, M_('wood'), 6)
            B(M, x, -.2, .10, .08, .016, .016, 'wood', bevel=0)
    elif e == 3:
        B(M, .0, .21, .012, .72, .30, .24, 'render_w')
        band(M, .0, .21, .72, .30, .012, .05, 'stone_light')
        band(M, .0, .21, .72, .30, .24, .022, 'stone_light', out=.014)
        windows(M, .0, .21, .72, .30, .095, 7, .034, .07, frame='stone_light', faces=('-y', '+x', '-x'))
        on_face(M, 0, .21, .72, .30, '-y', 0, .012, .11, .16, 'stone_light', out=.012, thick=.016)
        on_face(M, 0, .21, .72, .30, '-y', 0, .012, .07, .12, 'dark', out=.015)
        hip(M, .0, .21, .262, .72, .30, .15, 'roof_slate', over=.035, ridge=.7)
        B(M, 0, .2, .33, .1, .1, .12, 'render_w')
        solid(M, 0, .2, .45, .13, .13, .008, .008, .10, 'copper')
        mast(M, 0, .2, .53, .15)
        for x, y, w, d in ((-.43, -.17, .035, .5), (.43, -.17, .035, .5)):
            B(M, x, y, .012, w, d, .07, 'stone_light')
        # two field guns and a stack of shot
        for x in (-.22, .2):
            tube_y(M, x, -.19, .042, .034, .014, 'wood')
            tube_y(M, x, -.27, .042, .034, .014, 'wood')
            solid(M, x, -.23, .05, .03, .03, .024, .024, .025, 'brass', shift=(.0, .0))
            B(M, x + .03, -.23, .055, .11, .028, .028, 'iron')
        for x, y, z in ((.0, -.33, .012), (.035, -.33, .012), (.018, -.30, .012), (.018, -.32, .036)):
            ball(M, x, y, z + .006, .017, 'iron', seg=6, rings=2)
    elif e == 4:
        B(M, .0, .22, .012, .80, .28, .27, 'brick')
        band(M, .0, .22, .80, .28, .15, .014, 'stone_light')
        band(M, .0, .22, .80, .28, .282, .018, 'stone_light', out=.012)
        for z in (.06, .19):
            windows(M, .0, .22, .80, .28, z, 9, .03, .062, frame='stone_light', faces=('-y', '+x', '-x'))
        gable(M, .0, .22, .30, .80, .28, .12, 'roof_slate', 'brick')
        for x in (-.3, -.1, .1, .3):
            chimney(M, x, .25, .36, .12)
        B(M, 0, .09, .012, .15, .04, .33, 'brick_dk')
        gable(M, 0, .09, .342, .15, .04, .07, 'roof_slate', 'stone_light', along_x=False, over=.015)
        on_face(M, 0, .09, .15, .04, '-y', 0, .012, .07, .12, 'dark')
        for x in (-.43, .43):
            for y in (-.42, -.28, -.14, .0):
                B(M, x, y, .012, .014, .014, .09, 'iron', bevel=0)
            B(M, x, -.21, .08, .01, .44, .01, 'iron', bevel=0)
        B(M, -.28, -.25, .012, .08, .08, .15, 'wine')
        hip(M, -.28, -.25, .162, .08, .08, .05, 'roof_slate', over=.012)
        on_face(M, -.28, -.25, .08, .08, '-y', 0, .012, .042, .11, 'dark')
        mast(M, .2, -.22, .012, .5, .1)
        for x in (.0, .06, .12):
            solid(M, x, -.36, .012, .012, .012, .012, .012, .12, 'iron', shift=(.02, 0))
    elif e == 5:
        B(M, -.08, .22, .012, .62, .28, .19, 'concrete')
        band(M, -.08, .22, .62, .28, .08, .055, 'glass', out=.003)
        for i in range(-4, 5):
            on_face(M, -.08, .22, .62, .28, '-y', i * .068, .08, .016, .055, 'concrete', out=.008)
        flat(M, -.08, .22, .202, .65, .31)
        on_face(M, -.08, .22, .62, .28, '-y', 0, .012, .07, .11, 'dark', out=.012)
        # watch tower
        x, y = .33, .25
        B(M, x, y, .012, .11, .11, .34, 'concrete')
        B(M, x, y, .352, .17, .17, .09, 'glass')
        for sx in (-.08, .08):
            for sy in (-.08, .08):
                B(M, x + sx, y + sy, .352, .014, .014, .09, 'concrete_dark', bevel=0)
        flat(M, x, y, .442, .20, .20)
        mast(M, x, y, .45, .2, .09)
        vehicle(M, .2, -.17, 'olive', .2)
        vehicle(M, .2, -.30, 'olive', .2)
        for i in range(5):
            B(M, -.36 + i * .07, -.36, .012, .065, .045, .035, 'sandbag', bevel=.012)
        for i in range(4):
            B(M, -.325 + i * .07, -.36, .047, .065, .045, .035, 'sandbag', bevel=.012)
        for i in range(3):
            crate(M, -.36 + i * .07, -.12, .055, .012, 'olive')
    else:
        # a three-storey block, a command tower with radar, a gated fence, vehicles, containers and drones
        x, y, w, d = -.11, .23, .58, .30
        B(M, x, y, .012, w, d, .25, 'composite')
        for z in (.055, .135, .21):
            band(M, x, y, w, d, z, .036, 'glass_blue', out=.003)
        for i in range(-3, 4):
            on_face(M, x, y, w, d, '-y', i * .082, .03, .014, .23, 'composite_d', out=.012, thick=.014)
        flat(M, x, y, .262, w + .02, d + .02, rim='composite_d', floor='composite_d', up=.024)
        panels(M, x - .13, y, .272, .24, .24, rows=3)
        B(M, x + .15, y + .03, .272, .14, .12, .05, 'composite')
        on_face(M, x, y, w, d, '-y', 0, .012, .09, .10, 'dark', out=.016)
        on_face(M, x, y, w, d, '-y', 0, .112, .12, .008, 'light', out=.018)
        # command tower
        x, y = .32, .25
        B(M, x, y, .012, .13, .13, .46, 'composite_d')
        for z in (.15, .30):
            band(M, x, y, .13, .13, z, .012, 'composite', out=.006)
        solid(M, x, y, .472, .15, .15, .21, .21, .07, 'glass_blue', top='composite')
        B(M, x, y, .542, .23, .23, .02, 'composite')
        cyl(M, (x, y, .562), .014, .07, M_('steel'), 6)
        ball(M, x, y, .63, .048, 'composite', seg=10, rings=3)
        mast(M, x + .09, y - .09, .56, .14, .08)
        # fence with a gate
        for fx in (-.45, -.37, -.29, -.21, .21, .29, .37, .45):
            B(M, fx, -.42, .012, .012, .012, .085, 'composite_d', bevel=0)
        for fx in (-.33, .33):
            for z in (.045, .085):
                B(M, fx, -.42, z, .25, .006, .006, 'composite_d', bevel=0)
        for fx in (-.11, .11):
            B(M, fx, -.42, .012, .05, .05, .18, 'composite')
            B(M, fx, -.42, .192, .055, .055, .012, 'light', bevel=0)
        for side in (-.45, .45):
            for fy in (-.34, -.24, -.14, -.04, .06):
                B(M, side, fy, .012, .012, .012, .085, 'composite_d', bevel=0)
            B(M, side, -.18, .085, .006, .48, .006, 'composite_d', bevel=0)
        # equipment
        vehicle(M, .2, -.14, 'composite_d', .2)
        vehicle(M, .2, -.27, 'composite_d', .2)
        for i, z in ((0, .012), (1, .012), (0, .092)):
            B(M, -.33 + i * .02, -.08 - i * .11, z, .17, .085, .078, 'olive' if z < .05 else 'composite_d')
        cyl(M, (-.11, -.22, .012), .085, .008, M_('composite'), 14)
        B(M, -.11, -.22, .045, .06, .06, .016, 'dark')
        for dx, dy in ((-.045, -.045), (.045, -.045), (-.045, .045), (.045, .045)):
            B(M, -.11 + dx, -.22 + dy, .056, .038, .038, .005, 'comp_wall_d', bevel=0)

# ------------------------------------------------------------------ walls
# The pieces run along x from x0 to x1 with the same cross-section, so neighbours join; the post stands on the centre.
def wall_run(M, e, x0, x1):
    cx, L = (x0 + x1) / 2, x1 - x0
    step = .125 if e != 4 else .25
    xs = [-.5 + step / 2 + step * i for i in range(int(round(1 / step)))]
    xs = [x for x in xs if x0 < x < x1]
    if e == 1:
        B(M, cx, 0, 0, L, .26, .07, 'ant_stone_d', bevel=0)
        B(M, cx, 0, .07, L, .21, .25, 'ant_stone', bevel=0)
        B(M, cx, 0, .32, L, .25, .03, 'ant_lime', bevel=0)
        for x in [-.375, -.125, .125, .375]:
            if x0 < x < x1:
                for y in (-.1, .1):
                    B(M, x, y, .35, .15, .05, .055, 'ant_stone', bevel=.006)
                    B(M, x, y, .405, .16, .06, .012, 'ant_lime', bevel=0)
    elif e == 3:
        # a sloped brick face, a stone cordon and a smooth parapet with gun ports
        solid(M, cx, 0, 0, L, .30, L, .21, .28, 'brick')
        B(M, cx, 0, .28, L, .245, .028, 'stone_light', bevel=0)
        B(M, cx, 0, .308, L, .20, .012, 'dirt', bevel=0)
        for y in (-.085, .085):
            solid(M, cx, y, .308, L, .06, L, .035, .08, 'stone_light')
        for x in [-.25, .25]:
            if x0 < x < x1:
                for y in (-.115, .115):
                    B(M, x, y, .325, .05, .012, .04, 'dark', bevel=0)
    elif e == 4:
        # a brick wall with an earth rampart and narrow embrasures
        B(M, cx, 0, 0, L, .26, .06, 'stone_dark', bevel=0)
        B(M, cx, 0, .06, L, .22, .24, 'brick', bevel=0)
        B(M, cx, 0, .30, L, .25, .028, 'stone_light', bevel=0)
        solid(M, cx, 0, .328, L, .20, L, .085, .055, 'sod')
        for y in (-.114, .114):
            B(M, cx, y, .328, L, .022, .028, 'stone_light', bevel=0)
        for i in range(16):
            x = -.484 + i * .0645
            if x0 + .02 < x < x1 - .02:
                y = ((i * 7) % 5 - 2) * .012
                solid(M, x, y, .376, .034, .028, .012, .01, .016 + (i % 3) * .004, 'tuft')
        for x in xs:
            for s in (-1, 1):
                B(M, x, s * .111, .15, .022, .006, .085, 'dark', bevel=0)
                B(M, x, s * .112, .235, .046, .008, .016, 'stone_light', bevel=0)
        for x in (-.375, -.125, .125, .375):
            if x0 < x < x1:
                for s in (-1, 1):
                    B(M, x, s * .116, .06, .035, .016, .24, 'brick_dk', bevel=0)
    elif e == 5:
        # precast concrete: a footing, panels with dark joints and a cap with wire posts
        B(M, cx, 0, 0, L, .24, .05, 'concrete_dark', bevel=0)
        B(M, cx, 0, .05, L, .12, .29, 'concrete', bevel=0)
        B(M, cx, 0, .34, L, .15, .028, 'concrete_dark', bevel=0)
        for x in (-.333, -.167, 0, .167, .333):
            if x0 < x < x1:
                B(M, x, 0, .05, .01, .126, .29, 'concrete_dark', bevel=0)
        for x in xs[::2]:
            B(M, x, 0, .368, .01, .01, .055, 'iron', bevel=0)
        for z in (.392, .42):
            B(M, cx, 0, z, L, .004, .004, 'iron', bevel=0)
    else:
        # grey composite concrete: precast panels with matte joints, a parapet with sensor pods, a thin line of light
        solid(M, cx, 0, 0, L, .24, L, .17, .07, 'comp_wall_d')
        B(M, cx, 0, .07, L, .13, .25, 'comp_wall', bevel=0)
        B(M, cx, 0, .32, L, .17, .022, 'comp_wall_d', bevel=0)
        for s_ in (-1, 1):
            B(M, cx, s_ * .066, .262, L, .004, .007, 'light', bevel=0)
            for x in (-.3333, -.1667, 0, .1667, .3333):
                if x0 < x < x1:
                    B(M, x, s_ * .066, .07, .008, .004, .25, 'dark', bevel=0)
            for x in (-.4167, -.25, -.0833, .0833, .25, .4167):
                if x0 < x < x1:
                    B(M, x, s_ * .068, .11, .09, .006, .09, 'comp_wall_d', bevel=0)
        for x in (-.375, -.125, .125, .375):
            if x0 < x < x1:
                for y in (-.062, .062):
                    B(M, x, y, .342, .15, .028, .05, 'comp_wall', bevel=.004)
        for x in (-.25, .25):
            if x0 < x < x1:
                cyl(M, (x, 0, .342), .012, .045, M_('dark'), 6)
                B(M, x, 0, .387, .034, .03, .022, 'comp_wall_d')


def wall_tower(M, e, half):
    """the tower stump on the tile centre (post and end of a wall)"""
    w = half * 2
    if e == 1:
        B(M, 0, 0, 0, w + .03, w + .03, .07, 'ant_stone_d')
        B(M, 0, 0, .07, w, w, .41, 'ant_stone')
        B(M, 0, 0, .48, w + .05, w + .05, .03, 'ant_lime', bevel=0)
        for face in FACES:
            on_face(M, 0, 0, w, w, face, 0, .34, .05, .075, 'dark')
        for sx in (-1, 1):
            for sy in (-1, 1):
                B(M, sx * (half - .02), sy * (half - .02), .51, .045, .045, .07, 'wood', bevel=0)
        solid(M, 0, 0, .58, w + .09, w + .09, .02, .02, .13, 'terracotta')
    elif e == 3:
        solid(M, 0, 0, 0, w + .12, w + .12, w + .02, w + .02, .33, 'brick')
        for sx in (-1, 1):
            for sy in (-1, 1):
                solid(M, sx * (half + .03), sy * (half + .03), 0, .06, .06, .05, .05, .33, 'stone_light', shift=(-sx * .045, -sy * .045))
        B(M, 0, 0, .33, w + .07, w + .07, .03, 'stone_light')
        solid(M, 0, 0, .36, w + .04, w + .04, w - .01, w - .01, .08, 'stone_light')
        cyl(M, (0, 0, .44), .055, .09, M_('render'), 8)
        ball(M, 0, 0, .53, .07, 'copper', seg=8, squash=.9)
    elif e == 4:
        B(M, 0, 0, 0, w + .04, w + .04, .06, 'stone_dark')
        cyl(M, (0, 0, .06), half + .012, .38, M_('brick'), 10)
        cyl(M, (0, 0, .44), half + .035, .035, M_('stone_light'), 10)
        for i in range(8):
            a = math.pi / 4 * i
            box(M, ((half + .013) * math.cos(a), (half + .013) * math.sin(a), .33), (.012, .026, .07), M_('dark'), bevel=0, rot=a)
        solid(M, 0, 0, .475, w + .02, w + .02, .02, .02, .12, 'roof_slate')
    elif e == 5:
        B(M, 0, 0, 0, w + .04, w + .04, .05, 'concrete_dark')
        solid(M, 0, 0, .05, w + .02, w + .02, w - .04, w - .04, .34, 'concrete')
        B(M, 0, 0, .39, w - .06, w - .06, .045, 'dark')
        B(M, 0, 0, .435, w + .04, w + .04, .045, 'concrete')
        cyl(M, (0, 0, .48), .05, .03, M_('concrete_dark'), 8)
        cyl(M, (0, 0, .51), .005, .09, M_('iron'), 5)
    else:
        solid(M, 0, 0, 0, w + .05, w + .05, w, w, .09, 'comp_wall_d')
        B(M, 0, 0, .09, w - .03, w - .03, .32, 'comp_wall')
        for face in FACES:
            on_face(M, 0, 0, w - .03, w - .03, face, 0, .09, .008, .24, 'dark', out=.003)
            on_face(M, 0, 0, w - .03, w - .03, face, 0, .345, w * .55, .026, 'dark')
        B(M, 0, 0, .41, w + .02, w + .02, .028, 'comp_wall_d')
        B(M, 0, 0, .438, w - .02, w - .02, .006, 'light', bevel=0)
        B(M, 0, 0, .444, w + .01, w + .01, .03, 'comp_wall')
        B(M, -.07, .07, .474, .06, .06, .035, 'comp_wall_d')
        cyl(M, (-.07, .07, .509), .006, .08, M_('steel'), 5)
        cyl(M, (.045, -.04, .474), .05, .03, M_('comp_wall_d'), 10)
        cyl(M, (.045, -.04, .504), .044, .008, M_('light'), 10)
        ball(M, .045, -.04, .512, .046, 'composite', seg=10, rings=3)


def build_wall(piece, e, M):
    if piece == 'wall_straight':
        wall_run(M, e, -.5, .5)
    elif piece == 'wall_arm':
        wall_run(M, e, 0, .5)
    elif piece == 'wall_post':
        wall_tower(M, e, .16)
    else:
        wall_run(M, e, .1, .5)
        wall_tower(M, e, .135)


# ------------------------------------------------------------------ the list
ERAS = (1, 3, 4, 5, 6)      # era II is the base model
BASE = {}                   # id -> (kind, tier, builder, owner)
BASE['city_center'] = ('cityCenter', 1, build_city, True)
for t in (1, 2, 3):
    BASE[f'housing_{t}'] = ('housing', t, lambda e, M, t=t: build_housing(e, t, M), False)
BASE['farm'] = ('farm', 1, build_farm, False)
BASE['barracks'] = ('barracks', 1, build_barracks, True)
for piece, kind in (('wall_straight', 'wall'), ('wall_arm', 'wallArm'), ('wall_post', 'wallPost'), ('wall_end', 'wallEnd')):
    BASE[piece] = (kind, 1, lambda e, M, p=piece: build_wall(p, e, M), False)

def run(models, manifest_file, eras_of=lambda base: ERAS):
    """builds `id -> (kind, tier, builder, owner)` in the eras of each and writes the manifest fragment; ids given after the
    out dir build only those (the fragment is always whole)"""
    entries = []
    args = sys.argv[sys.argv.index('--') + 1:]
    for base, (kind, tier, builder, owner) in models.items():
        for e in eras_of(base):
            name = f'{base}_e{e}'
            entries.append(dict(id=name, file=f'{name}.glb', kind=kind, era=e, tier=tier, scale=1.0, groundOffset=0,
                                yawDegrees=0, ownerMaterial='owner_cloth' if owner else None, attachments={}, status='draft'))
            if len(args) > 1 and name not in args[1:] and base not in args[1:]:
                continue
            reset(); MATS.clear()
            M = Mesh(name)
            extra = builder(e, M) or []                       # further objects (the sails of a mill)
            export_objects([M.finish()] + [x.finish_at() for x in extra], name)
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), manifest_file), 'w') as f:
        json.dump(entries, f, indent=2)
        f.write('\n')
    print('done')


if __name__ == '__main__':
    run(BASE, 'manifest_eras.json')
