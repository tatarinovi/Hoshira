"""Срезы исходной сетки Naomi без модификаторов, поз и сохранения сцены.

local/b checkpoints/body01/master.blend -P scripts/joints.py -- local/body2/qa/joints.json
"""
import json
from math import acos, degrees
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np


FINGERS = ('Thumb', 'Index', 'Middle', 'Ring', 'Little')
TOES = ('Toe1', 'Toe2', 'Toe3', 'Toe4', 'Toe5')
SIDES = ('.L', '.R')
ANGLE = 30
TOL_MM = .001


def cycle(row, neighbors, quad_fans):
    """Обход по противоположным рёбрам веера из четырёх квадов без полюсов."""
    if not row or not row <= quad_fans.keys():
        return []
    start = min(row)
    order = []
    previous = None
    current = start
    while len(order) < len(row):
        pair = neighbors[current] & row
        if len(pair) != 2 or pair in quad_fans[current]:
            return []
        order.append(current)
        previous, current = current, min(pair - {previous})
        if current == start:
            return order if len(order) == len(row) else []
    return []


def strip(zone, first, neighbors, quad_fans, last=None):
    """Считаем лишь непрерывную серию от основания до первого разрыва потока."""
    if last is not None:
        # По обе стороны локтя и запястья есть соседние ряды. Оставим
        # компоненту конечной метки после разреза по начальной.
        pending = set(last)
        allowed = zone - first
        zone = set()
        while pending:
            i = pending.pop()
            zone.add(i)
            pending.update((neighbors[i] & allowed) - zone)
    rows = []
    visited = set()
    row = first
    while row:
        order = cycle(row, neighbors, quad_fans)
        if not order:
            break
        rows.append(order)
        if row == last:
            break
        following = set().union(*(neighbors[i] for i in row)) & zone
        visited.update(row)
        following -= visited
        if len(following) != len(row):
            break
        row = following
    return rows


def measure(points, rows, zone, digit):
    centers = np.array([points[r].mean(axis=0) for r in rows])
    axis = centers[-1] - centers[0]
    span = np.linalg.norm(axis)
    if span <= TOL_MM:
        raise ValueError('Совпадают центры крайних петель')
    axis /= span
    tilt = []
    for row, center in zip(rows, centers):
        p = points[row] - center
        normal = np.cross(p, np.roll(p, -1, axis=0)).sum(axis=0)
        area = np.linalg.norm(normal)
        if area <= 1e-10:
            raise ValueError(f'Вырожденная петля у вершины {row[0]}')
        cosine = abs(normal @ axis) / area
        tilt.append(degrees(acos(min(1., cosine))))
    offsets = (centers - centers[0]) @ axis
    if any(offsets[1:] <= offsets[:-1]):
        raise ValueError(f'Нарушен порядок петель у вершины {rows[0][0]}')
    stats = dict(loops=len(rows), vertices_per_loop=len(rows[0]),
                 transverse=sum(a <= ANGLE for a in tilt), max_tilt_deg=round(max(tilt), 2),
                 first_vertex=[r[0] for r in rows], offsets_mm=offsets.round(3).tolist())
    if digit:
        length = max((points[list(zone)] - centers[0]) @ axis)
        stats['projected_length_mm'] = round(float(length), 3)
        stats['offsets_percent'] = (100 * offsets / length).round(1).tolist()
    return stats


def check_loops(mesh, groups, points, report):
    neighbors = [{e.other_vert(v).index for e in v.link_edges} for v in mesh.verts]
    # Пары соседей в одной грани отсекают повороты вдоль ногтевого ложа.
    regions = set().union(*(ids for name, ids in groups.items()
                            if name.startswith(('Region.Arm', 'Region.Hand', 'Region.Foot', 'Knee.'))))
    quad_fans = {
        v.index: [neighbors[v.index].intersection(w.index for w in f.verts)
                  for f in v.link_faces]
        for v in mesh.verts if v.index in regions and v.is_manifold and len(v.link_edges) == 4
        and all(len(f.verts) == 4 for f in v.link_faces)
    }

    def check(name, zone, first, last=None, digit=False):
        rows = strip(zone, first, neighbors, quad_fans, last)
        if len(rows) < 3 or (last is not None and set(rows[-1]) != last):
            report['errors'].append('Нет непрерывной серии петель ' + name)
        stats = dict(loops=len(rows))
        if len(rows) >= 2:
            stats = measure(points, rows, zone, digit)
            if stats['transverse'] != len(rows):
                report['errors'].append('Наклон выше порога ' + name)
        report['sections'][name] = stats

    for side in SIDES:
        arm = groups['Region.Arm' + side]
        check('Elbow' + side, arm, groups['Elbow.283' + side], groups['Elbow.295' + side])
        check('Wrist' + side, arm, groups['Wrist.370' + side], groups['Wrist.375' + side])
        knee = groups['Knee' + side]
        check('Knee' + side, knee, knee & groups['Thigh' + side])
        check('Ankle' + side, groups['Region.Foot' + side], groups['Ankle' + side])
        for part in FINGERS + TOES:
            zone = groups[part + side]
            first = {i for i in zone if neighbors[i] - zone}
            check(part + side, zone, first, digit=True)


def support(world, groups):
    floor = world[:, 2].min()

    def gap(indices):
        heights = world[list(indices), 2] - floor
        return dict(min_gap_mm=round(float(heights.min()), 5),
                    on_plane=int(sum(heights <= TOL_MM)), within_1mm=int(sum(heights <= 1)))

    stats = dict(world_z_mm=round(float(floor), 5), tolerance_mm=TOL_MM)
    for side in SIDES:
        foot = groups['Foot' + side]
        heel = {i for i in foot if world[i, 1] >= 0}
        stats[side] = dict(heel=gap(heel), forefoot=gap(foot - heel),
                           **{name: gap(groups[name + side]) for name in TOES})
    stats['matching_counts_and_gaps'] = stats['.L'] == stats['.R']
    for area in ('heel', 'forefoot'):
        stats[area + '_both_on_plane'] = all(stats[s][area]['on_plane'] for s in SIDES)
    near = [world[[i for i in groups['Region.Foot' + s] if world[i, 2] <= floor + 1]]
            for s in SIDES]
    if all(len(points) for points in near):
        delta = near[0][:, None] * (-1, 1, 1) - near[1]
        distances = np.linalg.norm(delta, axis=2)
        error = max(distances.min(axis=i).max() for i in (0, 1))
        stats['near_plane_mirror_error_mm'] = round(float(error), 6)
    return stats


def audit(report):
    scene = bpy.context.scene
    skin = scene.objects['Skin.CrownToFeet']
    armatures = {o.name: sorted(obj.name for obj in scene.objects
                                 if any(m.type == 'ARMATURE' and m.object == o for m in obj.modifiers))
                 for o in scene.objects if o.type == 'ARMATURE'}
    report['rig'] = dict(armatures=armatures,
                         skin_armature_modifiers=[m.name for m in skin.modifiers if m.type == 'ARMATURE'],
                         skin_parent=skin.parent.name if skin.parent else None)
    groups = {g.name: set() for g in skin.vertex_groups}
    for v in skin.data.vertices:
        for g in v.groups:
            if g.weight > 0:
                groups[skin.vertex_groups[g.group].name].add(v.index)
    points = np.array([tuple(skin.matrix_world @ v.co) for v in skin.data.vertices]) * 1000
    report['support'] = support(points, groups)
    stats = report['support']
    if (not stats['matching_counts_and_gaps'] or not stats['heel_both_on_plane']
            or stats.get('near_plane_mirror_error_mm', 1) > TOL_MM):
        report['errors'].append('Нарушена симметрия опоры стоп или контакт пяток')
    mesh = bmesh.new()
    try:
        mesh.from_mesh(skin.data)
        check_loops(mesh, groups, points, report)
    finally:
        mesh.free()


def run():
    dest = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
    if dest.suffix.lower() != '.json':
        raise ValueError('Для отчёта нужен путь к .json')
    report = dict(blender=bpy.app.version_string, sections={}, errors=[],
                  max_tilt_deg=ANGLE, notes=[
                      'Базовая сетка в мировых координатах, единица сцены принята за метр.',
                      'Считается серия от первого ряда группы до первого разрыва либо конечной метки.',
                      'Границы по меткам Elbow.283–295, Wrist.370–375, Knee от Thigh, Ankle в Region.Foot.',
                      'Наклон нормали петли к оси между центрами первой и последней петель серии.',
                      'Для пальца 0% — центр первого ряда его группы, 100% — дальняя проекция группы.',
                      'Пятка и передняя часть группы Foot разделены по мировому Y = 0. Пальцы отдельно.',
                      'Плоскость по минимуму Z кожи. Зеркальность проверяется в пределах 1 мм от неё.',
                      'Для каждой арматуры перечислены объекты с соответствующим модификатором.',
                      'Положение костей, качество весов и деформации при сгибании не проверяются.',
                  ])
    audit(report)
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False) + '\n')
    if report['errors']:
        raise ValueError(' / '.join(report['errors']))


if __name__ == '__main__':
    run()
