"""Renders the chapter portraits: python render.py <out dir> [id ...]"""
import math
import sys
import bpy
import kit
from mathutils import Vector
import chapters

W, H = 600, 750


def studio(target=(0, 0, 1.75), height=2.75, elevation=8, turn=14):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.image_settings.file_format = 'WEBP'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.quality = 88
    scene.view_settings.view_transform = 'Standard'
    cam = bpy.data.cameras.new('cam')
    cam.type = 'ORTHO'
    cam.ortho_scale = height
    ob = bpy.data.objects.new('cam', cam)
    scene.collection.objects.link(ob)
    e, t = math.radians(elevation), math.radians(turn)
    back = Vector((math.sin(t) * math.cos(e), -math.cos(t) * math.cos(e), math.sin(e)))
    ob.location = Vector(target) + back * 10
    ob.rotation_euler = back.to_track_quat('Z', 'Y').to_euler()
    scene.camera = ob
    world = bpy.data.worlds.new('w')
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (.55, .6, .7, 1)
    bg.inputs['Strength'].default_value = .5
    # key from the upper left as in the game, warm; a cool rim from behind
    for name, direction, power, colour in (('key', (-.6, -.7, .8), 2.6, (1, .93, .82)),
                                           ('fill', (.9, -.5, .1), .6, (.75, .83, 1)),
                                           ('rim', (.6, .8, .5), 3.0, (1, .85, .6))):
        light = bpy.data.lights.new(name, 'SUN')
        light.energy, light.color, light.angle = power, colour, .3
        lo = bpy.data.objects.new(name, light)
        scene.collection.objects.link(lo)
        lo.rotation_euler = Vector(direction).to_track_quat('Z', 'Y').to_euler()


def main(out, ids):
    for name in ids or chapters.ALL:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        kit._materials.clear()
        view = chapters.ALL[name]() or {}
        studio(**view)
        bpy.context.scene.render.filepath = f'{out}/{name}.webp'
        bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
