"""Draft models for the aircraft (package C9): scoutPlane, fighter, bomber, transportPlane, patrolBomber,
paratrooper. Run: python3 build_air.py -- <out dir>

Units: 1 = one map tile. The nose points to -y in Blender, which the glTF export turns into +z.
The wings span x. The aircraft centreline flies at H above the model origin (the ground point below it).
Propellers are separate nodes: the first one is named 'propeller' (origin at the hub), further engines
'propeller_2', 'propeller_3', ... so the game can spin them. The owner colour lives in the material
named 'owner_cloth' (roundels, tail bands, the parachute). Shared helpers come from modelkit.py; the
lofting, wing, fin and propeller helpers are below."""
import math
from modelkit import *
from mathutils import Vector

H = 0.4          # flying height of the centreline above the origin
SEG = 14         # segments around a fuselage ring
ALL_OBJS = []


# ------------------------------------------------------------------ textures
def tex_metal(name, base, seed):
    """riveted skin: panel seams (3 per texture), rivets on a 24 x 24 grid"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    f = fbm(R, seed, 6, 4)
    px = (xs * 3) % 1; py = (ys * 3) % 1
    seam = (np.minimum(px, 1 - px) < .004) | (np.minimum(py, 1 - py) < .004)
    rx = (xs * 24) % 1 - .5; ry = (ys * 24) % 1 - .5
    rivet = np.hypot(rx, ry) < .16
    img = col(base)[None, None] * (.93 + .1 * f)[..., None]
    img = img * np.where(seam, .7, 1.0)[..., None]
    img = img * np.where(rivet, 1.06, 1.0)[..., None]
    img = img * (.98 + .04 * noise(R, 64, seed + 3))[..., None]
    h = .5 + .5 * rivet - .6 * seam + .05 * f
    save(name, np.clip(img, 0, 1), h, 0.02)

def tex_camo(name, seed=71):
    """four-colour blotch camouflage"""
    a = fbm(R, seed, 4, 5); b = fbm(R, seed + 7, 9, 4)
    palette = np.array([col(c) for c in (0x5C6B3B, 0x7A5F3A, 0x3E4A2C, 0x9C8A62)], np.float32)
    k = np.zeros((R, R), int)
    k[b > .56] = 1; k[a < .42] = 2; k[(a > .6) & (b < .45)] = 3
    img = palette[k] * (.9 + .15 * fbm(R, seed + 2, 30, 2))[..., None]
    save(name, np.clip(img, 0, 1), .5 + .2 * b, 0.3)

def tex_canvas(name, base, seed=81):
    """doped fabric with a fine weave"""
    ys, xs = np.mgrid[0:R, 0:R].astype(np.float32) / R
    w = np.sin(2 * np.pi * xs * 40) * np.sin(2 * np.pi * ys * 40)
    f = fbm(R, seed, 10, 4)
    img = col(base)[None, None] * ((.9 + .08 * w) * (.92 + .14 * f))[..., None]
    h = .5 + .25 * np.sin(2 * np.pi * xs * 40) + .25 * np.sin(2 * np.pi * ys * 40)
    save(name, np.clip(img, 0, 1), h, 0.01)

def make_air_textures():
    tex_metal('metal_grey', 0xB9BFC3, 91)
    tex_metal('metal_olive', 0x8A8C6A, 95)
    tex_metal('metal_white', 0xE3E6E8, 99)
    tex_camo('camo')
    tex_canvas('canvas', 0xC9B98E)


# ------------------------------------------------------------------ geometry helpers
def _foil(n=7):
    """NACA 0012 half outline, chord fraction x and thickness v (max v = 1), upper then lower side"""
    def shape(x):
        return (0.2969 * math.sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ** 3 - 0.1015 * x ** 4) / 0.1
    xs = [(1 - math.cos(math.pi * i / n)) / 2 for i in range(n + 1)]
    up = [(x, shape(x)) for x in xs]
    lo = [(x, -shape(x)) for x in reversed(xs)][:-1]
    return up + lo
FOIL = _foil()

def circle(c, a, b, n=SEG):
    c = Vector(c); a = Vector(a); b = Vector(b)
    return [c + a * math.cos(2 * math.pi * i / n) + b * math.sin(2 * math.pi * i / n) for i in range(n)]

def foil_ring(origin, cv, tv):
    o = Vector(origin); c = Vector(cv); t = Vector(tv)
    return [o + c * x + t * v for (x, v) in FOIL]

def loft(M, rings, m, uv=1.0, cap_first=True, cap_last=True):
    """surface through a list of closed rings (same point count), with optional end caps"""
    bm = M.bm
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rings[0]); faces = []
    for a, b in zip(vs[:-1], vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new([a[i], a[j], b[j], b[i]]))
    if cap_first: faces.append(bm.faces.new(vs[0]))
    if cap_last: faces.append(bm.faces.new(vs[-1][::-1]))
    tag(M, faces, m, uv)

def fuselage(M, m, st, uv=1.0, n=SEG):
    """body of revolution-like loft along y: stations (y, cx, cz, rx, rz)"""
    loft(M, [circle((cx, y, cz), (rx, 0, 0), (0, 0, rz), n) for (y, cx, cz, rx, rz) in st], m, uv)

def column(M, m, st, uv=1.0, n=SEG):
    """loft along z: stations (z, rx, ry), centred on the vertical axis"""
    loft(M, [circle((0, 0, z), (rx, 0, 0), (0, ry, 0), n) for (z, rx, ry) in st], m, uv)

def nacelle(M, m, x, z, y0, y1, r):
    fuselage(M, m, [(y0, x, z, .7 * r, .7 * r), (y0 + .025, x, z, r, r), (y1 - .025, x, z, r, r), (y1, x, z, .8 * r, .8 * r)])

def wing(M, m, half, cr, ct, le0, sweep, z0, dih, tm=1.0, ns=7, uv=1.0):
    """tapered wing from x = -half to +half: leading edge at le0 (+ sweep towards the tips),
    chord cr at the root to ct at the tip, dihedral dih per unit of span, thickness scale tm"""
    rings = []
    for k in range(ns):
        s = -1 + 2 * k / (ns - 1); x = s * half; ax = abs(s)
        c = cr + (ct - cr) * ax
        rings.append(foil_ring((x, le0 + sweep * ax, z0 + dih * abs(x)), (0, c, 0), (0, 0, .06 * c * tm)))
    loft(M, rings, m, uv)

def fin(M, m, pts, half=.006, uv=1.0):
    """vertical fin: stations (z, leading edge y, chord) from the root upwards"""
    loft(M, [foil_ring((0, le, z), (0, c, 0), (half, 0, 0)) for (z, le, c) in pts], m, uv)

def tube(M, p0, p1, r, m, n=8, uv=1.0):
    """straight round bar from p0 to p1 with end caps"""
    p0 = Vector(p0); p1 = Vector(p1); d = (p1 - p0).normalized()
    ref = Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))
    a = d.cross(ref).normalized() * r; b = d.cross(a).normalized() * r
    loft(M, [circle(p0, a, b, n), circle(p1, a, b, n)], m, uv)

def slab(M, c, a, b, r, t, m):
    """thin round plate of radius r centred at c in the plane (a, b), thickness 2t"""
    n = a.cross(b).normalized()
    loft(M, [circle(Vector(c) - n * t, a * r, b * r, 18), circle(Vector(c) + n * t, a * r, b * r, 18)], m, 1.0)

def roundel(M, mats_, c, a, b, r):
    """roundel: white ring disc with the owner colour in the centre (a, b unit vectors in the surface plane)"""
    n = a.cross(b).normalized()
    slab(M, c, a, b, r, .0008, mats_['white'])
    slab(M, Vector(c) + n * .0018, a, b, r * .6, .0008, mats_['owner'])

def blade(M, m, ang, R, wr, wt, hub=.012):
    d = Vector((math.sin(ang), 0, math.cos(ang))); c = Vector((math.cos(ang), 0, -math.sin(ang)))
    rings = []
    for s in (0.0, .35, 1.0):
        r = hub + (R - hub) * s; w = wr + (wt - wr) * s
        rings.append(circle(d * r, c * (w / 2), (0, .003, 0), 8))
    loft(M, rings, m, 1.0)

def done(M):
    ob = M.finish()
    for p in ob.data.polygons: p.use_smooth = True
    return ob

def prop(name, hub, nb, R, wr, wt, m, phase=0.0):
    """propeller: a thin flat disc (the spinning blur), blades and spinner; origin at the hub"""
    M = Mesh(name)
    loft(M, [circle((0, -.002, 0), (R, 0, 0), (0, 0, R), 20), circle((0, .002, 0), (R, 0, 0), (0, 0, R), 20)], m['disc'], 1.0)
    for k in range(nb):
        blade(M, m['prop'], phase + 2 * math.pi * k / nb, R, wr, wt)
    loft(M, [circle((0, y, 0), (r, 0, 0), (0, 0, r), 10) for (y, r) in
             ((.012, .02), (0, .022), (-.02, .016), (-.035, .008), (-.042, .002))], m['engine'], 1.0)
    ob = done(M); ob.location = Vector(hub)
    return ob


# ------------------------------------------------------------------ materials
def begin():
    reset(); MATS.clear()

def mats():
    m = {}
    m['owner'] = mat('owner_cloth', None, (.18, .42, .9), .6)
    m['white'] = mat('paint_white', None, (.9, .9, .88), .5)
    m['glass'] = mat('glass', None, (.10, .15, .2), .12)
    m['engine'] = mat('engine_dark', None, (.16, .16, .17), .5)
    m['steel'] = mat('steel', None, (.38, .39, .41), .4)
    m['rubber'] = mat('rubber', None, (.05, .05, .05), .9)
    m['prop'] = mat('prop_black', None, (.07, .07, .07), .5)
    m['disc'] = mat('prop_disc', None, (.45, .45, .42), .5)
    m['cord'] = mat('cord', None, (.75, .72, .6), .9)
    m['suit'] = mat('suit_olive', None, (.22, .26, .16), .9)
    m['canvas'] = mat('canvas', 'canvas', rough=.9)
    m['camo'] = mat('camo', 'camo', rough=.8)
    m['metal'] = mat('metal_grey', 'metal_grey', rough=.4)
    m['olive'] = mat('metal_olive', 'metal_olive', rough=.5)
    m['white_metal'] = mat('metal_white', 'metal_white', rough=.4)
    return m


# ------------------------------------------------------------------ scout plane (fixed gear biplane)
def build_scout():
    begin(); m = mats(); M = Mesh('scout_plane')
    fuselage(M, m['canvas'], [(-.30, 0, H, .012, .012), (-.28, 0, H, .026, .026), (-.20, 0, H, .030, .030),
                              (-.05, 0, H, .030, .032), (.08, 0, H, .024, .026), (.20, 0, H, .012, .014),
                              (.28, 0, H, .005, .006)], uv=1.5)
    fuselage(M, m['glass'], [(-.10, 0, H + .024, .018, .016), (-.05, 0, H + .032, .024, .02),
                             (0, 0, H + .03, .024, .018), (.04, 0, H + .02, .014, .01)])
    wing(M, m['canvas'], .33, .10, .09, -.04, 0, H + .055, 0, tm=.6, uv=1.5)     # upper wing
    wing(M, m['canvas'], .27, .09, .08, -.02, 0, H - .04, 0, tm=.6, uv=1.5)      # lower wing
    for x in (-.2, .2):
        tube(M, (x, -.03, H - .035), (x, -.03, H + .05), .004, m['steel'], 6)  # interplane struts
    wing(M, m['canvas'], .11, .06, .05, .19, 0, H + .01, 0, tm=.6, uv=1.5)       # tailplane
    fin(M, m['canvas'], [(H + .02, .19, .07), (H + .10, .23, .05), (H + .15, .25, .025)])
    fin(M, m['owner'], [(H + .09, .225, .052), (H + .15, .25, .025)], half=.0075)
    for x in (-.06, .06):                                                      # fixed tailwheel-less gear
        tube(M, (x, 0, H - .03), (x * 1.25, 0, H - .22), .005, m['steel'], 6)
        tube(M, (x * 1.25 - .012, 0, H - .22), (x * 1.25 + .012, 0, H - .22), .035, m['rubber'], 12)
    for x in (-.17, .17):
        roundel(M, m, Vector((x, .01, H + .063)), Vector((1, 0, 0)), Vector((0, 1, 0)), .03)
    objs = [done(M), prop('propeller', (0, -.31, H), 2, .10, .018, .012, m)]
    return objs


# ------------------------------------------------------------------ fighter (single-engine, bubble canopy)
def build_fighter():
    begin(); m = mats(); M = Mesh('fighter')
    fuselage(M, m['camo'], [(-.33, 0, H, .012, .012), (-.30, 0, H, .026, .026), (-.24, 0, H, .030, .032),
                            (-.14, 0, H, .032, .034), (-.04, 0, H, .030, .032), (.06, 0, H, .024, .026),
                            (.18, 0, H, .014, .016), (.27, 0, H, .008, .010), (.31, 0, H, .003, .004)], uv=1.5)
    fuselage(M, m['glass'], [(-.10, 0, H + .014, .016, .012), (-.07, 0, H + .03, .026, .024),
                             (-.02, 0, H + .034, .026, .026), (.02, 0, H + .03, .022, .02), (.05, 0, H + .02, .012, .012)])
    wing(M, m['camo'], .33, .13, .06, -.05, .06, H - .02, .10, uv=1.5)
    wing(M, m['camo'], .14, .07, .04, .20, .03, H + .01, .25, tm=.8, uv=1.5)    # tailplane
    fin(M, m['camo'], [(H + .01, .20, .09), (H + .10, .25, .05), (H + .13, .265, .03)])
    fin(M, m['owner'], [(H + .07, .23, .07), (H + .13, .265, .03)], half=.0075)  # tail band
    for x in (-.15, .15):                                                       # retracted gear bulges
        tube(M, (x, 0, H - .02), (x, 0, H - .05), .012, m['steel'], 8)
    for x in (-.2, .2):
        roundel(M, m, Vector((x, .03, H + .008)), Vector((1, 0, 0)), Vector((0, 1, 0)), .03)
    objs = [done(M), prop('propeller', (0, -.345, H), 3, .105, .02, .012, m)]
    return objs


# ------------------------------------------------------------------ bomber (four engines)
def build_bomber():
    begin(); m = mats(); M = Mesh('bomber')
    fuselage(M, m['metal'], [(-.22, 0, H, .042, .042), (-.15, 0, H, .042, .042), (0, 0, H, .04, .04),
                             (.12, 0, H, .034, .035), (.22, 0, H, .022, .024), (.30, 0, H, .010, .012),
                             (.33, 0, H + .01, .004, .006)], uv=3)
    fuselage(M, m['glass'], [(-.33, 0, H, .01, .01), (-.31, 0, H, .03, .03), (-.28, 0, H, .038, .038),
                             (-.24, 0, H, .042, .042), (-.22, 0, H, .042, .042)])           # glazed nose
    fuselage(M, m['glass'], [(.17, 0, H + .035, .014, .012), (.20, 0, H + .04, .018, .016),
                             (.23, 0, H + .035, .012, .01)])                             # tail gunner blister
    tube(M, (0, .23, H + .03), (0, .36, H + .03), .005, m['steel'], 6)                 # tail gun
    wing(M, m['metal'], .35, .13, .07, -.03, .04, H + .02, .07, uv=3)
    wing(M, m['metal'], .15, .08, .05, .19, .02, H, .12, tm=.8, uv=3)                  # tailplane
    fin(M, m['metal'], [(H + .03, .20, .11), (H + .16, .27, .07), (H + .20, .29, .03)])
    fin(M, m['owner'], [(H + .13, .265, .07), (H + .17, .28, .05)], half=.0075)         # tail band
    for x in (-.24, -.11, .11, .24):
        nacelle(M, m['engine'], x, H - .01, -.11, 0, .02)
    box(M, (0, .05, H - .043), (.07, .14, .004), m['steel'], bevel=.002, uvscale=3)    # bomb bay doors
    for x in (-.2, .2):
        roundel(M, m, Vector((x, .039, H + .043)), Vector((1, 0, 0)), Vector((0, 1, 0)), .03)
    objs = [done(M)]
    for i, x in enumerate((-.24, -.11, .11, .24)):
        name = 'propeller' if i == 0 else f'propeller_{i + 1}'
        objs.append(prop(name, (x, -.125, H - .01), 4, .09, .02, .012, m))
    return objs


# ------------------------------------------------------------------ transport plane (high wing, twin engine, fixed gear)
def build_transport():
    begin(); m = mats(); M = Mesh('transport_plane')
    fuselage(M, m['olive'], [(-.30, 0, H, .02, .02), (-.27, 0, H, .05, .05), (-.18, 0, H, .058, .06),
                             (0, 0, H, .06, .06), (.15, 0, H, .058, .058), (.24, 0, H + .02, .04, .046),
                             (.30, 0, H + .05, .012, .02), (.33, 0, H + .06, .005, .008)], uv=3)
    for side in (-1, 1):
        for y in (-.22, -.18, -.14, -.10):                                            # cabin windows
            box(M, (side * .0605, y, H + .022), (.004, .022, .022), m['glass'], bevel=.002)
    box(M, (.061, .05, H - .005), (.004, .13, .11), m['steel'], bevel=.002, uvscale=3)  # cargo door
    wing(M, m['olive'], .35, .16, .10, -.06, .02, H + .055, .05, uv=3)
    wing(M, m['olive'], .13, .09, .06, .20, .02, H + .03, .10, tm=.8, uv=3)           # tailplane
    fin(M, m['olive'], [(H + .04, .24, .14), (H + .12, .29, .09), (H + .20, .31, .05)])
    fin(M, m['owner'], [(H + .12, .29, .09), (H + .18, .31, .055)], half=.0085)       # tail band
    for x in (-.2, .2):
        nacelle(M, m['engine'], x, H - .02, -.12, .02, .03)
        tube(M, (x, -.05, H + .06), (x, -.05, H + .005), .006, m['engine'], 6)           # pylon
    for x in (-.22, .22):
        roundel(M, m, Vector((x, .014, H + .075)), Vector((1, 0, 0)), Vector((0, 1, 0)), .032)
    # fixed tricycle gear
    tube(M, (0, -.22, H - .05), (0, -.22, H - .18), .008, m['steel'], 6)
    tube(M, (-.01, -.22, H - .18), (.01, -.22, H - .18), .025, m['rubber'], 12)
    for x in (-.14, .14):
        tube(M, (x, .02, H - .05), (x, .02, H - .2), .008, m['steel'], 6)
        tube(M, (x - .01, .02, H - .2), (x + .01, .02, H - .2), .035, m['rubber'], 12)
    objs = [done(M)]
    for i, x in enumerate((-.2, .2)):
        name = 'propeller' if i == 0 else f'propeller_{i + 1}'
        objs.append(prop(name, (x, -.125, H - .02), 4, .10, .02, .013, m))
    return objs


# ------------------------------------------------------------------ patrol bomber (mid wing, long glazed nose)
def build_patrol():
    begin(); m = mats(); M = Mesh('patrol_bomber')
    fuselage(M, m['white_metal'], [(-.18, 0, H, .038, .038), (0, 0, H, .04, .042), (.14, 0, H, .038, .04),
                                   (.24, 0, H, .024, .026), (.30, 0, H + .01, .010, .012), (.33, 0, H + .02, .004, .006)], uv=3)
    fuselage(M, m['glass'], [(-.33, 0, H, .01, .01), (-.30, 0, H, .026, .026), (-.25, 0, H, .035, .036),
                             (-.18, 0, H, .038, .038)])                                  # long glazed nose
    wing(M, m['white_metal'], .35, .14, .08, -.02, .05, H - .005, .08, uv=3)
    wing(M, m['white_metal'], .15, .08, .05, .20, .03, H + .02, .20, tm=.8, uv=3)      # tailplane
    fin(M, m['white_metal'], [(H + .03, .20, .10), (H + .16, .26, .06), (H + .19, .28, .03)])
    fin(M, m['owner'], [(H + .12, .23, .08), (H + .17, .27, .04)], half=.0075)        # tail band
    for x in (-.17, .17):
        nacelle(M, m['engine'], x, H - .03, -.14, 0, .03)
    box(M, (0, .05, H - .045), (.06, .12, .01), m['white_metal'], bevel=.003, uvscale=3)  # sonobuoy hatch
    for x in (-.2, .2):
        roundel(M, m, Vector((x, .06, H + .02)), Vector((1, 0, 0)), Vector((0, 1, 0)), .03)
    objs = [done(M)]
    for i, x in enumerate((-.17, .17)):
        name = 'propeller' if i == 0 else f'propeller_{i + 1}'
        objs.append(prop(name, (x, -.145, H - .03), 3, .09, .02, .012, m))
    return objs


# ------------------------------------------------------------------ paratrooper (figure under a round canopy)
def build_paratrooper():
    begin(); m = mats(); M = Mesh('paratrooper')
    zc = H + .13; R_c = .15; hc = .09
    prof = []                                                                          # (radius, height) from top to skirt
    for deg in (0, 18, 36, 54, 72, 90):
        p = math.radians(deg)
        prof.append((max(R_c * math.sin(p), .004), zc + hc * math.cos(p)))
    rings = [circle((0, 0, z), (r, 0, 0), (0, r, 0), 16) for r, z in prof]
    loft(M, rings, m['owner'], 1.0, cap_first=True, cap_last=False)                    # open round canopy
    inner = [circle((0, 0, z - .004), (.96 * r, 0, 0), (0, .96 * r, 0), 16) for r, z in prof]
    loft(M, inner[::-1], m['owner'], 1.0, cap_first=False, cap_last=False)            # inner side of the canopy
    for th in (0, 90, 180, 270):                                                       # risers
        a = math.radians(th)
        tube(M, (R_c * .95 * math.cos(a), R_c * .95 * math.sin(a), zc), (0, 0, H + .02), .002, m['cord'], 4)
    column(M, m['suit'], [(H + .02, .011, .008), (H, .015, .011), (H - .03, .012, .009), (H - .04, .009, .008)], uv=1)
    column(M, m['steel'], [(H + .028, .003, .003), (H + .032, .009, .009), (H + .04, .011, .011),
                           (H + .048, .009, .009), (H + .052, .003, .003)], uv=1)     # helmet and head
    for s in (-1, 1):
        tube(M, (s * .006, 0, H - .03), (s * .008, 0, H - .11), .006, m['suit'], 6)   # legs
        tube(M, (s * .008, -.004, H - .112), (s * .008, .008, H - .112), .005, m['rubber'], 6)  # boots
        tube(M, (s * .012, 0, H + .012), (s * .02, 0, H + .035), .0035, m['suit'], 6)  # arms to the risers
    box(M, (0, .012, H), (.018, .008, .03), m['engine'], bevel=.002)                  # pack
    return [done(M)]


# ------------------------------------------------------------------ main
def tri_count(objs):
    return sum(len(p.vertices) - 2 for ob in objs for p in ob.data.polygons)

def export_objs(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs: ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_image_format='JPEG', export_jpeg_quality=90)

def main():
    make_air_textures()
    for name, fn in (('scout_plane', build_scout), ('fighter', build_fighter), ('bomber', build_bomber),
                     ('transport_plane', build_transport), ('patrol_bomber', build_patrol),
                     ('paratrooper', build_paratrooper)):
        objs = fn()
        print(name, 'triangles', tri_count(objs), 'nodes', [o.name for o in objs])
        export_objs(objs, name)
    print('done')

main()
