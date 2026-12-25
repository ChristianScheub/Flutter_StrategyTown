"""Shared parts of the chapter portraits: low-poly solids in muted paint."""
import math
import bpy
from mathutils import Vector

_materials = {}


def _linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def paint(hex_colour, rough=0.75, metal=0.0):
    key = (hex_colour, rough, metal)
    if key not in _materials:
        m = bpy.data.materials.new(f'p{hex_colour:06x}_{rough}_{metal}')
        m.use_nodes = True
        b = m.node_tree.nodes['Principled BSDF']
        rgb = [_linear((hex_colour >> s & 255) / 255) for s in (16, 8, 0)]
        b.inputs['Base Color'].default_value = (*rgb, 1)
        b.inputs['Roughness'].default_value = rough
        b.inputs['Metallic'].default_value = metal
        _materials[key] = m
    return _materials[key]


def mesh(name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def loft(rings, mat, seg=16, arc=(0, 360), caps=True, thick=0.0):
    """A skin over [rings] (z, rx, ry[, x, y]). Angles: 270 faces the viewer."""
    full = arc[1] - arc[0] >= 360
    n = seg if full else seg + 1
    verts, faces = [], []
    for r in rings:
        z, rx, ry = r[:3]
        cx, cy = r[3:] if len(r) > 3 else (0, 0)
        for i in range(n):
            a = math.radians(arc[0] + (arc[1] - arc[0]) * i / seg)
            verts.append((cx + rx * math.cos(a), cy + ry * math.sin(a), z))
    for j in range(len(rings) - 1):
        for i in range(seg):
            a, b = j * n + i, j * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
    if caps and full:
        faces.append(tuple(reversed(range(n))))
        faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    ob = mesh('loft', verts, faces, mat)
    if thick:
        mod = ob.modifiers.new('thick', 'SOLIDIFY')
        mod.thickness = thick
        mod.offset = 0
    return ob


def ball(at, size, mat, sub=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, location=at, rotation=[math.radians(r) for r in rot])
    ob = bpy.context.object
    ob.scale = size if isinstance(size, (tuple, list)) else (size,) * 3
    ob.data.materials.append(mat)
    return ob


def box(at, size, mat, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=[math.radians(r) for r in rot])
    ob = bpy.context.object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    if bevel:
        mod = ob.modifiers.new('bevel', 'BEVEL')
        mod.width = bevel
        mod.segments = 1
    return ob


def rod(a, b, r, mat, r2=None, seg=10):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r if r2 is None else r2,
                                    depth=d.length, location=(a + b) / 2)
    ob = bpy.context.object
    ob.rotation_mode = 'QUATERNION'
    ob.rotation_quaternion = d.to_track_quat('Z', 'Y')
    ob.data.materials.append(mat)
    return ob


def limb(points, radii, mat, seg=12, steps=6):
    """An arm: one closed skin round the bend through [points], no joints that cut into each other."""
    pts = [Vector(p) for p in points]
    path, sizes = [pts[0]], [radii[0]]
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(1, steps + 1):
            t = k / steps
            path.append(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            sizes.append(radii[i] + (radii[i + 1] - radii[i]) * t)
    verts, faces, normal = [], [], None
    for i, (p, r) in enumerate(zip(path, sizes)):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        normal = along.orthogonal() if normal is None else (normal - along * normal.dot(along))
        normal.normalize()
        side = along.cross(normal)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            verts.append(p + (normal * math.cos(a) + side * math.sin(a)) * r)
    for j in range(len(path) - 1):
        for k in range(seg):
            a, b = j * seg + k, j * seg + (k + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    faces.append(tuple(reversed(range(seg))))
    faces.append(tuple(range((len(path) - 1) * seg, len(path) * seg)))
    ball(points[0], radii[0], mat)
    return mesh('limb', verts, faces, mat)


SKIN = 0xC89B78
