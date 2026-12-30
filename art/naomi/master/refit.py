"""Применить редакцию наушников к приватной копии мастера RC3."""
from pathlib import Path
import sys
import hashlib
import bpy

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE/'hair'),str(HERE/'rig')]
import naomi_hair
import springs

RC3='1119b876bbbad0ed7837eebdb7a30e059b0ccd2e7fd95200bb321ae0ac993c42'


def run(dest):
    source=Path(bpy.data.filepath)
    assert hashlib.sha256(source.read_bytes()).hexdigest()==RC3
    assert not dest.exists()
    phones=bpy.data.collections['12 Headphones']
    rig=bpy.data.objects['NaomiRig']
    assert len(phones.objects)==3
    for o in list(phones.objects):
        mesh=o.data
        bpy.data.objects.remove(o,do_unlink=True)
        if not mesh.users:
            bpy.data.meshes.remove(mesh)
    naomi_hair.headphones(rig,phones)
    for name in ('QC.Hair','QC.Body'):
        springs.bake(rig,bpy.data.actions[name])
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()
    assert all(not o.data.shape_keys or not o.data.shape_keys.key_blocks['Headset.Press'].value
               for o in bpy.data.collections['03 Hair'].objects)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)
    dest.chmod(0o600)


if __name__=='__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]).resolve())
