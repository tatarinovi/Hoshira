"""Локальная правка мастера 03. Допустимы только чёлка, затылок и глубина нижней губы."""
import hashlib
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from refine import snapshot, array
from refine_skin import step
import finish

BASE = '6878f9e3405b92f5390f0bb50e46c6cdfc8242c3238ba6f45dfbb807fcc982af'
SKIN = 'Skin.CrownToShoulders'
MOUTH = ('Accent.Smile', 'Accent.Vermilion', 'Accent.LipLight')
FRINGE = ('Hair.Fringe.', 'Hair.Silk.Fringe.', 'Hair.Flyaway.Fringe')
BACK = tuple('Hair.' + layer + zone + '.' for layer in ('', 'Silk.')
             for zone in ('Crown', 'Fall', 'Nape'))


def lip_mask(p):
    x,y,z = p.T
    return (abs(x)<.016) & (y<-.060) & (z<-.059) & (z>-.089)


def lower_lip():
    skin = bpy.data.objects[SKIN].data
    original = array(skin.vertices, 'co', 3)
    v = original.copy().reshape(-1,192,3)
    # Узкая зона от смыкания губ до передней касательной подбородка.
    # Глубины по центру взяты в мм, для каждой петли применён свой вес.
    depth = [82.42,80.91,79.74,78.89,78.24,77.53,76.54,75.31,
             74.02,72.91,72.04,71.43,70.99,70.58]
    assert v.shape==(142,192,3)
    for i,y in enumerate(depth,63):
        row = v[i]
        dx = abs(row[:,0].astype(float))*1000
        weight = step(16,1,dx)*lip_mask(row)
        delta = -.001*y - float(row[96,1])
        row[:,1] += weight*delta
    skin.vertices.foreach_set('co',v.ravel())
    skin.update()
    # Переместить имеющиеся цветовые штрихи на ту же величину по Y,
    # сохранив линию улыбки и все исходные отступы от поверхности.
    faces = [f.vertices[:] for f in skin.polygons]
    trees = [BVHTree.FromPolygons((a*1000).tolist(),faces)
             for a in (original,v.reshape(-1,3))]
    for name in MOUTH:
        mesh = bpy.data.objects[name].data
        for pt in mesh.vertices:
            x,_,z = pt.co*1000
            if abs(x)>=16 or z>=-59:
                continue
            y0,y1 = (tree.ray_cast((x,-160,z),(0,1,0))[0].y for tree in trees)
            pt.co.y += .001*(y1-y0)
        mesh.update()


def paint():
    return {o.name:hashlib.sha256(array(o.data.color_attributes['Pigment'].data,
                                         'color',4).tobytes()).hexdigest()
            for o in bpy.context.scene.objects if o.type=='MESH'}


def verify(start,end,colors):
    report={'checkpoint':BASE,'cameras':{},'meshes':{},'protected':[]}
    assert start.keys()==end.keys()
    new_colors = paint()
    for name,before in start.items():
        after=end[name]
        if len(before)!=2:
            assert before==after,name
            report['cameras'][name]=before
            continue
        p,q=before[1],after[1]
        assert before[0]==after[0] and p.shape==q.shape,name
        if not name.startswith(BACK):
            assert colors[name]==new_colors[name],name
            assert np.array_equal(p[:,[0,2]],q[:,[0,2]]),name
            if name==SKIN or name in MOUTH:
                assert np.array_equal(p[~lip_mask(p)],q[~lip_mask(p)]),name
                assert np.max(abs(q[:,1]-p[:,1])) < .001,name
            elif not name.startswith(FRINGE):
                assert np.array_equal(p,q),name
                report['protected'].append(name)
        d=np.linalg.norm(p-q,axis=1)*1000
        report['meshes'][name]=dict(topology_uv=before[0],vertices=len(d),
                              moved=int(np.count_nonzero(d)),max_mm=round(float(d.max()),4))
    assert len(report['cameras'])==9 and len(report['meshes'])==120
    for section,pfx in (('forehead',FRINGE),('nape',BACK)):
        report[section+'_bounds_mm']=[]
        for frame in (start,end):
            points=np.vstack([item[1] for key,item in frame.items() if key.startswith(pfx)])*1000
            report[section+'_bounds_mm'].append(np.stack([points.min(0),points.max(0)]).astype(float).round(3).tolist())
    return report


def run():
    output=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    source=Path(bpy.data.filepath).resolve()
    if output.exists() or output==source:
        raise ValueError('Укажите новый файл для результата')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=BASE:
        raise ValueError('Откройте исходный мастер из checkpoints/03')
    initial,colors=snapshot(),paint()
    lower_lip()
    import detail_fringe
    import detail_nape
    detail_fringe.apply()
    detail_nape.apply()
    finish.fringe(refresh=True)
    bpy.context.view_layer.update()
    report=verify(initial,snapshot(),colors)
    (output.parent/'review').mkdir(parents=True,exist_ok=True)
    (output.parent/'review'/'changes.json').write_text(json.dumps(report,indent=2)+'\n')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(output),compress=True)


if __name__=='__main__':
    run()
