"""Сравнить не затронутые правкой каналы мастер-сцен через Blender CLI."""
from pathlib import Path
from math import degrees
import bpy
import hashlib
import json
import sys
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE/'hair')]
import springs
from stage import RIG,SC,MAIN,accessories,pose,setup
from refit import RC3


def curves(action):
    bag=action.layers[0].strips[0].channelbags[0]
    return {(c.data_path,c.array_index):[(tuple(k.co),k.interpolation) for k in c.keyframe_points] for c in bag.fcurves}


def check(out):
    setup()
    source=HERE/'checkpoints/RC3.blend'
    assert hashlib.sha256(source.read_bytes()).hexdigest()==RC3
    actions={a.name:a for a in bpy.data.actions}
    rig={b.name:(b.parent.name if b.parent else '',b.matrix_local.copy()) for b in RIG.data.bones}
    with bpy.data.libraries.load(str(source),link=True) as (src,dst):
        dst.actions=src.actions
        dst.objects=['NaomiRig']
    assert {a.name for a in dst.actions}==set(actions)
    assert rig=={b.name:(b.parent.name if b.parent else '',b.matrix_local) for b in dst.objects[0].data.bones}
    data={'rig_bones_unchanged':len(rig),'clips':{}}
    for old in dst.actions:
        current=actions[old.name]
        before,after=curves(old),curves(current)
        changed={key for key in set(before)|set(after) if before.get(key)!=after.get(key)}
        assert all(path.startswith('pose.bones["Hair.') for path,_ in changed)
        if old.name in ('QC.Voice','QC.Face'):
            assert not changed
            data['clips'][old.name]={'unchanged':True}
            continue
        springs.bake(RIG,current)
        assert curves(current)==after
        stats={name:[] for name in rig if name.startswith('Hair.')}
        pose(old.name.split('.')[1],1)
        for f in range(1,182):
            SC.frame_set(f)
            for name in stats:
                stats[name].append(degrees(RIG.pose.bones[name].rotation_quaternion.angle))
        assert all(max(v)>.01 and v[0]==v[-1]==0 for v in stats.values())
        data['clips'][old.name]=dict(modified_rotation_curves=len(changed),repeatable=True,
            peak_angle_degrees={k:round(max(v),2) for k,v in stats.items()})
    pose(None,1)
    data['layers']={}
    for view in SC.view_layers:
        bpy.context.window.view_layer=view
        flag=view.layer_collection.children['12 Headphones']
        results=[]
        for state in (True,False,True):
            flag.exclude=state
            view.update()
            dg=bpy.context.evaluated_depsgraph_get()
            vals=[o.evaluated_get(dg).data.shape_keys for o in SC.objects if o.name.startswith('Hair.') and o.data.shape_keys]
            results.append(sum(o.key_blocks['Headset.Press'].value for o in vals))
        data['layers'][view.name]=results
        assert results==[0,45,0],results
    out.write_text(json.dumps(data,indent=2)+'\n')
    print(data)


if __name__=='__main__':
    check(Path(sys.argv[sys.argv.index('--')+1]))
