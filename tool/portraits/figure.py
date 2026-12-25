"""A commander from the hips up, facing the viewer (-y), head at z = 2.35."""
from kit import *

HEAD = 2.35


def head(skin=SKIN, hair=0x4A3426, brows=True, ears=True):
    s = paint(skin)
    loft([(HEAD - .36, .14, .15, 0, -.05), (HEAD - .24, .26, .28, 0, -.02), (HEAD - .02, .31, .33),
          (HEAD + .18, .31, .34, 0, .01), (HEAD + .33, .24, .28, 0, .02), (HEAD + .41, .11, .13, 0, .02)], s, seg=14)
    rod((0, -.32, HEAD + .02), (0, -.40, HEAD - .11), .03, s, .065, seg=6)
    dark, white = paint(0x2A211C), paint(0xD8CFC2)
    for x in (-.115, .115):
        ball((x, -.305, HEAD + .025), (.052, .02, .028), white)
        ball((x + .008, -.325, HEAD + .02), (.026, .012, .026), dark)
        box((x, -.322, HEAD + .055), (.11, .022, .016), paint(0xA87C62), bevel=.004)
        if brows:
            box((x, -.325, HEAD + .085), (.13, .03, .03), paint(hair), rot=(0, x * -45, 0), bevel=.008)
        if ears:
            ball((x * 2.75, 0, HEAD - .02), (.04, .07, .1), s)
    box((0, -.305, HEAD - .2), (.14, .02, .024), paint(0x8E5A4C), bevel=.006)
    rod((0, .02, HEAD - .55), (0, 0, HEAD - .2), .17, s)


def torso(mat, shoulders=.78):
    loft([(0, .52, .35), (.55, .5, .34), (.95, .47, .33), (1.45, .6, .39), (1.72, shoulders * .9, .4),
          (1.86, shoulders * .72, .34), (1.98, .25, .22)], mat, seg=18)


def arms(mat, hand_left=(-.62, -.42, 1.0), hand_right=(.62, -.42, 1.0),
         elbow_left=(-.9, 0, 1.22), elbow_right=(.9, 0, 1.22), cuff=None):
    for side, elbow, hand in ((-1, elbow_left, hand_left), (1, elbow_right, hand_right)):
        limb([(side * .68, 0, 1.7), elbow, hand], [.21, .15, .11], mat)
        if cuff:
            e, h = Vector(elbow), Vector(hand)
            rod(e.lerp(h, .74), e.lerp(h, .93), .135, paint(cuff), .125)
        ball(hand, (.11, .11, .12), paint(SKIN))


def cloak(colour, back=.3):
    loft([(0, .97, .47, 0, back), (1.2, .86, .42, 0, back * .8), (1.78, .84, .35, 0, back * .5),
          (2.0, .34, .28, 0, .08)], paint(colour), seg=16, arc=(-25, 205), thick=.05)


def belt(colour, buckle=0x9A7B45):
    loft([(.93, .485, .345), (1.08, .49, .35)], paint(colour), seg=18)
    box((0, -.355, 1.005), (.16, .05, .13), paint(buckle, .4, .8))
