"""Проверка локальных GLB Наоми. Из art/naomi запустите python3 studio/check_delta.py BASE.glb NEXT.glb."""
import argparse
import json
import math
from pathlib import Path
import struct

REMOVED = 'Eclipse.Shorts'
ARM_CLIPS = {'Petting', 'Music.Nod'}
ARM_BONES = {f'{part}.{side}' for side in 'LR'
             for part in ('UpperArm', 'Forearm', 'Hand', 'Bend.UpperArm', 'Bend.Forearm')}
ARM_BONES.update(f'{finger}.{index:02}.{side}' for side in 'LR' for index in (1, 2, 3)
                 for finger in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'))


def require(condition, message):
    if not condition:
        raise ValueError(message)


def named(items):
    table = {item['name']: item for item in items}
    require(len(items) == len(table), 'Повтор имени')
    return table


def read(path):
    """Подставляем имена узлов и фактические данные вместо индексов таблиц glTF."""
    data = path.read_bytes()
    magic, version, size, n, kind = struct.unpack_from('<4sIII4s', data)
    require((magic, version, size, kind) == (b'glTF', 2, len(data), b'JSON'), 'Заголовок GLB')
    doc = json.loads(data[20:20+n])
    blob = memoryview(data)[28+n:]
    require(struct.unpack_from('<I4s', data, 20+n) == (len(blob), b'BIN\0'), 'Размер BIN')
    require(doc['buffers'] == [{'byteLength': len(blob)}], 'Внешний или неполный буфер')
    require(not doc.get('images') and not doc.get('textures'), 'Неожиданные текстуры')

    def stream(i):
        # Экспортёр portable.py пишет каждый массив в собственный плотный bufferView.
        a = doc['accessors'][i].copy()
        view = doc['bufferViews'][a.pop('bufferView')]
        require(view['buffer'] == 0 and 'byteStride' not in view and
                not a.get('byteOffset') and 'sparse' not in a, 'Неподдерживаемый формат данных')
        start = view.get('byteOffset', 0)
        end = start + view['byteLength']
        require(0 <= start < end <= len(blob), 'Выход за границу буфера')
        return a, blob[start:end]

    materials = named(doc['materials'])
    meshes = named(doc['meshes'])
    for mesh in meshes.values():
        for part in mesh['primitives']:
            part['material'] = doc['materials'][part['material']]['name']
            part['indices'] = stream(part['indices'])
            for attrs in [part['attributes'], *part.get('targets', [])]:
                for key, index in attrs.items():
                    attrs[key] = stream(index)

    names = [n['name'] for n in doc['nodes']]
    nodes = named(doc['nodes'])
    for name, node in nodes.items():
        if 'children' in node:
            node['children'] = sorted(names[i] for i in node['children'])
        if 'mesh' in node:
            node['mesh'] = doc['meshes'][node['mesh']]['name']
            require(node['mesh'] == name and node['skin'] == 0, f'Привязка {name}')
    scene, = doc['scenes']
    require(doc['scene'] == 0, 'Активная сцена')
    scene['nodes'] = sorted(names[i] for i in scene['nodes'])
    skin, = doc['skins']
    skin['joints'] = [names[i] for i in skin['joints']]
    skin['skeleton'] = names[skin['skeleton']]
    skin['inverseBindMatrices'] = stream(skin['inverseBindMatrices'])

    clips = named(doc['animations'])
    for name, anim in clips.items():
        tracks = {}
        for channel in anim['channels']:
            target = channel['target']
            key = names[target['node']], target['path']
            require(key not in tracks, f'{name} — повтор канала {key}')
            s = anim['samplers'][channel['sampler']]
            tracks[key] = s['interpolation'], stream(s['input']), stream(s['output'])
        clips[name] = tracks
    return nodes, meshes, scene, skin, materials, clips


def compare_clip(name, before, after):
    require(before.keys() == after.keys(), f'{name} — изменился состав каналов')
    changed = set()
    for key, (mode, times, output) in before.items():
        if before[key] == after[key]:
            continue
        bone, path = key
        label = f'{name} — {bone} / {path}'
        require(name in ARM_CLIPS and bone in ARM_BONES and path == 'rotation', label)
        require((mode, times) == after[key][:2], f'{label} — изменились времена')
        updated = after[key][2]
        require(output[0] == updated[0] and output[0]['type'] == 'VEC4', f'{label} — формат')
        old, new = output[1], updated[1]
        require(old[:16] == new[:16] and old[-16:] == new[-16:], f'{label} — стык')
        require(all(abs(math.hypot(*q)-1) < 1e-4 for q in struct.iter_unpack('<4f', new)),
                f'{label} — ненормированное вращение')
        changed.add(bone)
    if name in ARM_CLIPS:
        require({'Hand.L', 'Hand.R', 'Forearm.L', 'Forearm.R'} <= changed,
                f'{name} — нет новых движений обеих рук')
        print(f'{name} — изменены вращения {len(changed)} костей рук')


def check(base, candidate):
    nodes, meshes, scene, skin, materials, clips = read(base)
    new_nodes, new_meshes, new_scene, new_skin, new_materials, new_clips = read(candidate)
    require(nodes.pop(REMOVED)['extras']['group'] == 'eclipse', 'Нет исходных шорт Eclipse')
    meshes.pop(REMOVED)
    scene['nodes'].remove(REMOVED)
    require(scene == new_scene and nodes == new_nodes, 'Состав или положение объектов')
    require(skin == new_skin, 'Скелет или матрицы привязки')
    require(materials == new_materials, 'Материалы')
    require(meshes.keys() == new_meshes.keys(), 'Состав мешей')
    for name, mesh in meshes.items():
        require(mesh == new_meshes[name], f'{name} — геометрия, UV, цвет, веса или ключи')
    require(clips.keys() <= new_clips.keys() <= clips.keys() | {'Dock.Rest'}, 'Состав клипов')
    for name, tracks in clips.items():
        compare_clip(name, tracks, new_clips[name])
    if 'Dock.Rest' in new_clips:
        mode, times, (meta, values) = new_clips['Dock.Rest']['Root', 'translation']
        require(mode == 'LINEAR' and meta['type'] == 'VEC3' and meta['componentType'] == 5126
                and meta['count'] == times[0]['count'], 'Dock.Rest — формат движения корня')
        points = list(struct.iter_unpack('<3f', values))
        require(len(points) == meta['count'] and all(math.isfinite(v) for p in points for v in p),
                'Dock.Rest — координаты корня')
        travel = max(math.dist(points[0], p) for p in points)
        require(travel > 1, 'Dock.Rest — перемещение корня не превышает 1 м')
        print(f'Dock.Rest — отклонение корня от старта до {travel:.3f} м')
    print(f'Удалён только {REMOVED}. Совпало мешей — {len(meshes)}, костей — {len(skin["joints"])}. '
          f'Проверено клипов — {len(new_clips)}.')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('base', type=Path)
    cli.add_argument('candidate', type=Path)
    args = cli.parse_args()
    check(args.base, args.candidate)
