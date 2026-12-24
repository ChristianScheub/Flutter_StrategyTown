#!/usr/bin/env python3
"""Builds the map data of the Europe scenario.

    python3 tool/europe_map/build_europe.py [--cache DIR] [--preview FILE.png]

Needs Python 3, Pillow and numpy. Reads Natural Earth (public domain) from
GitHub into the cache directory (default ~/.cache/strategytown-europe), once:
  ne_50m_admin_0_countries.geojson   the borders
  ne_10m_populated_places_simple.geojson   the cities
  ne_10m_rivers_lake_centerlines.geojson   the rivers
  ne_10m_lakes.geojson   the lakes
and the elevation tiles into <cache>/dem/ (about 180 files, 11 MB).

Writes packages/game_world/lib/src/maps/europe/europe_data.dart: a raster of the
map (one byte per tile: 0 sea, 1 free land, 2.. the countries in the order of
`europeNations`), a second raster of the terrain (bit 0: a mountain range, bits
1 and 2: water on the land, 1 river, 2 lake, 3 ford) and the country table with
the start cities. Mountains come from real elevation (AWS terrain tiles, the
Terrarium encoding, zoom 6, fetched into the cache directory); rivers and lakes
from Natural Earth. The output is a
pure function of the inputs and the constants below: with the same inputs, running it again changes
nothing. The inputs come from the master branch of Natural Earth, which can change; the SHA-256 of the
files the committed data was made from is in INPUT_SHA256 below and a different file is reported.

Map: Lambert azimuthal equal-area around 15 E, 53 N, 8 km per tile, tile (0, 0)
in the middle, y grows to the south. Russia and every land that is not one of
the countries below is sea (the edge of the world); Malta and Cyprus are free
land.
"""
import argparse
import base64
import concurrent.futures
import hashlib
import json
import math
import os
import sys
import urllib.request
from collections import deque

import numpy as np
from PIL import Image, ImageDraw

BASE = 'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/'
COUNTRIES = 'ne_50m_admin_0_countries.geojson'
PLACES = 'ne_10m_populated_places_simple.geojson'
RIVERS = 'ne_10m_rivers_lake_centerlines.geojson'
LAKES = 'ne_10m_lakes.geojson'
DEM_URL = 'https://elevation-tiles-prod.s3.amazonaws.com/terrarium/%d/%d/%d.png'
DEM_ZOOM = 6

# The files `europe_data.dart` was made from (fetched 2026-12-19); the elevation tiles by one SHA-256 over
# their names and their own SHA-256.
INPUT_SHA256 = {
    COUNTRIES: '3e458fc036ad0a66411f2c1e6cac49c5d7bfb81cb1123bc513b22511a2b7fdeb',
    PLACES: 'fd3fa867a320cbd5c5b6bb5bc550afeec2939fb2cef688e508007282a55ac42f',
    RIVERS: 'bb854a900ecbd3b408df46d5e16e3e0f974ba55993f9d8b5c26e855273c0905a',
    LAKES: '2d036f53dedec578001c5c30c2959ee7d4eebc1306900fa4367c49929ec8f2d9',
    'dem': '57b7e44238a86fa468600cd9636c1853f22522f8857ea1a8cdf3474d5ec126f4',
}

# What makes a mountain range of the game (a tile that cannot be walked unless it holds iron): the mean
# height of the tile's land at least this high and rising at least RELIEF above its surroundings (so that
# the high plateau of Anatolia is not a wall), or a narrow high ridge (the Pyrenees).
MOUNTAIN_MEAN, MOUNTAIN_RELIEF = 1500, 500
RIDGE_MAX, RIDGE_MEAN = 2800, 1200
# Rivers of Natural Earth up to this scale rank (the big ones), lakes up to theirs; a ford (a tile that can be
# walked) on every river about this many tiles.
RIVER_RANK, LAKE_RANK, FORD_SPACING = 6, 5, 8

KM_PER_TILE = 8.0
SS = 4  # supersampling per axis
LON0, LAT0 = 15.0, 53.0
EARTH_R = 6371.0
# A polygon ring is part of the map when the middle of its box lies in this frame.
FRAME = (-25.0, 45.0, 34.0, 71.6)  # lon min, lon max, lat min, lat max
MIN_LAND = 4  # land patches smaller than this many tiles are dropped
MIN_GAP = 6.0  # least distance between two start cities, in tiles
# How many cities a country starts with besides its capital, by its GDP (million US dollars,
# Natural Earth GDP_MD, summed over the parts of a country made of several): at least the first
# value gets that many, below all of them 5.
GDP_TIERS = [(1000000, 8), (250000, 7), (50000, 6)]
GDP_DEFAULT_CITIES = 5
RESERVE = 3  # spare sites behind the start cities, used when one cannot be founded

# (id, name, Natural Earth ADM0_A3 codes of the parts, capital by name or None
# for the first capital among the parts)
NATIONS = [
    ('ALB', 'Albania', ['ALB'], None),
    ('AUT', 'Austria', ['AUT'], None),
    ('BLR', 'Belarus', ['BLR'], None),
    ('BEL', 'Belgium', ['BEL', 'LUX'], None),
    ('BIH', 'Bosnia and Herzegovina', ['BIH'], None),
    ('BGR', 'Bulgaria', ['BGR'], None),
    ('HRV', 'Croatia', ['HRV'], None),
    ('CZE', 'Czechia', ['CZE'], None),
    ('DNK', 'Denmark', ['DNK', 'FRO'], None),
    ('EST', 'Estonia', ['EST'], None),
    ('FIN', 'Finland', ['FIN', 'ALD'], None),
    ('FRA', 'France', ['FRA', 'MCO'], None),
    ('DEU', 'Germany', ['DEU'], None),
    ('GRC', 'Greece', ['GRC'], None),
    ('HUN', 'Hungary', ['HUN'], None),
    ('ISL', 'Iceland', ['ISL'], None),
    ('IRL', 'Ireland', ['IRL'], None),
    ('ITA', 'Italy', ['ITA', 'SMR', 'VAT'], 'Rome'),
    ('LVA', 'Latvia', ['LVA'], None),
    ('LTU', 'Lithuania', ['LTU'], None),
    ('MDA', 'Moldova', ['MDA'], None),
    ('NLD', 'Netherlands', ['NLD'], None),
    ('NOR', 'Norway', ['NOR'], None),
    ('POL', 'Poland', ['POL'], None),
    ('PRT', 'Portugal', ['PRT'], None),
    ('ROU', 'Romania', ['ROU'], None),
    ('SRB', 'Serbia', ['SRB'], None),
    ('SVK', 'Slovakia', ['SVK'], None),
    ('SVN', 'Slovenia', ['SVN'], None),
    ('ESP', 'Spain', ['ESP', 'AND'], None),
    ('SWE', 'Sweden', ['SWE'], None),
    ('CHE', 'Switzerland', ['CHE', 'LIE'], None),
    ('TUR', 'Turkey', ['TUR'], None),
    ('UKR', 'Ukraine', ['UKR'], None),
    ('GBR', 'United Kingdom', ['GBR', 'IMN', 'JEY', 'GGY'], None),
    # Kosovo, Montenegro and North Macedonia are each too small alone.
    ('WBK', 'Western Balkans', ['KOS', 'MNE', 'MKD'], 'Skopje'),
]
FREE_LAND = ['MLT', 'CYP', 'CYN']

# Straits narrower than a tile that would turn islands into land bridges:
# ((lon, lat), (lon, lat)) of the channel to keep open.
STRAITS = [
    ((12.50, 56.04), (12.78, 56.04)),  # Oresund between Zealand and Sweden
]

# Where a country has too few cities in Natural Earth at least MIN_GAP apart, the spot farthest from the chosen ones
# is filled up. Each such spot carries the name of a real town at or near it (the list is in the order the spots are
# chosen). A different input that needs more spots than named here stops the run.
SPARE_NAMES = {
    'Austria': ['Lienz', 'Dobersberg', 'Liezen'],
    'Belgium': ['Turnhout', 'Bouillon', 'Veurne', 'Tournai', 'Saint-Vith', 'Bree'],
    'Bosnia and Herzegovina': ['Bihać', 'Glamoč', 'Trebinje', 'Skelani'],
    'Croatia': ['Vela Luka', 'Pitomača', 'Čakovec'],
    'Denmark': ['Nexø'],
    'Estonia': ['Salme', 'Vastseliina', 'Kunda'],
    'Iceland': ['Kirkjubæjarklaustur'],
    'Ireland': ['Carndonagh', 'Belmullet'],
    'Latvia': ['Vecpiebalga', 'Nereta', 'Auce', 'Limbaži'],
    'Lithuania': ['Tauragė', 'Adutiškis', 'Kalvarija', 'Utena', 'Varėna'],
    'Moldova': ['Lipcani', 'Rîbnița', 'Basarabeasca', 'Ungheni', 'Otaci'],
    'Netherlands': ['Enschede', 'Den Helder', 'Emmen', 'Venray'],
    'Serbia': ['Donji Milanovac', 'Tutin', 'Bosilegrad', 'Bela Crkva', 'Bor'],
    'Slovakia': ['Kežmarok', 'Snina', 'Bardejov', 'Nitra', 'Hnúšťa', 'Veľký Krtíš'],
    'Slovenia': ['Nova Gorica', 'Črnomelj', 'Koper', 'Celje', 'Murska Sobota', 'Kranjska Gora', 'Ravne na Koroškem'],
    'Switzerland': ['Scuol', 'La Chaux-de-Fonds'],
    'Western Balkans': ['Berovo', 'Žabljak', 'Kavadarci', 'Danilovgrad', 'Leposavić', 'Kičevo'],
}


def fetch(cache, name):
    path = os.path.join(cache, name)
    if not os.path.exists(path):
        os.makedirs(cache, exist_ok=True)
        print('downloading', name, file=sys.stderr)
        urllib.request.urlretrieve(BASE + name, path)
    with open(path, 'rb') as f:
        raw = f.read()
    if hashlib.sha256(raw).hexdigest() != INPUT_SHA256.get(name):
        print('WARNING: %s is not the file the committed data was made from (SHA-256 differs); '
              'the output may differ from europe_data.dart' % name, file=sys.stderr)
    return json.loads(raw.decode('utf-8'))


def laea(lon, lat):
    """Lambert azimuthal equal-area projection: (x, y) in km, y to the north."""
    l, p = math.radians(lon - LON0), math.radians(lat)
    p0 = math.radians(LAT0)
    k = math.sqrt(2 / (1 + math.sin(p0) * math.sin(p) + math.cos(p0) * math.cos(p) * math.cos(l)))
    x = EARTH_R * k * math.cos(p) * math.sin(l)
    y = EARTH_R * k * (math.cos(p0) * math.sin(p) - math.sin(p0) * math.cos(p) * math.cos(l))
    return x, y


def rings_of(geometry):
    """The exterior rings of a Polygon or MultiPolygon (holes are left out)."""
    if geometry['type'] == 'Polygon':
        return [geometry['coordinates'][0]]
    return [poly[0] for poly in geometry['coordinates']]


def in_frame(ring):
    lons = [p[0] for p in ring]
    lats = [p[1] for p in ring]
    cx, cy = (min(lons) + max(lons)) / 2, (min(lats) + max(lats)) / 2
    return FRAME[0] <= cx <= FRAME[1] and FRAME[2] <= cy <= FRAME[3]


def lines_of(geometry):
    """The lines of a LineString or MultiLineString."""
    if geometry['type'] == 'LineString':
        return [geometry['coordinates']]
    if geometry['type'] == 'MultiLineString':
        return geometry['coordinates']
    return []


def inv_laea(x, y):
    """The inverse of [laea]: (lon, lat) in degrees from x, y in km (numpy arrays)."""
    p0, l0 = math.radians(LAT0), math.radians(LON0)
    rho = np.sqrt(x * x + y * y)
    rho = np.where(rho == 0, 1e-9, rho)
    c = 2 * np.arcsin(np.clip(rho / (2 * EARTH_R), -1, 1))
    lat = np.arcsin(np.cos(c) * math.sin(p0) + y * np.sin(c) * math.cos(p0) / rho)
    lon = l0 + np.arctan2(x * np.sin(c), rho * math.cos(p0) * np.cos(c) - y * math.sin(p0) * np.sin(c))
    return np.degrees(lon), np.degrees(lat)


def mercator_tile(lon, lat, zoom):
    """The (fractional) tile column and row of Web Mercator."""
    n = 2 ** zoom
    x = (lon + 180) / 360 * n
    r = math.radians(lat)
    y = (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n
    return x, y


def fetch_dem(cache):
    """The elevation of the frame as one array (metres), and the tile column and row of its corner."""
    x0 = int(mercator_tile(FRAME[0], 0, DEM_ZOOM)[0])
    x1 = int(mercator_tile(FRAME[1], 0, DEM_ZOOM)[0])
    y0 = int(mercator_tile(0, FRAME[3], DEM_ZOOM)[1])
    y1 = int(mercator_tile(0, FRAME[2], DEM_ZOOM)[1])
    folder = os.path.join(cache, 'dem')
    os.makedirs(folder, exist_ok=True)
    wanted = [(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)]

    def get(xy):
        path = os.path.join(folder, 'z%d_%d_%d.png' % (DEM_ZOOM, xy[0], xy[1]))
        if not os.path.exists(path):
            urllib.request.urlretrieve(DEM_URL % (DEM_ZOOM, xy[0], xy[1]), path)
        return path

    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        paths = list(pool.map(get, wanted))
    digest = hashlib.sha256()
    for path in sorted(paths):
        with open(path, 'rb') as f:
            digest.update(os.path.basename(path).encode())
            digest.update(hashlib.sha256(f.read()).digest())
    if digest.hexdigest() != INPUT_SHA256['dem']:
        print('WARNING: the elevation tiles are not the ones the committed data was made from (SHA-256 differs); '
              'the output may differ from europe_data.dart', file=sys.stderr)
    mosaic = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256), np.float32)
    for (x, y), path in zip(wanted, paths):
        a = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
        mosaic[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
    return mosaic, x0, y0


def elevation(mosaic, x0, y0, xmin, ymax, w, h):
    """The mean and the highest height of the land in each tile of the map (4 x 4 samples a tile)."""
    cols, rows = np.arange(w)[None, :], np.arange(h)[:, None]
    total = np.zeros((h, w), np.float32)
    top = np.full((h, w), -1e9, np.float32)
    for i in range(SS):
        for j in range(SS):
            px = xmin + (cols + (i + 0.5) / SS) * KM_PER_TILE + np.zeros((h, 1))
            py = ymax - (rows + (j + 0.5) / SS) * KM_PER_TILE + np.zeros((1, w))
            lon, lat = inv_laea(px, py)
            gx = (lon + 180) / 360 * 2 ** DEM_ZOOM * 256
            r = np.radians(lat)
            gy = (1 - np.log(np.tan(r) + 1 / np.cos(r)) / math.pi) / 2 * 2 ** DEM_ZOOM * 256
            ix = np.clip((gx - x0 * 256).astype(int), 0, mosaic.shape[1] - 1)
            iy = np.clip((gy - y0 * 256).astype(int), 0, mosaic.shape[0] - 1)
            e = mosaic[iy, ix]
            total += e
            top = np.maximum(top, e)
    return total / (SS * SS), top


def drop_small(mask, least):
    """Removes the patches of [mask] (four neighbours) smaller than [least] tiles."""
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or seen[y, x]:
                continue
            comp, q = [], deque([(y, x)])
            seen[y, x] = True
            while q:
                cy, cx = q.popleft()
                comp.append((cy, cx))
                for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if len(comp) < least:
                for cy, cx in comp:
                    mask[cy, cx] = False
    return mask


def varint(n):
    out = bytearray()
    while n >= 0x80:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    out.append(n)
    return bytes(out)


def encode_raster(arr):
    """Row by row: runs of 'same as the row above' (255) and runs of one id."""
    h, w = arr.shape
    out = bytearray()
    prev = np.zeros(w, dtype=np.uint8)
    for y in range(h):
        row = arr[y]
        x = 0
        while x < w:
            start = x
            if row[x] == prev[x]:
                while x < w and row[x] == prev[x]:
                    x += 1
                out.append(255)
            else:
                v = row[x]
                while x < w and row[x] == v and row[x] != prev[x]:
                    x += 1
                out.append(int(v))
            out += varint(x - start)
        prev = row
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--cache', default=os.path.expanduser('~/.cache/strategytown-europe'))
    ap.add_argument('--preview', default='')
    ap.add_argument('--out', default=os.path.join(
        os.path.dirname(__file__), '..', '..', 'packages', 'game_world', 'lib', 'src', 'maps', 'europe', 'europe_data.dart'))
    args = ap.parse_args()

    countries = fetch(args.cache, COUNTRIES)['features']
    places = fetch(args.cache, PLACES)['features']

    nations = sorted(NATIONS, key=lambda n: n[1])
    id_of_code = {}
    for i, (_, _, codes, _) in enumerate(nations):
        for c in codes:
            id_of_code[c] = i + 2
    for c in FREE_LAND:
        id_of_code[c] = 1

    # --- the rings of the map, in km ---
    shapes = []  # (id, [(x_km, y_km)])
    for f in countries:
        code = f['properties']['ADM0_A3']
        if code not in id_of_code:
            continue
        for ring in rings_of(f['geometry']):
            if in_frame(ring):
                shapes.append((id_of_code[code], [laea(lon, lat) for lon, lat in ring]))
    xs = [p[0] for _, r in shapes for p in r]
    ys = [p[1] for _, r in shapes for p in r]
    pad = 2 * KM_PER_TILE
    xmin, xmax = min(xs) - pad, max(xs) + pad
    ymin, ymax = min(ys) - pad, max(ys) + pad
    w = int(math.ceil((xmax - xmin) / KM_PER_TILE))
    h = int(math.ceil((ymax - ymin) / KM_PER_TILE))
    origin_x, origin_y = -(w // 2), -(h // 2)

    def to_px(x_km, y_km, scale):
        return ((x_km - xmin) / KM_PER_TILE * scale, (ymax - y_km) / KM_PER_TILE * scale)

    # --- draw at SS times the size, then the majority of each tile ---
    img = Image.new('L', (w * SS, h * SS), 0)
    draw = ImageDraw.Draw(img)
    for nid, ring in sorted(shapes, key=lambda s: s[0]):
        pts = [to_px(x, y, SS) for x, y in ring]
        draw.polygon(pts, fill=nid, outline=nid)
    big = np.asarray(img, dtype=np.uint8).reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, SS * SS)
    land = (big > 0).sum(-1) * 2 >= SS * SS
    counts = np.stack([(big == i).sum(-1) for i in range(len(nations) + 2)])
    counts[0] = 0
    grid = np.where(land, counts.argmax(0), 0).astype(np.uint8)

    # --- keep straits open ---
    for (a, b) in STRAITS:
        ax, ay = to_px(*laea(*a), 1)
        bx, by = to_px(*laea(*b), 1)
        n = int(max(abs(bx - ax), abs(by - ay)) * 2) + 2
        for k in range(n + 1):
            t = k / n
            cx, cy = int(ax + (bx - ax) * t), int(ay + (by - ay) * t)
            if 0 <= cx < w and 0 <= cy < h:
                grid[cy, cx] = 0

    # --- drop specks of land ---
    seen = np.zeros_like(grid, dtype=bool)
    for y in range(h):
        for x in range(w):
            if grid[y, x] == 0 or seen[y, x]:
                continue
            comp, q = [], deque([(y, x)])
            seen[y, x] = True
            while q:
                cy, cx = q.popleft()
                comp.append((cy, cx))
                for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                    if 0 <= ny < h and 0 <= nx < w and grid[ny, nx] != 0 and not seen[ny, nx]:
                        seen[ny, nx] = True
                        q.append((ny, nx))
            if len(comp) < MIN_LAND:
                for cy, cx in comp:
                    grid[cy, cx] = 0

    tiles_of = {i + 2: int((grid == i + 2).sum()) for i in range(len(nations))}
    land = grid > 0

    # --- mountains from the elevation ---
    mosaic, dem_x0, dem_y0 = fetch_dem(args.cache)
    mean, top = elevation(mosaic, dem_x0, dem_y0, xmin, ymax, w, h)
    pad = np.pad(mean, 2, mode='edge')
    lowest = np.full(mean.shape, 1e9, np.float32)
    for dy in range(5):
        for dx in range(5):
            lowest = np.minimum(lowest, pad[dy:dy + h, dx:dx + w])
    mountain = land & (((mean >= MOUNTAIN_MEAN) & (mean - lowest >= MOUNTAIN_RELIEF)) | ((top >= RIDGE_MAX) & (mean >= RIDGE_MEAN)))
    mountain = drop_small(mountain, 2)

    # --- lakes and rivers from Natural Earth ---
    lakes_img = Image.new('L', (w * SS, h * SS), 0)
    lakes_draw = ImageDraw.Draw(lakes_img)
    for f in fetch(args.cache, LAKES)['features']:
        if (f['properties']['scalerank'] or 99) > LAKE_RANK:
            continue
        for ring in rings_of(f['geometry']):
            if in_frame(ring):
                lakes_draw.polygon([to_px(*laea(lon, lat), SS) for lon, lat in ring], fill=255)
    lake = (np.asarray(lakes_img).reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, SS * SS) > 0).sum(-1) * 2 >= SS * SS
    lake = drop_small(lake & land, 3)

    rivers_img = Image.new('L', (w * SS, h * SS), 0)
    rivers_draw = ImageDraw.Draw(rivers_img)
    ford_points = []
    for f in fetch(args.cache, RIVERS)['features']:
        p = f['properties']
        if p['featurecla'] != 'River' or (p['scalerank'] or 99) > RIVER_RANK:
            continue
        for line in lines_of(f['geometry']):
            if len(line) < 2 or not in_frame(line):
                continue
            km = [laea(lon, lat) for lon, lat in line]
            rivers_draw.line([to_px(x, y, SS) for x, y in km], fill=255, width=max(1, int(round(SS * 0.9))))
            # a ford every FORD_SPACING tiles along the river (in tiles of the map)
            tp = [to_px(x, y, 1) for x, y in km]
            ahead = FORD_SPACING / 2
            for (ax, ay), (bx, by) in zip(tp, tp[1:]):
                length = math.hypot(bx - ax, by - ay)
                at = 0.0
                while length > 0 and at + ahead <= length:
                    at += ahead
                    ford_points.append((ax + (bx - ax) * at / length, ay + (by - ay) * at / length))
                    ahead = FORD_SPACING
                ahead -= length - at
    river = (np.asarray(rivers_img).reshape(h, SS, w, SS).transpose(0, 2, 1, 3).reshape(h, w, SS * SS) > 0).sum(-1) >= 6
    river = drop_small(river & land & ~lake, 2)
    ford = np.zeros_like(river)
    for fx, fy in ford_points:
        best = None
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                x, y = int(fx) + dx, int(fy) + dy
                if 0 <= x < w and 0 <= y < h and river[y, x]:
                    d = (x + 0.5 - fx) ** 2 + (y + 0.5 - fy) ** 2
                    if best is None or d < best[0]:
                        best = (d, x, y)
        if best is not None:
            ford[best[2], best[1]] = True
    water = np.where(lake, 2, np.where(ford, 3, np.where(river, 1, 0))).astype(np.uint8)
    terrain = ((mountain & (water == 0)).astype(np.uint8) | (water << 1)).astype(np.uint8)
    free = land & (terrain == 0)

    # --- cities ---
    pop_by_code = {}
    capitals = {}
    for f in places:
        p = f['properties']
        code = p['adm0_a3']
        if code not in id_of_code or id_of_code[code] < 2:
            continue
        item = (p['pop_max'] or 0, p['name'], p['longitude'], p['latitude'], code)
        pop_by_code.setdefault(id_of_code[code], []).append(item)
        if p['featurecla'] == 'Admin-0 capital':
            capitals.setdefault(id_of_code[code], []).append(item)

    def tile_of(lon, lat):
        px, py = to_px(*laea(lon, lat), 1)
        return int(px), int(py)

    def snap(col, row, nid, radius=3):
        best = None
        for dy in range(-radius, radius + 1):
            for dx in range(-radius, radius + 1):
                x, y = col + dx, row + dy
                if 0 <= x < w and 0 <= y < h and grid[y, x] == nid and terrain[y, x] == 0:
                    d = dx * dx + dy * dy
                    if best is None or d < best[0]:
                        best = (d, x, y)
        return None if best is None else (best[1], best[2])

    gdp_by_code = {f['properties']['ADM0_A3']: f['properties']['GDP_MD'] or 0 for f in countries}
    gdp_of = {i + 2: sum(gdp_by_code.get(c, 0) for c in codes) for i, (_, _, codes, _) in enumerate(nations)}

    def quota(nid):
        for limit, n in GDP_TIERS:
            if gdp_of[nid] >= limit:
                return n
        return GDP_DEFAULT_CITIES

    sites = {}  # nation id -> [(name, col, row)]
    taken = []  # every chosen tile of every nation
    # capitals first, so that no ordinary city takes their place
    for i, (code, name, codes, capname) in enumerate(nations):
        nid = i + 2
        cands = capitals.get(nid, [])
        if capname:
            cands = [c for c in pop_by_code[nid] if c[1] == capname] or cands
        else:
            cands = sorted(cands, key=lambda c: (codes.index(c[4]), -c[0]))
        if not cands:
            sys.exit('no capital for ' + name)
        _, cname, lon, lat, _ = cands[0]
        t = tile_of(lon, lat)
        s = snap(t[0], t[1], nid, 6)
        if s is None:
            sys.exit('capital %s lies outside its country' % cname)
        sites[nid] = [(cname, s[0], s[1])]
        taken.append(s)

    for i, (code, name, codes, _) in enumerate(nations):
        nid = i + 2
        want = 1 + quota(nid) + RESERVE
        chosen = sites[nid]
        for pop, cname, lon, lat, _ in sorted(pop_by_code[nid], key=lambda c: -c[0]):
            if len(chosen) >= want:
                break
            if any(cname == c[0] for c in chosen):
                continue
            t = tile_of(lon, lat)
            s = snap(t[0], t[1], nid)
            if s is None:
                continue
            if any(math.hypot(s[0] - a, s[1] - b) < MIN_GAP for a, b in taken):
                continue
            chosen.append((cname, s[0], s[1]))
            taken.append(s)
        # not enough real cities: the free spot farthest from the chosen sites
        ys_, xs_ = np.nonzero((grid == nid) & (terrain == 0))
        k = 0
        while len(chosen) < want:
            tk = np.array(taken, dtype=np.float64)
            best, best_d = None, -1.0
            for j in range(0, len(xs_), 4000):
                px, py = xs_[j:j + 4000, None], ys_[j:j + 4000, None]
                d = np.sqrt((px - tk[None, :, 0]) ** 2 + (py - tk[None, :, 1]) ** 2).min(1)
                m = int(d.argmax())
                if d[m] > best_d:
                    best_d, best = float(d[m]), (int(xs_[j + m]), int(ys_[j + m]))
            if best is None or best_d < MIN_GAP:
                break
            names = SPARE_NAMES.get(name, [])
            if k >= len(names):
                sys.exit('no town name in SPARE_NAMES for spot %d of %s at column %d, row %d' % (k + 1, name, best[0], best[1]))
            chosen.append((names[k], best[0], best[1]))
            k += 1
            taken.append(best)

    every = [c[0] for lst in sites.values() for c in lst]
    twice = sorted({n for n in every if every.count(n) > 1})
    if twice:
        sys.exit('two sites with the same name: ' + ', '.join(twice))

    # --- the Dart file ---
    body = base64.b64encode(encode_raster(grid)).decode('ascii')
    chunks = [body[j:j + 100] for j in range(0, len(body), 100)]
    terrain_body = base64.b64encode(encode_raster(terrain)).decode('ascii')
    terrain_chunks = [terrain_body[j:j + 100] for j in range(0, len(terrain_body), 100)]
    out = []
    out.append('// GENERATED by tool/europe_map/build_europe.py from Natural Earth (public domain) and elevation tiles of')
    out.append('// the AWS Open Data terrain tiles. Do not edit.')
    out.append('// Tile of the game = column + europeOriginX, row + europeOriginY. Ids of the raster: 0 sea,')
    out.append('// 1 free land, 2 + index in [europeNations] a country (the list is sorted by name).')
    out.append('// ignore_for_file: lines_longer_than_80_chars')
    out.append("import 'europe_nation.dart';")
    out.append('')
    out.append('const int europeWidth = %d;' % w)
    out.append('const int europeHeight = %d;' % h)
    out.append('const int europeOriginX = %d;' % origin_x)
    out.append('const int europeOriginY = %d;' % origin_y)
    out.append('const double europeKmPerTile = %s;' % KM_PER_TILE)
    out.append('')
    out.append('/// Run-length encoded, see `EuropeRaster`.')
    out.append('const String europeRaster =')
    for j, c in enumerate(chunks):
        out.append("    '%s'%s" % (c, ';' if j == len(chunks) - 1 else ''))
    out.append('')
    out.append('/// The terrain on the land, encoded like [europeRaster]: bit 0 a mountain range, bits 1 and 2 the water')
    out.append('/// on the land (0 none, 1 river, 2 lake, 3 ford).')
    out.append('const String europeTerrain =')
    for j, c in enumerate(terrain_chunks):
        out.append("    '%s'%s" % (c, ';' if j == len(terrain_chunks) - 1 else ''))
    out.append('')
    out.append('const List<EuropeNation> europeNations = [')
    for i, (code, name, codes, _) in enumerate(nations):
        nid = i + 2
        n_cities = quota(nid)
        out.append("  EuropeNation(")
        out.append("    id: '%s',\n    name: '%s',\n    tiles: %d,\n    gdp: %d,\n    cities: %d," % (code, name, tiles_of[nid], gdp_of[nid], n_cities))
        out.append('    sites: [')
        for cname, col, row in sites[nid]:
            out.append("      EuropeSite('%s', %d, %d)," % (cname.replace("'", "\\'"), col + origin_x, row + origin_y))
        out.append('    ],\n  ),')
    out.append('];')
    out.append('')
    path = os.path.normpath(args.out)
    with open(path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out))
    print('wrote', path, '%dx%d tiles, %d nations, raster %d + terrain %d bytes' % (w, h, len(nations), len(body), len(terrain_body)))
    print('mountains %d tiles, rivers %d, fords %d, lakes %d' % (int((terrain & 1).sum()), int((water == 1).sum()), int((water == 3).sum()), int((water == 2).sum())))
    for i, (code, name, _, _) in enumerate(nations):
        nid = i + 2
        g = grid == nid
        print('  %-24s %5d tiles (%2d%% mountain, %2d%% water)  GDP %8d M$  %d+1 cities  (%d sites)  capital %s' % (
            name, tiles_of[nid], 100 * int(((terrain & 1) > 0)[g].sum()) // max(1, tiles_of[nid]),
            100 * int((water > 0)[g].sum()) // max(1, tiles_of[nid]), gdp_of[nid], quota(nid), len(sites[nid]), sites[nid][0][0]))

    if args.preview:
        scale = 2
        pal = {0: (36, 74, 128), 1: (150, 150, 150)}
        rng = np.random.RandomState(7)
        for i in range(len(nations)):
            pal[i + 2] = tuple(int(v) for v in rng.randint(70, 230, 3))
        rgb = np.zeros((h, w, 3), dtype=np.uint8)
        for k, c in pal.items():
            rgb[grid == k] = c
        rgb[(terrain & 1) > 0] = (95, 95, 100)
        rgb[(water == 1) | (water == 2)] = (60, 120, 210)
        rgb[water == 3] = (230, 210, 90)
        im = Image.fromarray(rgb).resize((w * scale, h * scale), Image.NEAREST)
        d = ImageDraw.Draw(im)
        for nid, lst in sites.items():
            for j, (_, col, row) in enumerate(lst):
                r = 4 if j == 0 else 2
                cx, cy = col * scale + scale // 2, row * scale + scale // 2
                d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(0, 0, 0) if j == 0 else (255, 255, 255))
        im.save(args.preview)
        print('preview', args.preview)


if __name__ == '__main__':
    main()
