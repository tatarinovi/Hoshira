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
    values = np.zeros(len(frames))
    if action.name == "Dock.Rest":
        # При перекате поворот таза компенсирует сгиб бёдер. Перед юбки
        # остаётся зажат до разведения коленей, даже когда угол уже мал.
        t = frames - 1
        values = hem._ease((t-201)/21) * hem._ease((282-t)/25)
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
        # Прижимаем передние клинья к бёдрам, сохраняя заднюю опорную
        # кромку. Правая нога разгружается первой, слева сборка глубже.
        front = hem._ease((.015-y)/.109)
        side = hem._ease((np.abs(x)-.060)/.120) * hem._ease((.045-y)/.115)
        edge = hem._ease((h-.590)/.150)
        left = hem._ease((x+.095)/.180)
        dx = .010*np.sign(x)*side*hem._ease((h-.520)/.165)
        dy = (.011+.036*left)*front*hem._ease((h-.580)/.158) + .014*side*edge
        dz = (.042-.018*left)*front*edge - .030*side*hem._ease((h-.550)/.150)
        delta = np.column_stack((dx, dy, dz))
        key = obj.shape_key_add(name=CHANNEL, from_mix=False)
        key.data.foreach_set('co', (xyz+delta).astype('f').ravel())
        driver = key.driver_add('value').driver
        driver.type = 'AVERAGE'
        var = driver.variables.new()
        var.type = 'SINGLE_PROP'
        var.targets[0].id = rig
        var.targets[0].data_path = f'["{CHANNEL}"]'
