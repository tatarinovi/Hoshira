"""Anatomical landmarks in pixels of the large A2 figure plus depth in rest units."""
from math import radians
import bpy
from mathutils import Matrix, Vector as V, Quaternion

S=1.73/968


def q(axis, angle):
    return Quaternion({'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}[axis], radians(angle))


def apply(scene, camera, pixel):
    bones = bpy.data.objects['Naomi'].pose.bones
    scene.frame_set(211)
    saved = {b.name:b.matrix.copy() for b in bones}
    rest = {b.name:b.bone.matrix_local.copy() for b in bones}
    basis = camera.matrix_world.to_quaternion()
    toward = q('z',9.4)
    center = camera.matrix_world.translation - basis @ V((0,0,4))
    center -= basis @ V((0,0,center.dot(basis @ V((0,0,1)))))

    def guide(x, h, depth):
        return center + basis @ V(((x-300)*pixel, (512-h)*pixel, depth*S))

    def put(name, pos, rotation, width=1., length=1.):
        orient = rotation @ rest[name].to_quaternion()
        bones[name].matrix = Matrix.LocRotScale(pos,orient,V((width,length,width)))
        bpy.context.view_layer.update()

    def segment(name, start, end, twist=0, width=1):
        bone = bones[name].bone
        axis = end-start
        swing = (bone.tail_local-bone.head_local).rotation_difference(axis)
        put(name,start,Quaternion(axis.normalized(),radians(twist)) @ swing,
            width,axis.length/bone.length)

    lean = toward @ q('y',10)
    pivot = guide(286,408,0)
    def torso(name):
        return pivot+lean @ (rest[name].translation-rest['Pelvis'].translation)
    for name in ('Pelvis','Spine','Chest','Hem.L','Hem.R'):
        put(name,torso(name),lean)
    put('Neck',torso('Neck'),toward @ q('y',-3))
    # Keep both UV sets aligned with the painted eyes when shoulders move.
    for name in ('Head','Hair.L','Hair.R'):
        bones[name].matrix = saved[name]
        bpy.context.view_layer.update()
    put('Headphones',guide(330,161,-8),toward @ q('y',5))
    # Support foot turned out. The opposite heel lifts behind the toe.
    for suffix,knee,ankle,pitch,yaw in (
        ('.R',guide(251,657,12),guide(271,914,-9),4,25),
        ('.L',guide(265,666,78),guide(358,872,-4),34,-31)):
        segment('Thigh'+suffix,torso('Thigh'+suffix),knee)
        segment('Shin'+suffix,knee,ankle)
        put('Foot'+suffix,ankle,toward @ q('z',yaw) @ q('x',pitch),1.04,1.04)
    for suffix,elbow,wrist in (
        ('.R',guide(184,316,26),guide(224,201,93)),
        ('.L',guide(411,350,-12),guide(435,502,12))):
        segment('UpperArm'+suffix,torso('UpperArm'+suffix),elbow)
        name='Forearm'+suffix
        segment(name,elbow,wrist,-5 if suffix=='.R' else 0)
        if suffix=='.R':
            hand = (saved['Hand.R'] @ rest['Hand.R'].inverted()).to_quaternion()
            put('Hand.R',wrist,toward @ q('y',1) @ toward.inverted() @ hand,.96,1.11)
        else:
            put('Hand.L',wrist,toward @ q('y',11) @ q('z',-36),1.14,1.10)
    revised={b.name:b.matrix_basis.copy() for b in bones}
    for frame in (181,241,211):
        scene.frame_set(frame)
        for bone in bones:
            if frame==211:
                bone.matrix_basis = revised[bone.name]
            for prop in ('location','scale','rotation_quaternion'):
                bone.keyframe_insert(data_path=prop,frame=frame,group=bone.name)
    scene.frame_set(1)


def settle(scene):
    """Do not let F-curve extrapolation carry unkeyed pose channels into rest."""
    bones=bpy.data.objects['Naomi'].pose.bones
    for f in (181,241):
        scene.frame_set(f)
        for bone in bones:
            bone.location=(0,0,0)
            bone.scale=(1,1,1)
            if bone.name in ('Root','Pelvis','Headphones'):
                bone.rotation_quaternion=(1,0,0,0)
            for prop in ('location','scale','rotation_quaternion'):
                bone.keyframe_insert(data_path=prop,frame=f,group=bone.name)
    scene.frame_set(181)
    start={bone.name:bone.rotation_quaternion.copy() for bone in bones}
    scene.frame_set(211)
    for bone in bones:
        if start[bone.name].dot(bone.rotation_quaternion)<0:
            bone.rotation_quaternion.negate()
            bone.keyframe_insert(data_path='rotation_quaternion',frame=211,group=bone.name)
    scene.frame_set(1)
