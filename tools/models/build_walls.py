"""City wall pieces of the realistic map: straight segment, half segment (arm), post, gate and end cap.
Run: python3 build_walls.py -- <out dir>

Units: 1 = one map tile. A wall runs along x (Blender x = glTF x), is 0.26 deep and 0.42 high; pieces
meet at the tile edge x = +-0.5 with the same cross-section and the same crenel rhythm (merlons
0.14 wide, centres at +-0.125 and +-0.375), so neighbours join without a gap or an overlap.
The post stands on the tile centre; arms and the end cap run from the centre to +x.
The owner colour lives in the material 'owner_cloth' (pennant on the post, banner on the gate).
"""
from modelkit import *
import modelkit

make_textures()

DEPTH = .26
HEIGHT = .42


def mats():
    m = base_mats()
    m['iron'] = mat('iron', None, (.13, .13, .14), .5)
    m['stone_l'] = mat('stone_light', 'stone', rough=.92)
    return m


def begin(name):
    reset(); MATS.clear()
    return Mesh(name), mats()


def wall_run(M, m, x0, x1, merlons):
    """The wall body from x0 to x1: plinth, body, wall-walk slab, merlons at the given x centres."""
    cx, L = (x0 + x1) / 2, x1 - x0
    box(M, (cx, 0, .03), (L, DEPTH, .06), m['stone_d'], bevel=.006)                 # plinth
    box(M, (cx, 0, .06 + .13), (L, .22, .26), m['stone'], bevel=.004, uvscale=1.0)   # body
    box(M, (cx, 0, .32 + .015), (L, DEPTH, .03), m['stone_d'], bevel=.004)           # wall-walk slab
    for x in merlons:
        for y in (-.105, .105):
            box(M, (x, y, .35 + .035), (.14, .05, .07), m['stone'], bevel=.004)
    # a few slits in the body
    for x in merlons[::2]:
        for s in (-1, 1):
            box(M, (x, s * .1105, .2), (.025, .004, .1), m['iron'], bevel=0)


def post_body(M, m, half, height, plinth=None):
    """A square tower stump centred on the origin; returns the z of the top."""
    p = plinth or half + .02
    box(M, (0, 0, .03), (p * 2, p * 2, .06), m['stone_d'], bevel=.006)
    box(M, (0, 0, .06 + (height - .06) / 2), (half * 2, half * 2, height - .06), m['stone'], bevel=.005)
    for z in (.3,):
        box(M, (0, 0, z), (half * 2 + .02, half * 2 + .02, .025), m['stone_d'], bevel=.004)  # string course
    top = height
    box(M, (0, 0, top + .015), (half * 2 + .06, half * 2 + .06, .03), m['stone_d'], bevel=.004)  # corbel slab
    return top + .03


def ring_merlons(M, m, z, half, n=3, size=.085, hgt=.075):
    e = half + .03 - size / 2
    for i in range(n):
        t = -1 + 2 * i / (n - 1)
        for (x, y) in ((t * e, -e), (t * e, e), (-e, t * e), (e, t * e)):
            pass
    pts = set()
    for i in range(n):
        t = -1 + 2 * i / (n - 1)
        pts |= {(round(t * e, 4), round(-e, 4)), (round(t * e, 4), round(e, 4)),
                (round(-e, 4), round(t * e, 4)), (round(e, 4), round(t * e, 4))}
    for x, y in pts:
        box(M, (x, y, z + hgt / 2), (size, size, hgt), m['stone'], bevel=.004)


def slits(M, m, half, z, h=.1):
    for sx, sy, w, d in ((half, 0, .004, .025), (-half, 0, .004, .025), (0, half, .025, .004), (0, -half, .025, .004)):
        box(M, (sx, sy, z), (w + .003 if w > d else w, d + .003 if d > w else d, h), m['iron'], bevel=0)


def build_straight():
    M, m = begin('wall_straight')
    wall_run(M, m, -.5, .5, [-.375, -.125, .125, .375])
    export(M.finish(), 'wall_straight')


def build_arm():
    M, m = begin('wall_arm')
    wall_run(M, m, 0, .5, [.125, .375])
    export(M.finish(), 'wall_arm')


def build_post():
    M, m = begin('wall_post')
    half = .17
    top = post_body(M, m, half, .46)
    ring_merlons(M, m, top, half, 3, size=.07, hgt=.07)
    slits(M, m, half, .38 - .04)
    # pennant on a pole in the middle
    flag(M, 0, 0, top, m['pole'], m['cloth'], h=.3, w=.2, ht=.11)
    export(M.finish(), 'wall_post')


def build_end():
    M, m = begin('wall_end')
    wall_run(M, m, .1, .5, [.375, .205 + .0])
    half = .14
    top = post_body(M, m, half, .46)
    ring_merlons(M, m, top, half, 3, size=.08, hgt=.07)
    slits(M, m, half, .34, .09)
    export(M.finish(), 'wall_end')


def profile(M, pts, y0, y1, m, uvscale=1.0):
    """Extrudes a polygon given as (x, z) points in the plane y0 along y to y1."""
    bm = M.bm
    before = set(bm.faces)
    vs = [bm.verts.new((x, y0, z)) for x, z in pts]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    moved = [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, vec=(0, y1 - y0, 0), verts=moved)
    faces = [x for x in bm.faces if x not in before]
    tag(M, faces, m, uvscale)


def arc(cx, cz, r, a0, a1, n):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cz + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def build_gate():
    M, m = begin('wall_gate')
    for s in (-1, 1):
        # wall arms from the gatehouse to the tile edge
        if s < 0:
            wall_run(M, m, -.5, -.22, [-.375])
        else:
            wall_run(M, m, .22, .5, [.375])
    r, zs = .1, .2
    gh = .30
    outline = [(-.22, .06), (-r, .06), (-r, zs)] + arc(0, zs, r, math.pi, 0, 10)[1:-1] + [(r, zs), (r, .06), (.22, .06), (.22, .48), (-.22, .48)]
    profile(M, outline, -gh / 2, gh / 2, m['stone'])
    # plinth under the gatehouse piers
    for s in (-1, 1):
        box(M, (s * .16, 0, .03), (.12, .32, .06), m['stone_d'], bevel=.005)
    # arch ring in dark stone, slightly proud of the faces
    ring = [(-r - .035, .06), (-r, .06), (-r, zs)] + arc(0, zs, r, math.pi, 0, 10)[1:-1] + [(r, zs), (r, .06), (r + .035, .06), (r + .035, zs)] \
        + arc(0, zs, r + .035, 0, math.pi, 12)[1:-1] + [(-r - .035, zs)]
    profile(M, ring, -.165, .165, m['stone_d'])
    # timber gate leaves set in the arch
    leaf = [(-r + .003, .06)] + [(-r + .003, zs)] + arc(0, zs, r - .003, math.pi, 0, 10)[1:-1] + [(r - .003, zs), (r - .003, .06)]
    profile(M, leaf, -.018, .018, m['wood'], uvscale=2.0)
    for z in (.11, .2, .26):
        box(M, (0, 0, z), (.2, .042, .02), m['iron'], bevel=.002)                  # iron bands
    box(M, (0, 0, .15), (.006, .046, .18), m['iron'], bevel=0)                      # seam
    # corbel slab and crenels on the gatehouse, small timber roof over the middle
    box(M, (0, 0, .48 + .015), (.5, .34, .03), m['stone_d'], bevel=.005)
    for x in (-.2, -.067, .067, .2):
        for y in (-.145, .145):
            box(M, (x, y, .51 + .04), (.1, .05, .08), m['stone'], bevel=.004)
    for y in (-.145, .145):
        pass
    for x in (-.225, .225):
        for y in (-.07, .0, .07):
            if y == 0:
                box(M, (x, y, .51 + .04), (.05, .08, .08), m['stone'], bevel=.004)
    box(M, (0, 0, .51 + .05), (.3, .2, .1), m['timber'], bevel=.004, uvscale=1.8)
    hip_roof(M, 0, 0, .61, .3, .2, .09, .03, m['roof_slate'], uvscale=1.5, ridge=.5)
    # banner on the front of the gatehouse (owner colour)
    box(M, (0, -.172, .39), (.16, .008, .005), m['pole'], bevel=0)
    box(M, (0, -.176, .33), (.12, .004, .12), m['cloth'], bevel=0)
    export(M.finish(), 'wall_gate')


for fn in (build_straight, build_arm, build_post, build_end, build_gate):
    fn()
print('done')
