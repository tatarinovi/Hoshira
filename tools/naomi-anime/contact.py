"""Pose-space correction for the fingers reaching over the ear cup."""
from math import sin, cos, pi
import bpy
from mathutils import Vector as V


def corrective(obj, name):
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis")
    key = obj.data.shape_keys.key_blocks.get(name)
    if not key:
        key = obj.shape_key_add(name=name,from_mix=False)
        for frame,value in ((181,0.),(211,1.),(241,0.)):
            key.value = value
            key.keyframe_insert(data_path="value",frame=frame)
    return key


def apply(scene,camera,pixel):
    scene.frame_set(211)
    obj=bpy.data.objects['A2 • hand.R']
    palm=corrective(obj,'Cradle')
    bone=bpy.data.objects['Naomi'].pose.bones['Hand.R']
    bind = bone.matrix @ bone.bone.matrix_local.inverted()
    view=camera.matrix_world.inverted()
    fore=bpy.data.objects['Naomi'].pose.bones['Forearm.R']
    elbow=fore.matrix @ fore.bone.matrix_local.inverted()
    # Keep the twist below the cuff. A 180° blend at the exposed wrist collapses it.
    for name in ('Forearm.R','Hand.R'):
        group=obj.vertex_groups[name]
        for j in range(7):
            amount=(0.,0.,.04,.2,.77,.95,1.)[j]
            group.add(list(range(24*j,24*(j+1))),amount if name=='Hand.R' else 1-amount,'REPLACE')
    # Wrist to palm. Retain the rounded cross sections of the sculpt.
    def ring(first, count, target, size):
        pos=V((0,0,0))
        for i in range(first,first+count):
            pos+=obj.data.vertices[i].co
        pos/=count
        w=obj.vertex_groups['Hand.R'].weight(first)
        frame=view @ obj.matrix_world @ (bind*w+elbow*(1-w))
        center=frame @ pos
        space=frame.to_3x3().inverted()
        x,y,d = target
        delta=V(((x-300)*pixel,(512-y)*pixel,d*pixel-4))-center
        if count == 24:
            # Rounded, continuous wrist and palm perpendicular to the posed arm.
            for j in range(count):
                t=2*pi*j/count
                a,b,radius=along([(.95,.31,12),(.92,.39,11.8),(.87,.49,11.6),
                                  (.78,.63,12.4),(.69,.73,12.4),(.64,.77,10.8),(.6,.8,5.7)],first/72)
                lateral=radius*cos(t)
                depth=(radius*.84)*sin(t)
                offset=V((a*lateral,-b*lateral,depth))
                palm.data[first+j].co=pos+space @ (delta+offset*pixel)
            return
        for i in range(first,first+count):
            palm.data[i].co=pos+(obj.data.vertices[i].co-pos)*size+space @ delta

    def along(pts,t):
        i=min(len(pts)-2,int(t))
        a,b=pts[i],pts[i+1]
        return tuple(v+(w-v)*(t-i) for v,w in zip(a,b))

    for v in obj.data.vertices:
        palm.data[v.index].co=v.co
    # Lower the elbow-side cuff a little into the knitted sleeve.
    for i in range(19):
        pts=[(211,233,69),(216,218,76),(222,204,79),(229,192,77),
             (238,182,71),(247,173,66),(254,168,61)]
        ring(i*24,24,along(pts,i/3),1)
    # The thumb is behind the palm. The last two fingers curl behind the rim.
    paths=[
        [(229,192,67),(236,185,62),(243,180,53),(248,176,46),(254,174,44),(256,174,42)],
        [(236,181,64),(249,175,65),(260,167,65),(270,162,59),(277,161,54),(282,160,50)],
        [(236,180,69),(249,171,67),(264,156,60),(277,152,52),(284,152,48),(289,153,46)],
        [(237,178,64),(247,164,62),(262,148,55),(275,147,44),(281,149,40),(285,150,38)],
        [(237,177,62),(247,166,56),(258,151,47),(266,147,41),(273,149,33),(278,151,30)]]
    for finger,path in enumerate(paths):
        first=456 if not finger else 616+262*(finger-1)
        n=10 if not finger else 12
        for i in range(16):
            ring(first+i*n,n,along(path,i/3),.91 if not finger else (.78+.17*min(1.,i/6)))
        if finger:
            ring(first+16*n,70,along(path,3.86),.65)
    for suffix in ('.L','.R'):
        hand=bpy.data.objects['A2 • hand'+suffix]
        if not hand.modifiers.get("Knuckles"):
            sub=hand.modifiers.new("Knuckles",'SUBSURF')
            sub.levels=1
            sub.render_levels=2
    scene.frame_set(211)
