"""Проверка Eclipse на изолированной копии Body 02. Файлы сцены не записываются."""
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / 'rig')]
import naomi_eclipse as eclipse
import naomi_rig


def signature(obj):
    mesh = obj.data
    return (eclipse.arr(mesh.vertices, 'co', 3).tobytes(),
            eclipse.arr(mesh.loops, 'vertex_index', 1, 'i').tobytes(),
            eclipse.arr(mesh.uv_layers['Atelier'].data, 'uv', 2).tobytes(),
            eclipse.arr(mesh.color_attributes['Pigment'].data, 'color', 4).tobytes(),
            tuple(mat.name for mat in mesh.materials))


def check_part(obj, rig):
    mesh = obj.data
    assert obj['kind'].startswith('Eclipse.'), obj.name
    assert obj.modifiers[0].object == rig, obj.name
    assert obj.parent == rig and mesh.polygons, obj.name
    assert mesh.color_attributes.active_color.name == 'Pigment', obj.name
    attr = mesh.color_attributes['Pigment']
    assert attr.domain == 'POINT' and attr.data_type == 'FLOAT_COLOR', obj.name
    assert np.isfinite(eclipse.arr(attr.data, 'color', 4)).all(), obj.name
    uv = eclipse.arr(mesh.uv_layers['Atelier'].data, 'uv', 2)
    assert np.isfinite(uv).all() and len(uv) == len(mesh.loops), obj.name
    assert all(f.area > 1e-12 for f in mesh.polygons), obj.name
    deform = {g.index for g in obj.vertex_groups if rig.data.bones[g.name].use_deform}
    for v in mesh.vertices:
        weights = [g.weight for g in v.groups if g.group in deform and g.weight > 0]
        assert len(weights) <= 4 and abs(sum(weights)-1) < 1e-5, (obj.name, v.index)


def surface(obj, graph):
    current = obj.evaluated_get(graph)
    mesh = current.data
    coords = eclipse.arr(mesh.vertices, 'co', 3)
    matrix = np.asarray(current.matrix_world)
    points = coords @ matrix[:3, :3].T + matrix[:3, 3]
    assert np.isfinite(points).all() and len(points) == len(obj.data.vertices), obj.name
    faces = eclipse.arr(mesh.loop_triangles, 'vertices', 3, 'i')
    return BVHTree.FromPolygons(points, faces, all_triangles=True)


def check():
    skin = bpy.data.objects['Skin.CrownToFeet']
    saved = signature(skin)
    rig = naomi_rig.build()
    parts = list(eclipse.build().objects)
    eclipse.bind(rig)
    assert saved == signature(skin)
    for obj in parts:
        check_part(obj, rig)
    print('Предметов', len(parts), 'вершин', sum(len(o.data.vertices) for o in parts))
    failures = []
    for preserve in (True, False):
        for obj in [skin] + parts:
            obj.modifiers['NaomiRig'].use_deform_preserve_volume = preserve
        method = 'DQS' if preserve else 'LBS'
        for frame in range(1, 182, 15):
            naomi_rig.body_pose(rig, frame)
            bpy.context.view_layer.update()
            graph = bpy.context.evaluated_depsgraph_get()
            body = surface(skin, graph)
            hits = {}
            for obj in parts:
                pairs = body.overlap(surface(obj, graph))
                if pairs:
                    hits[obj.name] = len(pairs)
            if hits:
                failures.append((method, frame, hits))
            print(method, frame, 'пересечений', sum(hits.values()), hits, flush=True)
    assert not failures, failures


if __name__ == '__main__':
    check()
