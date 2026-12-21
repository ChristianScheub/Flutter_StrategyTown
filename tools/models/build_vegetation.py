"""Builds the vegetation models (spruces, pine, oaks, birches, bushes, grass, reed, ferns, flowers,
rocks, snow versions) with procedural textures and exports glb.
Run: python3 build_vegetation.py -- <out dir> [name-prefix ...]
Units: 1 = one map tile. Every model stands on y = 0, centred on its origin.

Foliage is built from many alpha-masked cards (a texture of a leaf sprig, a needle spray, a grass
tuft). Leaf materials are double sided (cut off by alpha), and the card normals point away from the crown centre, which gives a soft, volumetric shading."""
import colorsys, json, math, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from modelkit import *
import modelkit
from mathutils import Vector

# ------------------------------------------------------------------ small helpers
SEED = 7
def rnd(seed): return np.random.default_rng(seed)

def tnoise(res_h, res_w, ch, cw, seed):
    """Tileable value noise with ch x cw cells, resized to res_h x res_w."""
    g = rnd(seed).random((ch, cw)).astype(np.float32)
    big = np.tile(g, (3, 3))
    im = Image.fromarray((big * 255).astype(np.uint8)).resize((res_w * 3, res_h * 3), Image.BICUBIC)
    a = np.asarray(im, np.float32) / 255
    return a[res_h:2 * res_h, res_w:2 * res_w]
def tfbm(res_h, res_w, ch, cw, seed, octv=5):
    t = np.zeros((res_h, res_w), np.float32); a = .5; tot = 0
    for i in range(octv):
        t += a * tnoise(res_h, res_w, ch * 2 ** i, cw * 2 ** i, seed + 31 * i); tot += a; a *= .5
    return t / tot

def to_jpg(name, q=90):
    """Opaque colour/normal textures are stored as JPEG in the glb (smaller files)."""
    for s in ('c', 'n'):
        p = f'{modelkit.TEX}/{name}_{s}.png'
        Image.open(p).convert('RGB').save(p[:-4] + '.jpg', quality=q)

def bleed(rgb, alpha, iters=6):
    """Spread the colour of covered pixels into the transparent ones (no dark fringe when filtered)."""
    cov = alpha > 8
    rgb = rgb.copy()
    for _ in range(iters):
        acc = np.zeros_like(rgb); cnt = np.zeros(cov.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0: continue
                c2 = np.roll(np.roll(cov, dy, 0), dx, 1)
                acc += np.roll(np.roll(rgb, dy, 0), dx, 1) * c2[..., None]; cnt += c2
        fill = (~cov) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][:, None]
        cov = cov | fill
    return rgb

def save_rgba(name, img):
    """img: PIL RGBA, drawn at high resolution; writes the final PNG with bled colour."""
    a = np.asarray(img, np.float32)
    rgb = bleed(a[..., :3], a[..., 3])
    out = np.concatenate([rgb, a[..., 3:4]], -1).astype(np.uint8)
    Image.fromarray(out, 'RGBA').save(f'{modelkit.TEX}/{name}.png', optimize=True)

def hsv(h, s, v): return tuple(int(255 * c) for c in colorsys.hsv_to_rgb(h % 1, min(1, max(0, s)), min(1, max(0, v))))

# ------------------------------------------------------------------ opaque textures
def tex_bark(name, base, dark, seed, ridge_cells=(5, 28), horiz=False, spots=0.0):
    H, W = 512, 256
    f = tfbm(H, W, 3, 6, seed, 4)
    cw = ridge_cells[1]
    n1 = tnoise(H, W, 4, cw, seed + 5); n2 = tnoise(H, W, 9, cw * 2, seed + 9)
    ridge = 1 - np.abs(n1 * .65 + n2 * .35 - .5) * 2
    ridge = np.clip(ridge, 0, 1) ** 1.6
    c0 = col(base); c1 = col(dark)
    t = np.clip(ridge * .8 + (f - .5) * .5, 0, 1)[..., None]
    img = c1 * (1 - t) + c0 * t
    img *= (.85 + .3 * tnoise(H, W, 40, 20, seed + 3))[..., None]
    h = ridge * .8 + f * .2
    if spots:  # birch: dark horizontal marks on pale bark
        m = tnoise(H, W, 26, 3, seed + 12) * .7 + tnoise(H, W, 60, 8, seed + 13) * .3
        mark = np.clip((m - (1 - spots)) * 9, 0, 1)[..., None]
        img = img * (1 - mark) + col(0x1f1c1a) * mark
        h = h * (1 - mark[..., 0] * .6)
    save(name, np.clip(img, 0, 1), h, 1.3)
    to_jpg(name)

def tex_rock(name, base, seed, strata=True, moss=False, lichen=0.0):
    R2 = 512
    f = tfbm(R2, R2, 4, 4, seed, 6)
    f2 = tfbm(R2, R2, 10, 10, seed + 50, 4)
    ys = np.linspace(0, 1, R2, dtype=np.float32)[:, None]
    wob = tnoise(R2, R2, 3, 3, seed + 7) * .08
    band = .5 + .5 * np.sin((ys + wob) * 2 * np.pi * 7 + f * 3)
    crack = np.abs(tfbm(R2, R2, 5, 5, seed + 20, 4) - .5)
    crack = np.clip(1 - crack * 22, 0, 1) ** 3
    grain = tnoise(R2, R2, 128, 128, seed + 22)
    c = col(base)[None, None, :] * (.62 + .55 * f)[..., None]
    if strata: c *= (.88 + .2 * band)[..., None]
    c *= (1 - crack * .35)[..., None]
    c *= (.82 + .2 * f2 + .16 * grain)[..., None]
    if lichen:
        m = np.clip((tfbm(R2, R2, 14, 14, seed + 60, 3) - (1 - lichen)) * 8, 0, 1)[..., None]
        c = c * (1 - m * .7) + col(0x9aa86a) * m * .7
    if moss:
        m = np.clip((tfbm(R2, R2, 6, 6, seed + 70, 4) - .35) * 5, 0, 1)[..., None]
        mc = col(0x4d7a2a)[None, None, :] * (.7 + .6 * f2)[..., None]
        c = c * (1 - m) + mc * m
    h = .5 * f + .25 * f2 - crack * .35 + (.1 * band if strata else 0)
    save(name, np.clip(c, 0, 1), h, 2.0)
    to_jpg(name)

def tex_moss(name, seed):
    f = tfbm(512, 512, 8, 8, seed, 5); f2 = tfbm(512, 512, 24, 24, seed + 4, 3)
    c = col(0x5f8f2c)[None, None, :] * (.7 + .4 * f)[..., None]
    c = c * (.9 + .16 * f2)[..., None] + col(0xaac060)[None, None, :] * (np.clip(f2 - .65, 0, 1) * .8)[..., None]
    save(name, np.clip(c, 0, 1), f2 * .8 + f * .2, 2.5); to_jpg(name)

def tex_snow(name, seed):
    f = tfbm(512, 512, 8, 8, seed, 5)
    c = col(0xf2f6fb)[None, None, :] * (.9 + .12 * f)[..., None]
    c[..., 2] = np.minimum(1, c[..., 2] + .02)
    save(name, np.clip(c, 0, 1), f * .6, 1.0); to_jpg(name)

# ------------------------------------------------------------------ alpha textures (cards)
SS = 3  # supersampling for the drawn cards

def new_canvas(w, h): return Image.new('RGBA', (w * SS, h * SS), (0, 0, 0, 0))
def finish_canvas(img, w, h, name, shade_base=0.0):
    img = img.resize((w, h), Image.LANCZOS)
    if shade_base:  # darker towards the bottom (stem side): baked ambient occlusion
        a = np.asarray(img, np.float32)
        ys = np.linspace(1, 0, h, dtype=np.float32)[:, None, None]  # 1 at the bottom
        a[..., :3] *= (1 - shade_base * ys ** 1.6)
        img = Image.fromarray(a.astype(np.uint8), 'RGBA')
    save_rgba(name, img)

def leaf_poly(kind, L, W, n=22):
    """Outline of a leaf pointing +x from the origin, length L, max width W."""
    ts = np.linspace(0, 1, n)
    if kind == 'oak':
        w = np.sin(np.pi * ts ** .85) ** .7 * (1 + .22 * np.sin(ts * 6.5 * np.pi))
    elif kind == 'birch':
        w = np.sin(np.pi * ts ** .7) ** .8 * (1 - .25 * ts) * (1 + .07 * np.sin(ts * 40))
    elif kind == 'holly':
        w = np.sin(np.pi * ts ** .8) ** .7 * (1 + .18 * np.sign(np.sin(ts * 9 * np.pi)))
    else:  # ovate
        w = np.sin(np.pi * ts ** .78) ** .85
    top = [(t * L, w_ * W / 2) for t, w_ in zip(ts, w)]
    bot = [(t * L, -w_ * W / 2) for t, w_ in zip(ts[::-1], w[::-1])]
    return top + bot

def draw_leaf(img, x, y, ang, L, W, rgb, kind, vein=0.16, r=None):
    """Draws one leaf with a midrib and side veins at (x, y), turned by ang (radians, image coords)."""
    ca, sa = math.cos(ang), math.sin(ang)
    def tr(p): return (x + p[0] * ca - p[1] * sa, y + p[0] * sa + p[1] * ca)
    d = ImageDraw.Draw(img)
    pts = [tr(p) for p in leaf_poly(kind, L, W)]
    base = tuple(rgb)
    d.polygon(pts, fill=base + (255,))
    # lighter half and a darker rim give some form without an outline
    lit = tuple(min(255, int(c * 1.14 + 6)) for c in base)
    half = [tr(p) for p in leaf_poly(kind, L, W) if p[1] >= 0]
    if len(half) > 2: d.polygon(half, fill=lit + (255,))
    vc = tuple(min(255, int(c * (1 + vein * 1.7))) for c in base)
    d.line([tr((L * .03, 0)), tr((L * .95, 0))], fill=vc + (255,), width=max(1, int(W * .07)))
    for k in range(1, 6):
        t = k / 6.5
        for sgn in (-1, 1):
            d.line([tr((t * L, 0)), tr(((t + .16) * L, sgn * W * .38 * math.sin(math.pi * min(1, t + .05))))], fill=vc + (255,), width=max(1, int(W * .035)))

def tex_leafsprig(name, tone, kind='ovate', seed=1, size=512, nleaf=16, lscale=1.0, flowers=None):
    """A twig with leaves, stem at the bottom centre; tone = (h, s, v) base colour."""
    r = rnd(seed); S = size * SS
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    # twig (a curved main axis, with side stems)
    axis = [(S * (.5 + .03 * math.sin(i * .9 + seed)), S * (1 - i / 10 * .95)) for i in range(11)]
    wood = hsv(.07, .55, .32)
    d.line(axis, fill=wood + (255,), width=int(S * .014))
    leaves = []
    for i in range(nleaf):
        t = .1 + .88 * i / nleaf
        ax, ay = axis[int(t * 10)]
        side = -1 if i % 2 else 1
        ang = -math.pi / 2 + side * (r.uniform(.5, 1.2)) + r.normal(0, .12)
        if i > nleaf - 3: ang = -math.pi / 2 + r.normal(0, .25)
        L = S * (.30 - .12 * t + r.normal(0, .02)) * lscale; W = L * (.52 if kind != 'birch' else .62)
        leaves.append((ax, ay, ang, L, W))
        d.line([(ax, ay), (ax + math.cos(ang) * L * .12, ay + math.sin(ang) * L * .12)], fill=wood + (255,), width=int(S * .008))
    for (ax, ay, ang, L, W) in sorted(leaves, key=lambda a: -a[1]):
        h, s, v = tone[r.integers(len(tone))] if isinstance(tone, list) else tone
        rgb = hsv(h + r.normal(0, .012), s + r.normal(0, .06), v * r.uniform(.78, 1.18))
        draw_leaf(img, ax + math.cos(ang) * L * .12, ay + math.sin(ang) * L * .12, ang, L, W, rgb, kind)
    if flowers:  # a few small blossoms
        for _ in range(flowers['n']):
            x, y = r.uniform(.2, .8) * S, r.uniform(.12, .8) * S
            rad = S * r.uniform(.022, .035)
            for k in range(5):
                a = k * 2 * math.pi / 5 + r.uniform(0, 1)
                px, py = x + math.cos(a) * rad, y + math.sin(a) * rad
                d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=flowers['col'] + (255,))
            d.ellipse([x - rad * .5, y - rad * .5, x + rad * .5, y + rad * .5], fill=(240, 200, 70, 255))
    img = img.filter(ImageFilter.GaussianBlur(.6 * SS / 3)) if False else img
    finish_canvas(img, size, size, name, shade_base=.18)

def tex_spray(name, tone, seed=2, w=256, h=512, snow=False, pine=False):
    """A needle spray (spruce) or a needle fan (pine), the twig runs from the bottom centre upwards."""
    r = rnd(seed); W, H = w * SS, h * SS
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    stem = hsv(.07, .5, .28)
    if pine:
        # a bundle of long needles that fan out from the bottom
        for i in range(70):
            a = -math.pi / 2 + r.normal(0, .42)
            L = H * r.uniform(.55, .95) * (1 - .35 * abs(a + math.pi / 2))
            x0, y0 = W / 2 + r.normal(0, W * .03), H * .98
            pts = [(x0 + math.cos(a + bend) * L * t, y0 + math.sin(a + bend) * L * t) for t in np.linspace(0, 1, 6) for bend in [.12 * math.sin(i)] ]
            hh, ss, vv = tone
            c = hsv(hh + r.normal(0, .01), ss, vv * (.75 + .5 * (L / H)))
            d.line(pts, fill=c + (255,), width=int(W * .018))
        d.line([(W / 2, H), (W / 2, H * .9)], fill=stem + (255,), width=int(W * .03))
    else:
        top = H * .04
        d.line([(W / 2, H), (W / 2, top)], fill=stem + (255,), width=int(W * .018))
        n = 46
        for i in range(n):
            t = i / n  # 0 at the bottom
            y = H * (.97 - t * .91)
            reach = W * .5 * (.28 + .72 * math.sin(math.pi * min(1, .12 + t * .95)) ** .7) * (1 - .45 * t)
            for sgn in (-1, 1):
                for k in range(2):
                    a = -math.pi / 2 + sgn * r.uniform(.75, 1.2)
                    L = reach * r.uniform(.8, 1.15) / math.sin(abs(a + math.pi / 2) + .6)
                    L = min(L, W * .5 * 1.05)
                    x0, y0 = W / 2, y + r.normal(0, H * .004)
                    p1 = (x0 + math.cos(a) * L * .5, y0 + math.sin(a) * L * .5 + L * .05)
                    p2 = (x0 + math.cos(a) * L, y0 + math.sin(a) * L + L * .16)
                    hh, ss, vv = tone
                    c = hsv(hh + r.normal(0, .01), ss + r.normal(0, .04), vv * (.55 + .55 * t + r.normal(0, .06)))
                    d.line([(x0, y0), p1, p2], fill=c + (255,), width=int(W * .030))
    if snow:
        # snow lies on the upper side of the needle mass: pixels whose neighbours above are empty
        a = np.asarray(img, np.float32); al = a[..., 3] > 128
        top = np.zeros_like(al)
        for k in range(2, 16 * SS):
            top |= al & ~np.roll(al, k, 0)
        top = np.asarray(Image.fromarray((top * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3 * SS | 1)), np.float32) > 100
        top &= al
        thick = tfbm(H, W, 8, 4, seed + 3, 3) > .22
        m = (top & thick)[..., None]
        sc = np.array([240, 245, 252], np.float32) * (.93 + .1 * tnoise(H, W, 30, 15, seed + 4))[..., None]
        a[..., :3] = np.where(m, sc, a[..., :3])
        img = Image.fromarray(a.astype(np.uint8), 'RGBA')
    finish_canvas(img, w, h, name, shade_base=.28)

def tex_blades(name, tone, seed=3, w=256, h=384, n=10, reed=False, flower=None, dry=0.0):
    """Tall grass blades (or reed with seed heads / flower stems) rising from the bottom."""
    r = rnd(seed); W, H = w * SS, h * SS
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    for i in range(n):
        x0 = W * (.12 + .76 * (i + r.uniform(0, 1)) / n)
        top = H * r.uniform(.05, .45 if not reed else .25) if not flower else H * r.uniform(.22, .5)
        lean = r.normal(0, W * .12)
        width = W * r.uniform(.03, .055) * (1.2 if reed else 1)
        hh, ss, vv = tone
        dryn = r.random() < dry
        for seg in range(14):
            t0, t1 = seg / 14, (seg + 1) / 14
            def P(t):
                return (x0 + lean * t * t + math.sin(t * 2 + i) * W * .01, H - (H - top) * t)
            p0, p1 = P(t0), P(t1)
            wd = width * (1 - t0) ** .8 if not flower else width * .35
            c = hsv(hh + (.06 if dryn else 0) + r.normal(0, .008), ss * (.7 if dryn else 1), vv * (.6 + .5 * t0) * (1.1 if dryn else 1))
            d.polygon([(p0[0] - wd, p0[1]), (p0[0] + wd, p0[1]), (p1[0] + wd * .85, p1[1]), (p1[0] - wd * .85, p1[1])], fill=c + (255,))
            if wd > width * .5 and not flower:
                d.line([p0, p1], fill=hsv(hh, ss * .8, vv * (.78 + .5 * t0)) + (255,), width=max(1, int(width * .12)))
        px, py = x0 + lean, top
        if reed and i % 3 == 0:  # brown seed head
            d.ellipse([px - W * .025, py - H * .08, px + W * .025, py + H * .02], fill=hsv(.07, .7, .32) + (255,))
        if flower:
            fc = flower[i % len(flower)]
            rad = W * r.uniform(.035, .055)
            for k in range(8):
                a = k * math.pi / 4 + r.uniform(0, .3)
                d.ellipse([px + math.cos(a) * rad * .9 - rad * .62, py + math.sin(a) * rad * .9 - rad * .62, px + math.cos(a) * rad * .9 + rad * .62, py + math.sin(a) * rad * .9 + rad * .62], fill=fc + (255,))
            d.ellipse([px - rad * .5, py - rad * .5, px + rad * .5, py + rad * .5], fill=(235, 190, 40, 255))
    finish_canvas(img, w, h, name, shade_base=.4)

def tex_fern(name, tone, seed=4, size=512):
    """A fern frond (pinnate), stem from the bottom centre."""
    r = rnd(seed); S = size * SS
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
    hh, ss, vv = tone
    stem = hsv(hh - .02, ss * .8, vv * .55)
    d.line([(S / 2, S), (S / 2, S * .04)], fill=stem + (255,), width=int(S * .014))
    n = 15
    for i in range(n):
        t = i / n
        y = S * (.96 - .88 * t)
        L = S * .46 * math.sin(math.pi * min(1, .2 + t * .85)) ** .8 * (1 - .25 * t)
        for sgn in (-1, 1):
            a = -math.pi / 2 + sgn * (1.12 - .35 * t)
            c = hsv(hh + r.normal(0, .01), ss, vv * (.6 + .5 * t + r.normal(0, .05)))
            ex, ey = S / 2 + math.cos(a) * L, y + math.sin(a) * L
            # a small leaflet: narrow lens shape
            mx, my = (S / 2 + ex) / 2, (y + ey) / 2
            nx, ny = -(ey - y), (ex - S / 2); nl = math.hypot(nx, ny) or 1
            wd = L * .075
            d.polygon([(S / 2, y), (mx + nx / nl * wd, my + ny / nl * wd), (ex, ey), (mx - nx / nl * wd, my - ny / nl * wd)], fill=c + (255,))
            d.line([(S / 2, y), (ex, ey)], fill=hsv(hh, ss * .7, vv * (.8 + .3 * t)) + (255,), width=max(1, int(S * .004)))
    finish_canvas(img, size, size, name, shade_base=.3)

# ------------------------------------------------------------------ geometry accumulator
class Acc:
    """Collects vertices, per-vertex normals and uvs, faces and one material index per face."""
    def __init__(self): self.v = []; self.n = []; self.uv = []; self.f = []; self.m = []
    def add(self, verts, norms, uvs, faces, mi):
        b = len(self.v)
        self.v += [tuple(x) for x in verts]; self.n += [tuple(x) for x in norms]; self.uv += uvs
        for f in faces: self.f.append(tuple(b + i for i in f)); self.m.append(mi)
    def count(self): return len(self.f)  # polygons; all are triangles here

def unit(v):
    v = Vector(v); l = v.length
    return v / l if l > 1e-9 else Vector((0, 0, 1))

def card(acc, mi, p, d, L, W, up=(0, 0, 1), fold=.18, droop=0.0, crown=None, round_k=.8, roll=0.0, uv=(0, 0, 1, 1), flat_k=0.0):
    """A bent card from p along d. Both sides are emitted. Normals point away from `crown`
    (centre of the foliage mass) when given, blended with the card normal by (1 - round_k)."""
    p = Vector(p); d = unit(d); up = Vector(up)
    s = d.cross(up)
    if s.length < 1e-4: s = Vector((1, 0, 0))
    s = s.normalized()
    n = s.cross(d).normalized()
    if roll:
        c, si = math.cos(roll), math.sin(roll)
        s, n = s * c + n * si, n * c - s * si
    tipc = p + d * L + Vector((0, 0, -droop * L))
    verts = [p - s * W * .5, p + n * fold * W, p + s * W * .5,
             tipc - s * W * .5, tipc + n * fold * W * .6, tipc + s * W * .5]
    u0, v0, u1, v1 = uv
    uvs = [(u0, v0), ((u0 + u1) / 2, v0), (u1, v0), (u0, v1), ((u0 + u1) / 2, v1), (u1, v1)]
    faces = [(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4)]
    norms = []
    for v in verts:
        g = n
        if crown is not None:
            o = unit(v - Vector(crown))
            g = unit(o * round_k + n * (1 - round_k) * (1 if o.dot(n) >= 0 else -1))
            g = unit(g + Vector((0, 0, .15)))
        norms.append(g)
    acc.add(verts, norms, uvs, faces, mi)

def tube(acc, mi, pts, radii, sides=5, vscale=2.0, uround=1.0, cap_top=False):
    """A tapered tube along the points (list of Vector); smooth normals, uv around and along."""
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); t = unit(t)
        a = Vector((1, 0, 0)) if abs(t.x) < .9 else Vector((0, 1, 0))
        u = unit(t.cross(a)); w = t.cross(u).normalized()
        rings.append((p, u, w))
    verts = []; norms = []; uvs = []; faces = []
    dist = 0
    for i, (p, u, w) in enumerate(rings):
        if i: dist += (pts[i] - pts[i - 1]).length
        for k in range(sides + 1):
            a = 2 * math.pi * k / sides
            nrm = u * math.cos(a) + w * math.sin(a)
            verts.append(p + nrm * radii[i]); norms.append(nrm); uvs.append((k / sides * uround, dist * vscale))
    for i in range(len(pts) - 1):
        for k in range(sides):
            a = i * (sides + 1) + k; b = a + 1; c = a + sides + 1; dd = c + 1
            faces.append((a, b, dd)); faces.append((a, dd, c))
    if cap_top:
        p, u, w = rings[-1]; ci = len(verts)
        verts.append(p); norms.append(unit(pts[-1] - pts[-2])); uvs.append((.5, dist * vscale))
        for k in range(sides):
            faces.append((ci, (len(pts) - 1) * (sides + 1) + k + 1, (len(pts) - 1) * (sides + 1) + k))
    acc.add(verts, norms, uvs, faces, mi)

def curve(p0, p1, bend, n=5):
    """Points from p0 to p1 bowed sideways by `bend` (a Vector)."""
    p0 = Vector(p0); p1 = Vector(p1)
    return [p0 + (p1 - p0) * t + Vector(bend) * math.sin(math.pi * t) for t in np.linspace(0, 1, n)]

# ------------------------------------------------------------------ materials, object, export
def tmat(name, c, n=None, rough=.9, alpha=False):
    """c, n: file names in modelkit.TEX (with extension)."""
    if name in modelkit.MATS: return modelkit.MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value = rough
    if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value = .15
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{modelkit.TEX}/{c}'); t.image.colorspace_settings.name = 'sRGB'
    nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    if alpha:
        t.image.alpha_mode = 'STRAIGHT'; m.use_backface_culling = False
        nt.links.new(t.outputs['Alpha'], b.inputs['Alpha'])
    if n:
        ni = nt.nodes.new('ShaderNodeTexImage'); ni.image = bpy.data.images.load(f'{modelkit.TEX}/{n}'); ni.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value = 1.0
        nt.links.new(ni.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    modelkit.MATS[name] = m
    return m

def make_obj(name, acc, mats):
    me = bpy.data.meshes.new(name)
    me.from_pydata(acc.v, [], acc.f)
    me.uv_layers.new(name='UVMap')
    vi = np.zeros(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi)
    me.uv_layers[0].data.foreach_set('uv', np.asarray(acc.uv, np.float32)[vi].ravel())
    me.polygons.foreach_set('material_index', np.asarray(acc.m, np.int32))
    for m in mats: me.materials.append(m)
    me.update()
    me.normals_split_custom_set_from_vertices([tuple(x) for x in acc.n])
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob

def patch_glb(path, mask_prefixes=('leaf',)):
    """Sets alphaMode MASK (cutoff 0.5) and doubleSided on the leaf materials, single sided for the rest."""
    data = open(path, 'rb').read()
    magic, ver, total = struct.unpack('<4sII', data[:12])
    clen, ctype = struct.unpack('<II', data[12:20])
    js = json.loads(data[20:20 + clen].decode())
    for m in js.get('materials', []):
        if m['name'].startswith(mask_prefixes):
            m['alphaMode'] = 'MASK'; m['alphaCutoff'] = .5; m['doubleSided'] = True
        else:
            m.pop('doubleSided', None)
    raw = json.dumps(js, separators=(',', ':')).encode()
    raw += b' ' * (-len(raw) % 4)
    rest = data[20 + clen:]
    out = struct.pack('<4sII', magic, ver, 12 + 8 + len(raw) + len(rest)) + struct.pack('<II', len(raw), ctype) + raw + rest
    open(path, 'wb').write(out)

STATS = {}
def export_obj(ob, name):
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    path = f'{modelkit.OUT}/{name}.glb'
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
                              export_image_format='AUTO', export_normals=True, export_texcoords=True)
    patch_glb(path)
    me = ob.data
    xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; zs = [v.co.z for v in me.vertices]
    STATS[name] = dict(tris=len(me.polygons), leaf=round(sum(q.area for q in me.polygons if q.material_index == 1), 2), size=os.path.getsize(path) // 1024, w=(round(max(xs) - min(xs), 2), round(max(ys) - min(ys), 2)), h=round(max(zs), 2))
    print(name, STATS[name])

# ------------------------------------------------------------------ plant builders
Z = Vector((0, 0, 1))
def polar(az, el): return Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))
def randdir(r):
    v = Vector(r.normal(0, 1, 3)); return v.normalized()

def veg_mats(bark, tex, lod=False):
    """Bark and leaf materials. The far versions get 4 px stand-in textures: the game draws them
    with the materials of the near model, so their own textures would only be dead weight."""
    if lod:
        for n, mode in (('tiny.jpg', 'RGB'), ('tiny.png', 'RGBA')):
            Image.new(mode, (4, 4), (60, 90, 40) if mode == 'RGB' else (60, 90, 40, 255)).save(os.path.join(modelkit.TEX, n))
        return [tmat(bark, 'tiny.jpg', None, .95), tmat('leaf_' + tex, 'tiny.png', None, .85, True)]
    return [tmat(bark, bark + '_c.jpg', bark + '_n.jpg', .95), tmat('leaf_' + tex, tex + '.png', None, .85, True)]

def spruce(name, seed, H=1.5, R=.36, tiers=18, per=9, tex='spray_a', bark='bark_spruce', tipdroop=.3, lod=False):
    """lod: far version, about every second tier, fewer branches, two big cards per branch."""
    r = rnd(seed); acc = Acc()
    if lod: tiers, per = max(9, tiers * 2 // 3), max(6, per * 3 // 4)
    if lod == 2: tiers, per = 6, 6
    pts = [Vector((r.normal(0, .004), r.normal(0, .004), z)) for z in np.linspace(-.02, H * .98, 8)]
    tube(acc, 0, pts, [.034 * (1 - .93 * (i / 7)) + .003 for i in range(8)], 4 if lod else 7, vscale=2.2)
    z0 = H * .13
    for t in range(tiers):
        s = t / (tiers - 1)
        z = z0 + (H * .92 - z0) * s ** .95
        Lb = R * (1 - s) ** .85 + .05
        n = per if s < .75 else max(4, per - 2)
        off = r.uniform(0, 6.28)
        crown = Vector((0, 0, z - .14))
        for k in range(n):
            az = off + k * 2 * math.pi / n + r.normal(0, .18)
            el = -.34 * (1 - s) + .1 + r.normal(0, .06)
            d = polar(az, el)
            base = Vector((0, 0, z)) + d * .02
            Lk = Lb * r.uniform(.85, 1.1)
            tip = base + d * Lk
            if not lod: tube(acc, 0, [base, tip + Vector((0, 0, -.015))], [.0085 * (1 - s * .6), .002], 3, vscale=3)
            spec = ((.45, 0, .62, .62), (.2, .0, .55, .5), (.4, 0.75, .48, .55), (.4, -0.75, .48, .55))
            if lod: spec = ((.5, 0, 1.0, 1.05), (.35, 0.6, .8, .9))
            if lod == 2: spec = ((.55, 0, 1.0, 1.0),)
            for (f, ang, lf, wf) in spec:
                dd = polar(az + ang + r.normal(0, .08), el + r.normal(0, .05))
                card(acc, 1, base + d * Lk * f, dd, Lk * lf + .06, (Lk * lf + .06) * wf * 1.15, up=Z, fold=.16, droop=tipdroop * (1 - s * .5), crown=crown, round_k=.55)
    for k in range(4):  # leader
        a = k * math.pi / 2 + r.uniform(0, .5)
        card(acc, 1, (0, 0, H * .86), polar(a, 1.25), H * .15, H * .09, up=Z, fold=.1, crown=(0, 0, H * .6), round_k=.5)
    return acc, veg_mats(bark, tex, lod)

def pine(name, seed, H=1.6, tex='spray_pine', bark='bark_pine', limbs=14, tufts=3, lod=False):
    r = rnd(seed); acc = Acc()
    if lod: limbs, tufts = 7, 2
    if lod == 2: limbs, tufts = 4, 1
    lean = Vector((r.normal(0, .05), r.normal(0, .05), 0))
    pts = [Vector((0, 0, -.02)) + lean * (z / H) ** 2 + Vector((0, 0, z)) for z in np.linspace(0, H * .96, 9)]
    tube(acc, 0, pts, [.04 * (1 - .8 * (i / 8)) + .004 for i in range(9)], 7, vscale=2.0)
    ctr = Vector((0, 0, H * .78))
    for k in range(limbs):
        s = k / limbs
        z = H * (.52 + .4 * s)
        az = k * 2.4 + r.normal(0, .3)
        base = Vector((lean.x * (z / H) ** 2, lean.y * (z / H) ** 2, z))
        Lk = (.30 + .12 * r.random()) * (1.1 - s * .45)
        d = polar(az, .45 + r.normal(0, .15))
        end = base + d * Lk
        mid = [base + (end - base) * t + Vector((0, 0, .05 * math.sin(math.pi * t))) for t in (0, .35, .7, 1)]
        tube(acc, 0, mid, [.012 * (1 - s * .4), .009, .006, .004], 4, vscale=3)
        for tu in range(tufts):
            f = .45 + .55 * tu / max(1, tufts - 1)
            c0 = mid[min(3, int(f * 3))] if tu < tufts - 1 else end
            nj = (3 if lod == 2 else 5) if lod else 12
            for j in range(nj):
                a = az + j * 2 * math.pi / nj + r.normal(0, .25)
                dd = polar(a, r.uniform(.05, .5))
                ks = (2.0 if lod == 2 else 1.5) if lod else 1.0
                card(acc, 1, c0, dd, r.uniform(.22, .32) * ks, r.uniform(.16, .22) * ks, up=Z, fold=.14, droop=.3, crown=ctr, round_k=.6)
    return acc, veg_mats(bark, tex, lod)

def broadleaf(name, seed, th=.5, cr=.42, ch=.7, limbs=6, nfill=55, ncard=5, csize=.26, tex='leaf_oak_a', bark='bark_oak',
              birch=False, lean=0.0, clump=.16, lod=False):
    r = rnd(seed); acc = Acc()
    if lod: nfill, ncard, csize = max(10, nfill // 2), 3, csize * 1.45
    if lod == 2: nfill, ncard, csize, limbs = 6, 2, csize * 1.5, min(limbs, 4)
    H = th + ch
    crown = Vector((0, 0, th + ch * .5))
    lw = Vector((r.normal(0, lean), r.normal(0, lean), 0))
    trunk = [Vector((0, 0, -.02)) + lw * ((z / th) ** 2) + Vector((0, 0, z)) for z in np.linspace(0, th, 6)]
    rad0 = .05 if not birch else .03
    # root flare: wide base ring
    tube(acc, 0, [Vector((0, 0, -.02))] + trunk[1:], [rad0 * 1.35, rad0 * .9, rad0 * .78, rad0 * .7, rad0 * .62, rad0 * .55], 5 if lod else 8, vscale=2.2)
    clusters = []
    def twig(p0, d, L, rad, depth):
        end = p0 + d * L
        bend = Vector(r.normal(0, L * .12, 3))
        pts = curve(p0, end, bend, 4)
        tube(acc, 0, pts, [rad, rad * .8, rad * .62, rad * .45], 4 if lod else (5 if rad > .012 else 4), vscale=2.5)
        clusters.append(end)
        if depth > 0:
            for q in range(2 + (depth > 1)):
                f = .5 + .45 * r.random()
                pp = pts[min(3, int(f * 3))]
                d2 = unit(d * 1.0 + randdir(r) * .9 + Vector((0, 0, .15)))
                twig(pp, d2, L * r.uniform(.55, .75), rad * .55, depth - 1)
        else:
            clusters.append(p0 + (end - p0) * .6)
    for k in range(limbs):
        s = k / limbs
        az = k * 2.4 + r.normal(0, .35)
        z = th * (.62 + .38 * s)
        base = trunk[min(5, int(z / th * 5))] + Vector((0, 0, z - trunk[min(5, int(z / th * 5))].z)) * 0
        base = Vector((trunk[-1].x * (z / th) ** 2 / 1, trunk[-1].y * (z / th) ** 2, z))
        el = (.55 if not birch else .95) + r.normal(0, .12)
        twig(base, polar(az, el), cr * r.uniform(.8, 1.0) * (1.0 if not birch else .75), rad0 * .5, (0 if lod == 2 else 1) if lod else 2)
    twig(trunk[-1], Z, ch * .5, rad0 * .45, 0 if lod == 2 else 1)
    for q in range(4 if lod == 2 else 6): clusters.append(trunk[-1] + Vector((r.normal(0, .12), r.normal(0, .12), ch * r.uniform(.4, .75))))
    for p in clusters:
        for q in range(ncard):
            outward = unit((p - crown) * 1.0 + randdir(r) * .35)
            card(acc, 1, p + randdir(r) * .02, unit(outward + randdir(r) * .85), csize * r.uniform(.8, 1.25), csize * r.uniform(.8, 1.1), up=Z, fold=.2,
                 droop=.15, crown=crown, round_k=.85, roll=r.uniform(0, 6.28))
    # fill the clumps around the limb ends with more leaf clusters
    for i in range(nfill):
        c = clusters[r.integers(len(clusters))]
        p = c + randdir(r) * clump * r.uniform(.2, 1.0) + Vector((0, 0, .02))
        for q in range(ncard - 1):
            outward = unit((p - crown) + randdir(r) * .5)
            card(acc, 1, p, unit(outward + randdir(r) * .8), csize * r.uniform(.85, 1.2), csize * r.uniform(.85, 1.1), up=Z, fold=.2,
                 droop=.15, crown=crown, round_k=.85, roll=r.uniform(0, 6.28))
    return acc, veg_mats(bark, tex, lod)

def bush(name, seed, rad=.22, h=.28, n=48, ncard=4, csize=.19, tex='leaf_oak_a', stems=True, lod=False):
    r = rnd(seed); acc = Acc()
    if lod: n, ncard, csize = max(14, n // 4), 3, csize * 1.5
    if lod == 2: n, ncard, csize = 5, 2, csize * 1.6
    crown = Vector((0, 0, h * .35))
    if stems:
        for k in range(6):
            a = r.uniform(0, 6.28)
            tube(acc, 0, [Vector((0, 0, -.01)), polar(a, .8) * h * .7 + Vector((0, 0, .02))], [.012, .006], 4, vscale=3)
    for i in range(n):
        v = randdir(r); v.z = abs(v.z)
        rr = r.uniform(.35, 1.0) ** .6
        p = Vector((v.x * rad * rr, v.y * rad * rr, .03 + v.z * h * rr))
        for q in range(ncard):
            outward = unit((p - crown) + randdir(r) * .4)
            card(acc, 1, p, unit(outward + randdir(r) * .7), csize * r.uniform(.8, 1.25), csize * r.uniform(.8, 1.1), up=Z, fold=.2, droop=.1,
                 crown=crown, round_k=.85, roll=r.uniform(0, 6.28))
    return acc, veg_mats('bark_bush', tex, lod)

def tuft(name, seed, n=12, L=.4, W=.3, tilt=(.1, .5), tex='grass_a', droop=.15, round_up=True):
    r = rnd(seed); acc = Acc()
    for i in range(n):
        a = i * 2.4 + r.normal(0, .3)
        t = r.uniform(*tilt)
        d = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
        card(acc, 0, d * .02, d, L * r.uniform(.7, 1.1), W * r.uniform(.8, 1.1), up=Z, fold=.12, droop=droop, crown=(0, 0, -.25), round_k=.6, roll=r.uniform(-.25, .25))
    return acc, [tmat('leaf_' + tex, tex + '.png', None, .85, True)]

def fern(name, seed, n=9, L=.3, W=.27, tex='fern_a'):
    r = rnd(seed); acc = Acc()
    for i in range(n):
        a = i * 2.4 + r.normal(0, .25)
        e = r.uniform(.35, 1.0)
        d = polar(a, e)
        card(acc, 0, Vector((0, 0, .01)), d, L * r.uniform(.8, 1.15), W * r.uniform(.85, 1.1), up=Z, fold=.1, droop=.35, crown=(0, 0, -.3), round_k=.6, roll=r.uniform(-.3, .3))
    return acc, [tmat('leaf_' + tex, tex + '.png', None, .85, True)]

# ------------------------------------------------------------------ rocks
def noise3(P, seed, octaves=((1.6, 1.0), (3.4, .5), (7.5, .22))):
    r = rnd(seed); out = np.zeros(len(P), np.float32)
    for f, a in octaves:
        for _ in range(5):
            k = r.normal(0, 1, 3); k = k / np.linalg.norm(k) * f * 2.2
            out += a * np.sin(P @ k + r.uniform(0, 6.28)) / 5 ** .5
    return out

def rock_pieces(seed, size, cuts=6, rough=.1, subdiv=4, pos=(0, 0), rot=0.0, sink=.03, flat_bottom=True):
    """Returns (verts Nx3, faces Mx3, smooth normals Nx3) of one displaced and cut icosphere."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    P = np.array([tuple(v.co) for v in bm.verts], np.float64)
    F = np.array([[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    r = rnd(seed)
    P = P * (1 + rough * 1.4 * noise3(P, seed))[:, None]
    for _ in range(cuts):
        n = r.normal(0, 1, 3); n[2] = abs(n[2]) * .6 - .15 if r.random() < .5 else n[2]
        n /= np.linalg.norm(n); d = r.uniform(.58, .82)
        s = P @ n - d
        P = P - np.where(s > 0, s, 0)[:, None] * n[None, :] * .93
    P = P + rough * .25 * noise3(P * 2.3, seed + 5, ((2.0, 1), (5.0, .5)))[:, None] * np.array([1, 1, .6])
    P = P * np.array(size) / 2
    if flat_bottom:
        P[:, 2] = np.maximum(P[:, 2], -size[2] * .3)
    P[:, 2] -= P[:, 2].min() - (-sink)
    c, s_ = math.cos(rot), math.sin(rot)
    P[:, :2] = P[:, :2] @ np.array([[c, s_], [-s_, c]]) + np.array(pos)
    # smooth normals
    N = np.zeros_like(P)
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    for i in range(3): np.add.at(N, F[:, i], fn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    # make sure the faces wind outwards
    cen = P.mean(0); flip = (fn * (P[F].mean(1) - cen)).sum(1) < 0
    F = np.where(flip[:, None], F[:, ::-1], F)
    return P, F, N

def add_rock(acc, P, F, N, mats_by_face, uvscale=1.4, up_moss=None):
    """mats_by_face(face_normal, centre) -> material index; per-face triplanar uv, unique vertices."""
    for f in F:
        a, b, c = P[f[0]], P[f[1]], P[f[2]]
        fnv = np.cross(b - a, c - a); fnv /= max(np.linalg.norm(fnv), 1e-9)
        ax = np.argmax(np.abs(fnv)); idx = [i for i in range(3) if i != ax]
        uvs = [(float(p[idx[0]]) * uvscale, float(p[idx[1]]) * uvscale) for p in (a, b, c)]
        mi = mats_by_face(fnv, (a + b + c) / 3)
        acc.add([a, b, c], [N[f[0]], N[f[1]], N[f[2]]], uvs, [(0, 1, 2)], mi)

def rock_model(name, seed, size, mode='plain', cuts=6, rough=.1, subdiv=4, tex='rock_a', extra=()):
    acc = Acc()
    pieces = [(seed, size, cuts, rough, subdiv, (0, 0), 0.0)] + list(extra)
    rm = tmat('rock_' + tex, tex + '_c.jpg', tex + '_n.jpg', .95)
    mats = [rm]
    if mode == 'moss': mats.append(tmat('rock_moss', 'moss_c.jpg', 'moss_n.jpg', .95))
    if mode == 'snow': mats.append(tmat('rock_snow', 'snow_c.jpg', 'snow_n.jpg', .8))
    for (sd, sz, ct, rg, sub, pos, rot) in pieces:
        P, F, N = rock_pieces(sd, sz, ct, rg, sub, pos, rot)
        def pick(fn, c, sd=sd):
            if mode == 'plain': return 0
            th = (.5 if mode == 'moss' else .32) + .18 * math.sin(c[0] * 13 + sd) * math.sin(c[1] * 11 + c[2] * 9)
            return 1 if fn[2] > th else 0
        add_rock(acc, P, F, N, pick)
    return acc, mats

# ------------------------------------------------------------------ build all
def make_all_textures():
    tex_bark('bark_spruce', 0x6a4a36, 0x261a14, 1, (5, 22))
    tex_bark('bark_pine', 0xa86a3c, 0x3a2216, 2, (4, 16))
    tex_bark('bark_oak', 0x6e6150, 0x231d17, 3, (5, 20))
    tex_bark('bark_birch', 0xe6e2d8, 0xa9a49a, 4, (3, 10), spots=.38)
    tex_bark('bark_bush', 0x6a5036, 0x2a2016, 5, (4, 14))
    tex_rock('rock_a', 0x8c8a85, 11)
    tex_rock('rock_b', 0x9a9488, 12, lichen=.55)
    tex_rock('rock_c', 0x77746f, 13)
    tex_moss('moss', 20)
    tex_snow('snow', 21)
    G = [(.27, .68, .66), (.24, .62, .58)]
    tex_spray('spray_a', (.34, .55, .72), 21)
    tex_spray('spray_b', (.38, .5, .6), 22)
    tex_spray('spray_snow', (.35, .55, .68), 23, snow=True)
    tex_spray('spray_pine', (.27, .45, .76), 24)
    tex_leafsprig('leaf_oak_a', [(.27, .55, .58), (.24, .52, .52), (.29, .5, .44)], 'oak', 31)
    tex_leafsprig('leaf_oak_b', [(.30, .5, .40), (.27, .5, .34), (.33, .45, .44)], 'oak', 32)
    tex_leafsprig('leaf_oak_c', [(.07, .7, .66), (.10, .72, .72), (.03, .65, .55), (.13, .7, .72)], 'oak', 33)
    tex_leafsprig('leaf_birch_a', [(.23, .5, .66), (.2, .52, .72), (.25, .48, .58)], 'birch', 34, nleaf=24, lscale=.85)
    tex_leafsprig('leaf_birch_b', [(.26, .5, .64), (.23, .5, .6)], 'birch', 35, nleaf=24, lscale=.85)
    tex_leafsprig('leaf_bush_a', [(.29, .52, .48), (.26, .55, .54)], 'ovate', 36, nleaf=20, lscale=.9)
    tex_leafsprig('leaf_bush_b', [(.32, .5, .36), (.29, .48, .4)], 'holly', 37, nleaf=18, lscale=.9, flowers=dict(n=7, col=(238, 120, 175)))
    tex_leafsprig('leaf_bush_c', [(.2, .55, .64), (.22, .52, .58), (.17, .6, .68)], 'ovate', 38, nleaf=20, lscale=.9)
    tex_blades('grass_a', (.24, .62, .66), 41, n=12)
    tex_blades('grass_b', (.20, .55, .70), 42, n=10, dry=.35)
    tex_blades('reed_a', (.22, .55, .62), 43, n=7, reed=True, h=512, w=256)
    tex_blades('flower_a', (.26, .6, .55), 44, n=8, flower=[(250, 250, 245), (245, 235, 120)])
    tex_blades('flower_b', (.27, .55, .5), 45, n=8, flower=[(190, 110, 210), (235, 110, 170)])
    tex_fern('fern_a', (.30, .6, .6), 46)

def models():
    return [
        ('spruce_a', lambda: spruce('spruce_a', 101, H=1.5, R=.36, tiers=18, per=9, tex='spray_a')),
        ('spruce_b', lambda: spruce('spruce_b', 102, H=1.25, R=.42, tiers=15, per=9, tex='spray_b', tipdroop=.4)),
        ('pine_a', lambda: pine('pine_a', 103, H=1.6)),
        ('spruce_snow', lambda: spruce('spruce_snow', 104, H=1.4, R=.38, tiers=16, per=8, tex='spray_snow')),
        ('oak_a', lambda: broadleaf('oak_a', 201, th=.6, cr=.30, ch=.78, limbs=6, nfill=40, tex='leaf_oak_a', csize=.22, clump=.13)),
        ('oak_b', lambda: broadleaf('oak_b', 202, th=.42, cr=.36, ch=.7, limbs=7, nfill=40, tex='leaf_oak_b', csize=.22, clump=.14)),
        ('oak_c', lambda: broadleaf('oak_c', 203, th=.55, cr=.30, ch=.78, limbs=6, nfill=40, tex='leaf_oak_c', csize=.22, clump=.13)),
        ('birch_a', lambda: broadleaf('birch_a', 204, th=.7, cr=.3, ch=.75, limbs=6, tex='leaf_birch_a', bark='bark_birch', birch=True, csize=.18, lean=.03, nfill=44, clump=.12)),
        ('birch_b', lambda: broadleaf('birch_b', 205, th=.62, cr=.33, ch=.7, limbs=6, tex='leaf_birch_b', bark='bark_birch', birch=True, csize=.18, lean=.04, nfill=44, clump=.12)),
        ('bush_a', lambda: bush('bush_a', 301, rad=.15, h=.24, n=70, csize=.14, tex='leaf_bush_a')),
        ('bush_b', lambda: bush('bush_b', 302, rad=.13, h=.26, n=70, csize=.14, tex='leaf_bush_b')),
        ('bush_c', lambda: bush('bush_c', 303, rad=.18, h=.18, n=72, csize=.14, tex='leaf_bush_c')),
        ('grass_tall', lambda: tuft('grass_tall', 401, n=22, L=.42, W=.32, tex='grass_a')),
        ('grass_dry', lambda: tuft('grass_dry', 402, n=18, L=.34, W=.3, tex='grass_b')),
        ('reed', lambda: tuft('reed', 403, n=16, L=.6, W=.3, tilt=(.05, .3), tex='reed_a', droop=.08)),
        ('fern', lambda: fern('fern', 404)),
        ('flowers_white', lambda: tuft('flowers_white', 405, n=14, L=.32, W=.3, tilt=(.05, .35), tex='flower_a', droop=.08)),
        ('flowers_pink', lambda: tuft('flowers_pink', 406, n=14, L=.3, W=.3, tilt=(.05, .35), tex='flower_b', droop=.08)),
        ('rock_a', lambda: rock_model('rock_a', 501, (.52, .44, .36), cuts=6, tex='rock_a')),
        ('rock_b', lambda: rock_model('rock_b', 502, (.6, .42, .24), cuts=8, rough=.07, tex='rock_b')),
        ('rock_cluster', lambda: rock_model('rock_cluster', 503, (.34, .3, .26), cuts=5, subdiv=3, tex='rock_c',
                                            extra=[(504, (.26, .22, .2), 5, .1, 3, (.28, .12), .8), (505, (.2, .18, .15), 4, .1, 3, (-.1, .26), 1.9), (506, (.16, .14, .1), 4, .1, 3, (-.22, -.1), .3)])),
        ('rock_mossy', lambda: rock_model('rock_mossy', 507, (.5, .42, .34), mode='moss', cuts=6, tex='rock_a')),
        ('rock_snow', lambda: rock_model('rock_snow', 508, (.5, .42, .34), mode='snow', cuts=6, tex='rock_c')),
    ]

# Far versions (about 600 to 900 triangles) used by the realistic map for plants far from the camera.
# They carry no textures of their own (the game takes the material of the near model).
FAR = [
    ('spruce_a_far', lambda lod=True: spruce('spruce_a_far', 101, H=1.5, R=.36, tiers=18, per=9, tex='spray_a', lod=lod)),
    ('spruce_b_far', lambda lod=True: spruce('spruce_b_far', 102, H=1.25, R=.42, tiers=15, per=9, tex='spray_b', tipdroop=.4, lod=lod)),
    ('pine_a_far', lambda lod=True: pine('pine_a_far', 103, H=1.6, lod=lod)),
    ('spruce_snow_far', lambda lod=True: spruce('spruce_snow_far', 104, H=1.4, R=.38, tiers=16, per=8, tex='spray_snow', lod=lod)),
    ('oak_a_far', lambda lod=True: broadleaf('oak_a_far', 201, th=.6, cr=.30, ch=.78, limbs=6, nfill=40, tex='leaf_oak_a', csize=.22, clump=.13, lod=lod)),
    ('oak_b_far', lambda lod=True: broadleaf('oak_b_far', 202, th=.42, cr=.36, ch=.7, limbs=7, nfill=40, tex='leaf_oak_b', csize=.22, clump=.14, lod=lod)),
    ('oak_c_far', lambda lod=True: broadleaf('oak_c_far', 203, th=.55, cr=.30, ch=.78, limbs=6, nfill=40, tex='leaf_oak_c', csize=.22, clump=.13, lod=lod)),
    ('birch_a_far', lambda lod=True: broadleaf('birch_a_far', 204, th=.7, cr=.3, ch=.75, limbs=6, tex='leaf_birch_a', bark='bark_birch', birch=True, csize=.18, lean=.03, nfill=44, clump=.12, lod=lod)),
    ('birch_b_far', lambda lod=True: broadleaf('birch_b_far', 205, th=.62, cr=.33, ch=.7, limbs=6, tex='leaf_birch_b', bark='bark_birch', birch=True, csize=.18, lean=.04, nfill=44, clump=.12, lod=lod)),
    ('bush_a_far', lambda lod=True: bush('bush_a_far', 301, rad=.15, h=.24, n=70, csize=.14, tex='leaf_bush_a', lod=lod)),
    ('bush_b_far', lambda lod=True: bush('bush_b_far', 302, rad=.13, h=.26, n=70, csize=.14, tex='leaf_bush_b', lod=lod)),
    ('bush_c_far', lambda lod=True: bush('bush_c_far', 303, rad=.18, h=.18, n=72, csize=.14, tex='leaf_bush_c', lod=lod)),
]

# Third level (250 to 300 triangles, `lod=2`) that only throws shadows: the realistic map draws it into the shadow cascades for
# plants far from the camera, where a crown is a few texels of the shadow map.
FAR2 = [(n.replace('_far', '_far2'), (lambda fn=fn: fn(lod=2))) for n, fn in FAR]

def main():
    sel = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    make_all_textures()
    for name, fn in models() + FAR + FAR2:
        if sel and not any(name.startswith(p) for p in sel): continue
        reset(); modelkit.MATS.clear()
        acc, mats = fn()
        ob = make_obj(name, acc, mats)
        export_obj(ob, name)
    json.dump(STATS, open(f'{modelkit.OUT}/stats.json', 'w'), indent=1)

if __name__ == '__main__':
    main()
