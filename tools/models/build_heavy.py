"""Draft models for the mounted units and land machines (package C7): knight, rider, dragoon, ram, cannon, tank.
Run: python3 build_heavy.py -- <out dir>

Units: 1 = one map tile. Every model is at most 0.45 long, stands on y = 0 (blender z = 0), is centred on
the origin and faces +z in the glb (in blender the front is -y). The owner colour lives in the material
named 'owner_cloth'. Shared helpers come from modelkit.py; the horse, rider, wheel, barrel and track
helpers are below."""
import math
from modelkit import *
from mathutils import Matrix, Vector, Euler

# ------------------------------------------------------------------ extra textures
def tex_leather(name, seed=71):
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 12, 4)
    grain = noise(R, 160, seed + 3)
    img = col(0x6E4A2C)[None, None] * ((.78 + .3 * f) * (.9 + .2 * grain))[..., None]
    save(name, np.clip(img, 0, 1), .5 + .3 * grain - .1 * f, 1.5)

def tex_weave(name, seed=81):
    """plain cloth weave, the dark coat cloth"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    a = np.sin(xs * np.pi * 2 * 128) > 0
    b = np.sin(ys * np.pi * 2 * 128) > 0
    weave = (a ^ b).astype(np.float32)
    f = fbm(R, seed, 6, 3)
    img = col(0x3E4450)[None, None] * ((.8 + .15 * weave) * (.9 + .2 * f))[..., None]
    save(name, np.clip(img, 0, 1), .5 + .25 * weave, 1.0)

def tex_steel(name, seed=91):
    """brushed steel: fine vertical streaks"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 5, 3)
    s = .5 + .5 * np.sin(xs * np.pi * 2 * 220 + f * 8)
    img = col(0x9CA3AA)[None, None] * ((.85 + .15 * s) * (.9 + .15 * f))[..., None]
    save(name, np.clip(img, 0, 1), f * .5 + s * .1, .6)

# ------------------------------------------------------------------ materials
def pmat(name, color=None, tex=None, rough=.8, metal=0.0):
    m = mat(name, tex, color or (1, 1, 1), rough)
    m.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value = metal
    return m

def heavy_mats():
    return dict(
        coat=pmat('horse_coat', (0.36, 0.22, 0.12), rough=.8),
        mane=pmat('mane', (0.1, 0.07, 0.04), rough=.9),
        leather=pmat('leather', tex='leather', rough=.7),
        wood=pmat('wood', tex='wood', rough=.85),
        steel=pmat('steel', tex='steel', rough=.35, metal=1.0),
        bronze=pmat('bronze', (0.62, 0.42, 0.18), rough=.3, metal=1.0),
        iron=pmat('iron', (0.14, 0.14, 0.15), rough=.5, metal=1.0),
        olive=pmat('olive_paint', (0.33, 0.36, 0.17), rough=.6),
        weave=pmat('cloth_weave', tex='cloth_weave', rough=.9),
        skin=pmat('skin', (0.72, 0.52, 0.38), rough=.7),
        cloth=pmat('owner_cloth', (0.18, 0.42, 0.9), rough=.7),
        black=pmat('felt_black', (0.03, 0.03, 0.035), rough=.85),
    )

# ------------------------------------------------------------------ geometry helpers
def new_faces(M, before):
    """faces added to the bmesh since the set `before` was taken (bmesh ops do not always return 'faces')"""
    return [f for f in M.bm.faces if f not in before]

def tube(M, p0, p1, r0, m, r1=None, seg=8, uvscale=1.0):
    """cylinder or cone from p0 (radius r0) to p1 (radius r1)"""
    r1 = r0 if r1 is None else r1
    p0 = Vector(p0); p1 = Vector(p1); d = p1 - p0
    before = set(M.bm.faces)
    res = bmesh.ops.create_cone(M.bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=d.length)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    mid = (p0 + p1) / 2
    for v in res['verts']:
        v.co = q @ v.co + mid
    faces = new_faces(M, before)
    tag(M, faces, m, uvscale)
    return faces

def blob(M, c, r, m, seg=10, rings=6, tilt=0.0, uvscale=1.0):
    """ellipsoid with radii r = (x, y, z) centred on c; tilt turns it around the x axis (radians)"""
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    rot = Matrix.Rotation(tilt, 3, 'X')
    for v in res['verts']:
        v.co = rot @ Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2])) + Vector(c)
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def rbox(M, c, s, m, rot=(0, 0, 0), uvscale=1.0):
    """plain box of size s centred on c, rotated by Euler angles rot (radians)"""
    before = set(M.bm.faces)
    res = bmesh.ops.create_cube(M.bm, size=1.0)
    rm = Euler(rot, 'XYZ').to_matrix()
    for v in res['verts']:
        v.co = rm @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    faces = new_faces(M, before)
    tag(M, faces, m, uvscale)
    return faces

def wheel(M, c, r, axis, m_rim, m_spoke, m_hub, spokes=6, n=14, width=.02, tube_r=.008):
    """spoked wheel centred on c. axis 'x': axle along x (wheel in the yz plane); axis 'y': axle along y"""
    c = Vector(c)
    if axis == 'x':
        a, u, v = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    else:
        a, u, v = Vector((0, 1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))
    pts = [c + (u * math.cos(2 * math.pi * k / n) + v * math.sin(2 * math.pi * k / n)) * r for k in range(n)]
    for k in range(n):
        tube(M, pts[k], pts[(k + 1) % n], tube_r, m_rim, seg=5)
    for k in range(0, n, max(1, n // spokes)):
        tube(M, c, pts[k], tube_r * .7, m_spoke, seg=4)
    tube(M, c - a * width, c + a * width, r * .28, m_hub, seg=8)

def finish(M, name):
    """centres the model on x/y, puts its base on z = 0, reports the size and triangles, exports the glb"""
    bm = M.bm
    lo = Vector((min(v.co.x for v in bm.verts), min(v.co.y for v in bm.verts), min(v.co.z for v in bm.verts)))
    hi = Vector((max(v.co.x for v in bm.verts), max(v.co.y for v in bm.verts), max(v.co.z for v in bm.verts)))
    off = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for v in bm.verts:
        v.co -= off
    size = hi - lo
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    print(f'{name}: size x {size.x:.3f}  y {size.y:.3f}  z {size.z:.3f}  triangles {tris}')
    if max(size.x, size.y) > .45:
        print(f'WARNING {name}: longer than 0.45')
    ob = M.finish()
    export(ob, name)

# ------------------------------------------------------------------ horse and rider
def horse(M, m, barding=False):
    """a horse standing at the origin, long axis along y, head at -y; legs touch z = 0, back at z ~ .27.
    The saddle cloth is owner_cloth; barding adds steel plates on the chest and the head."""
    coat, mane = m['coat'], m['mane']
    blob(M, (0, 0, .20), (.07, .13, .075), coat, seg=12, rings=8)            # barrel
    blob(M, (0, -.11, .19), (.072, .07, .085), coat, seg=12, rings=8)        # chest
    blob(M, (0, .105, .195), (.068, .07, .08), coat, seg=12, rings=8)        # hindquarters
    tube(M, (0, -.10, .23), (0, -.18, .36), .042, coat, r1=.032, seg=10)      # neck
    blob(M, (0, -.205, .355), (.024, .05, .034), coat, seg=10, rings=6, tilt=.5)  # head, nose down
    for s in (-1, 1):
        tube(M, (s * .012, -.195, .40), (s * .014, -.195, .44), .006, coat, seg=5)  # ears
    for t in (.2, .5, .8):                                                      # mane along the neck top
        y = -.10 - .09 * t; z = .26 + .1 * t
        blob(M, (0, y, z + .01), (.009, .018, .02), mane, seg=6, rings=4)
    blob(M, (0, .15, .23), (.012, .02, .03), mane, seg=6, rings=4)              # tail
    blob(M, (0, .16, .18), (.01, .015, .035), mane, seg=6, rings=4)
    blob(M, (0, .165, .13), (.008, .012, .03), mane, seg=6, rings=4)
    for s in (-1, 1):
        for y in (-.09, .09):
            tube(M, (s * .05, y, .16), (s * .05, y, .02), .02, coat, r1=.016, seg=8)   # legs
            tube(M, (s * .05, y, .0), (s * .05, y, .03), .018, m['black'], seg=8)      # hooves
    rbox(M, (0, .0, .287), (.15, .19, .012), m['cloth'])                       # saddle cloth (team colour)
    for s in (-1, 1):
        rbox(M, (s * .082, 0, .255), (.012, .18, .05), m['cloth'])              # cloth drapes
    blob(M, (0, .0, .305), (.07, .09, .03), m['leather'], seg=10, rings=5)     # saddle
    if barding:
        blob(M, (0, -.115, .195), (.08, .075, .095), m['steel'], seg=12, rings=8)  # chest plate
        blob(M, (0, -.205, .355), (.03, .056, .04), m['steel'], seg=10, rings=6, tilt=.5)  # chamfron

def seated_rider(M, m, torso, legs, boots, arms, helmet=None):
    """a rider on the horse built by horse(): seat at z = .33, legs along the flanks, reins forward"""
    tube(M, (0, .0, .33), (0, -.01, .46), .05, torso, r1=.042, seg=10)          # torso
    blob(M, (0, -.005, .50), (.03, .033, .036), m['skin'], seg=10, rings=6)      # head
    for s in (-1, 1):
        tube(M, (s * .05, .0, .35), (s * .075, -.07, .27), .026, legs, seg=8)     # thigh
        tube(M, (s * .075, -.07, .27), (s * .07, -.085, .19), .02, boots, seg=8)   # shin
        tube(M, (s * .055, -.01, .45), (s * .078, -.05, .40), .015, arms, seg=6)   # upper arm
        tube(M, (s * .078, -.05, .40), (s * .05, -.12, .36), .013, arms, seg=6)    # forearm
        blob(M, (s * .05, -.125, .355), (.017, .017, .017), m['skin'], seg=6, rings=4)  # hand
    if helmet:
        helmet(M, m)

def knight_helmet(M, m):
    blob(M, (0, -.005, .52), (.038, .042, .04), m['steel'], seg=10, rings=6)     # great helm
    rbox(M, (0, -.04, .515), (.05, .01, .018), m['steel'])                        # visor
    blob(M, (0, .02, .57), (.008, .05, .03), m['cloth'], seg=6, rings=4)         # plume

def dragoon_hat(M, m):
    rbox(M, (0, 0, .545), (.09, .09, .006), m['black'], rot=(0, 0, math.pi / 4))  # tricorn brim
    tube(M, (0, 0, .538), (0, 0, .575), .03, m['black'], r1=.025, seg=10)         # crown

# ------------------------------------------------------------------ models
def build_knight():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('knight')
    horse(M, m, barding=True)
    blob(M, (0, .0, .41), (.062, .052, .07), m['steel'], seg=10, rings=6)     # cuirass
    seated_rider(M, m, torso=m['steel'], legs=m['steel'], boots=m['steel'], arms=m['steel'], helmet=knight_helmet)
    blob(M, (-.108, -.01, .34), (.012, .055, .07), m['olive'], seg=12, rings=6)  # kite shield
    blob(M, (-.12, -.01, .34), (.008, .015, .015), m['steel'], seg=8, rings=4)   # shield boss
    tube(M, (.075, .01, .40), (.07, -.02, .66), .008, m['wood'], seg=6)          # lance, upright
    tube(M, (.07, -.02, .66), (.07, -.02, .70), .012, m['steel'], r1=.002, seg=6)  # lance head
    rbox(M, (.07, -.02, .62), (.002, .1, .05), m['cloth'])                       # pennant
    finish(M, 'knight')

def build_rider():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('rider')
    horse(M, m)
    seated_rider(M, m, torso=m['leather'], legs=m['leather'], boots=m['leather'], arms=m['leather'])
    tube(M, (.07, .0, .34), (.06, -.1, .66), .008, m['wood'], seg=6)            # spear shaft
    tube(M, (.06, -.1, .66), (.06, -.1, .70), .012, m['steel'], r1=.002, seg=6)  # spear head
    tube(M, (-.07, .0, .34), (-.1, .01, .28), .03, m['leather'], seg=6)           # quiver strap pad
    finish(M, 'rider')

def build_dragoon():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('dragoon')
    horse(M, m)
    seated_rider(M, m, torso=m['weave'], legs=m['weave'], boots=m['leather'], arms=m['weave'], helmet=dragoon_hat)
    tube(M, (.07, .01, .42), (.045, -.06, .40), .012, m['wood'], seg=6)          # musket stock
    tube(M, (.055, -.02, .42), (.055, -.24, .47), .008, m['iron'], seg=6)         # musket barrel
    finish(M, 'dragoon')

def build_ram():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('ram')
    for x in (-.13, .13):
        rbox(M, (x, 0, .075), (.03, .34, .03), m['wood'])                         # side beams
    for y in (-.155, .155):
        rbox(M, (0, y, .075), (.3, .03, .03), m['wood'])                          # cross beams
    for y in (-.11, .11):                                                          # axles and wheels
        tube(M, (-.14, y, .06), (.14, y, .06), .01, m['wood'], seg=6)
        for x in (-.15, .15):
            wheel(M, (x, y, .06), .06, 'x', m['iron'], m['wood'], m['wood'], spokes=6, n=14)
    for x in (-.13, .13):
        for y in (-.16, .16):
            tube(M, (x, y, .09), (x, y, .40), .018, m['wood'], seg=6)              # posts
    prism_roof(M, 0, 0, .40, .34, .34, .16, .02, m['wood'], m['wood'], ridge_x=False, uvscale=1.0)
    rbox(M, (0, -.19, .44), (.2, .008, .03), m['cloth'])                         # team stripe on the gable
    tube(M, (0, -.15, .27), (0, .15, .27), .045, m['wood'], seg=10)              # log
    tube(M, (0, -.15, .27), (0, -.2, .27), .05, m['iron'], r1=.035, seg=10)      # iron head
    for x in (-.03, .03):
        tube(M, (x, 0, .36), (x, 0, .30), .006, m['leather'], seg=5)            # hanging ropes
    finish(M, 'ram')

def build_cannon():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('cannon')
    tube(M, (0, .10, .14), (0, -.18, .14), .03, m['bronze'], r1=.022, seg=12)    # barrel
    tube(M, (0, .09, .14), (0, .075, .14), .036, m['bronze'], seg=12)           # breech ring
    tube(M, (0, -.165, .14), (0, -.18, .14), .027, m['bronze'], seg=12)         # muzzle ring
    tube(M, (-.055, .02, .14), (.055, .02, .14), .011, m['bronze'], seg=8)      # trunnions
    for s in (-1, 1):
        rbox(M, (s * .045, 0, .105), (.02, .26, .06), m['wood'])               # cheeks
        wheel(M, (s * .12, .02, .075), .075, 'x', m['iron'], m['wood'], m['wood'], spokes=6, n=14)
    rbox(M, (0, .02, .075), (.24, .03, .03), m['wood'])                          # axle
    rbox(M, (0, .11, .06), (.06, .2, .04), m['wood'])                            # trail
    rbox(M, (0, .11, .082), (.05, .18, .004), m['cloth'])                        # team stripe on the trail
    blob(M, (.08, .10, .03), (.022, .022, .022), m['iron'], seg=8, rings=4)      # shot
    blob(M, (.11, .12, .03), (.022, .022, .022), m['iron'], seg=8, rings=4)
    finish(M, 'cannon')

def build_tank():
    reset(); MATS.clear(); m = heavy_mats(); M = Mesh('tank')
    rbox(M, (0, 0, .115), (.2, .3, .07), m['olive'])                              # hull
    rbox(M, (0, -.16, .13), (.2, .03, .045), m['olive'], rot=(math.radians(-35), 0, 0))  # sloped front plate
    rbox(M, (0, .17, .12), (.2, .02, .07), m['olive'])                            # rear plate
    for s in (-1, 1):
        rbox(M, (s * .135, 0, .05), (.05, .3, .1), m['iron'])                    # track
        for y in (-.15, .15):
            tube(M, (s * .11, y, .05), (s * .16, y, .05), .05, m['iron'], seg=12)   # sprocket and idler
        for y in (-.1, -.05, 0, .05, .1):
            tube(M, (s * .11, y, .05), (s * .165, y, .05), .03, m['iron'], seg=10)   # road wheels
        rbox(M, (s * .155, 0, .128), (.07, .32, .01), m['olive'])                # fender
        rbox(M, (s * .1025, 0, .115), (.004, .2, .014), m['cloth'])              # team stripe on the hull side
        for yy in (-.12, -.06, 0, .06, .12):
            tube(M, (s * .1, yy, .085), (s * .106, yy, .085), .005, m['iron'], seg=6)  # rivets
    tube(M, (0, .02, .14), (0, .02, .15), .09, m['iron'], seg=14)               # turret ring
    tube(M, (0, .02, .15), (0, .02, .2), .085, m['olive'], seg=14)              # turret
    tube(M, (0, .04, .2), (0, .04, .21), .025, m['olive'], seg=10)              # hatch
    rbox(M, (0, -.1, .17), (.1, .03, .05), m['olive'])                          # gun mantlet
    tube(M, (0, -.04, .17), (0, -.22, .17), .011, m['iron'], r1=.009, seg=8)    # gun barrel
    tube(M, (0, -.2, .17), (0, -.22, .17), .016, m['iron'], seg=8)              # muzzle brake
    tube(M, (-.05, .17, .15), (-.05, .2, .17), .02, m['iron'], seg=8)           # exhaust
    for i in range(8):
        a = 2 * math.pi * i / 8
        tube(M, (.085 * math.cos(a), .02 + .085 * math.sin(a), .17), (.089 * math.cos(a), .02 + .089 * math.sin(a), .17),
             .005, m['iron'], seg=6)                                              # turret rivets
    finish(M, 'tank')

MODELS = (build_knight, build_rider, build_dragoon, build_ram, build_cannon, build_tank)

# ------------------------------------------------------------------ run
if __name__ == '__main__':
    tex_leather('leather'); tex_weave('cloth_weave'); tex_steel('steel'); tex_wood('wood')
    for fn in MODELS:
        fn()
    print('done')
