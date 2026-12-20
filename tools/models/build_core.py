"""The first three draft buildings: tower, library, city centre. Run: python3 build_core.py -- <out dir>"""
from modelkit import *
import modelkit

make_textures()

def build_tower():
    reset(); MATS.clear(); m = base_mats(); M = Mesh('tower')
    box(M, (0, 0, .03), (.58, .58, .06), m['stone_d'], bevel=.01)                         # plinth
    box(M, (0, 0, .06 + .55), (.46, .46, 1.1), m['stone'], bevel=.012, uvscale=1.0)        # shaft
    for z in (.45, .85):  # string courses
        box(M, (0, 0, z), (.49, .49, .03), m['stone_d'], bevel=.005)
    box(M, (0, 0, 1.16 + .02), (.56, .56, .08), m['stone_d'], bevel=.01)                   # corbel table
    box(M, (0, 0, 1.2 + .045), (.54, .54, .09), m['stone'], bevel=.006)
    crenels(M, 0, 0, 1.2 + .09, .27, .27, m['stone'], n=4, size=.09, hgt=.11)
    door(M, 0, -.23, .06, '-y', .12, .2, m['wood'], m['stone_d'])
    for (zz, ww) in ((.5, .05), (.9, .05)):
        for face, (ox, oy) in (('-y', (0, -.23)), ('+y', (0, .23)), ('-x', (-.23, 0)), ('+x', (.23, 0))):
            if zz == .5 and face == '-y': continue
            box(M, (ox * 1.0 + (0.0), oy, zz), (.06 if face[1] == 'x' else ww, .06 if face[1] == 'y' else ww, .13), m['glass'], bevel=.004)
    # roof inside? a small pointed cap and banner
    flag(M, 0, 0, 1.2 + .09, m['pole'], m['cloth'], h=.62, w=.3, ht=.17)
    ob = M.finish(); export(ob, 'tower')

def build_library():
    reset(); MATS.clear(); m = base_mats(); M = Mesh('library')
    box(M, (0, 0, .025), (.92, .66, .05), m['stone_d'], bevel=.008)          # stepped base
    box(M, (0, 0, .07), (.86, .6, .04), m['stone'], bevel=.006)
    box(M, (0, .03, .09 + .24), (.74, .48, .48), m['col'], bevel=.008, uvscale=1.0)  # plastered body (reuse light colour)
    # pilasters + windows
    for x in (-.28, -.09, .09, .28):
        window(M, x, -.211 + .0, .16, '-y', .075, .22, m['stone'], m['glass'], m['wood'])
    for x in (-.28, -.09, .09, .28):
        window(M, x, .271, .16, '+y', .075, .22, m['stone'], m['glass'], m['wood'])
    box(M, (0, .03, .09 + .48 + .015), (.78, .52, .03), m['stone'], bevel=.006)       # cornice
    hip_roof(M, 0, .03, .09 + .48 + .03, .74, .48, .24, .05, m['roof_slate'], uvscale=1.5, ridge=.6)
    # portico: columns + pediment on the front (-y)
    for x in (-.24, -.08, .08, .24):
        cyl(M, (x, -.30, .09), .026, .44, m['col'], 12)
        box(M, (x, -.30, .09 + .015), (.07, .07, .03), m['stone'], bevel=.004)
        box(M, (x, -.30, .09 + .44 + .012), (.07, .07, .024), m['stone'], bevel=.004)
    box(M, (0, -.30, .09 + .44 + .05), (.6, .1, .05), m['stone'], bevel=.006)          # architrave
    prism_roof(M, 0, -.30, .09 + .44 + .075, .6, .1, .12, .03, m['roof_slate'], m['stone'], ridge_x=True, uvscale=1.5)
    door(M, 0, -.211, .09, '-y', .1, .2, m['wood'], m['stone'])
    box(M, (0, -.265, .09 + .0), (.3, .1, .02), m['stone_d'], bevel=.004)  # threshold steps
    flag(M, .3, .2, .09 + .48 + .08, m['pole'], m['cloth'], h=.42, w=.22, ht=.12)
    ob = M.finish(); export(ob, 'library')

def build_city():
    reset(); MATS.clear(); m = base_mats(); M = Mesh('city')
    box(M, (0, 0, .008), (.98, .98, .016), m['cobble'], bevel=.004, uvscale=2.0)   # paved square
    # keep
    box(M, (0, 0, .03), (.52, .52, .05), m['stone_d'], bevel=.008)
    box(M, (0, 0, .055 + .42), (.44, .44, .84), m['stone'], bevel=.012)
    box(M, (0, 0, .62), (.47, .47, .03), m['stone_d'], bevel=.005)
    box(M, (0, 0, .9 + .0), (.52, .52, .07), m['stone_d'], bevel=.01)
    box(M, (0, 0, .96), (.5, .5, .06), m['stone'], bevel=.006)
    crenels(M, 0, 0, .99, .25, .25, m['stone'], n=4, size=.08, hgt=.1)
    door(M, 0, -.22, .055, '-y', .12, .2, m['wood'], m['stone_d'])
    for face, (ox, oy) in (('-y', (-.14, -.22)), ('-y', (.14, -.22)), ('+x', (.22, 0)), ('-x', (-.22, 0)), ('+y', (0, .22))):
        window(M, ox, oy, .5, face, .06, .12, m['stone_d'], m['glass'], m['wood'])
    for face, (ox, oy) in (('+x', (.22, .12)), ('-x', (-.22, -.12)), ('+y', (.12, .22))):
        window(M, ox, oy, .22, face, .05, .1, m['stone_d'], m['glass'], m['wood'])
    flag(M, 0, 0, 1.05, m['pole'], m['cloth'], h=.7, w=.34, ht=.2)
    # houses around, count grows with level in the game; here 4
    house(M, -.34, -.3, .22, .17, .016, m, True)
    house(M, .33, -.31, .2, .17, .016, m, False)
    house(M, -.35, .27, .2, .17, .016, m, False)
    house(M, .33, .3, .22, .17, .016, m, True)
    ob = M.finish(); export(ob, 'city_center')

for fn in (build_tower, build_library, build_city): fn()
print('done')

