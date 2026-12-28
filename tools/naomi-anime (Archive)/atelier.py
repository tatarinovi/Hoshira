"""Re-cut the outfit on a copy of the fully posed Ink rig."""
import sys
from pathlib import Path
import bpy

sys.dont_write_bytecode = True
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here), str(here.parent / "naomi-3d (Archive)")]
args = sys.argv[sys.argv.index("--") + 1:]
source, out = (Path(arg).resolve() for arg in args[:2])
actions = set(args[2:])
if not bpy.app.background or bpy.data.filepath or source.parent == out:
    raise RuntimeError("Use a fresh worker and another output directory")
bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False)
scene = bpy.context.scene
assert scene.name == "Naomi • A2 Ink"
scene.name = "Naomi • Atelier"
out.mkdir(exist_ok=True, parents=True)
bpy.context.preferences.filepaths.save_version = 0
scene.frame_set(211)

# Import after loading Ink. studio binds the scene at import time.
import studio
import wardrobe
import limbs
import showroom
import sneakers

studio.materials.update({m.name: m for m in bpy.data.materials})
studio.groups.update({c.name: c for c in bpy.data.collections})
wardrobe.prepare()
limbs.make()
wardrobe.make()
sneakers.make()
wardrobe.bind()
wardrobe.finish_seams()
sneakers.plant(scene)
showroom.present(scene, out, actions)
