"""Проверки отступлений от контрольной копии Body 01 в открытой сцене."""
from pathlib import Path
import hashlib
import json
import sys

import bpy
import numpy as np
from mathutils.kdtree import KDTree

OLD = Path(__file__).resolve().parents[1] / 'checkpoints/body01/master.blend'
DIGEST = '7e336ea4509c8f9208b2ee0ca155614ba3b2cc34a38d75649efbf0881edfb767'
UNIT = 2.36


def groups(scene):
    skin = scene.objects['Skin.CrownToFeet']
    tags = {g.index: g.name for g in skin.vertex_groups}
    regions = {k: [] for k in tags.values()}
    for v in skin.data.vertices:
        for g in v.groups:
            regions[tags[g.group]].append(v.index)
    p = np.array([tuple(skin.matrix_world @ v.co) for v in skin.data.vertices]) * 1000
    r = {k: p[v] for k, v in regions.items()}
    h = 124.25 - p[:, 2] / UNIT
    lower = (abs(p[:, 0]) < 78 * UNIT) & (h >= 345) & (h <= 693)
    r['PelvisToShin'] = p[lower]
    r['Legs'] = p[lower & (h >= 400)]
    r['Briefs'] = np.array([tuple(v.co) for v in scene.objects['Fit.Briefs'].data.vertices]) * 1000
    return r


def worst(a, b):
    tree = KDTree(len(a))
    for i, pt in enumerate(a):
        tree.insert(pt, i)
    tree.balance()
    return max(tree.find(pt)[2] for pt in b)


def radii(a):
    # От центра запястья до вершины пальца, расстояние в пространстве.
    return {part + s: round(float(np.max(np.linalg.norm(
        a[part + s] - a['Wrist.375' + s].mean(axis=0), axis=1))), 4)
            for s in ('.L', '.R') for part in ('Thumb', 'Index', 'Middle', 'Ring', 'Little')}


def characteristics(data):
    trunk = data['Region.Trunk']
    h = 124.25 - trunk[:, 2] / UNIT
    return dict(wrist_to_tip_mm=radii(data),
                waist_width_mm=float(np.ptp(data['Waist'][:, 0])),
                hip_width_mm=float(np.ptp(data['Pelvis'][:, 0])),
                chest_projection_mm=float(-trunk[(h > 222) & (h < 278), 1].min()))


def run(path):
    assert hashlib.sha256(OLD.read_bytes()).hexdigest() == DIGEST
    scene = bpy.context.scene
    with bpy.data.libraries.load(str(OLD), link=True) as (src, dst):
        dst.scenes = src.scenes
    source, = dst.scenes
    before, after = groups(source), groups(scene)
    report = dict(checkpoint=DIGEST, before=characteristics(before), after=characteristics(after),
                  distances={}, errors=[])
    for name in ('PelvisToShin', 'Legs', 'Briefs', 'Waist', 'Join.06', 'Knee.L', 'Knee.R',
                 'Wrist.375.L', 'Wrist.375.R', 'Ankle.L', 'Ankle.R'):
        a, b = before[name], after[name]
        err = max(worst(a, b), worst(b, a))
        report['distances'][name] = dict(before=len(a), after=len(b), max_mm=round(err, 6))
        # У поясницы и на её продолжении меняется глубина рельефа.
        # Проверяем ширину и высоту каждой точки, глубину выводим отдельно.
        if name in ('Waist', 'Briefs', 'PelvisToShin'):
            u, v = a * [1, 0, 1], b * [1, 0, 1]
            err = max(worst(u, v), worst(v, u))
            report['distances'][name]['front_max_mm'] = round(err, 6)
        if name not in ('Ankle.L', 'Ankle.R') and (len(a) != len(b) or err > .01):
            report['errors'].append('Расхождение ' + name)
    for key in ('waist_width_mm', 'hip_width_mm'):
        if abs(report['after'][key] - report['before'][key]) > .01:
            report['errors'].append(key)
    for side in ('.L', '.R'):
        k = 'Middle' + side
        if abs(report['after']['wrist_to_tip_mm'][k] - report['before']['wrist_to_tip_mm'][k]) > .1:
            report['errors'].append(k)
    path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    if report['errors']:
        raise ValueError(report['errors'])


if __name__ == '__main__':
    run(Path(sys.argv[sys.argv.index('--') + 1]))
