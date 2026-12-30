"""Круговой облёт портрета за 6 секунд при 30 кадрах/с. Конечный кадр исключён."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import CENTER

frames = 6 * 30
args = sys.argv[sys.argv.index('--') + 1:]
if len(args) not in (2, 4):
    raise ValueError('orbit.py -- dest_dir size [start stop]')
dest = Path(args[0]).resolve()
size = int(args[1])
start, stop = map(int, args[2:]) if len(args) == 4 else (0, frames)
if size <= 0 or not 0 <= start < stop <= frames:
    raise ValueError('Нужны положительный размер и диапазон 0 ≤ start < stop ≤ 180')
dest.mkdir(parents=True, exist_ok=True)

scene = bpy.context.scene
camera = next(o for o in scene.objects if o.type == 'CAMERA' and o['angle'] == 0)
scene.camera = camera
radius = (camera.location - CENTER).length
scene.render.resolution_x = scene.render.resolution_y = size
scene.render.use_persistent_data = True
scene.cycles.samples = 8
scene.cycles.use_animated_seed = False

# Узлы обводки лица и «Over fringe» следуют за активной камерой при рендере.
for index in range(start, stop):
    angle = math.tau * index / frames
    camera.location = CENTER + radius * Vector((math.sin(angle), -math.cos(angle), 0))
    camera.rotation_euler = (CENTER - camera.location).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = str(dest / f'{index:04d}.png')
    bpy.ops.render.render(write_still=True)
