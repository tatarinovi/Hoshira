"""Аудит оригинальной основы и нейтрали новой мастер-сцены в отдельном процессе."""
import hashlib
import json
from pathlib import Path
import sys
import bpy
import numpy as np
from collections import Counter

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
sys.path.insert(0,str(ROOT/'scripts'))
from body_audit import channels, array, SKIN, HEAD, HEAD_Z, EXPECTED
from layer_invariants import node_graph, DIGEST, BASE


def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def ref(file,expected):
    assert sha(file)==expected,file
    with bpy.data.libraries.load(str(file),link=True) as (src,dst):
        dst.scenes=src.scenes
    return dst.scenes[0]


def content(obj):
    mesh=obj.data
    parts=dict(channels(obj))
    parts['edges']=array(mesh.edges,'vertices',2,'i')
    parts['loop_edges']=array(mesh.loops,'edge_index',1,'i')
    for key,prop in [('seams','use_seam'),('sharp','use_edge_sharp')]:
        parts[key]=array(mesh.edges,prop,1,'?')
    parts['polygon_material_index']=array(mesh.polygons,'material_index',1,'i')
    parts['smooth']=array(mesh.polygons,'use_smooth',1,'?')
    parts['light_response']=array(mesh.attributes['LightResponse'].data,'value',1)
    for k,v in parts.items():
        yield k,hashlib.sha256(v.tobytes()).hexdigest()
    yield 'materials',[(m.name,tuple(m.diffuse_color),node_graph(m.node_tree)) if m else None for m in mesh.materials]


def check(output):
    sc=bpy.context.scene
    src=Path(bpy.data.filepath)
    skin=sc.objects[SKIN]
    dp=bpy.context.evaluated_depsgraph_get()
    actual=skin.evaluated_get(dp).data
    neutral=array(actual.vertices,'co',3)[:60345]
    raw=array(skin.data.vertices,'co',3)
    rest_error=float(np.linalg.norm(neutral-raw,axis=1).max()*1000)
    assert len(raw)==60345
    assert not bpy.data.libraries
    body=ref(BASE,DIGEST)
    template=body.objects[SKIN]
    original=array(template.data.vertices,'co',3)
    diff=np.linalg.norm(original-raw,axis=1)
    a,b=dict(content(template)),dict(content(skin))
    mismatch=[k for k in a if a[k]!=b[k]]
    assert skin.matrix_world==template.matrix_world
    keys=skin.data.shape_keys
    if keys:
        assert np.array_equal(array(keys.reference_key.data,'co',3),raw)
    header=ref(ROOT/'checkpoints/06/master.blend',EXPECTED)
    points=lambda o:Counter(tuple(v.co) for v in o.data.vertices if v.co.z>HEAD_Z)
    approved=points(header.objects[HEAD])
    current=points(skin)
    base_meshes=[]
    for old in body.objects:
        if old.type!='MESH' or old.name==SKIN:
            continue
        new=sc.objects[old.name]
        if not all(np.array_equal(val,dict(channels(new)).get(k)) for k,val in channels(old)):
            base_meshes.append(old.name)
    tufts=[n for n in base_meshes if n.startswith('Cat.Tuft.')]
    if tufts:
        assert set(tufts)=={f'Cat.Tuft.{i:02}.{s}' for i in range(1,8) for s in 'LR'}
        for name in tufts:
            before,after=body.objects[name],sc.objects[name]
            a0,a1=(array(ob.data.vertices,'co',3) for ob in (before,after))
            assert np.array_equal(a0[-2:],a1[-2:])
            assert np.max(np.linalg.norm(a1[:,::2]-a0[:,::2],axis=1))<.0012
            assert np.array_equal(array(before.data.loops,'vertex_index',1,'i'),array(after.data.loops,'vertex_index',1,'i'))
        base_meshes=[n for n in base_meshes if n not in tufts]
    rig=sc.objects.get('NaomiRig')
    report=dict(file=src.name,sha256=sha(src),body02=DIGEST,head06=EXPECTED,
                vertices=len(raw),equal_coordinates=int(np.count_nonzero(diff==0)),
                max_change_mm=float(diff.max()*1000),edges=len(skin.data.edges),
                faces=len(skin.data.polygons),uv_loops=len(skin.data.loops),
                head_vertices=sum(approved.values()),head_equal=approved==current,
                content_match=not mismatch,mismatch=mismatch,channel_checks=b,updated_tufts=tufts,base_mesh_deltas=base_meshes,
                evaluated_rest_error_mm=rest_error)
    if rig:
        assert 'Eclipse.Shorts' not in sc.objects and 'Eclipse.Skirt.Lining' in sc.objects
        assert [o.name for o in sc.objects if o.type=='ARMATURE']==['NaomiRig']
        assert len([o for o in sc.objects if o.type=='MESH' and len(o.data.vertices)==60345])==1
        assert not any(o.name.startswith('Probe.') for o in sc.objects)
        assert sc.view_layers['ViewLayer'].layer_collection.children['08 Anatomy detail'].exclude
        assert not sc.view_layers['Anatomy • Study'].layer_collection.children['08 Anatomy detail'].exclude
        report.update(armatures=1,bones=len(rig.data.bones),actions=[a.name for a in bpy.data.actions],
                      groups={c.name:len(c.all_objects) for c in sc.collection.children})
        assert not rig.animation_data or rig.animation_data.action is None
    output.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print('Тело',report['equal_coordinates'],mismatch,rest_error,'Голова',report['head_vertices'],report['head_equal'],base_meshes)
    assert not base_meshes,base_meshes
    assert not mismatch and np.array_equal(raw,original) and approved==current and rest_error<.001


if __name__=='__main__':
    check(Path(sys.argv[sys.argv.index('--')+1]))
