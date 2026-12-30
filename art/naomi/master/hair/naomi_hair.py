"""Наоми. Дополнительные кости причёски, съёмные заколки и наушники Eclipse."""
from math import cos, sin, pi, radians, sqrt, ceil
import bpy
import bmesh
from mathutils import Vector, Euler
import naomi_rig

SIDES = ((1, '.L'), (-1, '.R'))
HAIR = {
    'Fringe': ((-30, -83, 46), (-45, -84, 7)),
    'Temple.L': ((83, -22, -8), (63, -28, -84)),
    'Temple.R': ((-81, -31, -4), (-67, -37, -48)),
    'Nape.L': ((85, 58, -13), (65, 62, -102)),
    'Nape.R': ((-98, 48, -13), (-79, 55, -112)),
    'Back': ((0, 129, -10), (0, 92, -114)),
    'Fall.R': ((-105, -23, -40), (-95, -45, -131)),
    'Tip.R': ((-95, -45, -131), (-34, -80, -220)),
}


def _bones(rig):
    old = bpy.data.objects['Cat']
    group = rig.data.collections.new('Hair')
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bones = rig.data.edit_bones
    for name, (a, b) in HAIR.items():
        bone = bones.new('Hair.' + name)
        bone.head, bone.tail = Vector(a)*.001, Vector(b)*.001
        bone.parent = bones['Hair.Fall.R' if name == 'Tip.R' else 'Head']
        bone.use_connect = name == 'Tip.R'
        bone.align_roll(Vector((0, 1, 0)))
        group.assign(bone)
    for source in old.data.bones:
        bone = bones.new(source.name)
        bone.head, bone.tail = source.head_local, source.tail_local
        bone.align_roll(source.z_axis)
        bone.parent = bones['Head']
        group.assign(bone)
    bpy.ops.object.mode_set(mode='OBJECT')
    for bone in group.bones:
        bone.color.palette = 'THEME06'
        pb = rig.pose.bones[bone.name]
        pb.rotation_mode = 'QUATERNION'
        pb.lock_location = pb.lock_scale = (True,)*3
    ears = bpy.data.collections['04 Cat ears']
    ears.hide_render = ears.hide_viewport = False
    for obj in ears.objects:
        if obj.type == 'MESH':
            obj.parent = rig
            obj.modifiers['Armature'].object = rig
    data = old.data
    bpy.data.objects.remove(old, do_unlink=True)
    bpy.data.armatures.remove(data)


def _smooth(a, b, x):
    t = min(1., max(0., (x-a)/(b-a)))
    return t*t*(3-2*t)


def _strand(obj, rig):
    # Дублирующие штрихи получают тот же профиль весов, что их основа.
    name = obj.name.replace('.Silk', '')
    if 'Scalp' in name:
        naomi_rig.rigid(obj, rig, 'Head')
        return
    if 'Fringe' in name:
        bone, root, end = 'Fringe', 41, -5
    elif 'Temple' in name or 'Cheek' in name:
        bone = 'Temple.R' if 'Right' in name or 'Cheek' in name else 'Temple.L'
        root, end = 0, -77
    elif 'Cascade' in name or 'Crown.Right.01' in name or 'Flyaway.Right.Fore' in name:
        bone, root, end = 'Fall.R', -30, -111
    elif 'Left' in name and 'Fall' not in name:
        bone, root, end = 'Nape.L', -4, -91
    elif 'Right' in name or 'Fold' in name:
        bone, root, end = 'Nape.R', -26, -103
    else:
        bone, root, end = 'Back', 1, -95
    rows = []
    for v in obj.data.vertices:
        z = v.co.z*1000
        w = _smooth(root, end, z)
        row = {'Head': 1-w, 'Hair.' + bone: w}
        if bone == 'Fall.R':
            tip = _smooth(-103, -162, z)
            # Концы длинных прядей опираются на грудь, свободна середина.
            hold = .76*_smooth(-102, -215, z)
            lift = .53*_smooth(-111, -159, z)*_smooth(-212, -168, z)
            row.update({'Hair.Fall.R': w*(1-tip)*(1-hold),
                        'Hair.Tip.R': w*tip*(1-hold), 'Chest': w*hold*(1-lift),
                        'Shoulder.R': w*hold*lift})
        if name == 'Hair.Flyaway.Right.Back':
            carry = .44*_smooth(-92, -150, z)
            row['Hair.Nape.R'] -= carry
            row['Shoulder.R'] = carry
        rows.append(row)
    naomi_rig._assign(obj, rig, rows)


def hair_pose(rig, frame):
    """Аналитическая задержка по времени. Не требует расчёта предыдущих кадров."""
    def turn(t):
        return (_smooth(2, 38, t) - 2*_smooth(52, 95, t)
                + 1.55*_smooth(105, 134, t) - .55*_smooth(139, 161, t))

    def lag(n):
        return turn(frame-n)-turn(frame)

    def pulse(t, width):
        return _smooth(width, 0, abs(frame-t))

    def orient(name, pitch=0., roll=0., yaw=0.):
        pb = rig.pose.bones[name]
        if not (pitch or roll or yaw):
            pb.rotation_quaternion = (1., 0., 0., 0.)
            return
        q = pb.bone.matrix_local.to_quaternion()
        rotation = Euler(tuple(map(radians, (pitch, roll, yaw))), 'XYZ').to_quaternion()
        pb.rotation_quaternion = q.inverted() @ rotation @ q

    a = turn(frame)
    tilt = 6*turn(frame-5) - 3*pulse(129, 17)
    orient('Head', 2*a + 6*pulse(135, 17), tilt, 28*a)
    orient('Hair.Fringe', -.7*abs(lag(3)), -2*lag(3), 2*lag(3))
    for s, side in SIDES:
        flick = pulse(41 - s*6, 9) - .4*pulse(51 - s*6, 7) + pulse(119 + s*8, 10)
        orient('Cat'+side, -9*flick + 4*lag(4), 6*s*flick-3*a, 4*s*flick)
        orient('Hair.Temple'+side, s*3*lag(5), -.43*tilt-2*lag(5), 2*lag(5))
        orient('Hair.Nape'+side, 3*s*lag(7), -.53*tilt+2*lag(7), 4*lag(7))
    orient('Hair.Back', 1.8*abs(lag(7))+2.5*abs(a), -.6*tilt+3*lag(7), 6*lag(7))
    lift = 11*_smooth(-.1, -1, a) + 4.3*pulse(121, 17) + 2.2*pulse(135, 12)
    orient('Hair.Fall.R', -3*lag(7)-lift, -.7*tilt-2*lag(7), 4*lag(7))
    orient('Hair.Tip.R', -4*lag(13), -.35*tilt-5*lag(13), 5*lag(13))


INK, PLUM, VELVET = '21172b', '463353', '674c75'
SILVER, PEARL, LILAC = 'c9bada', 'fff3ff', 'd992eb'


class Part:
    """Сечения деталей в миллиметрах. Развёртка вдоль направляющей."""
    def __init__(self):
        self.vertices, self.colors, self.faces, self.islands = [], [], [], []

    def surface(self, rows, closed=False):
        # В каждой строке замкнутый профиль с отдельным швом на изнанке.
        start, n = len(self.vertices), len(rows[0])
        for row in rows:
            for point, hue in row:
                self.vertices.append(Vector(point)*.001)
                self.colors.append(tuple(c/255 for c in bytes.fromhex(hue))+(1.,))
        height = len(rows) - int(not closed)
        uv = []
        for i in range(height):
            a = start + i*n
            b = start + (i+1)%len(rows)*n
            for j in range(n):
                k = (j+1)%n
                self.faces.append((a+j, a+k, b+k, b+j))
                uv.extend([(j/n, i/height), ((j+1)/n, i/height),
                           ((j+1)/n, (i+1)/height), (j/n, (i+1)/height)])
        self.islands.append(uv)
        if not closed:
            for idx in (start, start+(len(rows)-1)*n):
                self.faces.append(tuple(range(idx, idx+n)))
                self.islands.append([(.5+.48*cos(j*2*pi/n), .5+.48*sin(j*2*pi/n)) for j in range(n)])

    def finish(self, collection, rig, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces, shade_flat=False)
        mesh.update()
        uv = mesh.uv_layers.new(name='Atelier')
        n = ceil(sqrt(len(self.islands)))
        coords = [((i%n+.02+.96*u)/n, (i//n+.02+.96*v)/n)
                  for i, island in enumerate(self.islands) for u, v in island]
        uv.data.foreach_set('uv', [x for pair in coords for x in pair])
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set('color_srgb', [x for color in self.colors for x in color])
        mesh.color_attributes.active_color = attr
        mesh.materials.append(bpy.data.materials['Naomi • Jersey'])
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        obj['kind'] = name.split('.')[0]
        naomi_rig.rigid(obj, rig, 'Head')


def _disk(part, point, profile, stretch=1., n=48, closed=False):
    part.surface([[(point(r*cos(j*2*pi/n), r*stretch*sin(j*2*pi/n), h), color)
                  for j in range(n)] for h, r, color in profile], closed)


def _emblem(part, point, size):
    # Полумесяц образован двумя дугами с общей хордой.
    def moon(u, v, h):
        return point(size*(.88*u-.475*v), size*(.475*u+.88*v), h)
    rows = []
    for i in range(33):
        a = .86+(2*pi-1.72)*i/32
        b = 1.43+(2*pi-2.86)*i/32
        x, z = cos(a), sin(a)
        y, w = .566+.767*cos(b), .767*sin(b)
        rows.append([(moon(x,z,-.25), INK), (moon(x,z,.52), LILAC),
                     (moon(.91*x+.09*y,.91*z+.09*w,1.), PEARL),
                     (moon(.1*x+.9*y,.1*z+.9*w,1.), LILAC),
                     (moon(y,w,.5), VELVET), (moon(y,w,-.25), INK)])
    part.surface(rows)
    rows = []
    for h, scale, color in [(-.32,1.,PLUM),(.45,1.,SILVER),(1.,.8,PEARL)]:
        row = []
        for j in range(8):
            a = j*pi/4
            r = scale*(.39 if j%2==0 else .13)
            row.append((point(size*(.44+r*cos(a)), size*(.29+1.27*r*sin(a)), h),color))
        rows.append(row)
    part.surface(rows)


def _clip(collection, rig, sign, side):
    clip = Part()
    def place(u, v, h):
        angle = (.594 if sign > 0 else .66) + u/108
        y = 16 if sign > 0 else 5
        return (sign*(108+h)*sin(angle), y-(108+h)*cos(angle), 61+v)

    for offset, tilt, tint in ((1., .32, SILVER), (-9., .23, LILAC)):
        rows = []
        for u, width in ((-18,.18),(-17,.8),(-15,1.),(15,1.),(17,.8),(18,.18)):
            profile = [(-2.7,-5,INK), (-2.7,2,INK), (-2.4,3,PLUM), (-1.85,3.4,tint),
                       (1.6,3.4,tint), (2.2,3.1,PEARL), (2.7,2,PLUM), (2.7,-5,INK)]
            rows.append([(place(u,offset+u*tilt+w*width,h),color) for w,h,color in profile])
        clip.surface(rows)
    def bezel(u,v,h):
        return place(u-7,v-2,h)
    _disk(clip, bezel, [(2,9,INK),(3,11,INK),(4,11.2,VELVET),(4.8,11,SILVER),
                         (5.2,10,PEARL),(5.2,9.6,INK),(5.2,8.4,PLUM)], n=36)
    _emblem(clip, lambda u,v,h: bezel(u,v,h+5.4), 7.8)
    clip.finish(collection, rig, 'Clip.Crescent'+side)


def _cup(collection, rig, sign, side):
    cup = Part()
    # Амбушюра со стороны длинных волос вынесена на толщину прядей.
    x = 113 if sign > 0 else 140
    def place(u, v, h):
        return (sign*(x+h+.075*u), 14+u, -12+v)
    _disk(cup, place, [(-19,25,INK),(-24,30,INK),(-24,36,'34273e'),(-15,41,'49374e'),
                       (-5,42,'3a2a46'),(0,41,INK),(2,33,INK),(1,24,INK)], 1.17, closed=True)
    _disk(cup, place, [(-2,37,INK),(-1,42,INK),(1.5,43,VELVET),(4,43,PLUM),
                       (4.8,43,INK),(5.1,43,LILAC),(7,43,LILAC),(7.4,43,INK),
                       (10,42,PLUM),(14,40,VELVET),(17,37,PLUM),(17.7,36,INK),
                       (17.7,34,INK),(17.7,13,PLUM)],1.14)
    _disk(cup, place, [(17.3,30,INK),(18,31,INK),(19,31,SILVER),(20,30,PEARL),
                       (20,29,VELVET),(20,28.5,LILAC),(20,27,LILAC),(20,26,INK),
                       (20.6,25,PLUM),(21,20,PLUM),(21,10,VELVET)])
    _emblem(cup, lambda u,v,h: place(u,v,h+21.2), 18)
    for j in range(7):
        a = pi*(1.5+(j-3)*.056)
        def vent(u,v,h):
            return place(32.7*cos(a)+u, 37*sin(a)+v, h)
        _disk(cup,vent, [(17.35,1.3,INK),(17.95,1.3,VELVET),(18,1,INK)],n=10)
    def hinge(u,v,h):
        return place(u+6, v+41, h)
    _disk(cup,hinge,[(-1,7,INK),(2,10,INK),(14,10,PLUM),(16,9,VELVET),
                     (16,7,INK),(17,6,SILVER),(17.4,5,PEARL),(17.4,4.6,PLUM)], n=24)
    cup.finish(collection, rig, 'Headphones.Cup'+side)


def _band(collection, rig):
    band = Part()
    rows = []
    for j in range(-56,57):
        t = j*pi/112
        radius = 147 if t < 0 else 121
        x, y, z = radius*sin(t), 20+52*(1-(1-cos(t))**1.7), 30+123*cos(t)
        normal = Vector((125*sin(t),0,radius*cos(t))).normalized()
        origin = Vector((x,y,z))
        stripe = SILVER if abs(j) in (48,49,52) else PLUM
        profile = [(-9,-5,INK),(-11,-2,INK),(-11,2,PLUM),(-10,4,VELVET),(-8,5,INK),
                   (-7.5,5,LILAC),(-6,5.1,LILAC),(-5.5,5.1,stripe),(0,5.6,stripe),
                   (5.5,5.1,stripe),(6,5.1,LILAC),(7.5,5,LILAC),(8,5,INK),
                   (10,4,VELVET),(11,2,PLUM),(11,-2,INK),(9,-5,INK),(0,-6,'372638')]
        rows.append([(origin+Vector((0,u,0))+normal*h,color) for u,h,color in profile])
    band.surface(rows)
    band.finish(collection, rig, 'Headphones.Band')


def build(rig):
    _bones(rig)
    for obj in bpy.data.collections['03 Hair'].objects:
        _strand(obj, rig)
    clips = bpy.data.collections.new('11 Clips')
    phones = bpy.data.collections.new('12 Headphones')
    for group in (clips, phones):
        bpy.context.scene.collection.children.link(group)
    for sign, side in SIDES:
        _clip(clips, rig, sign, side)
        _cup(phones, rig, sign, side)
    _band(phones, rig)
    bpy.context.view_layer.update()
