"""Единственный процесс сборки. Входом первой интеграции служит Anatomy 02."""
from pathlib import Path
import hashlib
import json
import sys
import bpy
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE)]+[str(HERE/x) for x in ['rig','face','eclipse','hair']]+[str(HERE.parent/'scripts')]
import naomi_rig as body
import naomi_face as face

SOURCE='a068e8be006544b443e58756ddf5401e479255b492302ea0c283ff857d03b409'


def voice(rig,f):
    face.face_pose(rig,1)
    for index,k in enumerate('AIEUOMF'):
        rig['Viseme.'+k] = max(0.,1.-abs(f-21-index*20)/19)**1.3
    rig['Gaze.X']=float(.75*np.sin((f-1)*np.pi/90))
    rig['Gaze.Z']=float(.34*np.sin((f-1)*np.pi/45))
    rig['Brow.Lift.L']=max(0.,1.-abs(f-151)/23)*.4
    rig['Jaw.Open']=max(0.,1.-abs(f-162)/18)*.54
    rig.update_tag()


def capture(rig):
    state={}
    for p in rig.pose.bones:
        if p.name in ('Jaw','Eye.L','Eye.R') or p.name.startswith('Bend.'):
            continue
        for key in ('location','rotation_quaternion' if p.rotation_mode=='QUATERNION' else 'rotation_euler','scale'):
            state[p.path_from_id(key)]=list(getattr(p,key))
        for key,v in p.items():
            if isinstance(v,float):
                state[p.path_from_id()+'["'+key+'"]']=[v]
    for key,v in rig.items():
        if isinstance(v,(int,float)) and not isinstance(v,bool):
            state['["'+key+'"]']=[float(v)]
    return state


def actions(rig,tests):
    """Записываются контроллеры. Драйверы и IK продолжают работать в .blend."""
    sc=bpy.context.scene
    sc.render.fps,sc.render.fps_base=30,1
    sc.frame_start,sc.frame_end=1,181
    anim=rig.animation_data_create()
    rows={}
    active=set()
    for name,fn in tests.items():
        print('Движение',name,flush=True)
        fn(rig,1)
        samples=[]
        for f in range(1,182):
            fn(rig,f)
            samples.append(capture(rig))
        fn(rig,1)
        rows[name]={k:np.array([s[k] for s in samples],dtype='f') for k in samples[0]}
        for path,v in rows[name].items():
            if path.endswith('rotation_quaternion'):
                for j in range(1,len(v)):
                    if v[j]@v[j-1]<0:
                        v[j]*=-1
            if np.max(abs(v[0]-v[-1]))>1e-4:
                raise ValueError((name,path,'не замкнут',v[0],v[-1]))
            if np.ptp(v,axis=0).max()>1e-6:
                active.add(path)
    for name,values in rows.items():
        a=bpy.data.actions.new('QC.'+name)
        a.use_fake_user=True
        anim.action=a
        for path in sorted(active):
            for i,y in enumerate(values[path].T):
                if np.ptp(y)<1e-7:
                    if not (path.endswith('rotation_quaternion') or len(values[path].T)==1):
                        continue
                    t=np.array((1,181))
                    y=y[[0,-1]]
                else:
                    t=np.arange(1,len(y)+1)
                fc=a.fcurve_ensure_for_datablock(rig,path,index=i,group_name=path.split('"')[1])
                fc.keyframe_points.add(len(t))
                fc.keyframe_points.foreach_set('co',np.column_stack([t,y]).astype('f').ravel())
                for k in fc.keyframe_points:
                    k.interpolation='LINEAR'
                fc.update()
        sc.frame_set(1)
        anim.action=None
    for fn in tests.values():
        fn(rig,1)
    sc.frame_set(1)
    bpy.context.view_layer.update()


def features(rig):
    face.build(rig)
    for name in ('01 Anatomy','02 Features'):
        for o in bpy.data.collections[name].objects:
            if o.type=='MESH' and o.name!='Skin.CrownToFeet':
                if o.name.startswith('Accent.Clavicle'):
                    body.bind(o,rig)
                else:
                    body.rigid(o,rig,'Head')


def layers(sc):
    # Одна и та же кожа и арматура для всех видов.
    main=sc.view_layers['ViewLayer']
    study=sc.view_layers['Anatomy • Study']
    fitted=sc.view_layers.new('Body • Fitting')
    bpy.context.window.view_layer=main
    for name in ('04 Cat ears','11 Clips','12 Headphones','10 Eclipse','08 Anatomy detail','06 Fitting'):
        coll=bpy.data.collections[name]
        coll.hide_render=coll.hide_viewport=False
        target={'10 Eclipse':main,'08 Anatomy detail':study,'06 Fitting':fitted}.get(name)
        for layer in (main,study,fitted):
            layer.layer_collection.children[name].exclude=layer!=target
    for layer in sc.view_layers:
        layer.use=layer==main
    sc.render.use_single_layer=True
    main.update()


def build(dest):
    import naomi_eclipse as eclipse
    import naomi_hair as hair
    src=Path(bpy.data.filepath)
    assert hashlib.sha256(src.read_bytes()).hexdigest()==SOURCE
    assert dest!=src and not dest.exists()
    sc=bpy.context.scene
    rig=body.build()
    eclipse.build()
    eclipse.bind(rig)
    features(rig)
    import shoulder
    shoulder.build(rig)
    hair.build(rig)
    layers(sc)
    actions(rig,dict(Body=body.body_pose,Face=face.face_pose,Voice=voice,Hair=hair.hair_pose))
    import springs
    for name in ('QC.Hair','QC.Body'):
        springs.bake(rig,bpy.data.actions[name])
    sc.frame_set(1)
    sc.name='Naomi • Master'
    sc.camera=bpy.data.objects['Figure +000']
    rig['contract']='1.0'
    rig['source']='Anatomy 02 / Body 02 / Head 06'
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.overlay.show_overlays=False
    assert len([o for o in sc.objects if o.type=='ARMATURE'])==1
    bpy.context.preferences.filepaths.save_version=0
    dest.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)


if __name__=='__main__':
    build(Path(sys.argv[sys.argv.index('--')+1]).resolve())
