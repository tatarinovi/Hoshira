"""Проверка в отдельном процессе Blender. Входной файл не перезаписывается."""
from pathlib import Path
import sys

import bpy
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[3]))
from master import stage
from studio.wardrobe.afterglow import outfit


def structure(collection, rig):
    assert len(collection.objects) == 10
    assert len({o.data.materials[0] for o in collection.objects}) == 10
    for suffix, space in [('Color', 'sRGB'), ('Normal', 'Non-Color')]:
        image = bpy.data.images['Afterglow.Knit.' + suffix]
        assert image.packed_file and image.colorspace_settings.name == space
    for obj in collection.objects:
        assert obj.parent == rig and obj.type == 'MESH'
        assert obj.name.startswith('Afterglow.')
        assert obj.modifiers['NaomiRig'].object == rig
        mesh = obj.data
        assert mesh.uv_layers.active and mesh.color_attributes['Pigment'].domain == 'POINT'
        if obj['knit']:
            nodes = mesh.materials[0].node_tree.nodes
            assert any(n.type == 'NORMAL_MAP' and n.outputs[0].is_linked for n in nodes)
        for v in mesh.vertices:
            assert 0 < len(v.groups) <= 4
            assert abs(sum(g.weight for g in v.groups) - 1) < 1.e-5
            assert all(rig.data.bones[obj.vertex_groups[g.group].name].use_deform for g in v.groups)


def check_pose(collection, action, frame):
    if action:
        anim = stage.RIG.animation_data_create()
        anim.action = bpy.data.actions[action]
        anim.action_slot = anim.action.slots[0]
    stage.SC.frame_set(frame)
    stage.MAIN.update()
    graph = bpy.context.evaluated_depsgraph_get()

    def tree(obj):
        return BVHTree.FromObject(obj.evaluated_get(graph), graph)

    skin = tree(bpy.data.objects['Skin.CrownToFeet'])
    parts = {o.name: tree(o) for o in collection.objects}
    for name, part in parts.items():
        assert not skin.overlap(part), (action, frame, name, 'Skin')
        if name != 'Afterglow.Shorts':
            assert not parts['Afterglow.Shorts'].overlap(part), (action, frame, name, 'Shorts')
    for hair in bpy.data.collections['03 Hair'].objects:
        if hair.type == 'MESH':
            assert not tree(hair).overlap(parts['Afterglow.Foldover']), (action, frame, hair.name)
    print('OK', action or 'Rest', frame)


def main():
    args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    stage.setup()
    stage.accessories()
    stage.pose(None, 1)
    stage.MAIN.layer_collection.children['10 Eclipse'].exclude = True
    before = set(bpy.data.objects)
    collection = outfit.build(stage.RIG)
    assert set(bpy.data.objects) - before == set(collection.objects)
    structure(collection, stage.RIG)
    if args:
        with bpy.data.libraries.load(str(Path(args[0]).resolve())) as (_, dst):
            dst.actions = ['Dock.Rest']
    # Проверка исходных скинированных полигонов без контурной оболочки.
    for obj in collection.objects:
        obj.modifiers['Ink'].show_viewport = False
    check_pose(collection, None, 1)
    for frame in [61, 121, 151]:
        check_pose(collection, 'QC.Body', frame)
    for frame in [31, 61, 101, 126, 151]:
        check_pose(collection, 'QC.Step', frame)
    if 'Dock.Rest' in bpy.data.actions:
        for frame in range(1, 362, 10):
            check_pose(collection, 'Dock.Rest', frame)
    else:
        print('Dock.Rest отсутствует, проверены только QC.Body и QC.Step.')


if __name__ == '__main__':
    main()
