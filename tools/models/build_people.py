"""Draft models for people on foot (package C6): settler, farmer, lumberjack, miner, architect, commander,
soldier_troop, archer, mercenary, musketeer. Run: python3 build_people.py -- <out dir>

Units: 1 = one map tile. A person is about 0.28 units tall, centred on the origin, standing on y = 0,
facing +z (the glTF forward). Figures are modelled in their own frame (X right, Y up, Z forward) and
converted to the Blender frame (Z up, forward -Y) by P(). The owner colour lives in the material named
'owner_cloth' (a tabard, or a cloak and banner for the commander)."""
import math
from modelkit import *

R2 = 256  # size of the cloth textures

# ------------------------------------------------------------------ frame and primitives
def P(x, y, z):
    """figure frame (X right, Y up, Z forward) -> blender frame (Z up, forward -Y)"""
    return Vector((x, -z, y))

def pmat(name, color, rough=.7, metal=0.0):
    """plain coloured material (the kit's mat() is for textured ones)"""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    MATS[name] = m; return m

def blob(M, c, r, m, seg=8, rings=6):
    """ellipsoid centred at figure point c with radii r = (X, Y, Z)"""
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    cv = P(*c)
    for v in res['verts']:
        # sphere poles on its own z axis, which is figure Y
        v.co = Vector((v.co.x * r[0], -v.co.y * r[2], v.co.z * r[1])) + cv
    tag(M, [f for f in bm.faces if f not in before], m)

def tube(M, p0, p1, r0, r1, m, seg=8):
    """tapered cylinder from figure point p0 (radius r0) to p1 (radius r1)"""
    a = P(*p0); b = P(*p1); d = b - a
    bm = M.bm; before = set(bm.faces)
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r0, radius2=r1, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    mid = (a + b) / 2
    for v in res['verts']:
        v.co = rot @ v.co + mid
    tag(M, [f for f in bm.faces if f not in before], m)

def path(M, pts, r, m, seg=6):
    for p, q in zip(pts[:-1], pts[1:]):
        tube(M, p, q, r, r, m, seg)

def bx(M, c, s, m, bevel=.003):
    """box centred at figure point c with figure size s = (X, Y, Z)"""
    return box(M, P(*c), (s[0], s[2], s[1]), m, bevel=bevel)

# ------------------------------------------------------------------ textures and materials
def tex_weave(key, hexc, seed=1, n=32):
    """woven cloth: a fine thread grid in colour and normal map"""
    ys, xs = np.mgrid[0:R2, 0:R2].astype(np.float32) / R2
    wx = np.sin(2 * np.pi * n * xs); wy = np.sin(2 * np.pi * n * ys)
    checker = (np.floor(n * xs) + np.floor(n * ys)) % 2
    h = .5 + .12 * np.where(checker > 0, wx, wy) + .02 * noise(R2, 48, seed)
    rgb = col(hexc)[None, None, :] * (.9 + .2 * h)[..., None]
    save(f'weave_{key}', np.clip(rgb, 0, 1), h, .08)

WEAVES = {  # key: (colour, seed)
    'tan': (0xB89A6A, 1), 'brown': (0x6E5234, 2), 'linen': (0xD6CAB0, 3), 'dark': (0x3C3530, 4),
    'denim': (0x3E4B68, 5), 'flannel': (0x8E3326, 6), 'grey': (0x5F5B55, 7), 'coat': (0x3A4352, 8),
    'green': (0x4C6638, 9), 'uniform': (0x7E6638, 10), 'felt': (0x26242A, 11), 'navy': (0x2C3A52, 12),
    'bundle': (0xA39C8C, 13), 'leather_cloth': (0x7A4E2A, 14), 'red': (0x8E2424, 15),
}

def cloth(key):
    return mat(f'cloth_{key}', f'weave_{key}', rough=.9)

def common():
    """materials shared by all figures (names are fixed: owner_cloth is the owner colour)"""
    return dict(
        skin=pmat('skin', (.74, .54, .40), .6), hair=pmat('hair', (.22, .13, .07), .8),
        boot=pmat('boot', (.16, .11, .07), .55), leather=pmat('leather', (.36, .23, .13), .6),
        metal=pmat('metal', (.62, .62, .64), .35, 1.0), metal_dark=pmat('metal_dark', (.26, .26, .28), .45, 1.0),
        wood=pmat('wood', (.42, .28, .15), .8), straw=pmat('straw', (.82, .70, .38), .9),
        owner=pmat('owner_cloth', (.18, .42, .9), .7), paper=pmat('paper', (.9, .87, .74), .9),
        brass=pmat('brass', (.85, .68, .30), .3, 1.0), plume=pmat('plume', (.75, .10, .10), .6),
        black=pmat('black_felt', (.08, .08, .09), .9), string=pmat('string', (.9, .88, .8), .9),
        yellow=pmat('measure', (.86, .62, .16), .6),
    )

# ------------------------------------------------------------------ the figure
def base(M, mt, shirt, trousers, hair=True):
    """legs, hips, torso, arms, neck, head: the stylised body shared by every unit"""
    for s in (-1, 1):
        blob(M, (s * .034, .02, .012), (.02, .02, .036), mt['boot'])            # boot
        tube(M, (s * .03, .13, 0), (s * .034, .04, 0), .026, .02, trousers)     # leg
        blob(M, (s * .06, .217, 0), (.018, .018, .018), shirt)                  # shoulder
        tube(M, (s * .06, .215, 0), (s * .068, .165, .01), .017, .014, shirt)   # upper arm
        tube(M, (s * .068, .165, .01), (s * .07, .122, .03), .014, .011, shirt) # forearm
        blob(M, (s * .072, .11, .035), (.013, .016, .013), mt['skin'])          # hand
    blob(M, (0, .125, 0), (.05, .035, .034), trousers)                          # hips
    blob(M, (0, .19, 0), (.052, .05, .03), shirt)                               # torso
    bx(M, (0, .143, 0), (.1, .018, .066), mt['leather'])                        # belt
    tube(M, (0, .235, 0), (0, .25, 0), .016, .016, mt['skin'])                  # neck
    blob(M, (0, .263, 0), (.023, .026, .025), mt['skin'])                       # head
    blob(M, (0, .262, .024), (.005, .007, .006), mt['skin'])                    # nose
    if hair:
        blob(M, (0, .27, -.003), (.0255, .02, .026), mt['hair'])

def tabard(M, mt, z=.036):
    """owner colour on the chest (the material is named owner_cloth)"""
    bx(M, (0, .175, z), (.055, .085, .012), mt['owner'])

def hat_brim(M, y, r, m, seg=12, h=.003):
    tube(M, (0, y, 0), (0, y + h, 0), r, r, m, seg)

def crown(M, y, h, r0, r1, m, seg=10):
    tube(M, (0, y, 0), (0, y + h, 0), r0, r1, m, seg)

# unit builders -------------------------------------------------------------
def build_settler(M, mt):
    base(M, mt, cloth('tan'), cloth('brown'))
    tabard(M, mt)
    hat_brim(M, .282, .042, mt['leather'])
    crown(M, .282, .022, .024, .022, mt['leather'])
    bx(M, (0, .19, -.05), (.085, .09, .05), mt['leather'])                       # pack
    tube(M, (-.045, .245, -.05), (.045, .245, -.05), .02, .02, cloth('bundle'))  # bedroll on top
    tube(M, (.072, .11, .035), (.09, 0, .07), .006, .006, mt['wood'])           # walking staff

def build_farmer(M, mt):
    base(M, mt, cloth('linen'), cloth('dark'))
    tabard(M, mt)
    hat_brim(M, .282, .07, mt['straw'], seg=14)                                  # wide straw hat
    crown(M, .282, .028, .03, .026, mt['straw'])
    tube(M, (.072, 0, .035), (.072, .22, .035), .006, .006, mt['wood'])         # hoe handle
    bx(M, (.072, .005, .06), (.05, .01, .045), mt['metal'])                     # hoe blade

def build_lumberjack(M, mt):
    base(M, mt, cloth('flannel'), cloth('denim'), hair=False)
    tabard(M, mt)
    blob(M, (0, .276, -.002), (.027, .017, .027), cloth('brown'))              # cap crown
    bx(M, (0, .278, .026), (.05, .008, .03), cloth('brown'))                    # cap peak
    tube(M, (.075, .1, .035), (.095, .27, .08), .006, .006, mt['wood'])         # axe haft
    bx(M, (.095, .27, .08), (.012, .05, .03), mt['metal'])                      # axe head

def build_miner(M, mt):
    base(M, mt, cloth('grey'), cloth('dark'), hair=False)
    tabard(M, mt)
    blob(M, (0, .264, 0), (.03, .024, .03), mt['metal_dark'])                  # helmet
    bx(M, (0, .272, .028), (.04, .01, .012), mt['metal_dark'])                  # helmet brim
    blob(M, (0, .282, .03), (.008, .008, .008), mt['brass'])                    # lamp
    tube(M, (.072, .08, .035), (.1, .26, .05), .006, .006, mt['wood'])          # pickaxe haft
    tube(M, (.075, .26, .05), (.125, .28, .03), .005, .005, mt['metal'])        # pick head

def build_architect(M, mt):
    base(M, mt, cloth('coat'), cloth('coat'))
    blob(M, (0, .085, 0), (.062, .06, .05), cloth('coat'))                      # long coat skirt
    tabard(M, mt)
    crown(M, .283, .028, .024, .024, mt['black'])                               # top hat crown
    hat_brim(M, .283, .04, mt['black'])                                         # top hat brim
    tube(M, (-.08, .15, .05), (-.08, .15, .13), .012, .012, mt['paper'])        # roll of plans
    tube(M, (-.075, 0, .04), (-.075, .26, .04), .005, .005, mt['yellow'])       # measuring stick

def build_commander(M, mt):
    base(M, mt, cloth('uniform'), cloth('navy'), hair=False)
    blob(M, (0, .266, 0), (.031, .027, .031), mt['metal'])                      # helmet
    path(M, [(0, .288, -.01), (0, .31, -.03), (0, .30, -.06)], .007, mt['plume'])  # plume
    blob(M, (0, .155, -.04), (.07, .12, .012), mt['owner'])                     # cloak in owner colour
    tube(M, (-.072, 0, .035), (-.078, .3, .035), .005, .005, mt['wood'])        # standard pole
    bx(M, (-.108, .25, .035), (.06, .07, .004), mt['owner'])                    # standard banner
    bx(M, (.075, .12, .035), (.03, .006, .008), mt['brass'])                    # sword guard
    bx(M, (.078, .19, .035), (.008, .16, .004), mt['metal'])                    # sword blade

def build_soldier_troop(M, mt):
    base(M, mt, cloth('uniform'), cloth('navy'), hair=False)
    blob(M, (0, .266, -.002), (.031, .027, .031), mt['metal'])                  # sallet helmet
    blob(M, (0, .2, 0), (.056, .052, .034), mt['metal'])                        # breastplate
    tabard(M, mt, z=.042)
    disc = (-.1, .17)                                                           # shield on the left arm
    tube(M, (disc[0], disc[1], .03), (disc[0], disc[1], .04), .045, .045, mt['wood'], seg=12)
    blob(M, (disc[0], disc[1], .046), (.012, .012, .008), mt['metal'])
    bx(M, (.075, .12, .035), (.03, .006, .008), mt['metal'])                    # sword guard
    bx(M, (.08, .2, .035), (.008, .16, .004), mt['metal'])                      # sword blade

def build_archer(M, mt):
    base(M, mt, cloth('green'), cloth('brown'), hair=False)
    blob(M, (0, .265, -.012), (.03, .03, .03), cloth('green'))                  # hood, open at the face
    tabard(M, mt)
    bow = [(-.1, .02, .035), (-.128, .08, .03), (-.135, .15, .02), (-.128, .22, .03), (-.1, .28, .035)]
    path(M, bow, .004, mt['wood'])                                              # bow
    tube(M, (-.1, .02, .035), (-.1, .28, .035), .0015, .0015, mt['string'])     # bowstring
    tube(M, (-.072, .11, .035), (-.128, .15, .02), .008, .008, cloth('green'))  # arm to the grip
    bx(M, (.03, .21, -.05), (.03, .1, .03), mt['leather'])                      # quiver
    tube(M, (.03, .26, -.05), (.03, .3, -.06), .003, .003, mt['wood'])          # arrows
    tube(M, (.025, .26, -.05), (.025, .295, -.055), .003, .003, mt['wood'])

def build_mercenary(M, mt):
    base(M, mt, mt['leather'], cloth('dark'), hair=True)
    blob(M, (0, .272, 0), (.0265, .009, .0265), cloth('red'))                  # bandana
    tabard(M, mt)
    bx(M, (0, .2, .034), (.1, .05, .006), mt['leather'])                        # leather strap
    bx(M, (.075, .12, .035), (.05, .008, .012), mt['metal'])                    # big sword guard
    bx(M, (.085, .19, .035), (.012, .17, .005), mt['metal'])                    # big sword blade

def build_musketeer(M, mt):
    base(M, mt, cloth('coat'), cloth('dark'), hair=False)
    tabard(M, mt)
    crown(M, .272, .03, .026, .024, mt['black'])                                # tricorn crown
    hat_brim(M, .28, .05, mt['black'], seg=3, h=.006)                           # tricorn brim
    tube(M, (.072, .21, -.04), (.072, .12, .035), .011, .009, mt['wood'])       # stock
    tube(M, (.072, .12, .035), (.06, .24, .2), .006, .005, mt['metal'])         # barrel

UNITS = [
    ('settler', build_settler), ('farmer', build_farmer), ('lumberjack', build_lumberjack),
    ('miner', build_miner), ('architect', build_architect), ('commander', build_commander),
    ('soldier_troop', build_soldier_troop), ('archer', build_archer), ('mercenary', build_mercenary),
    ('musketeer', build_musketeer),
]

if __name__ == '__main__':
    for key, (colour, seed) in WEAVES.items():
        tex_weave(key, colour, seed)
    for name, fn in UNITS:
        reset(); MATS.clear()
        M = Mesh(name)
        fn(M, common())
        ob = M.finish()
        ob.data.calc_loop_triangles()
        print(name, 'triangles', len(ob.data.loop_triangles))
        export(ob, name)
    print('done')
