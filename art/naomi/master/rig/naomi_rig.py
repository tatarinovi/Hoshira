"""Скелет Body 02. Запускать build() на копии исходного файла."""
from collections import defaultdict
from math import radians
import bpy
from mathutils import Quaternion, Vector, geometry
from mathutils.bvhtree import BVHTree

SKIN = 'Skin.CrownToFeet'
SIDES = ((1, '.L'), (-1, '.R'))
FINGERS = ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb')
X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
Z = Vector((0, 0, 1))


def _landmarks(skin):
    # Первые сечения каждого пальца — полные кольца до разбиения сетки.
    groups = defaultdict(list)
    names = [g.name for g in skin.vertex_groups]
    for v in skin.data.vertices:
        for g in v.groups:
            if g.weight > 0:
                groups[names[g.group]].append(v.index)
    return groups, [v.co * 1000 for v in skin.data.vertices]


def _skeleton(rig, groups, p):
    data = rig.data
    categories = {name: data.collections.new(name) for name in
                  ('Body', 'Hands', 'Face', 'IK', 'Volume')}
    categories['Volume'].is_visible = False
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bones = data.edit_bones
    ik = []
    bends = []

    def add(name, parent, a, b, x=X, category='Body'):
        a, b = Vector(a), Vector(b)
        bone = bones.new(name)
        bone.head, bone.tail = a * .001, b * .001
        bone.align_roll(x.cross(b - a))
        if parent:
            bone.parent = bones[parent]
            bone.use_connect = (bone.parent.tail - bone.head).length < 1e-6 and category != 'Volume'
        bone.use_deform = category != 'IK'
        categories[category].assign(bone)
        bone.color.palette = dict(IK='THEME03', Volume='THEME13', Hands='THEME04',
                                  Body='THEME09', Face='THEME05')[category]
        return bone

    def joint(name):
        # Половина угла между соседними костями. Экспортируется и при LBS.
        b = bones[name]
        a, t = b.head * 1000, b.tail * 1000
        add('Bend.' + name, b.parent.name, a, a + .30 * (t - a), b.x_axis, 'Volume')
        bends.append(name)

    def chain(upper, lower, end, pole, a, b, c, d, x):
        delta = b - a
        pole_dir = (delta - delta.project(c - a)).normalized()
        target = b + pole_dir * 240
        add('CTRL.' + end, 'Root', c, d, x, 'IK')
        add('CTRL.' + pole, 'Root', target, target + Z * 60, X, 'IK')
        base = bones[upper]
        ref = (target - a) - (target - a).project(delta)
        angle = base.x_axis.angle(ref)
        if base.x_axis.cross(ref).dot(delta) < 0:
            angle = -angle
        ik.append((lower, end, pole, angle))

    add('Root', None, (0, 0, -1524), (0, -220, -1524))
    add('Hips', 'Root', (0, 26, -602), (0, 14, -457))
    add('Spine', 'Hips', (0, 14, -457), (0, 24, -325))
    add('Chest', 'Spine', (0, 24, -325), (0, 22, -161))
    add('Neck', 'Chest', (0, 22, -161), (0, 16, -74))
    add('Head', 'Neck', (0, 16, -74), (0, 16, 98))
    add('Jaw', 'Head', (0, -6, -26), (0, -65, -89), X, 'Face')
    for s, side in SIDES:
        eye = Vector((39.46, -41, 1.48) if s == 1 else (-40.75, -41, -.39))
        add('Eye' + side, 'Head', eye, eye - Y * 26, X, 'Face')
        hip = Vector((77 * s, 26, -602))
        knee = Vector((74 * s, 40, -969))
        ankle = Vector((78 * s, 59, -1405))
        foot = Vector((87 * s, -63, -1499))
        add('UpperLeg' + side, 'Hips', hip, knee)
        add('Shin' + side, 'UpperLeg' + side, knee, ankle)
        add('AnkleFoot' + side, 'Shin' + side, ankle, foot)
        add('Toe' + side, 'AnkleFoot' + side, foot, (87 * s, -107, -1512))
        chain('UpperLeg' + side, 'Shin' + side, 'AnkleFoot' + side,
              'Knee' + side, hip, knee, ankle, foot, X)
        shoulder = Vector((117 * s, 19, -237))
        elbow = Vector((223 * s, 24, -389))
        wrist = Vector((333 * s, -12, -592))
        palm = Vector((373 * s, -15, -679))
        axis = (elbow - shoulder).cross(wrist - elbow).normalized()
        if axis.x < 0:
            axis.negate()
        across = Vector((.92, 0, .392 * s))
        add('Shoulder' + side, 'Chest', (24 * s, 20, -214), shoulder, Y)
        add('UpperArm' + side, 'Shoulder' + side, shoulder, elbow, axis)
        add('Forearm' + side, 'UpperArm' + side, elbow, wrist, axis)
        add('Hand' + side, 'Forearm' + side, wrist, palm, across)
        chain('UpperArm' + side, 'Forearm' + side, 'Hand' + side,
              'Elbow' + side, shoulder, elbow, wrist, palm, across)
        for name in ('UpperLeg', 'Shin', 'UpperArm', 'Forearm'):
            joint(name + side)
        for finger in FINGERS:
            thumb = finger == 'Thumb'
            ids = groups[('Little' if finger == 'Pinky' else finger) + side]

            def center(row, source=ids, n=12 if thumb else 8):
                return sum((p[i] for i in source[row*n:(row+1)*n]), Vector()) / n

            if thumb:
                thenar = groups['Thenar' + side]
                points = (center(0, thenar) - Vector((6*s, -3, -5)),
                          center(3, thenar), center(4), center(11) * 1.33 - center(10) * .33)
            else:
                points = (center(0) * 2.3 - center(1) * 1.3 - Y*3.4,
                          center(4), center(9), center(15) * 1.45 - center(14) * .45)
            parent = 'Hand' + side
            for j, (a, b) in enumerate(zip(points, points[1:]), 1):
                name = f'{finger}.{j:02d}{side}'
                add(name, parent, a, b, Y * s if thumb else across, 'Hands')
                parent = name
    bpy.ops.object.mode_set(mode='OBJECT')
    pose = rig.pose.bones
    for pb in pose:
        pb.rotation_mode = 'QUATERNION'
        pb.lock_scale = (True,) * 3
        if pb.name not in ('Root', 'Hips') and not pb.name.startswith('CTRL.'):
            pb.lock_location = (True,) * 3

    for name in bends:
        constraint = pose['Bend.' + name].constraints.new('COPY_ROTATION')
        constraint.name = 'Volume'
        constraint.target = rig
        constraint.subtarget = name
        constraint.influence = .5
        constraint.owner_space = constraint.target_space = 'POSE'

    for lower, end, pole, angle in ik:
        ctrl = 'CTRL.' + end
        pose[ctrl]['IK'] = 0.0
        pose[ctrl].id_properties_ui('IK').update(
            min=0., max=1., default=0., description='0 — FK, 1 — IK с полюсом CTRL.' + pole)
        solver = pose[lower].constraints.new('IK')
        solver.name = 'IK / FK'
        solver.target = solver.pole_target = rig
        solver.subtarget = ctrl
        solver.pole_subtarget = 'CTRL.' + pole
        solver.chain_count = 2
        solver.pole_angle = -angle
        solver.use_stretch = False
        align = pose[end].constraints.new('COPY_ROTATION')
        align.name = 'IK orientation'
        align.target = rig
        align.subtarget = ctrl
        align.owner_space = align.target_space = 'POSE'
        for c in (solver, align):
            driver = c.driver_add('influence').driver
            driver.type = 'AVERAGE'
            var = driver.variables.new()
            var.type = 'SINGLE_PROP'
            var.targets[0].id = rig
            var.targets[0].data_path = pose[ctrl].path_from_id() + '["IK"]'


def _step(a, b, x):
    t = min(1., max(0., (x - a) / (b - a)))
    return t * t * (3 - 2*t)


def _weights(rig, groups, points):
    """Вес вдоль цепочки определяется положением между поперечными сечениями."""
    bones = rig.data.bones
    rows = []
    for p in points:
        x, y, z = p
        side = '.L' if x >= 0 else '.R'
        if z > -164:
            head = max(_step(-118, -71, z), _step(-20, -45, y)*_step(-128, -98, z))
            neck = _step(-156, -124, z)
            w = {'Head': head, 'Neck': (1 - head)*neck, 'Chest': (1 - head)*(1 - neck)}
        elif z > -460:
            chest = _step(-405, -275, z)
            spine = _step(-525, -390, z)
            w = {'Chest': chest, 'Spine': (1-chest)*spine, 'Hips': (1-chest)*(1-spine)}
        else:
            spine = _step(-525, -390, z)
            w = {'Hips': 1-spine, 'Spine': spine}
        if -264 < z < -126:
            shoulder = _step(31, 125, abs(x)) * _step(-264, -187, z) * _step(-126, -170, z)
            w = {b: v*(1-shoulder) for b, v in w.items()}
            w['Shoulder' + side] = shoulder
        rows.append(w)

    for s, side in SIDES:
        def bend(parent, child, t):
            # Три кости с непрерывным переходом, суммарный вес всегда равен 1.
            return {parent: (1-t)**2, 'Bend.' + child + side: 2*t*(1-t), child + side: t*t}

        def mix(a, b, t):
            return {a + side: 1-t, b + side: t}

        for i in groups['Region.Pelvis'] + groups['Region.Foot' + side]:
            x, y, z = points[i]
            if s*x < 0 or z > -527:
                continue
            if z > -824:
                t = _step(-527, -797, z)
                w = bend('Hips', 'UpperLeg', t)
                center = _step(60, 5, abs(x))
                share = .5*_step(52, 0, abs(x))
                w['Hips'] += t*(1-t)*center
                w['Bend.UpperLeg' + side] *= 1-center
                w['UpperLeg' + side] += t*(1-t)*center
                other = 'UpperLeg' + ('.R' if s == 1 else '.L')
                w[other] = w['UpperLeg' + side]*share
                w['UpperLeg' + side] *= 1-share
                rows[i] = w
            elif z > -1250:
                rows[i] = bend('UpperLeg'+side, 'Shin', _step(-810, -1135, z))
            elif y > -15:
                rows[i] = mix('Shin', 'AnkleFoot', _step(-1338, -1471, z))
            else:
                rows[i] = mix('AnkleFoot', 'Toe', _step(-29, -91, y))
        arm = set(groups['Region.Arm' + side])
        palm = set(groups['Region.Hand' + side])
        elbow = bones['Forearm' + side].head_local * 1000
        wrist = bones['Hand' + side].head_local * 1000
        for i in arm | palm:
            p = points[i]
            x, y, z = p
            if z > -331:
                t = _step(-72, 114, (s*x-122)*.52 - (z+227)*.85)
                t += .055*_step(-254, -192, z)*_step(115, 163, abs(x))*(1-t)
                w = bend('Shoulder'+side, 'UpperArm', t)
                chest = _step(136, 105, abs(x)) * _step(-182, -234, z)*_step(-297, -246, z)
                rows[i] = {k: v*(1-chest) for k, v in w.items()}
                rows[i]['Chest'] = chest
            elif z > -507:
                t = _step(-77, 77, (p-elbow).dot(Vector((s*.48, -.064, -.875))))
                rows[i] = bend('UpperArm'+side, 'Forearm', t)
            else:
                t = _step(-42, 42, (p-wrist).dot(Vector((s*.405, -.05, -.912))))
                rows[i] = mix('Forearm', 'Hand', t)

        for finger in FINGERS:
            names = [f'{finger}.{k:02d}' + side for k in (1, 2, 3)]
            thumb = finger == 'Thumb'
            zone = groups[('Little' if finger == 'Pinky' else finger) + side]
            if thumb:
                zone = zone + groups['Thenar' + side]
            starts = [bones[n].head_local * 1000 for n in names]
            axes = [(bones[n].tail_local-bones[n].head_local).normalized() for n in names]
            for i in zone:
                d1, d2, d3 = [(points[i]-o).dot(axis) for o, axis in zip(starts, axes)]
                a = _step(-5, 23, d1) if thumb else _step(-5, 16, d1)
                b = _step(-12, 12, d2)
                c = _step(-9, 9, d3)
                rows[i] = {'Hand'+side: 1-a, names[0]: a*(1-b), names[1]: a*b*(1-c), names[2]: a*b*c}
    # Сглаживаем переход от проймы к дельтовидной мышце по рёбрам,
    # включая общие вершины кожи корпуса. У фаланг — только перепонки.
    edges = [e.vertices[:] for e in bpy.data.objects[SKIN].data.edges]
    neighbors = defaultdict(list)
    for a,b in edges:
        neighbors[a].append(b)
        neighbors[b].append(a)
    shoulders = [i for i,p in enumerate(points) if abs(p.x)>28 and -357<p.z<-116]
    hands = groups['Region.Hand.L'] + groups['Region.Hand.R']
    for subset, count in ((shoulders, 16), (hands, 8)):
        for j in range(count):
            batch = {}
            for i in subset:
                weights = defaultdict(float)
                for k in neighbors[i] + [i, i]:
                    for name, value in rows[k].items():
                        weights[name] += value
                batch[i] = _clean(weights)
            for i,w in batch.items():
                rows[i] = w
    # Контур над головкой плеча следует за ключицей только частично.
    for i in shoulders:
        x,y,z=points[i]
        crest = _step(73, 121, abs(x))*_step(172, 125, abs(x))
        crest *= _step(-211, -167, z)*_step(61, 20, abs(y-20))
        if crest:
            side = '.L' if x>0 else '.R'
            key = 'Shoulder'+side
            w = rows[i].get(key, 0.)*.48*crest
            if w:
                rows[i][key] -= w
                rows[i]['Chest'] = rows[i].get('Chest', 0.) + w
    return rows


def _clean(row):
    weights = sorted(((v, name) for name, v in row.items() if v > 1e-6), reverse=True)[:4]
    total = sum(v for v, _ in weights)
    if not total:
        raise ValueError('Нет весов')
    return {name: v/total for v, name in weights}


def _assign(obj, rig, rows):
    groups = obj.vertex_groups
    active = groups.active_index
    bins = defaultdict(lambda: defaultdict(list))
    for i, weights in enumerate(rows):
        for name, v in _clean(weights).items():
            bins[name][v].append(i)
    for name, weights in bins.items():
        if name in groups:
            raise ValueError(f'Группа {name} уже есть на {obj.name}')
        group = groups.new(name=name)
        for weight, indices in weights.items():
            group.add(indices, weight, 'REPLACE')
    groups.active_index = active
    mod = obj.modifiers.new('NaomiRig', 'ARMATURE')
    mod.object = rig
    mod.use_deform_preserve_volume = True
    mod.use_bone_envelopes = False
    obj.modifiers.move(len(obj.modifiers)-1, 0)
    if not obj.parent:
        world = obj.matrix_world.copy()
        obj.parent = rig
        obj.matrix_world = world
    return obj


def rigid(obj, armature, bone):
    """Жёсткая деталь с единственным влиянием."""
    if bone not in armature.data.bones:
        raise KeyError(bone)
    return _assign(obj, armature, [{bone: 1.}] * len(obj.data.vertices))


def bind(obj, armature):
    """Барицентрическая интерполяция по ближайшему треугольнику исходной кожи."""
    skin = bpy.data.objects[SKIN]
    mesh = skin.data
    points = [v.co.copy() for v in mesh.vertices]
    triangles = [t.vertices[:] for t in mesh.loop_triangles]
    tree = BVHTree.FromPolygons(points, triangles, all_triangles=True)
    names = {g.index: g.name for g in skin.vertex_groups if g.name in armature.data.bones}
    space = skin.matrix_world.inverted() @ obj.matrix_world
    rows = []
    for v in obj.data.vertices:
        co, _, idx, _ = tree.find_nearest(space @ v.co)
        ids = triangles[idx]
        bary = geometry.barycentric_transform(co, *(points[i] for i in ids), X, Y, Z)
        weights = defaultdict(float)
        for i, w in zip(ids, bary):
            for g in mesh.vertices[i].groups:
                if g.group in names:
                    weights[names[g.group]] += g.weight * w
        rows.append(weights)
    return _assign(obj, armature, rows)


def build():
    """Создать один объект NaomiRig и связать кожу и примерочный комплект."""
    data = bpy.data.armatures.new('NaomiRig')
    rig = bpy.data.objects.new('NaomiRig', data)
    collection = bpy.data.collections.get('09 Rig')
    if collection is None:
        collection = bpy.data.collections.new('09 Rig')
        bpy.context.scene.collection.children.link(collection)
    collection.objects.link(rig)
    rig.show_in_front = True
    data.display_type = 'STICK'
    skin = bpy.data.objects[SKIN]
    groups, points = _landmarks(skin)
    _skeleton(rig, groups, points)
    _assign(skin, rig, _weights(rig, groups, points))
    for name in ('Fit.Top', 'Fit.Briefs'):
        bind(bpy.data.objects[name], rig)
    bpy.context.view_layer.update()
    return rig


def rotate(rig, name, axis, degrees):
    """Задать вращение вокруг мировой оси покоя до движения родителя."""
    pb = rig.pose.bones[name]
    local = pb.bone.matrix_local.to_3x3().transposed() @ Vector(axis)
    pb.rotation_quaternion = Quaternion(local, radians(degrees))


def body_pose(rig, frame):
    """Плавный тест из пяти поз с точным возвратом в A-позу, без ключей."""
    pose = rig.pose.bones

    def phase(center):
        return _step(30, 0, abs(frame - center))

    fist, reach, turn, squat, sit = map(phase, (31, 61, 91, 121, 151))
    pelvis = -6*squat - 13*sit
    thigh = -54*squat - 86*sit
    shin = 27*squat + 1*sit
    # Вычисляем сдвиг таза из поворота обоих звеньев. Стопы стоят на полу.
    femur = rig.data.bones['UpperLeg.L']
    leg = femur.tail_local - femur.head_local
    tibia = rig.data.bones['Shin.L']
    calf = tibia.tail_local - tibia.head_local
    offset = leg - Quaternion(X, radians(thigh)) @ leg + calf - Quaternion(X, radians(shin)) @ calf
    pose['Hips'].location = rig.data.bones['Hips'].matrix_local.to_3x3().transposed() @ offset
    rotate(rig, 'Hips', X, pelvis)
    rotate(rig, 'Spine', Z, 13*turn)
    rotate(rig, 'Chest', Z, 15*turn)
    rotate(rig, 'Neck', Z, 13*turn)
    rotate(rig, 'Head', Z, 20*turn)
    for bone, angle in (('Spine', 15*squat + 7*sit), ('Chest', 12*squat + 6*sit),
                        ('Neck', -7*squat), ('Head', -10*squat)):
        pb = pose[bone]
        axis = pb.bone.matrix_local.to_3x3().transposed() @ X
        pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(axis, radians(angle))
    for s, side in SIDES:
        rotate(rig, 'UpperLeg' + side, X, thigh - pelvis)
        rotate(rig, 'Shin' + side, X, shin - thigh)
        rotate(rig, 'AnkleFoot' + side, X, -shin)
        rotate(rig, 'Shoulder' + side, Y, -s*15*reach)
        rotate(rig, 'UpperArm' + side, Y, -s*86*reach)
        pb = pose['UpperArm' + side]
        axis = pb.bone.matrix_local.to_3x3().transposed() @ X
        pb.rotation_quaternion = pb.rotation_quaternion @ Quaternion(
            axis, radians(-19*reach - 58*squat - 12*sit - 8*fist))
        rotate(rig, 'Forearm' + side, X, -13*reach - 37*squat - 30*sit - 23*fist)
        rotate(rig, 'Hand' + side, X, -5*fist)
        for finger, angles in zip(FINGERS, ((62, 86, 56), (62, 85, 55), (59, 85, 53),
                                             (49, 83, 53), (22, 19, 23))):
            for j, angle in enumerate(angles, 1):
                pb = pose[f'{finger}.{j:02d}{side}']
                pb.rotation_quaternion = Quaternion(X, radians(angle*fist*(1 if finger == 'Thumb' else -1)))

                if finger == 'Thumb' and j == 1:
                    axis = pb.bone.matrix_local.to_3x3().transposed() @ Vector((.92, 0, .392*s))
                    pb.rotation_quaternion = Quaternion(axis, radians(-33*fist - 21*fist*(1-fist))) @ pb.rotation_quaternion
