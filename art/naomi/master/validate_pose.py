"""Проверка запечённых действий интегрированного мастера. Результаты измерены в метрах."""
from pathlib import Path
import sys
import json
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from collections import Counter

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE/'rig')]
from stage import pose, SC, RIG, setup
from verify_rig import check_ik,check_weights
from verify import array,SKIN


def tree(o,dg):
    ob=o.evaluated_get(dg)
    m=ob.data
    p=array(m.vertices,'co',3)
    t=array(m.loop_triangles,'vertices',3,'i')
    assert np.isfinite(p).all() and len(p)==len(o.data.vertices),o.name
    return BVHTree.FromPolygons(p,t,all_triangles=True),p,t


def run(out,step,clip='Body',only=None):
    setup()
    assert len(bpy.data.actions)==8
    body=SC.objects[SKIN]
    report={'clip':clip,'ik':check_ik(RIG),'checks':{},'contacts':[]}
    parts=list(bpy.data.collections['10 Eclipse'].objects)
    meshes=[o for o in SC.objects if o.type=='MESH' and not o.name.startswith('Detail.')]
    stats=[check_weights(o,RIG) for o in meshes]
    for obj in meshes:
        assert sum(m.type=='ARMATURE' and m.object==RIG for m in obj.modifiers)==1,obj.name
    report['weights']=dict(objects=len(stats),maximum=max(t['influences'] for t in stats),
                           largest_normalization_error=max(t['error'] for t in stats))
    for o in meshes:
        if 'Ink' in o.modifiers:
            o.modifiers['Ink'].show_viewport=False
    # Измеряем площади петель по векторной площади относительно кадра покоя.
    def ring(name):
        idx=body.vertex_groups[name].index
        points=[v.index for v in body.data.vertices if any(g.group==idx for g in v.groups)]
        coords=np.array([body.data.vertices[i].co[:] for i in points])
        vectors=coords-coords.mean(axis=0)
        _,_,axis=np.linalg.svd(vectors,full_matrices=False)
        order=np.argsort(np.arctan2(vectors@axis[0],vectors@axis[1]))
        return np.array(points)[order]
    rings={key:ring(key) for key in ['Elbow.291.L','Elbow.291.R','Knee.L','Knee.R']}
    def area(p):
        a=p.astype(float)-p.mean(axis=0)
        return np.linalg.norm(np.cross(a,np.roll(a,1,axis=0)).sum(axis=0))/2
    for method in ([only] if only else ['DQ','LBS']):
        for o in [body]+parts:
            next(m for m in o.modifiers if m.type=='ARMATURE').use_deform_preserve_volume=method=='DQ'
        pose(clip,1)
        points={}
        values={k:[] for k in rings}
        floor=[]
        for f in sorted(set(range(1,182,step))|{1,31,61,91,121,151,181}):
            SC.frame_set(f)
            dg=bpy.context.evaluated_depsgraph_get()
            surface,p,tri=tree(body,dg)
            selfhits=sum(1 for i,j in surface.overlap(surface) if i<j and set(tri[i]).isdisjoint(tri[j]))
            hits={}
            for part in parts:
                cloth,v,_=tree(part,dg)
                n=len(surface.overlap(cloth))
                if n:
                    hits[part.name]=n
                if 'Platform' in part.name:
                    floor.append(float(v[:,2].min()))
            if hits or selfhits:
                report['contacts'].append(dict(frame=f,mode=method,skin=selfhits,parts=hits))
            for k,idx in rings.items():
                values[k].append(area(p[idx]))
            points[f]=float(p[:,2].min())
            if (f-1)%30==0:
                print(method,f,hits,selfhits,flush=True)
        report['checks'][method]=dict(frames=len(points),step=step,sole_range_m=[min(floor),max(floor)],
            loop_area_ratio={k:[round(min(v)/v[0],4),round(max(v)/v[0],4)] for k,v in values.items()})
    for name in (['Face','Voice','Hair'] if clip=='Body' and only!='LBS' else []):
        pose(name,1)
        observed=Counter()
        nonzero=[]
        for f in range(1,182,3):
            SC.frame_set(f)
            for obj in meshes:
                if obj.data.shape_keys:
                    for k in list(obj.data.shape_keys.key_blocks)[1:]:
                        if k.name=='Collar.Clearance':
                            assert k.value==1
                            continue
                        assert k.slider_min-.0001<=k.value<=k.slider_max+.0001,(name,f,obj.name,k.name,k.value)
                        if abs(k.value)>1.e-5:
                            observed[k.name]+=1
                            if f in (1,181):
                                nonzero.append(k.name)
        assert not nonzero,nonzero
        report['checks'][name]={'frames':61,'active_morph_names':sorted(observed)}
    out.write_text(json.dumps(report,indent=2)+'\n')
    print('Кадров с пересечениями',len(report['contacts']))


if __name__=='__main__':
    arg=sys.argv[sys.argv.index('--')+1:]
    run(Path(arg[0]),int(arg[1]) if len(arg)>1 else 5,*arg[2:])
