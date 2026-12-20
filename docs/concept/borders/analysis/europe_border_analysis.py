#!/usr/bin/env python3
"""Europe border analysis for docs/concept/borders/ConceptBorder.md (appendix A).

Reads the Europe raster and the nation table from
packages/game_world/lib/src/maps/europe/europe_data.dart and answers two questions:

1. How much of each nation's land do its start cities claim on their own?
   (start city = level 3, radius 3 + 3 = 6; capital = level 5, radius 4 + 3 = 7; Manhattan balls;
   see EuropeStartService.cityLevel / capitalLevel and CityGrowth.radiusFor)
2. How many buildings of radius R are needed to claim every border tile of a nation without a gap?
   (greedy set cover; "land" = only borders to other land, "coast" = borders to sea as well)

Run from anywhere:  python3 docs/concept/borders/analysis/europe_border_analysis.py
Needs only the Python standard library and numpy. Output of the committed version (2026-12-20):

    start cities alone: 17.3 % of the national land (19.1 % when the nearest city wins across borders)
    land borders only:  4,638 border tiles; radius 2: 1,324, radius 4: 747, radius 6: 527
    land + coast:      10,430 border tiles; radius 2: 2,874, radius 4: 1,563, radius 6: 1,081
"""
import base64
import heapq
import pathlib
import re

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[4]
DATA = ROOT / "packages/game_world/lib/src/maps/europe/europe_data.dart"

W, H, OX, OY = 592, 517, -296, -258  # europeWidth, europeHeight, europeOriginX, europeOriginY
CITY_R, CAPITAL_R = 6, 7


def load():
    src = DATA.read_text(encoding="utf-8")
    enc = "".join(re.findall(r"'([^']*)'", re.search(r"const String europeRaster =(.*?);", src, re.S).group(1)))
    data = base64.b64decode(enc)
    ids = np.zeros((H, W), np.uint8)
    at = 0
    for y in range(H):  # run-length decoding, see EuropeRaster._unpack
        x = 0
        while x < W:
            tag = data[at]
            at += 1
            length, shift = 0, 0
            while True:
                b = data[at]
                at += 1
                length |= (b & 0x7F) << shift
                if b & 0x80 == 0:
                    break
                shift += 7
            if tag == 255:
                if y > 0:
                    ids[y, x:x + length] = ids[y - 1, x:x + length]
            else:
                ids[y, x:x + length] = tag
            x += length
    nations = []
    for m in re.finditer(r"EuropeNation\(\s*id: '(\w+)',\s*name: '([^']+)',\s*tiles: (\d+),\s*gdp: (\d+),"
                         r"\s*cities: (\d+),\s*sites: \[(.*?)\],\s*\),", src, re.S):
        sites = [(int(a), int(b)) for a, b in re.findall(r"EuropeSite\('[^']*', (-?\d+), (-?\d+)\)", m.group(6))]
        nations.append(dict(name=m.group(2), cities=int(m.group(5)), sites=sites))
    return ids, nations


def ball(r):
    return [(dx, dy) for dy in range(-r, r + 1) for dx in range(-(r - abs(dy)), r - abs(dy) + 1)]


def coverage(ids, nations):
    """Share of national land claimed by start cities (own cities only, and nearest city wins)."""
    own_only = covered_any = 0
    land = int((ids >= 2).sum())
    owner = np.full((H, W), -1, np.int16)
    best = np.full((H, W), 999, np.int16)
    for i, n in enumerate(nations):
        mine = ids == 2 + i
        cov = np.zeros((H, W), bool)
        for k, (sx, sy) in enumerate(n["sites"][:1 + n["cities"]]):
            r = CAPITAL_R if k == 0 else CITY_R
            cx, cy = sx - OX, sy - OY
            for dx, dy in ball(r):
                x, y = cx + dx, cy + dy
                if 0 <= x < W and 0 <= y < H:
                    cov[y, x] = True
                    d = abs(dx) + abs(dy)
                    if ids[y, x] >= 1 and d < best[y, x]:
                        best[y, x], owner[y, x] = d, 2 + i
        own_only += int((cov & mine).sum())
    covered_any = int(((owner >= 0) & (ids >= 2)).sum())
    print(f"start cities alone: {100 * own_only / land:.1f} % of the national land "
          f"({100 * covered_any / land:.1f} % when the nearest city wins across borders)")


def border_cover(ids, nations, radius, with_coast):
    pad = np.pad(ids, 1, constant_values=0)
    balls = ball(radius)
    border_tiles = buildings = 0
    for i in range(len(nations)):
        nid = 2 + i
        mine = ids == nid
        ring = np.zeros_like(mine)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
            ring |= mine & (nb != nid) & (True if with_coast else (nb >= 1))
        pts = list(zip(*np.nonzero(ring)))
        border_tiles += len(pts)
        uncovered = set(pts)
        cand = set(pts)
        for (y, x) in pts:  # centres: border tiles and the own tiles next to them
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < H and 0 <= xx < W and mine[yy, xx]:
                    cand.add((yy, xx))
        gain = lambda c: sum(1 for dx, dy in balls if (c[0] + dy, c[1] + dx) in uncovered)
        heap = [(-gain(c), c) for c in cand]
        heapq.heapify(heap)
        while uncovered and heap:  # lazy greedy set cover
            g, c = heapq.heappop(heap)
            cur = gain(c)
            if cur == 0:
                continue
            if -g > cur:
                heapq.heappush(heap, (-cur, c))
                continue
            for dx, dy in balls:
                uncovered.discard((c[0] + dy, c[1] + dx))
            buildings += 1
    return border_tiles, buildings


if __name__ == "__main__":
    ids, nations = load()
    print(f"{len(nations)} nations, {int((ids >= 2).sum())} national land tiles, {int((ids == 1).sum())} free land tiles")
    coverage(ids, nations)
    for coast in (False, True):
        row = []
        for r in (2, 4, 6):
            tiles, n = border_cover(ids, nations, r, coast)
            row.append(f"radius {r}: {n:,}")
        print(f"{'land + coast' if coast else 'land borders only'}: {tiles:,} border tiles; " + ", ".join(row))
