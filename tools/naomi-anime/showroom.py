"""Two independent working files and orthographic proofs from the same model."""
from math import sin, cos, radians
import bpy
from mathutils import Vector
from wardrobe import JACKET


def dress(enabled):
    jacket = bpy.data.collections.get(JACKET)
    if jacket:
        jacket.hide_render = jacket.hide_viewport = not enabled


def present(scene, out, actions):
    main = bpy.data.objects['A2 • gesture']
    render = scene.render
    render.resolution_percentage = 100
    scene.frame_set(211)
    render.resolution_x, render.resolution_y = 600, 1024
    scene.camera = main
    scene.cycles.samples = 24
    render.filepath = '//previews/Naomi-'
    if 'save' in actions:
        for dressed, name in ((False,'Naomi-Tee'), (True,'Naomi-Atelier')):
            dress(dressed)
            bpy.ops.wm.save_as_mainfile(filepath=str(out/(name+'.blend')), compress=True)

    def shot(name, width=600, height=1024, frame=211, angle=None, target=.88, span=1.94):
        scene.frame_set(frame)
        cam = main
        if angle is not None:
            cam = proof
            a = radians(angle)
            center = Vector((0, 0, target))
            cam.location = center+Vector((4*sin(a), -4*cos(a), 0))
            cam.rotation_euler = (center-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.ortho_scale = span
        if name in ('grip', 'hand', 'shoes'):
            cam = proof
            center = {'grip':(239,185,158),'hand':(487,457,138),'shoes':(318,920,245)}[name]
            cam.rotation_euler = main.rotation_euler
            px = main.data.ortho_scale/1024
            cam.location = main.matrix_world @ Vector(((center[0]-300)*px,(512-center[1])*px,0))
            cam.data.ortho_scale = center[2]*px
        scene.camera = cam
        render.resolution_x, render.resolution_y = width, height
        render.filepath = str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)

    proof = bpy.data.objects.new('Review', main.data.copy())
    scene.collection.objects.link(proof)
    render.film_transparent = False
    render.use_persistent_data = True
    bkg = scene.world.node_tree.nodes.get('Background')
    bkg.inputs[0].default_value = (.895,.786,.762,1)
    bkg.inputs[1].default_value = 1
    scene.cycles.samples = 16 if 'final' in actions else 4
    for active, label in ((False, 'tee'), (True, 'jacket')):
        dress(active)
        if label in actions:
            shot(label)
        if 'turn' in actions:
            for a in (0, 42, 90, 180):
                shot(f'{label}-{a}', 436, 942, 1, a)
        if 'hair' in actions and active:
            for a in (0, 60, 135, 205, 310):
                shot(f'hair-{a}', 500, 500, 1, a, 1.565, .505)
        if 'arm' in actions and not active:
            for f in (1, 191, 196, 203, 211):
                shot(f'arm{f}', 420, 720, f)
        if 'details' in actions and not active:
            shot('grip', 684, 684, 211)
            shot('hand', 540, 540, 1)
            shot('shoes', 560, 560, 211)
