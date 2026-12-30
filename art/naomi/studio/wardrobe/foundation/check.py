"""Проверка базового слоя уже собранного гардероба, только в памяти Blender."""
import bpy
from mathutils.bvhtree import BVHTree


def check():
    rig = bpy.data.objects['NaomiRig']
    briefs = bpy.data.objects['Basics.Briefs']
    assert briefs.parent == rig and briefs.data != bpy.data.objects['Fit.Briefs'].data
    assert len(briefs.data.vertices) == 547
    layers = bpy.context.view_layer.layer_collection.children
    assert layers['08 Anatomy detail'].exclude and layers['06 Fitting'].exclude
    assert not layers['16 Basics'].exclude
    targets = [bpy.data.objects['Skin.CrownToFeet']]
    for group in ('10 Eclipse', '13 Nova', '14 Lunaria', '15 Afterglow'):
        layers[group].exclude = False
        parts = [obj for obj in bpy.data.collections[group].objects
                 if '.Shorts' in obj.name or '.Skirt.' in obj.name]
        assert parts, group
        targets.extend(parts)
    for dq in (True, False):
        for obj in [briefs, *targets]:
            for modifier in obj.modifiers:
                if modifier.type == 'ARMATURE':
                    modifier.use_deform_preserve_volume = dq
                if modifier.name == 'Ink':
                    modifier.show_viewport = False
        for name in ('QC.Step', 'Dock.Rest', 'Turn.90', 'QC.Body'):
            clip = bpy.data.actions[name]
            rig.animation_data.action = clip
            rig.animation_data.action_slot = clip.slots[0]
            for frame in range(1, int(clip.frame_range[1])+1, 20):
                bpy.context.scene.frame_set(frame)
                graph = bpy.context.evaluated_depsgraph_get()
                surface = BVHTree.FromObject(briefs, graph)
                for obj in targets:
                    hits = surface.overlap(BVHTree.FromObject(obj, graph))
                    assert not hits, (name, dq, frame, obj.name, len(hits))
            print('DQ' if dq else 'LBS', name, 'без контактов', flush=True)


if __name__ == '__main__':
    check()
