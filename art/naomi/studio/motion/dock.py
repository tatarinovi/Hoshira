"""Однократный подход к доку в метрах. Вся траектория записана в скелете."""
from math import pi, sin, cos, radians
from mathutils import Quaternion, Vector

from .library import Pose, direction, ease, pulse, rotation, solve, SIDES

START, PERIOD, COUNT, STRIDE = 40, 17, 9, .32
STOP = START + PERIOD*COUNT
DISTANCE = (COUNT-1)*STRIDE
FLOOR = -1.555
DURATION = 360


def gait(t):
    """Фазы опоры и переноса, первые и последние полшага плавно гасят скорость."""
    u = max(0., min(COUNT, (t-START)/PERIOD))
    distance = min(u, COUNT-u)
    lead = .5*distance**2 if distance<1 else distance-.5
    x = STRIDE*lead if u<COUNT/2 else DISTANCE-STRIDE*lead
    phase = pi*u
    return u, x, phase, ease(distance, 0, 1)


def footprint(u, sign):
    x = lift = 0.
    for i in range(0 if sign==1 else 1, COUNT, 2):
        dest = STRIDE*min(COUNT-1, i+1)
        if u < i:
            break
        if u < i+1:
            f = u-i
            x += (dest-x)*ease(f, .04, .96)
            lift = .068*sin(pi*f)**2
            break
        x = dest
    return x, lift


def leg_chain(p, side, s, u, root):
    ankle = p.bones['AnkleFoot'+side].head_local
    forward, lift = footprint(u, s)
    target = Vector((forward, ankle.y+ankle.x, ankle.z+lift))
    upper, lower = 'UpperLeg'+side, 'Shin'+side
    hip, q = p.world['Hips']
    point = hip + q @ (p.bones[upper].head_local-p.bones['Hips'].head_local)
    a,b = solve(direction(p.bones[upper]), direction(p.bones[lower]),
                target-point, Vector((1,0,0)), root)
    for bone, rot in ((upper,a),(lower,b),('AnkleFoot'+side,root)):
        p.bone(bone,rot,absolute=True)


def settle(t):
    # Сначала сгибаются колени. Затем таз опускается на плоскость, голени
    # вытягиваются вперёд и плечо с небольшой задержкой следует за тазом.
    sit = ease(t,STOP+2,231)
    slide = ease(t,228,263)
    side = ease(t,255,315)
    ribs = ease(t,257,317)
    thigh = 84*sit + 27*slide - 21*side
    shin = -23*sit + 98*ease(t,227,261) + 15*side
    pelvis = rotation(-15*sit-25*slide-50*side) @ rotation(z=-75*side)
    torso = rotation(-2*sit-22*slide-75*ribs) @ rotation(z=-69*ribs)
    head = rotation(6*sit-18*slide-86*ease(t,268,329)) @ rotation(z=-70*ribs)
    return sit, slide, side, ribs, thigh, shin, pelvis, torso, head


def resting_arm(p, s, side, t, phase, stride, chest):
    """Запоздание локтей относительно шага. При укладывании нижняя рука у щеки."""
    def chain(bone,x,y,z,twist):
        return rotation(x,s*y,s*z) @ Quaternion(direction(p.bones[bone+side]),radians(s*twist))

    relax = ease(t,3,33)
    sweep = s*stride*cos(phase-.26)
    brace = pulse(t,188,225,227,258)
    support = ease(t,223,257)
    lie = ease(t,244,303) if s<0 else ease(t,190,225)
    shoulder = -s*(9+.8*stride+2*brace+4*lie)
    p.bone('Shoulder'+side, rotation(y=shoulder))
    arm = chain('UpperArm',3-14*sweep-29*brace+29*support,12-4*relax-10*support,0,16*relax)
    fore = chain('Forearm',-8-15*relax-17*sweep-37*brace+46*support,14+1*relax,0,44*relax)
    hand = chain('Hand',-6-18*relax-17*sweep-39*brace+51*support,16+1*relax,-12+8*relax,68*relax)
    if s < 0:
        a = chain('UpperArm',-82,17,0,8)
        b = chain('Forearm',-158,25,0,25)
        c = chain('Hand',-172,24,0,38)
    else:
        a = chain('UpperArm',-17,10,0,13)
        b = chain('Forearm',-75,28,-47,41)
        c = chain('Hand',-78,24,-54,58)
    outward = -16*pulse(t,243,258,272,289) if s<0 else 0
    p.bone('UpperArm'+side,chest @ rotation(y=outward*s) @ arm.slerp(a,lie),absolute=True)
    p.bone('Forearm'+side,(arm.inverted() @ fore).slerp(a.inverted() @ b, lie))
    p.bone('Hand'+side,(fore.inverted() @ hand).slerp(b.inverted() @ c, lie))
    p.fingers(side,.27+.073*stride+.06*lie)


def pose(rig,t):
    p = Pose(rig)
    u, x, phase, stride = gait(t)
    turn = ease(t,5,37)
    yaw = rotation(z=90*turn)
    pivot = Vector((0,.059,0))
    p.bone('Root',yaw,shift=pivot-yaw @ pivot+Vector((x,0,0)))
    sit,slide,side,ribs,thigh,shin,hip,chest,head=settle(t)
    if t<=STOP:
        # Длина ноги ограничивает высоту таза в двойной опоре.
        shift = Vector((-.03*stride*sin(phase),0,
                        -.002-.019*sin(pi*turn)**2-.032*stride-.010*stride*cos(2*phase)))
        if u>0:
            for s, suffix in SIDES:
                ahead, lift = footprint(u,s)
                horizontal = (.033+x-ahead)**2+shift.x**2
                shift.z=min(shift.z,(.804**2-horizontal)**.5-.803+lift-.002)
        hip = rotation(z=-4*stride*cos(phase))
        chest = rotation(3*stride,2*stride*sin(phase),4*stride*cos(phase)+8*pulse(t,4,14,24,37))
        head = rotation(1.5*stride*sin(2*phase),0,16*pulse(t,1,12,17,34)-4*stride)
    else:
        upper = direction(p.bones['UpperLeg.L'])
        lower = direction(p.bones['Shin.L'])
        planted = upper+lower-rotation(-84*sit) @ upper-rotation(23*sit) @ lower
        planted.z-=.002*(1-sit)
        shift = planted.lerp(Vector((0,.425,FLOOR+.149+.602)),slide)
        shift += Vector((0,.014*side,.051*side))
    p.bone('Hips',hip,shift=shift)
    spine=hip.slerp(chest,.48)
    p.bone('Spine',hip.inverted() @ spine)
    p.bone('Chest',spine.inverted() @ chest)
    final=chest.inverted() @ head
    p.bone('Neck',Quaternion().slerp(final,.35))
    p.bone('Head',Quaternion().slerp(final,.65))
    for s,suffix in SIDES:
        if t<=START:
            p.leg(suffix,ease(t,5,21) if s==1 else ease(t,21,37),turn)
        elif t<=STOP:
            leg_chain(p,suffix,s,u,yaw)
        else:
            q1 = hip @ rotation(-thigh+15*sit+25*slide+50*side-(14+5*s)*side)
            q2 = rotation(-shin) @ rotation(z=-75*side) @ rotation((17+5*s)*side)
            foot = rotation(-65*slide-25*side) @ rotation(z=-75*side) @ rotation((25+4*s)*side)
            for bone, rot in (("UpperLeg",q1),("Shin",q2),("AnkleFoot",foot)):
                p.bone(bone+suffix,yaw @ rotation(3.8*side) @ rot,absolute=True)
        p.bone('Cat'+suffix,rotation(y=s*(3*stride*sin(phase)+5*ribs)))
        resting_arm(p,s,suffix,t,phase,stride,yaw @ chest)
    p.face('Gaze.X',.61*pulse(t,0,7,24,39))
    p.face('Gaze.Z',-.4*pulse(t,152,183,218,254))
    p.face('Face.Blink',max(pulse(t,f-3,f,f+1,f+5) for f in (33,126,219,286)))
    p.face('Face.SoftSmile',.36*ease(t,225,248))
    p.face('Face.Content',ease(t,302,333))
    return p.keys


def ground(rig, clip):
    """Привязываем подошвы, затем край юбки к опоре. Расчёт только при сборке."""
    import bpy
    scene = bpy.context.scene
    previous = scene.frame_current
    basis = [(pb,pb.matrix_basis.copy()) for pb in rig.pose.bones]
    properties = {k: v for k,v in rig.items() if isinstance(v,float)}
    animation = rig.animation_data
    assert animation.action is None
    root = rig.pose.bones['Root']
    origin = root.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,1))
    curves = clip.layers[0].strips[0].channelbags[0].fcurves
    tracks = [curves.find(root.path_from_id('location'),index=i) for i in range(3)]
    supports = [ob for ob in bpy.data.collections['10 Eclipse'].objects
                if ob.name.startswith(('Eclipse.Platform.', 'Eclipse.Skirt.', 'Eclipse.Boot.'))]
    supports.append(bpy.data.objects['Skin.CrownToFeet'])
    previous_ink = [(m,m.show_viewport) for ob in supports for m in ob.modifiers if m.name=='Ink']
    corrections = []
    try:
        for m,_ in previous_ink:
            m.show_viewport = False
        animation.action = clip
        animation.action_slot = clip.slots[0]
        for f in range(STOP+1, DURATION+2):
            scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            height = min(o.evaluated_get(dg).bound_box[0][2] for o in supports)
            corrections.append((f,(FLOOR-height)*ease(f,STOP+1,STOP+6)))
        for f,dz in corrections:
            for curve, weight in zip(tracks,origin):
                if abs(weight)>1e-6:
                    key=curve.keyframe_points[f-1]
                    assert key.co[0]==f
                    key.co.y+=weight*dz
        for curve in tracks:
            curve.update()
    finally:
        scene.frame_set(1)
        animation.action = None
        for pb,matrix in basis:
            pb.matrix_basis = matrix
        for k,v in properties.items():
            rig[k]=v
        for m,flag in previous_ink:
            m.show_viewport = flag
        scene.frame_set(previous)
