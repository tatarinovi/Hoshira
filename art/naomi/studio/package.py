"""Проверка выдачи студии и запись манифеста без перепаковки эскизов."""
import ast
import base64
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parent
MASTER = HERE.parent / 'master'
OUTFITS = ('Nova', 'Lunaria', 'Afterglow')
BASE = {'base', 'face', 'hair', 'eclipse'}
EXTRAS = {'ears', 'clips', 'headphones'}
PORTABLE = 'Naomi-Actions.glb'
MESHES = {PORTABLE: 153, 'Studio.glb': 164, 'Wardrobe.glb': 231}
BODY = 'Skin.CrownToFeet'
PNG = b'\x89PNG\r\n\x1a\n'


def lengths():
    # Обычному Python для чтения списка действий не нужен bpy.
    tree = ast.parse((HERE/'motion/library.py').read_text())
    assignment, = [n for n in tree.body if isinstance(n, ast.Assign)
                   and any(getattr(t, 'id', None) == 'LENGTHS' for t in n.targets)]
    clips = ast.literal_eval(assignment.value)
    assert clips and all(isinstance(n, int) and n > 0 for n in clips.values())
    return clips


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


class Glb:
    """Экспортёр Наоми хранит каждый массив в отдельном непрерывном bufferView."""
    def __init__(self, path):
        with path.open('rb') as f:
            magic, version, size, n, kind = struct.unpack('<4sIII4s', f.read(20))
            assert (magic, version, size, kind) == (b'glTF', 2, path.stat().st_size, b'JSON'), path
            self.doc = json.loads(f.read(n))
            size, kind = struct.unpack('<I4s', f.read(8))
            self.data = memoryview(f.read())
            assert kind == b'BIN\0' and len(self.data) == size
            assert self.doc['buffers'] == [{'byteLength': size}]
        self.nodes = self.doc['nodes']
        self.parts = {node['name']: node for node in self.nodes if 'mesh' in node}
        self.skin, = self.doc['skins']

    def view(self, index):
        v = self.doc['bufferViews'][index]
        start = v.get('byteOffset', 0)
        end = start+v['byteLength']
        assert v['buffer'] == 0 and 'byteStride' not in v and 0 <= start < end <= len(self.data)
        return self.data[start:end]

    def array(self, index):
        a = self.doc['accessors'][index]
        assert not a.get('byteOffset') and 'sparse' not in a
        return self.view(a['bufferView'])

    def primitive(self, node):
        mesh = self.doc['meshes'][node['mesh']]
        assert node['name'] == mesh['name'] and node['skin'] == 0
        primitive, = mesh['primitives']
        return primitive


def body_weights(model, master):
    """Допускаем только перенос веса с дальней ноги на ближнюю из motion/thigh.py."""
    def vertices(glb):
        attrs = glb.primitive(glb.parts[BODY])['attributes']
        return zip(struct.iter_unpack('<4H', glb.array(attrs['JOINTS_0'])),
                   struct.iter_unpack('<4f', glb.array(attrs['WEIGHTS_0'])), strict=True)

    joints = [model.nodes[i]['name'] for i in model.skin['joints']]
    left, right = (joints.index('UpperLeg.'+s) for s in 'LR')
    attrs = model.primitive(model.parts[BODY])['attributes']
    positions = struct.iter_unpack('<3f', model.array(attrs['POSITION']))
    for (x, height, _), old, new in zip(positions, vertices(master), vertices(model), strict=True):
        if old == new:
            continue
        assert abs(x) < .052 and height < -.6762
        before, after = (dict(zip(ids, weights)) for ids, weights in (old, new))
        near, far = (left, right) if x > 0 else (right, left)
        assert after[near] >= before[near] and after.get(far, 0) <= before[far]
        for joint in (before.keys() | after.keys()) - {near, far}:
            assert abs(after.get(joint, 0)-before.get(joint, 0)) < 1e-6
    return {k: hashlib.sha256(model.array(attrs[k])).hexdigest() for k in ('JOINTS_0', 'WEIGHTS_0')}


def geometry(model, master):
    assert model.skin == master.skin and len(model.skin['joints']) == 84
    assert [model.nodes[i] for i in model.skin['joints']] == [master.nodes[i] for i in master.skin['joints']]
    bind = model.skin['inverseBindMatrices']
    assert model.array(bind) == master.array(bind)
    assert set(master.parts) | {'Basics.Briefs'} <= set(model.parts)
    assert BODY in model.parts and 'Eclipse.Shorts' not in model.parts
    assert not any(name.startswith(('Fit.', 'Detail.')) for name in model.parts)
    prefixes = {'basic': 'Basics', 'ears': 'Cat', 'clips': 'Clip', 'headphones': 'Headphones',
                **{label.lower(): label for label in OUTFITS}}
    for name, node in model.parts.items():
        p = model.primitive(node)
        attrs = p['attributes']
        n = model.doc['accessors'][attrs['POSITION']]['count']
        for key, component, size in [('JOINTS_0', 5123, 8), ('WEIGHTS_0', 5126, 16)]:
            a = model.doc['accessors'][attrs[key]]
            assert (a['componentType'], a['type'], a['count']) == (component, 'VEC4', n), name
            assert len(model.array(attrs[key])) == n*size and n > 0
        assert all(max(ids) < 84 for ids in struct.iter_unpack('<4H', model.array(attrs['JOINTS_0']))), name
        for weights in struct.iter_unpack('<4f', model.array(attrs['WEIGHTS_0'])):
            assert min(weights) >= 0 and abs(sum(weights)-1) < 1e-5, name
        if name in master.parts:
            ref = master.primitive(master.parts[name])
            assert model.array(p['indices']) == master.array(ref['indices']), name
            assert node['extras']['group'] == master.parts[name]['extras']['group']
            # На копии меняются веса бёдер и пигмент подкладки. Координаты, UV
            # и топология всех исходных мешей должны совпадать с мастером.
            for key, index in ref['attributes'].items():
                if name == BODY and key in ('JOINTS_0', 'WEIGHTS_0'):
                    continue
                if name == 'Eclipse.Skirt.Lining' and key == 'COLOR_0':
                    continue
                assert model.array(attrs[key]) == master.array(index), (name, key)
        elif name != 'Basics.Briefs':
            group = node['extras']['group']
            assert group in prefixes and name.startswith(prefixes[group]+'.'), name
    return body_weights(model, master)


def animations(model, expected):
    clips = model.doc['animations']
    names = {a['name'] for a in clips}
    assert len(clips) == len(expected) and names == expected.keys(), names ^ expected.keys()
    accessors = model.doc['accessors']
    for clip in clips:
        name = clip['name']
        count = expected[name]+1
        time, = {s['input'] for s in clip['samplers']}
        assert accessors[time]['count'] == count and accessors[time]['type'] == 'SCALAR'
        times = struct.unpack(f'<{count}f', model.array(time))
        assert all(abs(t-i/30) < 1e-6 for i, t in enumerate(times)), name
        paths = set()
        for channel in clip['channels']:
            target = channel['target']
            paths.add(target['path'])
            sampler = clip['samplers'][channel['sampler']]
            keys = accessors[sampler['output']]
            width = 1
            if target['path'] == 'weights':
                width = len(model.primitive(model.nodes[target['node']])['targets'])
            else:
                assert target['node'] in model.skin['joints']
            assert keys['count'] == count*width and sampler['interpolation'] == 'LINEAR', name
        assert {'rotation', 'weights'} <= paths, name


def validate_glb(path, clips):
    model = Glb(path)
    size = MESHES[path.name]
    wardrobe = path.name == 'Wardrobe.glb'
    groups = BASE.copy()
    if path.name == PORTABLE:
        clips = {k: v for k, v in clips.items() if not k.startswith('Headset.')}
    else:
        groups.update(EXTRAS)
    if wardrobe:
        groups.update(n.lower() for n in OUTFITS)
        groups.add('basic')
        assert [n for n,v in model.parts.items() if v['extras']['group']=='basic'] == ['Basics.Top']
    assert len(model.parts) == len(model.doc['meshes']) == size
    assert sorted(n['mesh'] for n in model.nodes if 'mesh' in n) == list(range(size))
    assert len(model.nodes) == size+84
    assert {n['extras']['group'] for n in model.parts.values()} == groups
    assert model.parts['Basics.Briefs']['extras']['group'] == 'base'
    # Не оставляем ни лишних узлов, ни приватных сеток вне основной сцены.
    scene, = model.doc['scenes']
    visible = {i for i, n in enumerate(model.nodes) if 'mesh' in n
               and (not wardrobe or n['extras']['group'] in BASE)}
    assert len(visible) == (153 if wardrobe else size)
    assert set(scene['nodes']) == visible | {model.skin['skeleton']}
    images = model.doc.get('images', [])
    assert len(images) == (2 if wardrobe else 0)
    for image, label in zip(images, ('Color', 'Normal')):
        assert image['name'] == 'Afterglow.Knit.'+label
        assert image['mimeType'] == 'image/png' and 'uri' not in image
        assert model.view(image['bufferView'])[:8] == PNG
    weights = geometry(model, Glb(MASTER/'Naomi.glb'))
    animations(model, clips)
    print(path.name, size, 'мешей, клипов', len(clips), flush=True)
    return weights


def verify_blend(blend, report, clips, outfits):
    identity = json.loads(report.read_text())
    assert identity['file'] == blend.name and identity['sha256'] == digest(blend), report
    assert identity['content_match'] and identity['head_equal'] and not identity['base_mesh_deltas']
    assert identity['vertices'] == identity['equal_coordinates'] == 60345
    assert identity['bones'] == 92 and identity['armatures'] == 1
    assert {a for a in identity['actions'] if not a.startswith('QC.')} == clips.keys(), report
    groups = identity['groups']
    assert groups['16 Basics'] == 1
    for number, name in enumerate(OUTFITS, 13):
        assert (groups.get(f'{number} {name}', 0) > 0) == (name in outfits), report
    return identity


def video(path, frames):
    info = subprocess.check_output(['ffprobe', '-v', 'error', '-show_streams', '-of', 'json', str(path)])
    stream, = json.loads(info)['streams']
    assert stream['codec_name'] == 'h264' and stream['avg_frame_rate'] == '30/1', path
    assert int(stream['nb_frames']) == frames, (path, stream['nb_frames'], frames)


def picture(path, dimensions):
    with path.open('rb') as f:
        header = f.read(24)
    assert header[:8] == PNG and struct.unpack('>II', header[16:24]) == dimensions, path


def package(folder):
    clips = lengths()
    baseline = json.loads((MASTER/'manifest.json').read_text())
    source = baseline['master']['sha256']
    assert digest(MASTER/'Naomi_Master.blend') == source
    assert digest(MASTER/'checkpoints/RC5/Naomi_Master.blend') == baseline['baseline']['rc5']
    files = []
    private = []
    for stem in ('Naomi-Workshop', 'Naomi-Wardrobe', *OUTFITS):
        variant = stem in OUTFITS
        directory = folder/stem if variant else folder
        blend = directory/(stem+'.blend')
        report = directory/('identity.json' if variant else stem+'.json')
        outfits = [stem] if variant else OUTFITS if stem == 'Naomi-Wardrobe' else []
        identity = verify_blend(blend, report, clips, outfits)
        files.extend([blend, report])
        private.append(blend.relative_to(folder).as_posix())
    weights = [validate_glb(folder/name, clips) for name in MESHES]
    assert all(w == weights[0] for w in weights), 'Весовые карты тела не совпадают'
    files.extend(folder/name for name in MESHES)
    studio = folder/'Naomi-Studio.html'
    assert base64.b64encode((folder/'Wardrobe.glb').read_bytes()) in studio.read_bytes()
    files.append(studio)
    # Последний ключ остаётся в Action. На видео выводим один кадр за интервал.
    movies = {'Naomi-Motion.mp4': sum(clips.values())}
    movies.update({f'{item}/{item}.mp4': clips['Dock.Rest'] for item in OUTFITS})
    for filename, frames in movies.items():
        video(folder/filename, frames)
        files.append(folder/filename)
    pictures = {'lineup.png': (1872, 1144)}
    for item in OUTFITS:
        pictures[f'{item}/reference.png'] = (1536, 1024)
        pictures[f'{item}/comparison.png'] = (1920, 2064)
        for angle in (0, 45, 90, 180):
            pictures[f'{item}/view-{angle:03d}.png'] = (780, 1300)
    for filename, dimensions in pictures.items():
        picture(folder/filename, dimensions)
        files.append(folder/filename)
    index = folder/'index.html'
    page = index.read_text()
    for href in [studio.name, *private[1:], *pictures, *list(movies)[1:]]:
        assert f'href="{href}"' in page, href
    files.append(index)
    out = {'source_rc51': source, 'runtime': 'WebGL 2', 'fps_actions': 30, 'fps_video': 30,
           'frames_including_loop_endpoint': {k: v+1 for k, v in clips.items()},
           'video_frames': movies, 'meshes': MESHES, 'outfits': ['Eclipse', *OUTFITS, 'Basic'],
           'portable_actions': [name for name in clips if not name.startswith('Headset.')],
           'body_vertices_equal': identity['equal_coordinates'], 'head_equal': identity['head_equal'],
           'bones_blend': 92, 'bones_glb': 84, 'private': private,
           'sha256': {p.relative_to(folder).as_posix(): digest(p) for p in files}}
    (folder/'manifest.json').write_text(json.dumps(out, indent=2)+'\n')
    print('Проверено файлов', len(files), 'клипов', len(clips), 'кадров основного видео', sum(clips.values()))


if __name__ == '__main__':
    package(Path(sys.argv[1]))
