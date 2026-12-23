"""The marks of the realistic map that are no buildings or units: a sea mine, a ruin and the magic sword.
Run: python3 build_marks.py -- <out dir> [name ...]

Units: 1 = one map tile, origin on the ground (the sea mine: on the water surface)."""
import math, random, sys
from stratkit import *

def sphere(M, at, r, colr, seg=14, lats=(-90, -65, -40, -15, 15, 40, 65, 90)):
    prof = [(max(r * math.cos(math.radians(a)), .002), r * math.sin(math.radians(a))) for a in lats]
    return lathe(M, prof, colr, seg=seg, at=at, cap_bottom=True)

def rock(M, at, r, colr='stone', seed=1, flat=.6):
    """a lumpy stone"""
    rnd = random.Random(seed)
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    for v in res['verts']:
        v.co *= rnd.uniform(.7, 1.15); v.co.z *= flat; v.co += Vector(at)
    paint(M, [f for f in bm.faces if f not in before], colr)

def wrap(M, faces, centre, cell):
    """one seamless mapping round a ball (mirrored east and west), so the rust lies in blotches and not in bands"""
    uv = M.bm.loops.layers.uv.verify()
    i = NAMES.index(cell)
    inner = CELL - 2 * PAD
    for f in faces:
        for l in f.loops:
            d = (l.vert.co - centre).normalized()
            u = abs(math.atan2(d.y, d.x)) / math.pi
            v = .5 + math.asin(max(-1, min(1, d.z))) / math.pi
            l[uv].uv = ((i % 4 * CELL + PAD + u * inner) / (CELL * 4), 1 - (i // 4 * CELL + PAD + v * inner) / (CELL * 4))

# ------------------------------------------------------------------ sea mine
def sea_mine(M):
    """an old contact mine: a smooth dark rusty ball with one narrow flange seam and six thin horns on its upper half"""
    c = Vector((0, 0, .028)); R_ = .115
    wrap(M, sphere(M, c, R_, 'rust', seg=20, lats=(-90, -70, -52, -35, -18, 0, 18, 35, 52, 70, 90)), c, 'rust')
    ring(M, (0, 0, c.z - .004), R_ - .004, R_ + .004, .008, 'iron', seg=20)
    dirs = [(0, 0, 1)] + [(math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))
                          for e, a in [(math.radians(48), 2 * math.pi * i / 5 + .3) for i in range(5)]]
    for d in dirs:
        d = Vector(d).normalized()
        a = c + d * R_ * .97
        rod(M, a, a + d * .012, .017, 'iron', seg=10)
        rod(M, a + d * .012, a + d * .055, .0065, 'iron', seg=8, r1=.004)

# ------------------------------------------------------------------ ruin
def column(M, x, y, h, r=.05, capital=False, seed=0):
    block(M, (x, y, .025), (r * 2.6, r * 2.6, .042), 'stone', bevel=.008)
    lathe(M, [(r, 0), (r * .86, h)], 'stone', seg=10, at=(x, y, .045))
    if capital:
        block(M, (x, y, .06 + h), (r * 2.5, r * 2.5, .035), 'stone', bevel=.008)
    else:
        rock(M, (x, y, .045 + h), r * .95, 'stone', seed=seed, flat=.6)

def ruin(M):
    """the remains of a gate: one arch, a broken column, a cracked altar stone"""
    rnd = random.Random(7)
    for x, y, w, d in ((-.04, -.04, .4, .34), (-.27, .14, .2, .22), (.23, .16, .24, .18), (.2, -.23, .22, .17), (-.24, -.24, .15, .16)):
        block(M, (x, y, .007 + rnd.uniform(0, .004)), (w, d, .014), 'concrete_d', bevel=.006, rot=rnd.uniform(-.35, .35))
    column(M, -.2, .18, .36, capital=True)
    column(M, .14, .18, .36, capital=True)
    block(M, (-.03, .18, .47), (.46, .11, .075), 'stone', bevel=.012)
    block(M, (-.07, .18, .53), (.2, .12, .045), 'stone', bevel=.012)
    column(M, -.3, -.13, .15, seed=5)
    # a fallen drum or two
    a = Vector((.14, -.16, .058))
    for k in range(2):
        p = a + Vector((k * .105, -k * .04, 0))
        rod(M, p, p + Vector((.092, -.035, 0)), .048, 'stone', seg=10)
    # the altar: a slab broken in two on a block
    block(M, (-.02, -.06, .052), (.13, .09, .078), 'stone', bevel=.01)
    block(M, (-.075, -.06, .112), (.13, .13, .036), 'concrete', bevel=.008, rot=.04)
    block(M, (.065, -.075, .097), (.11, .12, .036), 'concrete', bevel=.008, rot=-.18, tilt=.2)
    for x, y, r, s in ((.3, .03, .06, 12), (.25, .28, .045, 13), (-.34, .06, .035, 14)):
        rock(M, (x, y, r * .35), r, 'stone', seed=s)

# ------------------------------------------------------------------ magic sword
def magic_sword(M):
    """an old sword in a rock on a weathered stone step, four standing stones round it"""
    lathe(M, [(.28, 0), (.25, .04)], 'stone', seg=8, phase=math.pi / 8)
    lathe(M, [(.18, 0), (.16, .045)], 'concrete_d', seg=8, at=(0, 0, .04), phase=math.pi / 8)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        x, y = .34 * math.cos(a), .34 * math.sin(a)
        h = .23 if k in (0, 1) else .18
        lathe(M, [(.058, 0), (.05, h * .8), (.024, h)], 'stone', seg=5, at=(x, y, 0), phase=a)
    rock(M, (0, 0, .11), .11, 'concrete_d', seed=4, flat=.72)
    z = .15
    blade = [(-.028, z), (.028, z), (.036, z + .28), (-.036, z + .28)]
    for side in (-1, 1):
        ridge = (0, side * .016, z + .14)
        for i in range(4):
            a, b = blade[i], blade[(i + 1) % 4]
            quad(M, [(a[0], 0, a[1]), (b[0], 0, b[1]), ridge], 'metal', two_sided=False)
    block(M, (0, 0, z + .294), (.18, .038, .032), 'bronze', bevel=.008)
    for side in (-1, 1):
        sphere(M, (side * .095, 0, z + .294), .022, 'bronze', seg=8, lats=(-90, -40, 0, 40, 90))
    cyl_(M, (0, 0, z + .308), .02, .095, 'planks', seg=8)
    for k in range(3):
        ring(M, (0, 0, z + .325 + k * .026), .018, .023, .006, 'iron', seg=8)
    sphere(M, (0, 0, z + .425), .032, 'bronze', seg=10, lats=(-90, -45, 0, 45, 90))

MODELS = dict(sea_mine=sea_mine, ruin=ruin, magic_sword=magic_sword)

if __name__ == '__main__':
    textures()
    want = sys.argv[sys.argv.index('--') + 2:]
    for name, fn in MODELS.items():
        if want and name not in want: continue
        M = begin(name); fn(M); done(M, name)
