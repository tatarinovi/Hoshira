"""Проверяем переносимый GLB до и после импорта в чистую сцену Blender."""
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from studio.package import BODY, MESHES, PORTABLE, lengths, validate_glb

path = Path(sys.argv[-1]).resolve()
assert path.name == PORTABLE
clips = lengths()
validate_glb(path, clips)
bpy.ops.wm.read_factory_settings(use_empty=True)
assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
rig, = [o for o in bpy.data.objects if o.type == 'ARMATURE']
assert len(rig.data.bones) == 84
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
assert len(meshes) == MESHES[PORTABLE]
assert sum(o.data.name == BODY for o in meshes) == 1
for obj in meshes:
    assert obj.vertex_groups and any(m.type == 'ARMATURE' and m.object == rig for m in obj.modifiers), obj.name
actions = [name for name in clips if not name.startswith('Headset.')]
assert all(any(a.name.startswith(name) for a in bpy.data.actions) for name in actions)
assert not any(a.name.startswith('Headset.') for a in bpy.data.actions)
print('Импорт проверен:', len(rig.data.bones), 'костей,', len(actions), 'клипов,', len(meshes), 'мешей.')
