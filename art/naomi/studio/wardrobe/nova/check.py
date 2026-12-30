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


def check_fabric(obj):
    mesh = obj.data
    assert mesh.materials[0].name.startswith('Nova • '), obj.name
    totals = [sum(g.weight for g in v.groups) for v in mesh.vertices]
    assert np.max(np.abs(np.array(totals)-1)) < 1e-5, obj.name
    # Лекала Eclipse могут использовать второй тайл. Проверяем площадь
    # каждого треугольника UV, а не принадлежность единичному квадрату.
    uv = portable.data(mesh.uv_layers.active.data, 'uv', 2)
    mesh.calc_loop_triangles()
    triangles = portable.data(mesh.loop_triangles, 'loops', 3, 'i')
    a, b, c = uv[triangles].transpose(1, 0, 2)
    x, y = (b-a).T
    u, v = (c-a).T
    assert np.isfinite(uv).all() and np.all(x*v != y*u), obj.name
    if obj.get('accent'):
        rgb = portable.data(mesh.color_attributes['Pigment'].data, 'color', 4)
        accent = (rgb[:, 2] > .35) & (rgb[:, 0] > .32) & (rgb[:, 1] < rgb[:, 0]*.62)
        assert accent.any(), obj.name
        if obj.name == 'Nova.Skirt.Side.R':
            # Продолжение задней диагонали выше нижнего канта, за швом запаха.
            x, y, z = portable.data(mesh.vertices, 'co', 3)[accent].T
            assert ((x < -.15) & (y > 0) & (z > -.62)).any()


def check_armhole(group):
    graph = bpy.context.evaluated_depsgraph_get()
    trim = group.objects['Nova.Tank.Piping']
    edge = group.objects['Nova.Tank.Edges']
    joins = BVHTree.FromObject(trim, graph).overlap(BVHTree.FromObject(edge, graph))
    centers = [trim.data.polygons[i].center for i, _ in joins]
    # Стык именно на правом боку, отдельно от нижнего края и вытачек спинки.
    assert any(x < -.1 and y < 0 and z > -.31 for x, y, z in centers)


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
    check_group(rig, group, outfit.hem.CHANNELS)
    return group


def check_group(rig, group, channels):
    assert len(group.objects) == len({o.data.materials[0] for o in group.objects}) == 33
    assert all(group.objects[k]['accessory'] for k in ('Nova.Necklace', 'Nova.Pendant.Star'))
    check_armhole(group)
    package = portable.Package()
    package.skeleton()
    for obj in group.objects:
        assert obj.name.startswith('Nova.') and 'Short' not in obj.name
        assert obj.parent == rig and obj.type == 'MESH' and obj.data.users == 1
        if obj.name.startswith('Nova.Skirt.'):
            keys = obj.data.shape_keys.key_blocks
            assert tuple(keys.keys()[1:]) == channels
            assert len(obj.data.shape_keys.animation_data.drivers) == len(channels)
            ink = obj.modifiers['Ink']
            assert ink.use_rim and ink.material_offset_rim == ink.material_offset == 1
        check_fabric(obj)
        package.part(obj, 'nova')


def contacts(rig, group, stride, names=()):
    stage.MAIN.layer_collection.children['10 Eclipse'].exclude = True
    stage.accessories('04 Cat ears', '11 Clips', '12 Headphones')
    external = [bpy.data.objects['Skin.CrownToFeet']]
    if 'Basics.Briefs' in bpy.data.objects:
        assert not stage.MAIN.layer_collection.children['16 Basics'].exclude
        external.append(bpy.data.objects['Basics.Briefs'])
    for name in ('03 Hair', '04 Cat ears', '11 Clips', '12 Headphones'):
        external.extend(bpy.data.collections[name].objects)
    clips = ['QC.Step', 'QC.Body', *LENGTHS]
    if 'Dock.Rest' in bpy.data.actions and 'Dock.Rest' not in clips:
        clips.append('Dock.Rest')
    errors = []
    for dq in (True, False):
        for obj in [*group.objects, *external]:
            for mod in obj.modifiers:
                if mod.type == 'ARMATURE':
                    mod.use_deform_preserve_volume = dq
                if mod.name == 'Ink':
                    mod.show_viewport = False
        for name in names or clips:
            start = len(errors)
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
                            errors.append(('DQ' if dq else 'LBS', name, frame, item.name, obj.name))
            print('DQ' if dq else 'LBS', name, len(frames), 'кадров', errors[start:][-3:], flush=True)
    assert not errors, errors


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    stage.setup()
    collection = bpy.data.collections.get(outfit.COLLECTION)
    if collection is None:
        collection = check_build(stage.RIG)
    else:
        # Проверяем сохранённую примерку со всеми коррекциями сборщика.
        channels = outfit.hem.CHANNELS
        if 'Skirt.Compress' in stage.RIG:
            channels += ('Skirt.Compress',)
        check_group(stage.RIG, collection, channels)
    contacts(stage.RIG, collection, int(args[0]) if args else 15, args[1:])
