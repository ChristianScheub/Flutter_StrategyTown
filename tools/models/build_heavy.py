"""Mounted units and the older land machines in the realistic look of the land units: knight, rider, dragoon, ram,
cannon, tank. Run: python3 build_heavy.py -- <out dir> [model id ...]

Built like build_land.py (kit landkit.py, the soldier and tracks of build_land.py, the same atlas): parts in metres,
front = -y in blender (+z in the glb). Horsemen have the scale of the people (1.80 m = 0.285 of a tile), the machines
fit into 0.45. The player colour is only a saddle cloth, a pennant, a band or a shield stripe (material owner_cloth)."""
import math, sys
from modelkit import reset
from landkit import *
from build_land import (figure, limb, oval, rifle, people_model, tracked, barrel, deck, hatch, turret_ring, lamps,
                        pennant, band, tarp)
from build_people import finish, sword, plume, brim, cuirass, spoked_wheel, disc

# ------------------------------------------------------------------ the horse
def ring(c, axis, rx, ry, n=10):
    """ellipse round the point c, across `axis` (which lies in the yz plane); rx sideways, ry in the plane"""
    c, a = Vector(c), Vector(axis).normalized()
    u = Vector((1, 0, 0)); v = a.cross(u)
    return [tuple(c + u * rx * math.cos(2 * math.pi * i / n) + v * ry * math.sin(2 * math.pi * i / n)) for i in range(n)]

def tube_loft(M, spine, tile, n=10):
    """solid along the points [(centre, rx, ry), ...]"""
    rings = []
    for i, (c, rx, ry) in enumerate(spine):
        a = Vector(spine[min(i + 1, len(spine) - 1)][0]) - Vector(spine[max(i - 1, 0)][0])
        rings.append(ring(c, a, rx, ry, n))
    M.loft(rings, tile)

# (y, height of the centre, half width, half height)
BARREL = ((.86, 1.30, .11, .17), (.72, 1.28, .26, .30), (.44, 1.23, .30, .33), (.04, 1.17, .27, .32),
          (-.32, 1.19, .28, .35), (-.60, 1.22, .24, .32), (-.78, 1.22, .13, .20))
NECK = (((0, -.54, 1.30), .17, .27), ((0, -.74, 1.56), .12, .22), ((0, -.92, 1.80), .085, .15), ((0, -1.02, 1.95), .075, .11))
HEAD = (((0, -.99, 2.00), .085, .10), ((0, -1.10, 1.90), .115, .14), ((0, -1.24, 1.71), .085, .105),
        ((0, -1.37, 1.54), .062, .070), ((0, -1.42, 1.47), .055, .058))

def horse(M, coat='wood', hair='boot'):
    """a horse of 1.55 m at the withers, head at -y, in a walk with one fore leg lifted"""
    tube_loft(M, [((0, y, z), rx, rz) for y, z, rx, rz in BARREL], coat, 12)
    tube_loft(M, NECK, coat)
    tube_loft(M, HEAD, coat)
    M.ball((0, -1.42, 1.48), (.06, .065, .06), 'boot', seg=8, rings=5)                               # muzzle
    for s in (-1, 1):
        M.rod((s * .06, -1.02, 2.06), (s * .09, -1.0, 2.24), .04, coat, r1=.004, seg=6)              # ears
        M.ball((s * .098, -1.14, 1.89), (.022, .03, .024), 'boot', seg=6, rings=4)                    # eyes
    mane = [(0, -.47, 1.55), (0, -.66, 1.77), (0, -.84, 1.98), (0, -.99, 2.11)]
    for p, q in zip(mane[:-1], mane[1:]):
        M.loft([[(-.035, p[1], p[2]), (.035, p[1], p[2]), (.02, p[1] + .09, p[2] - .02), (-.02, p[1] + .09, p[2] - .02)],
                [(-.035, q[1], q[2]), (.035, q[1], q[2]), (.02, q[1] + .09, q[2] - .02), (-.02, q[1] + .09, q[2] - .02)]], hair)
        M.rod(p, q, .04, hair, seg=5, caps=False)
    M.cable([(0, -1.04, 2.12), (0, -1.13, 2.03)], .03, hair)                                          # forelock
    tube_loft(M, [((0, .82, 1.45), .05, .05), ((0, 1.04, 1.30), .085, .10), ((0, 1.13, .98), .10, .11),
                  ((0, 1.10, .60), .045, .05)], hair, 8)
    def leg(pts, radii):
        limb(M, pts, radii, coat, seg=8)
        x, y, z = pts[-1]
        M.rod((x, y + .02, z - .12), (x, y - .035, z - .02), .082, 'boot', r1=.055, seg=8)            # hoof
    leg([(-.17, -.50, 1.14), (-.17, -.46, .86), (-.17, -.52, .50), (-.17, -.50, .12)], [.14, .09, .058, .045])
    leg([(.17, -.50, 1.14), (.17, -.62, .90), (.17, -.86, .66), (.17, -.74, .34)], [.14, .09, .058, .045])   # lifted
    leg([(-.17, .60, 1.24), (-.19, .46, .90), (-.18, .82, .60), (-.18, .70, .12)], [.19, .115, .06, .047])
    leg([(.17, .60, 1.24), (.19, .40, .90), (.18, .70, .60), (.18, .54, .12)], [.19, .115, .06, .047])

def shell(M, y0, y1, tile, a0, a1, grow=.02, thick=.022, n=9):
    """a cloth lying on the back of the horse between the stations y0 and y1, from angle a0 to a1 (90 = top)"""
    def body(y):
        rows = sorted(BARREL)
        for p, q in zip(rows[:-1], rows[1:]):
            if p[0] <= y <= q[0]:
                t = (y - p[0]) / (q[0] - p[0])
                return [p[i] + (q[i] - p[i]) * t for i in (1, 2, 3)]
        raise ValueError(y)
    def section(y):
        z, rx, rz = body(y)
        def arc(extra):
            return [((rx + extra) * math.cos(a), y, z + (rz + extra) * math.sin(a))
                    for a in (math.radians(a0 + (a1 - a0) * i / (n - 1)) for i in range(n))]
        return arc(grow + thick) + list(reversed(arc(grow - .03)))
    M.loft([section(y0 + (y1 - y0) * i / 3) for i in range(4)], tile)

def tack(M, cloth=True):
    """saddle cloth in the player's colour, saddle, girth, bridle and reins"""
    if cloth:
        shell(M, -.30, .42, 'owner', -8, 188, .022)
        shell(M, -.33, .45, 'leather', 62, 118, .03, .02)
    shell(M, -.20, .30, 'leather', 35, 145, .045, .05)
    shell(M, -.20, -.10, 'boot', -90, 270, .028, .02, 17)                                             # girth
    for y, z in ((-.17, 1.62), (.27, 1.64)):
        M.ball((0, y, z), (.14, .065, .075), 'leather', seg=8, rings=5)                               # pommel, cantle
    M.loft([ring((0, -1.30, 1.63), (0, -.6, -.8), .086, .1, 8), ring((0, -1.335, 1.585), (0, -.6, -.8), .08, .093, 8)], 'boot')
    for s in (-1, 1):
        M.cable([(s * .085, -1.31, 1.62), (s * .11, -1.10, 1.92), (s * .05, -1.0, 2.05)], .014, 'boot')
        M.cable([(s * .08, -1.32, 1.60), (s * .2, -.75, 1.60), (s * .08, -.33, 1.78)], .012, 'boot')   # reins

LIFT = .74   # the saddle above the hips of a standing figure

def mounted(M, coat, pants, head, hands, boots='boot', gear=None):
    """the soldier of build_land in the saddle: body from figure(), legs along the flanks"""
    def seat(M, z0):
        for s in (-1, 1):
            hip, knee, ankle = (s * .14, .02, .93), (s * .39, -.27, .66), (s * .39, -.13, .18)
            limb(M, [hip, knee, ankle], [.11, .085, .065], pants, seg=8)
            limb(M, [knee, ankle], [.09, .078], boots, seg=8)
            M.loft([oval(s * .39, -.19, .05, .065, .14), oval(s * .39, -.13, .20, .07, .08)], boots)
            M.box((s * .39, -.18, .03), (.17, .1, .04), 'gunmetal')                                   # stirrup
            M.cable([(s * .25, -.05, .84), (s * .42, -.17, .05)], .012, 'boot')
        if gear:
            gear(M, z0)
    figure(M, (0, .03, LIFT), legs='none', coat=coat, pants=pants, head=head, hands=hands, weapon=None, pack=False,
           gear=seat)

def up(p):
    """a point of the horse's frame in the rider's own frame"""
    return (p[0], p[1] - .03, p[2] - LIFT)

def lance(M, a, b, head_tile='stone', flag_tile='owner'):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    M.rod(a, b, .033, 'wood', seg=6)
    M.rod(b, b + d * .08, .03, 'gunmetal', seg=6)
    M.rod(b + d * .08, b + d * .36, .055, head_tile, r1=.002, seg=6)
    p = b - d * .06
    if flag_tile:
        M.loft([[(p.x - .01, p.y, p.z), (p.x + .01, p.y, p.z), (p.x + .01, p.y - d.y * .3, p.z - .3), (p.x - .01, p.y - d.y * .3, p.z - .3)],
                [(p.x - .008, p.y + .55, p.z - .12), (p.x + .008, p.y + .55, p.z - .12), (p.x + .008, p.y + .55, p.z - .17),
                 (p.x - .008, p.y + .55, p.z - .17)]], flag_tile)

# ------------------------------------------------------------------ horsemen
def knight():
    """plate armour, great helm and lance on a caparisoned grey"""
    M = people_model('knight')
    horse(M, 'hide', 'ivory')
    def cloth(y, grow=0.0, low=.66, n=7):
        rows = sorted(BARREL)
        for p, q in zip(rows[:-1], rows[1:]):
            if p[0] <= y <= q[0]:
                t = (y - p[0]) / (q[0] - p[0])
                z, rx, rz = [p[i] + (q[i] - p[i]) * t for i in (1, 2, 3)]
        rx += .085 + grow; rz += .045 + grow
        top = [(rx * math.cos(a), y, z + rz * math.sin(a)) for a in (math.radians(i * 180 / (n - 1)) for i in range(n))]
        return top + [(-rx - .03, y, low), (-rx + .05, y, low), (-rx + .06, y, z - .05), (rx - .06, y, z - .05),
                      (rx - .05, y, low), (rx + .03, y, low)]
    for y0, y1, low in ((-.66, -.28, .68), (-.28, .2, .74), (.2, .76, .68)):                          # caparison
        M.loft([cloth(y0, low=low), cloth((y0 + y1) / 2, low=low - .05), cloth(y1, low=low)], 'red')
    for s in (-1, 1):
        M.box((s * .385, -.02, .73), (.02, 1.2, .08), 'owner')                                         # hem in the player's colour
    tube_loft(M, [((0, -.64, 1.42), .165, .29), ((0, -.82, 1.67), .125, .21), ((0, -.93, 1.82), .098, .165)], 'red')
    tube_loft(M, [((0, -1.03, 1.98), .1, .115), ((0, -1.12, 1.88), .127, .152), ((0, -1.27, 1.67), .095, .11)], 'steel', 8)
    tack(M, cloth=False)
    shell(M, -.24, .40, 'leather', 30, 150, .07, .03)
    def armour(M, z0):
        cuirass(M, 'steel', .008)
        M.loft([oval(0, -.01, .93, .21, .16), oval(0, -.01, 1.10, .19, .14)], 'red')                   # surcoat skirt
        for s in (-1, 1):
            M.ball((s * .215, 0, 1.455), (.115, .115, .085), 'steel', seg=8, rings=5, cut=-.1)
        M.loft([oval(0, -.01, 1.55, .13, .15, 10), oval(0, -.01, 1.78, .135, .155, 10), oval(0, -.01, 1.82, .09, .1, 10)], 'steel')
        M.box((0, -.163, 1.70), (.19, .012, .022), 'rubber')                                          # sight slit
        M.box((0, -.168, 1.66), (.025, .012, .19), 'brass')
        plume(M, 1.70, 'red')
        # heater shield on the left arm
        def heater(y, grow=0.0):
            pts = [(-.24, 1.44), (.0, 1.46), (.24, 1.44), (.23, 1.18), (.15, .98), (0, .82), (-.15, .98), (-.23, 1.18)]
            return [(-.42 + x * (1 + grow), y, 1.14 + (z - 1.14) * (1 + grow)) for x, z in pts]
        M.loft([heater(-.20, .07), heater(-.225, .07)], 'gunmetal')
        M.loft([heater(-.225), heater(-.25)], 'ivory')
        M.box((-.42, -.255, 1.2), (.42, .012, .12), 'owner')
    mounted(M, 'steel', 'steel', 'hair', ((.36, -.24, 1.22), (-.34, -.2, 1.14)), boots='steel', gear=armour)
    lance(M, (.40, .02, 1.45), (.52, -.55, 3.15))
    finish(M)

def rider():
    """the rider: leather jerkin and fur cap, spear, round shield and quiver"""
    M = people_model('rider')
    horse(M, 'wood')
    tack(M)
    def kit(M, z0):
        M.ball((0, 0, 1.735), (.135, .15, .09), 'hide', seg=10, rings=5, cut=-.15)                    # fur cap
        M.ball((0, 0, 1.80), (.075, .085, .08), 'leather', seg=8, rings=5)
        M.loft([oval(0, -.012, 1.12, .185, .137), oval(0, -.022, 1.3, .218, .152), oval(0, 0, 1.45, .212, .122)], 'leather')
        M.ball((0, -.075, 1.595), (.065, .045, .055), 'boot', seg=8, rings=4)
        c = Vector((-.43, -.2, 1.14))
        disc(M, c, .27, .04, 'wood', axis=(-.7, -.7, 0), seg=14, bevel=.01)
        disc(M, c, .282, .022, 'gunmetal', axis=(-.7, -.7, 0), seg=14)
        disc(M, c + Vector((-.014, -.014, 0)), .24, .02, 'sand', axis=(-.7, -.7, 0), seg=14)
        M.ball(tuple(c + Vector((-.028, -.028, 0))), (.08, .08, .08), 'owner', seg=8, rings=5)
        M.rod((.14, .2, 1.0), (-.12, .23, 1.5), .08, 'leather', seg=8)                                # quiver
        for x, y in ((-.16, .2), (-.12, .27), (-.09, .2)):
            M.rod((x + .03, y, 1.45), (x - .05, y, 1.74), .012, 'wood', seg=4)
            M.box((x - .045, y, 1.72), (.012, .07, .1), 'ivory', rot=(0, math.radians(-16), 0))
    mounted(M, 'sand', 'trousers', 'hair', ((.37, -.22, 1.25), (-.36, -.18, 1.12)), gear=kit)
    lance(M, (.40, .25, 1.25), (.34, -.75, 3.0))
    finish(M)

def dragoon():
    """mounted infantry: red coat, cocked hat, carbine and sabre on a dark bay"""
    M = people_model('dragoon')
    horse(M, 'leather')
    tack(M)
    def kit(M, z0):
        for k in range(3):                                                                            # cocked hat
            a = math.radians(-90 + k * 120); b = math.radians(30 + k * 120)
            p = (.24 * math.cos(a), .24 * math.sin(a)); q = (.24 * math.cos(b), .24 * math.sin(b))
            M.cable([(p[0], p[1], 1.755), ((p[0] + q[0]) * .42, (p[1] + q[1]) * .42, 1.82), (q[0], q[1], 1.755)], .028, 'boot', seg=5)
        M.loft([[(x, y, z) for x, y in ((0, -.23), (.2, .11), (-.2, .11))] for z in (1.74, 1.76)], 'boot')
        M.ball((0, 0, 1.775), (.11, .12, .075), 'boot', seg=10, rings=5, cut=-.1)
        M.loft([oval(0, -.01, .93, .23, .18), oval(0, 0, 1.08, .17, .12)], 'red')                      # coat skirts
        for s in (-1, 1):
            M.cable([(s * .17, -.07, 1.49), (0, -.165, 1.28), (-s * .14, -.12, 1.08)], .022, 'ivory')   # crossbelts
        M.ball((0, -.17, 1.28), (.035, .02, .035), 'brass', seg=6, rings=4)
        M.cable([(-.22, -.05, .98), (-.42, .15, .6), (-.44, .34, .36)], .03, 'gunmetal', seg=6)       # sabre scabbard
        M.ball((-.23, -.08, 1.01), (.05, .05, .05), 'brass', seg=6, rings=4)
    mounted(M, 'red', 'ivory', 'hair', ((.24, -.26, 1.08), (-.28, -.34, 1.02)), gear=kit)
    # carbine resting on the thigh, muzzle up
    rifle(M, (.30, -.18, 1.70), (.50, -.46, 2.75))
    flag(M)
    finish(M)

def flag(M):
    """a small guidon behind the saddle"""
    M.rod((-.2, .42, 1.3), (-.3, .62, 2.95), .022, 'wood', seg=5)
    M.ball((-.302, .625, 2.98), (.035, .035, .055), 'brass', seg=6, rings=4)
    M.side([(.63, 2.92), (1.12, 2.84), (.96, 2.72), (1.10, 2.58), (.60, 2.56)], -.31, -.285, 'owner')

# ------------------------------------------------------------------ the battering ram
def ram():
    """a wheeled shed with a hide roof, the iron shod trunk swinging under it, two men pushing"""
    M = Model('ram', .45 / 6.35)
    for s in (-1, 1):
        M.box((s * 1.05, 0, .72), (.24, 3.9, .26), 'wood', bevel=.03)
        for y in (-1.35, 1.35):
            x = s * 1.34
            M.rod((x - .12, y, .55), (x + .12, y, .55), .55, 'wood', seg=16, bevel=.035)               # solid wheels
            M.rod((x - .1, y, .55), (x + .1, y, .55), .57, 'gunmetal', seg=16, caps=False)
            M.rod((x + s * .12, y, .55), (x + s * .22, y, .55), .14, 'gunmetal', seg=8)
            for a in (0, math.pi / 2):
                M.box((x + s * .125, y, .55), (.02, .9, .1), 'leather', rot=(a, 0, 0))
        for y in (-1.8, 0, 1.8):
            M.box((s * 1.05, y, 1.6), (.2, .2, 1.6), 'wood', bevel=.025)                                # posts
        for y0, y1 in ((-1.8, 0), (1.8, 0)):
            M.rod((s * 1.05, y0 * .92, .9), (s * 1.05, y0 * .1, 2.25), .06, 'wood', seg=6)              # braces
        M.box((s * 1.05, 0, 2.42), (.22, 4.0, .2), 'wood', bevel=.025)
    for y in (-1.8, 1.8):
        M.box((0, y, .72), (2.1, .22, .22), 'wood', bevel=.025)
        M.box((0, y, 2.42), (2.2, .18, .18), 'wood', bevel=.02)
        M.rod((-1.3, y * .75, .55), (1.3, y * .75, .55), .08, 'gunmetal', seg=8)
        for x in (-.55, .55):
            M.box((x, y, 2.76), (.1, .12, .62), 'wood')
        M.box((0, y, 2.95), (.14, .14, .95), 'wood', bevel=.015)
    # gable roof of boards with raw hides over them
    for s in (-1, 1):
        ang = math.atan2(.95, 1.35)
        M.box((s * .68, 0, 2.98), (1.72, 4.15, .09), 'leather', rot=(0, s * ang, 0), bevel=.02)
        for i, y in enumerate((-1.45, -.48, .5, 1.47)):
            M.box((s * (.69 + .03 * (i % 2)), y, 3.04 + .006 * (i % 2)), (1.6 + .08 * ((i + s) % 2), .9, .07),
                  'hide' if (i + s) % 2 else 'leather', rot=(0, s * ang, 0), bevel=.02)
        for y in (-1.98, .02, 2.0):
            M.box((s * .69, y, 3.09), (1.74, .1, .09), 'wood', rot=(0, s * ang, 0))
    M.rod((0, -2.15, 3.48), (0, 2.15, 3.48), .11, 'wood', seg=8)
    # the ram itself
    M.rod((0, -2.75, 1.35), (0, 1.75, 1.35), .3, 'wood', seg=12, bevel=.04)
    for y in (-2.5, -1.2, .2, 1.5):
        M.rod((0, y, 1.35), (0, y + .16, 1.35), .325, 'gunmetal', seg=12, caps=False)
    M.rod((0, -3.3, 1.35), (0, -2.7, 1.35), .36, 'steel', r1=.33, seg=12, bevel=.05)                    # iron head
    M.rod((0, -3.55, 1.35), (0, -3.3, 1.35), .15, 'steel', r1=.36, seg=12)
    for s in (-1, 1):
        M.cable([(s * .06, -3.05, 1.68), (s * .36, -3.2, 1.62), (s * .42, -3.05, 1.42)], .09, 'brass', seg=6)   # horns
        for y in (-1.35, 1.0):
            M.cable([(0, y, 2.45), (s * .28, y, 1.45), (0, y, 1.04)], .04, 'sand', seg=5)                # slings
    for s in (-1, 1):
        figure(M, (s * .55, 2.3, 0), s * math.radians(6), legs='walk', coat='leather', pants='coat' if s < 0 else 'sand',
               head='leather' if s < 0 else 'helmet', hands=((.2, -.5, 1.2), (-.2, -.5, 1.2)), weapon=None, pack=False)
    M.rod((0, 1.8, 3.45), (0, 1.8, 4.55), .045, 'wood', seg=6)
    M.side([(1.85, 4.55), (2.75, 4.42), (2.5, 4.27), (2.75, 4.08), (1.85, 4.05)], -.015, .015, 'owner')
    finish(M)

# ------------------------------------------------------------------ the field gun
def cannon():
    """bronze muzzle loader on a wooden field carriage with two gunners"""
    M = Model('cannon', .45 / 4.85)
    for s in (-1, 1):
        spoked_wheel(M, s * .84, 0, .72, .15, 12)
        def cheek(x0, x1):
            M.side([(-.45, .72), (-.38, 1.02), (.25, 1.0), (1.0, .66), (2.05, .2), (2.05, .02), (1.7, .02), (.5, .55)],
                   x0, x1, 'wood', .02)
        cheek(s * .22 - .07, s * .22 + .07)
        for y, z in ((-.3, .9), (.5, .82), (1.3, .46)):
            M.box((s * .3, y, z), (.02, .09, .26), 'gunmetal')
    M.rod((-.98, 0, .72), (.98, 0, .72), .075, 'gunmetal', seg=8)
    M.box((0, 0, .72), (1.45, .2, .17), 'wood', bevel=.02)
    M.box((0, 1.15, .45), (.44, .24, .14), 'wood', bevel=.015)
    M.box((0, 1.98, .1), (.62, .18, .16), 'wood', bevel=.02)
    # the tube
    ang = math.radians(5)
    d = Vector((0, -math.cos(ang), math.sin(ang))); o = Vector((0, .05, 1.1))
    at = lambda t: o + d * t
    M.rod(at(-.72), at(.1), .23, 'brass', r1=.21, seg=14)
    M.rod(at(.1), at(1.62), .2, 'brass', r1=.135, seg=14)
    for t, r in ((-.72, .26), (-.3, .24), (.1, .23), (.9, .18)):
        M.rod(at(t), at(t + .08), r, 'brass', seg=14, bevel=.015)
    M.rod(at(1.6), at(1.78), .175, 'brass', r1=.16, seg=14, bevel=.02)
    M.rod(at(1.78), at(1.79), .085, 'rubber', seg=10)
    M.ball(tuple(at(-.8)), (.18, .12, .18), 'brass', seg=10, rings=6)
    M.ball(tuple(at(-.96)), (.075, .075, .075), 'brass', seg=8, rings=5)
    M.rod((-.34, .05, 1.08), (.34, .05, 1.08), .08, 'brass', seg=10)                                    # trunnions
    # shot, powder keg and bucket
    for x, y, z in ((-1.3, -.9, .12), (-1.05, -.95, .12), (-1.18, -.7, .12), (-1.18, -.85, .32)):
        M.ball((x, y, z), (.13, .13, .13), 'gunmetal', seg=8, rings=6)
    M.rod((1.35, 1.55, 0), (1.35, 1.55, .5), .22, 'wood', seg=12, bevel=.05)
    for z in (.08, .38):
        M.rod((1.35, 1.55, z), (1.35, 1.55, z + .05), .228, 'gunmetal', seg=12, caps=False)
    # gunners: one with the rammer by the muzzle, one with the linstock behind the wheel
    def hat(M, z0):
        brim(M, 1.66, .19, 'boot', crown=.1, top=.1, band='red')
    M.rod((1.02, -2.0, 1.02), (1.45, -.45, 1.2), .03, 'wood', seg=6)
    M.rod((.98, -2.14, 1.0), (1.03, -1.95, 1.024), .11, 'sand', seg=10, bevel=.03)
    figure(M, (1.55, -.95, 0), math.radians(-75), legs='walk', coat='coat', pants='ivory', head='hair',
           hands=((.14, -.46, 1.12), (-.3, -.3, 1.08)), weapon=None, pack=False, gear=hat)
    figure(M, (-1.3, .95, 0), math.radians(38), legs='stand', coat='coat', pants='ivory', head='hair',
           hands=((.3, -.3, 1.15), (-.3, -.05, .9)), weapon=None, pack=False, gear=hat)
    M.rod((-1.28, .34, 0), (-1.12, .66, 1.6), .022, 'wood', seg=5)
    M.ball((-1.118, .665, 1.64), (.035, .035, .05), 'red', seg=6, rings=4)
    M.rod((-.6, 1.9, 0), (-.6, 1.9, 2.3), .03, 'wood', seg=6)
    M.side([(1.93, 2.3), (2.65, 2.2), (2.45, 2.07), (2.65, 1.92), (1.93, 1.9)], -.615, -.585, 'owner')
    finish(M)

# ------------------------------------------------------------------ the tank
def tank():
    """a medium tank of the second world war: sloped hull, big road wheels, cast turret"""
    M = Model('tank', .42 / 7.0)
    for x in (-1.2, 1.2):
        tracked(M, x, [-1.62 + i * .8 for i in range(5)], r=.38, z=.45, width=.5, top=1.02, pitch=.3)
    M.side([(-2.6, .75), (-2.1, .40), (2.35, .40), (2.8, .8), (2.8, 1.1), (-2.6, 1.1)], -.93, .93, 'paint_dark', .03)
    M.side([(-3.0, 1.06), (-1.75, 1.72), (1.5, 1.72), (2.95, 1.45), (2.95, 1.06)], -1.47, 1.47, 'paint', .05)
    for s in (-1, 1):
        M.box((s * 1.34, .02, 1.085), (.42, 5.75, .05), 'paint_dark', bevel=.015)                     # fenders
        M.box((s * 1.34, -3.0, .98), (.42, .42, .045), 'paint_dark', rot=(math.radians(28), 0, 0))
        M.box((s * 1.28, 1.55, 1.79), (.28, .95, .16), 'paint_dark', bevel=.03)                        # stowage
        M.rod((s * 1.05, 2.75, 1.5), (s * 1.05, 3.02, 1.52), .13, 'gunmetal', seg=10)                  # exhausts
        M.cable([(s * 1.4, -1.6, 1.74), (s * 1.42, .9, 1.75)], .03, 'gunmetal')
    M.box((.55, -2.25, 1.47), (.55, .05, .4), 'paint_dark', rot=(math.radians(-62), 0, 0), bevel=.03) # driver's hatch
    M.box((.55, -2.20, 1.55), (.3, .03, .09), 'glass', rot=(math.radians(-62), 0, 0))
    M.ball((-.55, -2.3, 1.45), (.19, .17, .17), 'paint_dark', seg=10, rings=6)                          # bow gun
    M.rod((-.55, -2.4, 1.46), (-.55, -2.85, 1.47), .035, 'gunmetal', seg=8)
    deck(M, 1.7, 1.66, .95, 5)
    turret_ring(M, -.3, 1.76, .92)
    def cast(z, k, dy=0.0):
        pts = [(-.34, -1.24), (.34, -1.24), (.82, -.86), (1.06, -.1), (.96, .6), (.55, 1.0), (-.55, 1.0), (-.96, .6), (-1.06, -.1), (-.82, -.86)]
        return [(x * k, y * k - .25 + dy, z) for x, y in pts]
    M.loft([cast(1.8, .93), cast(2.05, 1.0), cast(2.45, .86, .04), cast(2.56, .66, .08)], 'paint', .045)
    M.box((0, -1.46, 2.14), (.8, .3, .5), 'paint_dark', bevel=.13)                                      # mantlet
    barrel(M, (0, -1.55, 2.14), (0, -3.85, 2.14), .085, sleeve=.3, brake=False)
    M.rod((0, -3.75, 2.14), (0, -3.85, 2.14), .105, 'paint_dark', seg=12)
    M.rod((-.4, .1, 2.54), (-.4, .1, 2.76), .34, 'paint', seg=14, bevel=.04)                            # cupola
    hatch(M, -.4, .1, 2.76, .25)
    hatch(M, .45, -.1, 2.55, .27)
    for s in (-1, 1):
        for y in (-.55, -.15, .25):
            M.rod((s * .98, y, 2.12), (s * 1.08, y, 2.12), .05, 'gunmetal', seg=6)
    for x in (-1.0, 1.0):
        M.box((x, -2.45, 1.45), (.1, .1, .16), 'gunmetal')
    lamps(M, 1.12, -2.45, 1.5)
    tarp(M, -.8, .8, 3.05, 1.35, .15)
    pennant(M, .7, .5, 2.4, 1.2)
    band(M, 1.48, .2, 1.38, .9, .12)
    finish(M)

MODELS = {f.__name__: f for f in (knight, rider, dragoon, ram, cannon, tank)}

if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name in (args or MODELS):
        reset()
        MODELS[name]()
    print('done')
