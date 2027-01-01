"""Пересечения базового тела и изменённых вещей в позах настольного GLB."""
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from master import stage
from master.portable import data
from studio.wardrobe.assemble import GARMENTS
from studio.wardrobe.lowrise import fit


def check():
    bpy.context.window.view_layer = stage.MAIN
    for group in GARMENTS.values():
        stage.MAIN.layer_collection.children[group].exclude = False
    body = bpy.data.objects['Skin.CrownToFeet']
    parts = [o for o in stage.SC.objects if o.type == 'MESH' and
             o.name.startswith(('Nova.', 'Lunaria.'))
             and fit(o.name, np.zeros((1, 3))) is not None]
    for obj in stage.SC.objects:
        for mod in obj.modifiers:
            mod.show_viewport = mod.type == 'ARMATURE' and (obj == body or obj in parts)
            if mod.show_viewport:
                mod.use_deform_preserve_volume = False
    cuts = {}
    for obj in parts:
        mesh = obj.data
        mesh.calc_loop_triangles()
        cuts[obj] = data(mesh.loop_triangles, 'vertices', 3, 'i')
    assert len(parts) == 16, [o.name for o in parts]
    anim = stage.RIG.animation_data
    hits = 0
    for name in ('Standing.Idle', 'Dock.Rest'):
        frames = range(1, int(bpy.data.actions[name].frame_range[1])+1)
        anim.action = bpy.data.actions[name]
        anim.action_slot = anim.action.slots[0]
        for frame in frames:
            stage.SC.frame_set(frame)
            graph = bpy.context.evaluated_depsgraph_get()
            skin = BVHTree.FromObject(body,graph)
            counts = []
            for obj in parts:
                pts = data(obj.evaluated_get(graph).data.vertices, 'co', 3)
                tris = cuts[obj]
                tree = BVHTree.FromPolygons(pts,tris,all_triangles=True)
                ids = {a for a,b in tree.overlap(skin)}
                if ids:
                    idx = np.unique(tris[list(ids)])
                    h = -data(obj.data.vertices,'co',3)[idx,2]*1000
                    counts.append(f'{obj.name}:{len(ids)}[{min(h):.0f}-{max(h):.0f}]')
            if counts:
                hits += 1
                print(name, frame, *counts, flush=True)
        print(name, len(frames), 'кадров', flush=True)
    assert not hits, f'Пересечения в {hits} кадрах'


if __name__ == '__main__':
    check()
