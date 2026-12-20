#!/usr/bin/env python3
"""Border numbers for the Europe scenarios (docs/concept/europe_borders/ConceptEuropeBorders.md, appendix A).

Reads the Europe raster and the region table from packages/game_world/lib/src/maps/europe/europe_data.dart and answers:

1. How much of each country's land do its start cities claim on their own?
   (start city = level 3 -> core radius 3 + 3 = 6; capital = level 5 -> 4 + 3 = 7; Manhattan balls; see CityPreset.modern
   and CityGrowth.radiusFor)
2. How many buildings of radius R does it take to claim every border tile of a faction without a gap?
   Greedy set cover, one faction at a time. "land" counts only borders to other land, "coast" the borders to the sea as well.
   Two scenarios: Europe 2020 (every country is a faction) and Europe, Middle Ages (12 realms, each the union of several
   countries, so the borders inside a realm do not count). The grouping of the realms is copied from
   packages/game_scenarios/lib/src/europe_medieval/europe_medieval.dart: update it here if that scenario changes.

Run from anywhere:  python3 docs/concept/europe_borders/analysis/europe_faction_border_analysis.py
Needs only the Python standard library and numpy. Output of the committed version (2026-12-20): see appendix A of the concept.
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

MEDIEVAL = [
    ("HRE", ["DEU", "AUT", "CZE", "CHE", "NLD", "BEL", "SVN"]), ("FRA", ["FRA"]), ("ENG", ["GBR", "IRL"]),
    ("ESP", ["ESP"]), ("PRT", ["PRT"]), ("ITA", ["ITA"]), ("POL", ["POL", "LTU"]),
    ("HUN", ["HUN", "HRV", "SVK", "ROU"]), ("BYZ", ["GRC", "BGR", "SRB", "ALB", "WBK", "BIH"]), ("OTT", ["TUR"]),
    ("SCA", ["SWE", "NOR", "DNK", "FIN", "ISL"]), ("RUS", ["UKR", "BLR", "MDA", "LVA", "EST"]),
]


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
        nations.append(dict(id=m.group(1), name=m.group(2), cities=int(m.group(5)), sites=sites))
    return ids, nations


def ball(r):
    return [(dx, dy) for dy in range(-r, r + 1) for dx in range(-(r - abs(dy)), r - abs(dy) + 1)]


def coverage(ids, nations):
    """Share of national land claimed by start cities (own cities only, and nearest city wins across borders)."""
    own_only = 0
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


def faction_grid(ids, nations, groups=None):
    """Faction index per tile (-1 = none). groups: [(faction, [region ids])]; None = every country a faction."""
    grid = np.full(ids.shape, -1, np.int16)
    index = {n["id"]: i for i, n in enumerate(nations)}
    if groups is None:
        groups = [(n["id"], [n["id"]]) for n in nations]
    for f, (_, regions) in enumerate(groups):
        for r in regions:
            grid[ids == 2 + index[r]] = f
    return grid, len(groups)


def border_cover(ids, grid, factions, radius, with_coast):
    """(border tiles, buildings in all, median buildings per faction)."""
    pad = np.pad(grid, 1, constant_values=-2)
    idpad = np.pad(ids, 1, constant_values=0)
    balls = ball(radius)
    border_tiles, per = 0, []
    for f in range(factions):
        mine = grid == f
        ring = np.zeros_like(mine)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nb = pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
            nid = idpad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W]
            ring |= mine & (nb != f) & (True if with_coast else (nid >= 1))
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
        n = 0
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
            n += 1
        per.append(n)
    return border_tiles, sum(per), int(np.median(per))


if __name__ == "__main__":
    ids, nations = load()
    print(f"{len(nations)} regions, {int((ids >= 2).sum())} national land tiles, {int((ids == 1).sum())} free land tiles")
    coverage(ids, nations)
    for label, groups in (("Europe 2020", None), ("Middle Ages", MEDIEVAL)):
        grid, factions = faction_grid(ids, nations, groups)
        for coast in (False, True):
            if groups is not None and coast:
                continue
            row = []
            for r in (1, 2, 3, 4, 6):
                tiles, total, median = border_cover(ids, grid, factions, r, coast)
                row.append(f"radius {r}: {total:,} (median {median})")
            print(f"{label}, {'land + coast' if coast else 'land borders'}: {tiles:,} border tiles; " + ", ".join(row))
