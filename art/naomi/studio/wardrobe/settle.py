"""Дополнительная складка при глубоком сгибе бедра. Только расчёт при сборке."""
import bpy
import numpy as np

from master.eclipse import hem
from master.portable import data

CHANNEL = 'Skirt.Compress'


def install(rig):
    rig[CHANNEL] = 0.
    rig.update_tag()

    bpy.context.view_layer.update()
    rig.id_properties_ui(CHANNEL).update(min=0., max=1.)


def bake(rig, action):
    if CHANNEL not in rig:
        return
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    frames = np.arange(1, int(action.frame_range[1])+1)
    angles = np.array(list(hem._fk(rig, curves, frames)))[:, 4:6]
    bend = np.clip((angles.mean(axis=1)-1.19)/1.01, 0., 1.)
    values = bend*bend*(2.-bend)
    if action.name != "Dock.Rest":
        values.fill(0.)
    curve = curves.new(f'["{CHANNEL}"]', index=0)
    keys = curve.keyframe_points
    keys.add(len(frames))
    keys.foreach_set('co', np.column_stack((frames,values)).astype('f').ravel())
    for key in keys:
        key.interpolation = 'LINEAR'
    curve.update()


def fit(rig, group):
    for obj in group.objects:
        if '.Skirt.' not in obj.name:
            continue
        xyz = data(obj.data.vertices,'co',3)
        x,y,z = xyz.T
        h = -z
        # Перед юбки прижимается между торсом и коленями. Компенсируем
        # укорочение ткани при смешивании поворотов таза и бедра.
        front = hem._ease((.027-y)/.107)
        side = .012*hem._ease(np.abs(x)/.14)*hem._ease((h-.485)/.135)
        out = .068*hem._ease((h-.52)/.17)
        up = .047*hem._ease((h-.475)/.126) - .084*hem._ease((h-.593)/.159)
        reach = .185 * hem._ease((h-.515)/.165) * hem._ease((.172-y)/.134)
        delta = np.column_stack((np.sign(x)*side*hem._ease((.091-y)/.065), -front*out-.07*reach, front*up-reach))
        key = obj.shape_key_add(name=CHANNEL, from_mix=False)
        key.data.foreach_set('co', (xyz+delta).astype('f').ravel())
        driver = key.driver_add('value').driver
        driver.type = 'AVERAGE'
        var = driver.variables.new()
        var.type = 'SINGLE_PROP'
        var.targets[0].id = rig
        var.targets[0].data_path = f'["{CHANNEL}"]'
