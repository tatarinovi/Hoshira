"""Мягкий прогиб трикотажа под левой ладонью на спине."""
from collections import Counter

import numpy as np

from master.eclipse.naomi_eclipse import SCALE, ORIGIN
from master.portable import data


def install(pullover, rig):
    # Координаты выкройки общие с основной деталью свитера. Вершины
    # проймы и спинки не участвуют в складке. В Basis остаётся свободная вязка.
    xyz = data(pullover.data.vertices, 'co', 3)
    x, y, h = (xyz / SCALE + ORIGIN).T
    edges = Counter(edge for polygon in pullover.data.polygons for edge in polygon.edge_keys)
    fixed = sorted({i for edge, count in edges.items() if count == 1 for i in edge})
    fingers = np.exp(-(((x + 19) / 21)**2 + ((h - 306 - .11*(x + 18)) / 12.3)**2)**2)
    thumb = np.exp(-(((x + 5) / 17)**2 + ((h - 277) / 15)**2)**2)
    palm = np.exp(-(((x + 4) / 25)**2 + ((h - 297) / 23)**2)**2)
    depth = (.0278*fingers + .031*thumb + .002*palm) * np.clip((-y - 16) / 16, 0, 1)
    depth[fixed] = 0
    xyz[:, 1] += depth
    pullover.shape_key_add(name='Basis', from_mix=False)
    key = pullover.shape_key_add(name='Knit.Palm', from_mix=False)
    key.data.foreach_set('co', xyz.astype('f').ravel())

    # Замеряем два расстояния в метрах, чтобы опора кистью у пояса
    # не включала складку. В GLB попадут только запечённые веса ключа.
    driver = key.driver_add('value').driver
    for name, bone in [('reach', 'Chest'), ('waist', 'Hips')]:
        variable = driver.variables.new()
        variable.name = name
        variable.type = 'LOC_DIFF'
        for target, joint in zip(variable.targets, ('Index.03.L', bone)):
            target.id = rig
            target.bone_target = joint
    driver.type = 'SCRIPTED'
    driver.expression = 'max(0, min(1, (.201 - reach) / .040, (waist - .240) / .010))'

    # При вытянутой вверх руке внешний край проймы поднимается. Подать
    # немного полотна вперёд до того, как натянется диагональ под рукой.
    xyz = data(pullover.data.vertices, 'co', 3)
    x, y, h = (xyz / SCALE + ORIGIN).T
    lift = np.exp(-((x-46)/13)**2 - ((h-275)/17)**2)
    lift *= np.clip((-y-6)/8, 0, 1)*np.clip((55-x)/4, 0, 1)
    lift[fixed] = 0
    xyz[:, 0] += .017*lift
    xyz[:, 1] -= .014*lift
    key = pullover.shape_key_add(name='Knit.Reach', from_mix=False)
    key.data.foreach_set('co', xyz.astype('f').ravel())
    driver = key.driver_add('value').driver
    reach = driver.variables.new()
    reach.name = 'waist'
    reach.type = 'LOC_DIFF'
    for target, joint in zip(reach.targets, ('Index.03.L', 'Hips')):
        target.id = rig
        target.bone_target = joint
    for name, bone in [('top', 'Chest'), ('base', 'Hips')]:
        variable = driver.variables.new()
        variable.name = name
        variable.type = 'TRANSFORMS'
        target = variable.targets[0]
        target.id = rig
        target.bone_target = bone
        target.transform_type = 'LOC_Z'
        target.transform_space = 'WORLD_SPACE'
    driver.type = 'SCRIPTED'
    driver.expression = 'max(0, min(1, (waist - .45) / .116, (.19 - abs(top - base)) / .092))'
