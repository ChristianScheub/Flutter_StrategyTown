"""People on foot in the realistic look of the land units: settler, farmer, lumberjack, miner, architect, commander,
soldier_troop, archer, mercenary, musketeer. Run: python3 build_people.py -- <out dir> [model id ...]

Built like build_land.py (kit landkit.py, the soldier of build_land.py, the same atlas): parts in metres, a person of
1.80 m is 0.285 of a tile, front = -y in blender (+z in the glb). Workers are one person with the tool and the things of
the trade beside them; the fighters are groups of three; the commander stands with a standard. The player colour is only
an armband, a small pennant or a band (material owner_cloth)."""
import math, sys
from modelkit import reset
from landkit import *
from build_land import figure, limb, oval, people_model, SECTION

# ------------------------------------------------------------------ shared parts
def finish(M):
    """centres the model on the tile, puts its lowest point on the ground and exports it"""
    vs = M.bm.verts
    lo = [min(v.co[i] for v in vs) for i in range(3)]
    hi = [max(v.co[i] for v in vs) for i in range(3)]
    off = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    for v in vs:
        v.co -= off
    M.export()

def flag(M, x, y, z0, z1, w=.42, h=.26, pole='wood'):
    """a pole from z0 to z1 with the player's small swallow tailed pennant"""
    M.rod((x, y, z0), (x, y, z1), .022, pole, seg=5)
    M.ball((x, y, z1 + .03), (.035, .035, .055), 'brass', seg=6, rings=4)
    M.side([(y + .02, z1), (y + w, z1 - h * .12), (y + w * .68, z1 - h / 2), (y + w, z1 - h * .88), (y + .02, z1 - h)],
           x - .012, x + .012, 'owner')

def spoked_wheel(M, x, y, r, w=.09, spokes=10, rim='wood'):
    """cart or gun wheel with felloes, iron tyre, spokes and hub; axle along x"""
    n = 16
    for k in range(n):
        a = 2 * math.pi * (k + .5) / n
        for rr, th, ww, tile in ((r - .05, .08, w, rim), (r, .025, w * .85, 'gunmetal')):
            M.box((x, y + rr * math.cos(a), r + rr * math.sin(a)), (ww, 2 * rr * math.sin(math.pi / n) * 1.04, th), tile,
                  rot=(a - math.pi / 2, 0, 0))
    for k in range(spokes):
        a = 2 * math.pi * k / spokes
        M.rod((x, y, r), (x, y + (r - .06) * math.cos(a), r + (r - .06) * math.sin(a)), .03, rim, seg=4, caps=False)
    M.rod((x - w * .9, y, r), (x + w * .9, y, r), r * .18, rim, seg=8)
    M.rod((x - w * 1.1, y, r), (x + w * 1.1, y, r), r * .07, 'gunmetal', seg=6)

def disc(M, c, r, th, tile, axis=(0, -1, 0), seg=12, bevel=0.0):
    c, a = Vector(c), Vector(axis).normalized()
    M.rod(c - a * th / 2, c + a * th / 2, r, tile, seg=seg, bevel=bevel)

def brim(M, z, r, tile, crown=.1, top=.13, band='leather', tilt=0.0, seg=12):
    """a brimmed hat on a head at height z (the head centre)"""
    dz = math.sin(tilt)
    def ring(zz, rx, ry, lift=0.0):
        return [(x, y, zz + lift * x / rx) for x, y, _ in oval(0, 0, zz, rx, ry, seg)]
    M.loft([ring(z + .06, r, r * 1.08, dz * r), ring(z + .08, r * .96, r * 1.04, dz * r)], tile)
    M.loft([ring(z + .075, .112, .128), ring(z + .075 + top, crown, crown * 1.15)], tile)
    M.loft([ring(z + .082, .116, .132), ring(z + .115, .113, .129)], band)

def plume(M, z, tile='red', back=.0):
    M.cable([(0, .02 + back, z + .12), (.0, .09 + back, z + .26), (0, .2 + back, z + .25)], .035, tile, seg=5)
    M.ball((0, .23 + back, z + .22), (.04, .075, .05), tile, seg=6, rings=4)

def along(a, b, d):
    """the point d metres beyond b on the line from a"""
    a, b = Vector(a), Vector(b)
    return b + (b - a).normalized() * d

def stick(M, a, b, r, tile='wood', seg=6):
    M.rod(tuple(a), tuple(b), r, tile, seg=seg)

# ------------------------------------------------------------------ workers
def settler():
    """a traveller with pack and staff beside a loaded handcart"""
    M = people_model('settler')
    right, left = (.36, -.2, 1.12), (-.28, -.2, 1.02)
    def kit(M, z0):
        stick(M, (.40, -.24, .02), (.34, -.19, 1.62), .025)
        brim(M, 1.66, .21, 'leather', band='boot')
    figure(M, (.42, -.35, 0), math.radians(12), stride=.9, coat='canvas', pants='leather', head='hair',
           hands=(right, left), weapon=None, pack=True, skirt=.74, gear=kit)
    # the handcart
    cx, cy = -.55, .3
    for s in (-1, 1):
        spoked_wheel(M, cx + s * .5, cy + .05, .46)
        M.box((cx + s * .36, cy, .78), (.06, 1.3, .22), 'wood', bevel=.012)
        M.rod((cx + s * .34, cy - .6, .68), (cx + s * .3, cy - 1.15, .5), .033, 'wood', seg=6)
        M.rod((cx + s * .34, cy - .5, .66), (cx + s * .34, cy - .52, .0), .028, 'wood', seg=5)     # the prop
    M.box((cx, cy, .68), (.78, 1.3, .07), 'wood', bevel=.01)
    for y in (-.65, .65):
        M.box((cx, cy + y, .78), (.72, .06, .2), 'wood', bevel=.012)
    M.rod((cx - .5, cy + .05, .46), (cx + .5, cy + .05, .46), .04, 'gunmetal', seg=6)
    M.box((cx - .13, cy + .34, .96), (.44, .5, .42), 'leather', bevel=.05)                           # chest
    for y in (.22, .46):
        M.box((cx - .13, cy + y, .97), (.46, .05, .45), 'gunmetal')
    M.rod((cx + .2, cy - .28, .72), (cx + .2, cy - .28, 1.2), .17, 'wood', seg=12, bevel=.04)        # barrel
    for z in (.82, 1.08):
        M.rod((cx + .2, cy - .28, z), (cx + .2, cy - .28, z + .035), .176, 'gunmetal', seg=12, caps=False)
    for x, y, z in ((-.18, -.3, .93), (-.14, -.06, .9), (.18, .22, .9)):
        M.ball((cx + x, cy + y, z), (.17, .2, .22), 'canvas', seg=9, rings=6)                        # sacks
        M.ball((cx + x, cy + y, z + .23), (.06, .06, .06), 'canvas', seg=6, rings=4)
    M.rod((cx - .4, cy + .1, 1.24), (cx + .4, cy + .12, 1.24), .12, 'sand', seg=10, bevel=.03)       # rolled blanket
    M.rod((cx + .34, cy - .5, .9), (cx + .3, cy + .85, 1.22), .022, 'wood', seg=5)                   # spade
    M.box((cx + .3, cy + .97, 1.25), (.17, .26, .025), 'gunmetal', rot=(math.radians(14), 0, 0), bevel=.01)
    flag(M, cx - .34, cy + .62, .7, 2.0)
    finish(M)

def farmer():
    """straw hat and scythe, two sheaves and a basket"""
    M = people_model('farmer')
    right, left = (.46, -.26, 1.36), (.34, -.34, .98)                                              # both on the snath
    def kit(M, z0):
        top = Vector((.48, -.22, 2.22))
        M.cable([(.34, -.38, .03), left, right, tuple(top)], .032, 'wood', seg=6)
        M.rod(left, (.23, -.42, 1.02), .022, 'wood', seg=5)                                          # grip
        pts = [top, Vector((.16, -.34, 2.27)), Vector((-.2, -.42, 2.16)), Vector((-.46, -.45, 1.9))]  # the long blade
        widths = [.14, .13, .09, .01]
        for (p, q), (w0, w1) in zip(zip(pts[:-1], pts[1:]), zip(widths[:-1], widths[1:])):
            th = Vector((0, .012, 0))
            M.loft([[tuple(p - th), tuple(p - th - Vector((0, 0, w0))), tuple(p + th - Vector((0, 0, w0))), tuple(p + th)],
                    [tuple(q - th), tuple(q - th - Vector((0, 0, w1))), tuple(q + th - Vector((0, 0, w1))), tuple(q + th)]], 'stone')
        brim(M, 1.66, .28, 'sand', top=.11, band='leather')
        M.loft([oval(0, 0, .72, .2, .15), oval(0, 0, 1.06, .168, .12)], 'leather')                   # work apron skirt
        M.box((0, -.13, 1.27), (.2, .03, .24), 'leather', bevel=.01)
    figure(M, (.12, -.05, 0), math.radians(8), legs='walk', stride=.7, coat='canvas', pants='boot', head='hair',
           hands=(right, left), weapon=None, pack=False, gear=kit)
    for x, y, k in ((-.78, .28, 1.0), (-.52, .72, .9), (.78, .4, .85)):                              # sheaves of corn
        M.rod((x, y, 0), (x, y, .55 * k), .24 * k, 'sand', r1=.09 * k, seg=10, caps=True)
        M.rod((x, y, .55 * k), (x, y, .98 * k), .09 * k, 'sand', r1=.24 * k, seg=10, caps=True)
        M.rod((x, y, .50 * k), (x, y, .59 * k), .115 * k, 'leather', seg=10)
        for i in range(7):
            a = i * 2 * math.pi / 7
            M.ball((x + .15 * k * math.cos(a), y + .15 * k * math.sin(a), 1.02 * k), (.045, .045, .1), 'brass', seg=6, rings=4)
    M.rod((.68, -.3, 0), (.68, -.3, .24), .15, 'wood', r1=.2, seg=12)                                # basket
    for x, y in ((.62, -.33), (.74, -.27), (.68, -.22), (.7, -.38)):
        M.ball((x, y, .25), (.07, .07, .06), 'red', seg=6, rings=4)
    finish(M)

def log(M, a, b, r, seg=10):
    """a log with bark and pale cut ends"""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    M.rod(a, b, r, 'wood', seg=seg)
    for p, s in ((a, -1), (b, 1)):
        M.rod(p, p + d * s * .012, r * .82, 'sand', seg=seg)
        M.rod(p + d * s * .012, p + d * s * .016, r * .22, 'wood', seg=6)

def lumberjack():
    """red shirt, a big felling axe over the shoulder, a stump and a stack of logs"""
    M = people_model('lumberjack')
    right, left = (.3, -.24, 1.08), (-.1, -.3, 1.28)
    def kit(M, z0):
        butt = along((-.1, -.3, 1.28), right, .26); head = along(right, (-.1, -.3, 1.28), .55)
        stick(M, butt, head, .032)
        d = (head - butt).normalized()
        side = d.cross(Vector((0, 1, 0))).normalized()
        if side.z < 0:
            side = -side
        p = head - d * .08
        def quad(c, half, th):
            return [tuple(c - d * half + Vector((0, -th, 0))), tuple(c + d * half + Vector((0, -th, 0))),
                    tuple(c + d * half + Vector((0, th, 0))), tuple(c - d * half + Vector((0, th, 0)))]
        M.loft([quad(p - side * .07, .065, .045), quad(p + side * .05, .07, .045), quad(p + side * .13, .065, .028),
                quad(p + side * .22, .15, .006)], 'stone')
        M.ball((0, .0, 1.75), (.115, .13, .085), 'coat', seg=10, rings=5, cut=-.1)                   # knitted cap
        M.rod((0, 0, 1.735), (0, 0, 1.775), .118, 'canvas', seg=10, caps=False)
        M.ball((0, -.07, 1.595), (.075, .05, .06), 'boot', seg=8, rings=4)                           # beard
        for x in (-.09, .09):
            M.cable([(x, -.11, 1.08), (x * 1.1, -.14, 1.3), (x, -.09, 1.49)], .016, 'boot')          # braces
    figure(M, (.2, -.12, 0), math.radians(6), legs='stand', coat='red', pants='coat', head='hair', hands=(right, left),
           weapon=None, pack=False, gear=kit)
    M.rod((-.68, -.12, 0), (-.68, -.12, .42), .25, 'wood', r1=.22, seg=12)                            # stump
    M.rod((-.68, -.12, .42), (-.68, -.12, .435), .19, 'sand', seg=12)
    M.ball((-.68, -.12, .43), (.06, .06, .012), 'wood', seg=8, rings=4)
    for x, z, dy in ((-.72, .17, 0), (-.37, .17, .08), (-.02, .17, -.04), (-.545, .46, .05), (-.2, .46, 0),
                     (-.37, .75, .03)):
        log(M, (x - .1, .55 + dy, z), (x + .55, 1.0 + dy, z), .17)
    for x, y, a in ((.72, -.05, .4), (.55, .25, -.6)):                                                # split billets
        log(M, (x, y, .07), (x + .34 * math.cos(a), y + .34 * math.sin(a), .07), .07, seg=6)
    finish(M)

def miner():
    """helmet with lamp, a pickaxe on the shoulder, an ore cart on short rails"""
    M = people_model('miner')
    right, left = (.25, -.28, 1.12), (-.3, -.04, .9)
    def kit(M, z0):
        butt = Vector((.22, -.46, .9)); head = Vector((.34, .2, 1.86))
        stick(M, butt, head, .033)
        d = (head - butt).normalized()
        side = d.cross(Vector((1, 0, 0))).normalized()
        p = head - d * .04
        M.ball(tuple(p), (.055, .06, .075), 'gunmetal', seg=8, rings=4)
        for s in (-1, 1):
            a = p + side * s * .2 - d * .03; b = p + side * s * .42 - d * .14
            M.rod(p, a, .04, 'steel', r1=.028, seg=6, caps=False)
            M.rod(a, b, .028, 'steel', r1=.004, seg=6)
        M.ball((0, 0, 1.73), (.135, .15, .11), 'brass', seg=12, rings=6, cut=-.05)                   # hard helmet
        M.loft([oval(0, -.01, 1.72, .15, .175, 12), oval(0, -.01, 1.737, .14, .163, 12)], 'brass')
        M.rod((0, -.14, 1.77), (0, -.19, 1.77), .045, 'gunmetal', seg=10)                             # lamp
        M.rod((0, -.19, 1.77), (0, -.2, 1.77), .03, 'ivory', seg=8)
        M.ball((0, -.07, 1.59), (.07, .045, .055), 'boot', seg=8, rings=4)
    figure(M, (.4, -.2, 0), math.radians(10), legs='stand', coat='coat', pants='leather', head='hair', hands=(right, left),
           weapon=None, pack=False, gear=kit)
    cx, cy = -.55, .2                                                                                 # ore cart
    for s in (-1, 1):
        M.box((cx + s * .27, cy, .035), (.06, 1.55, .07), 'steel')
        for y in (-.3, .3):
            M.rod((cx + s * .23, cy + y, .21), (cx + s * .31, cy + y, .21), .14, 'gunmetal', seg=12, bevel=.02)
    for i in range(5):
        M.box((cx, cy - .62 + i * .31, .015), (.8, .13, .05), 'wood')
    def rect(z, hx, hy):
        return [(cx - hx, cy - hy, z), (cx + hx, cy - hy, z), (cx + hx, cy + hy, z), (cx - hx, cy + hy, z)]
    M.loft([rect(.3, .25, .36), rect(.82, .39, .52)], 'wood', bevel=.02)
    for z, hx, hy in ((.33, .265, .375), (.8, .395, .525)):
        M.loft([rect(z, hx, hy), rect(z + .06, hx + .008, hy + .01)], 'gunmetal')
    rng = np.random.default_rng(5)
    for i in range(16):
        x, y = rng.uniform(-.25, .25), rng.uniform(-.38, .38)
        r = rng.uniform(.11, .18)
        M.ball((cx + x, cy + y, .84 + .14 * (1 - abs(x) * 2.5) * (1 - abs(y))), (r, r, r * .8),
               'brass' if i % 6 == 0 else 'stone', seg=6, rings=4, rot=(rng.uniform(0, 3), rng.uniform(0, 3), 0))
    for x, y, r in ((.85, .25, .2), (1.05, .05, .13), (.72, .5, .14), (.98, .45, .1)):
        M.ball((x, y, r * .6), (r, r * .9, r * .75), 'stone', seg=7, rings=4)
    M.ball((.84, .22, .3), (.06, .06, .05), 'brass', seg=6, rings=4)
    finish(M)

def architect():
    """long coat and hat, a drawing table with the plan and a theodolite on its tripod"""
    M = people_model('architect')
    right, left = (.14, -.38, 1.14), (-.3, -.1, 1.0)
    def kit(M, z0):
        M.rod((-.42, -.26, .98), (-.2, .08, 1.1), .045, 'ivory', seg=10)                              # rolled plans
        M.rod((-.33, -.12, 1.028), (-.29, -.06, 1.048), .048, 'red', seg=10, caps=False)
        brim(M, 1.66, .19, 'boot', crown=.1, top=.19, band='red')
        M.box((0, -.125, 1.4), (.075, .02, .16), 'ivory')
        for s in (-1, 1):
            M.box((s * .07, -.12, 1.43), (.055, .02, .17), 'boot', rot=(0, s * math.radians(26), 0))
    figure(M, (.35, .05, 0), math.radians(-14), legs='stand', coat='coat', pants='gunmetal', head='hair',
           hands=(right, left), weapon=None, pack=False, skirt=.56, gear=kit)
    cx, cy = .1, -.66                                                                                  # drawing table
    tilt = math.radians(16)
    for x in (-.44, .44):
        for y in (-.24, .24):
            M.rod((cx + x, cy + y, 0), (cx + x * .94, cy + y * .9, .86 + y * .28), .035, 'wood', seg=6)
    M.box((cx, cy, .9), (1.08, .7, .06), 'wood', rot=(tilt, 0, 0), bevel=.012)
    def on(x, y, h=0.0):
        return (cx + x, cy + y * math.cos(tilt) - (.035 + h) * math.sin(tilt), .9 + y * math.sin(tilt) + (.035 + h) * math.cos(tilt))
    M.box(on(0, 0), (.86, .54, .012), 'ivory', rot=(tilt, 0, 0))
    for x, y, w, h in ((-.2, .1, .3, .014), (-.2, -.1, .3, .014), (-.35, 0, .014, .2), (-.05, 0, .014, .2),
                       (.2, .08, .26, .014), (.2, -.12, .26, .014), (.08, -.02, .014, .2), (.32, -.02, .014, .2),
                       (0, -.19, .7, .012)):
        M.box(on(x, y, .008), (w, h, .006), 'glass', rot=(tilt, 0, 0))
    M.rod(on(-.43, .27, .03), on(.43, .27, .03), .034, 'ivory', seg=8)
    tx, ty = -.78, .2                                                                                  # theodolite
    for a in (90, 210, 330):
        a = math.radians(a)
        M.rod((tx + .38 * math.cos(a), ty + .38 * math.sin(a), 0), (tx + .03 * math.cos(a), ty + .03 * math.sin(a), 1.18),
              .028, 'wood', seg=6)
    M.rod((tx, ty, 1.16), (tx, ty, 1.23), .12, 'brass', seg=10)
    for s in (-1, 1):
        M.box((tx + s * .08, ty, 1.33), (.03, .07, .2), 'brass')
    M.rod((tx, ty + .17, 1.38), (tx, ty - .19, 1.4), .055, 'brass', seg=10)
    M.rod((tx, ty - .19, 1.4), (tx, ty - .22, 1.401), .065, 'gunmetal', seg=10)
    for x, y in ((.78, -.32), (.9, .2)):                                                                # survey posts
        for i in range(5):
            M.rod((x, y, i * .25), (x, y, i * .25 + .25), .028, 'red' if i % 2 == 0 else 'ivory', seg=6)
    M.box((.72, .5, .12), (.45, .3, .24), 'stone', bevel=.025)                                          # building stones
    M.box((.42, .62, .12), (.34, .3, .24), 'stone', rot=(0, 0, .25), bevel=.025)
    M.box((.66, .52, .36), (.4, .28, .22), 'stone', rot=(0, 0, -.15), bevel=.025)
    flag(M, -.42, .66, 0, 1.75)
    finish(M)

# ------------------------------------------------------------------ the commander
def sword(M, grip, tip_dir, length=.85, wide=.055):
    """hilt at `grip`, the blade towards tip_dir"""
    g = Vector(grip); d = Vector(tip_dir).normalized()
    side = d.cross(Vector((0, 1, 0)))
    side = side.normalized() if side.length > .1 else Vector((1, 0, 0))
    M.rod(g - d * .13, g + d * .07, .022, 'leather', seg=6)
    M.ball(tuple(g - d * .14), (.033, .033, .033), 'brass', seg=6, rings=4)
    M.rod(g + d * .08 - side * .13, g + d * .08 + side * .13, .022, 'brass', seg=6)
    def quad(t, w):
        c = g + d * t
        return [tuple(c - side * w), tuple(c + Vector((0, -.012, 0))), tuple(c + side * w), tuple(c + Vector((0, .012, 0)))]
    M.loft([quad(.09, wide), quad(length * .82, wide * .8), quad(length, .004)], 'steel')

def cuirass(M, tile='steel', grow=0.0):
    M.loft([oval(0, -.01, 1.07, .18 + grow, .135 + grow), oval(0, -.025, 1.28, .222 + grow, .162 + grow),
            oval(0, 0, 1.45, .213 + grow, .125 + grow)], tile)

def commander():
    M = people_model('commander')
    right, left = (.36, -.34, 1.3), (-.4, -.12, 1.2)
    def kit(M, z0):
        cuirass(M)
        M.loft([oval(0, -.005, 1.065, .19, .145), oval(0, -.005, 1.11, .19, .145)], 'brass')
        for s in (-1, 1):
            M.ball((s * .215, 0, 1.455), (.115, .115, .08), 'steel', seg=8, rings=5, cut=-.1)
            M.box((s * .1, -.1, .9), (.15, .05, .26), 'steel', rot=(math.radians(10), 0, 0), bevel=.012)
        def cape(z, half, y, depth=.035):
            pts = [(-half, y - .06), (-half * .5, y), (0, y + .02), (half * .5, y), (half, y - .06)]
            return [(x, yy, z) for x, yy in pts] + [(x, yy + depth, z) for x, yy in reversed(pts)]
        M.loft([cape(1.50, .24, .12), cape(1.1, .3, .2), cape(.34, .42, .34)], 'red')
        M.ball((0, 0, 1.70), (.128, .145, .125), 'steel', seg=12, rings=6, cut=-.1)
        M.loft([oval(0, 0, 1.69, .14, .16, 12), oval(0, 0, 1.71, .13, .148, 12)], 'brass')
        plume(M, 1.71)
        sword(M, right, (.12, -.42, .9), .9)
    before = set(M.bm.verts)
    figure(M, (0, 0, 0), math.radians(6), legs='stand', coat='coat', pants='boot', head='hair', hands=(right, left),
           weapon=None, pack=False, gear=kit)
    for v in [v for v in M.bm.verts if v not in before]:
        v.co = v.co * 1.1 + Vector((.12, -.1, 0))
    # the standard, held in the left hand
    px, py = -.34, -.23
    M.rod((px, py, 0), (px, py, 2.75), .032, 'wood', seg=8)
    M.ball((px, py, 2.82), (.07, .045, .1), 'brass', seg=8, rings=5)
    M.rod((px - .02, py, 2.6), (px - .66, py, 2.6), .024, 'brass', seg=6)
    M.box((px - .34, py, 2.29), (.56, .025, .58), 'owner')
    M.box((px - .34, py - .018, 2.29), (.2, .012, .3), 'brass', rot=(0, math.radians(45), 0))
    for i in range(4):
        M.box((px - .55 + i * .14, py, 1.96), (.07, .02, .09), 'brass')
    finish(M)

# ------------------------------------------------------------------ fighters
def soldier_troop():
    """three foot soldiers with iron hats, mail, swords and round shields"""
    M = people_model('soldier_troop')
    right, left = (.36, -.26, 1.12), (-.22, -.3, 1.14)
    def kit(M, z0):
        M.loft([oval(0, -.012, .66, .2, .15), oval(0, -.012, 1.05, .175, .127), oval(0, -.025, 1.30, .212, .147),
                oval(0, -.005, 1.43, .2, .128)], 'canvas')                                            # surcoat
        M.loft([oval(0, -.012, 1.03, .183, .135), oval(0, -.012, 1.09, .181, .134)], 'leather')
        M.ball((0, 0, 1.73), (.128, .145, .115), 'steel', seg=12, rings=6, cut=-.05)                  # kettle hat
        M.loft([oval(0, 0, 1.70, .2, .22, 12), oval(0, 0, 1.73, .128, .145, 12)], 'steel')
        sword(M, right, (.05, -.55, .8), .85)
        c = Vector((-.24, -.36, 1.13))
        disc(M, c, .32, .05, 'wood', seg=14, bevel=.012)
        disc(M, c, .332, .028, 'gunmetal', seg=14)
        disc(M, c + Vector((0, -.022, 0)), .292, .02, 'red', seg=14)
        for a in (0, math.pi / 2):
            M.box(tuple(c + Vector((0, -.036, 0))), (.55, .012, .06), 'ivory', rot=(0, a, 0))
        M.ball(tuple(c + Vector((0, -.05, 0))), (.085, .055, .085), 'steel', seg=8, rings=5)
    for i, (at, yaw, st) in enumerate(SECTION):
        figure(M, at, yaw, stride=st, coat='gunmetal', pants='leather', head='hair', hands=(right, left), weapon=None,
               pack=False, gear=kit)
    flag(M, .98, .62, 0, 2.2)
    finish(M)

def quiver(M):
    M.rod((.1, .19, .98), (-.1, .2, 1.52), .075, 'leather', seg=8)
    for i, (x, y) in enumerate(((-.14, .17), (-.1, .23), (-.07, .17))):
        M.rod((x + .03, y, 1.45), (x - .05, y, 1.74), .011, 'wood', seg=4)
        M.box((x - .045, y, 1.72), (.012, .07, .1), 'ivory', rot=(0, math.radians(-16), 0))

def longbow(M, c, draw=None):
    """a bow standing upright at the grip c, bent towards -y; `draw` is the hand that pulls the string"""
    c = Vector(c)
    pts = [c + Vector((0, y, z)) for y, z in ((.2, -.78), (.07, -.55), (-.02, -.25), (0, 0), (-.02, .25), (.07, .55), (.2, .78))]
    M.cable([tuple(p) for p in pts], .026, 'wood', seg=5)
    mid = Vector(draw) if draw else (pts[0] + pts[-1]) / 2
    M.cable([tuple(pts[0]), tuple(mid), tuple(pts[-1])], .008, 'ivory', seg=4)
    if draw:
        tip = along(draw, c, .2)
        M.rod(Vector(draw), tip, .012, 'wood', seg=4)
        M.rod(tip, along(draw, tip, .09), .032, 'steel', r1=.003, seg=5)

def archer():
    M = people_model('archer')
    grip, nock = (-.05, -.64, 1.45), (.07, -.08, 1.5)
    def hood(M, z0):
        M.ball((0, .025, 1.69), (.118, .128, .14), 'paint_dark', seg=10, rings=7)
        M.box((0, -.095, 1.665), (.115, .025, .11), 'skin', bevel=.015)
        M.loft([oval(0, .0, 1.40, .245, .14), oval(0, 0, 1.55, .12, .11)], 'paint_dark')             # short cape
        quiver(M)
    def shoot(M, z0):
        hood(M, z0)
        longbow(M, grip, nock)
    def walk(M, z0):
        hood(M, z0)
        longbow(M, (.36, -.12, .95))
    kit = ((math.radians(-52), 'stand', (nock, grip), shoot), (math.radians(-46), 'walk', (nock, grip), shoot),
           (math.radians(8), 'walk', ((.36, -.12, .95), (-.26, -.1, .9)), walk))
    for (at, _, st), (yaw, legs, hands, gear) in zip(SECTION, kit):
        figure(M, at, yaw, legs=legs, stride=st, coat='paint', pants='leather', head='hair', hands=hands, weapon=None,
               pack=False, skirt=.78, gear=gear)
    flag(M, .98, .68, 0, 2.1)
    finish(M)

def beret(M, tile, feather):
    M.ball((.03, 0, 1.765), (.175, .18, .05), tile, seg=12, rings=5, rot=(0, math.radians(14), 0))
    M.rod((0, 0, 1.72), (0, 0, 1.755), .115, tile, seg=10)
    M.cable([(.1, .02, 1.79), (.22, .1, 1.9), (.24, .24, 1.88)], .024, feather, seg=5)
    M.ball((.24, .27, 1.85), (.035, .07, .045), feather, seg=6, rings=4)

def puffs(M, tile, slash):
    """the wide slashed sleeves and breeches of the hired soldier"""
    for s in (-1, 1):
        M.ball((s * .24, 0, 1.36), (.11, .11, .13), tile, seg=8, rings=5)
        M.box((s * .345, -.01, 1.36), (.02, .05, .2), slash)
        M.ball((s * .12, -.02, .76), (.125, .13, .17), tile, seg=8, rings=5)
        M.box((s * .12, -.148, .76), (.04, .02, .24), slash)

def mercenary():
    """three hired soldiers: a two handed sword, a crossbow and an axe with a buckler"""
    M = people_model('mercenary')
    def greatsword(M, z0):
        puffs(M, 'red', 'ivory'); beret(M, 'red', 'ivory')
        sword(M, (.2, -.3, 1.14), (.12, .5, .85), 1.45, .07)
    def crossbow(M, z0):
        puffs(M, 'sand', 'red'); beret(M, 'boot', 'red'); cuirass(M)
        rot = (math.radians(-6), 0, 0)
        M.box((0, -.42, 1.13), (.08, .78, .09), 'wood', rot=rot, bevel=.012)
        bow = [(-.42, -.66, 1.15), (-.24, -.75, 1.17), (0, -.79, 1.18), (.24, -.75, 1.17), (.42, -.66, 1.15)]
        M.cable(bow, .028, 'gunmetal', seg=5)
        M.cable([bow[0], (0, -.45, 1.19), bow[-1]], .008, 'ivory')
        M.rod((0, -.45, 1.19), (0, -.92, 1.22), .012, 'steel', seg=4)
    def axe(M, z0):
        puffs(M, 'canvas', 'boot'); cuirass(M, 'leather', .005)
        M.ball((0, 0, 1.70), (.128, .145, .125), 'gunmetal', seg=10, rings=6, cut=-.1)
        M.loft([oval(0, 0, 1.695, .138, .157), oval(0, 0, 1.725, .13, .148)], 'brass')
        head = Vector((.42, -.42, 1.72))
        stick(M, along(tuple(head), (.34, -.26, 1.12), .25), head, .028)
        M.loft([[(.42, -.45, 1.62), (.42, -.45, 1.76), (.42, -.40, 1.76), (.42, -.40, 1.62)],
                [(.66, -.445, 1.5), (.66, -.445, 1.86), (.66, -.435, 1.86), (.66, -.435, 1.5)]], 'steel')
        disc(M, (-.26, -.34, 1.13), .2, .05, 'gunmetal', seg=12, bevel=.012)
        M.ball((-.26, -.38, 1.13), (.065, .045, .065), 'brass', seg=8, rings=5)
    kit = (((.2, -.3, 1.14), (-.02, -.34, .98), greatsword), ((.08, -.22, 1.1), (-.05, -.52, 1.1), crossbow),
           ((.34, -.26, 1.12), (-.26, -.27, 1.12), axe))
    looks = (('red', 'sand'), ('sand', 'boot'), ('canvas', 'coat'))
    for (at, yaw, st), (right, left, gear), (coat, pants) in zip(SECTION, kit, looks):
        figure(M, at, yaw, legs='stand' if gear is crossbow else 'walk', stride=st, coat=coat, pants=pants, head='hair',
               hands=(right, left), weapon=None, pack=False, gear=gear)
    flag(M, .98, .66, 0, 2.15)
    finish(M)

def musket(M, butt, muzzle):
    b, m = Vector(butt), Vector(muzzle)
    d = (m - b).normalized(); L = (m - b).length
    at = lambda t: b + d * (L * t)
    rot = d.to_track_quat('X', 'Z').to_euler()
    M.box(tuple(at(.1)), (.2 * L, .055, .12), 'wood', rot=rot, bevel=.012)
    M.rod(at(.18), at(.7), .033, 'wood', seg=6)
    M.rod(at(.3), at(1.0), .019, 'gunmetal', seg=6)
    M.rod(at(.22), at(.34), .036, 'brass', seg=6)

def musketeer():
    """three musketeers: wide feathered hats, long coats and matchlocks, one of them firing from a rest"""
    M = people_model('musketeer')
    def dress(M, z0):
        brim(M, 1.66, .25, 'boot', crown=.095, top=.12, band='leather', tilt=.22)
        plume(M, 1.72, 'ivory')
        M.cable([(-.19, -.06, 1.47), (-.05, -.155, 1.28), (.14, -.125, 1.05)], .028, 'leather')
        for t in (.25, .45, .65, .85):
            p = Vector((-.19, -.09, 1.47)).lerp(Vector((.14, -.15, 1.05)), t)
            M.rod(p, p + Vector((0, -.02, -.11)), .022, 'wood', seg=6)                                # powder charges
        M.loft([oval(0, -.005, 1.38, .26, .15), oval(0, 0, 1.50, .19, .11), oval(0, 0, 1.55, .09, .085)], 'ivory')
    def aim(M, z0):
        dress(M, z0)
        musket(M, (.1, -.06, 1.42), (-.02, -1.35, 1.45))
        M.rod((-.01, -.86, 0), (-.01, -.86, 1.36), .022, 'wood', seg=5)                               # the rest
        M.cable([(-.06, -.86, 1.43), (-.01, -.86, 1.36), (.05, -.86, 1.43)], .014, 'gunmetal')
    def carry(M, z0):
        dress(M, z0)
        musket(M, (.3, -.24, .82), (.27, .06, 2.2))
        M.rod((-.36, -.1, .02), (-.3, -.06, 1.22), .022, 'wood', seg=5)
    kit = ((math.radians(-40), 'stand', ((.1, -.2, 1.38), (-.02, -.6, 1.36)), aim),
           (math.radians(14), 'walk', ((.29, -.19, 1.02), (-.3, -.06, 1.05)), carry),
           (math.radians(-6), 'walk', ((.29, -.19, 1.02), (-.3, -.06, 1.05)), carry))
    for (at, _, st), (yaw, legs, hands, gear) in zip(SECTION, kit):
        figure(M, at, yaw, legs=legs, stride=st, coat='coat', pants='red', head='hair', hands=hands, weapon=None,
               pack=False, skirt=.68, gear=gear)
    flag(M, .98, .66, 0, 2.2)
    finish(M)

MODELS = {f.__name__: f for f in (settler, farmer, lumberjack, miner, architect, commander, soldier_troop, archer,
                                  mercenary, musketeer)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name in (args or MODELS):
        reset()
        MODELS[name]()
    print('done')
