"""An overlapping arc on the loose lock. Keep both A2 pose anchors intact."""
from math import sin, pi
import bpy
from mathutils import Vector as V


def apply(scene):
    strand=bpy.data.objects['A2 • flyaway']
    keys=strand.data.shape_keys.key_blocks
    # The base and end of the sweep have different time offsets.
    for name,delay in (('Wave',3),('Follow',9)):
        key=keys.get(name) or strand.shape_key_add(name=name,from_mix=False)
        key.slider_min=-1
        for v in strand.data.vertices:
            u=(v.index//64)/48
            end=max(0.,min(1.,(u-.40)/.38))
            portion=end if name=='Follow' else (1-end)
            offset=V((-4.8,-1.7,-2.8+u*5.7))
            key.data[v.index].co=v.co+offset*((1.73/968)*sin(pi*u)**2*portion)
        for t in range(0,181,3):
            a=2*pi*(t-delay)/180
            envelope=min(1.,t/15,(180-t)/15)
            key.value=(.58*sin(a*2)+.32*sin(a*3)-.1*sin(a*4))*sin(envelope*pi/2)**2
            key.keyframe_insert(data_path='value',frame=t+1)
        key.value=0.
        key.keyframe_insert(data_path='value',frame=241)
    scene.frame_set(1)


def ground(scene, body, portrait):
    """Plant the shoes during the change of stance. Track the figure with both cameras."""
    rig=bpy.data.objects['Naomi']
    feet=[rig.pose.bones['Foot'+suffix] for suffix in ('.R','.L')]
    soles=[]
    for foot in feet:
        inv=foot.bone.matrix_local.inverted()
        shoe=bpy.data.objects['Court sneaker'+foot.name[-2:]]
        soles.append([inv @ v.co for v in shoe.data.vertices if v.co.z<.06])
    states=[]
    controls=[]
    # Sample first so baking a key cannot influence the next measurement.
    for f in range(181,242):
        scene.frame_set(f)
        pair=[b.matrix.copy() for b in feet]
        heights=[min((matrix @ p).z for p in points) for matrix,points in zip(pair,soles)]
        states.append((pair,heights))
        controls.append([b.matrix_basis.copy() for b in feet])
    for j,(pair,heights) in enumerate(states):
        f=181+j
        scene.frame_set(f)
        phase=min(j,60-j)/30
        # The supporting foot moves first and the other pivots on the toe.
        right=.018*sin(pi*min(1.,phase/.49))**2
        left=.025*sin(pi*max(0.,(phase-.50)/.50))**2
        up=right-heights[0]
        if j==0 or j==60:
            up=0.
        for n,b in enumerate(feet):
            progress=min(1.,phase/.75) if not n else max(0.,(phase-.50)/.50)
            t=progress*progress*(3-2*progress)
            p=states[0][0][n].translation.lerp(states[30][0][n].translation,t)
            pos=pair[n].translation
            delta=V((p.x-pos.x,p.y-pos.y,(right if not n else left)-heights[n]-up))
            # Convert the requested displacement to bone-local translation only.
            basis=controls[j][n]
            local=pair[n] @ basis.inverted()
            b.location=basis.translation+local.to_3x3().inverted() @ delta
            b.keyframe_insert(data_path='location',frame=f,group=b.name)
        for obj in (rig,body,portrait):
            obj.delta_location.z=up
            obj.keyframe_insert(data_path='delta_location',index=2,frame=f)
    scene.frame_set(1)
