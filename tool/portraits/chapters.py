"""One function per chapter id of `Campaign.chapters`."""
import math
from figure import *


def caesar():
    bronze, plate = paint(0x8F7445, .62, .45), paint(0xB59A5E, .55, .6)
    red, leather, linen = 0x7E2B28, paint(0x584029), paint(0xD6CCB8)
    cloak(red)
    torso(bronze)
    # a smooth cuirass with the general's medallion
    rod((0, -.375, 1.58), (0, -.415, 1.58), .15, plate, seg=16)
    rod((0, -.405, 1.58), (0, -.44, 1.58), .085, bronze, seg=8)
    ball((0, -.44, 1.58), (.04, .02, .04), plate, sub=1)
    loft([(1.84, .57, .345), (1.9, .46, .3)], plate, seg=18, caps=False, thick=.02)
    # tunic, leather strips, sash of command
    loft([(0, .66, .44), (.95, .48, .34)], paint(red), seg=18)
    for i in range(9):
        a = math.radians(205 + i * 16.25)
        for z, k in ((.74, 1.15), ):
            box((.55 * math.cos(a), .39 * math.sin(a), z), (.12, .05, .42), leather, rot=(0, 0, math.degrees(a) + 90))
            ball((.57 * math.cos(a), .41 * math.sin(a), .54), .04, plate)
    loft([(1.02, .5, .36), (1.12, .5, .36)], paint(0x9E3A32), seg=18)
    ball((0, -.37, 1.07), (.08, .06, .06), paint(0x9E3A32))
    for x in (-.07, .06):
        rod((x * .5, -.38, 1.05), (x * 2, -.45, .76), .035, paint(0x9E3A32), .05)
    arms(linen, hand_right=(.42, -.55, 1.16), elbow_right=(.93, -.08, 1.28), cuff=0x584029)
    for side in (-1, 1):
        loft([(1.62, .25, .27, side * .72, 0), (1.84, .2, .23, side * .68, 0), (1.93, .08, .1, side * .63, 0)], bronze, seg=12)
    # brooch holding the cloak on the shoulder
    ball((-.55, -.3, 1.84), (.11, .07, .11), plate)
    # a scroll of the commentaries in the right hand
    rod((.3, -.67, .98), (.52, -.67, 1.4), .075, linen)
    for p, q in (((.29, -.67, .96), (.31, -.67, 1.0)), ((.51, -.67, 1.38), (.53, -.67, 1.42))):
        rod(p, q, .095, paint(0x75573A))
    ball((.42, -.68, 1.17), (.11, .1, .09), paint(SKIN))
    head(hair=0x6B5540)
    hair = paint(0x6B5540)
    loft([(HEAD + .08, .325, .34, 0, .045), (HEAD + .26, .3, .33, 0, .035), (HEAD + .4, .2, .24, 0, .02),
          (HEAD + .45, .07, .09, 0, .02)], hair, seg=14, arc=(-48, 228), thick=.035, caps=False)
    ball((0, -.04, HEAD + .385), (.22, .27, .075), hair)
    # laurel wreath
    leaf = [paint(0x6E7F3E), paint(0x8A8B45)]
    for i in range(30):
        a = math.radians(-60 + i * 10.3)  # open at the brow
        front = math.sin(a) < -.9
        if front:
            continue
        x, y = .345 * math.cos(a), .365 * math.sin(a) + .02
        z = HEAD + .2 - .06 * math.sin(a)
        ball((x, y, z + (.035 if i % 2 else -.02)), (.085, .025, .04), leaf[i % 2], sub=1,
             rot=(0, 25 if i % 2 else -25, math.degrees(a) + 90))


# Pieces several commanders wear ----------------------------------------------

def hair_cap(colour, down=.08, back=True):
    mat = paint(colour)
    arc = (-48, 228) if back else (-10, 190)
    loft([(HEAD + down, .328, .345, 0, .045), (HEAD + .26, .31, .34, 0, .035), (HEAD + .4, .2, .25, 0, .02),
          (HEAD + .45, .07, .09, 0, .02)], mat, seg=14, arc=arc, thick=.035, caps=False)
    ball((0, -.03, HEAD + .385), (.22, .27, .075), mat)


def moustache(colour, width=.11, droop=0.0):
    for side in (-1, 1):
        rod((side * .01, -.345, HEAD - .145), (side * width, -.31, HEAD - .16 - droop), .032, paint(colour), .014)


def beard(colour, length=.2):
    loft([(HEAD - .36 - length, .07, .06, 0, -.2), (HEAD - .36, .2, .17, 0, -.11), (HEAD - .22, .29, .24, 0, -.07),
          (HEAD - .13, .32, .2, 0, -.02)], paint(colour), seg=14, arc=(160, 380), thick=.04, caps=False)
    ball((0, -.24, HEAD - .34), (.13, .09, .12 + length / 2), paint(colour), sub=1)


def buttons(colour, xs, zs, y=-.385):
    for x in xs:
        for z in zs:
            ball((x, y, z), .038, paint(colour, .35, .8))


def collar(colour):
    loft([(1.95, .24, .22), (2.08, .2, .2)], paint(colour), seg=14, caps=False, thick=.03)


def epaulettes(colour, fringe=True):
    mat = paint(colour, .4, .75)
    for side in (-1, 1):
        ball((side * .66, -.02, 1.86), (.2, .17, .07), mat)
        if fringe:
            for i in range(7):
                a = math.radians(i * 30 - 90) if side > 0 else math.radians(270 - i * 30)
                x, y = side * .66 + .19 * math.cos(a), -.02 + .17 * math.sin(a)
                rod((x, y, 1.85), (x * 1.02, y * 1.05, 1.71), .018, mat)


def rank(colour, count):
    """Shoulder straps that lie on the shoulders, with [count] stars on each."""
    for side in (-1, 1):
        inner, outer = Vector((side * .27, -.13, 2.0)), Vector((side * .74, -.12, 1.9))
        rod(inner, outer, .07, paint(colour), seg=8)
        for i in range(count):
            p = inner.lerp(outer, .9 - i * (.62 / max(count, 4)))
            ball(p + Vector((0, -.066, .018)), (.033, .016, .033), paint(0xC9CED2, .3, .9), sub=1)


def legs_of_coat(colour, to=0, rx=.6):
    loft([(to, rx, .42), (.95, .48, .34)], paint(colour), seg=18)


# The other commanders --------------------------------------------------------

def foundations():
    """A settlement, not a person; tipped towards the shared camera."""
    before = set(bpy.data.objects)
    grass, earth = paint(0x6B7A45), paint(0x6E553C)
    loft([(-.3, .9, .9), (-.05, 1.36, 1.36), (0, 1.36, 1.36)], earth, seg=12)
    loft([(0, 1.34, 1.34), (.05, 1.3, 1.3)], grass, seg=12)
    timber, thatch = paint(0x80603F), paint(0xB59A5B)
    dark, stone = paint(0x2B2420), paint(0x8D857A)

    def hut(x, y, r, h):
        loft([(.04, r, r, x, y), (h, r, r, x, y)], timber, seg=10)
        loft([(h - .03, r * 1.3, r * 1.3, x, y), (h + r * 1.1, .03, .03, x, y)], thatch, seg=10)
        box((x, y - r, .04 + h * .36), (r * .42, .05, h * .68), dark)

    hut(-.45, .35, .34, .46)
    hut(.42, .55, .28, .38)
    hut(.62, -.18, .26, .36)
    # the hall of the founder
    box((-.02, -.12, .28), (.62, .46, .46), paint(0xCBBF9F))
    for side in (-1, 1):
        box((-.02, -.12 + side * .16, .62), (.72, .4, .05), paint(0x8E4A35), rot=(-side * 40, 0, 0))
    box((-.02, -.36, .2), (.16, .04, .3), dark)
    for x in (-.22, .2):
        box((x, -.36, .34), (.09, .03, .11), dark)
    # field, well, fire, palisade, trees
    for i in range(5):
        box((-.78, -.62 + i * .13, .07), (.52, .07, .05), paint(0xC7A24C if i % 2 else 0x9C7F3A))
    loft([(.04, .14, .14, .2, -.72), (.22, .14, .14, .2, -.72)], stone, seg=8)
    for x in (.08, .32):
        rod((x, -.72, .2), (x, -.72, .48), .025, timber)
    loft([(.46, .2, .1, .2, -.72), (.6, .02, .02, .2, -.72)], thatch, seg=8)
    for a in range(20, 161, 7):
        x, y = 1.22 * math.cos(math.radians(a)), 1.22 * math.sin(math.radians(a))
        rod((x, y, 0), (x, y, .34), .05, timber, seg=6)
        rod((x, y, .34), (x, y, .43), .05, timber, .0, seg=6)
    for x, y, h in ((-1.05, .2, .8), (-.9, .55, .62), (1.02, .25, .72), (.92, -.6, .55), (-.2, .85, .66)):
        rod((x, y, 0), (x, y, h * .4), .045, timber)
        loft([(h * .3, .2, .2, x, y), (h * .72, .12, .12, x, y), (h, .01, .01, x, y)], paint(0x4F6638), seg=8)
    # a standard with a plain pennant
    rod((.28, -.2, 0), (.28, -.2, 1.3), .022, timber)
    mesh('pennant', [(.29, -.2, 1.3), (.68, -.2, 1.19), (.29, -.2, 1.08)], [(0, 1, 2)], paint(0x9E3A32))
    bpy.context.view_layer.update()
    pivot = bpy.data.objects.new('tip', None)
    bpy.context.collection.objects.link(pivot)
    for ob in set(bpy.data.objects) - before - {pivot}:
        ob.parent = pivot
    pivot.rotation_euler = (math.radians(24), 0, 0)
    pivot.scale = (.98, .98, .98)
    pivot.location = (0, 0, 1.15)


def alexander():
    linen, gold = 0xD9D0BC, paint(0xC3A566, .35, .8)
    purple = 0x5F3560
    cloak(purple)
    torso(paint(linen))
    legs_of_coat(0x7E3A34)
    for i in range(9):
        a = math.radians(205 + i * 16.25)
        box((.55 * math.cos(a), .39 * math.sin(a), .74), (.12, .05, .42), paint(linen), rot=(0, 0, math.degrees(a) + 90))
    belt(0x9A7B45, 0xC3A566)
    loft([(1.5, .625, .415), (1.6, .66, .425)], gold, seg=18)
    ball((0, -.42, 1.56), (.12, .06, .12), gold)
    for side in (-1, 1):
        box((side * .33, -.3, 1.78), (.17, .14, .4), paint(linen), rot=(-22, side * 14, 0))
        ball((side * .3, -.42, 1.66), .045, gold)
    arms(paint(SKIN), hand_right=(.82, -.45, 1.3), elbow_right=(.98, -.05, 1.24), cuff=0x9A7B45)
    rod((.86, -.53, .2), (.782, -.53, 2.92), .032, paint(0x75573A))
    rod((.782, -.53, 2.92), (.774, -.53, 3.15), .075, paint(0x9AA0A3, .3, .9), .0, seg=6)
    head(hair=0xA87C3F)
    hair = paint(0xA87C3F)
    hair_cap(0xA87C3F, -.02)
    for i in range(26):
        a = math.radians(-40 + i * 10.4)
        ball((.33 * math.cos(a), .34 * math.sin(a) + .06, HEAD + (.02 if i % 2 else -.13)), .085, hair, sub=1)
    for x, z in ((-.19, .34), (-.07, .39), (.07, .37), (.19, .33)):
        ball((x, -.24, HEAD + z), (.095, .09, .07), hair, sub=1)
    loft([(HEAD + .17, .345, .365, 0, .02), (HEAD + .24, .335, .355, 0, .025)], paint(0xE4DDCB), seg=18, caps=False, thick=.02)


def hannibal():
    bronze = paint(0x8C6E3E, .4, .75)
    cloak(0x4B2E55)
    torso(paint(0x6E553C))
    # scale armour
    for row in range(7):
        z = 1.12 + row * .11
        rx = .49 + max(0, z - 1.3) * .36
        ry = .34 + max(0, z - 1.2) * .11
        for i in range(12):
            a = math.radians(200 + i * 12.7 + (row % 2) * 6)
            ball((rx * math.cos(a), ry * math.sin(a), z), (.062, .03, .075), bronze, sub=1, rot=(0, 0, math.degrees(a) + 90))
    legs_of_coat(0x4B2E55)
    for i in range(9):
        a = math.radians(205 + i * 16.25)
        box((.55 * math.cos(a), .39 * math.sin(a), .74), (.12, .05, .42), paint(0x584029), rot=(0, 0, math.degrees(a) + 90))
    belt(0x584029)
    arms(paint(0x4B2E55), hand_right=(.52, -.56, 1.2), elbow_right=(.95, -.1, 1.26), cuff=0x8C6E3E)
    # a curved sword, resting
    rod((.52, -.64, 1.08), (.52, -.64, 1.34), .045, paint(0x584029))
    blade = paint(0xB7BCC0, .3, .9)
    rod((.52, -.64, 1.34), (.6, -.64, 1.72), .05, blade, .085, seg=4)
    rod((.6, -.64, 1.72), (.52, -.64, 2.02), .085, blade, .0, seg=4)
    box((.52, -.64, 1.33), (.19, .09, .05), bronze)
    head(skin=0xB58762, hair=0x241C17)
    beard(0x2B211B, .12)
    moustache(0x2B211B)
    helm = paint(0x9A7B45, .35, .8)
    loft([(HEAD + .16, .36, .38, 0, .02), (HEAD + .36, .32, .34, 0, .03), (HEAD + .56, .18, .2, 0, .04),
          (HEAD + .72, .04, .05, 0, .07)], helm, seg=14)
    loft([(HEAD + .14, .385, .41, 0, .02), (HEAD + .2, .38, .405, 0, .02)], helm, seg=18)
    ball((0, .08, HEAD + .76), .06, helm)
    for side in (-1, 1):
        box((side * .33, -.04, HEAD - .02), (.05, .17, .3), helm, rot=(0, side * 6, 0))


def genghis():
    deel, trim, fur = 0x2F4A66, paint(0xB0873F), paint(0x6A4A2E, 1.0)
    cloak(0x3B2F28, .26)
    torso(paint(deel), shoulders=.76)
    legs_of_coat(deel, rx=.66)
    rod((-.28, -.37, 1.95), (.42, -.4, 1.45), .05, trim)
    rod((.42, -.4, 1.45), (.46, -.37, 1.1), .05, trim)
    loft([(.96, .5, .36), (1.17, .505, .365)], paint(0xA4532F), seg=18)
    box((0, -.37, 1.06), (.2, .05, .15), paint(0xC3A566, .35, .8))
    collar(0x6A4A2E)
    arms(paint(deel), hand_right=(.7, -.5, 1.22), elbow_right=(.96, -.05, 1.24), cuff=0xB0873F)
    # a horn bow, held upright
    wood, string = paint(0x75573A), paint(0xD9D0BC)
    limb([(x, -.6, z) for x, z in ((.62, .55), (.8, .72), (.77, 1.0), (.71, 1.22), (.77, 1.45), (.82, 1.75), (.63, 1.95))],
         (.025, .04, .05, .058, .05, .04, .025), wood)
    rod((.62, -.6, .55), (.63, -.6, 1.95), .008, string)
    head(skin=0xBD8D66, hair=0x2B211B)
    moustache(0x4A4038, .2, .16)
    beard(0x4A4038, .1)
    for side in (-1, 1):
        rod((side * .31, -.04, HEAD - .02), (side * .37, -.08, HEAD - .42), .06, paint(0x2B211B), .03)
    loft([(HEAD + .14, .4, .43, 0, .02), (HEAD + .32, .42, .45, 0, .02)], fur, seg=13)
    loft([(HEAD + .3, .34, .36, 0, .02), (HEAD + .52, .24, .26, 0, .03), (HEAD + .7, .05, .06, 0, .04)], paint(0x8A2F2A), seg=12)
    ball((0, .04, HEAD + .74), .07, paint(0xC3A566, .35, .8))
    for side in (-1, 1):
        box((side * .37, .02, HEAD + .0), (.07, .24, .36), fur, rot=(0, -side * 8, 0))


def frederick():
    blue, red, gold = 0x25355A, 0x9E3A32, 0xC3A566
    cloak(0x1D2944, .24)
    torso(paint(blue), shoulders=.74)
    legs_of_coat(blue, rx=.64)
    box((0, -.34, 1.42), (.3, .1, .9), paint(0xD9CBA0))
    for side in (-1, 1):
        box((side * .24, -.355, 1.55), (.17, .1, .62), paint(red), rot=(0, side * 14, 0))
    buttons(gold, (-.24, .24), (1.35, 1.52, 1.69), y=-.43)
    buttons(gold, (0,), (1.1, 1.27, 1.44, 1.61, 1.78), y=-.4)
    rod((-.5, -.33, 1.86), (.42, -.41, 1.02), .05, paint(0xC9CED2))
    collar(red)
    ball((0, -.24, 1.97), (.1, .07, .12), paint(0xE8E2D4))
    arms(paint(blue), hand_right=(.66, -.5, 1.16), elbow_right=(.92, -.04, 1.26), cuff=red)
    rod((.7, -.6, .25), (.66, -.6, 1.24), .03, paint(0x584029))
    ball((.66, -.6, 1.27), .065, paint(gold, .3, .9))
    head(hair=0xB9B6AE)
    grey = 0xB9B6AE
    hair_cap(grey, -.06)
    for side in (-1, 1):
        rod((side * .34, -.04, HEAD - .02), (side * .35, .06, HEAD - .04), .07, paint(grey))
        rod((side * .32, -.07, HEAD - .15), (side * .34, .05, HEAD - .17), .06, paint(grey))
    # tricorn: three turned-up sides, a point to the front
    felt = paint(0x1F1D1C)
    loft([(HEAD + .2, .34, .37, 0, .02), (HEAD + .46, .26, .28, 0, .02)], felt, seg=12)
    z = HEAD + .22
    tips = [(0, -.62, z), (.6, .3, z + .04), (-.6, .3, z + .04)]
    for i in range(3):
        a, b = Vector(tips[i]), Vector(tips[(i + 1) % 3])
        mid = (a + b) / 2
        inner = Vector((mid.x * .5, mid.y * .5, z))
        outer = inner.lerp(mid, .75) + Vector((0, 0, .24))
        mesh('brim', [a, b, inner], [(0, 1, 2)], felt)
        mesh('flap', [a, b, outer], [(0, 1, 2)], felt)
        rod(a, outer, .022, paint(gold, .35, .8))
        rod(outer, b, .022, paint(gold, .35, .8))


def napoleon():
    green, red, gold = 0x2E4A34, 0x9E3A32, 0xC3A566
    cloak(0x55585C, .28)
    torso(paint(green), shoulders=.74)
    legs_of_coat(0xD9D3C4, rx=.56)
    loft([(1.0, .485, .345), (1.3, .5, .355)], paint(0xD9D3C4), seg=18)
    box((0, -.33, 1.45), (.34, .12, .74), paint(0xD9D3C4))
    for side in (-1, 1):
        box((side * .25, -.355, 1.62), (.14, .1, .56), paint(green), rot=(0, side * 24, 0))
    buttons(gold, (0,), (1.14, 1.3, 1.46), y=-.405)
    collar(red)
    ball((0, -.24, 1.97), (.1, .07, .1), paint(0x1F1D1C))
    ball((-.34, -.45, 1.55), (.075, .03, .075), paint(0xC9CED2, .3, .9), sub=1)
    epaulettes(gold)
    # one hand tucked into the waistcoat
    arms(paint(green), hand_right=(.1, -.45, 1.36), elbow_right=(.9, -.22, 1.2), cuff=red)
    box((.02, -.46, 1.39), (.2, .06, .26), paint(0xD9D3C4), rot=(0, 25, 0))
    head(hair=0x3D2C20)
    hair_cap(0x3D2C20, .0)
    ball((.05, -.28, HEAD + .25), (.12, .08, .05), paint(0x3D2C20), sub=1, rot=(0, 20, 0))
    # bicorne worn sideways
    felt = paint(0x1F1D1C)
    outline = [(-.82, .2), (-.55, .42), (-.26, .6), (0, .66), (.26, .6), (.55, .42), (.82, .2), (.4, .2), (0, .24), (-.4, .2)]
    n = len(outline)
    verts = [(x, y, HEAD + z) for y in (-.3, .24) for x, z in outline]
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    mesh('bicorne', verts, faces, felt)
    for i, colour in enumerate((0x2F4A8A, 0xD9D3C4, 0x9E3A32)):
        ball((.3, -.32 - i * .012, HEAD + .41), (.1 - i * .03, .02, .1 - i * .03), paint(colour))


def ww1():
    blue, gold, leather = 0x6C7F91, 0xC3A566, 0x6B4A2C
    torso(paint(blue), shoulders=.74)
    legs_of_coat(blue)
    belt(leather)
    rod((-.45, -.33, 1.85), (.38, -.37, 1.05), .045, paint(leather))
    buttons(gold, (0,), (1.25, 1.42, 1.59, 1.76), y=-.4)
    for side in (-1, 1):
        box((side * .25, -.37, 1.36), (.22, .05, .18), paint(0x61737F))
        box((side * .25, -.385, 1.73), (.23, .04, .05), paint(0x61737F))
    for i, c in enumerate((0x9E3A32, 0xD9D3C4, 0x2F4A8A, 0xB0873F)):
        box((-.37 + i * .075, -.405, 1.68), (.07, .02, .07), paint(c))
    collar(blue)
    arms(paint(blue), hand_right=(.46, -.55, 1.2), elbow_right=(.93, -.08, 1.28))
    rank(0x61737F, 3)
    # the marshal's baton
    rod((.24, -.64, 1.06), (.68, -.6, 1.36), .055, paint(0x25355A))
    for a, b in (((.24, -.64, 1.06), (.31, -.633, 1.108)), ((.61, -.607, 1.312), (.68, -.6, 1.36))):
        rod(a, b, .068, paint(gold, .3, .9))
    head(hair=0xA9A49B)
    hair_cap(0xA9A49B, .0)
    moustache(0xC9C4BA, .19, .07)
    # kepi
    loft([(HEAD + .19, .345, .365, 0, .02), (HEAD + .34, .34, .36, 0, .02)], paint(0x25355A), seg=18)
    loft([(HEAD + .34, .34, .36, 0, .02), (HEAD + .55, .3, .32, 0, .06)], paint(blue), seg=18)
    for k in (.23, .29):
        loft([(HEAD + k, .355, .375, 0, .02), (HEAD + k + .025, .355, .375, 0, .02)], paint(gold, .35, .8), seg=18, caps=False)
    loft([(HEAD + .16, .39, .44, 0, -.02), (HEAD + .21, .34, .37, 0, .02)], paint(0x1F1D1C, .4), seg=18, arc=(215, 325), caps=False, thick=.02)


def ww2():
    olive, khaki, gold = 0x626645, 0x9C8B68, 0xB0934F
    torso(paint(olive), shoulders=.74)
    legs_of_coat(0x857A58, rx=.52)
    belt(0x555A41)
    # short field jacket over shirt and tie
    mesh('shirt', [(-.19, -.36, 1.95), (.19, -.36, 1.95), (0, -.415, 1.5)], [(0, 1, 2)], paint(khaki))
    rod((0, -.385, 1.93), (0, -.425, 1.56), .045, paint(0x6E6449), .06, seg=6)
    for side in (-1, 1):
        rod((side * .2, -.34, 1.95), (0, -.42, 1.48), .045, paint(0x555A41))
        box((side * .29, -.375, 1.42), (.22, .05, .2), paint(0x555A41))
        box((side * .29, -.39, 1.54), (.24, .05, .06), paint(olive))
    buttons(gold, (0,), (1.15, 1.32), y=-.4)
    for row, colours in enumerate(((0x9E3A32, 0x2F4A8A, 0xD9D3C4, 0x9E3A32), (0x2F4A8A, 0xB0873F, 0x4F6638, 0x9E3A32))):
        for i, c in enumerate(colours):
            box((-.4 + i * .08, -.41, 1.67 - row * .055), (.075, .02, .05), paint(c))
    collar(khaki)
    rank(0x555A41, 5)
    arms(paint(olive), hand_right=(.34, -.57, 1.22), elbow_right=(.93, -.12, 1.28), hand_left=(-.34, -.57, 1.22),
         elbow_left=(-.93, -.12, 1.28), cuff=0x555A41)
    # field glasses in both hands
    black = paint(0x2F3230, .5)
    for x in (-.14, .14):
        rod((x, -.62, 1.14), (x, -.68, 1.42), .11, black, .08)
        ball((x, -.69, 1.43), (.065, .045, .045), paint(0x8FA7B0, .15, .4))
    box((0, -.65, 1.28), (.14, .06, .08), black)
    head(hair=0xB89C74)
    hair_cap(0xB89C74, .0, back=False)
    # peaked cap
    loft([(HEAD + .2, .34, .36, 0, .02), (HEAD + .34, .345, .365, 0, .02)], paint(0x46492F), seg=18)
    loft([(HEAD + .34, .345, .365, 0, .02), (HEAD + .47, .46, .46, 0, .02), (HEAD + .55, .4, .4, 0, .05)], paint(olive), seg=18)
    loft([(HEAD + .17, .42, .48, 0, -.02), (HEAD + .23, .34, .37, 0, .02)], paint(0x4A3020, .35), seg=18, arc=(212, 328), caps=False, thick=.02)
    ball((0, -.385, HEAD + .41), (.085, .03, .075), paint(gold, .3, .9), sub=1)


def modern():
    green, dark, sand = 0x4E5B52, paint(0x2F3230), 0x8A8266
    torso(paint(green), shoulders=.7)
    legs_of_coat(green, rx=.52)
    belt(0x2F3230, 0x6E736F)
    # load vest
    loft([(1.12, .515, .37), (1.6, .62, .415), (1.72, .6, .4)], paint(sand), seg=18, arc=(196, 344), thick=.04)
    for side in (-1, 1):
        box((side * .34, -.31, 1.8), (.16, .12, .34), paint(sand), rot=(-24, side * 10, 0))
        box((side * .24, -.43, 1.3), (.22, .1, .24), paint(0x756E55))
    box((-.27, -.43, 1.63), (.15, .1, .24), dark)
    rod((-.32, -.45, 1.73), (-.34, -.45, 1.98), .016, dark)
    collar(green)
    arms(paint(green), hand_right=(.33, -.6, 1.2), elbow_right=(.9, -.14, 1.26), cuff=0x3F4A43)
    rank(0x3F4A43, 2)
    # tablet with a map
    box((.36, -.69, 1.33), (.52, .05, .38), dark, rot=(-14, -10, 0))
    box((.36, -.72, 1.335), (.44, .02, .3), paint(0x3E6E86, .3), rot=(-14, -10, 0))
    for x, z, c in ((.25, 1.38, 0x8AA06A), (.42, 1.29, 0x8AA06A), (.46, 1.42, 0xD9D3C4)):
        ball((x, -.74, z), (.06, .012, .035), paint(c), sub=1)
    ball((.14, -.72, 1.24), (.07, .06, .1), paint(0xA9744F))
    skin, hair = 0xA9744F, 0x231A16
    head(skin=skin, hair=hair)
    hair_cap(hair, -.1)
    ball((.05, .34, HEAD - .12), (.19, .18, .18), paint(hair))
    for side in (-1, 1):
        ball((side * .29, -.02, HEAD + .04), (.07, .17, .2), paint(hair))
    # beret
    wine = paint(0x6E2A33)
    loft([(HEAD + .22, .35, .37, 0, .02), (HEAD + .28, .355, .375, 0, .02)], dark, seg=18)
    ball((.07, .02, HEAD + .38), (.45, .43, .14), wine, rot=(0, 12, 0))
    ball((-.17, -.34, HEAD + .31), (.045, .025, .06), paint(0xC9CED2, .3, .9), sub=1)
    # headset
    rod((-.34, .0, HEAD - .02), (-.3, -.22, HEAD - .2), .016, dark)
    rod((-.3, -.22, HEAD - .2), (-.13, -.35, HEAD - .21), .016, dark)
    ball((-.12, -.355, HEAD - .21), .032, dark)
    ball((-.34, .0, HEAD - .01), (.06, .09, .11), dark)


ALL = {f.__name__: f for f in (foundations, alexander, hannibal, caesar, genghis, frederick, napoleon, ww1, ww2, modern)}
