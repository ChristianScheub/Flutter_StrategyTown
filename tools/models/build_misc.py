"""Draft models for the civic and coastal buildings (package C5): housing (tiers 1-3), harbour,
lighthouse, dam, airfield. Run: python3 build_misc.py -- <out dir>

Units: 1 = one map tile. Every model fits a 0.95 x 0.95 footprint centred on the origin and
stands on y = 0 (blender z = 0). The owner colour lives in the material named 'owner_cloth'.
Shared helpers come from modelkit.py; the extra textures and helpers used only here are below.

Axis note: Blender z is up. The glTF exporter maps blender (x, y, z) to glTF (x, z, -y), so a
direction toward blender -y is toward glTF +z. The harbour pier therefore runs toward blender -y
(the sea side), which is the +z direction of the game world."""
import math
from modelkit import *
from townkit import *

# ------------------------------------------------------------------ extra textures
def tex_asphalt(name='asphalt', seed=71):
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 16, 4)
    g = noise(R, 200, seed + 1)
    img = col(0x3A3D40)[None, None] * ((.8 + .35 * f) * (.9 + .2 * g))[..., None]
    save(name, np.clip(img, 0, 1), f * .5 + g * .2, 1.0)

def tex_sheet(name='sheet', seed=81):
    """corrugated sheet metal, ridges every 1/14 unit along x"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    v = .5 + .5 * np.sin(xs * 2 * math.pi * 14)
    f = fbm(R, seed, 6, 4)
    img = col(0x8E969B)[None, None] * ((.72 + .34 * v) * (.85 + .3 * f))[..., None]
    save(name, np.clip(img, 0, 1), .5 + .4 * v, 1.2)

def make_misc_textures():
    tex_asphalt()
    tex_sheet()

# ------------------------------------------------------------------ extra helpers
def lathe(M, prof, m, seg=12, cx=0.0, cy=0.0, cap_top=True, uvscale=1.0):
    """surface of revolution around the vertical axis through (cx, cy); prof = [(radius, z), ...] bottom to top"""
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

def ring_solid(M, cx, cy, r_in, r_out, z0, z1, seg, m_side, m_top):
    """annulus block from z0 to z1 (no bottom): walls, gallery floors, bands"""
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
    """flat fan disk at height z (used as a cap)"""
    bm = M.bm
    c = bm.verts.new((cx, cy, z))
    ring = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)]
    faces = [bm.faces.new([c, ring[i], ring[(i + 1) % seg]]) for i in range(seg)]
    tag(M, faces, m, 1.0)

def emit_mat(name, color, strength):
    """emissive material for the lamp: base colour plus emission"""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Emission Color'].default_value = (*color, 1)
    b.inputs['Emission Strength'].default_value = strength
    b.inputs['Roughness'].default_value = .3
    MATS[name] = m; return m

def pmat(name, color, rough=.8):
    return mat(name, None, color, rough)

def misc_mats():
    m = base_mats()
    m.update(asphalt=mat('asphalt', 'asphalt', rough=.9), sheet=mat('sheet', 'sheet', rough=.55),
             steel=pmat('steel', (.3, .31, .33), .5), red=pmat('red', (.6, .14, .1), .7),
             blue=pmat('blue', (.14, .3, .55), .6), white=pmat('white', (.92, .91, .86), .7),
             lamp=emit_mat('lamp', (1.0, .85, .5), 12.0), dark=pmat('dark', (.05, .05, .06), .9),
             foam=pmat('foam', (.6, .65, .66), .5), water=pmat('water', (.03, .08, .11), .1), canvas=pmat('canvas', (.4, .33, .22), .9), brass=pmat('brass', (.75, .6, .3), .35), rope=pmat('rope', (.55, .45, .3), .9),
             sand=pmat('sand', (.72, .62, .42), .95))
    return m

def begin(name):
    reset(); MATS.clear()
    return misc_mats(), Mesh(name)

def chimney(M, m, x, y, z_base, z_top, s=.07):
    box(M, (x, y, (z_base + z_top) / 2), (s, s, z_top - z_base), m['stone'], bevel=.004)
    box(M, (x, y, z_top + .012), (s + .025, s + .025, .024), m['stone_d'], bevel=.006)

def barrel(M, m, x, y, z=0.0, r=.035, h=.08):
    lathe(M, [(r * .8, z), (r, z + h * .5), (r * .8, z + h)], m['wood'], seg=8, cx=x, cy=y)
    disk(M, x, y, r * .8, z, 8, m['wood'])
    for zz in (z + h * .2, z + h * .8):
        ring_solid(M, x, y, r * .9, r * 1.04, zz - .004, zz + .004, 8, m['steel'], m['steel'])

def crate(M, m, x, y, z, s=.07, rot=0.0):
    box(M, (x, y, z + s / 2), (s, s, s), m['wood'], bevel=.004, rot=rot)

def fence(M, m, segments, h=.13):
    """picket-style yard fence: posts every ~.06 along each polyline segment, two rails"""
    for (x0, y0), (x1, y1) in segments:
        L = math.hypot(x1 - x0, y1 - y0); n = max(1, int(L / .06))
        for k in range(n + 1):
            t = k / n
            cyl(M, (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0), .008, h, m['wood'], 6)
        for z in (h * .45, h * .85):
            tube(M, (x0, y0, z), (x1, y1, z), .007, m['wood'], 6)

def sock(M, x0, y0, z0, L, r0, r1, m, seg=8):
    """open cone (windsock) from (x0, y0, z0) along +x, radius r0 at the mount and r1 at the mouth"""
    bm = M.bm
    rings = []
    for k in range(3):
        t = k / 2
        r = r0 + (r1 - r0) * t
        rings.append([bm.verts.new((x0 + L * t, y0 + r * math.cos(2 * math.pi * i / seg), z0 + r * math.sin(2 * math.pi * i / seg)))
                      for i in range(seg)])
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            faces.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    tag(M, faces, m, 1.0)

def awning(M, x0, x1, yw, yo, zw, m, drop=.05):
    """sloped cloth awning from the wall line (yw, zw) out to (yo, zw - drop)"""
    bm = M.bm
    a = bm.verts.new((x0, yw, zw)); b = bm.verts.new((x1, yw, zw))
    c = bm.verts.new((x1, yo, zw - drop)); d = bm.verts.new((x0, yo, zw - drop))
    a2 = bm.verts.new(a.co); b2 = bm.verts.new(b.co); c2 = bm.verts.new(c.co); d2 = bm.verts.new(d.co)
    top = bm.faces.new([a, b, c, d]); bot = bm.faces.new([d2, c2, b2, a2])
    tag(M, [top, bot], m, 1.0)

def rad_of(prof, z):
    """radius of a lathe profile at height z (linear between the points)"""
    for (r0, z0), (r1, z1) in zip(prof[:-1], prof[1:]):
        if z0 <= z <= z1:
            t = (z - z0) / (z1 - z0) if z1 > z0 else 0
            return r0 + (r1 - r0) * t
    return prof[-1][0]

def roof_surface(z_base, half_span, h, offset):
    """height of a gable roof surface at a distance offset from the ridge line"""
    return z_base + h * max(0.0, 1 - abs(offset) / half_span)

# ------------------------------------------------------------------ housing
def build_housing_1():
    """tier 1: small one-storey timber cottage with a red roof, chimney and a picket yard"""
    m, M = begin('housing_1')
    cx, cy, w, d = 0.0, 0.0, .40, .32
    box(M, (0, -.02, .003), (.74, .6, .006), m['cobble'], bevel=.002, uvscale=2.0)      # yard patch
    box(M, (cx, cy, .02), (w + .03, d + .03, .04), m['stone'], bevel=.006)             # plinth
    wz, wh = .04, .2
    box(M, (cx, cy, wz + wh / 2), (w, d, wh), m['timber'], bevel=.004, uvscale=1.8)    # walls
    prism_roof(M, cx, cy, wz + wh, w, d, .17, .035, m['roof_red'], m['timber'], ridge_x=True, uvscale=1.6)
    xc, yc = w * .25, d * .12
    chimney(M, m, cx + xc, cy + yc, wz, roof_surface(wz + wh, d / 2 + .035, .17, yc) + .1)
    door(M, cx - .08, cy - d / 2, wz, '-y', .07, .14, m['wood'], m['stone_d'])
    window(M, cx + .1, cy - d / 2, wz + .05, '-y', .06, .065, m['stone_d'], m['glass'], m['wood'])
    window(M, cx + w / 2, cy + .03, wz + .06, '+x', .06, .065, m['stone_d'], m['glass'], m['wood'])
    window(M, cx - w / 2, cy + .03, wz + .06, '-x', .06, .065, m['stone_d'], m['glass'], m['wood'])
    # yard: picket fence with a gate in front, the door side
    fy = cy - d / 2 - .1
    fence(M, m, [((-.36, fy), (-.05, fy)), ((.05, fy), (.36, fy)), ((-.36, fy), (-.36, .2)), ((.36, fy), (.36, .2))])
    barrel(M, m, -.27, -.2)
    for k, (x, z) in enumerate(((.2, .02), (.2, .045), (.245, .02))):
        tube(M, (x, .16, z), (x + .04, .16, z), .014, m['wood'], 6)                  # firewood stack
    ob = M.finish(); export(ob, 'housing_1')

def build_housing_2():
    """tier 2: two-storey town house, stone ground floor, timber jetty, gable to the street"""
    m, M = begin('housing_2')
    w, d = .44, .34
    box(M, (0, -.05, .003), (.72, .56, .006), m['cobble'], bevel=.002, uvscale=2.0)    # street paving
    box(M, (0, 0, .02), (w + .04, d + .04, .04), m['stone_d'], bevel=.006)             # plinth
    box(M, (0, 0, .12), (w, d, .16), m['stone'], bevel=.006)                           # stone ground floor
    box(M, (0, 0, .285), (w + .03, d + .03, .17), m['timber'], bevel=.004, uvscale=1.8) # timber upper floor
    box(M, (0, 0, .2), (w + .05, d + .05, .02), m['wood'], bevel=.003)                 # jetty beam
    prism_roof(M, 0, 0, .37, w, d, .2, .03, m['roof_slate'], m['timber'], ridge_x=False, uvscale=1.6)
    yf = -(d / 2 + .03)
    window(M, 0, yf, .42, '-y', .06, .07, m['stone_d'], m['glass'], m['wood'])        # gable window
    door(M, -.1, -d / 2, .04, '-y', .08, .15, m['wood'], m['stone_d'])
    window(M, .1, -d / 2, .06, '-y', .12, .1, m['stone_d'], m['glass'], m['wood'])   # shop window
    awning(M, .03, .17, -d / 2, -d / 2 - .09, .19, m['canvas'], drop=.06)             # canvas awning
    for x in (-.1, .12):
        window(M, x, -(d / 2 + .01), .26, '-y', .06, .07, m['stone_d'], m['glass'], m['wood'])
    for x in (-.1, .12):
        box(M, (x, -(d / 2 + .03), .22), (.08, .03, .018), m['wood'], bevel=.002)     # flower box
    chimney(M, m, .14, .06, .04, roof_surface(.37, w / 2 + .03, .2, .14 - 0) + .12)
    fy = -d / 2 - .12
    fence(M, m, [((-.3, fy), (-.06, fy)), ((.06, fy), (.3, fy))], h=.1)
    crate(M, m, .3, -.14, 0, .06)
    crate(M, m, .3, -.14 - .07, 0, .06, rot=.25)
    ob = M.finish(); export(ob, 'housing_2')

def build_housing_3():
    """tier 3: merchant house, stone base, timber upper floor, a corner tower with a hip cap and a flag"""
    m, M = begin('housing_3')
    w, d = .5, .4
    box(M, (0, 0, .003), (.86, .8, .006), m['cobble'], bevel=.002, uvscale=2.0)        # yard paving
    box(M, (0, 0, .02), (w + .04, d + .04, .04), m['stone_d'], bevel=.006)             # plinth
    box(M, (0, 0, .13), (w, d, .18), m['stone'], bevel=.006)                           # ground floor
    box(M, (0, 0, .3), (w + .03, d + .03, .16), m['timber'], bevel=.004, uvscale=1.8)  # upper floor
    box(M, (0, 0, .22), (w + .05, d + .05, .02), m['wood'], bevel=.003)                # jetty beam
    prism_roof(M, 0, 0, .38, w, d, .22, .035, m['roof_red'], m['timber'], ridge_x=False, uvscale=1.6)
    # corner tower, front right
    tx, ty = .2, -.14
    box(M, (tx, ty, .32), (.16, .16, .6), m['stone'], bevel=.006)
    box(M, (tx, ty, .3), (.17, .17, .03), m['stone_d'], bevel=.005)                    # string course
    box(M, (tx, ty, .62), (.18, .18, .04), m['stone_d'], bevel=.006)                   # corbel
    hip_roof(M, tx, ty, .64, .16, .16, .14, .03, m['roof_slate'], uvscale=1.5)
    window(M, tx, ty - .08, .3, '-y', .05, .08, m['stone_d'], m['glass'], m['wood'])
    window(M, tx + .08, ty, .42, '+x', .05, .08, m['stone_d'], m['glass'], m['wood'])
    # front of the house
    door(M, -.04, -d / 2, .04, '-y', .09, .16, m['wood'], m['stone_d'])
    window(M, -.17, -d / 2, .07, '-y', .14, .09, m['stone_d'], m['glass'], m['wood'])
    awning(M, -.25, -.08, -d / 2, -d / 2 - .1, .2, m['canvas'], drop=.06)             # canvas awning
    for x in (-.15, .05):
        window(M, x, -(d / 2 + .015), .27, '-y', .06, .08, m['stone_d'], m['glass'], m['wood'])
    chimney(M, m, -.14, .08, .04, roof_surface(.38, w / 2 + .035, .22, -.14) + .12)
    fy = -d / 2 - .14
    segs = [((-.43, fy), (-.27, fy)), ((-.23, fy), (.06, fy))]   # low front wall with the gate gap
    for (x0, y0), (x1, y1) in segs:
        box(M, ((x0 + x1) / 2, (y0 + y1) / 2, .025), (abs(x1 - x0), .03, .05), m['stone_d'], bevel=.004)
    barrel(M, m, -.38, -.2)
    crate(M, m, -.38, .18, 0, .08)
    crate(M, m, -.38, .26, 0, .07, rot=.3)
    ob = M.finish(); export(ob, 'housing_3')

# ------------------------------------------------------------------ harbour
def build_harbour():
    """stone quay on the land side (y >= 0), wooden pier running toward blender -y (game +z),
    crane, warehouse, crates and barrels, mooring posts"""
    m, M = begin('harbour')
    box(M, (0, .2, .015), (.84, .42, .03), m['stone'], bevel=.006, uvscale=1.0)        # quay, land at y 0..0.41
    box(M, (0, .2, .0), (.86, .44, .02), m['stone_d'], bevel=.004)                     # quay foundation
    # pier: deck on posts, running into the water
    box(M, (0, -.2, .035), (.16, .42, .012), m['wood'], bevel=.003, uvscale=1.0)
    for yy in (-.05, -.15, -.25, -.35):
        for xx in (-.06, .06):
            cyl(M, (xx, yy, -.04), .01, .08, m['wood'], 6)
    # mooring posts on the quay and the pier end
    for (xx, yy) in ((-.33, .03), (.33, .03), (-.33, .38), (.33, .38), (-.1, -.38), (.1, -.38)):
        cyl(M, (xx, yy, .03), .018, .07, m['stone_d'], 8)
    # crane on the right, with a mast, a boom over the pier root and a hook
    box(M, (.3, .3, .05), (.12, .12, .04), m['stone_d'], bevel=.004)
    box(M, (.3, .3, .24), (.04, .04, .42), m['steel'], bevel=.002)
    box(M, (.3, .12, .43), (.04, .36, .03), m['steel'], bevel=.002)                    # boom
    tube(M, (.3, .0, .42), (.3, .0, .22), .004, m['rope'], 5)                          # hook cable
    box(M, (.3, .0, .2), (.03, .03, .03), m['steel'], bevel=.002)
    box(M, (.22, .08, .06), (.06, .06, .06), m['wood'], bevel=.004)                    # crate under the hook
    # warehouse at the back left, timber walls, red roof, owner cloth awning over the door
    wx, wy = -.22, .27
    box(M, (wx, wy, .03 + .085), (.34, .24, .17), m['wood'], bevel=.004, uvscale=1.0)
    prism_roof(M, wx, wy, .2, .34, .24, .12, .04, m['roof_red'], m['wood'], ridge_x=True, uvscale=1.5)
    door(M, wx, wy - .12, .03, '-y', .12, .12, m['wood'], m['stone_d'])
    awning(M, wx - .08, wx + .08, wy - .12, wy - .19, .18, m['canvas'], drop=.05)
    window(M, wx + .1, wy - .12, .12, '-y', .05, .05, m['stone_d'], m['glass'], m['wood'])
    # cargo on the quay: crates and barrels
    crate(M, m, -.27, .06, .03, .07)
    crate(M, m, -.2, .06, .03, .06, rot=.3)
    crate(M, m, -.27, .06, .1, .06, rot=.1)
    barrel(M, m, -.34, .12, .03, .03, .07)
    barrel(M, m, -.3, .15, .03, .03, .07)
    barrel(M, m, .14, .2, .03, .03, .07)
    ob = M.finish(); export(ob, 'harbour')

# ------------------------------------------------------------------ lighthouse
def build_lighthouse():
    """stone tower tapering up, a gallery with a rail, a lamp room with an emissive lamp, a cap,
    and a keeper's house as the base building"""
    m, M = begin('lighthouse')
    tx, ty = .04, .04
    plinth = [(.19, 0), (.2, .06), (.19, .1)]
    lathe(M, plinth, m['stone_d'], seg=14, cx=tx, cy=ty)
    shaft = [(.165, .1), (.15, .45), (.13, .75), (.12, .92)]
    lathe(M, shaft, m['stone'], seg=14, cx=tx, cy=ty, cap_top=False)
    for z0, z1, mm in ((.5, .56, m['red']), (.8, .84, m['stone_d'])):
        zc = (z0 + z1) / 2; r = rad_of(shaft, zc)
        ring_solid(M, tx, ty, r - .012, r + .005, z0, z1, 14, mm, mm)
    door(M, tx, ty - rad_of(shaft, .1) + .0, .1, '-y', .08, .15, m['wood'], m['stone_d'])
    for z in (.3, .62):
        box(M, (tx, ty - rad_of(shaft, z) - .002, z), (.03, .01, .12), m['dark'], bevel=.002)
        box(M, (tx + rad_of(shaft, z) + .002, ty, z), (.01, .03, .12), m['dark'], bevel=.002)
    # gallery with an iron rail
    ring_solid(M, tx, ty, .1, .16, .92, .95, 16, m['stone_d'], m['stone_d'])
    gr = .15; pts = []
    for i in range(16):
        a = 2 * math.pi * i / 16
        p = (tx + gr * math.cos(a), ty + gr * math.sin(a))
        pts.append(p)
        cyl(M, (p[0], p[1], .95), .007, .08, m['steel'], 6)
    for i in range(16):
        p0 = pts[i]; p1 = pts[(i + 1) % 16]
        tube(M, (p0[0], p0[1], 1.03), (p1[0], p1[1], 1.03), .006, m['steel'], 6)
    # lamp room: iron mullions, emissive lamp core, cap
    for i in range(8):
        a = 2 * math.pi * i / 8
        cyl(M, (tx + .1 * math.cos(a), ty + .1 * math.sin(a), .95), .008, .17, m['steel'], 6)
    ring_solid(M, tx, ty, .1, .112, .95, .96, 8, m['steel'], m['steel'])
    cyl(M, (tx, ty, .95), .08, .17, m['lamp'], 12)
    ring_solid(M, tx, ty, .1, .125, 1.12, 1.13, 16, m['stone_d'], m['stone_d'])
    lathe(M, [(.12, 1.13), (.07, 1.21), (.012, 1.29)], m['roof_slate'], seg=12, cx=tx, cy=ty)
    cyl(M, (tx, ty, 1.29), .012, .08, m['brass'], 6)
    # keeper's house: base building, front left of the tower
    hx, hy = -.26, -.2
    box(M, (hx, hy, .02), (.27, .23, .04), m['stone_d'], bevel=.005)
    box(M, (hx, hy, .04 + .13), (.25, .21, .26), m['stone'], bevel=.005)
    prism_roof(M, hx, hy, .30, .25, .21, .14, .03, m['roof_red'], m['stone'], ridge_x=True, uvscale=1.5)
    door(M, hx, hy - .105, .04, '-y', .06, .13, m['wood'], m['stone_d'])
    window(M, hx - .125, hy, .16, '-x', .05, .06, m['stone_d'], m['glass'], m['wood'])
    window(M, hx + .05, hy - .105, .16, '-y', .05, .06, m['stone_d'], m['glass'], m['wood'])
    ob = M.finish(); export(ob, 'lighthouse')

# ------------------------------------------------------------------ dam
def build_dam():
    """a stone gravity dam: the raised water behind it (+y), three sluice openings and the overflow running down in
    front (-y, the side the game looks at)"""
    m, M = begin('dam')
    # water behind the wall, high up, held between two abutments
    box(M, (0, .22, .11), (.9, .3, .22), m['water'], bevel=0)
    for sx in (-1, 1):
        box(M, (sx * .43, .06, .15), (.09, .22, .3), m['stone_d'], bevel=.008)
        box(M, (sx * .43, .06, .31), (.11, .24, .025), m['stone'], bevel=.004)
        box(M, (sx * .45, .28, .12), (.05, .26, .24), m['stone_d'], bevel=.008)
    # the wall: a battered stone face in courses, the crest with a parapet
    for z0, z1, y in ((0, .08, -.085), (.08, .17, -.06), (.17, .25, -.035)):
        for x0, x1 in ((-.39, -.13), (.13, .39)):
            box(M, ((x0 + x1) / 2, (y + .08) / 2, (z0 + z1) / 2), (x1 - x0, .08 - y, z1 - z0), m['stone'], bevel=.004)
    box(M, (0, .03, .095), (.26, .1, .19), m['stone_d'], bevel=.004)                  # spillway block
    for x in (-.135, -.045, .045, .135):                                             # piers on the crest
        box(M, (x, .025, .235), (.025, .13, .09), m['stone'], bevel=.004)
    for x0, x1 in ((-.39, -.13), (.13, .39)):
        box(M, ((x0 + x1) / 2, .02, .275), (x1 - x0, .13, .05), m['stone_d'], bevel=.004)
        box(M, ((x0 + x1) / 2, -.035, .312), (x1 - x0, .025, .025), m['stone'], bevel=.003)
    box(M, (0, .04, .29), (.3, .075, .018), m['wood'], bevel=.002)                    # walkway over the gates
    for x in (-.09, 0, .09):                                                         # gates, partly open
        box(M, (x, .045, .235), (.062, .014, .055), m['wood'], bevel=.002)
        tube(M, (x, .045, .26), (x, .045, .325), .006, m['steel'], 5)
    # overflow: water down the face and foam in the tailrace
    for x in (-.09, 0, .09):
        panel_q = [(x - .028, -.02, .19), (x + .028, -.02, .19), (x + .032, -.13, .022), (x - .032, -.13, .022)]
        bm = M.bm
        f = bm.faces.new([bm.verts.new(p) for p in panel_q])
        f.material_index = M.mi(m['foam'])
    box(M, (0, -.22, .008), (.9, .18, .016), m['water'], bevel=0)                     # tailwater
    for x in (-.09, 0, .09):
        box(M, (x, -.15, .02), (.075, .045, .012), m['foam'], bevel=.004)
    for x in (-.135, .135):                                                          # training walls of the overflow
        box(M, (x, -.085, .035), (.024, .14, .07), m['stone_d'], bevel=.004)
    ob = M.finish(); export(ob, 'dam')

# ------------------------------------------------------------------ airfield
def build_airfield():
    """runway strip with markings, hangar at the back, control tower, windsock and fuel drums"""
    m, M = begin('airfield')
    ry = -.1
    box(M, (0, ry, .004), (.9, .2, .008), m['asphalt'], bevel=.002, uvscale=1.0)      # runway
    for k in range(-4, 5):                                                             # centre dashes
        box(M, (k * .1, ry, .0095), (.05, .012, .002), m['white'], bevel=.0005)
    for xe in (-.41, .41):                                                             # thresholds
        for k in (-.06, -.02, .02, .06):
            box(M, (xe, ry + k, .0095), (.018, .02, .002), m['white'], bevel=.0005)
    # hangar: sheet metal shed with a gabled roof, doors on the front
    hx, hy = -.2, .26
    box(M, (hx, hy, .03 + .06), (.3, .18, .12), m['sheet'], bevel=.004)
    prism_roof(M, hx, hy, .21, .3, .18, .07, .02, m['sheet'], m['sheet'], ridge_x=True, uvscale=1.0)
    box(M, (hx, hy - .092, .08), (.22, .01, .1), m['dark'], bevel=.002)               # hangar doors
    # control tower, right side
    cx, cy = .3, .22
    cyl(M, (cx, cy, 0), .035, .34, m['stone'], 12)
    box(M, (cx, cy, .36), (.1, .1, .07), m['glass'], bevel=.004)                       # cab
    for sx in (-.05, .05):
        for sy in (-.05, .05):
            box(M, (cx + sx, cy + sy, .36), (.008, .008, .07), m['steel'], bevel=.001)
    box(M, (cx, cy, .4), (.13, .13, .02), m['roof_slate'], bevel=.004)
    lathe(M, [(.075, .4), (.04, .43), (.01, .45)], m['roof_slate'], seg=8, cx=cx, cy=cy)
    # windsock on a pole, owner cloth
    wx, wy = .2, -.3
    cyl(M, (wx, wy, 0), .008, .3, m['steel'], 6)
    sock(M, wx, wy, .29, .11, .008, .022, m['cloth'], seg=8)                             # cone pointing along +x
    # fuel drums, blue and red, in a small row
    for k, (x, y, mm) in enumerate(((-.36, -.3, m['blue']), (-.3, -.3, m['red']), (-.36, -.36, m['red']))):
        cyl(M, (x, y, 0), .025, .06, mm, 10)
        cyl(M, (x, y, .06), .024, .004, m['dark'], 10)
    ob = M.finish(); export(ob, 'airfield')

# ------------------------------------------------------------------ main
def main():
    make_textures()
    make_misc_textures()
    for fn in (build_housing_1, build_housing_2, build_housing_3, build_harbour,
               build_lighthouse, build_dam, build_airfield):
        fn()
    print('done')

if __name__ == '__main__':
    main()
