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

    def leg(self, side, step, weight):
        thigh, shin, foot = ('UpperLeg'+side, 'Shin'+side, 'AnkleFoot'+side)
        origin, q = self.world['Hips']
        pivot = Vector((0, .059, 0))
        heel = rotation(z=90*step)
        ankle = pivot + heel @ (self.bones[foot].head_local-pivot)
        ankle.z += .048*sin(pi*step)**2
        hip = origin + q @ (self.bones[thigh].head_local-self.bones['Hips'].head_local)
        knee = rotation(z=90*(.65*step+.35*weight))
        a, b = solve(direction(self.bones[thigh]), direction(self.bones[shin]),
                     ankle-hip, knee @ Vector((0, -1, 0)), knee)
        for bone, turn in ((thigh, a), (shin, b), (foot, heel)):
            self.bone(bone, turn, absolute=True)

    def lean(self, side, sign, reach):
        # Цели запястий неподвижны во время опоры, даже при движении груди.
        shoulder = self.tip('Shoulder'+side)
        target = Vector((sign*.205, -.263, -.489))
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


def gesture_arms(p, side, s, name, t, phase, arm, fore, hand, curl):
    """Сгиб в плоскости локтя, затем разворот ладони вокруг оси звена."""
    def oriented(bone, x, y, z, twist):
        axis = direction(p.bones[bone+side])
        return rotation(x, s*y, s*z) @ Quaternion(axis, radians(s*twist))

    def blend(a, b, w):
        return a.slerp(b, w)

    if name == 'Petting':
        # Левая кисть у ключицы со стороны короткой пряди. Правая подхватывает
        # движение с небольшой задержкой, ниже и ближе к талии.
        high = s == 1
        delay = 0 if high else 8
        rise = pulse(t-delay, 7, 43, 97, 137)
        follow = pulse(t-delay, 12, 48, 102, 141)
        soft = pulse(t-delay, 17, 52, 100, 141)
        nod = sin(phase*2-.5*s)
        if high:
            upper = oriented('UpperArm', -23+1.5*nod, 12, 0, 12)
            lower = oriented('Forearm', -111+2*nod, 28, -34+2*nod, 24)
            palm = oriented('Hand', -128+4*nod, 24, -56+4*nod, 6)
        else:
            upper = oriented('UpperArm', -9-3*nod, 10, 0, 18)
            lower = oriented('Forearm', -52-6*nod, 28, -25, 47)
            palm = oriented('Hand', -56-7*nod, 24, -36, 83)
        curl += soft*(.13+.06*nod)
    else:
        # Одна доля занимает 20 кадров. Предплечья поочерёдно подхватывают
        # акцент, кисти и пальцы дотягивают его спустя два и четыре кадра.
        delay = 0 if s == -1 else 3
        rise = pulse(t-delay, 0, 17, 96, 115)
        follow = pulse(t-delay, 2, 20, 98, 117)
        soft = pulse(t-delay, 5, 22, 97, 117)
        def rhythm(lag):
            a = (t-delay-lag)*pi/10
            return s*sin(a/2) - .48*cos(a)
        a, b, c = (rhythm(lag) for lag in (0, 2, 4))
        upper = oriented('UpperArm', -8-3*a, 9-1.5*a, 0, 18)
        lower = oriented('Forearm', -82-19*b-5*s, 28, -10+13*b, 49+6*b)
        palm = oriented('Hand', -85-21*c-5*s, 24, -14+15*c, 58+5*c)
        curl += soft*(.062+.047*rhythm(6))
    return (blend(arm, upper, rise), blend(fore, lower, follow),
            blend(hand, palm, soft), curl)


def pose(rig, name, t):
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
    elif name == 'Stretch':
        reach = pulse(t, 48, 89, 109, 152)
        tuck = pulse(t, 2, 17, 17, 43)+.6*pulse(t, 148, 175, 175, 206)
        bend += -4*stretch + 5*tuck
        pitch += -7*reach + 4*tuck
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
        swing_arm, lids = 11*lead, blink(18, 101)
        sway = .045*(-pulse(t, 9, 26, 32, 50)+pulse(t, 36, 55, 60, 79)
                     +pulse(t, 90, 110, 116, 134)-pulse(t, 119, 139, 142, 167))
    elif name == 'Edge.Lean':
        bend += 15*lean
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
        pitch = beat*(2-6*cos(phase*6))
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
    drop = .002 + .003*(1-cos(phase)) + 2*sway*sway + bob + .019*sin(pi*turn)**2
    p.bone('Hips', rotation(), shift=Vector((sway, .005*breath, -drop)))
    for bone, share in (('Spine', .58), ('Chest', .42)):
        p.bone(bone, rotation(share*bend, share*tilt, share*twist))
    for bone, share in (('Neck', .34), ('Head', .66)):
        p.bone(bone, rotation(share*pitch, share*roll, share*yaw))

    for s, side in SIDES:
        p.leg(side, step_l if s == 1 else step_r, turn)
        p.bone('Cat'+side, rotation(y=s*ears))
        lift = gesture('Stretch', 19, 74, 128, 186, delay=3*s)
        cover = gesture('Yawn', 15, 59, 105, 144) if s == 1 else 0.
        reach = gesture('Edge.Lean', 11, 56, 151, 195, delay=2*s)
        shoulder = -s*(9+6*lift+.8*breath+3*reach+2*cover)
        p.bone('Shoulder'+side, rotation(y=shoulder))
        arm = rotation(3+s*swing_arm-44*cover, s*(12-17*cover), -26*cover)
        fore = rotation(-8-2*breath-126*cover, s*(14+47*cover), -23*cover)
        hand = rotation(-6-2*breath-150*cover, s*(16+38*cover), s*(-12-8*cover))
        curl = (.27+.08*breath+.12*cover-.1*lift)*(1-reach)
        if name in ('Petting', 'Music.Nod'):
            arm, fore, hand, curl = gesture_arms(p, side, s, name, t, phase, arm, fore, hand, curl)
        if lift:
            up = rotation(y=-101*s) @ rotation(-19)
            extended = up @ rotation(-20)
            arm = (arm*(1-lift)+up*lift).normalized()
            fore = (fore*(1-lift)+extended*lift).normalized()
            hand = (hand*(1-lift)+extended*lift).normalized()
        p.bone('UpperArm'+side, rotation(y=-shoulder) @ arm)
        p.bone('Forearm'+side, arm.inverted() @ fore)
        p.bone('Hand'+side, fore.inverted() @ hand)
        if reach:
            p.lean(side, s, reach)
        p.fingers(side, curl)
    return p.keys


def action(rig, name):
    if name == 'Dock.Rest':
        from . import dock
        frames = [dock.pose(rig, t) for t in range(dock.DURATION+1)]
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
            if name != "Dock.Rest" and np.max(abs(values[0]-values[-1])) > 1e-5:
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
    if name == "Dock.Rest":
        dock.ground(rig, clip)
    return clip


def build(rig):
    """Добавить клипы к чистому RC5, сохранить все QC и нейтральный вид."""
    scene = bpy.context.scene
    if rig.animation_data_create().action or set(LENGTHS).intersection(bpy.data.actions.keys()):
        raise ValueError('Нужна копия RC5 без активного действия и одноимённых клипов')
    scene.render.fps, scene.render.fps_base = 30, 1
    return {name: action(rig, name) for name in LENGTHS}
