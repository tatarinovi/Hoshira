"""Проверка в изолированном процессе Blender. Не сохраняет сцену."""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[3]))

from master import stage
from master.portable import Package, data
from studio.wardrobe.lunaria.outfit import build


def check():
    stage.setup()
    rig = bpy.data.objects['NaomiRig']
    body = bpy.data.objects['Skin.CrownToFeet']
    xyz = data(body.data.vertices, 'co', 3)
    before = set(bpy.data.objects)
    stage.pose(None, 1)
    outfit = build(rig)
    bpy.context.view_layer.update()
    assert set(bpy.data.objects) - before == set(outfit.objects)
    assert np.array_equal(xyz, data(body.data.vertices, 'co', 3))
    assert len(outfit.objects) == 23
    exporter = Package()
    exporter.skeleton()
    for obj in outfit.objects:
        assert obj.name.startswith('Lunaria.') and obj.parent == rig
        assert obj.data.uv_layers.active.name == 'Atelier'
        assert not obj.data.validate(verbose=True), obj.name
        assert all(group.name in rig.data.bones for group in obj.vertex_groups)
        assert all(abs(sum(w.weight for w in v.groups)-1.) < 1e-5 for v in obj.data.vertices)
        exporter.part(obj, 'lunaria')
    assert len(exporter.morphs) == 13
    assert bpy.data.objects['Lunaria.Obi.Crescent']['accessory']
    stage.accessories('11 Clips', '12 Headphones', '04 Cat ears')
    others = [obj for name in ('03 Hair', '11 Clips', '12 Headphones', '04 Cat ears')
              for obj in bpy.data.collections[name].objects if obj.type == 'MESH']
    poses = [(None, 1), ('Standing.Idle', 1), ('QC.Step', 50), ('QC.Step', 145), ('Stretch', 48)]
    if 'Dock.Rest' in bpy.data.actions:
        poses.extend(('Dock.Rest', f) for f in (160, 242, 292, 337))
    for name, frame in poses:
        anim = rig.animation_data_create()
        anim.action = bpy.data.actions[name] if name else None
        if name:
            anim.action_slot = anim.action.slots[0]
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        graph = bpy.context.evaluated_depsgraph_get()
        trees = {o.name: BVHTree.FromObject(o, graph) for o in [body, *others]}
        contacts = {}
        for obj in outfit.objects:
            mesh = BVHTree.FromObject(obj, graph)
            hit = [key for key, tree in trees.items() if tree.overlap(mesh)]
            if hit:
                contacts[obj.name] = hit
            if obj.data.shape_keys:
                keys = obj.data.shape_keys.key_blocks
                for k in list(keys)[1:]:
                    assert abs(k.value-rig[k.name]) < .0001, (obj, name, frame, k.name)
        if not name:
            assert not contacts, contacts
        print(name, frame, contacts)
    print('Lunaria OK', len(exporter.doc['meshes']), len(exporter.morphs))


if __name__ == '__main__':
    check()
