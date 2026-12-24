#!/usr/bin/env python3
"""Turns the raw pictures of the mockup test into the images of the concept.

usage: compose.py <raw pictures directory> <images directory>

Writes each step (smaller, 256 colours) and one overview per flow: all steps side by side, portrait above, landscape below.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

RAW, OUT = sys.argv[1], sys.argv[2]
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

# (raw picture, name in images/, caption in the overview)
FLOWS = {
    1: ('Flow 1 "Paint": 6 taps to the first real game, no scrolling (painting not counted)', [
        ('start-p', '1. Start screen'),
        ('setup-random-p', '2. New game: tap "My map"'),
        ('f1-mymaps-p', '3. My maps'),
        ('f1-new-p', '4. New map: size, template'),
        ('f1-editor-p', '5. Paint'),
        ('f1-error-p', '6. "Done" finds a problem'),
        ('setup-mymap-p', '7. Map chosen: Start game'),
        ('play-p', '8. Play'),
    ], [('setup-mymap-l', 'set-up 844x390'), ('f1-editor-l', 'editor 844x390'), ('f1-editor-s', 'editor 800x330'), ('f1-editor-t', '360x640, text 1.3'), ('f1-error-t', '360x640, text 1.3')]),
    2: ('Flow 2 "Shape": 6 taps to the first real game, no scrolling, no painting', [
        ('start-p', '1. Start screen'),
        ('setup-random-p', '2. New game: tap "My map"'),
        ('f1-mymaps-p', '3. My maps: New map'),
        ('f2-shape-p', '4. Shape and sliders'),
        ('f2-starts-p', '5. Tap to move starts'),
        ('f2-error-p', '6. Starts too close'),
        ('f2-touchup-p', '7. Optional stamps'),
        ('setup-island-p', '8. Map chosen: Start game'),
        ('play-island-p', '9. Play'),
    ], [('f2-shape-l', 'shape 844x390'), ('f2-starts-s', 'starts 800x330'), ('f2-confirm-p', 'Back from stamps'), ('f2-error-t', '360x640, text 1.3')]),
    3: ('Flow 3 "Build in the world": 5 taps to the first real game (4 to a test game), no scrolling', [
        ('start-p', '1. Start screen'),
        ('setup-random-p', '2. New game: tap "My map"'),
        ('f1-mymaps-p', '3. My maps: New map'),
        ('f3-editor-p', '4. Paint in the 3D view'),
        ('f3-error-p', '5. A problem blocks "Test"'),
        ('f3-test-p', '6. Test game, back to editor'),
        ('setup-mymap-p', '7. Real game via set-up'),
        ('play-p', '8. Play'),
    ], [('f3-editor-l', 'editor 844x390'), ('f3-editor-s', 'editor 800x330'), ('f3-editor-t', '360x640, text 1.3'), ('play-l', 'play 844x390')]),
}


def load(name):
    return Image.open(os.path.join(RAW, name + '.png')).convert('RGB')


def save(img, path):
    img.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(path, optimize=True)


def step_name(flow, i, raw):
    return f'f{flow}-{i:02d}-{raw.replace("-p", "").replace("f1-", "").replace("f2-", "").replace("f3-", "")}.png'


def overview(flow, title, steps, wide):
    h, gap, pad, cap = 640, 16, 24, 34
    tall = [(load(r).resize((round(load(r).width * h / load(r).height), h), Image.LANCZOS), c) for r, c in steps]
    lh = 300
    low = [(load(r).resize((round(load(r).width * lh / load(r).height), lh), Image.LANCZOS), c) for r, c in wide]
    small_font = ImageFont.truetype(FONT, 16)

    def span(img, caption):
        return max(img.width, int(small_font.getlength(caption))) + gap

    width = max(sum(span(i, c) for i, c in tall), sum(span(i, c) for i, c in low)) + 2 * pad
    height = 2 * pad + 44 + cap + h + 30 + cap + lh
    sheet = Image.new('RGB', (width, height), (236, 236, 232))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, pad), title, font=ImageFont.truetype(FONT, 26), fill=(20, 20, 20))
    y = pad + 44
    for row, size in ((tall, h), (low, lh)):
        x = pad
        for img, caption in row:
            draw.text((x, y), caption, font=ImageFont.truetype(FONT, 16), fill=(20, 20, 20))
            sheet.paste(img, (x, y + cap))
            x += span(img, caption)
        y += cap + size + 30
    save(sheet, os.path.join(OUT, f'0{flow}-overview-flow{flow}.png'))


os.makedirs(OUT, exist_ok=True)
for flow, (title, steps, wide) in FLOWS.items():
    overview(flow, title, steps, wide)
    for i, (raw, _) in enumerate(steps + wide, 1):
        img = load(raw)
        scale = 1.5 / 2
        save(img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS), os.path.join(OUT, step_name(flow, i, raw)))
