"""Проверяем локальную выдачу и упаковываем только пять утверждаемых эскизов."""
import base64
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import zipfile

HERE = Path(__file__).resolve().parent
MASTER = HERE.parent / 'master'
RC5 = '289c2976d9439abbc9791dd37e681bba2b38b018c50aa62ba1ec8a26c6d4f7e4'
SHEETS = ['01-Lilac', '02-Moonlight', '03-Vanilla', '04-Orbit', '05-Sakura']


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def glb(path):
    with path.open('rb') as f:
        magic, version, size, n, kind = struct.unpack('<4sIII4s', f.read(20))
        assert (magic, version, size, kind) == (b'glTF', 2, path.stat().st_size, b'JSON')
        doc = json.loads(f.read(n))
        assert f.read(8)[4:] == b'BIN\0'
        return doc, f.read()


def compare(src, output, count):
    base, ref = glb(src)
    doc, data = glb(output)
    assert len(doc['meshes']) == count
    assert doc['skins'] == base['skins'] and len(doc['skins']) == 1
    joints = doc['skins'][0]['joints']
    assert [doc['nodes'][i] for i in joints] == [base['nodes'][i] for i in joints]
    assert all('uri' not in x for x in doc['buffers'])
    assert not doc.get('images') and len(doc['animations']) == 11
    particles = [n for n in doc['nodes'] if 'mesh' in n]
    groups = {'face', 'base', 'hair', 'eclipse'}
    if count == 173:
        groups.update({'ears', 'clips', 'headphones'})
    assert {n['extras']['group'] for n in particles} == groups
    assert sum(n['name'] == 'Skin.CrownToFeet' for n in particles) == 1
    assert {n['name'] for n in base['nodes'] if 'mesh' in n} <= {n['name'] for n in particles}
    # До первого ключа анимации сериализуются матрицы, сетки и морфы RC5.
    def boundary(model):
        accessor = model['animations'][0]['samplers'][0]['input']
        return model['bufferViews'][model['accessors'][accessor]['bufferView']]['byteOffset']
    n = boundary(base)
    assert n == boundary(doc) and data[:n] == ref[:n], 'Изменилась основа RC5'
    return {a['name']: doc['accessors'][a['samplers'][0]['input']]['count'] for a in doc['animations']}


def package(folder, report):
    assert digest(MASTER / 'checkpoints/RC5/Naomi_Master.blend') == RC5
    source = json.loads((MASTER/'manifest.json').read_text())['master']['sha256']
    assert digest(MASTER/'Naomi_Master.blend') == source
    identity = json.loads(report.read_text())
    blend = folder / 'Naomi-Workshop.blend'
    assert identity['sha256'] == digest(blend) and identity['content_match']
    assert identity['equal_coordinates'] == 60345 and identity['head_equal']
    assert identity['bones'] == 92 and identity['armatures'] == 1
    portable, studio = folder / 'Naomi-Actions.glb', folder / 'Studio.glb'
    actions = compare(MASTER / 'Naomi.glb', portable, 152)
    assert compare(MASTER / 'Naomi.glb', studio, 173) == actions
    assert sum(actions.values()) == 2141 and set(actions) <= set(identity['actions'])
    html = folder / 'Naomi-Studio.html'
    assert base64.b64encode(studio.read_bytes()) in html.read_bytes()
    movie = folder / 'Naomi-Motion.mp4'
    probe = subprocess.check_output(['ffprobe', '-v', 'error', '-show_streams', '-of', 'json', str(movie)])
    stream, = json.loads(probe)['streams']
    assert stream['codec_name'] == 'h264' and stream['avg_frame_rate'] == '24/1'
    assert int(stream['nb_frames']) == (sum(actions.values()) - len(actions)) * 24 // 30
    sheets = [HERE / 'concepts' / (name + '.png') for name in SHEETS]
    archive = folder / 'Naomi-Home-01-05.zip'
    with zipfile.ZipFile(archive, 'w') as z:
        for sheet in sheets:
            assert struct.unpack('>II', sheet.read_bytes()[16:24]) == (1536, 1024)
            z.write(sheet, sheet.name)
    with zipfile.ZipFile(archive) as z:
        assert z.namelist() == [p.name for p in sheets] and z.testzip() is None
    out = {'source_rc51': source, 'release': 'studio-preview-02', 'home': 'awaiting-selection',
           'blender': '5.3.1', 'runtime': 'WebGL 2', 'fps_actions': 30,
           'frames_including_loop_endpoint': actions, 'fps_video': 24,
           'body_vertices_equal': identity['equal_coordinates'], 'head_equal': identity['head_equal'],
           'bones_blend': 92, 'bones_glb': 84, 'private': [blend.name],
           'sha256': {p.name: digest(p) for p in [blend, portable, studio, html, movie, archive, *sheets]}}
    (folder / 'manifest.json').write_text(json.dumps(out, indent=2) + '\n')
    print('Проверены 5 листов, 11 клипов, сцена Blender, 2 GLB, WebGL и видео.')


if __name__ == '__main__':
    package(*map(Path, sys.argv[1:]))
