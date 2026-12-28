"""Bake a short idle directly to joint rotations in the exported rest space."""
from math import cos, pi, sin, radians, sqrt
import bpy
from mathutils import Euler, Quaternion, Vector as V
from studio import collection, parts, side, world, S, smooth, SCENE

FRAMES = 180
GESTURE = 211
A2_FRAMES = 240


def skeleton(variant="Haori"):
    data = bpy.data.armatures.new("Naomi • "+variant)
    rig = bpy.data.objects.new("Naomi",data)
    collection("00 Skeleton").objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    rig.show_in_front=True
    data.display_type='STICK'
    bpy.ops.object.mode_set(mode='EDIT')

    def joint(name, origin, tip, parent=None):
        bone=data.edit_bones.new(name)
        bone.head=world(origin)
        bone.tail=world(tip)
        if parent:
            bone.parent=data.edit_bones[parent]

    joint("Root",(0,0,982),(0,0,899))
    joint("Pelvis",(0,0,420),(0,5,355),"Root")
    joint("Spine",(0,5,355),(0,8,296),"Pelvis")
    joint("Chest",(0,8,296),(0,0,190),"Spine")
    joint("Neck",(0,0,190),(0,-8,146),"Chest")
    joint("Head",(0,-8,146),(0,-6,32),"Neck")
    joint("Headphones",(0,-8,178),(0,42,203),"Chest")
    for s,b in side.items():
        joint("Hair"+b,(s*52,-9,79),(s*56,-23,159),"Head")
        joint("Hem"+b,(s*54,0,353),(s*80,0,545),"Pelvis")
        elbow = (s*119, -6, 319) if variant == "A2" else (s*120,0,335)
        wrist = (s*163, 8, 448) if variant == "A2" else (s*153,8,475)
        joint("UpperArm"+b,(s*78,0,223),elbow,"Chest")
        joint("Forearm"+b,elbow,wrist,"UpperArm"+b)
        joint("Hand"+b,wrist,(s*182,15,508) if variant == "A2" else (s*157,14,524),"Forearm"+b)
        joint("Thigh"+b,(s*45,0,422),(s*36,9,646),"Pelvis")
        joint("Shin"+b,(s*36,9,646),(s*33,-7,908),"Thigh"+b)
        joint("Foot"+b,(s*33,-7,908),(s*33,75,952),"Shin"+b)
    bpy.ops.object.mode_set(mode='OBJECT')
    for ob in parts:
        if any(g.name not in data.bones for g in ob.vertex_groups):
            raise ValueError("Unbound mesh " + ob.name)
        ob.parent=rig
        armature=ob.modifiers.new("Naomi • joints",'ARMATURE')
        armature.object=rig
    return rig


def solve_leg(rig,b,offset):
    """Analytic two-link leg with the standing knee defining its bend plane."""
    thigh = rig.data.bones['Thigh'+b]
    shin = rig.data.bones['Shin'+b]
    u,v = thigh.tail_local-thigh.head_local, shin.tail_local-shin.head_local
    axis = u+v
    pole = u-u.project(axis)
    goal = axis-offset
    normal = (pole-pole.project(goal)).normalized()
    along = (u.length_squared-v.length_squared+goal.length_squared)/(2*goal.length)
    if along>u.length:
        raise ValueError("Unreachable ankle")
    upper = goal.normalized()*along + normal*sqrt(u.length_squared-along*along)
    lower = goal-upper
    def align(a,b):
        # Preserve sub-degree bends without acos rounding small angles to zero.
        a,b = a.normalized(), b.normalized()
        return Quaternion((1+a.dot(b), *a.cross(b))).normalized()
    q = align(u,upper)
    r = align(v,lower)
    return q,q.inverted()@r,r.inverted()


def animate(rig,blinks, *, a2=False):
    SCENE.render.fps=30
    SCENE.frame_start=1
    SCENE.frame_end=FRAMES
    SCENE.sync_mode='FRAME_DROP'
    pose=rig.pose.bones
    def rotate(name,x=0,y=0,z=0,rotation=None):
        joint=pose[name]
        basis=joint.bone.matrix_local.to_quaternion()
        q = rotation if rotation is not None else Euler(tuple(map(radians,(x,y,z)))).to_quaternion()
        joint.rotation_mode='QUATERNION'
        joint.rotation_quaternion = basis.inverted() @ q @ basis
        joint.keyframe_insert(data_path="rotation_quaternion",frame=f,group=name)

    def glance(t):
        return smooth(36,65,t)*(1-smooth(94,132,t))

    for i in range(FRAMES+1):
        f=i+1
        t=i*2*pi/FRAMES
        wave=sin(t)
        air=sin(2*t)*.78+.22*sin(4*t)
        gaze=glance(i)
        delay=glance(i-6)-gaze
        offset = V((4.1*wave,.68*sin(2*t),-.62*wave**2))*S
        pelvis=pose["Pelvis"]
        pelvis.location=pelvis.bone.matrix_local.to_quaternion().inverted() @ offset
        pelvis.keyframe_insert(data_path="location",frame=f,group="Pelvis")
        for b in side.values():
            for name,q in zip(("Thigh","Shin","Foot"),solve_leg(rig,b,offset)):
                rotate(name+b,rotation=q)
        if i % 3:
            continue
        rotate("Spine",.60*air,-.56*wave,-1.2*gaze)
        rotate("Chest",-.99*air,-.02*wave,-2.55*gaze)
        rotate("Neck",-.42*air-.97*gaze,.34*wave,-3.15*gaze)
        tilt = -10 + 7*gaze + .7*wave if a2 else 1.8*gaze-.12*wave
        rotate("Head",.53*air-1.09*gaze,tilt,-12.9*gaze+.65*wave)
        for s,b in side.items():
            rotate("Hair"+b,.9*sin(2*t-.47),s*.64*sin(t-.35)+.6*air,-7.6*delay)
            rotate("Hem"+b,.47*sin(2*t-.6),.59*sin(t-.44),s*.28*wave)
            rotate("UpperArm"+b,s*.83*wave+.35*air,-s*(.54*air+.45*gaze),.86*wave)
            rotate("Forearm"+b,-1.15*air,-s*.61*wave,-s*.72*wave)
            rotate("Hand"+b,1.72*sin(2*t-.73),s*1.35*sin(t-.64),s*1.1*wave)
    rig.animation_data.action.name=rig.data.name+" • breathe and glance"
    for key in blinks:
        for f,val in [(1,0),(37,0),(39,1),(40,1),(43,0),(114,0),(116,1),(119,0),(181,0)]:
            key.value=val
            key.keyframe_insert(data_path='value',frame=f)
    SCENE.frame_set(1)


def pose_a2(rig):
    """Two-link arm placement with forearm roll following the hand."""
    def joint(name, rotation, parent=None):
        bone = rig.pose.bones[name]
        basis = bone.bone.matrix_local.to_quaternion()
        local = parent.inverted() @ rotation if parent else rotation
        q = basis.inverted() @ local @ basis
        if q.dot(bone.rotation_quaternion)<0:
            q.negate()
        bone.keyframe_insert(data_path="rotation_quaternion",frame=A2_FRAMES+1,group=name)
        bone.rotation_quaternion = q
        bone.keyframe_insert(data_path="rotation_quaternion",frame=GESTURE,group=name)

    SCENE.frame_set(FRAMES+1)
    joint("Head",Euler(tuple(map(radians,(.45,-21.9,-9.4)))).to_quaternion())
    joint("Hair.R",Euler(tuple(map(radians,(-7,-.85,5)))).to_quaternion())
    joint("Hair.L",Euler(tuple(map(radians,(-1,-1.5,0)))).to_quaternion())
    upper, fore, hand = [rig.data.bones[n+".R"] for n in ("UpperArm","Forearm","Hand")]
    wrist = world((-96,85,206))
    goal = wrist - upper.head_local
    pole = V((-1.15,-.3,-1))
    cross = (pole-pole.project(goal)).normalized()
    along = (upper.length**2-fore.length**2+goal.length_squared)/(2*goal.length)
    elbow = goal.normalized()*along + cross*sqrt(upper.length**2-along**2)
    u = (upper.tail_local-upper.head_local).rotation_difference(elbow)
    axis = world((-43,60,159))-wrist
    h = (hand.tail_local-hand.head_local).rotation_difference(axis)
    h = Quaternion(axis.normalized(),radians(73)) @ h
    f = (h @ (fore.tail_local-fore.head_local)).rotation_difference(goal-elbow) @ h
    joint(upper.name,u)
    joint(fore.name,f,u)
    joint(hand.name,h,f)
    SCENE.frame_end = A2_FRAMES
    SCENE.frame_set(1)
