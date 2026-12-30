"""Из art/naomi — local/b master/rig/work/source.blend -P master/rig/verify_rig.py"""
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import naomi_rig


def check_ik(rig):
    def update():
        rig.update_tag()
        bpy.context.view_layer.update()

    result = {}
    for s, side in naomi_rig.SIDES:
        for end, distal, delta in [('Hand', 'Forearm', (-.026*s, -.09, .082)),
                                    ('AnkleFoot', 'Shin', (.028*s, -.091, .097))]:
            ctrl = rig.pose.bones['CTRL.' + end + side]
            limb = rig.pose.bones[distal + side]
            tip = rig.pose.bones[end + side]
            ctrl['IK'] = 1.
            update()
            rest = (limb.head - limb.bone.head_local).length
            ctrl.location = ctrl.bone.matrix_local.to_3x3().transposed() @ Vector(delta)
            update()
            goal = (ctrl.head - tip.head).length
            ctrl['IK'] = 0.
            update()
            fk = (tip.head - tip.bone.head_local).length
            assert max(rest, goal, fk) < 1e-4, end + side
            result[end + side] = dict(rest_m=rest, goal_m=goal, fk_m=fk)
            ctrl.location = (0, 0, 0)
            update()
    return result


def check_weights(obj, rig):
    indices = {g.index for g in obj.vertex_groups if g.name in rig.data.bones
               and rig.data.bones[g.name].use_deform}
    rows = [[g.weight for g in v.groups if g.group in indices] for v in obj.data.vertices]
    error = max(abs(sum(w) - 1) for w in rows)
    assert max(map(len, rows)) <= 4 and error < 1e-6
    return dict(vertices=len(rows), influences=max(map(len, rows)), error=error)


def check():
    rig = naomi_rig.build()
    objects = [bpy.data.objects[name] for name in (naomi_rig.SKIN, 'Fit.Top', 'Fit.Briefs')]
    skin = objects[0]
    rest = np.array([v.co[:] for v in skin.data.vertices])
    report = dict(ik=check_ik(rig), weights={o.name: check_weights(o, rig) for o in objects})
    triangles = {o.name: [t.vertices[:] for t in o.data.loop_triangles] for o in objects}
    tri = triangles[skin.name]
    for o in objects:
        o.modifiers['Ink'].show_viewport = False

    def tree(o):
        vertices = o.evaluated_get(graph).data.vertices
        co = np.empty((len(vertices), 3), dtype='f')
        vertices.foreach_get('co', co.ravel())
        return BVHTree.FromPolygons(co*1000, triangles[o.name], all_triangles=True), co

    for mode, frames in [('DQ', range(1, 182)), ('LBS', range(1, 182, 5))]:
        for o in objects:
            o.modifiers['NaomiRig'].use_deform_preserve_volume = mode == 'DQ'
        floor_delta = 0
        rest_delta = 0
        for frame in frames:
            naomi_rig.body_pose(rig, frame)
            bpy.context.view_layer.update()
            graph = bpy.context.evaluated_depsgraph_get()
            surface, p = tree(skin)
            hits = sum(1 for i, j in surface.overlap(surface)
                       if i < j and set(tri[i]).isdisjoint(tri[j]))
            assert hits == 0, (mode, frame, hits)
            for o in objects[1:]:
                assert not surface.overlap(tree(o)[0]), (mode, frame, o.name)
            floor_delta = max(floor_delta, abs(p[:, 2].min() - rest[:, 2].min()))
            if frame in (1, 181):
                rest_delta = max(rest_delta, np.abs(p-rest).max())
        assert rest_delta < 1e-6 and floor_delta < 1e-5
        report[mode] = dict(frames=len(frames), floor_delta_m=float(floor_delta),
                            rest_delta_m=float(rest_delta), contacts=0)
    work = HERE / 'work'
    work.mkdir(exist_ok=True)
    for name, data in [('rest', {b.name: [list(row) for row in b.matrix_local] for b in rig.data.bones}),
                       ('verification', report)]:
        (work / (name + '.json')).write_text(json.dumps(data, indent=2) + '\n')
    print(report)


if __name__ == '__main__':
    check()
