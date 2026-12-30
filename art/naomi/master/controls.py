"""Аудит драйверов и смешивания, чтение иерархии и матриц покоя из готовой сцены."""
import json
import sys
from pathlib import Path
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE/'face')]
from stage import RIG, SC, MAIN, pose, shot, setup, accessories
from naomi_face import CONTROLS


def run(out):
    setup()
    bones={b.name:dict(parent=b.parent.name if b.parent else None,deform=b.use_deform,
                       matrix=[[round(v,9) for v in row] for row in b.matrix_local]) for b in RIG.data.bones}
    (out/'skeleton.json').write_text(json.dumps(bones,indent=2)+'\n')
    assert len(CONTROLS)==25 and len(bones)==92
    assert all(RIG[k]==0 for k in CONTROLS)
    assert all(MAIN.layer_collection.children[k].exclude for k in
               ('04 Cat ears','08 Anatomy detail','06 Fitting','11 Clips','12 Headphones'))
    assert not MAIN.layer_collection.children['10 Eclipse'].exclude
    assert all(len([obj for obj in layer.objects if obj.name=='Skin.CrownToFeet'])==1 for layer in SC.view_layers)
    morphs=[o.data.shape_keys for o in SC.objects if o.type=='MESH' and o.data.shape_keys
            and not o.name.startswith('Detail.')]
    keys=[k for table in morphs for k in list(table.key_blocks)[1:]]
    clearance=[k for k in keys if k.name=='Collar.Clearance']
    assert len(clearance)==2 and all(k.value==1 for k in clearance)
    keys=[k for k in keys if k.name!='Collar.Clearance']
    assert all(abs(k.value)<1e-6 for k in keys)
    press=[k for k in keys if k.name=="Headset.Press"]
    face_body=[k for k in keys if not k.name.startswith(('Headset.', 'Skirt.', 'ArmholeLift.'))]
    drivers=[c for obj in [RIG,*morphs] if obj.animation_data for c in obj.animation_data.drivers]
    modes=[
        {'Face.SoftSmile':.54,'Lid.Close.L':.38,'Lid.Close.R':.38,'Gaze.X':-.42,'Brow.Lift.L':.38},
        {'Face.Wink.L':.92,'Viseme.E':.42,'Gaze.X':.28,'Brow.Tilt.R':.35},
        {'Face.Surprised':.52,'Face.Content':.23,'Viseme.O':.33,'Jaw.Open':.21,'Gaze.Z':.54},
        {'Lid.Close.R':.75,'Gaze.X':.67,'Gaze.Z':-.37,'Viseme.M':.3,'Face.SoftSmile':.7},
        {}
    ]
    changed=[]
    accessories('04 Cat ears','11 Clips','12 Headphones')
    for i,state in enumerate(modes):
        for prop in CONTROLS:
            RIG[prop]=state.get(prop,0.)
        RIG.update_tag()
        MAIN.update()
        assert all(-.0001<=k.value<=1.0001 for k in keys)
        invalid=[d.data_path for d in drivers if not d.driver.is_valid or not d.is_valid or
                 (d.driver.type=="SCRIPTED" and not d.driver.is_simple_expression)]
        assert not invalid,invalid
        assert press and all(k.value==1 for k in press)
        changed.append(sum(k.value>1e-5 for k in face_body))
        if state:
            shot(out/'raw'/f'mix{i}.png',(0,-32,35,-60)[i],(0,-.02,-.009),.427,546,546,8)
    assert changed[-1]==0 and min(changed[:-1])>0
    accessories()
    assert all(k.value==0 for k in press)
    accessories('04 Cat ears','11 Clips','12 Headphones')
    pose('Hair',1)
    bounds=[]
    contact=[]
    band=SC.objects['Headphones.Band']
    cat=bpy.data.collections['04 Cat ears'].objects
    for obj in [band,*cat]:
        if 'Ink' in obj.modifiers:
            obj.modifiers['Ink'].show_viewport=False
    for f in range(1,363):
        if f==182:
            pose('Snap',1)
        SC.frame_set((f-1)%181+1)
        graph=bpy.context.evaluated_depsgraph_get()
        arc=BVHTree.FromObject(band,graph)
        for obj in cat:
            if arc.overlap(BVHTree.FromObject(obj,graph)):
                contact.append([f,obj.name])
            v=obj.evaluated_get(graph).data.vertices
            arr=np.empty(3*len(v),'f')
            v.foreach_get('co',arr)
            bounds.append(float(arr[2::3].max()))
    data=dict(collar_corrections=len(clearance),controls=list(CONTROLS),meshes=len(morphs),morphs=len(keys),drivers=len(drivers),
              headset_morphs=len(press),samples=modes,active_shapes=changed,hair_frames=181,snap_frames=181,headband_ear_contacts=contact,
              margin_without_ink_px=round((.534/2-.056-max(bounds))/.534*720,1))
    (out/'controls.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
    print(len(keys),changed,len(contact),data['margin_without_ink_px'])
    assert not contact and data['margin_without_ink_px']>10


if __name__=='__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]))
