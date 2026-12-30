"""Сопоставимые ракурсы открытой в Blender версии слоя. Все настройки временные."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
from anatomy_layer import STUDY
from body_render import clay


def series(folder,variant):
    sc=bpy.context.scene
    bpy.context.window.view_layer = sc.view_layers[STUDY]
    for view in sc.view_layers:
        view.use = view.name == STUDY
    bpy.context.view_layer.update()
    sc.render.use_persistent_data=True
    sc.render.dither_intensity=0
    sc.cycles.use_animated_seed=False
    sc.cycles.samples=12
    if variant=='clay':
        clay(sc,False)
    else:
        assert variant=='toon'
    camera=sc.camera
    camera.data.shift_x=camera.data.shift_y=0
    focus=Vector((0,-.027,-.485))
    folder.mkdir(parents=True,exist_ok=True)
    sc.render.resolution_x=720
    sc.render.resolution_y=960
    sc.render.resolution_percentage=100
    camera.data.ortho_scale=.772
    for angle in (0,53,-90):
        r=math.radians(angle)
        camera.location=focus+Vector((math.sin(r),-math.cos(r),0))*2.
        camera.rotation_euler=(focus-camera.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=str(folder/f'{variant}_{angle:+04d}.png')
        bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    output,mode=sys.argv[sys.argv.index('--')+1:]
    series(Path(output).resolve(),mode)
