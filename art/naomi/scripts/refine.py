"""Проход 02 в открытом checkpoint 01 с проверкой исходных сеток и камер."""
from pathlib import Path
import hashlib
import json
import sys

import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
import refine_skin
import refine_eyes
import refine_ears
import refine_hair
import refine_ink
import finish

ORIGINAL='37700299fd777f9d20b22a68644a0c251977d6287c2fc069a752e3780eb56f6a'


def array(items,prop,cols,dtype='f'):
    values=np.empty((len(items),cols),dtype)
    items.foreach_get(prop,values.ravel())
    return values


def snapshot():
    result={}
    for ob in bpy.context.scene.objects:
        if ob.type=='CAMERA':
            result[ob.name]=(*ob.location,*ob.rotation_euler,ob.data.ortho_scale,ob['angle'])
        if ob.type!='MESH':
            continue
        d=ob.data
        signature=hashlib.sha256()
        for a in (array(d.loops,'vertex_index',1,'i'),array(d.polygons,'loop_start',1,'i'),
                  array(d.uv_layers['Atelier'].data,'uv',2)):
            signature.update(a.tobytes())
        result[ob.name]=(signature.hexdigest(),array(d.vertices,'co',3))
    return result


def run():
    target=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    source=Path(bpy.data.filepath).resolve()
    if source==target or target.exists():
        raise ValueError('Нужен новый путь для портрета')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=ORIGINAL:
        raise ValueError('Выберите оригинал checkpoints/01/master.blend')
    start=snapshot()
    refine_skin.apply()
    refine_eyes.apply()
    refine_eyes.orbits()
    refine_ears.apply()
    refine_hair.apply()
    refine_ink.apply()
    finish.fringe(refresh=True)
    bpy.context.view_layer.update()
    end=snapshot()
    assert start.keys()==end.keys()
    report={'checkpoint':ORIGINAL,'cameras':{},'meshes':{}}
    for key,before in start.items():
        after=end[key]
        if len(before)!=2:
            assert before==after,key
            report['cameras'][key]=before
            continue
        assert before[0]==after[0],key
        p,q=before[1]*1000,after[1]*1000
        d=np.linalg.norm(q-p,axis=1)
        if key.startswith('Cat.'):
            assert not np.any(d),key
        report['meshes'][key]={'topology_uv':after[0],'vertices':len(q),
            'moved_0.01mm':int((d>.01).sum()),'max_mm':round(float(d.max()),3)}
        if key=='Skin.CrownToShoulders':
            # Индексы тех же петель до и после, X вправо, −Y вперёд, Z вверх.
            report['landmarks_mm']={name:[p[i].astype(float).round(2).tolist(),q[i].astype(float).round(2).tolist()] for name,i in
                [('cheek',54*192+116),('chin',84*192+96),('neck',105*192+110),
                 ('clavicle',122*192+108),('deltoid',131*192+123)]}
    report['crown_mm']=[round(float(max(pts[1][:,2].max() for k,pts in snap.items()
        if k.startswith('Hair.'))*1000),2) for snap in (start,end)]
    (target.parent/'review'/'changes.json').write_text(json.dumps(report,indent=2)+'\n')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(target),compress=True)


if __name__=='__main__':
    run()
