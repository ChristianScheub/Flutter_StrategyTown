import math
from figure import *


def caesar():
    bronze, plate = paint(0x9A7B45, .38, .75), paint(0xC3A566, .35, .8)
    red, leather, linen = 0x7E2B28, paint(0x584029), paint(0xD6CCB8)
    cloak(red)
    torso(bronze)
    # muscled cuirass
    for x in (-.22, .22):
        ball((x, -.24, 1.58), (.27, .18, .2), bronze)
        for z in (1.32, 1.16):
            ball((x * .5, -.27, z), (.11, .09, .085), bronze)
    ball((0, -.415, 1.62), .075, plate)
    # tunic, leather strips, sash of command
    loft([(.3, .62, .42), (.95, .48, .34)], paint(red), seg=18)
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


ALL = {'caesar': caesar}
