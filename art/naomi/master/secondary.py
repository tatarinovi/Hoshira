"""Независимая от ракурса проверка пар Actions и контактов в сохранённом мастере."""
import json
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from stage import RIG, SC, setup, pose, accessories


def primary(action):
    bag=action.layers[0].strips[0].channelbags[0]
    return {(c.data_path,c.array_index):[tuple(p.co) for p in c.keyframe_points]
            for c in bag.fcurves if '"Hair.' not in c.data_path and '"Skirt.' not in c.data_path}


def points(obj,graph):
    mesh=obj.evaluated_get(graph).data
    xyz=np.empty((len(mesh.vertices),3),'f')
    mesh.vertices.foreach_get('co',xyz.ravel())
    return xyz


def run(output,name,gear):
    setup()
    report={'action':name,'headphones':gear,'mode':'LBS','contacts':[]}
    pair=[name+'.Off',name]
    curves=[primary(bpy.data.actions['QC.'+k]) for k in pair]
    assert curves[0]==curves[1] and curves[0]
    report['identical_primary_curves']=len(curves[0])
    hair=list(bpy.data.collections['03 Hair'].objects)
    cups=list(bpy.data.collections['12 Headphones'].objects)
    cat=list(bpy.data.collections['04 Cat ears'].objects)
    skirt=[o for o in bpy.data.collections['10 Eclipse'].objects if o.name.startswith('Eclipse.Skirt.')]
    targets=[SC.objects[k] for k in ('Skin.CrownToFeet','Eclipse.Turtleneck','Eclipse.Armhole')]
    if gear:
        accessories('12 Headphones','04 Cat ears')
    for obj in SC.objects:
        if obj.type=='MESH':
            for m in obj.modifiers:
                if m.type=='ARMATURE':
                    m.use_deform_preserve_volume=False
                if m.name=='Ink':
                    m.show_viewport=False
    # Раз в шесть кадров и на ключевых фазах проверяем пересечения треугольников.
    frames=set(range(1,182,6))|{16,22,23,51,60,61,64,65,76,86,88,102,116,118,138,161,174}
    measured=[o for o in hair if o.name in ('Hair.Cascade.Long','Hair.Cascade.Middle','Hair.Cascade.Inner',
               'Hair.Fringe.Wisp','Hair.Temple.Left','Hair.Temple.Right','Hair.Fall.Center','Hair.Nape.Center')]
    measured+=skirt
    previous={}
    differences={o.name:[] for o in measured}
    for clip in pair:
        pose(clip,1)
        for f in range(1,182):
            SC.frame_set(f)
            dg=bpy.context.evaluated_depsgraph_get()
            for obj in measured:
                coords=points(obj,dg)
                if clip!=name:
                    previous[obj.name,f]=coords
                else:
                    distance=np.linalg.norm(coords-previous.pop((obj.name,f)),axis=1)
                    differences[obj.name].append(float(distance.max()*1000))
            if f not in frames:
                continue
            volumes=[(t,BVHTree.FromObject(t,dg)) for t in targets+(cups if gear else [])]
            for obj in hair+(cat if gear else []):
                tree=BVHTree.FromObject(obj,dg)
                for part,bvh in volumes:
                    if (hits:=tree.overlap(bvh)):
                        report['contacts'].append([clip,f,obj.name,part.name,len(hits)])
        print(clip,len(report['contacts']),flush=True)
    values=np.asarray([differences[o.name] for o in skirt]).max(axis=0)
    differences['Skirt']=values
    report['contact_frames_each']=sorted(frames)
    report['differences_mm']={}
    for key,values in differences.items():
        assert max(values[0],values[-1])<.001
        report['differences_mm'][key]=dict(peak=round(max(values),3),frame=int(np.argmax(values))+1,
            at={str(i):round(values[i-1],3) for i in (16,23,51,61,64,76,86,88,118,138,161,181)})
    output.write_text(json.dumps(report,indent=2)+'\n')
    print(report['contacts'][:6],report['differences_mm']['Skirt'])


if __name__=='__main__':
    dest,name,gear=sys.argv[sys.argv.index('--')+1:]
    run(Path(dest),name,gear=='on')
