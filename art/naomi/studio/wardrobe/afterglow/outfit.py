"""Afterglow • одежда в координатах лекал Body 02, h направлена вниз."""
from collections import defaultdict
from math import cos, sin, pi, tau

import bpy
import numpy as np

from master.eclipse.naomi_eclipse import Part, Tailor, SCALE, ORIGIN, g, smooth, sample
from master.rig import naomi_rig
from . import contact, knit

COLLECTION = '15 Afterglow'
LAVENDER = 'e1caf7'
RIBBON = 'e2c9f6'


class Piece(Part):
    """Выкройка с собственными UV и весами, без записи в коллекцию Eclipse."""
    def __init__(self, kit, name, base=LAVENDER, strip=knit.BODY, ink=.49):
        super().__init__(name, base, 'Jersey', ink)
        self.collection, self.rig, self.textures = kit
        self.strip = strip
        self.joints = []

    def rings(self, rows, reverse=False, fraction=1):
        self.grid(rows, reverse=reverse)
        low, high = self.strip
        self.tex = [(u * fraction, high - v * (high - low)) for u, v in self.tex]

    def trim(self, n, seams):
        """Раскроить проймы, удалить неиспользуемые вершины и сохранить UV."""
        faces, tex = [], []
        for i, face in enumerate(self.faces):
            row, column = divmod(i, n)
            if row < 8 and any((column-start+8) % n < 16 for start in seams):
                continue
            faces.append(face)
            tex.extend(self.tex[4*i:4*i+4])
        ids = sorted({v for f in faces for v in f})
        index = {v: i for i, v in enumerate(ids)}
        self.faces = [[index[v] for v in f] for f in faces]
        self.tex = tex
        self.points = [self.points[i] for i in ids]
        self.colors = [self.colors[i] for i in ids]
        self.joints = [self.joints[i] for i in ids]

    def finish(self):
        name = 'Afterglow.' + self.name
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata((np.asarray(self.points) - ORIGIN) * SCALE, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        self.collection.objects.link(obj)
        obj['kind'] = 'Afterglow.' + ('Knit' if self.strip else 'Jersey')
        obj['knit'] = bool(self.strip)
        obj['accent'] = bool(self.strip) or self.name.startswith('Star.')
        mesh.polygons.foreach_set('use_smooth', np.ones(len(mesh.polygons), bool))
        attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        rgba = np.column_stack([self.colors, np.ones(len(self.points))]).astype('f')
        attr.data.foreach_set('color', rgba.ravel())
        mesh.color_attributes.active_color = attr
        uv = mesh.uv_layers.new(name='Atelier')
        uv.data.foreach_set('uv', np.asarray(self.tex, dtype='f').ravel())
        mesh.materials.append(knit.material(name, self.rgb, self.textures if self.strip else None))
        if self.ink:
            mesh.materials.append(bpy.data.materials['Graphite'])
            mod = obj.modifiers.new('Ink', 'SOLIDIFY')
            mod.use_flip_normals = True
            mod.use_rim = False
            mod.offset = 1.
            mod.thickness = self.ink * SCALE[0]
            mod.material_offset = 1
            mod.show_viewport = False
        if self.joints:
            assert len(self.joints) == len(self.points)
            naomi_rig._assign(obj, self.rig, self.joints)
        else:
            naomi_rig.bind(obj, self.rig)
        return obj


def trunk_weights(x, h):
    chest = smooth((296 - h) / 55)
    spine = smooth((347 - h) / 57)
    t = smooth((h - 347) / 115)
    side = '.L' if x > 0 else '.R'
    # Подол переходит между ногами плавно даже на широком шаге.
    other = '.R' if x > 0 else '.L'
    share = .5 * smooth((28 - abs(x))/28)
    bend = 2*t*(1-t) + 2*share*t*t
    return {'Chest': chest, 'Spine': (1 - chest) * spine,
            'Hips': (1 - chest) * (1 - spine) * (1 - t)**2,
            'Bend.UpperLeg' + side: bend*(1-share), 'Bend.UpperLeg' + other: bend*share,
            'UpperLeg' + side: t*t*(1-2*share)}


def arm_weights(x, y, h):
    side = '.L' if x > 0 else '.R'
    x = abs(x)
    def bend(parent, child, t):
        return {parent + side: (1 - t)**2, 'Bend.' + child + side: 2 * t * (1 - t),
                child + side: t*t}
    if h < 264:
        w = smooth(((x - 52)*.52 + (h - 220)*.85 + 30) / 79)
        return bend('Shoulder', 'UpperArm', w)
    if h < 343:
        w = smooth(((x - 94.5)*.48 - (y - 10)*.064 + (h - 289)*.875 + 32) / 64)
        return bend('UpperArm', 'Forearm', w)
    w = smooth(((x - 141)*.405 - (y + 5)*.05 + (h - 375)*.912 + 18) / 36)
    return {'Forearm' + side: 1 - w, 'Hand' + side: w}


def sweater(kit):
    # Перед, спинка и боковые швы. Контур не обтягивает талию.
    body = Piece(kit, 'Pullover')
    shape = [(221, 53, 38, 46), (228, 53, 44, 46), (238, 53, 55, 45),
             (252, 53, 60, 44), (265, 51, 57, 43), (284, 48, 49, 42),
             (305, 48, 43, 41), (322, 52, 41, 41), (342, 62, 42, 45),
             (353, 71, 44, 57), (361, 74, 44, 62), (366, 74, 43, 65),
             (371, 72, 42, 66), (373, 69, 39, 64)]
    hem = Piece(kit, 'Hem', RIBBON, knit.RIB)
    hem_shape = [(360, 65, 38, 56), (369, 68, 41, 61), (379, 70, 41, 66),
                 (392, 72, 40, 69), (394, 72, 39, 69), (394.5, 71.5, 38, 68)]
    for piece, profile in [(body, shape), (hem, hem_shape)]:
        rings = []
        for h, width, front, back in sample(profile, 2):
            row = []
            for a in np.arange(80) * tau / 80 - pi/2:
                s, c = sin(a), cos(a)
                folds = .63*sin(7*a + h/30) + .38*sin(12*a - h/19) + .3*sin(15*a + h/22)
                d = folds * (1.5 + 1.25*g((h-359)/15)) if piece == body else .26*folds
                q = .5 * (back + front)
                x = s * (width + d) * (1 + .13*c*c)
                y = back - q - c * (q + d) * (1 + (.23 + .085*g((h-249)/26))*s*s)
                y += 5 * smooth((h-354)/17) * max(-c, 0) * g((abs(x)-47)/16)
                tuck = g((abs(x)-39)/14) * g((h-290)/16) * max(c, 0)
                y += 10*tuck
                y -= .7*g((x+28)/8)*g((h-266)/10)*smooth(-y/30)
                x -= 4*s*tuck
                z = h + (1.7*sin(4*a+.2) + 1.3*sin(2*a-.3) - 1.5*c)*smooth((h-310)/45)
                # Расширенная ластовица у проймы поддерживает отворот при подъёме рук.
                gusset = smooth((abs(x)-17)/23) * smooth((249-h)/28)
                z -= .6*gusset
                x += s*5*gusset
                tone = 1 + .057*d - .13*g((h-234)/7) - .105*g((h-276)/12)*max(c, 0)
                tone -= (.18 if piece == body else .27)*g((h-372)/4)
                row.append(piece.v((x, y, z), tone))
                blend = trunk_weights(x, z)
                if gusset:
                    shoulder = '.L' if x > 0 else '.R'
                    blend = {'Chest': 1 - .8*gusset, 'Shoulder' + shoulder: .8*gusset}
                piece.joints.append(blend)
            rings.append(row)
        piece.rings(rings)
        if piece == hem:
            piece.finish()
    return body


def brace_shoulder(point, weights):
    # При опоре на ладонь правая рука отводится за спину.
    x, y, h = point
    if x >= -25 or y <= 15 or h >= 252:
        return point, weights
    brace = .45*smooth((y-15)/18)*g((x+51)/18)*smooth((252-h)/18)
    for k in weights:
        weights[k] *= 1-brace
    weights['Bend.UpperArm.R'] = weights.get('Bend.UpperArm.R', 0.) + brace
    return (x, y + 6*brace, h), weights


def collar(kit):
    band = Piece(kit, 'Foldover', RIBBON, knit.RIB)
    rows = []
    profile = [(210, 75, 31, 44), (209, 76, 32, 45), (209.2, 76, 34, 44),
               (211, 77, 35, 45), (218, 80, 40, 47), (227, 85, 49, 49),
               (232, 88, 54, 49), (234, 88, 55, 48), (235, 86, 54, 46),
               (234, 82, 50, 45)]
    for h, width, front, back in profile:
        row = []
        for a in np.arange(100) * tau/100 - pi/2:
            s, c = sin(a), cos(a)
            q = .5*(front+back)
            x = s * width * (1 + .185*c*c)
            y = back - q - c*q*(1 + .16*s*s) + 6*s*s
            z = h + 3*c*c + 1.2*sin(a*3)
            fall = max(0, c)**4 * smooth((226 - h)/15)
            z += 9 * fall
            y -= 7 * fall
            y += 12 * smooth((abs(x)-34)/39) * max(c, 0) * smooth((h-212)/18)
            y -= 3 * max(c, 0) * smooth((h-211)/14)
            w = smooth((abs(x)-31)/36)
            # Ближний край отворота остаётся на груди, когда рука ложится вдоль дока.
            w *= 1 - .85*smooth((-y-9)/24)*smooth((-x-22)/24)*smooth((85+x)/16)
            blend = {name: weight * w for name, weight in arm_weights(x, y, z).items()}
            point, weights = brace_shoulder((x,y,z), dict(blend, Chest=1-w))
            row.append(band.v(point, .99 + .08*g((h-211)/3) - .18*g((h-235)/2)))
            band.joints.append(weights)
        rows.append(row)
    band.rings(rows)
    band.finish()


def sleeve(kit, sign, side):
    arm = Piece(kit, 'Sleeve' + side, LAVENDER, knit.SLEEVE)
    # Высота центра, абсцисса, глубина, радиусы, наклон кольца.
    profile = [(215, 57, 9, 23, 28, 0), (224, 59, 9, 23, 28, 0),
               (236, 63, 9, 23, 26, .16), (252, 72, 9, 23.5, 25, .38),
               (273, 83, 9, 22, 24, .52), (288, 93, 10, 22, 23, .54),
               (299, 99, 8, 24, 24, .49), (319, 109, 4, 25, 25, .48),
               (331, 116, 1, 26, 25, .46), (341, 121, -1, 27, 25, .46),
               (347, 125, -2, 25, 23, .46), (352, 128, -3, 21, 19, .46),
               (355, 130, -4, 17, 15, .46)]
    cuff = Piece(kit, 'Cuff' + side, RIBBON, knit.RIB)
    cuff_profile = [(349, 127, -3, 16.5, 15, .46), (354, 130, -4, 17.5, 15, .46),
                    (360, 133, -4, 17, 15, .46), (374, 140, -5, 16.1, 13.8, .46),
                    (377, 141.5, -5, 16, 13.6, .46), (378, 142, -5, 15.5, 13.2, .46),
                    (377, 141.5, -5, 13, 11, .46)]
    for part, path in [(arm, profile), (cuff, cuff_profile)]:
        rows = []
        for h, cx, cy, width, depth, angle in sample(path, 2):
            row = []
            for a in np.arange(36)*tau/36 - pi/2:
                s, c = sin(a), cos(a)
                fold = .76*sin(5*a + h/19) + .45*sin(7*a - h/33) + .57*cos(3*a+h/12)
                d = fold * (.8 + .81*g((h-348)/11)) if part == arm else fold*.11
                # Чуть меньше сборки на стороне, которая касается живота.
                if part == arm:
                    d -= 6*g((h-337)/13)*g((s+.83)/.33)*g((c-.54)/.43)
                x = sign*(cx + (width+d)*s*cos(angle))
                y = cy - c*(depth+d)
                z = h - (width+d)*s*sin(angle)
                tone = 1 + .066*d - .16*g((h-236)/7) - .23*g((h-354)/5)
                row.append(part.v((x, y, z), tone))
                part.joints.append(arm_weights(x, y, z))
            rows.append(row)
        part.rings(rows, reverse=sign < 0, fraction=.25 if part == cuff else 1)
        if part == cuff:
            part.finish()
    star = Piece(kit, 'Star' + side, '5c396f', None, .11)
    thread = []
    for i in range(10):
        a = pi*i/5
        r = 6.9 if i%2 == 0 else 3.28
        u, v = r*sin(a), -r*cos(a)
        thread.append((sign*(135.3 + u*cos(.46) + v*sin(.46)),
                       -19.83 + .024*u*u + .012*v, 364.7 + v*cos(.46) - u*sin(.46)))
    star.tube(thread, .88, sides=6, loop=True)
    star.joints = [arm_weights(*p) for p in star.points]
    star.finish()['accessory'] = True
    return arm


def shorts(kit):
    piece = Piece(kit, 'Shorts', '45324f', None, .56)
    def border(x, y, h):
        return min(h-325, 415-h-.073*(abs(x)-33), 79-abs(x))
    def allowance(p, n):
        x, y, h = p
        q = p + n*(1.73-.99*g(x/6)*smooth((h-398)/15))
        if y>30:
            q[1] += 11*g(x/12)*g((h-398)/22)
        if y<0 and h<401:
            q[1] -= 4*g(x/17)*g((h-391)/15)
        return q, .96-.35*g((h-395)/11)-.30*g((border(x, y, h)-2)/1.1)
    Tailor().cut(piece, border, allowance)


def join_sleeve(body, arm, sign):
    # Концы двух выкроек совпадают в rest pose и после скиннинга.
    # Соединяем две вертикальные кромки и нижнюю дугу подмышки.
    for i in range(9):
        for j in (range(-8, 9) if i == 8 else (-8, 8)):
            a = 80*i + ((40 if sign > 0 else 0) + sign*j) % 80
            b = 36*i + (-j) % 36
            point = .55*np.array(body.points[a]) + .45*np.array(arm.points[b])
            x, y, h = point
            seam = arm_weights(x, y, h)
            w = .45 if i < 8 else .51
            weights = {k: v*w for k, v in seam.items()}
            weights['Chest'] = 1-w
            body.points[a] = arm.points[b] = point
            body.joints[a] = arm.joints[b] = weights
    arm.trim(36, [0])


def fair_seams(parts):
    # Единая окрестность по обе стороны линии шва, отдельные острова UV.
    ids, edges, refs = {}, defaultdict(set), defaultdict(list)
    for part in parts:
        vertices = [ids.setdefault(tuple(p), len(ids)) for p in part.points]
        for i, index in enumerate(vertices):
            refs[index].append((part, i))
        for face in part.faces:
            for a, b in zip(face, face[1:] + face[:1]):
                edges[vertices[a]].add(vertices[b])
                edges[vertices[b]].add(vertices[a])
    pos = np.array(list(ids))
    strength = {}
    bones = {}
    for i, (x,y,h) in enumerate(pos):
        f = smooth((abs(x)-29)/19)*smooth((89-abs(x))/17)*smooth((293-h)/22)
        if not f:
            continue
        part, index = refs[i][0]
        bones[i] = part.joints[index]
        strength[i] = f
    for _ in range(9):
        updates = {}
        for i, f in strength.items():
            center = pos[list(edges[i])].mean(axis=0)
            delta = f * .46 * (center - pos[i])
            if pos[i,2] < 227:
                delta[2] = 0
            weights = defaultdict(float)
            for j in edges[i]:
                part, index = refs[j][0]
                for k, v in bones.get(j, part.joints[index]).items():
                    weights[k] += f * .79 * v / len(edges[i])
            for k, v in bones[i].items():
                weights[k] += (1 - f * .79)*v
            updates[i] = pos[i] + delta, weights
        for i, (point, weights) in updates.items():
            pos[i], bones[i] = point, weights
    for i, f in strength.items():
        x,y,h = pos[i]
        pos[i,1] += f * (6.2*smooth((y+8)/27)-2.5) * smooth((259-h)/25)
        # Не тянуть перед свитера вслед за локтем. Рядом с проймой
        # переносим опору от грудной клетки к плечевой кости.
        face = smooth((-y-19)/19) * smooth((63-abs(x))/14)
        pos[i,1] -= 5.8 * face * g((h-255)/18)
        # Допуск для сложенной на животе руки и поднятого локтя.
        ease = smooth(x/19) * g((h-278)/8) * g((abs(x)-48)/10) * smooth((-y-10)/15)
        pos[i,1] += 5*ease
        pos[i,0] -= 2*ease
        underarm = g((x+51)/10)*g((h-272)/11)*smooth((-y-9)/15)
        pos[i,1] -= 4.1*underarm
        pos[i,0] -= 2*underarm
        pos[i,1] -= 3 * g((abs(x)-62)/8) * g((h-244)/15) * smooth((-y-8)/17)
        share = face * smooth((h-221)/21)
        targets = {'Chest': 1.}
        if y > -35 and abs(x) > 54:
            targets = arm_weights(x, y, h)
            share = smooth((abs(x)-54)/12) * smooth((y+35)/11)
            if h > 263:
                share *= smooth((abs(x)-51)/14)
        for k in bones[i]:
            bones[i][k] *= 1-share
        for k,v in targets.items():
            bones[i][k] += v*share
        # Обе кромки правой проймы должны сохранять общий припуск и веса.
        x, y, h = pos[i]
        support = .56*smooth((-y-9)/21)*smooth((-x-29)/19)*smooth((82+x)/21)*smooth((285-h)/20)
        if support:
            for k in bones[i]:
                bones[i][k] *= 1-support
            bones[i]['Chest'] += support
        if x < 0 and y > 4:
            pad = g((x+55)/13)*smooth((y-4)/12)*smooth((293-h)/13)
            pos[i,1] += 3.6*pad
            pos[i,0] += 4.5*pad*g((h-281)/8)
        pos[i], bones[i] = brace_shoulder(pos[i], bones[i])
        for part, index in refs[i]:
            part.points[index] = pos[i]
            part.joints[index] = bones[i]


def ease_left(point):
    """Припуск общего шва под локтем и более плоский низ свободного рукава."""
    x, y, h = point
    if 30 < x < 55 and -24 < y < 4:
        tuck = g((x-47)/8)*g((h-288)/10)*smooth((y+24)/10)*smooth((4-y)/6)*smooth((55-x)/4)
        return x - 1.7*tuck, y + .5*tuck, h
    if x <= 55 or y >= 1 or h < 240:
        return point
    front = smooth((-y-4)/9)
    elbow = smooth((x-55)/7)*smooth((89-x)/15)*g((h-277)/14)*front*smooth((34+y)/11)
    fold = smooth((x-67)/12)*smooth((100-x)/10)*g((h-281)/12)*front
    cuff = 3.1*g((x-121)/24)*g((h-339)/14)*smooth((-y-10)/9)
    # Мягкий залом в локтевом сгибе исключает лишнее натяжение.
    bend = 4*g((x-123)/22)*g((h-307)/22)*min(1.,(1-y)/13)*min(1.,max(0.,(x-70)/20))
    return x + 1.3*g((x-62)/9)*elbow - 5*fold, y + cuff + 1.6*elbow + bend, h - 7.3*elbow + bend


def build(rig):
    if COLLECTION in bpy.data.collections:
        raise ValueError('Коллекция Afterglow уже есть в этой сцене')
    collection = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(collection)
    kit = collection, rig, knit.textures()
    body = sweater(kit)
    collar(kit)
    parts = [body]
    for sign, side in naomi_rig.SIDES:
        arm = sleeve(kit, sign, side)
        join_sleeve(body, arm, sign)
        parts.append(arm)
    body.trim(80, [0, 40])
    fair_seams(parts)
    for part in parts:
        if part.name in ('Pullover', 'Sleeve.L'):
            part.points = [ease_left(point) for point in part.points]
        obj = part.finish()
        if part is body:
            contact.install(obj, rig)
    shorts(kit)
    bpy.context.view_layer.update()
    return collection
