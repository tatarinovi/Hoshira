"""Запускать через Blender на рабочей копии. Сцена на диске не меняется."""
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[3]))
from master import portable, stage
from studio.motion.library import LENGTHS
from studio.wardrobe.nova import outfit


def check_build(rig):
    body = bpy.data.objects['Skin.CrownToFeet']
    xyz = portable.data(body.data.vertices, 'co', 3)
    originals = set(bpy.data.objects)
    actions = set(bpy.data.actions)
    group = outfit.build(rig)
    assert originals | set(group.objects) == set(bpy.data.objects)
    assert not originals.intersection(group.objects)
    assert np.array_equal(xyz, portable.data(body.data.vertices, 'co', 3))
    assert actions == set(bpy.data.actions)
    assert len(group.objects) == len({o.data.materials[0] for o in group.objects}) == 33
    assert all(group.objects[k]['accessory'] for k in ('Nova.Necklace', 'Nova.Pendant.Star'))
    package = portable.Package()
    package.skeleton()
    for obj in group.objects:
        assert obj.name.startswith('Nova.') and 'Short' not in obj.name
        assert obj.parent == rig and obj.type == 'MESH' and obj.data.users == 1
        if obj.name.startswith('Nova.Skirt.'):
            keys = obj.data.shape_keys.key_blocks
            assert tuple(keys.keys()[1:]) == outfit.hem.CHANNELS
            assert len(obj.data.shape_keys.animation_data.drivers) == len(outfit.hem.CHANNELS)
        if obj.get('accent'):
            rgb = portable.data(obj.data.color_attributes['Pigment'].data, 'color', 4)
            assert ((rgb[:, 2] > .35) & (rgb[:, 0] > .32) & (rgb[:, 1] < rgb[:, 0]*.62)).any()
        package.part(obj, 'nova')
    return group


def contacts(rig, group, stride):
    stage.MAIN.layer_collection.children['10 Eclipse'].exclude = True
    stage.accessories('04 Cat ears', '11 Clips', '12 Headphones')
    external = [bpy.data.objects['Skin.CrownToFeet']]
    for name in ('03 Hair', '04 Cat ears', '11 Clips', '12 Headphones'):
        external.extend(bpy.data.collections[name].objects)
    clips = ['QC.Step', 'QC.Body', *LENGTHS]
    if 'Dock.Rest' in bpy.data.actions:
        clips.append('Dock.Rest')
    errors = []
    for dq in (True, False):
        for obj in [*group.objects, *external]:
            for mod in obj.modifiers:
                if mod.type == 'ARMATURE':
                    mod.use_deform_preserve_volume = dq
                if mod.name == 'Ink':
                    mod.show_viewport = False
        for name in clips:
            action = bpy.data.actions[name]
            rig.animation_data.action = action
            rig.animation_data.action_slot = action.slots[0]
            last = int(action.frame_range[1])
            frames = set(range(1, last, stride)) | {last}
            if name == 'Bored':
                frames.update(range(43, 55))
            for frame in sorted(frames):
                bpy.context.scene.frame_set(frame)
                graph = bpy.context.evaluated_depsgraph_get()
                pieces = [(obj, BVHTree.FromObject(obj, graph)) for obj in group.objects]
                for obj in external:
                    if obj.type != 'MESH':
                        continue
                    tree = BVHTree.FromObject(obj, graph)
                    for item, surface in pieces:
                        if tree.overlap(surface):
                            errors.append((name, frame, item.name, obj.name))
            print('DQ' if dq else 'LBS', name, len(frames), 'кадров', errors[-3:], flush=True)
    assert not errors, errors


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    stage.setup()
    collection = check_build(stage.RIG)
    contacts(stage.RIG, collection, int(args[0]) if args else 15)
