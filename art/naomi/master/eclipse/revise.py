"""Точечная миграция Eclipse из сохранённого RC5 на отдельной копии."""
import hashlib
from pathlib import Path
import sys

import bpy

RC5 = '289c2976d9439abbc9791dd37e681bba2b38b018c50aa62ba1ec8a26c6d4f7e4'


def remove_shorts():
    clothes = bpy.data.collections['10 Eclipse']
    obj = clothes.objects['Eclipse.Shorts']
    mesh = obj.data
    assert obj.type == 'MESH' and obj.parent == bpy.data.objects['NaomiRig']
    assert len(obj.users_collection) == 1 and mesh.users == 1 and not obj.children
    original = set(bpy.data.objects.keys())
    bpy.data.objects.remove(obj, do_unlink=True)
    assert not mesh.users
    bpy.data.meshes.remove(mesh)
    assert set(bpy.data.objects.keys()) == original - {'Eclipse.Shorts'}
    assert 'Eclipse.Skirt.Lining' in clothes.objects
    assert sum(o.name.startswith('Eclipse.Skirt.Panel.') for o in clothes.objects) == 8


if __name__ == '__main__':
    src = Path(bpy.data.filepath)
    dest = Path(sys.argv[sys.argv.index('--')+1]).resolve()
    assert hashlib.sha256(src.read_bytes()).hexdigest() == RC5
    assert dest.suffix == '.blend' and not dest.exists()
    remove_shorts()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest), compress=True)
    dest.chmod(0o600)
