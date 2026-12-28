"""Render real Cycles frames from a saved Ink scene, leaving the file intact."""
from pathlib import Path
import sys
import bpy

args=sys.argv[sys.argv.index('--')+1:]
out=Path(args[0]).resolve()
if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError("Run in a fresh Blender worker")
bpy.ops.wm.open_mainfile(filepath=str(out/'Naomi-A2-Ink.blend'),load_ui=False)
scene=bpy.context.scene
scene.frame_set(1)
movie='movie' in args
folder=out/('movie' if movie else 'proof')
folder.mkdir(exist_ok=True)
camera=bpy.data.objects['Portrait' if movie else 'A2 • gesture']
scene.camera=camera
camera.data.ortho_scale=.55 if movie else 2.01
# Use a constant local offset so the tracking keys still operate.
camera.data.shift_y=-.075 if movie else .029
scene.render.resolution_y=544 if movie else 768
scene.render.resolution_x=544 if movie else 416
scene.cycles.samples=6 if movie else 10
scene.cycles.use_denoising=movie
scene.render.use_persistent_data=True
scene.render.film_transparent=False
background=scene.world.node_tree.nodes.get('Background')
background.inputs[0].default_value=(.895,.786,.762,1)
background.inputs[1].default_value=1
frames=[int(i) for i in args[1:] if i.isdecimal()]
if not frames:
    frames=range(1,241) if movie else [1,39,68,116,181,190,195,199,202,205,211,221,231,241]
for frame in frames:
    scene.frame_set(frame)
    scene.render.filepath=str(folder/f'{frame:04}.png')
    bpy.ops.render.render(write_still=True)
