"""Kit of the realistic land units: parts are modelled in METRES (front = -y, up = +z, ground at z = 0), textured from one
shared 512 px atlas of muted materials, smooth shaded with hard edges, and darkened by occlusion and ground dirt baked
into the vertex colours. Import after modelkit (which takes the output folder from the command line)."""
import math, os
import numpy as np
from PIL import Image
import bpy, bmesh
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree
from modelkit import OUT, TEX, fbm, noise

# ------------------------------------------------------------------ the atlas
ATLAS = 512
COLS = 5
CELL = ATLAS // COLS
TILES = {  # name: (sRGB colour, grain, variation, roughness look)
    'paint': (0x6C6D4E, .05, .16), 'paint_dark': (0x55563C, .05, .14), 'steel': (0x3B3D3E, .07, .18),
    'gunmetal': (0x2A2B2C, .06, .14), 'track': (0x302C26, .12, .25), 'rubber': (0x22211F, .05, .10),
    'canvas': (0x7E7354, .09, .14), 'uniform': (0x6B6749, .08, .14), 'trousers': (0x5A573E, .08, .14),
    'leather': (0x3C2C1E, .07, .18), 'wood': (0x55402C, .06, .22), 'skin': (0xB2876A, .03, .08),
    'helmet': (0x53573A, .04, .14), 'glass': (0x1C2830, .02, .25), 'boot': (0x2A2119, .06, .15), 'brass': (0x7A6436, .06, .2),
    'red': (0x5E2C24, .06, .16), 'coat': (0x35373A, .06, .14), 'hide': (0x6B6560, .08, .2), 'ivory': (0xC2B89A, .03, .1),
    'stone': (0x7A756B, .1, .2), 'sand': (0x8A7A55, .06, .14),
}
NAMES = list(TILES)

def write_atlas():
    path = os.path.join(TEX, 'atlas_land.jpg')
    img = np.zeros((ATLAS, ATLAS, 3), np.float32)
    ys, xs = np.mgrid[0:CELL, 0:CELL].astype(np.float32) / CELL
    for i, (name, (rgb, grain, var)) in enumerate(TILES.items()):
        base = np.array([(rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255], np.float32) / 255
        low = fbm(CELL, 100 + i, 3, 3) - .5
        fine = noise(CELL, 64, 200 + i) - .5
        v = 1 + low * var * 1.6 + fine * grain * 2
        if name == 'wood':
            v += .12 * np.sin(xs * 70 + low * 14)
        if name in ('canvas', 'uniform', 'trousers'):
            v += .035 * np.sin(xs * 2 * np.pi * 32) * np.sin(ys * 2 * np.pi * 32)
        tile = base[None, None, :] * v[..., None]
        if name.startswith('paint') or name in ('helmet', 'sand'):                       # dust and a few worn scratches
            dust = np.clip(fbm(CELL, 300 + i, 5, 3) - .55, 0, 1)[..., None] * 1.2
            tile = tile * (1 - dust) + np.array([.42, .36, .25]) * dust
            r = np.random.default_rng(400 + i)
            for _ in range(26):
                x, y = r.integers(4, CELL - 14), r.integers(4, CELL - 4)
                tile[y, x:x + r.integers(3, 9)] *= .72 if r.random() < .6 else 1.3
        cx, cy = (i % COLS) * CELL, (i // COLS) * CELL
        img[cy:cy + CELL, cx:cx + CELL] = np.clip(tile, 0, 1)
    Image.fromarray((img * 255).astype(np.uint8)).save(path, quality=88)
    return path

def atlas_material(path):
    m = bpy.data.materials.new('land_atlas'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value = .78
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path)
    col = nt.nodes.new('ShaderNodeVertexColor'); col.layer_name = 'Color'
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1.0
    nt.links.new(t.outputs['Color'], mix.inputs['A']); nt.links.new(col.outputs['Color'], mix.inputs['B'])
    nt.links.new(mix.outputs['Result'], b.inputs['Base Color'])
    return m

def owner_material():
    m = bpy.data.materials.new('owner_cloth'); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (.10, .22, .48, 1)
    b.inputs['Roughness'].default_value = .75
    return m

# ------------------------------------------------------------------ parts
class Model:
    """collects the parts; `scale` turns metres into map units (one unit = one tile)"""
    def __init__(self, name, scale):
        self.name, self.scale = name, scale
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new('UVMap')
        self.mats = [atlas_material(write_atlas()), owner_material()]

    def _paint(self, faces, tile):
        """box projected texture coordinates inside the atlas tile of the material ('owner' = the team colour). All faces of
        one part that look the same way share one projection, so neighbouring faces share their vertices."""
        groups = {}
        for f in faces:
            f.normal_update()
            if tile == 'owner':
                f.material_index = 1
                continue
            groups.setdefault(max(range(3), key=lambda i: abs(f.normal[i])), []).append(f)
        for axis, group in groups.items():
            a, b = [i for i in range(3) if i != axis]
            us = [l.vert.co[a] for f in group for l in f.loops]
            vs = [l.vert.co[b] for f in group for l in f.loops]
            lo = (min(us), min(vs))
            span = max(max(us) - lo[0], max(vs) - lo[1], 1e-6)
            metres = max(span, 2.2 if self.scale < .1 else .7)          # one tile covers at least this many metres
            shift = ((lo[0] * .37 + lo[1] * .61 + axis * .23) % 1) * max(0, 1 - span / metres)
            i = NAMES.index(tile); pad = 3 / ATLAS; size = CELL / ATLAS - 2 * pad
            u0, v0 = (i % COLS) * CELL / ATLAS + pad, 1 - (i // COLS + 1) * CELL / ATLAS + pad
            for f in group:
                for l in f.loops:
                    l[self.uv].uv = (u0 + size * ((l.vert.co[a] - lo[0]) / metres + shift),
                                     v0 + size * ((l.vert.co[b] - lo[1]) / metres + shift))

    def _since(self, before, tile):
        faces = [f for f in self.bm.faces if f not in before]
        bmesh.ops.recalc_face_normals(self.bm, faces=faces)
        self._paint(faces, tile)
        return faces

    def _bevel(self, verts, width):
        if width:
            edges = list(dict.fromkeys(e for v in verts for e in v.link_edges))           # keeps the order of the edges
            bmesh.ops.bevel(self.bm, geom=edges, offset=width, segments=1, affect='EDGES', clamp_overlap=True)

    def box(self, c, s, tile, rot=(0, 0, 0), bevel=0.0):
        before = set(self.bm.faces)
        verts = bmesh.ops.create_cube(self.bm, size=1.0)['verts']
        rm = Euler(rot, 'XYZ').to_matrix()
        for v in verts:
            v.co = rm @ Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        self._bevel(verts, bevel)
        return self._since(before, tile)

    def rod(self, p0, p1, r, tile, r1=None, seg=12, caps=True, bevel=0.0):
        """cylinder or cone from p0 to p1"""
        p0, p1 = Vector(p0), Vector(p1); d = p1 - p0
        before = set(self.bm.faces)
        verts = bmesh.ops.create_cone(self.bm, cap_ends=caps, segments=seg, radius1=r, radius2=r if r1 is None else r1,
                                      depth=d.length)['verts']
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        for v in verts:
            v.co = q @ v.co + (p0 + p1) / 2
        self._bevel(verts, bevel)
        return self._since(before, tile)

    def cable(self, pts, r, tile, seg=4):
        for p, q in zip(pts[:-1], pts[1:]):
            self.rod(p, q, r, tile, seg=seg, caps=False)

    def ball(self, c, r, tile, seg=14, rings=8, cut=None, rot=(0, 0, 0)):
        """ellipsoid; `cut` drops everything below that fraction of the height (a dome)"""
        before = set(self.bm.faces)
        verts = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings, radius=1.0)['verts']
        rm = Euler(rot, 'XYZ').to_matrix()
        for v in verts:
            z = v.co.z if cut is None else max(v.co.z, cut)
            v.co = rm @ Vector((v.co.x * r[0], v.co.y * r[1], z * r[2])) + Vector(c)
        return self._since(before, tile)

    def side(self, profile, x0, x1, tile, bevel=0.0):
        """side profile [(y, z), ...] extruded from x0 to x1"""
        before = set(self.bm.faces)
        a = [self.bm.verts.new((x0, y, z)) for y, z in profile]
        b = [self.bm.verts.new((x1, y, z)) for y, z in profile]
        self.bm.faces.new(a); self.bm.faces.new(list(reversed(b)))
        for i in range(len(a)):
            self.bm.faces.new((a[i], b[i], b[(i + 1) % len(a)], a[(i + 1) % len(a)]))
        bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in self.bm.faces if f not in before])
        self._bevel(a + b, bevel)
        return self._since(before, tile)

    def loft(self, rings, tile, bevel=0.0):
        """solid through the outlines `rings` [[(x, y, z), ...], ...], all with the same number of points"""
        before = set(self.bm.faces)
        vs = [[self.bm.verts.new(p) for p in ring] for ring in rings]
        n = len(vs[0])
        self.bm.faces.new(list(reversed(vs[0]))); self.bm.faces.new(vs[-1])
        for a, b in zip(vs[:-1], vs[1:]):
            for i in range(n):
                self.bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bmesh.ops.recalc_face_normals(self.bm, faces=[f for f in self.bm.faces if f not in before])
        self._bevel([v for ring in vs for v in ring], bevel)
        return self._since(before, tile)

    # -------------------------------------------------------------- finish
    def _bake(self, me):
        """vertex colours: ambient occlusion (rays against the model and the ground) and dust near the ground"""
        tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [list(p.vertices) for p in me.polygons])
        rng = np.random.default_rng(7)
        dirs = []
        while len(dirs) < 40:
            d = Vector(rng.normal(size=3)).normalized()
            dirs.append(d)
        reach = .09 * (.45 / .45)
        tall = max(v.co.z for v in me.vertices)
        attr = me.color_attributes.new('Color', 'BYTE_COLOR', 'CORNER')
        cache, corners = {}, []
        for poly in me.polygons:
            centre = Vector(poly.center); n = Vector(poly.normal)
            for li in poly.loop_indices:
                p = me.vertices[me.loops[li].vertex_index].co.lerp(centre, .18) + n * .0015
                key = (round(p.x, 4), round(p.y, 4), round(p.z, 4), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    hit = total = 0.0
                    for d in dirs:
                        w = d.dot(n)
                        if w <= .1:
                            continue
                        total += w
                        loc, _, _, dist = tree.ray_cast(p, d, reach)
                        ground = d.z < 0 and p.z / -d.z < reach
                        if loc is not None:
                            hit += w * (1 - dist / reach * .5)
                        elif ground:
                            hit += w * .6
                    ao = 1 - .62 * (hit / total if total else 0)
                    height = .80 + .20 * min(1, p.z / (tall * .65))                 # darker towards the ground
                    cache[key] = max(.22, ao * height)
                dust = max(0, 1 - p.z / (tall * .28))
                vi = me.loops[li].vertex_index
                corners.append((li, (vi, round(n.x, 0), round(n.y, 0), round(n.z, 0)), cache[key], dust))
        shared = {}
        for _, key, v, dust in corners:
            shared.setdefault(key, []).append((v, dust))
        for li, key, _, _ in corners:
            vals = shared[key]
            v = sum(x[0] for x in vals) / len(vals)
            dust = sum(x[1] for x in vals) / len(vals)
            attr.data[li].color = (v, v * (1 - .06 * dust), v * (1 - .16 * dust), 1)

    def export(self):
        bm = self.bm
        for v in bm.verts:
            v.co *= self.scale
        for f in bm.faces:
            f.smooth = True
        me = bpy.data.meshes.new(self.name); bm.to_mesh(me); bm.free()
        for m in self.mats:
            me.materials.append(m)
        me.set_sharp_from_angle(angle=math.radians(50))
        me.update()
        self._bake(me)
        ob = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(ob)
        me.calc_loop_triangles()
        size = [max(v.co[i] for v in me.vertices) - min(v.co[i] for v in me.vertices) for i in range(3)]
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        path = f'{OUT}/{self.name}.glb'
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True,
                                  export_apply=True, export_image_format='AUTO', export_vertex_color='ACTIVE')
        print(f'{self.name}: size {size[0]:.3f} x {size[1]:.3f} x {size[2]:.3f}  triangles {len(me.loop_triangles)}'
              f'  file {os.path.getsize(path) // 1024} kB')
