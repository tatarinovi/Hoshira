"""Собрать кандидата из неизменяемого RC4. Никогда не перезаписывает исходник."""
import hashlib
import sys
from pathlib import Path

import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import motion
import locks
import hem
import tailor
import padding
from eclipse.revise import remove_shorts

RC4 = '90736cd2b97d3a98ba6b94aaef3e6ccfc706cfed38ba14d7190fee20160b2096'


def soften_ears():
    """Уменьшить прогиб дуги и толщину пучков вдоль глубины чаши."""
    for side in 'LR':
        for part in range(1, 8):
            obj = bpy.data.objects[f'Cat.Tuft.{part:02}.{side}']
            me = obj.data
            pts = np.array([v.co[:] for v in me.vertices], dtype='f')
            depth = pts[:-2,1].reshape(20,16)
            arc = depth.mean(axis=1, keepdims=True)
            chord = np.linspace(*pts[-2:,1], 22)[1:-1, None]
            depth[:] = chord + .52*(arc-chord) + .34*(depth-arc)
            # Расширяем середину пучка, сохраняя концы и корни на своих местах.
            rings = pts[:-2].reshape(20,16,3)
            center = rings.mean(axis=1,keepdims=True)
            t = np.arange(1,21)[:,None,None]/21
            rings[:,:,::2] += .13*np.sin(t*np.pi)*(rings-center)[:,:,::2]
            me.vertices.foreach_set('co', pts.ravel())
            pigment = me.color_attributes['Pigment'].data
            for v in pigment:
                rgb = np.asarray(v.color_srgb[:3])
                v.color_srgb = (*(.44*rgb + .56*np.array([.835,.605,.79])), 1)
            me.update()


def run(dest):
    source = Path(bpy.data.filepath)
    assert hashlib.sha256(source.read_bytes()).hexdigest() == RC4
    assert not dest.exists() and dest.suffix == '.blend'
    rig = bpy.data.objects['NaomiRig']
    scene = bpy.context.scene
    scene.frame_set(1)
    assert not rig.animation_data.action
    remove_shorts()
    motion.build(rig)
    soften_ears()
    tailor.build(rig)
    locks.build(rig)
    padding.build()
    hem.build(rig)
    for action in sorted(bpy.data.actions, key=lambda a: a.name):
        enabled = not action.name.endswith('.Off')
        print('Запекание', action.name, flush=True)
        locks.bake(rig, action, enabled)
        hem.bake(rig, action, enabled)
    scene.frame_set(1)
    bpy.context.view_layer.update()
    assert not rig.animation_data.action
    assert all(not o.data.shape_keys or 'Headset.Press' not in o.data.shape_keys.key_blocks
               or not o.data.shape_keys.key_blocks['Headset.Press'].value
               for o in bpy.data.collections['03 Hair'].objects)
    assert all(abs(rig[name]) < 1e-6 for name in hem.CHANNELS)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest), compress=True)
    dest.chmod(0o600)


if __name__ == '__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]).resolve())
