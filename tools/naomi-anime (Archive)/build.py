"""Derive a new editable Blender scene from the versioned Naomi A2 master."""
from pathlib import Path
import math
import sys
import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import finish
import tailoring
import stance
import details
import trim
import contact
import fit
import cloth
import polish
import motion

args = sys.argv[sys.argv.index('--')+1:]
source, out = [Path(p).resolve() for p in args[:2]]
modes = set(args[2:])
if not bpy.app.background or bpy.data.filepath or out == source.parent:
    raise RuntimeError('Use a clean Blender worker and a new output directory')
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False)
scene = bpy.context.scene
scene.name = 'Naomi • A2 Ink'
scene.render.engine = 'CYCLES'
scene.render.film_transparent = True
scene.cycles.samples = 20 if 'final' in modes else 6
scene.cycles.use_denoising = True
scene.cycles.filter_width = 1.24
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.render.use_file_extension = True
bpy.context.preferences.filepaths.save_version = 0

portrait = scene.camera
scene.frame_set(211)
pixel = portrait.data.ortho_scale / (720 * 1536/5299)
offset = Vector(((300-1091*1536/5299)*pixel, -(512-360*1536/5299)*pixel, 0))
body = bpy.data.objects['Full body']
body.location = portrait.location + portrait.matrix_world.to_quaternion() @ offset
body.rotation_euler = portrait.rotation_euler
body.data.ortho_scale = pixel*1024
body.name = 'A2 • gesture'
scene.frame_set(1)

tailoring.apply(scene)
details.apply()
stance.apply(scene,body,pixel)
stance.settle(scene)
finish.apply()
contact.apply(scene,body,pixel)
trim.apply()
polish.sculpt()
polish.soften()
polish.tuck()
polish.accents()
fit.fit(scene,body,pixel)
cloth.apply(scene,body,pixel)
cloth.filter_edges()
polish.wash()
motion.apply(scene)
motion.ground(scene,body,portrait)
for ob in list(scene.objects):
    if ob.type=='LIGHT':
        bpy.data.objects.remove(ob, do_unlink=True)
scene.world.node_tree.nodes.get('Background').inputs[1].default_value=0


def render(cam, width, height, filename):
    scene.camera = cam
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.filepath = str(out/(filename+'.png'))
    bpy.ops.render.render(write_still=True)


if 'faces' in modes:
    scene.frame_set(1)
    render(portrait,720,720,'portrait')
    scene.frame_set(211)
    render(portrait,720,720,'gesture')
if 'body' in modes:
    scene.frame_set(211)
    render(body,600,1024,'figure')
if 'turn' in modes:
    scene.frame_set(1)
    cam = body.copy()
    cam.data = body.data.copy()
    scene.collection.objects.link(cam)
    cam.data.ortho_scale = 1.90
    for degree in (0,42,90,180):
        t = math.radians(degree)
        center = Vector((0,0,.865))
        cam.location = center + 4*Vector((math.sin(t),-math.cos(t),0))
        cam.rotation_euler = (center-cam.location).to_track_quat('-Z','Y').to_euler()
        render(cam,512,1024,'view'+str(degree))
    bpy.data.objects.remove(cam,do_unlink=True)

scene.frame_set(211)
scene.render.filepath = '//previews/Naomi-'
scene.render.resolution_x = 600
scene.render.resolution_y = 1024
scene.camera = body
scene.cycles.samples = 24
if 'save' in modes:
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active
            view.overlay.show_overlays=False
            view.shading.type='MATERIAL'
            view.region_3d.view_location=(-.032,0,.90)
            view.region_3d.view_distance=1.48*max(1.,area.width/max(1,area.height))
            view.region_3d.view_rotation=body.rotation_euler.to_quaternion()
            view.region_3d.view_perspective='ORTHO'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Naomi-A2-Ink.blend'),compress=True)
