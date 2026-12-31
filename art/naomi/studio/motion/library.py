"""Клипы Наоми для единого рига RC5. Время в кадрах, углы в градусах."""
from math import cos, pi, radians, sin, sqrt

import bpy
import numpy as np
from mathutils import Euler, Quaternion, Vector

from master.eclipse import hem
from master.hair import locks
from master.rig.naomi_rig import FINGERS, SIDES, X


# Число интервалов при 30 кадрах/с. В конце ещё один ключ общей стойки.
LENGTHS = {
    'Standing.Idle': 210, 'Weight.Shift': 180, 'Stretch': 210,
    'Yawn': 180, 'Bored': 180, 'Cursor.Look': 150,
    'Turn.90': 180, 'Edge.Lean': 210, 'Petting': 150, 'Music.Nod': 120, 'Dock.Rest': 360,
    'Headset.On': 156, 'Edge.Back': 240, 'Headset.Off': 156, 'Idle.Lock': 195, 'Dock.Breathe': 480,
}


def ease(t, a, b):
    u = min(1., max(0., (t-a)/(b-a)))
    return u*u*(3.-2.*u)


def pulse(t, a, b, c, d):
    return ease(t, a, b) - ease(t, c, d)


def rotation(x=0, y=0, z=0):
    return Euler(tuple(map(radians, (x, y, z))), 'YXZ').to_quaternion()


def swing(a, b):
    u, v = a.normalized(), b.normalized()
    return Quaternion((1+u.dot(v), *u.cross(v))).normalized()


def solve(first, second, goal, pole, basis):
    """Два звена без растяжения. Вращения в системе покоя арматуры."""
    d = goal.length
    if not abs(first.length-second.length) < d < first.length+second.length:
        raise ValueError(f'Недостижимая цель {goal}')
    projection = (first.length_squared-second.length_squared+d*d)/(2*d)
    height = sqrt(max(0., first.length_squared-projection**2))
    elbow = goal.normalized()*projection + (pole-pole.project(goal)).normalized()*height
    return (swing(basis @ first, elbow) @ basis,
            swing(basis @ second, goal-elbow) @ basis)


def direction(bone):
    return bone.tail_local-bone.head_local


class Pose:
    """Записываем FK с учётом уже заданных поз родительских костей."""
    def __init__(self, rig):
        self.rig = rig
        self.bones = rig.data.bones
        self.world = {}
        self.keys = {f'["{k}"]': (0.,) for k, v in rig.items()
                     if isinstance(v, float) and not k.startswith('Skirt.')}

    def face(self, key, value):
        path = f'["{key}"]'
        if path not in self.keys:
            raise KeyError(key)
        self.keys[path] = (value,)

    def bone(self, name, q, *, shift=None, absolute=False):
        bone = self.bones[name]
        point, parent = bone.head_local.copy(), Quaternion()
        if bone.parent:
            pivot, parent = self.world[bone.parent.name]
            point = pivot + parent @ (point-bone.parent.head_local)
        basis = bone.matrix_local.to_quaternion()
        p = self.rig.pose.bones[name]
        if shift is not None:
            point += parent @ shift
            self.keys[p.path_from_id('location')] = tuple(basis.inverted() @ shift)
        if absolute:
            q = parent.inverted() @ q
        self.world[name] = (point, parent @ q)
        self.keys[p.path_from_id('rotation_quaternion')] = tuple(basis.inverted() @ q @ basis)

    def tip(self, name):
        point, q = self.world[name]
        return point + q @ direction(self.bones[name])

    def leg(self, side, step, weight, height=.048, tuck=0.):
        thigh, shin, foot = ('UpperLeg'+side, 'Shin'+side, 'AnkleFoot'+side)
        origin, q = self.world['Hips']
        pivot = Vector((0, .059, 0))
        heel = rotation(z=90*step)
        ankle = pivot + heel @ (self.bones[foot].head_local-pivot)
        ankle.z += height*sin(pi*step)**2
        if tuck:
            # Край подошвы остаётся перед стеной x=0,273 м при развороте стопы.
            ankle += heel @ Vector((0, .138*tuck, .112*tuck))
            heel = heel @ rotation(37*tuck, 0, 6*tuck)
        hip = origin + q @ (self.bones[thigh].head_local-self.bones['Hips'].head_local)
        knee = rotation(z=90*(.65*step+.35*weight))
        a, b = solve(direction(self.bones[thigh]), direction(self.bones[shin]),
                     ankle-hip, knee @ Vector((0, -1, 0)), knee)
        for bone, turn in ((thigh, a), (shin, b), (foot, heel)):
            self.bone(bone, turn, absolute=True)

    def lean(self, side, sign, reach):
        # Цели запястий неподвижны во время опоры, даже при движении груди.
        shoulder = self.tip('Shoulder'+side)
        target = Vector((sign*.225, -.256, -.489))
        upper, lower = 'UpperArm'+side, 'Forearm'+side
        a, b = solve(direction(self.bones[upper]), direction(self.bones[lower]),
                     target-shoulder, Vector((1.3*sign, .5, -1)), rotation(y=sign*25))
        palm = rotation(-90, sign*25, -sign*8)
        for name, q, twist in ((upper, a, -32), (lower, b, -95), ('Hand'+side, palm, -161)):
            q = q @ Quaternion(direction(self.bones[name]), radians(twist*sign))
            old = self.world[name][1]
            if old.dot(q) < 0:
                q = -q
            self.bone(name, (old*(1-reach)+q*reach).normalized(), absolute=True)

    def fingers(self, side, curl):
        for finger, flex in zip(FINGERS, (42, 54, 62, 69, -17)):
            for i, factor in enumerate((.83, 1., .69), 1):
                path = self.rig.pose.bones[f'{finger}.{i:02}{side}'].path_from_id('rotation_quaternion')
                self.keys[path] = tuple(Quaternion(X, radians(-factor*curl*flex)))


def relaxed(p, side, s, arm, fore, hand, amount=1.):
    def twist(q, bone, degrees):
        return q @ Quaternion(direction(p.bones[bone+side]), radians(s*degrees*amount))
    return twist(arm,'UpperArm',17),twist(fore,'Forearm',56),twist(hand,'Hand',88)


def reach_hand(p, side, s, point, pole, axis, normal, amount, wrist):
    """Цель в системе груди. Выход из жеста учитывает сгиб локтя и кисти."""
    if not amount and not wrist:
        return
    from .headset import orient
    upper, fore, palm = ('UpperArm'+side,'Forearm'+side,'Hand'+side)
    a,b,c = (direction(p.bones[k]) for k in (upper,fore,palm))
    chest, basis = p.world['Chest']
    target = chest + basis @ (Vector(point) - p.bones['Chest'].head_local)
    origin = p.tip('Shoulder'+side)
    qa,qb = solve(a,b,target-origin,basis @ Vector(pole),basis)
    qc = orient(c,basis @ Vector(axis),Vector((0,-1,0)),basis @ Vector(normal))
    qb = orient(b,qb@b,Vector((0,-1,0)),basis @ Vector(normal))
    qa = qa @ Quaternion(a,radians(s*12))
    i,j,k = (p.world[n][1] for n in (upper,fore,palm))
    p.bone(upper,i.slerp(qa,amount),absolute=True)
    p.bone(fore,(i.inverted() @ j).slerp(qa.inverted() @ qb,amount))
    p.bone(palm,(j.inverted() @ k).slerp(qb.inverted() @ qc,wrist))


def touch(p,side,s,t):
    # Одна ладонь раскрывается у сердца, другая рука остаётся расслабленной.
    if s>0:
        soften = pulse(t,35,63,82,112)
        reach_hand(p,side,s,(.106-.017*soften,-.19,-.318+.022*soften),
                   (.43,-.38,-1),(-.68,.36,1),(.06,1,-.3),
                   pulse(t,7,47,93,141),pulse(t,14,52,89,133))


def tuck_lock(p,t):
    # Кончики пальцев скользят вдоль виска к открытому уху.
    sweep = ease(t,55,89)
    loose = pulse(t,82,101,113,130)
    reach_hand(p,'.L',1,(.181+.014*sweep+.041*loose+.01*pulse(t,75,86,95,103),-.16+.091*sweep,-.008-.020*sweep-.010*loose),
               (1,-.86,-.60),(-.67+.32*sweep,.40-.21*sweep,1),(-1,0,0),
               pulse(t,17,55,98,152),pulse(t,27,59,97,144))


def pose(rig, name, t):
    if name in ('Headset.On', 'Headset.Off'):
        from .headset import pose as wear
        if name == "Headset.On":
            return wear(rig,t)
        # Снятие чуть быстрее сверху, возвращение ладоней мягче.
        return wear(rig,max(0.,LENGTHS[name]-t-4*sin(pi*t/LENGTHS[name])**2))
    p = Pose(rig)
    length = LENGTHS[name]
    phase = 2*pi*t/length
    breath = .5-.5*cos(phase*(2 if length >= 180 else 1))

    def gesture(label, *times, delay=0):
        return pulse(t-delay, *times) if name == label else 0.

    def blink(*frames):
        return max(pulse(t, f-3, f, f+1, f+5) for f in frames)

    sway = .006*sin(phase)*(1-cos(phase))
    bend, tilt, twist = -.94*breath, 0., 0.
    pitch, roll, yaw = .85*breath, 0., 0.
    gx = gz = smile = content = lids = ears = 0.
    turn = step_l = step_r = bob = swing_arm = 0.
    back = gesture('Edge.Back', 67, 106, 153, 185)
    stretch = gesture('Stretch', 26, 76, 129, 182)
    yawn = gesture('Yawn', 40, 79, 96, 127)
    lean = gesture('Edge.Lean', 28, 75, 136, 180)
    pet = gesture('Petting', 12, 44, 96, 137)

    if name == 'Standing.Idle':
        glance = pulse(t, 86, 104, 126, 149)
        gx = .28*pulse(t, 80, 85, 121, 128)-.1*glance
        yaw, roll, smile = 5*glance, -2.8*glance, .19*glance
        lids = blink(61, 159)
    elif name == 'Weight.Shift':
        shift = pulse(t, 15, 51, 79, 118) - .7*pulse(t, 87, 122, 140, 172)
        sway += .048*shift
        tilt, twist, roll, yaw = -3.5*shift, -6*shift, 5*shift, 12*shift
        gx, lids, swing_arm = .35*shift, blink(24, 111), 4*shift
    elif name == 'Idle.Lock':
        look = pulse(t, 9, 49, 92, 142)
        sway -= .029*pulse(t, 1, 54, 99, 176)
        tilt, twist, roll, yaw = 1.8*look, -4*look, 6*look, -7*look
        pitch, gx, lids, smile = 3*look, -.51*pulse(t,3,14,78,93), blink(57,131), .32*look
    elif name == 'Stretch':
        reach = pulse(t, 48, 89, 109, 152)
        tuck = pulse(t, 2, 17, 17, 43)+.6*pulse(t, 148, 175, 175, 206)
        bend += -9*stretch + 5*tuck
        pitch += -19*reach + 4*tuck
        tilt = 4*reach*sin(phase)
        bob, content = .009*tuck, .94*reach
        p.face('Jaw.Open', .24*stretch)
    elif name == 'Yawn':
        pitch += -10*yawn + 6*pulse(t, 100, 132, 135, 164)
        roll, bend = 5*yawn, bend-3*yawn
        lids = max(blink(24, 136), pulse(t, 40, 62, 105, 125))
        p.face('Jaw.Open', .82*yawn)
        p.face('Viseme.O', .34*yawn)
        p.face('Brow.Lift.L', .38*yawn)
        p.face('Brow.Lift.R', .32*yawn)
    elif name == 'Bored':
        slump = pulse(t, 8, 51, 125, 174)
        look = pulse(t, 43, 69, 108, 141)
        sway -= .036*slump
        bend, tilt, pitch, roll, yaw = 6*slump, 2*slump, 4*slump, -9*slump, 13*look
        gx, gz = .58*pulse(t, 41, 48, 102, 111), .43*look
        lids = max(.39*slump, blink(30, 114))
        p.face('Face.Neutral', .75*slump)
        p.face('Brow.Lift.L', .43*look)
        p.face('Viseme.M', .55*pulse(t, 90, 112, 123, 153))
    elif name == 'Cursor.Look':
        # Саккада опережает поворот головы, затем глаза возвращаются к центру.
        for a, b, x, z in ((8, 44, .85, .51), (44, 84, -.92, .08), (84, 119, -.36, -.75)):
            eyes = pulse(t, a, a+6, b, b+6)
            head = pulse(t, a+4, a+23, b+4, b+24)
            gx += .76*x*(eyes-.42*head)
            gz += z*(eyes-.26*head)
            yaw += 24*x*head
            pitch -= 11*z*head
            twist += 6*x*head
        lids, roll = blink(46, 124), 4*pulse(t, 92, 110, 117, 141)
    elif name == 'Turn.90':
        step_l = pulse(t, 24, 46, 128, 151)
        step_r = pulse(t, 46, 68, 105, 128)
        turn = pulse(t, 18, 74, 99, 157)
        lead = pulse(t, 8, 27, 34, 65)-pulse(t, 88, 106, 119, 152)
        twist, yaw, gx = 13*lead, 22*lead, .6*lead
        # На обратном шаге большой палец проходит рядом с кантом Eclipse.
        swing_arm, lids = 9.5*lead, blink(18, 101)
        sway = .028*(-pulse(t, 9, 26, 32, 50)+pulse(t, 36, 55, 60, 79)
                     +pulse(t, 90, 110, 116, 134)-pulse(t, 119, 139, 142, 167))
    elif name == 'Edge.Back':
        step_r = -pulse(t,15,40,207,231)
        step_l = -pulse(t,40,65,182,207)
        turn = -pulse(t,9,67,179,236)
        pitch, bend, twist = 25.5*back, bend*(1-back)-7.5*back, 17*back
        sway -= .044*pulse(t,66,99,157,183)
        yaw = 20*back-15*pulse(t,3,24,38,67)+13*pulse(t,171,192,204,233)
        bob = .020*back
        gx,smile,lids = .55*back,.43*back,blink(32,107,181)
    elif name == 'Edge.Lean':
        bend += 21*lean
        tilt, pitch, yaw = -2*lean, -9*lean, -11*pulse(t, 77, 99, 114, 139)
        gz, smile, lids = -.57*pulse(t, 15, 29, 59, 84), .54*lean, blink(66, 147)
        bob = .015*lean
    elif name == 'Petting':
        nuzzle = sin(phase*2)*pet
        gx, gz = .4*pet, .9*pulse(t, 3, 12, 21, 41)
        pitch, roll, yaw = -7*pet+3*nuzzle, 9*pet+5*nuzzle, 8*pet
        tilt, sway = 1.8*nuzzle, .019*pet
        content, smile, ears = pulse(t, 25, 37, 103, 123), .38*pet, 14*pet+5*nuzzle
    elif name == 'Music.Nod':
        beat = pulse(t, 0, 18, 98, 120)
        sway += .023*beat*sin(phase*3)
        tilt,twist = -3.3*beat*sin(phase*3-.3),6*beat*sin(phase*3-.6)
        swing_arm = 6*beat*sin(phase*3-.8)
        pitch = beat*(2-8*cos(phase*6-.64))
        roll = beat*4*sin(phase*3)
        bob = .006*beat*(1-cos(phase*6-.65))
        smile, lids, ears = .72*beat, blink(39, 81), beat*4*sin(phase*6)
    else:
        raise ValueError(name)

    for key, value in (('Gaze.X', gx), ('Gaze.Z', gz), ('Face.Blink', lids),
                       ('Face.SoftSmile', smile), ('Face.Content', content)):
        p.face(key, value)
    # Центр поворота — середина между лодыжками, а не начало осей рига.
    root = rotation(z=90*turn)
    center = Vector((0, .059, 0))
    p.bone('Root', root, shift=center-root @ center)
    drop = .002 + .003*(1-cos(phase)) + 2*sway*sway + bob + .011*sin(pi*turn)**2
    # При опоре не смещаем таз в глубину на вдохе.
    depth = .005*breath*(1-back) + .157*back
    p.bone('Hips', rotation(), shift=Vector((sway, depth, -drop)))
    for bone, share in (('Spine', .58), ('Chest', .42)):
        p.bone(bone, rotation(share*bend, share*tilt, share*twist))
    for bone, share in (('Neck', .34), ('Head', .66)):
        p.bone(bone, rotation(share*pitch, share*roll, share*yaw))

    for s, side in SIDES:
        p.leg(side, step_l if s == 1 else step_r, turn, .030, gesture('Edge.Back',84,113,148,172) if s>0 else 0.)
        p.bone('Cat'+side, rotation(y=s*ears))
        lift = gesture('Stretch', 19, 74, 128, 186, delay=3*s)
        cover = gesture('Yawn', 15, 59, 105, 144) if s == 1 else 0.
        reach = gesture('Edge.Lean', 11, 56, 151, 195, delay=2*s)
        shoulder = -s*(9+7.2*lift+.8*breath+3*reach+2*cover)
        if name=='Music.Nod':
            shoulder-=1.9*beat*sin(phase*6)
        p.bone('Shoulder'+side, rotation(y=shoulder))
        arm = rotation(3+s*swing_arm-44*cover, s*(12-17*cover), -26*cover)
        fore = rotation(-8-2*breath-126*cover, s*(14+47*cover), -23*cover)
        hand = rotation(-6-2*breath-150*cover, s*(16+38*cover), s*(-12-8*cover))
        curl = (.27+.08*breath+.12*cover-.1*lift)*(1-reach)
        if name=='Music.Nod':
            bounce=sin(phase*6-.73)*beat
            fore=rotation(-8-2*breath-17*beat-6*bounce+s*swing_arm, s*(14-3*beat))
            hand=rotation(-6-2*breath-19*beat-7*sin(phase*6-1.12)*beat+s*swing_arm,s*(16-4*beat),s*(-12+7*beat))
            curl+=.04*beat
        arm,fore,hand=relaxed(p,side,s,arm,fore,hand,1-cover)
        if pet:
            if s>0:
                curl-=.23*pet
            else:
                arm=rotation(y=4*pet)@arm
                fore=rotation(-12*pet)@fore
                hand=rotation(-8*pet)@hand
                curl+=.19*pet
        if name=='Idle.Lock' and s>0:
            curl-=.21*pulse(t,25,58,103,137)
        if back:
            if s<0:
                arm=rotation(7*back) @ arm
                fore=rotation(-15*back) @ fore
                hand=rotation(-9*back) @ hand
            else:
                curl-=.10*back
        if lift:
            # Подъём в стороны, затем вытяжение локтей выше макушки.
            def reach_up(key,y,x,tw):
                return rotation(x,s*y) @ Quaternion(direction(p.bones[key+side]),radians(s*tw))
            cross = pulse(t,77,96,111,125)
            arm=arm.slerp(reach_up('UpperArm',-126-2*cross,14*pulse(t,77,86,119,125)-1,-5),lift)
            fore=fore.slerp(reach_up('Forearm',-153-24*cross,-3+(28+s*8)*pulse(t,77,89,115,125),-17),lift)
            hand=hand.slerp(reach_up('Hand',-165-41*cross,(1+s*10)*cross,-44+27*cross),lift)
        p.bone('UpperArm'+side, rotation(y=-shoulder) @ arm)
        p.bone('Forearm'+side, arm.inverted() @ fore)
        p.bone('Hand'+side, fore.inverted() @ hand)
        if reach:
            p.lean(side, s, reach)
        if name=='Petting': touch(p,side,s,t)
        if name=='Idle.Lock' and s>0: tuck_lock(p,t)
        if name=='Edge.Back' and s>0:
            reach_hand(p,side,s,(.121,-.146,-.419),(.84,-.65,-1),
                       (-1,.07,-.36),(0,1,0),pulse(t,65,101,155,190),pulse(t,73,105,155,187))
        p.fingers(side, curl)
        if name=='Idle.Lock' and s>0:
            # Перебираем прядь по очереди, большой палец отводим из-под указательного.
            for i,finger in enumerate(FINGERS):
                u=t-1.65*i
                close=pulse(u,40,56,79,96)
                flex=close*(.81+.13*sin((u-49)*.35))
                for k,amount in enumerate((15,19,11),1):
                    pb=p.rig.pose.bones[f'{finger}.{k:02d}.L']
                    key=pb.path_from_id('rotation_quaternion')
                    angle=amount*flex if i<4 else -1*close
                    p.keys[key]=tuple(Quaternion(p.keys[key]) @ Quaternion(X,radians(-angle)))
    return p.keys


def action(rig, name):
    if name in ('Dock.Rest', 'Dock.Breathe'):
        from . import dock
        offset = dock.DURATION if name == 'Dock.Breathe' else 0
        frames = [dock.pose(rig, offset+t) for t in range(LENGTHS[name]+1)]
    else:
        frames = [pose(rig, name, t) for t in range(LENGTHS[name]+1)]
    clip = bpy.data.actions.new(name)
    clip.use_fake_user = True
    rig.animation_data.action = clip
    try:
        for path in frames[0]:
            values = np.array([f[path] for f in frames], dtype='f')
            if path.endswith('rotation_quaternion'):
                for i in range(1, len(values)):
                    if values[i] @ values[i-1] < 0:
                        values[i] *= -1
            if name not in ("Dock.Rest","Headset.On","Headset.Off") and np.max(abs(values[0]-values[-1])) > 1e-5:
                raise ValueError((name, path, 'Разрыв на стыке'))
            for i, column in enumerate(values.T):
                times = np.arange(1, len(column)+1)
                if np.ptp(column) < 1e-7:
                    times, column = times[[0, -1]], column[[0, -1]]
                curve = clip.fcurve_ensure_for_datablock(rig, path, index=i, group_name=path.split('"')[1])
                keys = curve.keyframe_points
                keys.add(len(times))
                keys.foreach_set('co', np.column_stack((times, column)).astype('f').ravel())
                for key in keys:
                    key.interpolation = 'LINEAR'
                curve.update()
    finally:
        rig.animation_data.action = None
    locks.bake(rig, clip)
    hem.bake(rig, clip)
    from studio.wardrobe import settle
    settle.bake(rig, clip)
    if name in ("Dock.Rest", "Dock.Breathe"):
        dock.ground(rig, clip)
    return clip


def build(rig):
    """Добавить клипы к чистому RC5, сохранить все QC и нейтральный вид."""
    scene = bpy.context.scene
    if rig.animation_data_create().action or set(LENGTHS).intersection(bpy.data.actions.keys()):
        raise ValueError('Нужна копия RC5 без активного действия и одноимённых клипов')
    scene.render.fps, scene.render.fps_base = 30, 1
    return {name: action(rig, name) for name in LENGTHS}
