"""Контроль груди, пройм и ладони на повторно открытом Afterglow.blend."""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[3]))
from master import stage
from master.portable import data
from studio.wardrobe.afterglow import outfit, verify


def seams(body, sleeves):
    """Соседние выкройки сохраняют позиции и веса по общей кромке."""
    positions = data(body.data.vertices, 'co', 3)
    lookup = {tuple(p): i for i, p in enumerate(positions)}

    def weights(obj, i):
        return {obj.vertex_groups[w.group].name: w.weight for w in obj.data.vertices[i].groups}

    for sleeve in sleeves:
        pairs = [(lookup[tuple(v.co)], v.index) for v in sleeve.data.vertices if tuple(v.co) in lookup]
        assert len(pairs) == 33, (sleeve.name, len(pairs))
        assert all(weights(body, a) == weights(sleeve, b) for a, b in pairs)
        edge = [a for a, _ in pairs]
        for key in body.data.shape_keys.key_blocks:
            assert np.array_equal(data(key.data, 'co', 3)[edge], positions[edge]), key.name


def main(mode, step='1'):
    assert mode in ('LBS', 'DQ') and int(step) > 0
    stage.setup()
    rig = stage.RIG
    group = bpy.data.collections[outfit.COLLECTION]
    verify.structure(group, rig)
    skin = bpy.data.objects['Skin.CrownToFeet']
    pieces = [group.objects['Afterglow.'+name]
              for name in ('Pullover', 'Foldover', 'Sleeve.R', 'Sleeve.L')]
    seams(pieces[0], pieces[2:])
    key = pieces[0].data.shape_keys.key_blocks['Knit.Palm']
    reach = pieces[0].data.shape_keys.key_blocks['Knit.Reach']
    for ob in stage.MAIN.objects:
        if ob.type == 'MESH':
            for mod in ob.modifiers:
                mod.show_viewport = (ob in [skin, *pieces] and mod.type == 'ARMATURE')
                if mod.type == 'ARMATURE':
                    mod.use_deform_preserve_volume = mode == 'DQ'
    # Подмножество кожи от основания шеи до пояса и обе руки, включая пальцы.
    # Берём грань целиком, если хотя бы одна вершина в пределах области.
    xyz = data(skin.data.vertices, 'co', 3)
    keep = ((xyz[:, 2] < -.10) & (xyz[:, 2] > -.59)) | (abs(xyz[:, 0]) > .22)
    tris = np.empty(len(skin.data.loop_triangles) * 3, dtype=np.int32)
    skin.data.loop_triangles.foreach_get('vertices', tris)
    tris = tris.reshape(-1, 3)
    region = tris[keep[tris].any(axis=1)].tolist()
    anim = rig.animation_data_create()
    failures = {}
    ends = []
    for action, first, last in (('Dock.Rest', 292, 361), ('Dock.Breathe', 1, 481)):
        anim.action = bpy.data.actions[action]
        anim.action_slot = anim.action.slots[0]
        sample = sorted(set(range(first, last+1, int(step))) | {last})
        edge = []
        for f in sample:
            stage.SC.frame_set(f)
            graph = bpy.context.evaluated_depsgraph_get()
            vertices = data(skin.evaluated_get(graph).data.vertices, 'co', 3)
            torso = BVHTree.FromPolygons(vertices, region, all_triangles=True)
            for piece in pieces:
                surface = BVHTree.FromObject(piece.evaluated_get(graph), graph)
                hits = surface.overlap(torso)
                if hits:
                    failures.setdefault((action, piece.name), []).append(f)
            if f in (first, last):
                edge.append(key.value)
            if action == 'Dock.Breathe' and 210 <= f <= 245:
                assert key.value < 1e-4 and reach.value > .9
        ends.append(edge)
        print(mode, action, len(sample), 'кадров, прогиб на границах', edge, flush=True)
    assert ends[0][1] > .99 and abs(ends[0][1] - ends[1][0]) < 1e-5
    assert abs(ends[1][0]-ends[1][1]) < 1e-5
    for pair, hits in failures.items():
        print(pair, len(hits), hits[:10], hits[-1])
    assert not failures, 'Есть пересечения ткани с кожей'


if __name__ == '__main__':
    main(*sys.argv[sys.argv.index('--')+1:])
