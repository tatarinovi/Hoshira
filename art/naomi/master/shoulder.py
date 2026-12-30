"""Коррекция поднятого плеча. Базовые координаты и поза покоя остаются прежними."""
import bpy
import numpy as np
from mathutils import Vector, Quaternion
import naomi_rig as body


def smooth(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0.,1.)
    return (3-2*t)*t*t


def build(rig):
    skin=bpy.data.objects['Skin.CrownToFeet']
    body.body_pose(rig,61)
    bpy.context.view_layer.update()
    world=skin.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    points=np.array([v.co[:] for v in world.vertices],float)[:len(skin.data.vertices)]*1000
    ids={g.index:g.name for g in skin.vertex_groups if g.name in rig.data.bones and rig.data.bones[g.name].use_deform}
    rotations={idx:(rig.pose.bones[name].matrix@rig.data.bones[name].matrix_local.inverted()).to_quaternion()
               for idx,name in ids.items()}
    for side,sign in [('L',1),('R',-1)]:
        # Плавное уменьшение выпуклости снизу и скругление вершины дельты
        # в координатах контрольной позы. Вектора возвращаются в пространство Basis.
        x,y,z=points.T
        u=sign*x
        side_mask=smooth(115,166,u)*smooth(239,162,u)
        blend=smooth(-307,-251,z)*smooth(-139,-246,z)
        lower=side_mask*blend*29.
        upper=smooth(108,138,u)*smooth(165,137,u)*smooth(-193,-154,z)*smooth(-93,-144,z)*8.
        active=np.where((lower+upper)>.0001)[0]
        key=skin.shape_key_add(name='ShoulderLift.'+side,from_mix=False)
        for i in active:
            row=[(rotations[g.group],g.weight) for g in skin.data.vertices[i].groups if g.group in rotations]
            ref=max(row,key=lambda p:p[1])[0]
            q=Quaternion((0.,0.,0.,0.))
            for r,w in row:
                q+=r*(w if r.dot(ref)>0 else -w)
            dv=Vector((-sign*lower[i]*.13,0.,lower[i]+upper[i]))*.001
            key.data[i].co+=q.normalized().conjugated()@dv
        bone=rig.pose.bones['UpperArm.'+side]
        axis=bone.bone.matrix_local.to_3x3().transposed()@Vector((0,-sign,0))
        peak=Vector(bone.rotation_quaternion[1:]).dot(axis)
        assert peak>.5
        driver=key.driver_add('value').driver
        terms=[]
        for name,s in zip('xyz',axis):
            v=driver.variables.new()
            v.name=name
            v.type='TRANSFORMS'
            target=v.targets[0]
            target.id=rig
            target.bone_target=bone.name
            target.transform_space='LOCAL_SPACE'
            target.transform_type='ROT_'+name.upper()
            target.rotation_mode='QUATERNION'
            terms.append(f'{name}*{s:.7f}')
        driver.expression=f'min(1,max(0,(({"+".join(terms)})-.19)/{peak-.19:.7f}))'
        assert driver.is_simple_expression,driver.expression
    body.body_pose(rig,1)
    bpy.context.view_layer.update()
