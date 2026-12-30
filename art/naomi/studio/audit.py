"""Импортируем переносимый GLB в пустой экземпляр Blender с отключёнными скриптами."""
from pathlib import Path
import json
import struct
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from studio.motion.library import LENGTHS

path = Path(sys.argv[-1]).resolve()
with path.open('rb') as f:
    header, version, length, size, kind = struct.unpack('<4sIII4s', f.read(20))
    assert (header, version, length, kind) == (b'glTF', 2, path.stat().st_size, b'JSON')
    scene = json.loads(f.read(size))

assert len(scene['skins']) == 1 and len(scene['skins'][0]['joints']) == 84
groups = {n['extras']['group'] for n in scene['nodes'] if 'mesh' in n}
assert groups == {'face', 'base', 'hair', 'eclipse'}
assert sum(n['name']=='Skin.CrownToFeet' for n in scene['nodes']) == 1
assert all(n['name'] != 'Eclipse.Shorts' for n in scene['nodes'])
assert len(scene['animations']) == len(LENGTHS)
for a in scene['animations']:
    count = LENGTHS[a['name']] + 1
    assert all(scene['accessors'][s['input']]['count'] == count for s in a['samplers'])
    assert {'weights', 'rotation'} <= {c['target']['path'] for c in a['channels']}

bpy.ops.wm.read_factory_settings(use_empty=True)
assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
rig, = [o for o in bpy.data.objects if o.type == 'ARMATURE']
assert len(rig.data.bones) == 84
assert len([o for o in bpy.data.objects if o.type == 'MESH']) == 152
assert all(any(a.name.startswith(name) for a in bpy.data.actions) for name in LENGTHS)
print('GLB OK', len(rig.data.bones), 'bones,', len(scene['animations']), 'actions,', sorted(groups))
