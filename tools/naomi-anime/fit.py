"""Pose-space garment clearance and ankle/cuff silhouettes."""
from math import sin, cos, pi, exp
import bpy
from mathutils import Vector as V


def shape(obj):
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis")
    key = obj.data.shape_keys.key_blocks.get("Lean fit")
    if not key:
        key=obj.shape_key_add(name='Lean fit',from_mix=False)
        for f,v in ((181,0.),(211,1.),(241,0.)):
            key.value=v
            key.keyframe_insert(data_path='value',frame=f)
    return key


def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3-2*t)


def cuff(h,r,t):
    # The sleeve ends on a shallow ellipse around the wrist.
    x=222-(h-201)*.32
    d=80-(h-201)*.4
    return (x+r*(.951*sin(t)+.064*cos(t)),
            h+r*(.308*sin(t)-.198*cos(t)),d-r*.98*cos(t))


def fit(scene,camera,pixel):
    scene.frame_set(211)
    transforms = {}
    for b in bpy.data.objects['Naomi'].pose.bones:
        transforms[b.name]=b.matrix @ b.bone.matrix_local.inverted()
    view=camera.matrix_world.inverted()
    for name in ('Tights.L','Tights.R','Balloon sleeve.R','Balloon sleeve.L',
                 'Box pleats','Open bomber','Scoop tee','A2 • hand.L',
                 'A2 • flyaway','A2 • crown sweep','A2 • graduated bob',
                 'A2 • outer wisp','A2 • jaw curl.L','A2 • inside of bob','Cuff binding.R'):
        ob=bpy.data.objects[name]
        key=shape(ob)
        maps=[transforms[g.name] for g in ob.vertex_groups]
        for v in ob.data.vertices:
            weights=[maps[g.group]*g.weight for g in v.groups if g.weight>0]
            m=view @ ob.matrix_world @ sum(weights[1:],weights[0])
            p=m @ v.co
            x,h,d=300+p.x/pixel,512-p.y/pixel,(4+p.z)/pixel
            u,f,z=v.co/(1.73/968)
            height=982-z
            dx=dy=dd=0.
            if name=='Tights.L':
                # The lifted ankle stays aligned to the shin into the collar.
                ring=v.index//32
                if ring>=30:
                    knots=[(300,747,43),(318,788,30),(335,826,16),
                           (350,859,7),(357,877,0),(360,889,-11),(364,905,-14),(362,922,-12)]
                    prev=[(299,746,43),(310,784,36),(322,827,27),
                          (341,873,15),(354,879,0),(362,887,-10),(364,905,-14),(362,922,-12)]
                    t=(ring-30)/3
                    i=min(int(t),6)
                    dx,dy,dd=[(knots[i][j]-prev[i][j])*(1+i-t)+
                                (knots[i+1][j]-prev[i+1][j])*(t-i) for j in range(3)]
                dx+=7*exp(-((h-718)/41)**2)
                dx+=2*exp(-((h-854)/19)**2)
                dx-=(x-358)*.12*smooth(874,895,h)
                dd-=6*exp(-((height-904)/18)**2)
            elif name=='Tights.R':
                dx-=14*exp(-((h-525)/89)**2)
                dx+=3*exp(-((h-727)/60)**2)
            elif name=='A2 • hand.L':
                dx+=8*smooth(490,555,h)
                dy+=4*smooth(511,568,h)
                dx+=8*smooth(450,411,x)*smooth(505,541,h)
            elif name=='Balloon sleeve.R':
                dx+=10*exp(-((h-287)/49)**2)
                dy+=16*exp(-((h-314)/53)**2)
                dy+=7*smooth(150,207,x)*exp(-((h-316)/27)**2)
                dd+=8*exp(-((h-270)/50)**2)
                if v.index>=1620:
                    i,j=divmod(v.index-1620,32)
                    h0=(235,231,219,214,208,203,201)[i]
                    radius=(21,23,23,23,22.7,22,21)[i]
                    x,h,d=cuff(h0,radius,j*pi/16)
                    key.data[v.index].co=m.inverted() @ (V((x-300,512-h,d))*pixel-V((0,0,4)))
                    continue
            elif name=='Cuff binding.R':
                i,j=divmod(v.index,10)
                x,h,d=cuff(202+1.65*sin(j*pi/5),21.25+1.85*cos(j*pi/5),i*pi/24)
                key.data[v.index].co=m.inverted() @ (V((x-300,512-h,d))*pixel-V((0,0,4)))
                continue
            elif name=='Balloon sleeve.L':
                dx+=6*exp(-((h-396)/42)**2)
                dx-=6*exp(-((h-252)/41)**2)
                dx+=3*exp(-((h-289)/22)**2)
                dy-=7*exp(-((h-454)/30)**2)
            elif name=='Box pleats':
                t=smooth(418,506,h)
                dy+=t*(8-14*((x-275)/125)**2)
                dx+=4*smooth(396,463,h)
            elif name=='Scoop tee':
                dx+=(x-312)*.025
            elif name=='Open bomber':
                dx-=6*exp(-((h-268)/69)**2)*smooth(320,358,x)
            elif name=='A2 • inside of bob':
                # The curl follows the lower jaw as the head tips toward the cup.
                amount=smooth(102,128,h)
                dx-=10*amount
                dy+=12*amount
                dd-=4*amount
            elif name=='A2 • flyaway':
                dx-=13*exp(-((h-113)/39)**2)
                dy-=9*exp(-((h-141)/29)**2)
            elif name=='A2 • crown sweep':
                dx+=4*exp(-((h-87)/48)**2)
            else:
                dx+=7*smooth(342,390,x)*smooth(55,125,h)
                dy+=5*smooth(356,388,x)*smooth(58,125,h)
            key.data[v.index].co=v.co + m.to_3x3().inverted() @ (V((dx,-dy,dd))*pixel)
        if name.startswith('Tights') or name.startswith('Balloon sleeve'):
            # Relax in posed space to remove hard rings at strongly flexed joints.
            strips=32 if name.startswith('Tights') else 36
            n=len(key.data) if strips==32 else 1620
            matrices=[]
            pts=[]
            for v in ob.data.vertices[:n]:
                weights=[maps[g.group]*g.weight for g in v.groups if g.weight>0]
                matrices.append(sum(weights[1:],weights[0]))
                pts.append(matrices[-1] @ key.data[v.index].co)
            for iteration in range(5):
                new=pts.copy()
                for i in range(strips,n-strips):
                    amount=.35 if strips==36 else .32
                    new[i]=pts[i].lerp((pts[i-strips]+pts[i+strips])*.5,amount)
                pts=new
            for i in range(n):
                key.data[i].co=matrices[i].inverted() @ pts[i]
    scene.frame_set(211)
