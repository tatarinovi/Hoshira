"""Сборка геометрии только в новом процессе Blender."""
import sys
from pathlib import Path
import bpy
sys.path.insert(0,str(Path(__file__).resolve().parent))
from studio import setup, mesh
from anatomy import build, surface

args = sys.argv[sys.argv.index('--')+1:]
scene = setup()
build()
for key in args[1:]:
    assert key in {'features','gaze','locks','kitten','finish'}
    __import__(key).build(mesh,surface)
if "kitten" in args:
    cat=bpy.data.collections["04 Cat ears"]
    cat.hide_viewport=cat.hide_render=True
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[0]).resolve()),compress=True)
