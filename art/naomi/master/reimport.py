"""Импорт настоящего GLB в пустой файл и проверка структуры переносимых данных."""
import sys
import json
import struct
import hashlib
from pathlib import Path
import bpy
import numpy as np


def inspect(src,out):
    blob=src.read_bytes()
    magic,version,length,n,kind=struct.unpack_from('<4sIII4s',blob)
    assert (magic,version,length,kind)==(b'glTF',2,len(blob),b'JSON')
    root=json.loads(blob[20:20+n])
    assert len(root['skins'])==1 and all('uri' not in b for b in root['buffers'])
    assert not any(t in blob[:20+n] for t in (b'Eclipse.Shorts', b'Detail.', b'08 Anatomy', b'Relief', b'Fit.',b'Vulva',b'Areola'))
    def read(i):
        a=root['accessors'][i]
        view=root['bufferViews'][a['bufferView']]
        assert view['byteOffset']%4==0 and view['byteOffset']+view['byteLength']<=len(blob)-n-28
        dtype={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']]
        arr=np.frombuffer(blob,dtype=dtype,count=view['byteLength']//np.dtype(dtype).itemsize,offset=n+28+view['byteOffset'])
        assert np.isfinite(arr).all()
        return arr.reshape(a['count'],-1)
    mesh_nodes=[o for o in root['nodes'] if 'mesh' in o]
    assert sum(o['name']=='Skin.CrownToFeet' for o in mesh_nodes)==1
    joint_count=len(root['skins'][0]['joints'])
    morph_count=triangles=vertices=0
    groups={}
    alpha=set()
    weight_error=0.
    for o in mesh_nodes:
        assert o['skin']==0
        group=o['extras']['group']
        groups[group]=groups.get(group,0)+1
        mesh=root['meshes'][o['mesh']]
        for p in mesh['primitives']:
            indices=read(p['indices'])
            a=p['attributes']
            x=read(a['POSITION'])
            uv=read(a['TEXCOORD_0'])
            c=read(a['COLOR_0'])
            w=read(a['WEIGHTS_0'])
            j=read(a['JOINTS_0'])
            assert len(x)==len(uv)==len(c)==len(w)==len(j)
            assert indices.max()<len(x) and j.max()<joint_count and w.min()>=0
            assert np.max(abs(np.linalg.norm(read(a['NORMAL']),axis=1)-1))<1.e-5
            weight_error=max(weight_error,float(abs(w.sum(axis=1)-1).max()))
            assert weight_error<1.e-5
            material=root['materials'][p['material']]
            assert 'KHR_materials_unlit' in material['extensions']
            assert material['alphaMode']==('BLEND' if c[:,3].min()<65528 else 'OPAQUE')
            alpha.add(material['alphaMode'])
            vertices+=len(x)
            triangles+=indices.size//3
            for morph in p.get('targets',[]):
                assert len(read(morph['POSITION']))==len(x)
                morph_count+=1
    channels={}
    for clip in root['animations']:
        paths={}
        for channel in clip['channels']:
            s=clip['samplers'][channel['sampler']]
            t=read(s['input'])
            val=read(s['output'])
            name=channel['target']['path']
            assert len(t)==181 and np.allclose(t.ravel(),np.arange(181)/30)
            val=val.reshape(len(t),-1)
            assert np.allclose(val[0],val[-1],atol=.0001),(clip['name'],name,channel['target'])
            assert np.max(abs(val-val[0]))>1.e-7 or name in ('translation','rotation','scale')
            paths[name]=paths.get(name,0)+1
        channels[clip['name']]=paths
    assert set(channels)=={'QC.Body','QC.Face','QC.Hair','QC.Voice','QC.Snap','QC.Step','QC.Snap.Off','QC.Step.Off'}
    assert 'weights' in channels['QC.Step']
    assert 'weights' in channels['QC.Face'] and 'weights' in channels['QC.Voice']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.render.fps=30
    bpy.ops.import_scene.gltf(filepath=str(src),disable_bone_shape=True)
    arm,=[o for o in sc.objects if o.type=='ARMATURE']
    meshes=[o for o in sc.objects if o.type=='MESH']
    assert len(arm.data.bones)==joint_count and len(meshes)==len(mesh_nodes)
    assert all(any(m.type=='ARMATURE' and m.object==arm for m in o.modifiers) for o in meshes)
    morphs=sum(len(o.data.shape_keys.key_blocks)-1 for o in meshes if o.data.shape_keys)
    assert morphs==morph_count,(morphs,morph_count)
    actions={a.name:len(a.slots) for a in bpy.data.actions}
    assert set(actions)==set(channels)
    # Тест реального движения после импорта. Нулевой кадр glTF соответствует первому Blender.
    skin,=[o for o in meshes if o.data.name=='Skin.CrownToFeet']
    assert arm.animation_data.action.name=='QC.Body'
    def pose(f):
        sc.frame_set(f)
        m=skin.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        xyz=np.empty((len(m.vertices),3),'f')
        m.vertices.foreach_get('co',xyz.ravel())
        return xyz
    neutral=pose(0)
    reach=pose(60)
    seated=pose(150)
    assert np.max(abs(neutral-pose(180)))<1e-5
    motion=[round(float(np.linalg.norm(a-neutral,axis=1).max()),5) for a in (reach,seated)]
    assert min(motion)>.2
    stats=dict(sha256=hashlib.sha256(blob).hexdigest(),bytes=len(blob),vertices_with_uv_seams=vertices,
        triangles=triangles,meshes=len(meshes),by_group=groups,joints=joint_count,skins=1,
        max_weight_error=weight_error,morphs=morph_count,material_count=len(root['materials']),
        alpha=sorted(alpha),actions=actions,channels=channels,displacement_m=motion,private_layer=False)
    out.write_text(json.dumps(stats,indent=2)+'\n')
    print(stats)


if __name__=='__main__':
    inspect(*[Path(x).resolve() for x in sys.argv[sys.argv.index('--')+1:]])
