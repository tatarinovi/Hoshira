"""Пятый проход. Цветовые пятна в общей системе головы, мазки вдоль лент."""
import bpy
from mathutils.bvhtree import BVHTree
import numpy as np

from refine_hair import bell, smooth


# Число колец и рёбер на лицевой и обратной сторонах сечения в locks.py.
WIDE = (90, 28, 10)
NARROW = (56, 10, 6)

# Долгота относительно лба, высота в мм, яркость и полуширина дуги.
# Перерыв над открытым ухом, широкая низкая дуга на затылке.
ARC = [
    (-180, 61, 1, 14), (-155, 73, .83, 12), (-146, 83, .50, 11),
    (-132, 91, .76, 11), (-114, 86, .87, 10), (-96, 94, .39, 10),
    (-85, 103, .65, 12), (-66, 101, .91, 12), (-51, 92, .51, 12),
    (-39, 84, 1, 13), (-27, 74, .69, 12), (-12, 65, .93, 12),
    (2, 60, .98, 10), (15, 61, .78, 10), (28, 70, .69, 11),
    (44, 85, .91, 11), (63, 95, .18, 10), (81, 79, 0, 12),
    (95, 56, .12, 12), (114, 47, .82, 14), (130, 57, .92, 13),
    (147, 79, .53, 12), (162, 71, .91, 14), (180, 61, 1, 14),
]


def reflection(points, u, phase):
    x, y, z = points.transpose(2, 0, 1)
    azimuth = np.degrees(np.arctan2(x, 15-y))
    angles, height, gain, width = np.transpose(ARC)
    h, power, radius = (np.interp(azimuth, angles, col) for col in (height, gain, width))
    # Каждый короткий пучок имеет свой наклон и длину. Мазки затухают
    # у кромки вместе с общей полосой, не выходя за контур пряди.
    distance = z-h+2.6*np.sin(8*u+phase)+1.8*np.cos(19*u-phase)
    fiber = np.sin(13*u+phase+1.2*np.sin(7*u+phase))
    reach = radius*(.88+.45*fiber+.20*np.sin(31*u+phase))
    wash = bell(distance/(radius*1.54))
    brush = smooth(1.48-1.2*np.abs(distance/reach))
    return power*(9*wash+25*brush+27*bell(distance/10)*fiber**4)*smooth((1-abs(u))*4)


def occluders(hair):
    """Верхние дуги всех широких прядей. Координаты в мм."""
    count, top, inside = WIDE
    strips = {obj: pts[:-2].reshape(count, top+inside, 3)[:, :top+1]
              for obj, pts in hair.items() if len(pts) == count*(top+inside)+2}
    index = {obj: i for i, obj in enumerate(strips)}
    verts = np.concatenate(list(strips.values())).reshape(-1, 3)
    i = np.arange(len(verts)).reshape(-1, count, top+1)[:, :-1, :-1].ravel()
    faces = np.stack([i, i+1, i+top+2, i+top+1], axis=1)
    return BVHTree.FromPolygons(verts.tolist(), faces.tolist()), index


def overlap(tree, face, idx):
    """Две короткие пробы вдоль поперечного сечения находят соседний слой."""
    def unit(v):
        return v/np.maximum(1.e-6, np.linalg.norm(v, axis=-1, keepdims=True))

    axis = unit(face[:, :1]-face[:, -1:])
    normal = unit(np.cross(np.gradient(face, axis=0), axis))
    start = (face+.13*normal).reshape(-1, 3).tolist()
    shade = np.zeros(face.shape[:2])
    for side in (-1, 1):
        rays = (side*axis+.43*normal).reshape(-1, 3).tolist()
        hits = (tree.ray_cast(p, d, 3.3)[3] for p, d in zip(start, rays))
        depth = np.array([d if d is not None else 3.3 for d in hits]).reshape(shade.shape)
        shade = np.maximum(shade, smooth((3.3-depth)/3))
    # Соседняя поверхность может идти почти параллельно. У шва тень
    # тогда остаётся узкой даже при пологом угле встречи.
    per_strip = (face.shape[0]-1)*(face.shape[1]-1)
    near = (min((d for _, _, k, d in tree.find_nearest_range(v, 2.2)
                 if k//per_strip != idx), default=2.2)
            for v in face.reshape(-1, 3).tolist())
    dist = np.fromiter(near, dtype=float).reshape(shade.shape)
    shade = np.maximum(shade, .93*smooth((2.2-dist)/1.9))
    for _ in range(2):
        shade[1:-1] = (shade[:-2]+2*shade[1:-1]+shade[2:])*.25
    return shade


def ribbon(name, points, tree, index):
    slim = index is None
    count, top, inside = NARROW if slim else WIDE
    rgb = np.empty_like(points)
    rgb[:] = (50, 28, 55)
    rings = points[:-2].reshape(count, top+inside, 3)
    face = rings[:, :top+1]
    x, _, z = face.transpose(2, 0, 1)
    t = np.arange(count)[:, None]/count
    u = np.cos(np.arange(top+1)*np.pi/top)[None, :]
    phase = .41*sum((k+1)*ord(ch) for k, ch in enumerate(name))
    group = name.removeprefix('Silk.')
    upper = group.startswith(('Fringe.', 'Crown.', 'Fall.'))

    # Тон вдоль плоскости ленты. Корни сходятся в общей тени пробора.
    tone = 85 + 3*np.sin(phase)+10*bell((z-68)/81)
    tone += 8*bell((z-150)/13)
    tone += 6*bell((z+96)/53)
    if upper:
        tone -= 39*bell((x-22)/15)*smooth((z-85)/32)
    elif not slim:
        tone -= 28*smooth((z+63)/71)
    tone -= 7*bell(t/.12)+8*bell((1-t)/.07)
    tone += 27*bell((z+164)/75)
    if group in ('Cascade.Inner', 'Cascade.Lining', 'Nape.Fold', 'Nape.Center', 'Fall.Inlay'):
        tone -= 14
    if group.startswith(('Temple.', 'Nape.Left.', 'Fall.')):
        tone += 17*bell((z+79)/36)

    # Лишь одна сторона в глубокой тени. Кромка расширяется и сходит
    # на нет вдоль изгиба, отбирая немного места у основной плоскости.
    side = 1 if np.sin(phase) > 0 else -1
    bend = np.sin(6*t+phase)
    shade = smooth((side*u-.61+.15*bend)/.19)
    edge = np.abs(u)
    tone -= 17*shade+7*edge**6+41*edge**16
    light = reflection(face, u, phase)
    if not upper and not name.startswith('Flyaway.'):
        light *= .12
    if slim:
        tone += 6*bell((z+102)/67)
        if name.startswith('Silk.'):
            tone -= 18*smooth((side*u+.45)/.71)
            tone += 12*bell((side*u+.54)/.35)*bell((t-.67)/.27)
    else:
        flow = side*u+.39+.12*bend
        fade = np.sin(np.pi*t)**.72
        tone += fade*(14*bell((flow+.13)/.13)-23*bell(flow/.075))
        # Один тонкий рефлекс у изгиба выделяет верхнюю ленту.
        trim = side*u+.81+.047*bend
        gleam = bell(trim/.075)*bell((t-.69-.16*np.sin(phase))/.24)
        tone += (24+10*np.cos(phase))*gleam
        cover = overlap(tree, face, index)
        light *= 1-.72*cover
        tone -= 27*cover
    value = np.maximum(33, tone+light)
    paint = rgb[:-2].reshape(rings.shape)[:, :top+1]
    paint[:] = np.stack((value, .663*value-3.8, value+6-.09*light), axis=-1)
    # Изнанка длинной ленты разворачивается к камере на обороте.
    if group.startswith(('Cascade.', 'Nape.', 'Crown.', 'Fall.')):
        reverse = rgb[:-2].reshape(rings.shape)[:, top+1:]
        v = np.cos(np.arange(1, inside)*np.pi/inside)[None, :]
        lower = rings[:, top+1:, 2]
        bounce = 13*bell((lower+81)/61)+27*bell((lower+179)/79)
        back = 45+(bounce+8*bell((v-.52+.11*bend)/.2))*(1-v**6)
        reverse[:] = np.stack((back, .65*back-3.3, back+5), axis=-1)
    return rgb


def apply():
    hair = {}
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH' or not obj.name.startswith('Hair.'):
            continue
        mesh = obj.data
        xyz = np.empty((len(mesh.vertices), 3), 'f')
        mesh.vertices.foreach_get('co', xyz.ravel())
        hair[obj] = xyz.astype(float)*1000
    tree, index = occluders(hair)
    for obj, points in hair.items():
        if obj.name == 'Hair.Scalp':
            rgb = np.array([52, 30, 58])+10*bell((points[:, 2:]-74)/64)
        else:
            rgb = ribbon(obj.name[5:], points, tree, index.get(obj))
        color = np.ones((len(rgb), 4), 'f')
        color[:, :3] = ((rgb/255+.055)/1.055)**2.4
        obj.data.color_attributes['Pigment'].data.foreach_set('color', color.ravel())

    # Свет уже лежит на пигменте. Нормаль сечения лишь уточняет тень.
    nodes = bpy.data.materials['Naomi • Hair'].node_tree.nodes
    ramp = next(n for n in nodes if n.type == 'VALTORGB')
    for stop, gain in zip(ramp.color_ramp.elements, (.79, .89, .98, 1.02)):
        stop.color = (gain, gain, gain, 1)
    stroke = next(n for n in nodes if n.type == 'MAP_RANGE'
                  and n.inputs[0].links[0].from_node.type == 'MATH')
    stroke.inputs['To Min'].default_value = .65
    stroke.inputs['From Max'].default_value = 1.12
