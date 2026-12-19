"""Draft economy buildings: farm, mine, lumber camp, sawmill, mill, warehouse, granary, market.
Run: python3 build_economy.py -- <out dir>. Builds on modelkit.py (procedural textures, helpers).
One unit is one map tile; every model stays within 0.9 x 0.9 units and stands on y = 0 (z up in Blender).
The owner colour lives in the material named 'owner_cloth' (flags, awning valances)."""
import math
from modelkit import *
from mathutils import Matrix

make_textures()


# ------------------------------------------------------------------ extra textures (economy set)
def tex_thatch(name, seed=31):
    """straw rows with bundled streaks; each row is darker at its lower edge"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 12, 4)
    fy = (ys * 14) % 1
    bund = np.floor(xs * 40 + np.sin(ys * 6.2832 * 14) * .3)
    v = (np.sin(bund * 12.9898 + 3) * 43758.5453) % 1
    streak = .5 + .5 * np.sin(xs * 900 + v * 20 + fy * 3)
    shade = .55 + .45 * np.sqrt(np.clip(fy, 0, 1))
    tone = (.78 + .3 * v) * (.85 + .3 * f)
    c = col(0xD9B872)[None, None] * (tone * shade * (.8 + .3 * streak))[..., None]
    h = fy * .5 + streak * .3 + f * .2
    save(name, c, h, 1.6)

def tex_planks(name, n=16, base=0x9A6B3C, seed=41):
    """vertical boards, n per texture unit, with seams and grain"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    pi = np.floor(xs * n).astype(int); fx = (xs * n) % 1
    v = (np.sin((pi + seed) * 12.9898) * 43758.5453) % 1
    g = .5 + .5 * np.sin(ys * 700 + noise(R, 8, seed) * 6 + v * 6)
    gap = np.clip(1 - np.minimum(fx, 1 - fx) / .06, 0, 1)
    c = col(base)[None, None] * ((.7 + .4 * v) * (.8 + .3 * g))[..., None]
    c = c * (1 - gap[..., None] * .8)
    save(name, c, .6 - gap * .6 + g * .08, 1.2)

def tex_brick(name, rows=10, cols=5, base=0xA4502F, seed=51):
    """brick courses, running bond, light mortar"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    rh = 1 / rows; ri = np.floor(ys / rh).astype(int)
    bw = 1 / cols; off = (ri % 2) * bw * .5
    bx = (xs + off) / bw; bi = np.floor(bx).astype(int)
    fx = bx - bi; fy = ys / rh - ri
    d = np.minimum(np.minimum(fx, 1 - fx) * bw, np.minimum(fy, 1 - fy) * rh)
    mort = np.clip(1 - d / .006, 0, 1)
    rid = (ri * 131 + bi * 17 + seed) % 997
    v = (np.sin(rid * 12.9898) * 43758.5453) % 1
    f = fbm(R, seed, 10, 4)
    c = col(base)[None, None] * ((.8 + .35 * v) * (.85 + .3 * f))[..., None]
    c = c * (1 - mort[..., None]) + col(0xBDB3A0)[None, None] * mort[..., None]
    save(name, c, (.7 + .3 * f) - mort * .8, .8)

def tex_crops(name, rows=14, seed=61):
    """field soil with rows of crop plants running along x"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 14, 4)
    fy = (ys * rows) % 1
    band = np.clip(np.sin(fy * np.pi) * 1.6 - .2, 0, 1)
    leaf = .5 + .5 * np.sin(xs * 2 * np.pi * 90 + f * 12)
    soil = col(0x6B4D2E)[None, None] * (.8 + .4 * f)[..., None]
    plant = col(0x5E8A2E)[None, None] * ((.7 + .6 * leaf) * (.8 + .4 * f))[..., None]
    t = band[..., None]
    save(name, soil * (1 - t) + plant * t, band * .8 + f * .2, 1.0)

def tex_shingle(name, rows=16, cols=8, base=0x7E5C3C, seed=91):
    """wooden shingles: staggered rows with grain, dark joints, slight tone changes"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    rh = 1 / rows; ri = np.floor(ys / rh).astype(int)
    bw = 1 / cols; off = (ri % 2) * bw * .5
    bi = np.floor((xs + off) / bw).astype(int)
    fx = ((xs + off) / bw) % 1; fy = (ys / rh) % 1
    rid = (ri * 131 + bi * 17 + seed) % 997
    v = (np.sin(rid * 12.9898) * 43758.5453) % 1
    grain = .5 + .5 * np.sin(xs * 600 + noise(R, 16, seed) * 5 + v * 9)
    joint = np.clip(1 - np.minimum(fx, 1 - fx) / .03, 0, 1)
    f = fbm(R, seed, 12, 3)
    c = col(base)[None, None] * ((.7 + .5 * v) * (.85 + .3 * grain) * (.8 + .3 * f) * (.6 + .4 * fy))[..., None]
    c = c * (1 - joint[..., None] * .5)
    save(name, c, fy * .6 + grain * .2 - joint * .3, 1.2)

def tex_awning(name, stripes=8, seed=71):
    """canvas awning: alternating red and cream stripes across u"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    red = (np.floor(xs * stripes).astype(int) % 2) == 0
    fab = .92 + .16 * noise(R, 128, seed)
    c = np.where(red[..., None], col(0xB8362A)[None, None], col(0xEDE3C9)[None, None]) * fab[..., None]
    save(name, c, .5 + .1 * fab, .2)

def tex_rock(name, base=0x8A8476, seed=81):
    """grey-brown rock with large and fine variation"""
    f = fbm(R, seed, 6, 5); f2 = fbm(R, seed + 3, 24, 3)
    c = col(base)[None, None] * ((.6 + .6 * f) * (.85 + .3 * f2))[..., None]
    save(name, c, f * .7 + f2 * .3, 2.0)

def make_economy_textures():
    tex_thatch('econ_thatch')
    tex_planks('econ_planks')
    tex_brick('econ_brick')
    tex_crops('econ_crops')
    tex_awning('econ_awning')
    tex_rock('econ_rock')
    tex_shingle('econ_shingle')


# ------------------------------------------------------------------ materials
def econ_mats():
    m = base_mats()
    m.update(
        thatch=mat('econ_thatch', 'econ_thatch', rough=.95),
        planks=mat('econ_planks', 'econ_planks', rough=.85),
        brick=mat('econ_brick', 'econ_brick', rough=.9),
        crops=mat('econ_crops', 'econ_crops', rough=.95),
        awning=mat('econ_awning', 'econ_awning', rough=.9),
        rock=mat('econ_rock', 'econ_rock', rough=.95),
        shingle=mat('econ_shingle', 'econ_shingle', rough=.7),
        iron=mat('iron', None, (.2, .2, .22), .45),
        sack=mat('sack', None, (.52, .42, .26), .95),
        sail=mat('sail', None, (.9, .86, .74), .9),
        shadow=mat('shadow', None, (.03, .03, .035), .98),
        water=mat('water', None, (.03, .08, .11), .1),
        fruit_r=mat('fruit_red', None, (.75, .12, .08), .5),
        fruit_g=mat('fruit_green', None, (.3, .55, .15), .6),
        fruit_o=mat('fruit_orange', None, (.9, .5, .1), .5),
        fruit_y=mat('fruit_yellow', None, (.85, .75, .2), .5),
    )
    return m


# ------------------------------------------------------------------ geometry helpers
def tube(M, p0, p1, r, m, seg=8, uvscale=1.0):
    """cylinder between two points, any direction"""
    bm = M.bm
    a = Vector(p0); b = Vector(p1); d = b - a; L = d.length
    before = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=L)
    X = Matrix.Translation((a + b) / 2) @ Vector((0, 0, 1)).rotation_difference(d / L).to_matrix().to_4x4()
    for v in res['verts']:
        v.co = X @ v.co
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def frustum(M, c, r1, r2, h, m, seg=12, uvscale=1.0):
    """upright truncated cone standing on c"""
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=h)
    for v in res['verts']:
        v.co += Vector((c[0], c[1], c[2] + h / 2))
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def obox(M, c, s, m, rx=0.0, rz=0.0, uvscale=1.0):
    """flat box of size s centred on c, rotated about x then z (radians)"""
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0)
    X = Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(rx, 4, 'X')
    for v in res['verts']:
        v.co = X @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def rock(M, c, r, m, seed, sx=1.0, sy=1.0, sz=.75, sub=2, jit=.14, uvscale=1.0):
    """lumpy rock (jittered icosphere), radius r, centre c"""
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    rr = np.random.default_rng(seed)
    for v in res['verts']:
        j = 1 + (rr.random() - .5) * 2 * jit
        v.co = Vector((v.co.x * sx * j, v.co.y * sy * j, v.co.z * sz * j)) * r + Vector(c)
    faces = [f for f in bm.faces if f not in before]
    tag(M, faces, m, uvscale)
    return faces

def panel(M, pts, m, uvscale=1.0):
    """double-sided quad (own vertices for each side)"""
    bm = M.bm
    vs = [bm.verts.new(p) for p in pts]
    vs2 = [bm.verts.new(p) for p in pts]
    fs = [bm.faces.new(vs), bm.faces.new(list(reversed(vs2)))]
    tag(M, fs, m, uvscale)
    return fs

def barrel(M, c, m):
    """barrel with two iron hoops, base on c"""
    frustum(M, c, .036, .04, .07, m['wood'], seg=10)
    for z in (.012, .058):
        cyl(M, (c[0], c[1], c[2] + z), .041, .006, m['iron'], 10)

def crate(M, c, s, m):
    """plank crate, base on c"""
    box(M, (c[0], c[1], c[2] + s / 2), (s, s, s), m['wood'], bevel=.003)

# ------------------------------------------------------------------ export and checks
def export_objs(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True,
                              export_yup=True, export_apply=True, export_image_format='JPEG', export_jpeg_quality=90)

def report(objs, name):
    tris = 0
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for ob in objs:
        me = ob.data; me.calc_loop_triangles(); tris += len(me.loop_triangles)
        for v in ob.data.vertices:
            w = ob.matrix_world @ v.co
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    print(f'REPORT {name}: triangles={tris} x=[{lo.x:.3f},{hi.x:.3f}] y=[{lo.y:.3f},{hi.y:.3f}] z=[{lo.z:.3f},{hi.z:.3f}]')


# ------------------------------------------------------------------ models
def build_farm():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('farm')
    x0, x1, y0, y1 = -.42, -.02, -.2, .3
    # field plot with crop rows, fenced
    box(M, ((x0 + x1) / 2, (y0 + y1) / 2, .012), (x1 - x0, y1 - y0, .024), m['crops'], bevel=.004, uvscale=1.0)
    xs_ = [x0 + (x1 - x0) * i / 4 for i in range(5)]
    ys_ = [y0 + (y1 - y0) * i / 4 for i in range(5)]
    for x in xs_:
        for y in (y0, y1):
            tube(M, (x, y, 0), (x, y, .11), .008, m['pole'], seg=6)
    for y in ys_[1:-1]:
        for x in (x0, x1):
            tube(M, (x, y, 0), (x, y, .11), .008, m['pole'], seg=6)
    for z in (.05, .095):
        tube(M, (x0, y1, z), (x1, y1, z), .007, m['pole'], seg=6)
        tube(M, (x1, y0, z), (x1, y1, z), .007, m['pole'], seg=6)
        tube(M, (x0, y0, z), (x0, y1, z), .007, m['pole'], seg=6)
        tube(M, (x0, y0, z), (x1, y0, z), .007, m['pole'], seg=6)
    # barn with thatched roof, plank walls, timber door
    cx, cy, w, d = .17, -.02, .3, .26
    box(M, (cx, cy, .02), (w + .03, d + .03, .04), m['stone'], bevel=.004)
    wh = .19
    box(M, (cx, cy, .04 + wh / 2), (w, d, wh), m['planks'], bevel=.004, uvscale=1.0)
    prism_roof(M, cx, cy, .04 + wh, w, d, .14, .04, m['thatch'], m['planks'], ridge_x=True, uvscale=1.4)
    door(M, cx, cy - d / 2, .04, '-y', .1, .15, m['wood'], m['timber'])
    # haystack and water trough
    frustum(M, (.37, .08, 0), .075, .06, .12, m['thatch'], seg=12, uvscale=2.0)
    frustum(M, (.37, .08, .12), .06, .005, .05, m['thatch'], seg=12, uvscale=2.0)
    box(M, (.17, -.27, .03), (.14, .05, .05), m['planks'], bevel=.003)
    # owner flag at the field corner
    flag(M, x0, y0, 0, m['pole'], m['cloth'], h=.44, w=.17, ht=.11)
    ob = M.finish(); report([ob], 'farm'); export_objs([ob], 'farm')


def build_mine():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('mine')
    # rock face with the shaft entrance cut into its front
    rock(M, (-.2, .1, .12), .18, m['rock'], 101, sy=.9, sz=.95, sub=3)
    rock(M, (.02, .1, .17), .2, m['rock'], 102, sy=.9, sz=1.0, sub=3)
    rock(M, (.24, .1, .11), .17, m['rock'], 103, sy=.95, sz=.85, sub=3)
    rock(M, (-.33, .06, .05), .1, m['rock'], 104, sub=2)
    rock(M, (.33, .02, .04), .07, m['rock'], 105, sub=2)
    box(M, (0, -.075, .09), (.1, .02, .16), m['shadow'], bevel=0)           # shaft opening
    box(M, (-.07, -.095, .09), (.03, .03, .17), m['timber'], bevel=.003)    # posts
    box(M, (.07, -.095, .09), (.03, .03, .17), m['timber'], bevel=.003)
    box(M, (0, -.095, .18), (.17, .03, .03), m['timber'], bevel=.003)       # lintel
    # rails and a loaded cart on them
    for x in (-.035, .035):
        box(M, (x, -.26, .008), (.012, .34, .012), m['iron'], bevel=.001)
    box(M, (0, -.25, .065), (.1, .08, .05), m['planks'], bevel=.003)
    for x in (-.035, .035):
        for y in (-.285, -.215):
            tube(M, (x - .005, y, .02), (x + .005, y, .02), .02, m['iron'], seg=8)
    rock(M, (0, -.25, .1), .03, m['rock'], 106, sub=1, jit=.2)
    rock(M, (.02, -.265, .11), .022, m['rock'], 107, sub=1, jit=.2)
    # spoil heap and loose stones in front
    rock(M, (-.27, -.2, .02), .1, m['rock'], 108, sz=.5, sub=2)
    rock(M, (-.2, -.34, .02), .08, m['rock'], 109, sz=.5, sub=2)
    rock(M, (-.12, -.37, .01), .05, m['rock'], 110, sz=.6, sub=1)
    rock(M, (-.33, -.33, .015), .06, m['rock'], 111, sz=.6, sub=1)
    # pickaxe leaning on the frame
    tube(M, (.15, -.1, .0), (.1, -.1, .18), .007, m['pole'], seg=6)
    obox(M, (.1, -.1, .19), (.12, .014, .022), m['iron'], rz=.35)
    # owner flag
    flag(M, .14, -.32, 0, m['pole'], m['cloth'], h=.48, w=.16, ht=.1)
    ob = M.finish(); report([ob], 'mine'); export_objs([ob], 'mine')


def build_lumber():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('lumber_camp')
    cx, cy, w, d = -.1, .04, .34, .26
    x0, x1 = cx - w / 2, cx + w / 2; y0, y1 = cy - d / 2, cy + d / 2
    r = .022
    box(M, (cx, cy, .012), (w + .04, d + .04, .024), m['stone_d'], bevel=.004)
    # log walls: five courses, the front gap is the door
    for k in range(5):
        z = .036 + k * .04
        tube(M, (x0 - .02, y1, z), (x1 + .02, y1, z), r, m['wood'], seg=8)
        if k <= 3:
            tube(M, (x0 - .02, y0, z), (cx - .045, y0, z), r, m['wood'], seg=8)
            tube(M, (cx + .045, y0, z), (x1 + .02, y0, z), r, m['wood'], seg=8)
        else:
            tube(M, (x0 - .02, y0, z), (x1 + .02, y0, z), r, m['wood'], seg=8)
        tube(M, (x0, y0, z), (x0, y1, z), r, m['wood'], seg=8)
        tube(M, (x1, y0, z), (x1, y1, z), r, m['wood'], seg=8)
    door(M, cx, y0 + .01, .024, '-y', .07, .15, m['wood'], m['timber'])
    prism_roof(M, cx, cy, .21, w, d, .14, .04, m['shingle'], m['planks'], ridge_x=True, uvscale=1.4)
    box(M, (cx + .1, cy + .04, .27), (.05, .05, .2), m['brick'], bevel=.003)   # chimney
    # stacked logs by the cabin
    for (z, xa, xb, y) in ((.03, .17, .32, -.3), (.03, .17, .32, -.24), (.085, .19, .3, -.27)):
        tube(M, (xa, y, z), (xb, y, z), .03, m['wood'], seg=8)
    tube(M, (-.42, .12, .02), (-.3, .12, .02), .02, m['wood'], seg=8)
    tube(M, (-.41, .15, .045), (-.29, .15, .045), .02, m['wood'], seg=8)
    # axe stuck in a stump
    frustum(M, (-.33, -.25, 0), .05, .045, .1, m['wood'], seg=10)
    tube(M, (-.33, -.25, .1), (-.29, -.22, .16), .007, m['pole'], seg=6)
    obox(M, (-.28, -.215, .165), (.012, .06, .04), m['iron'], rz=.6)
    flag(M, -.4, .25, 0, m['pole'], m['cloth'], h=.5, w=.2, ht=.14)
    ob = M.finish(); report([ob], 'lumber_camp'); export_objs([ob], 'lumber_camp')


def build_sawmill():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('sawmill')
    x0, x1, y0, y1 = -.3, .2, -.2, .2
    box(M, (-.05, 0, .016), (x1 - x0 + .02, y1 - y0, .032), m['planks'], bevel=.002)  # deck
    for px in (x0 + .02, x1 - .02):
        for py in (y0 + .02, y1 - .02):
            box(M, (px, py, .13), (.03, .03, .22), m['timber'], bevel=.002)
    # single-slope roof falling to the back
    panel(M, [(x0 - .03, y0 - .03, .25), (x1 + .03, y0 - .03, .25), (x1 + .03, y1 + .03, .19), (x0 - .03, y1 + .03, .19)],
          m['shingle'], uvscale=1.5)
    # circular saw on its arbor, log on the carriage
    cxs, cys, cz = -.06, .12, .13
    tube(M, (cxs - .1, cys, cz), (cxs + .1, cys, cz), .01, m['iron'], seg=6)
    tube(M, (cxs, cys - .004, cz), (cxs, cys + .004, cz), .07, m['iron'], seg=16)
    for sx in (-.1, .1):
        box(M, (cxs + sx, cys, .1), (.025, .025, .2), m['timber'], bevel=.002)
    box(M, (cxs, .08, .07), (.32, .1, .03), m['planks'], bevel=.002)
    tube(M, (cxs - .14, .08, .1), (cxs + .14, .08, .1), .03, m['wood'], seg=8)
    # stacked planks at the front right
    for k in range(5):
        z = .032 + .012 + k * .024
        for y in (-.15, -.1, -.05):
            box(M, (.13, y, z), (.14, .044, .012), m['planks'], bevel=.002)
    # log pile outside the front left
    tube(M, (-.4, -.3, .03), (-.18, -.3, .03), .03, m['wood'], seg=8)
    tube(M, (-.4, -.24, .03), (-.18, -.24, .03), .03, m['wood'], seg=8)
    tube(M, (-.38, -.27, .085), (-.2, -.27, .085), .03, m['wood'], seg=8)
    # water wheel on the right with a stream
    wx, wy, wz, wr = .28, 0, .14, .13
    box(M, (.31, 0, .002), (.16, .44, .008), m['water'], bevel=0)
    tube(M, (wx - .03, wy, wz), (wx + .03, wy, wz), .02, m['wood'], seg=8)
    for i in range(6):
        th = i * math.pi / 3
        tube(M, (wx, wy, wz), (wx, wy + wr * math.cos(th), wz + wr * math.sin(th)), .008, m['wood'], seg=6)
    for i in range(12):
        th = i * math.pi / 6
        obox(M, (wx, wy + wr * math.cos(th), wz + wr * math.sin(th)), (.06, .03, .02), m['planks'], rx=th)
    for sx in (-.045, .045):
        box(M, (wx + sx * 2.2, wy, .07), (.02, .03, .13), m['timber'], bevel=.002)
    flag(M, -.36, .25, 0, m['pole'], m['cloth'], h=.45, w=.16, ht=.1)
    ob = M.finish(); report([ob], 'sawmill'); export_objs([ob], 'sawmill')


def build_mill():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('mill')
    S = Mesh('sails')
    # tapered stone tower with thatched cap
    box(M, (0, 0, .012), (.34, .34, .024), m['stone_d'], bevel=.004)
    frustum(M, (0, 0, 0), .13, .105, .36, m['stone'], seg=12)
    frustum(M, (0, 0, .36), .13, .01, .17, m['thatch'], seg=12, uvscale=2.0)
    frustum(M, (0, 0, .335), .155, .15, .02, m['wood'], seg=12)
    door(M, 0, -.125, 0, '-y', .07, .14, m['wood'], m['timber'])
    window(M, 0, -.113, .24, '-y', .045, .065, m['stone_d'], m['glass'], m['wood'])
    window(M, .11, 0, .21, '+x', .045, .065, m['stone_d'], m['glass'], m['wood'])
    window(M, -.11, 0, .21, '-x', .045, .065, m['stone_d'], m['glass'], m['wood'])
    # tail beam, hub support
    box(M, (0, .17, .44), (.04, .26, .04), m['wood'], bevel=.002)
    tube(M, (0, -.1, .44), (0, -.16, .44), .022, m['wood'], seg=8)
    # sails: own node, origin at the hub so it can turn about its axis
    H = Vector((0, -.18, .44))
    tube(S, (0, -.03, 0), (0, .02, 0), .035, m['wood'], seg=10)
    L, r0, w = .36, .05, .075
    for k in range(4):
        th = k * math.pi / 2
        d = Vector((math.cos(th), 0, math.sin(th)))
        t = Vector((-math.sin(th), 0, math.cos(th)))
        tube(S, (0, 0, 0), d * L, .012, m['wood'], seg=6)
        tube(S, d * r0 + t * w / 2, d * L + t * w / 2, .006, m['wood'], seg=6)
        tube(S, d * r0 - t * w / 2, d * L - t * w / 2, .006, m['wood'], seg=6)
        for s in (.15, .25, .34):
            tube(S, d * s - t * w / 2, d * s + t * w / 2, .005, m['wood'], seg=6)
        panel(S, [tuple(d * r0 + t * w / 2), tuple(d * L + t * w / 2), tuple(d * L - t * w / 2), tuple(d * r0 - t * w / 2)],
              m['sail'], uvscale=1.0)
    ob_s = S.finish(); ob_s.location = H
    flag(M, .28, .2, 0, m['pole'], m['cloth'], h=.3, w=.14, ht=.09)
    ob = M.finish()
    report([ob, ob_s], 'mill'); export_objs([ob, ob_s], 'mill')


def build_warehouse():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('warehouse')
    box(M, (0, 0, .005), (.86, .86, .01), m['cobble'], bevel=.003, uvscale=2.0)   # yard
    box(M, (0, 0, .02), (.6, .44, .04), m['stone_d'], bevel=.004)               # plinth
    box(M, (0, 0, .16), (.56, .38, .24), m['planks'], bevel=.005, uvscale=1.0)  # plank walls
    prism_roof(M, 0, 0, .28, .56, .38, .2, .04, m['shingle'], m['planks'], ridge_x=True, uvscale=1.5)
    door(M, 0, -.19, .04, '-y', .24, .19, m['wood'], m['timber'])
    obox(M, (0, -.29, .02), (.24, .204, .02), m['planks'], rx=math.atan2(.04, .2))  # loading ramp
    window(M, .28, .05, .16, '+x', .06, .08, m['timber'], m['glass'], m['wood'])
    window(M, -.28, .05, .16, '-x', .06, .08, m['timber'], m['glass'], m['wood'])
    crate(M, (-.36, -.2, 0), .08, m); crate(M, (-.36, -.2, .08), .07, m)
    crate(M, (-.36, -.06, 0), .08, m)
    crate(M, (.36, .25, 0), .08, m)
    barrel(M, (.36, -.25, 0), m); barrel(M, (.3, -.33, 0), m); barrel(M, (.37, -.1, 0), m)
    flag(M, -.38, .28, 0, m['pole'], m['cloth'], h=.42, w=.16, ht=.1)
    ob = M.finish(); report([ob], 'warehouse'); export_objs([ob], 'warehouse')


def build_granary():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('granary')
    box(M, (0, 0, .005), (.5, .44, .01), m['cobble'], bevel=.003, uvscale=2.0)  # paved pad
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * .14, sy * .1
            frustum(M, (x, y, .01), .03, .026, .012, m['stone_d'], seg=8)        # staddle stone
            tube(M, (x, y, .02), (x, y, .15), .012, m['wood'], seg=8)
    box(M, (0, 0, .15), (.36, .3, .02), m['planks'], bevel=.002)                 # raised floor
    box(M, (0, 0, .24), (.32, .26, .16), m['planks'], bevel=.004)                # store body
    hip_roof(M, 0, 0, .32, .32, .26, .14, .05, m['thatch'], uvscale=1.5, ridge=.5)
    door(M, 0, -.13, .17, '-y', .08, .12, m['wood'], m['timber'])
    for sx in (-.03, .03):   # ladder rails and rungs
        tube(M, (sx, -.2, 0), (sx, -.12, .17), .007, m['wood'], seg=6)
    for t in (.2, .4, .6, .8):
        y = -.2 + .08 * t; z = .17 * t
        tube(M, (-.03, y, z), (.03, y, z), .005, m['wood'], seg=6)
    # sacks on the ground and stacked
    rock(M, (.28, -.22, .03), .05, m['sack'], 301, sy=.85, sz=.7, sub=2, jit=.1)
    rock(M, (.32, -.3, .03), .05, m['sack'], 302, sy=.85, sz=.7, sub=2, jit=.1)
    rock(M, (.3, -.22, .09), .045, m['sack'], 303, sy=.85, sz=.7, sub=2, jit=.1)
    rock(M, (-.3, -.24, .03), .05, m['sack'], 304, sy=.85, sz=.7, sub=2, jit=.1)
    rock(M, (-.24, -.3, .03), .045, m['sack'], 305, sy=.85, sz=.7, sub=2, jit=.1)
    flag(M, -.36, .24, 0, m['pole'], m['cloth'], h=.48, w=.18, ht=.12)
    ob = M.finish(); report([ob], 'granary'); export_objs([ob], 'granary')


def stall(M, m, cx, cy, w, d, fruit, ht_front=.22, ht_back=.17):
    """market stall facing -y: counter, four posts, striped awning, owner-coloured valance"""
    box(M, (cx, cy, .1), (w, d, .02), m['planks'], bevel=.003)                    # counter top
    box(M, (cx, cy, .05), (w - .03, d - .03, .08), m['wood'], bevel=.003)         # counter body
    fy = cy - d / 2 - .04; by = cy + d / 2 + .02; aw = w / 2 + .03
    for px in (cx - w / 2 + .01, cx + w / 2 - .01):
        tube(M, (px, cy - d / 2 - .02, 0), (px, cy - d / 2 - .02, ht_front), .008, m['pole'], seg=6)
        tube(M, (px, cy + d / 2, 0), (px, cy + d / 2, ht_back), .008, m['pole'], seg=6)
    panel(M, [(cx - aw, fy, ht_front), (cx + aw, fy, ht_front), (cx + aw, by, ht_back), (cx - aw, by, ht_back)],
          m['awning'], uvscale=2.5)
    panel(M, [(cx - aw, fy, ht_front), (cx + aw, fy, ht_front), (cx + aw, fy, ht_front - .045), (cx - aw, fy, ht_front - .045)],
          m['cloth'], uvscale=1.0)
    for i, (u, v) in enumerate(((-.06, -.02), (.0, -.03), (.06, -.01), (-.02, .02), (.05, .03))):
        mm = (m['fruit_r'], m['fruit_g'], m['fruit_o'], m['fruit_y'], m['fruit_o'])[(i + fruit) % 5]
        rock(M, (cx + u, cy + v, .12), .018, mm, 400 + fruit * 10 + i, sub=1, jit=.08)


def build_market():
    reset(); MATS.clear(); m = econ_mats(); M = Mesh('market')
    box(M, (0, 0, .005), (.84, .8, .01), m['cobble'], bevel=.003, uvscale=2.0)
    stall(M, m, -.22, -.2, .2, .14, 0)
    stall(M, m, .2, -.12, .2, .14, 1)
    stall(M, m, 0, .15, .2, .14, 2)
    crate(M, (-.36, -.02, 0), .08, m); crate(M, (-.36, -.02, .08), .07, m)
    crate(M, (.33, .2, 0), .08, m)
    barrel(M, (.36, -.3, 0), m); barrel(M, (.32, -.36, 0), m)
    rock(M, (-.34, .18, .03), .035, m['sack'], 501, sy=.8, sz=.7, sub=2, jit=.1)
    rock(M, (-.3, .12, .03), .035, m['sack'], 502, sy=.8, sz=.7, sub=2, jit=.1)
    flag(M, -.4, .32, 0, m['pole'], m['cloth'], h=.42, w=.14, ht=.08)
    ob = M.finish(); report([ob], 'market'); export_objs([ob], 'market')


make_economy_textures()
for fn in (build_farm, build_mine, build_lumber, build_sawmill, build_mill, build_warehouse, build_granary, build_market):
    fn()
print('done')
