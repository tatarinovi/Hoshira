"""Регрессия объёма грудной клетки. Запуск на собранной Naomi-Wardrobe.blend."""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from master import stage
from master.portable import data
from studio.motion import dock


def probe(obj):
    # Выбираем один набор рёбер в исходной системе рига для всех кадров.
    xyz = data(obj.data.vertices, 'co', 3)
    x, y, z = xyz.T
    front = (abs(x) > .025) & (abs(x) < .102) & (y < -.066) & (z > -.358) & (z < -.253)
    edges = np.array([e.vertices[:] for e in obj.data.edges])
    a, b = edges[front[edges].all(axis=1)].T
    rest = np.linalg.norm(xyz[a]-xyz[b], axis=1)
    sections = [front & (abs(x-center) < .007) for center in (-.068, .068)]
    assert rest.size and rest.min() > 0 and all(m.any() for m in sections), obj.name

    def measure(graph, inv):
        pts = data(obj.evaluated_get(graph).data.vertices, 'co', 3)
        # В проекции на ось корпуса наклон персонажа не меняет высоту.
        height = pts @ inv[2, :3] + inv[2, 3]
        lengths = np.linalg.norm(pts[a]-pts[b], axis=1)
        return [np.percentile(lengths/rest, 5), *(1000*np.ptp(height[m]) for m in sections)]

    return measure


def check(mode, targets):
    rig = stage.RIG
    for obj in stage.SC.objects:
        for mod in obj.modifiers:
            mod.show_viewport = obj in targets and mod.type == 'ARMATURE'
            if mod.show_viewport:
                mod.use_deform_preserve_volume = mode == 'DQ'
    tests = [probe(obj) for obj in targets]
    anim = rig.animation_data
    anim.action = bpy.data.actions['Dock.Rest']
    anim.action_slot = anim.action.slots[0]
    start = dock.STOP + 2
    rows = []
    for frame in range(start, 313):
        stage.SC.frame_set(frame)
        graph = bpy.context.evaluated_depsgraph_get()
        chest = rig.pose.bones['Chest']
        inv = np.array(chest.bone.matrix_local @ chest.matrix.inverted())
        rows.append([test(graph, inv) for test in tests])

    for obj, values in zip(targets, np.array(rows).transpose(1, 0, 2)):
        print(mode, obj.name, 'минимумы P5 и сечений в мм', values.min(axis=0).round(3),
              'кадры', values.argmin(axis=0)+start, 'кадр 234', values[234-start].round(3))
        # Проверяем полотно отдельно от тела, включая оба склона проймы.
        assert values[:, 0].min() > .65, (mode, obj.name, 'сжатие ткани или кожи')
        assert values[:, 1:].min() > 74, (mode, obj.name, 'залом профиля')
        if obj == targets[0]:
            assert values[228-start:249-start, 1:].min() > 86, mode


if __name__ == '__main__':
    bpy.context.window.view_layer = stage.MAIN
    for name in ('13 Nova', '14 Lunaria', '15 Afterglow', '18 Base outfit'):
        stage.MAIN.layer_collection.children[name].exclude = False
    targets = [bpy.data.objects[name] for name in (
        'Skin.CrownToFeet', 'Eclipse.Turtleneck', 'Nova.Tank', 'Lunaria.Camisole',
        'Afterglow.Pullover', 'Basics.Top')]
    for mode in ('LBS', 'DQ'):
        check(mode, targets)
