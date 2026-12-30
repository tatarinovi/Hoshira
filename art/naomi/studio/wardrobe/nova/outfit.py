"""Nova v2. Выкройка в координатах Body 02, h растёт к полу."""
from math import cos, sin, tau, pi

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from master.eclipse import hem, tailor
from master.eclipse.naomi_eclipse import (
    BLACK, ORIGIN, SCALE, Part, Tailor, arr, contour, front,
    g, lin, sample, sat, shoe_point, smooth,
)
from master.rig import naomi_rig


COLLECTION = '13 Nova'
CLOTH = '4d3959'
ACCENT = 'cb8ce4'


def _material(name, kind, base=None):
    mat = bpy.data.materials['Eclipse • '+kind].copy()
    mat.name = 'Nova • '+name
    if base:
        mat.diffuse_color = (*lin(base), 1.)
    return mat


def _reuse(name, accessory=False):
    """Самостоятельное лекало с исходной привязкой. Без ссылок на меш Eclipse."""
    source = bpy.data.objects['Eclipse.' + name]
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = obj.data.name = 'Nova.' + name
    obj['kind'] = source['kind'].replace('Eclipse.', 'Nova.')
    obj.data.materials[0] = _material(name, obj['kind'].split('.')[1])
    if accessory:
        obj['accessory'] = True
    bpy.data.collections[COLLECTION].objects.link(obj)
    return obj


class Piece(Part):
    """Вывод схемы Part в свою коллекцию с отдельным шейдером для каждой детали."""

    def finish(self):
        mesh = bpy.data.meshes.new('Nova.' + self.name)
        mesh.from_pydata((np.asarray(self.points)-ORIGIN)*SCALE, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        self.obj = obj
        bpy.data.collections[COLLECTION].objects.link(obj)
        obj['kind'] = 'Nova.' + self.kind
        mesh.materials.append(_material(self.name, self.kind, self.base))
        mesh.polygons.foreach_set('use_smooth', np.ones(len(mesh.polygons), bool))
        rgba = np.column_stack([self.colors, np.ones(len(self.points))]).astype('f')
        attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set('color', rgba.ravel())
        mesh.color_attributes.active_color = attr
        uv = mesh.uv_layers.new(name='Atelier')
        uv.data.foreach_set('uv', np.asarray(self.tex, dtype='f').ravel())
        if self.ink:
            mesh.materials.append(bpy.data.materials['Graphite'])
            ink = obj.modifiers.new('Ink', 'SOLIDIFY')
            ink.use_flip_normals = True
            # Замыкаем обводку по срезам запаха, иначе под отворотом
            # остаётся просвет между тканью и перевёрнутой оболочкой.
            ink.use_rim = self.name.startswith('Skirt.')
            ink.material_offset_rim = 1
            ink.offset = 1.
            ink.thickness = self.ink*SCALE[0]
            ink.material_offset = 1
            ink.show_viewport = False
        return obj


def _bind_top(obj, rig):
    """Повторяем веса кокетки RC5.1 и коррекцию на подъём ключиц."""
    mm = arr(obj.data.vertices, 'co', 3).astype(float)*1000
    rows = []
    for x, y, z in mm:
        if z > -164:
            neck = smooth((z+156)/32)
            weights = {'Neck': neck, 'Chest': 1-neck}
        else:
            chest = smooth((z+405)/130)
            spine = smooth((z+525)/135)
            weights = {'Chest': chest, 'Spine': (1-chest)*spine,
                       'Hips': (1-chest)*(1-spine)}
        shoulder = smooth((abs(x)-31)/94)*smooth((z+264)/77)*smooth((-126-z)/44)
        row = {key: value*(1-shoulder) for key, value in weights.items()}
        row['Shoulder.L' if x >= 0 else 'Shoulder.R'] = shoulder
        rows.append(row)
    naomi_rig._assign(obj, rig, rows)
    tailor._shoulder(obj, mm)
    tailor._reach(obj, rig, mm)


def _shoulder_fit(obj, body):
    # На правом плече под длинной прядью оставляем тонкую плоскую окантовку.
    # Ограничиваем расстояние до поверхности тела, сглаживая переход к шву.
    points = arr(obj.data.vertices, 'co', 3)/SCALE+ORIGIN
    for i, (x, y, h) in enumerate(points):
        weight = smooth((-x-14)/8)*smooth((x+48)/10)*smooth((-y-1)/9)
        weight *= smooth((h-182)/10)*smooth((211-h)/11)
        if weight > 0:
            point, _, _, dist = body.find_nearest(points[i])
            gap = .51+.10*(dist-1)
            points[i] += (np.array(point)-points[i])*weight*(1-gap/max(dist, .001))
    obj.data.vertices.foreach_set('co', ((points-ORIGIN)*SCALE).astype('f').ravel())
    obj.data.update()


class Pattern(Tailor):
    """Используем алгоритм раскроя Eclipse на поверхности ткани в покое."""

    def __init__(self, mesh):
        self.xyz = arr(mesh.vertices, 'co', 3)/SCALE+ORIGIN
        self.normals = arr(mesh.vertices, 'normal', 3)*[1, 1, -1]
        self.uv = arr(mesh.uv_layers['Atelier'].data, 'uv', 2)
        self.faces = mesh.polygons
        self.arm = set()


def _side_seam(tree, armhole, front_point):
    """Заводим начало диагонали под кант проймы по поверхности правого бока."""
    anchor = Vector(min(armhole, key=lambda p: abs(p[1]+8)+abs(p[2]-244)))
    points = [anchor]
    for t in np.linspace(0, 1, 15)[1:-1]:
        y = anchor.y + (front_point.y-anchor.y)*t
        h = anchor.z + (front_point.z-anchor.z)*(1-(1-t)**2) + 5*t*t*(1-t)
        hit = tree.ray_cast((-95, y, h), (1, 0, 0))[0]
        if hit is None:
            raise ValueError('Боковая тесьма вышла за пройму')
        points.append(hit)
    return points


def _tank(rig, body):
    # Кроим по уже подогнанной майке, сохраняем линию пройм и UV.
    source = bpy.data.objects['Eclipse.Turtleneck'].data
    pattern = Pattern(source)
    tank = Piece('Tank', CLOTH, 'Knit', .56)

    def border(x, y, h):
        depth = 39 if y < 6 else 37
        scoop = (x/27.1)**2 + (max(h-181, 0)/depth)**2 - 1
        strap = x+32.3+.037*(h-194)**2
        return min(h-174, scoop*20, 289-h, strap)

    def tone(p, n):
        x, y, h = p
        shade = 1-.26*g((h-269)/8)*smooth(-y/24)-.22*g((h-289)/3)
        shade -= .09*g(x/12)*smooth(y/30)
        return p, shade

    loops = pattern.cut(tank, border, tone)
    _shoulder_fit(tank.obj, body)
    _bind_top(tank.obj, rig)
    neckline = Piece('Neckline', ACCENT, 'Piping', .18)
    edging = Piece('Tank.Edges', 'b683cb', 'Piping', .15)
    armholes = {}
    for loop in loops:
        if loop[:, 2].mean() > 282:
            edging.tube(loop, .71, loop=True)
        elif abs(loop[:, 0].mean()) > 30:
            armholes['R' if loop[:, 0].mean() < 0 else 'L'] = loop
            # Под рукой утончаем валик в просвете между рукой и туловищем.
            def radius(i, points=loop):
                _, y, h = points[i]
                return .66-.31*g((y-3)/10)*smooth((h-233)/10)
            edging.tube(loop, radius, loop=True)
        else:
            neckline.tube(loop, .97, loop=True)
    for part in (edging, neckline):
        obj = part.finish()
        _shoulder_fit(obj, body)
        _bind_top(obj, rig)
    tree = BVHTree.FromPolygons(tank.points, tank.faces)
    trim = Piece('Tank.Piping', ACCENT, 'Piping', .12)
    # Одна линия идёт по диагонали от правой талии до левой бретели.
    for back, path in (
        (False, [(-23, 288.6), (-23, 279), (-25, 265), (-30, 254), (-35, 246)]),
        (False, [(-46, 254), (-42, 252), (-36, 248), (-29, 241), (-19, 235), (1, 228),
                 (19, 221), (27, 215), (30, 208), (31, 198), (31, 191), (31, 189.7)]),
        (False, [(23, 288.6), (23, 279), (25, 265), (30, 254), (38, 245), (44, 240), (49, 237)]),
        (True, [(-23, 288.6), (-23, 280), (-26, 264), (-33, 249), (-40, 240), (-45, 238)]),
        (True, [(23, 288.6), (23, 280), (26, 264), (33, 249), (40, 240), (45, 238)]),
    ):
        curve = []
        for x, h in sample(path, 6):
            q = tree.ray_cast((x, 100 if back else -100, h), (0, -1 if back else 1, 0))[0]
            if q is None or (q.y < 0) == back:
                if curve:
                    break
                continue
            curve.append(q)
        if len(curve) < 2:
            raise ValueError('Окантовка за пределами выкройки')
        diagonal = path[0][0] < 0 < path[-1][0]
        if diagonal:
            side = _side_seam(tree, armholes['R'], curve[0])
            curve = side+curve
        elif back or path[0][0] > 0:
            end = curve[-1]
            loop = armholes['R' if end.x < 0 else 'L']
            curve[-1] = Vector(min(loop, key=lambda p: (Vector(p)-end).length))
        # Плоская тесьма повторяет кривизну полотна по обеим кромкам.
        rows = []
        for i, q in enumerate(curve):
            tangent = curve[min(i+1, len(curve)-1)]-curve[max(0, i-1)]
            normal = -tree.find_nearest(q)[1]
            axis = tangent.cross(normal).normalized()
            width = 1.22 + .38*smooth(i/(len(side)+1)) if diagonal else 1.22
            row = []
            for delta, d in ((-1, .16), (-.8, .32), (0, .4), (.8, .32), (1, .16)):
                hit, n, _, _ = tree.find_nearest(q+width*delta*axis)
                row.append(trim.v(hit-n*d, .73+.88*d))
            rows.append(row)
        trim.grid(rows, wrap=False)
    _bind_top(trim.finish(), rig)


def _star(rig, tree):
    _reuse('Necklace', accessory=True)
    star = Piece('Pendant.Star', 'dfd3ec', 'Silver', .34)
    rows = []
    # Фасетированное серебро. Крепление совпадает с нижним кольцом цепочки.
    for scale, depth, light in ((.05, 2.8, 1.3), (.77, 2, 1.2),
                                (1, 1.7, .58), (1, .91, .49), (.06, .91, .47)):
        row = []
        for i in range(10):
            a = i*pi/5
            radius = scale*(6 if i % 2 == 0 else 2.98)
            x, h = radius*sin(a), 206.6-radius*cos(a)
            row.append(star.v(front(tree, x, h, depth), light*(1.04-.26*sin(a))))
        rows.append(row)
    star.grid(rows, reverse=True)
    for row, reverse in ((rows[0], True), (rows[-1], False)):
        star.face(row, [(.5+.47*sin(i*pi/5), .5+.47*cos(i*pi/5)) for i in range(10)], reverse)
    obj = star.finish()
    obj['accessory'] = True
    naomi_rig.rigid(obj, rig, 'Chest')


def _motion(piece, rig):
    """Общий с Eclipse ход ткани и веса, привязанные к уже запечённым каналам."""
    obj = piece.finish()
    vertices = obj.data.vertices
    points = arr(vertices, 'co', 3)
    basis, deltas, light = hem._cloth(points)
    vertices.foreach_set('co', basis.astype('f').ravel())
    pigment = obj.data.color_attributes['Pigment'].data
    rgba = arr(pigment, 'color', 4)
    rgba[:, :3] *= light[:, None]
    pigment.foreach_set('color', rgba.ravel())
    obj.data.update()
    naomi_rig._assign(obj, rig, [])
    hem._bind(obj, points)
    obj.shape_key_add(name='Basis', from_mix=False)
    for name, delta in zip(hem.CHANNELS, deltas):
        key = obj.shape_key_add(name=name, from_mix=False)
        key.data.foreach_set('co', (basis+delta).astype('f').ravel())
        key.slider_min = -1.
        driver = key.driver_add('value').driver
        driver.type = 'AVERAGE'
        var = driver.variables.new()
        var.type = 'SINGLE_PROP'
        var.targets[0].id = rig
        var.targets[0].data_path = f'["{name}"]'


def _band(name, edge, u, k):
    """Высота ряда и маска широкой тесьмы. Узкий кант занимает ряды 28–29."""
    width = 9.5
    if name == 'Back':
        # Остриё на шестом делении заднего полотна уходит в кант.
        # Разводим ряды даже в точке соединения, чтобы не схлопнуть грани.
        tip = 6/28
        if u <= tip and 20 <= k <= 27:
            return edge-12.5-.04*(28-k), u == tip and k >= 21
        rise = sat((u-tip)/(.4-tip))
        chevron = 13.4 + 15*rise + 3.6*smooth((u-.4)/.6)
        width = .45 + 9.05*sat(2*rise)
        stripe = u > tip
    elif name == 'Side.R':
        # Продолжаем обе кромки из-под запаха до бокового сгиба.
        taper = sat((u-.29)/.10)
        chevron = 28 + 22*min(u, .39) + 9.2*taper
        width -= 9.2*taper
        stripe = u <= .4
    else:
        chevron = 14 + 10*smooth((u-.03)/.08) + 7*min(1, u/.34)
        stripe = name == 'Side.L' and .01 < u < .44
    if k < 20:
        h = 316+(edge-chevron-width-2.5-316)*k/19
    elif k < 25:
        h = edge-chevron+(-width-.3, .1-width, .1-.5*width, .1, .5)[k-20]
    elif k < 27:
        h = edge-chevron+.5+(chevron-13.3)*(k-24)/3
    else:
        h = edge+(-12.8, -12.5, -7.4, -7.1, -.6, 0, .06)[k-27]
    return h, stripe and 21 <= k <= 23


def _wrap(rig):
    # Цельная нижняя юбка под четырьмя перекрывающимися полами запаха.
    lining = Piece('Skirt.Lining', CLOTH, 'Gabardine', .46)
    rows = []
    for t in np.linspace(0, 1, 26):
        row = []
        for a in np.arange(96)*tau/96:
            # Внутренний подол выше самой короткой кромки запаха.
            # Общая гладкая линия остаётся скрытой при любых углах обзора.
            edge = 399-6*g((cos(a-.25)-1)/.12)
            row.append(lining.v(contour(a, 318+t*(edge-318)), .95))
        rows.append(row)
    lining.grid(rows)
    _motion(lining, rig)
    # Начало и конец по талии и по подолу. В левой боковой части широкая
    # тесьма образует ломаный угол, второй ряд продолжает кант.
    for name, waist, bottom, height, pad, count in (
        ('Front', (-.72, .81), (-.74, .34), (434, 409), 3.7, 40),
        ('Side.L', (.14, 2.98), (.225, 3.13), (425, 416), 2.3, 72),
        ('Back', (2.59, 3.97), (2.91, 4.11), (427, 411), 3.8, 28),
        ('Side.R', (3.64, 5.85), (3.92, 5.71), (409, 415), 2.1, 56),
    ):
        panel = Piece('Skirt.' + name, CLOTH, 'Gabardine', .32)
        rows = []
        for k in range(34):
            row = []
            for column in range(count+1):
                u = column/count
                edge = height[0]+u*(height[1]-height[0])
                if name == 'Side.L':
                    edge -= 9*sin(pi*u)
                h, stripe = _band(name, edge, u, k)
                t = (h-316)/(edge-316)
                a = (1-u)*(waist[0]*(1-t)+bottom[0]*t)+u*(waist[1]*(1-t)+bottom[1]*t)
                flare = smooth((h-315)/96)
                depth = (.41+.59*flare)*(pad+.41*sin(pi*u)) - (1 if k == 33 else 0)
                tone = 1-.3*g(u/.055)-.24*g((1-u)/.055)-.23*g((h-324)/9)-.15*g((h-edge)/3)
                tint = ACCENT if stripe or k in (28, 29) else BLACK if k >= 32 else None
                row.append(panel.v(contour(a, h, depth), tone, tint))
            rows.append(row)
        panel.grid(rows, wrap=False)
        _motion(panel, rig)


def _boot(sign, side, rig):
    # Чистый внешний бок без шнуровки, компактная колодка и подошва RC5.1.
    for part in ('Boot', 'Boot.Collar', 'Platform', 'Boot.Seams'):
        _reuse(part+side)
    stripe = Piece('Boot.Inlay'+side, ACCENT, 'Piping', .16)
    rows = []
    for angle, h in sample([(.93, 692), (.93, 710), (.93, 722), (.92, 734),
                            (.92, 745), (.82, 755), (.73, 768.8)], 7):
        row = []
        taper = 1-.39*smooth((h-729)/22)
        for delta, d in ((-.105, .19), (-.095, .45), (0, .54), (.095, .45), (.105, .19)):
            row.append(stripe.v(shoe_point(sign, angle+delta*taper, h, d), .61+d))
        rows.append(row)
    stripe.grid(rows, wrap=False, reverse=sign < 0)
    mm = (np.array(stripe.points)-ORIGIN)*SCALE*1000
    tailor._last(mm)
    stripe.points = mm*.001/SCALE+ORIGIN
    obj = stripe.finish()
    weights = []
    for _, _, z in mm:
        w = smooth((-z-1338)/133)
        weights.append({'Shin'+side: 1-w, 'AnkleFoot'+side: w})
    naomi_rig._assign(obj, rig, weights)


def build(rig):
    """Добавить только Nova. Тело, скелет, Actions и видимость Eclipse неизменны."""
    if COLLECTION in bpy.data.collections:
        raise ValueError('Коллекция Nova уже существует')
    if any(key not in rig for key in hem.CHANNELS):
        raise ValueError('Не найдены каналы юбки Naomi RC5.1')
    collection = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(collection)
    skin = bpy.data.objects['Skin.CrownToFeet'].data
    body = BVHTree.FromPolygons(arr(skin.vertices, 'co', 3)/SCALE+ORIGIN,
                                [f.vertices[:] for f in skin.polygons])
    _tank(rig, body)
    _star(rig, body)
    _wrap(rig)
    for name in ('Waist', 'Belt', 'Belt.Piping', 'Keepers', 'Buckle', 'Holes'):
        _reuse(name)
    for sign, side in naomi_rig.SIDES:
        for name in ('Mitts', 'Mitts.Binding', 'Cuff'):
            _reuse(name+side, accessory=True)
        _boot(sign, side, rig)
    for obj in collection.objects:
        if obj.name.startswith(('Nova.Tank.Piping', 'Nova.Neckline', 'Nova.Tank.Edges', 'Nova.Cuff.',
                                'Nova.Boot.Inlay.', 'Nova.Skirt.')) and obj.name != 'Nova.Skirt.Lining':
            obj['accent'] = True
    bpy.context.view_layer.update()
    return collection
