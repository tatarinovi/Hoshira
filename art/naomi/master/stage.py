"""Контрольные кадры и тестовые клипы Cycles только из заново открытой сцены."""
import sys
from pathlib import Path
from math import cos,sin,pi,radians
import bpy
from mathutils import Vector

SC=bpy.context.scene
RIG=bpy.data.objects['NaomiRig']
MAIN=SC.view_layers['ViewLayer']
CAM=SC.camera
ANGLES=(0,-45,-90,-135,180,135,90,45)


def setup():
    bpy.context.window.view_layer=MAIN
    for layer in SC.view_layers:
        layer.use=layer==MAIN
    assert MAIN.layer_collection.children['08 Anatomy detail'].exclude
    SC.render.use_persistent_data=True
    SC.render.resolution_percentage=100
    SC.render.dither_intensity=0
    SC.render.image_settings.file_format='PNG'
    SC.render.image_settings.color_mode='RGB'
    SC.render.image_settings.compression=15
    SC.cycles.use_animated_seed=False
    CAM.data.shift_x=CAM.data.shift_y=0
    SC.cycles.max_bounces=1


def pose(action,f):
    anim=RIG.animation_data_create()
    if anim.action:
        SC.frame_set(1)
    anim.action=bpy.data.actions['QC.'+action] if action else None
    if anim.action:
        anim.action_slot=anim.action.slots[0]
    SC.frame_set(f)
    bpy.context.view_layer.update()


def accessories(*items):
    collections=('04 Cat ears','11 Clips','12 Headphones')
    for name in collections:
        if name in MAIN.layer_collection.children:
            MAIN.layer_collection.children[name].exclude=name not in items
    MAIN.update()


def shot(dest,angle,focus,field,width,height,samples=12,pitch=0):
    dest.parent.mkdir(parents=True,exist_ok=True)
    x,z=radians(angle),radians(pitch)
    d=Vector((sin(x)*cos(z),-cos(x)*cos(z),sin(z)))
    CAM.location=Vector(focus)+2.3*d
    CAM.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    CAM.data.ortho_scale=field
    SC.render.resolution_x,SC.render.resolution_y=width,height
    SC.cycles.samples=samples
    SC.render.filepath=str(dest)
    bpy.ops.render.render(write_still=True)


def display(tgt):
    pose(None,1)
    for a in ANGLES:
        shot(tgt/f'turn_{a:+04d}.png',a,(0,0,-.704),1.878,936,1560,16)
    shot(tgt/'cover.png',24,(0,-.02,-.336),1.063,1080,1440,22)
    shot(tgt/'detail.png',-32,(0,-.02,-.370),.635,1024,1024,16)
    shot(tgt/'boots.png',30,(0,0,-1.33),.56,880,960,14,8)
    shot(tgt/'desktop.png',0,(0,0,-.704),1.79,202,324,24)


def series(tgt,name):
    if name=='body':
        for f,a in [(1,0),(31,-26),(61,18),(91,-8),(121,58),(151,78)]:
            pose('Body',f)
            shot(tgt/f'pose{f:03d}.png',a,(0,0,-.593),2.05,720,1080,10)
        for f in (1,31):
            pose('Body',f)
            target=RIG.pose.bones['Hand.L'].tail
            shot(tgt/f'hand{f}.png',-17,target,.242,768,768,12,4)
    if name=='face':
        for f in (1,10,31,46,61,91,121,151):
            pose('Face',f)
            shot(tgt/f'face{f:03d}.png',0,(0,-.02,-.009),.358,648,648,14)
        for f in (21,41,61,81,101,121,141,162):
            pose('Voice',f)
            shot(tgt/f'voice{f:03d}.png',-20,(0,-.02,-.026),.285,496,496,10)
    if name=='accessories':
        pose(None,1)
        for key,on in {'base':(), 'ears':('04 Cat ears',), 'clips':('11 Clips',),
                       'phones':('12 Headphones',),'all':('04 Cat ears','11 Clips','12 Headphones'),
                       'reset':()}.items():
            accessories(*on)
            for a in (0,60):
                shot(tgt/f'{key}_{a}.png',a,(0,0,-.018),.425,640,640,12)


def movie(tgt,name,start=1,stop=181):
    if name=='Hair':
        accessories('04 Cat ears','11 Clips')
    if name=='Headset':
        accessories('04 Cat ears','11 Clips','12 Headphones')
    pose('Hair' if name=='Headset' else name,start)
    for f in range(start,stop):
        dest=tgt/name/f'{f-1:04d}.png'
        if dest.exists() and dest.stat().st_size>5000:
            continue
        SC.frame_set(f)
        w=(f-1)/180
        if name=='Body':
            a=18+49*(.5-.5*cos(w*2*pi))**2 if f<91 else 67
            a-=49*max(0.,(f-151)/30)**2
            shot(dest,a,(0,-.01,-.599),2.048,608,896,5)
        elif name=='Face':
            shot(dest,5*sin(2*pi*w),(0,-.036,-.01),.345,720,720,6)
        elif name=='Voice':
            shot(dest,-20*sin(pi*w),(0,-.045,-.012),.310,720,720,6)
        else:
            shot(dest,10*sin(2*pi*w),(0,-.017,-.056),.534,720,720,6)


if __name__=='__main__':
    dest,kind,*args=sys.argv[sys.argv.index('--')+1:]
    setup()
    tgt=Path(dest).resolve()
    if kind=='display':
        display(tgt)
    elif kind in ('Body','Face','Voice','Hair','Headset'):
        movie(tgt,kind,*map(int,args))
    else:
        series(tgt,kind)
