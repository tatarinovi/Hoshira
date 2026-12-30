"""Аудит открытой мастер-сцены без применения модификаторов и сохранения .blend.

blender -b body/master.blend --python-exit-code 1 -P scripts/body_audit.py -- audit.json
"""
from collections import Counter
import hashlib
import json
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
import numpy as np


REFERENCE = Path(__file__).resolve().parents[1] / 'checkpoints/06/master.blend'
EXPECTED = '4020d8f868752375d3a52853c6d8228beddb30e7d7fcf00594915276f5a2e9f9'
HEAD = 'Skin.CrownToShoulders'
SKIN = 'Skin.CrownToFeet'
HEAD_Z = -.150
BODY_Z = -.190
TOLERANCE_MM = .001
LIMIT = 16


def xyh(point):
    x, y, z = (float(a) * 1000 / 2.36 for a in point)
    return [round(a, 5) for a in (x, y, 124.25 - z)]


def array(items, prop, width, dtype='f'):
    values = np.empty((len(items), width), dtype)
    items.foreach_get(prop, values.ravel())
    return values


def channels(obj):
    """Порядок вершин и углов важен для сохранения UV и покраски портрета."""
    m = obj.data
    yield 'coordinates', array(m.vertices, 'co', 3)
    yield 'corners', array(m.loops, 'vertex_index', 1, 'i')
    yield 'polygons', array(m.polygons, 'loop_start', 1, 'i')
    for layer in m.uv_layers:
        yield 'UV/' + layer.name, array(layer.data, 'uv', 2)
    paint = m.color_attributes.get('Pigment')
    if paint is not None:
        yield 'Pigment/' + paint.domain + '/' + paint.data_type, array(paint.data, 'color', 4)


def check_portrait(objects, skin, report):
    # Эталон загружается как внешняя библиотека, вне коллекций рабочей сцены.
    if hashlib.sha256(REFERENCE.read_bytes()).hexdigest() != EXPECTED:
        raise ValueError('Изменился эталон checkpoints/06/master.blend')
    with bpy.data.libraries.load(str(REFERENCE), link=True) as (src, dst):
        dst.scenes = src.scenes
    scene, = dst.scenes
    original = {o.name: o for o in scene.objects if o.type == 'MESH'}
    head = original.pop(HEAD)
    missing = sorted(original.keys() - objects.keys())
    extra = sorted(k for k in objects.keys() - original.keys() - {SKIN} if not k.startswith('Fit.'))
    changed = {}
    for name, old in original.items():
        if name not in objects:
            continue
        new = objects[name]
        before = dict(channels(old))
        after = dict(channels(new))
        differences = sorted(before.keys() ^ after.keys())
        for key in sorted(before.keys() & after.keys()):
            if before[key].tobytes() != after[key].tobytes():
                differences.append(key)
        if old.matrix_basis != new.matrix_basis:
            differences.append('transform')
        if differences:
            changed[name] = differences
    report['portrait'] = dict(reference_sha256=EXPECTED, missing=missing, unexpected=extra,
                              changed=changed, unchanged=len(original)-len(missing)-len(changed))
    if missing or extra or changed:
        report['errors'].append('Изменился состав или данные мешей портрета')

    # После удаления нижних колец шеи уши меняют индексы. Сравниваем мультимножества.
    def protected(mesh):
        return Counter(tuple(v.co) for v in mesh.vertices if v.co.z > HEAD_Z)

    before = protected(head.data)
    after = protected(skin.data)
    removed, added = before - after, after - before
    report['head'] = dict(above_z_m=HEAD_Z, vertices=sum(before.values()),
                          preserved=sum((before & after).values()),
                          missing=sum(removed.values()), added=sum(added.values()),
                          missing_xyh=[xyh(p) for p in list(removed)[:LIMIT]],
                          added_xyh=[xyh(p) for p in list(added)[:LIMIT]])
    if removed or added or skin.matrix_basis != head.matrix_basis:
        report['errors'].append('Изменились вершины головы или её трансформация')


def components(bm):
    unseen = set(bm.verts)
    sizes = []
    while unseen:
        stack = [unseen.pop()]
        size = 0
        while stack:
            vertex = stack.pop()
            size += 1
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in unseen:
                    unseen.remove(other)
                    stack.append(other)
        sizes.append(size)
    return sorted(sizes, reverse=True)


def check_symmetry(bm, report):
    body = [v for v in bm.verts if v.co.z < BODY_Z]
    if not body:
        report['errors'].append('Нет вершин ниже границы шеи')
        return
    tree = KDTree(len(body))
    for v in body:
        tree.insert(v.co, v.index)
    tree.balance()
    pairs = {}
    for v in body:
        x, y, z = v.co
        _, partner, distance = tree.find((-x, y, z))
        pairs[v.index] = (partner, distance*1000)
    bad = [(d, i, j) for i, (j, d) in pairs.items()
           if d > TOLERANCE_MM or pairs[j][0] != i]
    report['symmetry'] = dict(below_z_m=BODY_Z, vertices=len(body), tolerance_mm=TOLERANCE_MM,
                              max_mm=max(d for _, d in pairs.values()), unmatched=len(bad),
                              examples=[dict(vertex=i, xyh=xyh(bm.verts[i].co), nearest=j, error_mm=d)
                                        for d, i, j in sorted(bad, reverse=True)[:LIMIT]])
    if bad:
        report['errors'].append('Нарушена взаимная зеркальность вершин тела')


def check_topology(bm, report):
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    sizes = components(bm)
    euler = len(bm.verts) - len(bm.edges) + len(bm.faces)
    volume = bm.calc_volume(signed=True)
    stats = report['skin'] = dict(vertices=len(bm.verts), edges=len(bm.edges), faces=len(bm.faces),
                                  components=len(sizes), largest_components=sizes[:LIMIT],
                                  euler=euler, signed_volume_m3=volume)
    if len(sizes) != 1 or euler != 2 or volume <= 0:
        report['errors'].append('Ожидается одна оболочка без отверстий с нормалями наружу')

    def issues(key, items, center):
        stats[key] = len(items)
        if items:
            report['errors'].append(f'{key} = {len(items)}')
            report['examples'][key] = [dict(index=item.index, xyh=xyh(center(item)))
                                       for item in items[:LIMIT]]

    def midpoint(edge):
        return (edge.verts[0].co + edge.verts[1].co) * .5

    issues('non_manifold_vertices', [v for v in bm.verts if not v.is_manifold], lambda v: v.co)
    issues('open_edges', [e for e in bm.edges if len(e.link_faces) < 2], midpoint)
    issues('multi_face_edges', [e for e in bm.edges if len(e.link_faces) > 2], midpoint)
    issues('flipped_edges', [e for e in bm.edges if e.is_manifold and not e.is_contiguous], midpoint)
    issues('sharp_edges', [e for e in bm.edges if not e.smooth], midpoint)
    issues('flat_faces', [f for f in bm.faces if not f.smooth], lambda f: f.calc_center_median())
    issues('degenerate_faces', [f for f in bm.faces if f.calc_area() <= 1e-14],
           lambda f: f.calc_center_median())
    seen = set()
    duplicates = []
    for v in bm.verts:
        key = tuple(v.co)
        if key in seen:
            duplicates.append(v)
        seen.add(key)
    issues('duplicate_vertices', duplicates, lambda v: v.co)

    counts = Counter(len(f.verts) for f in bm.faces if f.calc_center_median().z < BODY_Z)
    total = sum(counts.values())
    report['body_faces'] = dict(center_below_z_m=BODY_Z, faces=total, by_sides=dict(sorted(counts.items())),
                                quad_ratio=counts[4]/total if total else None)
    if not total:
        report['errors'].append('Не найдены грани тела')
    check_symmetry(bm, report)


def check_contacts(bm, skin, objects, report):
    tree = BVHTree.FromBMesh(bm)
    faces = bm.faces

    def contacts(other, polygons, same=False):
        hits = sorted((i, j) for i, j in tree.overlap(other)
                      if not same or (i < j and set(faces[i].verts).isdisjoint(faces[j].verts)))
        return dict(count=len(hits), examples=[
            dict(skin_face=i, other_face=j, skin_xyh=xyh(faces[i].calc_center_median()),
                 other_xyh=xyh(faces[j].calc_center_median() if same else polygons[j]))
            for i, j in hits[:LIMIT]])

    result = contacts(tree, None, same=True)
    report['skin']['self_contacts'] = result['count']
    if result['count']:
        report['examples']['self_contacts'] = result['examples']
        report['errors'].append(f"Самопересечения кожи = {result['count']}")
    fit = report['fit_contacts'] = {}
    for name, obj in objects.items():
        if not name.startswith('Fit.'):
            continue
        transform = skin.matrix_world.inverted() @ obj.matrix_world
        data = obj.data
        other = BVHTree.FromPolygons([transform @ v.co for v in data.vertices],
                                     [p.vertices[:] for p in data.polygons])
        fit[name] = contacts(other, [transform @ p.center for p in data.polygons])
        if fit[name]['count']:
            report['errors'].append(f"Пересечения кожи и {name} = {fit[name]['count']}")


def sections(skin,objects,report):
    # Локальные отметки в системе портрета. Верхняя точка учитывает волосы.
    crown=max(v.co.z for name,o in objects.items() if name.startswith('Hair.') for v in o.data.vertices)
    floor=min(v.co.z for v in skin.data.vertices)
    chin=min(v.co.z for v in skin.data.vertices if abs(v.co.x)<.001 and
             v.co.y<-.059 and -.110<v.co.z<-.082)
    report['proportions']=dict(crown_mm=1000*crown,chin_mm=1000*chin,floor_mm=1000*floor,
                               height_mm=1000*(crown-floor),head_mm=1000*(crown-chin),
                               heads=(crown-floor)/(crown-chin))
    if not 6.56<(crown-floor)/(crown-chin)<6.65:
        report['errors'].append('Изменились пропорции по листу №7')
    tags={g.index:g.name for g in skin.vertex_groups}
    members={name:set() for name in tags.values()}
    for v in skin.data.vertices:
        for g in v.groups:
            members[tags[g.group]].add(v.index)
    groups=['Join.06','Waist']
    report['digits']={}
    for side in ('.L','.R'):
        groups+=[s+side for s in ('Elbow.287','Elbow.291','Wrist.370','Wrist.375','Ankle','Thigh_Mid')]
        for prefix in ['Thumb','Index','Middle','Ring','Little']+['Toe'+str(i) for i in range(1,6)]:
            name=prefix+side
            report['digits'][name]=len(members[name])
            if not members[name]:
                report['errors'].append('Пустая группа пальца '+name)
    report['rings']={}
    adjacency=[[] for v in skin.data.vertices]
    for e in skin.data.edges:
        a,b=e.vertices
        adjacency[a].append(b)
        adjacency[b].append(a)
    for name in groups:
        idx=members[name]
        pending=[next(iter(idx))]
        seen=set()
        while pending:
            i=pending.pop()
            if i not in seen:
                seen.add(i)
                pending.extend(j for j in adjacency[i] if j in idx)
        loop=seen==idx and all(sum(j in idx for j in adjacency[i])==2 for i in idx)
        report['rings'][name]=dict(vertices=len(idx),closed=loop)
        if not loop:
            report['errors'].append('Нарушено кольцо '+name)


def audit(report):
    objects = {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}
    skin = objects[SKIN]
    if not skin.data.uv_layers:
        report['errors'].append('У кожи нет UV')
    if skin.data.has_custom_normals:
        report['errors'].append('У кожи есть пользовательские нормали')
    for name, obj in objects.items():
        for key, values in channels(obj):
            if not np.isfinite(values).all():
                report['errors'].append(f'{name} / {key} содержит NaN или Inf')
                if key == 'coordinates':
                    return
    check_portrait(objects, skin, report)
    sections(skin,objects,report)
    bm = bmesh.new()
    try:
        bm.from_mesh(skin.data)
        check_topology(bm, report)
        check_contacts(bm, skin, objects, report)
    finally:
        bm.free()


def run():
    dest = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
    if dest.suffix.lower() != '.json':
        raise ValueError('Для отчёта нужен путь к .json')
    report = dict(blender=bpy.app.version_string, errors=[], examples={})
    try:
        audit(report)
    except Exception as exc:
        report['errors'].append(f'{type(exc).__name__}: {exc}')
        raise
    finally:
        report['ok'] = not report['errors']
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(json.dumps(report, indent=2, ensure_ascii=False, allow_nan=False) + '\n')
    if not report['ok']:
        raise ValueError('Аудит не пройден. ' + ' / '.join(report['errors']))
    print('Аудит пройден', report['skin'], report['body_faces'])


if __name__ == '__main__':
    run()
