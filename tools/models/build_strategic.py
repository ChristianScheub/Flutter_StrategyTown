"""The six strategic buildings of the realistic map: Manhattan Project, Space Centre, Missile Silo, Data Centre,
Laser Defence, Missile Defence. Run: python3 build_strategic.py -- <out dir> [name ...]

Units: 1 = one map tile; a model fits a 0.92 x 0.92 footprint, front toward blender -y (+z in the game). Muted,
weathered materials; the owner colour is only a small pennant or a narrow band."""
import math, sys
from stratkit import *

def posts(M, a, b, h=.05, step=.1, col_='planks'):
    """a wooden post-and-rail fence"""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    n = max(1, round((b - a).length / step))
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        rod(M, (p.x, p.y, .014), (p.x, p.y, .016 + h), .007, col_, 4)
    for z in (.016 + h * .5, .016 + h * .85):
        rod(M, (a.x, a.y, z), (b.x, b.y, z), .0045, col_, 3)

def windows(M, x0, x1, y, z, n, w=.03, h=.036):
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n
        block(M, (x, y, z), (w + .012, .008, h + .012), 'planks', bevel=0)
        block(M, (x, y - .003, z), (w, .008, h), 'glass', bevel=0)

def hut(M, cx, cy, w, d, h, wall='planks', roof='shingle', door=True):
    block(M, (cx, cy, .016 + h / 2), (w, d, h), wall, bevel=.004)
    gable(M, cx, cy, .016 + h, w, d, d * .38, roof, wall)
    n = max(2, round(w / .09))
    windows(M, cx - w / 2 + (.07 if door else .01), cx + w / 2 - .01, cy - d / 2, .016 + h * .56, n - 1 if door else n)
    if door:
        block(M, (cx - w / 2 + .04, cy - d / 2 - .002, .056), (.04, .008, .078), 'iron', bevel=0)

# ------------------------------------------------------------------ Manhattan Project
def manhattan_project(M):
    """a research site of the 1940s: a brick works hall with a saw-tooth roof, wooden barracks and a water tower"""
    yard(M)
    # works hall at the back with three saw teeth and a plain brick chimney
    hx, hy, w, d, h = -.11, .2, .54, .3, .15
    block(M, (hx, hy, .016 + h / 2), (w, d, h), 'brick', bevel=.004)
    step = w / 3
    z = .016 + h
    for k in range(3):
        x0, x1 = hx - w / 2 + k * step, hx - w / 2 + (k + 1) * step
        y0, y1 = hy - d / 2 - .012, hy + d / 2 + .012
        quad(M, [(x0, y0, z), (x1, y0, z + .09), (x1, y1, z + .09), (x0, y1, z)], 'shingle', two_sided=False)
        quad(M, [(x1, y0, z), (x1, y1, z), (x1, y1, z + .09), (x1, y0, z + .09)], 'glass', two_sided=False)
        for s, yy in ((1, y0 + .012), (-1, y1 - .012)):
            bm = M.bm
            tri = [(x0, yy, z), (x1, yy, z), (x1, yy, z + .085)]
            paint(M, [bm.faces.new([bm.verts.new(p) for p in tri[::s]])], 'brick')
    windows(M, hx - w / 2, hx + w / 2 - .14, hy - d / 2, .09, 5, .032, .06)
    block(M, (hx + w / 2 - .08, hy - d / 2 - .002, .068), (.09, .01, .104), 'iron', bevel=0)
    cx, cy = .31, .3
    block(M, (cx, cy, .05), (.1, .1, .07), 'brick')
    lathe(M, [(.04, 0), (.028, .4)], 'brick', seg=8, at=(cx, cy, .08), cap_top=False)
    ring(M, (cx, cy, .475), .02, .036, .022, 'concrete_d', seg=8)
    # two wooden barracks in front
    hut(M, -.2, -.14, .38, .15, .095)
    hut(M, -.17, -.34, .3, .13, .085, door=True)
    # water tower: a wooden stave tank on braced legs
    tx, ty = .25, -.06
    legs = [(tx + sx * .08, ty + sy * .08) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for x, y in legs:
        rod(M, (x, y, .016), (tx + (x - tx) * .7, ty + (y - ty) * .7, .27), .012, 'planks', 4)
    for i in range(4):
        a, b = legs[i], legs[(i + 1) % 4]
        rod(M, (a[0], a[1], .05), (tx + (b[0] - tx) * .75, ty + (b[1] - ty) * .75, .22), .006, 'planks', 3)
    block(M, (tx, ty, .275), (.17, .17, .018), 'planks', bevel=0)
    cyl_(M, (tx, ty, .284), .085, .13, 'planks', seg=12)
    for z in (.3, .345, .39):
        ring(M, (tx, ty, z), .082, .089, .008, 'iron', seg=12)
    lathe(M, [(.1, 0), (.012, .065)], 'shingle', seg=12, at=(tx, ty, .414))
    # stores, fence and the pennant
    for x, y, s, r in ((.23, -.31, .07, .2), (.31, -.29, .055, -.3), (.27, -.37, .05, .1)):
        block(M, (x, y, .016 + s / 2), (s, s, s), 'planks', bevel=.005, rot=r)
    posts(M, (.43, .12), (.43, -.43))
    posts(M, (.43, -.43), (.12, -.43))
    pennant(M, .36, -.18, .016, h=.3)

# ------------------------------------------------------------------ Space Centre
def dish(M, at, r, aim):
    a = Vector(aim).normalized()
    p = Vector(at)
    rod(M, at, p + Vector((0, 0, r * .9)), r * .16, 'iron', 6)
    base = p + Vector((0, 0, r * .9))
    lathe(M, [(r * .15, 0), (r * .65, r * .14), (r, r * .34)], 'metal', seg=12, at=base, axis=a, cap_top=False, cap_bottom=True)
    lathe(M, [(r * .14, r * .02), (r * .63, r * .15), (r * .96, r * .34)], 'paint', seg=12, at=base + a * .002, axis=a, cap_top=False)
    rod(M, base, base + a * r * .75, r * .06, 'iron', 4)

def space_centre(M):
    yard(M, col_='concrete')
    px, py = -.14, .12
    block(M, (px, py, .04), (.42, .42, .048), 'concrete_d', bevel=.014)
    block(M, (px, py - .16, .066), (.09, .12, .006), 'iron', bevel=0)
    ring(M, (px, py, .064), .085, .15, .008, 'iron', seg=16)
    for dx in (-.055, .055):
        for dy in (-.055, .055):
            block(M, (px + dx, py + dy, .09), (.024, .024, .048), 'iron', bevel=0)
    z0 = .125
    cyl_(M, (px, py, z0), .062, .2, 'paint', seg=16)
    cyl_(M, (px, py, z0 + .2), .0625, .045, 'iron', seg=16)
    cyl_(M, (px, py, z0 + .245), .062, .12, 'paint', seg=16)
    ring(M, (px, py, z0 + .318), .058, .064, .018, 'iron', seg=16)
    lathe(M, [(.062, 0), (.055, .05), (.04, .095), (.02, .13), (.004, .15)], 'paint', seg=16, at=(px, py, z0 + .365))
    lathe(M, [(.032, 0), (.02, .032)], 'iron', seg=8, at=(px, py, z0 - .032), cap_bottom=True)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        ux, uy = math.cos(a), math.sin(a)
        P = lambda r, z: (px + ux * r, py + uy * r, z)
        quad(M, [P(.06, z0 - .02), P(.12, z0 - .02), P(.108, z0 + .03), P(.06, z0 + .12)], 'metal')
    # service tower: a broad steel frame, three levels
    tx, ty, h = px + .19, py, .52
    s = .062
    corners = [(tx - s, ty - s), (tx + s, ty - s), (tx + s, ty + s), (tx - s, ty + s)]
    for x, y in corners:
        rod(M, (x, y, .064), (x, y, .064 + h), .011, 'rust', 4)
    for k in range(3):
        za, zb = .064 + h * k / 3, .064 + h * (k + 1) / 3
        for i in range(4):
            a, b = corners[i], corners[(i + 1) % 4]
            rod(M, (*a, za), (*b, zb), .006, 'rust', 3)
        block(M, (tx, ty, zb), (.15, .15, .014), 'iron', bevel=0)
    for z in (.3, .47):
        block(M, ((tx - .06 + px + .06) / 2, ty, z), (.07, .035, .022), 'iron', bevel=0)
    rod(M, (tx, ty, .59), (tx, ty, .7), .006, 'iron', 4)
    # control building with a flat roof, a window band and a large dish
    bx, by = .19, -.24
    block(M, (bx, by, .088), (.4, .21, .144), 'concrete')
    block(M, (bx, by, .167), (.42, .23, .018), 'concrete_d')
    block(M, (bx, by - .106, .1), (.34, .006, .042), 'glass', bevel=0)
    for i in range(1, 6):
        block(M, (bx - .17 + i * .0567, by - .11, .1), (.008, .004, .044), 'concrete_d', bevel=0)
    dish(M, (bx + .07, by + .01, .176), .105, (-.35, -.55, .75))
    block(M, (bx - .11, by, .196), (.09, .08, .036), 'metal')
    # fuel tank lying on saddles
    sx, sy = -.26, -.29
    for x in (sx - .07, sx + .07):
        block(M, (x, sy, .05), (.04, .14, .07), 'concrete_d')
    lathe(M, [(.03, -.14), (.072, -.11), (.072, .11), (.03, .14)], 'metal', seg=12, at=(sx, sy, .14), axis=(1, 0, 0), cap_bottom=True)
    for t in (-.06, .06):
        lathe(M, [(.0745, -.006), (.0745, .006)], 'iron', seg=12, at=(sx + t, sy, .14), axis=(1, 0, 0), cap_bottom=True)
    rod(M, (sx + .03, sy + .08, .06), (px - .1, py - .2, .06), .013, 'iron', 6)
    pennant(M, .34, .28, .016, h=.3)

# ------------------------------------------------------------------ Missile Silo
def missile_silo(M):
    yard(M, seed=8)
    cx, cy = -.02, .08
    # the shaft: a low concrete collar, the missile's nose still below the ground line of the lid
    ring(M, (cx, cy, .016), .145, .25, .05, 'concrete', seg=8, phase=math.pi / 8)
    lathe(M, [(.147, 0), (.147, .002)], 'iron', seg=8, at=(cx, cy, .018), phase=math.pi / 8)
    ring(M, (cx, cy, .05), .14, .158, .018, 'rust', seg=8, phase=math.pi / 8)
    # a tall smooth warhead standing well out of the shaft: body, dark separation ring, pointed nose
    cyl_(M, (cx, cy, .02), .072, .125, 'metal', seg=16)
    cyl_(M, (cx, cy, .145), .0735, .026, 'iron', seg=16)
    lathe(M, [(.072, 0), (.066, .05), (.05, .1), (.03, .14), (.004, .172)], 'metal', seg=16, at=(cx, cy, .171))
    # the heavy lid, slid half open on its rails
    for dy in (-.17, .17):
        block(M, (cx + .17, cy + dy, .072), (.52, .028, .016), 'iron', bevel=0)
    lx = cx + .27
    block(M, (lx, cy, .11), (.3, .4, .065), 'concrete', bevel=.018)
    block(M, (lx, cy, .147), (.24, .33, .012), 'concrete_d', bevel=0)
    for dy in (-.1, .1):
        block(M, (lx, cy + dy, .157), (.2, .022, .012), 'iron', bevel=0)
    # control bunker dug into an earth bank, with a steel door
    bx, by = -.2, -.3
    lathe(M, [(.21, 0), (.15, .07), (.08, .1)], 'gravel', seg=8, at=(bx, by + .03, .014), phase=math.pi / 8)
    block(M, (bx, by - .03, .074), (.24, .16, .116), 'concrete')
    block(M, (bx, by - .035, .14), (.27, .19, .026), 'concrete_d', bevel=.01)
    block(M, (bx + .03, by - .112, .065), (.062, .008, .092), 'iron', bevel=.002)
    block(M, (bx - .07, by - .112, .096), (.065, .006, .016), 'glass', bevel=0)
    for x in (bx - .06, bx + .06):
        cyl_(M, (x, by + .02, .15), .022, .05, 'metal', seg=8)
        lathe(M, [(.032, 0), (.01, .018)], 'iron', seg=8, at=(x, by + .02, .2))
    # truck and radio mast
    tx, ty = .24, -.3
    block(M, (tx + .03, ty, .078), (.14, .1, .075), 'canvas', bevel=.02)
    block(M, (tx - .085, ty, .07), (.07, .095, .065), 'olive', bevel=.012)
    block(M, (tx - .122, ty, .082), (.006, .07, .024), 'glass', bevel=0)
    for x in (tx - .08, tx + .06):
        for s in (-1, 1):
            cyl_(M, (x, ty + s * .052, .018), .001, .001, 'iron')
            lathe(M, [(.028, -.01), (.028, .01)], 'iron', seg=8, at=(x, ty + s * .052, .042), axis=(0, 1, 0), cap_bottom=True)
    rod(M, (-.37, .33, .016), (-.37, .33, .4), .007, 'iron', 5)
    for z in (.3, .36):
        rod(M, (-.41, .33, z), (-.33, .33, z), .0045, 'iron', 4)
    pennant(M, -.34, -.08, .016, h=.3)
    posts(M, (-.43, .42), (.1, .42), col_='iron')
    posts(M, (-.43, .42), (-.43, -.05), col_='iron')

# ------------------------------------------------------------------ Data Centre
def server_hall(M, x, y, w, d, h):
    block(M, (x, y, .016 + h / 2), (w, d, h), 'paint', bevel=.007)
    block(M, (x, y, .016 + h + .009), (w + .016, d + .016, .018), 'concrete_d', bevel=.004)
    block(M, (x, y, .03), (w + .008, d + .008, .03), 'concrete_d', bevel=0)
    n = max(3, round(w / .055))
    for i in range(n):
        xx = x - w / 2 + w * (i + .5) / n
        block(M, (xx, y - d / 2 - .003, .016 + h * .55), (.024, .006, h * .52), 'iron', bevel=0)
    for side in (-1, 1):
        for i in range(max(3, round(d / .08))):
            yy = y - d / 2 + d * (i + .5) / max(3, round(d / .08))
            block(M, (x + side * (w / 2 + .003), yy, .016 + h * .55), (.006, .026, h * .52), 'iron', bevel=0)

def fan_unit(M, x, y, z, s=.095):
    block(M, (x, y, z + .024), (s, s, .048), 'metal')
    lathe(M, [(s * .4, 0), (s * .4, .008)], 'iron', seg=10, at=(x, y, z + .048))
    for a in (0, math.pi / 2):
        block(M, (x, y, z + .059), (s * .72, .01, .004), 'metal', bevel=0, rot=a + .4)

def data_centre(M):
    yard(M, col_='concrete', seed=5)
    # a tall hall, a lower long one and a cooling plant: three clear blocks
    server_hall(M, -.19, .1, .32, .58, .19)
    server_hall(M, .2, .19, .34, .4, .12)
    for y in (-.08, .1, .28):
        fan_unit(M, -.19, y, .224, .11)
    for x in (.13, .27):
        fan_unit(M, x, .19, .154, .1)
    for x in (.13, .27):
        block(M, (x, -.14, .076), (.11, .14, .12), 'metal')
        for k in range(4):
            block(M, (x, -.212, .042 + k * .023), (.09, .006, .01), 'iron', bevel=0)
        fan_unit(M, x, -.14, .136, .09)
        rod(M, (x, -.07, .09), (x, 0, .09), .018, 'iron', 6)
    block(M, (-.19, -.22, .064), (.14, .08, .096), 'concrete')
    block(M, (-.19, -.262, .056), (.05, .006, .074), 'glass', bevel=0)
    block(M, (-.19, -.275, .118), (.13, .045, .012), 'iron', bevel=0)
    # dish and transformers in front
    dish(M, (.26, -.34, .016), .1, (-.15, -.6, .7))
    for x in (-.33, -.22):
        block(M, (x, -.37, .058), (.075, .07, .084), 'olive')
        for dx in (-.02, .02):
            cyl_(M, (x + dx, -.37, .1), .008, .03, 'concrete', seg=6)
    pennant(M, -.39, -.27, .016, h=.3)

# ------------------------------------------------------------------ Laser Defence
def insulator(M, x, y):
    """a capacitor bank post: grey ceramic sheds on a dark core"""
    block(M, (x, y, .04), (.12, .12, .05), 'concrete_d')
    cyl_(M, (x, y, .065), .024, .17, 'iron', seg=8)
    for k in range(3):
        lathe(M, [(.052, 0), (.03, .022)], 'concrete', seg=10, at=(x, y, .09 + k * .045), cap_bottom=True)
    cyl_(M, (x, y, .235), .03, .022, 'metal', seg=10)

def laser_defence(M):
    yard(M, col_='concrete_d', seed=4)
    cx, cy = 0.0, .03
    oct_ = math.pi / 8
    lathe(M, [(.31, 0), (.26, .085)], 'concrete', seg=8, at=(cx, cy, .016), phase=oct_)
    lathe(M, [(.2, 0), (.18, .06)], 'concrete_d', seg=8, at=(cx, cy, .1), phase=oct_)
    cyl_(M, (cx, cy, .16), .13, .055, 'iron', seg=16)
    for side in (-1, 1):
        block(M, (cx + side * .11, cy, .29), (.05, .13, .16), 'metal', bevel=.016)
        lathe(M, [(.038, 0), (.038, .014)], 'iron', seg=10, at=(cx + side * .135, cy, .325), axis=(side, 0, 0))
    aim = Vector((0, -.66, .75)).normalized()
    pivot = Vector((cx, cy, .325))
    def along(t): return pivot + aim * t
    lathe(M, [(.055, -.15), (.085, -.12), (.085, .05), (.062, .08)], 'paint', seg=16, at=pivot, axis=aim, cap_bottom=True)
    lathe(M, [(.056, .07), (.056, .27)], 'metal', seg=16, at=pivot, axis=aim)
    for t in (.12, .2):
        lathe(M, [(.068, -.012), (.068, .012)], 'iron', seg=16, at=along(t), axis=aim, cap_bottom=True)
    lathe(M, [(.064, .265), (.08, .33)], 'iron', seg=16, at=pivot, axis=aim, cap_top=False, cap_bottom=True)
    lathe(M, [(.058, .3), (.03, .318), (.004, .322)], 'glass', seg=16, at=pivot, axis=aim)
    block(M, tuple(along(.1) + Vector((0, 0, .095))), (.045, .1, .045), 'iron', tilt=math.radians(-41))
    for x, y in ((-.34, .33), (.34, .33), (.34, -.3)):
        insulator(M, x, y)
        rod(M, (x, y, .035), (cx + (x - cx) * .5, cy + (y - cy) * .5, .07), .013, 'iron', 5)
    block(M, (-.29, -.3, .07), (.2, .17, .108), 'concrete')
    block(M, (-.29, -.3, .133), (.22, .19, .022), 'sheet')
    block(M, (-.29, -.388, .082), (.14, .006, .028), 'glass', bevel=0)
    pennant(M, -.34, -.27, .144, h=.2)

# ------------------------------------------------------------------ Missile Defence
def sandbags(M, a, b):
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = b - a
    n = max(1, round(d.length / .085))
    ang = math.atan2(d.y, d.x)
    for r, col_ in ((0, 'canvas'), (1, 'canvas')):
        for i in range(n - r):
            p = a.lerp(b, (i + .5 + r * .5) / n)
            block(M, (p.x, p.y, .037 + r * .036), (d.length / n * .97, .06 - r * .01, .04), col_, bevel=.015, rot=ang)

def missile_defence(M):
    yard(M, seed=11)
    lx, ly = -.12, -.01
    cyl_(M, (lx, ly, .016), .18, .03, 'concrete', seg=12)
    block(M, (lx, ly + .02, .08), (.22, .24, .07), 'olive')
    tilt = math.radians(-36)
    c = Vector((lx, ly, .23))
    fwd = Vector((0, -math.cos(tilt), -math.sin(tilt)))
    up = Vector((0, math.sin(tilt), math.cos(tilt)))
    for sx in (-1, 1):
        for sz in (-1, 1):
            o = c + Vector((sx * .068, 0, 0)) + up * sz * .06
            block(M, o, (.124, .4, .11), 'olive', bevel=.012, tilt=tilt)
            # closed dark lids, front and back
            for e in (.2, -.2):
                block(M, o + fwd * e, (.108, .008, .094), 'iron', bevel=0, tilt=tilt)
            for t in (-.12, .12):
                block(M, o + fwd * t, (.13, .018, .116), 'iron', bevel=0, tilt=tilt)
    block(M, c + up * .122 - fwd * .06, (.22, .03, .012), 'owner', bevel=0, tilt=tilt)
    for sx in (-1, 1):
        rod(M, (lx + sx * .1, ly + .11, .09), tuple(c + Vector((sx * .1, 0, 0)) + fwd * -.07 - up * .12), .016, 'metal', 6)
    # flat array radar, back right, facing the front left
    rx, ry = .25, .22
    block(M, (rx, ry, .066), (.18, .16, .1), 'olive')
    cyl_(M, (rx, ry, .11), .028, .09, 'iron', seg=8)
    yaw, lean = math.radians(-25), math.radians(-18)
    T = Matrix.Rotation(yaw, 3, 'Z') @ Matrix.Rotation(lean, 3, 'X')
    pc = Vector((rx, ry, .27))
    def plate(u, v, w, h, depth, t, colr):
        pts = [pc + T @ Vector((u + du * w / 2, -depth, v + dv * h / 2)) for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        back = [p + T @ Vector((0, t, 0)) for p in pts]
        quad(M, pts, colr, two_sided=False)
        quad(M, back[::-1], colr, two_sided=False)
        for i in range(4):
            j = (i + 1) % 4
            quad(M, [pts[i], back[i], back[j], pts[j]], colr, two_sided=False)
    plate(0, 0, .19, .18, .02, .036, 'olive')
    plate(0, 0, .15, .14, .026, .007, 'iron')
    # command shelter
    block(M, (.27, -.23, .08), (.21, .17, .128), 'olive', bevel=.012)
    block(M, (.27, -.23, .15), (.225, .185, .014), 'iron', bevel=0)
    block(M, (.24, -.318, .07), (.05, .008, .092), 'iron', bevel=0)
    block(M, (.32, -.318, .1), (.055, .008, .022), 'glass', bevel=0)
    rod(M, (.34, -.18, .155), (.34, -.18, .33), .0045, 'iron', 4)
    sandbags(M, (-.41, -.39), (.06, -.39))
    sandbags(M, (-.41, -.36), (-.41, .13))
    pennant(M, -.36, .31, .016, h=.3)

MODELS = dict(manhattan_project=manhattan_project, space_centre=space_centre, missile_silo=missile_silo,
              data_centre=data_centre, laser_defence=laser_defence, missile_defence=missile_defence)

if __name__ == '__main__':
    textures()
    want = sys.argv[sys.argv.index('--') + 2:]
    for name, fn in MODELS.items():
        if want and name not in want: continue
        M = begin(name); fn(M); done(M, name)
