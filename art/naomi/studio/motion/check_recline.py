"""Проверка посадки в копии студии с готовыми действиями.

Из каталога art/naomi
    local/b <копия Naomi-Workshop.blend> -P studio/motion/check_recline.py

Перезапекаем только Dock.Rest в памяти. Номера кадров Blender начинаются с 1.
"""
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from studio.motion import check, dock, library


def transitions(rig, reference, rest):
    def curves(clip):
        tracks = clip.layers[0].strips[0].channelbags[0].fcurves
        return {(c.data_path, c.array_index): c for c in tracks}

    # Подход, включая исходную стойку и последний шаг, остаётся прежним.
    original = curves(reference)
    current = curves(rest)
    assert original.keys() == current.keys()
    for key, curve in current.items():
        for frame in range(1, dock.STOP+2):
            assert curve.evaluate(frame) == original[key].evaluate(frame), (frame, key)

    def pose(clip, frame):
        rig.animation_data.action = clip
        rig.animation_data.action_slot = clip.slots[0]
        bpy.context.scene.frame_set(frame)
        return np.array([bone.matrix.copy() for bone in rig.pose.bones])

    # Сравниваем ориентации в пространстве рига, поскольку q и −q равнозначны.
    end = pose(rest, dock.DURATION+1)
    assert np.array_equal(end, pose(reference, dock.DURATION+1))
    loop = bpy.data.actions['Dock.Breathe']
    for frame in (1, library.LENGTHS[loop.name]+1):
        assert np.array_equal(end, pose(loop, frame)), frame
    print('Стойка, подход и обе границы Dock.Breathe совпали')


def supports(rig, rest, mode):
    objects = bpy.data.objects
    boots = {side: objects['Eclipse.Platform'+side] for _, side in library.SIDES}
    glove = objects['Eclipse.Mitts.R']
    skirt = [o for o in objects if o.name.startswith('Eclipse.Skirt.')]
    for obj in (*boots.values(), glove, *skirt):
        for mod in obj.modifiers:
            if mod.name == 'Ink':
                mod.show_viewport = False
            if mod.type == 'ARMATURE':
                mod.use_deform_preserve_volume = mode == 'DQ'

    rig.animation_data.action = rest
    rig.animation_data.action_slot = rest.slots[0]
    bones = rig.pose.bones
    hips, elbows, hands = [], [], []
    start = dock.STOP+2
    for frame in range(start, 296):
        bpy.context.scene.frame_set(frame)
        graph = bpy.context.evaluated_depsgraph_get()

        def gap(obj):
            return obj.evaluated_get(graph).bound_box[0][2] - dock.FLOOR

        palm = gap(glove)
        seat = min(map(gap, skirt))
        assert min(palm, seat) > -.001, (mode, frame, palm, seat)
        hips.append(tuple(bones['Hips'].head))
        elbows.append(tuple(bones['Forearm.R'].head))
        # Прежде чем выдвинуть стопу, нужно полностью снять с неё вес.
        for side, last in (('.R', 231), ('.L', 242)):
            sole = gap(boots[side])
            assert sole > -.001, (mode, frame, side, sole)
            if frame <= last:
                assert sole < .001, (mode, frame, side, sole)
                foot = bones['AnkleFoot'+side]
                target = dock.DISTANCE, .059+foot.bone.head_local.x
                assert np.linalg.norm(np.array(foot.head[:2])-target) < 1e-5, (frame, side)
            elif frame > last+3:
                assert sole > .002, (mode, frame, side, sole)
        if 228 <= frame <= 266:
            assert palm < .002, (mode, frame, palm)
        if 229 <= frame <= 266:
            hand = bones['Hand.R']
            hands.append((*hand.head[:2], *hand.tail[:2]))
        if frame >= 242:
            # Идентичные ключи, но край подола при линейном скиннинге выше.
            assert seat < (.001 if mode == 'DQ' else .008), (mode, frame, seat)

    assert np.max(np.ptp(hands, axis=0)) < 1e-5, mode
    height = np.array(hips)[:, 2] - dock.FLOOR
    assert np.all(np.diff(height[:242-start+1]) < 0), mode
    assert .135 < height.min() and height[242-start] < .15, mode
    assert np.max(np.ptp(np.array(hips)[242-start:266-start+1, :2], axis=0)) < 1e-5, mode
    for name, points, limit in (('Таз', hips, .005), ('Локоть', elbows, .009)):
        acceleration = np.linalg.norm(np.diff(points, n=2, axis=0), axis=1)
        assert acceleration.max() < limit, (mode, name, start+1+acceleration.argmax())
        print(mode, name, 'максимальное ускорение, мм/кадр²', round(acceleration.max()*1000, 2))


if __name__ == '__main__':
    rig = bpy.data.objects['NaomiRig']
    check.neutral(rig)
    reference = bpy.data.actions['Dock.Rest']
    reference.name = 'Reference.Rest'
    rest = library.action(rig, 'Dock.Rest')
    check.channels(rest, dock.DURATION)
    transitions(rig, reference, rest)
    for mode in ('DQ', 'LBS'):
        supports(rig, rest, mode)
