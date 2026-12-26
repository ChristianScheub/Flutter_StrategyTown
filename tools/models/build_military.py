"""Draft models for the military and civic buildings (package C4): barracks, fortress, flakTower,
masonsLodge, university, greatLibrary, arena. Run: python3 build_military.py -- <out dir>

Units: 1 = one map tile. Every model fits a 0.95 x 0.95 footprint centred on the origin and
stands on y = 0 (blender z = 0). The owner colour lives in the material named 'owner_cloth'.
Shared helpers come from modelkit.py; the extra textures and helpers used only here are below."""
import math
from modelkit import *
from townkit import *

# ------------------------------------------------------------------ extra textures
def tex_marble(name, seed=31):
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 4, 4)
    warp = fbm(R, seed + 5, 5, 4)
    v = np.abs(np.sin((xs * 4 + ys * 1.5 + warp * 5) * math.pi))
    vein = np.exp(-(v / .05) ** 2) * .45
    base = col(0xE8E4DA)[None, None] * (.94 + .08 * f)[..., None]
    img = base * (1 - vein[..., None]) + col(0x8F897E)[None, None] * vein[..., None]
    save(name, np.clip(img, 0, 1), .5 + .1 * f - .04 * vein, .25)

def tex_plaster(name, seed=51, tint=0xE9DCC0):
    f = fbm(R, seed, 9, 5)
    g = fbm(R, seed + 4, 40, 2)
    img = col(tint)[None, None] * ((.9 + .14 * f) * (.97 + .06 * g))[..., None]
    save(name, np.clip(img, 0, 1), f, 1.0)

def tex_brick(name, seed=61):
    """brick courses: the kit's ashlar layout with smaller, redder units"""
    tex_stone(name, 16, 8, 0xA4553D, seed)

def tex_dirt(name, seed=41):
    f = fbm(R, seed, 8, 5)
    g = fbm(R, seed + 3, 32, 3)
    stones = (noise(R, 128, seed + 7) > .8).astype(np.float32)
    base = col(0x7C6548)[None, None] * ((.7 + .5 * f) * (.9 + .2 * g))[..., None]
    img = base * (1 - .3 * stones[..., None]) + col(0xA3927A)[None, None] * (.3 * stones)[..., None]
    save(name, np.clip(img, 0, 1), .6 * f + .3 * stones, 2.0)

def make_my_textures():
    tex_marble('marble')
    tex_plaster('plaster')
    tex_brick('brick')
    tex_dirt('dirt')

# ------------------------------------------------------------------ extra geometry helpers
def lathe(M, prof, m, seg=12, cx=0.0, cy=0.0, cap_top=True, uvscale=1.0):
    """surface of revolution around the vertical axis through (cx, cy); prof = [(radius, z), ...] bottom to top, radius > 0"""
    bm = M.bm
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z))
                      for i in range(seg)])
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            faces.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    if cap_top:
        faces.append(bm.faces.new(rings[-1][::-1]))
    tag(M, faces, m, uvscale)

def tube(M, p0, p1, r, m, seg=8, uvscale=1.0):
    """straight round bar from p0 to p1 (any direction), with end caps"""
    bm = M.bm
    p0 = Vector(p0); p1 = Vector(p1)
    d = (p1 - p0).normalized()
    a = Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))
    u = d.cross(a).normalized(); v = d.cross(u).normalized()
    r0, r1 = [], []
    for i in range(seg):
        t = 2 * math.pi * i / seg
        off = (u * math.cos(t) + v * math.sin(t)) * r
        r0.append(bm.verts.new(p0 + off)); r1.append(bm.verts.new(p1 + off))
    faces = [bm.faces.new([r0[i], r0[(i + 1) % seg], r1[(i + 1) % seg], r1[i]]) for i in range(seg)]
    faces.append(bm.faces.new(r0[::-1])); faces.append(bm.faces.new(r1))
    tag(M, faces, m, uvscale)

def extrude_poly(M, o, ex, ey, en, pts, thick, m, uvscale=1.0):
    """closed 2D polygon pts = [(u, v)] in the plane (ex, ey) at origin o, pushed out along en by thick"""
    bm = M.bm
    o = Vector(o); ex = Vector(ex); ey = Vector(ey); en = Vector(en)
    A = [bm.verts.new(o + ex * u + ey * v) for u, v in pts]
    B = [bm.verts.new(o + ex * u + ey * v + en * thick) for u, v in pts]
    n = len(pts)
    faces = [bm.faces.new(A), bm.faces.new(B[::-1])]
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([A[i], A[j], B[j], B[i]]))
    tag(M, faces, m, uvscale)

def ring_solid(M, cx, cy, r_in, r_out, z0, z1, seg, m_side, m_top):
    """annulus block from z0 to z1 (no bottom), used for walls and seating tiers"""
    bm = M.bm
    def ring(r, z):
        return [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z))
                for i in range(seg)]
    ob, ot, ib, it = ring(r_out, z0), ring(r_out, z1), ring(r_in, z0), ring(r_in, z1)
    sides, tops = [], []
    for i in range(seg):
        j = (i + 1) % seg
        sides.append(bm.faces.new([ob[i], ob[j], ot[j], ot[i]]))
        sides.append(bm.faces.new([ib[j], ib[i], it[i], it[j]]))
        tops.append(bm.faces.new([ot[i], ot[j], it[j], it[i]]))
    tag(M, sides, m_side); tag(M, tops, m_top)

def disk(M, cx, cy, r, z, seg, m):
    bm = M.bm
    c = bm.verts.new((cx, cy, z))
    ring = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)]
    faces = [bm.faces.new([c, ring[i], ring[(i + 1) % seg]]) for i in range(seg)]
    tag(M, faces, m, 1.0)

def cone_roof(M, cx, cy, z, r, h, m, seg=10):
    """pointed cap on a round tower"""
    lathe(M, [(r, z), (r * .6, z + h * .6), (r * .15, z + h)], m, seg=seg, cx=cx, cy=cy)

def begin(name):
    reset(); MATS.clear()
    return mats(), Mesh(name)

def pmat(name, color, rough=.8):
    return mat(name, None, color, rough)

def mats():
    m = base_mats()
    m.update(marble=mat('marble', 'marble', rough=.45), plaster=mat('plaster', 'plaster', rough=.9),
             brick=mat('brick', 'brick', rough=.9), dirt=mat('dirt', 'dirt', rough=.97),
             gold=pmat('gold', (.85, .68, .3), .35), copper=pmat('copper', (.3, .55, .45), .45),
             steel=pmat('steel', (.28, .28, .3), .5), sand=pmat('sand', (.72, .62, .42), .95),
             arena_sand=pmat('arena_sand', (.75, .65, .45), .95), concrete=pmat('concrete', (.5, .5, .48), .9), concrete_dark=pmat('concrete_dark', (.35, .35, .33), .9),
             sandbag=pmat('sandbag', (.4, .36, .3), .95), shadow=pmat('shadow', (.07, .06, .05), .95), tgt_white=pmat('tgt_white', (.9, .88, .82), .8),
             tgt_red=pmat('tgt_red', (.62, .12, .08), .7))
    return m

# ------------------------------------------------------------------ barracks
def build_barracks():
    m, M = begin('barracks')
    hx, cy = .1, .19                                           # hall centre
    box(M, (hx, cy, .02), (.64, .38, .04), m['stone_d'], bevel=.006)           # plinth
    box(M, (hx, cy, .13), (.6, .33, .18), m['stone'], bevel=.008)              # stone lower walls
    box(M, (hx, cy, .32), (.6, .33, .2), m['timber'], bevel=.006)              # timber-framed upper walls
    prism_roof(M, hx, cy, .42, .6, .33, .2, .05, m['roof_red'], m['timber'], ridge_x=True, uvscale=1.5)
    for x in (hx - .22, hx + .22):                                             # buttresses on the front
        box(M, (x, .012, .13), (.05, .03, .2), m['stone'], bevel=.004)
    door(M, hx, .025, .03, '-y', .1, .17, m['wood'], m['stone_d'])
    for x in (hx - .2, hx + .2):
        window(M, x, .025, .3, '-y', .05, .08, m['stone_d'], m['glass'], m['wood'])
    for x in (hx - .2, hx, hx + .2):
        window(M, x, .355, .3, '+y', .05, .08, m['stone_d'], m['glass'], m['wood'])
    flag(M, hx - .05, cy, .62, m['pole'], m['cloth'], h=.3, w=.18, ht=.11)   # banner on the ridge
    # training yard in the front-left corner
    box(M, (-.25, -.23, .006), (.42, .46, .012), m['dirt'], bevel=.003)
    for k in range(12):                                                        # palisade, front and left
        x = -.46 + k * .036
        cyl(M, (x, -.455, .012), .011, .11, m['wood'], 6)
        y = -.46 + k * .04
        cyl(M, (-.455, y, .012), .011, .11, m['wood'], 6)
    box(M, (-.25, -.455, .07), (.42, .012, .012), m['wood'], bevel=.002)
    box(M, (-.455, -.23, .07), (.012, .46, .012), m['wood'], bevel=.002)
    # target on two posts
    tx, ty = -.3, -.3
    box(M, (tx - .05, ty, .06), (.02, .02, .12), m['wood'], bevel=.002)
    box(M, (tx + .05, ty, .06), (.02, .02, .12), m['wood'], bevel=.002)
    box(M, (tx, ty, .13), (.12, .012, .14), m['tgt_white'], bevel=.002)
    box(M, (tx, ty - .008, .13), (.05, .006, .05), m['tgt_red'], bevel=.001)
    # weapon rack with spears
    box(M, (-.3, -.1, .1), (.03, .03, .2), m['wood'], bevel=.002)
    box(M, (-.1, -.1, .1), (.03, .03, .2), m['wood'], bevel=.002)
    box(M, (-.2, -.1, .2), (.24, .03, .025), m['wood'], bevel=.002)
    for x in (-.26, -.22, -.18, -.14):
        cyl(M, (x, -.08, 0), .006, .28, m['pole'], 6)
    # crates
    box(M, (-.1, -.35, .04), (.07, .07, .07), m['wood'], bevel=.004)
    box(M, (-.1, -.35, .105), (.065, .065, .06), m['wood'], bevel=.004, rot=.3)
    box(M, (-.03, -.38, .04), (.06, .06, .07), m['wood'], bevel=.004, rot=.2)
    ob = M.finish(); export(ob, 'barracks')

# ------------------------------------------------------------------ fortress
def build_fortress():
    m, M = begin('fortress')
    S, T, H, zc = .33, .06, .22, .12                                             # wall centreline, thickness, height
    box(M, (0, 0, .006), (.74, .74, .012), m['dirt'], bevel=.002)                # courtyard ground
    box(M, (0, S, zc), (2 * S + T, T, H), m['stone'], bevel=.006)               # back wall
    box(M, (-S, 0, zc), (T, 2 * S + T, H), m['stone'], bevel=.006)              # left wall
    box(M, (S, 0, zc), (T, 2 * S + T, H), m['stone'], bevel=.006)               # right wall
    box(M, (-.215, -S, zc), (.29, T, H), m['stone'], bevel=.006)                # front, left of gate
    box(M, (.215, -S, zc), (.29, T, H), m['stone'], bevel=.006)                 # front, right of gate
    box(M, (0, -S, .2), (.18, T + .02, .05), m['stone_d'], bevel=.005)          # gate lintel
    door(M, 0, -S, .02, '-y', .13, .17, m['wood'], m['stone_d'])                # gate leaves
    crenels(M, 0, 0, H + .01, S + T / 2, S + T / 2, m['stone'], n=7, size=.05, hgt=.05)
    for x, y in ((-S, -S), (S, -S), (-S, S), (S, S)):                           # corner towers
        cyl(M, (x, y, .01), .075, .36, m['stone'], 8)
        for k in range(6):
            a = 2 * math.pi * k / 6
            box(M, (x + .075 * math.cos(a), y + .075 * math.sin(a), .395), (.03, .03, .05), m['stone'], bevel=.003, rot=a)
        cone_roof(M, x, y, .37, .085, .14, m['roof_slate'])
    box(M, (0, 0, .03), (.28, .28, .04), m['stone_d'], bevel=.006)              # keep plinth
    box(M, (0, 0, .23), (.25, .25, .38), m['stone'], bevel=.008)                # keep
    crenels(M, 0, 0, .42, .125, .125, m['stone'], n=4, size=.045, hgt=.05)
    door(M, 0, -.125, .04, '-y', .08, .15, m['wood'], m['stone_d'])
    window(M, 0, -.125, .25, '-y', .04, .09, m['stone_d'], m['glass'], m['wood'])
    window(M, 0, .125, .25, '+y', .04, .09, m['stone_d'], m['glass'], m['wood'])
    window(M, -.125, 0, .25, '-x', .04, .09, m['stone_d'], m['glass'], m['wood'])
    window(M, .125, 0, .25, '+x', .04, .09, m['stone_d'], m['glass'], m['wood'])
    flag(M, 0, 0, .42, m['pole'], m['cloth'], h=.36, w=.22, ht=.14)            # banner on the keep
    box(M, (-.2, .2, .1), (.14, .12, .2), m['timber'], bevel=.005)             # timber store
    prism_roof(M, -.2, .2, .2, .14, .12, .09, .02, m['roof_red'], m['timber'], ridge_x=True, uvscale=1.5)
    ring_solid(M, .18, -.18, .03, .07, 0, .08, 12, m['stone'], m['dirt'])       # well
    ob = M.finish(); export(ob, 'fortress')

# ------------------------------------------------------------------ flak tower
def build_flak_tower():
    """a concrete flak tower of the forties: a massive shaft with buttresses, a wide gun deck with a concrete parapet"""
    m, M = begin('flakTower')
    box(M, (0, 0, .03), (.52, .52, .06), m['concrete_dark'], bevel=.008)       # plinth
    box(M, (0, 0, .33), (.3, .3, .54), m['concrete'], bevel=.008)              # shaft
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(M, (sx * .15, sy * .15, .31), (.09, .09, .5), m['concrete'], bevel=.012)   # corner buttresses
    for z in (.24, .42):                                                       # embrasures
        for x, y, w, d in ((0, -.152, .05, .008), (0, .152, .05, .008), (-.152, 0, .008, .05), (.152, 0, .008, .05)):
            box(M, (x, y, z), (w, d, .022), m['shadow'], bevel=0)
    door(M, 0, -.15, .06, '-y', .07, .12, m['concrete_dark'], m['concrete_dark'])
    lathe(M, [(.2, .55), (.31, .615), (.31, .645)], m['concrete_dark'], seg=8, cap_top=True)   # flared gun deck
    for k in range(8):                                                         # parapet
        a = 2 * math.pi * (k + .5) / 8
        box(M, (.275 * math.cos(a), .275 * math.sin(a), .675), (.03, .225, .065), m['concrete'], bevel=.006, rot=a)
    for k in range(4):                                                         # four anti-aircraft guns
        a = math.radians(45 + 90 * k)
        gx, gy = .16 * math.cos(a), .16 * math.sin(a)
        cyl(M, (gx, gy, .645), .035, .05, m['steel'], 10)
        box(M, (gx, gy, .71), (.05, .05, .04), m['steel'], bevel=.004)
        e = math.radians(70)
        d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
        side = Vector((-math.sin(a), math.cos(a), 0)) * .013
        base = Vector((gx, gy, .73))
        for s in (-1, 1):
            tube(M, base + side * s, base + side * s + d * .32, .012, m['steel'], seg=6)
    for k in range(10):                                                        # sandbags around the base
        a = 2 * math.pi * k / 10
        for layer in (0, 1):
            box(M, (.3 * math.cos(a), .3 * math.sin(a), .018 + layer * .035), (.09, .04, .035), m['sandbag'], bevel=.012,
                rot=a + math.pi / 2 + layer * .4)
    flag(M, 0, 0, .63, m['pole'], m['cloth'], h=.42, w=.22, ht=.13)           # banner on the platform
    ob = M.finish(); export(ob, 'flakTower')

# ------------------------------------------------------------------ mason's lodge
def build_masons_lodge():
    m, M = begin('masonsLodge')
    box(M, (-.16, -.01, .02), (.56, .42, .04), m['stone_d'], bevel=.006)       # plinth
    box(M, (-.16, .165, .13), (.52, .04, .18), m['stone'], bevel=.006)          # back wall
    box(M, (-.4, -.01, .13), (.04, .38, .18), m['stone'], bevel=.006)           # left wall
    box(M, (.08, -.01, .13), (.04, .38, .18), m['stone'], bevel=.006)           # right wall
    for x in (-.4, -.16, .08):                                                  # open front on timber posts
        box(M, (x, -.19, .13), (.04, .04, .18), m['timber'], bevel=.003)
    box(M, (-.16, -.19, .23), (.52, .04, .04), m['timber'], bevel=.003)
    prism_roof(M, -.16, -.01, .22, .52, .38, .14, .04, m['wood'], m['timber'], ridge_x=False, uvscale=3.5)
    box(M, (-.3, .1, .36), (.06, .06, .2), m['brick'], bevel=.004)              # chimney
    # crane on a timber mast at the back right
    box(M, (.36, .2, .03), (.1, .1, .04), m['stone_d'], bevel=.004)
    box(M, (.36, .2, .25), (.03, .03, .5), m['timber'], bevel=.002)
    box(M, (.2, .2, .5), (.36, .025, .025), m['wood'], bevel=.002)
    tube(M, (.36, .2, .36), (.3, .2, .5), .01, m['wood'], seg=6)
    box(M, (.15, .2, .39), (.006, .006, .22), m['steel'], bevel=.001)           # hoist rope
    box(M, (.15, .2, .27), (.07, .05, .06), m['marble'], bevel=.004)           # hoisted block
    # stacked cut blocks and a sledge
    box(M, (.2, -.12, .03), (.1, .07, .06), m['marble'], bevel=.004)
    box(M, (.31, -.12, .03), (.1, .07, .06), m['marble'], bevel=.004, rot=.1)
    box(M, (.25, -.04, .03), (.1, .07, .06), m['marble'], bevel=.004, rot=-.15)
    box(M, (.27, -.09, .09), (.1, .07, .06), m['marble'], bevel=.004, rot=.25)
    box(M, (.2, -.2, .03), (.12, .06, .06), m['marble'], bevel=.004)
    box(M, (-.3, -.35, .025), (.22, .02, .02), m['wood'], bevel=.002)          # sledge skids
    box(M, (-.3, -.3, .025), (.22, .02, .02), m['wood'], bevel=.002)
    box(M, (-.3, -.325, .05), (.22, .1, .02), m['wood'], bevel=.002)
    box(M, (-.3, -.325, .095), (.1, .07, .07), m['marble'], bevel=.004)
    ob = M.finish(); export(ob, 'masonsLodge')

# ------------------------------------------------------------------ university
def build_university():
    m, M = begin('university')
    box(M, (0, .01, .02), (.88, .36, .04), m['stone_d'], bevel=.006)           # plinth
    box(M, (0, .01, .2), (.44, .3, .28), m['plaster'], bevel=.006)              # main hall z .04..0.32
    box(M, (0, .01, .335), (.46, .32, .03), m['stone'], bevel=.004)            # cornice
    box(M, (0, .01, .36), (.46, .32, .04), m['stone_d'], bevel=.004)           # flat roof slab
    cyl(M, (0, .01, .39), .11, .12, m['stone'], 16)                             # drum
    for k in range(8):                                                          # columns around the drum
        a = 2 * math.pi * k / 8
        cyl(M, (.12 * math.cos(a), .01 + .12 * math.sin(a), .39), .011, .12, m['marble'], 6)
    lathe(M, [(.12, .51), (.115, .54), (.1, .57), (.078, .6), (.05, .625), (.02, .645)], m['copper'], seg=16, cx=0, cy=.01)
    cyl(M, (0, .01, .645), .02, .03, m['gold'], 8)
    # portico on the front with six columns and a pediment
    for x in (-.18, -.11, -.04, .04, .11, .18):
        cyl(M, (x, -.2, .04), .017, .3, m['marble'], 10)
        box(M, (x, -.2, .04), (.05, .05, .02), m['marble'], bevel=.003)
        box(M, (x, -.2, .335), (.05, .05, .02), m['marble'], bevel=.003)
    box(M, (0, -.2, .35), (.5, .08, .03), m['stone'], bevel=.004)              # architrave
    prism_roof(M, 0, -.2, .365, .46, .06, .08, .02, m['stone'], m['marble'], ridge_x=False, uvscale=1.0)
    box(M, (0, -.255, .01), (.5, .05, .02), m['marble'], bevel=.003)           # steps
    box(M, (0, -.31, .0), (.56, .05, .02), m['marble'], bevel=.003)
    door(M, 0, -.14, .04, '-y', .1, .22, m['wood'], m['stone_d'])
    for x in (-.15, 0, .15):
        window(M, x, .16, .17, '+y', .05, .1, m['stone_d'], m['glass'], m['wood'])
    # two brick wings with hip roofs
    for s in (-1, 1):
        wx = s * .335
        box(M, (wx, .03, .15), (.2, .26, .22), m['brick'], bevel=.005)
        hip_roof(M, wx, .03, .26, .2, .26, .12, .03, m['roof_slate'], uvscale=1.2, ridge=.5)
        window(M, wx + s * .1, -.1, .13, '-y', .05, .09, m['stone_d'], m['glass'], m['wood'])
        window(M, wx - s * .04, -.1, .13, '-y', .05, .09, m['stone_d'], m['glass'], m['wood'])
        window(M, wx + s * .1, .03, .13, '+x' if s > 0 else '-x', .05, .09, m['stone_d'], m['glass'], m['wood'])
    ob = M.finish(); export(ob, 'university')

# ------------------------------------------------------------------ great library
def build_great_library():
    m, M = begin('greatLibrary')
    box(M, (0, 0, .02), (.9, .9, .04), m['stone_d'], bevel=.006)              # stylobate tiers
    box(M, (0, 0, .06), (.82, .82, .04), m['marble'], bevel=.005)
    box(M, (0, 0, .1), (.74, .74, .04), m['marble'], bevel=.005)
    box(M, (0, 0, .34), (.62, .5, .44), m['marble'], bevel=.006)              # temple body z .12..0.56
    box(M, (0, 0, .57), (.66, .54, .03), m['stone'], bevel=.005)              # cornice
    for y in (-.1, 0, .1):                                                    # pilasters and side windows
        for x in (-.31, .31):
            box(M, (x, y, .34), (.03, .03, .4), m['marble'], bevel=.003)
            window(M, x, y, .3, '+x' if x > 0 else '-x', .05, .14, m['stone_d'], m['glass'], m['wood'])
    for k in range(8):                                                        # eight columns on the portico
        x = -.27 + k * .0771
        cyl(M, (x, -.34, .12), .02, .36, m['marble'], 8)
        box(M, (x, -.34, .12), (.06, .06, .02), m['marble'], bevel=.003)
        box(M, (x, -.34, .49), (.06, .06, .03), m['marble'], bevel=.003)
    box(M, (0, -.34, .535), (.62, .1, .06), m['marble'], bevel=.004)          # entablature
    box(M, (0, -.39, .54), (.6, .01, .03), m['gold'], bevel=.002)              # gold frieze
    prism_roof(M, 0, -.34, .565, .62, .1, .1, .02, m['stone'], m['marble'], ridge_x=False, uvscale=1.0)
    box(M, (0, -.25, .15), (.6, .04, .02), m['marble'], bevel=.003)           # portico floor
    door(M, 0, -.25, .12, '-y', .14, .3, m['wood'], m['stone_d'])
    for x in (-.36 + .0, .36):
        for y in (-.3, .3):
            cyl(M, (x, y, .1), .05, .45, m['marble'], 10)                       # corner towers
            lathe(M, [(.05, .55), (.055, .58), (.03, .63), (.01, .68)], m['gold'], seg=10, cx=x, cy=y)
    lathe(M, [(.2, .6), (.195, .66), (.18, .7), (.15, .74), (.12, .78), (.085, .82), (.045, .86), (.02, .88)],
          m['gold'], seg=20, cx=0, cy=0)                                    # dome
    box(M, (0, 0, .6), (.44, .44, .03), m['marble'], bevel=.004)              # drum base
    cyl(M, (0, 0, .86), .035, .05, m['gold'], 10)                             # lantern
    ob = M.finish(); export(ob, 'greatLibrary')

# ------------------------------------------------------------------ arena
def arcade_bay(M, a, Rr, m):
    """arched opening in the outer wall, centred on angle a; Rr is the wall's outer radius"""
    t = Vector((-math.sin(a), math.cos(a), 0)); n = Vector((math.cos(a), math.sin(a), 0))
    o = n * Rr
    ro, ri, c = .06, .045, .12
    outer = [(ro * math.cos(math.pi * i / 8), c + ro * math.sin(math.pi * i / 8)) for i in range(9)]
    inner = [(ri * math.cos(math.pi * i / 8), c + ri * math.sin(math.pi * i / 8)) for i in range(8, -1, -1)]
    extrude_poly(M, o, t, (0, 0, 1), n, outer + inner, .02, m['stone'])
    extrude_poly(M, o, t, (0, 0, 1), n, [(-.04, .03), (.04, .03), (.04, c), (-.04, c)], .004, m['shadow'])

def build_arena():
    m, M = begin('arena')
    ring_solid(M, 0, 0, .36, .46, 0, .03, 48, m['stone_d'], m['stone_d'])     # plinth
    ring_solid(M, 0, 0, .37, .44, 0, .24, 48, m['stone'], m['stone_d'])       # outer wall
    ring_solid(M, 0, 0, .43, .455, .235, .255, 48, m['stone'], m['stone'])    # cornice
    for k in range(16):
        a = 2 * math.pi * k / 16
        box(M, (.447 * math.cos(a), .447 * math.sin(a), .13), (.03, .05, .26), m['stone'], bevel=.003, rot=a)
        arcade_bay(M, a + math.pi / 16, .44, m)
    cyl(M, (0, 0, -.002), .24, .014, m['arena_sand'], 48)                             # open sand floor (closed thin disc)
    for k in range(4):                                                        # seating tiers rising outwards
        ring_solid(M, 0, 0, .24 + .033 * k, .273 + .033 * k, 0, .022 * (k + 1), 48, m['stone'], m['stone'])
    ob = M.finish(); export(ob, 'arena')

# ------------------------------------------------------------------ main
def main():
    make_textures()
    make_my_textures()
    for fn in (build_barracks, build_fortress, build_flak_tower, build_masons_lodge,
               build_university, build_great_library, build_arena):
        fn()
    print('done')

if __name__ == '__main__':
    main()
