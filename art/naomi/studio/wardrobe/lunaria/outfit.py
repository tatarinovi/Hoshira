"""Lunaria v2. Координаты листа Body 02 в покое. Положительное x слева у Наоми."""
from math import asin, cos, sin, pi, tau

import bpy
import numpy as np

from mathutils.bvhtree import BVHTree

from master.eclipse.naomi_eclipse import (
    ORIGIN, SCALE, Part, Tailor, arr, g, lin, sample, smooth,
)
from master.rig.naomi_rig import _assign, bind, rigid

COLLECTION = '14 Lunaria'
PLUM = '48324f'
INK = '2f2338'
MOON = 'd6b3df'
IVORY = 'fff0e9'
LILAC = 'c194d1'
SASH = 'a36bac'
SIDES = ((1, '.L'), (-1, '.R'))


class Panel(Part):
    """На каждую деталь приходится один материал со своим Pigment и развёрткой."""
    def __init__(self, name, color, kind='Crepe', ink=.45, *, accent=False, accessory=False):
        super().__init__(name, color, kind, ink)
        self.accent = accent
        self.accessory = accessory

    def armscye(self, outside):
        """Удалить внутренние припуски и компактно переиндексировать полотно."""
        centers = np.asarray(self.points)[np.asarray(self.faces)].mean(axis=1)
        keep = [i for i, p in enumerate(centers) if outside(*p)]
        faces = np.asarray(self.faces)[keep]
        indices, ids = np.unique(faces, return_inverse=True)
        self.faces = ids.reshape(faces.shape).tolist()
        self.tex = np.asarray(self.tex).reshape(-1, 4, 2)[keep].reshape(-1, 2)
        self.points = np.asarray(self.points)[indices]
        self.colors = np.asarray(self.colors)[indices]

    def clear_seam(self, skin):
        for i, p in enumerate(self.points):
            world = (p-ORIGIN)*SCALE
            u, n, _, _ = skin.find_nearest(world)
            gap = .0028 + .0036*g((p[0]-36)/8)*g((p[2]-201)/7)
            if (world-u) @ np.array(n) < gap:
                self.points[i] = (np.array(u) + np.array(n)*gap)/SCALE + ORIGIN

    def finish(self):
        mesh = bpy.data.meshes.new('Lunaria.' + self.name)
        mesh.from_pydata((np.asarray(self.points)-ORIGIN)*SCALE, [], self.faces)
        mesh.update()
        obj = self.obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.data.collections[COLLECTION].objects.link(obj)
        obj['kind'] = 'Lunaria.' + self.kind
        if self.accent:
            obj['accent'] = True
        if self.accessory:
            obj['accessory'] = True
        mat = bpy.data.materials['Naomi • Jersey'].copy()
        mat.name = 'Lunaria • ' + self.name
        mat.diffuse_color = (*self.rgb, 1.)
        mesh.materials.append(mat)
        mesh.polygons.foreach_set('use_smooth', np.ones(len(self.faces), bool))
        rgba = np.column_stack([self.colors, np.ones(len(self.points))]).astype('f')
        attr = mesh.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set('color', rgba.ravel())
        mesh.color_attributes.active_color = attr
        uv = mesh.uv_layers.new(name='Atelier')
        uv.data.foreach_set('uv', np.array(self.tex, dtype='f').ravel())
        if self.ink:
            mesh.materials.append(bpy.data.materials['Graphite'])
            mod = obj.modifiers.new('Ink', 'SOLIDIFY')
            mod.use_flip_normals = True
            mod.use_rim = False
            mod.offset = 1.
            mod.thickness = self.ink*SCALE[0]
            mod.material_offset = 1
            mod.show_viewport = False
        return obj


def flutter(obj, rig, modes):
    """Два существующих канала шага и поворота. Смещения заданы в локальном крое."""
    obj.shape_key_add(name='Basis', from_mix=False)
    xyz = arr(obj.data.vertices, 'co', 3)
    coords = xyz/SCALE + ORIGIN
    for channel, delta in modes.items():
        key = obj.shape_key_add(name=channel, from_mix=False)
        key.data.foreach_set('co', (xyz + delta(*coords.T)*SCALE).astype('f').ravel())
        key.slider_min = -1.
        drv = key.driver_add('value').driver
        drv.type = 'AVERAGE'
        var = drv.variables.new()
        var.type = 'SINGLE_PROP'
        var.targets[0].id = rig
        var.targets[0].data_path = f'["{channel}"]'


def base_layers(rig):
    tailor = Tailor()
    tailor.faces = [f for f in tailor.faces if not tailor.arm.issuperset(f.vertices)]
    top = Panel('Camisole', '45354c', 'Knit')

    def neck(x, y, h):
        neck_h = (224 if y < 0 else 204) - .014*x*x - .000029*x**4
        arm = 34.7 + .0038*max(h-193, 0)**2 - abs(x)
        return min(h-neck_h, 299-h, 54-abs(x), max(arm, h-248+.0043*(y-7)**2))

    def knit(p, n):
        x, y, h = p
        q = p+n*(1.22 + .78*smooth((h-194)/20) + .9*g((h-238)/14)*g((abs(x)-41)/9))
        if y < 0:
            slope = np.interp(h, [201, 219, 227, 236, 244, 254, 263, 272, 280, 290, 300],
                              [22, 31, 38, 47, 53, 55.6, 53.6, 45, 37, 33.8, 32])
            fill = -slope+.0032*x*x+.046*max(abs(x)-24, 0)**2
            q[1] -= max(0, q[1]-fill)*smooth((-y-8)/16)*smooth((h-203)/14)
        if y > 16:
            q[1] += 1.74*g(x/6)*g((h-237)/66)
        return q, 1.-.23*g((h-270)/8)*smooth(-y/24)-.34*g((h-299)/2)

    loops = tailor.cut(top, neck, knit)
    bind(top.obj, rig)
    trim = Panel('Camisole.Binding', INK, 'Knit', 0)
    for loop in loops:
        if len(loop) > 6:
            trim.tube(loop, .46, loop=True, sides=6)
    bind(trim.finish(), rig)

    shorts = Panel('Shorts', PLUM, 'Twill', .63)
    cuffs = Panel('Shorts.Piping', LILAC, 'Satin', .16, accent=True)

    def fit(p, n):
        x, y, h = p
        free = smooth((h-352)/84)
        side = smooth(abs(x)/20)
        q = p+n*(2.8 + side*free*3.2 - 1.5*g(x/6)*smooth((h-398)/15))
        q[0] += np.sign(x)*smooth((abs(x)-29)/30)*free*4.
        if y > 30:
            q[1] += 14*g(x/13)*g((h-401)/26)
        if y < 0:
            q[1] -= 5*g(x/17)*g((h-391)/15)
        shade = 1-.16*g((h-339)/7)-.16*free*g((abs(x)-44)/4)-.08*g(x/4)
        return q, shade

    def edge(x, y, h):
        return min(h-325, 435-h-.174*(abs(x)-33), 79-abs(x))

    loops = tailor.cut(shorts, edge, fit)
    bind(shorts.obj, rig)
    tree = BVHTree.FromPolygons(shorts.points, shorts.faces)
    for loop in loops:
        if np.mean(loop[:, 2]) < 384:
            continue
        # Развёртка нижней обтачки берётся с кривой низа, без повторного поиска шва.
        center = np.array([34*np.sign(loop[0, 0]), 9, 0])
        rows = []
        for up, pad, shade in [(1, .65, .7), (2, .88, .96), (4.9, .91, 1.), (5.7, .72, .72)]:
            row = []
            for p in loop:
                target = p-[0, 0, up]
                direction = (p-center)*[1, 1, 0]
                direction /= np.linalg.norm(direction)
                hit = tree.ray_cast(target+direction*5, -direction, 9)[0]
                row.append(cuffs.v((np.array(hit) if hit else target)+pad*direction, shade))
            rows.append(row)
        q = loop-center
        cuffs.grid(rows, reverse=(q[0, 0]*q[1, 1]-q[0, 1]*q[1, 0] > 0))
    # Узкие отделочные швы на передних и задних половинах шорт.
    for sign, side in SIDES:
        for front in [-1, 1]:
            path = []
            for h in np.linspace(330, 430, 44):
                x = sign*(14 + .216*(h-330))
                hit = tree.ray_cast((x, 94*front, h), (0, -front, 0))[0]
                if hit is not None:
                    path.append((hit.x, hit.y+.5*front, h))
            cuffs.tube(path, .89, sides=6)
    bind(cuffs.finish(), rig)


def shoulder_weights(x, y, h):
    side = '.L' if x > 0 else '.R'
    chest = smooth((296-h)/55)
    spine = smooth((347-h)/57)
    cap = smooth((abs(x)-12)/39)*smooth((237-h)/32)
    return {'Chest': chest*(1-cap), 'Spine': (1-chest)*spine*(1-cap),
            'Hips': (1-chest)*(1-spine)*(1-cap), 'Shoulder'+side: cap}


def bodice(rig, skin):
    # Два открытых борта и спинка образуют непрерывную дугу от левой полы до правой.
    coat = Panel('Haori', IVORY)
    lapel = Panel('Haori.Lapel', MOON, 'Satin', .35, accent=True)
    hem = Panel('Haori.Inlay', LILAC, 'Satin', 0, accent=True)
    emblem = Panel('Haori.EmbroideredMoon', LILAC, 'Silk', 0, accent=True)
    knots = np.array([
        # h, ширина, перед, спинка, отступ от середины
        [187, 41, 11.6, 32, 21], [192, 55, 17, 41, 22],
        [200, 58, 21.9, 45, 26], [213, 58, 29.9, 48, 29],
        [224, 58, 40, 49, 31], [236, 60, 51, 48, 32],
        [247, 60, 59, 46, 32], [257, 59, 60, 45, 32],
        [268, 56, 57, 44, 32], [282, 53, 50, 44, 32],
        [295, 53, 44, 43, 32], [306, 54, 42, 43, 32],
    ])

    def dart(h, a):
        # Парные складки сходят с плеча к пройме и затухают у груди.
        d = (abs(sin(a))-.77-.0017*(h-205))/.058
        return g((h-216)/27)*(g(d-.8)-.82*g(d+.35))

    def surface(h, a, pad=0):
        width, front, back, opening = [np.interp(h, knots[:, 0], col) for col in knots[:, 1:].T]
        pleat = smooth((h-218)/100)*(1.48*sin(9*a) + .88*cos(13*a-.011*h))
        pleat += 1.15*dart(h, a)
        c = cos(a)
        depth = back
        if c > 0:
            depth = front + 4.8*g((h-253)/17)*smooth((sin(a)**2-.06)/.45)
            # Выборка на правом плече под асимметричную прядь.
            depth += g((h-192)/10)*(2.6 if sin(a) > 0 else -.32)
        drop = 8*g((h-306)/20)*abs(sin(a))**2
        bevel = -2*g((h-189)/10)
        return ((width+pad+pleat)*sin(a),
                -(depth+pad+pleat)*c*(1+.26*sin(a)**2), h-drop+bevel)

    def opening(h):
        return asin(np.interp(h, knots[:, 0], knots[:, 4])/np.interp(h, knots[:, 0], knots[:, 1]))

    rows = []
    for h in np.linspace(187, 306, 39):
        lo = opening(h)
        row = []
        for a in np.linspace(lo, tau-lo, 73):
            tone = .96-.06*cos(9*a-.2)-.12*g((h-301)/3)-.08*g((h-189)/7)
            tone += .18*dart(h, a) - .16*g((abs(sin(a))-.59)/.042)
            row.append(coat.v(surface(h, a), tone))
        rows.append(row)
    coat.grid(rows, wrap=False)
    # Плечевая кокетка замыкает верхний край до дуги горловины.
    cap = [rows[0]]
    lo = opening(187)
    for t in np.linspace(.2, 1., 5):
        row = []
        for a in np.linspace(lo, tau-lo, 73):
            x, y, z = surface(187, a)
            dx, dy = 25.5*sin(a), 9-27*cos(a)
            row.append(coat.v([(1-t)*x+t*dx, (1-t)*y+t*dy, z-1.2*t], .93))
        cap.append(row)
    coat.grid(cap, wrap=False, reverse=True)
    coat.armscye(lambda x, y, h: h < 195 or (h > 241 and y > 21) or (x < 0 and h > 257+y) or
                  ((abs(y-9)/(27.3+7*g((h-231)/16)))**2 + ((h-226)/45)**4 > 1 or abs(x) < 45.5))
    # Припуск на спинке перекрывает пройму, не задевая дельтовидную мышцу.
    for p in coat.points:
        x, y, h = p
        if x < -46 and y < 19:
            p[0] += 5.7*smooth((h-234)/15)*smooth((278-h)/12)*smooth((y+21)/11)
        if y > 22:
            ease = smooth((abs(x)-27)/16)*smooth((h-200)/17)*smooth((255-h)/13)
            p[0] += np.sign(x)*8*ease
            p[1] = max(y, 36*ease)
    coat.clear_seam(skin)
    # От затылка до низа борта идёт одно полотно. По ширине даны смещение,
    # высота валика и тон нити. Обе кромки загнуты внутрь.
    profile = [(-9., -.35, .27), (-8.8, .16, .42), (-8.1, .47, 1.48),
               (-7.65, .26, 1.15), (-7.3, .05, .5), (-6.85, .12, .82),
               (-4., .38, 1.04), (-1.5, .19, .92), (-.6, .02, .64),
               (-.15, .1, .88), (.4, .48, 1.32), (1.35, .21, .72), (1.7, -.25, .36)]
    for sign, _ in SIDES:
        def facing(h, off, lift):
            x, y, z = surface(h, sign*opening(h), .9)
            y += off*(.12 + .23*smooth((h-202)/24))
            y -= 1.14*smooth((h-260)/21)
            if sign < 0:
                y += 1.4*g((h-212)/9.8) + 2*g((h-219)/5.4)*smooth((-off+2)/7)
                y -= .92*g((h-217)/9.5)*smooth((off+5)/5)
            return np.array((x+sign*off, y-lift, z))

        def collar(a, off, lift):
            f = (off+9)/10.7
            r = 25.8+lift+1.6*f*f
            return np.array((sign*r*sin(a), 10+(r+2)*cos(a), 175+10.5*f+sin(a/2)))

        rows = [[lapel.v(collar(a, o, lift), tone) for o, lift, tone in profile]
                for a in np.linspace(0, 2.25, 28)]
        for u in np.linspace(.1, .9, 9):
            row = []
            for off, lift, tone in profile:
                root = collar(2.25, off, lift)
                end = facing(193, off, lift)
                fold = np.array((end[0]-.85*sign, -14.8-lift, root[2]))
                p = (1-u)**2*root + 2*u*(1-u)*fold + u*u*end
                row.append(lapel.v(p, tone))
            rows.append(row)
        for h in np.linspace(193, 310, 40):
            rows.append([lapel.v(facing(h, o, lift), tone*(1-.32*g((h-310)/1.6)))
                         for o, lift, tone in profile])
        lapel.grid(rows, wrap=False, reverse=sign < 0)
        # Короткие стежки на внешнем крае борта повторяют изгиб ткани.
        for h in np.arange(226, 307, 4):
            hem.tube([facing(h+dh, -1.5, .5) for dh in (0, 1., 2.2)], .245, IVORY, sides=4)
        rows = []
        for offset, shade in [(-5, .46), (-4.35, 1.32), (-3.8, .88), (0, 1.03),
                              (3.7, .91), (4.38, 1.24), (5, .49)]:
            row = []
            # Внутренняя лента уходит под внешнюю. Край внешней повторяет низ спинки.
            start = -.242 + offset*.015 if sign < 0 else .006
            for angle in np.linspace(start, pi-.64, 61):
                if angle < 0 and sign < 0:
                    u = angle/start
                    h = 287 + offset + (18-offset)*(.47*u+.53*u*u)
                else:
                    h = 287 - 16*sin(angle*1.48) + offset
                a = pi+sign*angle
                row.append(hem.v(surface(h, a, 1.65 if sign < 0 else .84), shade))
            rows.append(row)
        hem.grid(rows, wrap=False, reverse=sign < 0)
        rows = []
        for h, shade in [(298.5, .65), (299.1, 1.18), (300.2, 1.17), (300.7, .83)]:
            row = [hem.v(surface(h, pi+sign*a, 1.05), shade)
                   for a in np.linspace(0, pi-.64, 61)]
            rows.append(row)
        hem.grid(rows, wrap=False, reverse=sign < 0)
    for front in [False, True]:
        r = 5.4 if front else 7.8
        cx, h = (41, 225) if front else (0, 221)

        def patch(x, z):
            width = np.interp(z, knots[:, 0], knots[:, 1])
            a = asin(x/width)
            return surface(z, a if front else pi-a, 1.65)

        path = [patch(cx+(r if front else -r)*cos(t), h+r*sin(t)) for t in np.linspace(-1.48, -5.79, 32)]
        emblem.tube(path, lambda i: .12+.27*r*sin(i*pi/31), sides=7)
        if not front:
            for j in range(-4, 5):
                x, z = j*4.9, h+21-j*j*.64
                radius = 1.31-.18*abs(j)
                emblem.tube([patch(x-.46, z), patch(x, z), patch(x+.46, z)], radius, sides=7)
    for piece in (coat, lapel, hem, emblem):
        obj = piece.finish()
        _assign(obj, rig, [shoulder_weights(*p) for p in piece.points])
        if piece is not emblem:
            flutter(obj, rig, {
                'Skirt.Swing': lambda x, y, h: np.column_stack((5+.07*y, -.033*x, .025*x)) *
                    np.clip((h-218)/96, 0, 1)[:, None]**2,
                'Skirt.Twist': lambda x, y, h: np.column_stack((-.087*y, .087*x, 2*np.sin(.1*x))) *
                    np.clip((h-202)/107, 0, 1)[:, None]**2,
            })


def brace(obj, rig):
    """При укладывании предплечья на опору окат освобождает место для плеча."""
    xyz = arr(obj.data.vertices, 'co', 3)
    x, y, h = (xyz / SCALE + ORIGIN).T
    fold = np.exp(-(((x+55)/17)**2 + ((h-266)/28)**2)**2)
    fold *= np.clip((y-8)/15, 0, 1)
    xyz[:, 1] += .027*fold
    xyz[:, 0] += .006*fold
    key = obj.shape_key_add(name='Haori.Brace', from_mix=False)
    key.data.foreach_set('co', xyz.astype('f').ravel())
    driver = key.driver_add('value').driver
    for name, bone in [('top', 'Chest'), ('base', 'Hips')]:
        variable = driver.variables.new()
        variable.name = name
        variable.type = 'TRANSFORMS'
        target = variable.targets[0]
        target.id = rig
        target.bone_target = bone
        target.transform_type = 'LOC_Z'
        target.transform_space = 'WORLD_SPACE'
    driver.type = 'SCRIPTED'
    driver.expression = 'max(0, min(1, (.030 - abs(top - base)) / .020))'


def sleeves(rig, sign, side, tree):
    cloth = Panel('Haori.Sleeve'+side, IVORY, ink=.36)
    lining = Panel('Haori.Lining'+side, '594066', 'Silk', 0)
    stars = Panel('Haori.Stars'+side, 'fff0e2', 'Silk', 0)
    bands = Panel('Haori.Cuff'+side, MOON, 'Satin', .21, accent=True)
    # Поперечные сечения спускаются от оката по оси плечевой кости.
    stations = np.array([
        # t, центр, глубина, высота, ширина, радиус, наклон наружу, провисание
        [0., 43, 8, 188, 4, 6, 0, 0],
        [.065, 46, 8, 191, 14, 19, 0, 0],
        [.15, 49, 9, 199, 22, 26, 2, 0],
        [.25, 54, 9, 209, 25, 30, 4, 0],
        [.39, 61, 9, 225, 26, 31, 8, 2],
        [.51, 70, 9, 243, 27, 31, 11, 3],
        [.66, 80, 10, 265, 30, 34, 15, 7],
        [.81, 90, 11, 287, 32, 38, 18, 13],
        [.93, 97, 11, 306, 36, 42, 22, 22],
        [1., 101, 11, 320, 37, 43, 24, 28],
    ])

    def surface(t, a, pad, shade=1):
        x, y, h, w, depth, angle, drape = [
            np.interp(t, stations[:, 0], col) for col in stations[:, 1:].T]
        taper = smooth((t-.18)/.68)
        w *= 1-.19*taper
        depth *= 1-.19*taper
        h -= 7*taper
        x -= 3*taper
        angle *= 1-.20*taper
        drape *= 1.12
        pleat = (1.67*sin(5*a-1.64*t) + .78*sin(9*a+2.5*t)) * t**1.3
        # Натяжение от плечевого шва, более мягкие складки над манжетой.
        fold = g((t-.48)/.24)*(g((sin(a)-.24+.57*t)/.17)-.86*g((sin(a)-.47+.57*t)/.13))
        pleat += 1.45*fold + .78*g((t-.74)/.20)*cos(8*a-4*t)
        dx = sin(a)*(w+pad+pleat)
        dy = -cos(a)*(depth+pad+pleat)
        dz = -angle*sin(a)-drape*cos(a) + 2.9*t*t*sin(3*a+.4)
        # Свободный угол прижатого к боку манжета огибает таз.
        inner = smooth((-sin(a)-.27)/.72)*smooth((t-.55)/.43)
        dx += 8*inner
        dz -= 8*inner
        dy *= 1+.146*g((t-.23)/.16)
        if sign < 0:
            dy += 5.3*g((t-.16)/.113)*smooth(-dy/16)
        dy -= (9.2*g((t-.424)/.142) + 1.65*g((t-.208)/.068))*smooth(-dy/18)
        # Сгиб перекрывает нижнюю дугу проймы в обоих ракурсах.
        dy -= 16*g((t-.62)/.15)*smooth((-sin(a)-.21)/.5)*smooth(-dy/17)
        dz -= 3.9*g((t-.12)/.13)
        return (sign*(x+dx), y+dy, h+dz), shade*(.94+.054*pleat+.11*fold-.06*sin(a+pi/4))

    def ring(panel, rows, reverse=False):
        grid = []
        for t, pad, shade in rows:
            grid.append([panel.v(*surface(t, a, pad, shade)) for a in np.arange(56)*tau/56])
        panel.grid(grid, reverse=reverse != (sign < 0))

    ring(cloth, [(t, 0, 1-.17*g((t-.25)/.09)) for t in np.linspace(0, 1, 36)])
    ring(lining, [(t, -.98, .7+.37*t) for t in np.linspace(.4, 1, 22)], True)
    ring(bands, [(.898, .48, .48), (.903, .97, 1.3), (.91, .69, .75), (.953, .94, 1.),
                 (.978, .77, .8), (.982, .65, .52), (.987, 1.04, 1.35),
                 (.997, .89, .85), (1.002, .5, .45), (1.002, -1.1, .38)])
    ring(bands, [(.823, .55, .48), (.828, .68, .98), (.844, .66, .94), (.85, .55, .52)])
    for panel in (cloth, lining):
        panel.armscye(lambda x, y, h: abs(x) > 50.5 or h < 191 or
                      ((y-8)/(25.5-12*smooth((h-204)/17)*smooth((y-8)/12)))**2 + ((h-227)/46)**4 > 1)
        panel.clear_seam(tree)
    # На тёмной стороне вышивки четыре луча у крупных звёзд и тонкие нити между ними.
    patterns = [[(1.49, .88), (1.83, .75), (2.27, .82), (2.49, .68)],
                [(2.65, .94), (3.01, .89), (3.39, .965), (3.86, .89), (4.38, .95)],
                [(4.58, .94), (4.76, .78), (4.97, .87)]]
    for pattern in patterns:
        link = []
        for j, (a, t) in enumerate(pattern):
            size = 4.1 if j % 2 else 2.4
            for ray in ([0, 1, 2, 3] if j % 2 else [0, 2]):
                d = ray*pi/4
                length = size*(.52 if ray%2 else 1.)
                path = [surface(t+sin(d)*u/175, a+cos(d)*u/39, -1.82)[0]
                        for u in np.linspace(-length, length, 5)]
                stars.tube(path, lambda i: .06+.74*sin(i*pi/4)**2, sides=5)
            if link:
                link.extend(surface(u, b, -1.48)[0] for b, u in np.linspace(prev, (a, t), 6)[1:])
            else:
                link.append(surface(t, a, -1.48)[0])
            prev = a, t
        stars.tube(link, .16, MOON, sides=4)
    for a, t in [(2.8, .865), (3.02, .957), (3.56, .874), (3.68, .969), (4.16, .89)]:
        stars.tube([surface(t, a+da, -1.7)[0] for da in (-.012, 0, .012)], .53, sides=5)

    def weights(x, y, h):
        reach = .52*(abs(x)-51.7)+.85*(h-220.4)
        t = smooth((reach+30.5)/79)
        # По обе стороны локтя сначала передаём вес промежуточной кости.
        elbow = .52*(abs(x)-94.5) - .06*(y-10) + .86*(h-289)
        flex = smooth(elbow/105+.5)
        bend = min(3*flex*(1-flex), 2*min(flex, 1-flex))
        w = {'Shoulder'+side: (1-t)**2, 'Bend.UpperArm'+side: 2*t*(1-t),
             'UpperArm'+side: t*t*(1-flex-.5*bend), 'Bend.Forearm'+side: t*t*bend,
             'Forearm'+side: t*t*(flex-.5*bend)}
        # Внутренний шов следует за корпусом при сведении плеч.
        seam = smooth((h-222)/26)*smooth((63-abs(x))/13)
        hem = .22*smooth((h-278)/57)*smooth((94-abs(x))/24)
        w = {name: value*(1-seam)*(1-hem) for name, value in w.items()}
        w['Chest'] = seam*(1-hem)
        w['Spine'] = hem
        return w

    for panel in (cloth, lining, bands, stars):
        obj = panel.finish()
        _assign(obj, rig, [weights(*p) for p in panel.points])
        flutter(obj, rig, {
            'Skirt.Swing': lambda x, y, h: np.column_stack((6+.08*y, -.048*x, x*.027)) *
                np.clip((h-215)/126, 0, 1)[:, None]**2,
            'Skirt.Twist': lambda x, y, h: np.column_stack((-.054*y, .092*x, 2*np.sin(.06*x))) *
                np.clip((h-219)/117, 0, 1)[:, None]**2,
        })
        if side == '.R' and panel is cloth:
            brace(obj, rig)


def build(rig):
    if COLLECTION in bpy.data.collections:
        raise ValueError('Коллекция Lunaria уже существует')
    collection = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(collection)
    base_layers(rig)
    skin = bpy.data.objects['Skin.CrownToFeet'].data
    tree = BVHTree.FromPolygons([v.co[:] for v in skin.vertices], [p.vertices[:] for p in skin.polygons])
    bodice(rig, tree)
    obi(rig)
    for sign, side in SIDES:
        sandal(rig, sign, side)
        sleeves(rig, sign, side, tree)
    return collection


def obi(rig):
    sash = Panel('Obi', SASH, 'Satin', .54, accent=True)
    tails = Panel('Obi.Ties', SASH, 'Silk', .45, accent=True)
    jewel = Panel('Obi.Crescent', 'eadff2', 'Silver', .33, accessory=True)
    rows = []
    # Две обмётанные кромки и мягкая складка, стянутая к узлу.
    for h, tone, pad in [(324, .28, 0), (325, .5, .38), (325.7, 1.46, .72),
                         (326.3, .65, .31), (328, 1.1, .54), (331, .75, .12),
                         (334, 1.04, .55), (335.8, .68, .38), (336.4, 1.39, .75),
                         (337.2, .51, .36), (338, .29, 0)]:
        row = []
        for a in np.arange(88)*tau/88:
            w = 51.8+.45*(h-324)+pad
            d = 38.9+.21*(h-324)+pad
            crease = sin(3*a+.13*h)
            gather = g((a-.51)/.33)*(332-h)*.22
            p = (w*sin(a), 1.-d*cos(a)*(1+.18*sin(a)**2), h+1.65*cos(a)+gather)
            row.append(sash.v(p, tone*(.91+.1*crease)))
        rows.append(row)
    sash.grid(rows)
    rigid(sash.finish(), rig, 'Hips')
    # Две петли, короткий и длинный свободные концы.
    for s in (-1, 1):
        paths = [[27, -37, 336], [27+5*s, -41, 339], [27+11*s, -40, 344],
                 [27+12*s, -40, 348], [27+8*s, -40, 349], [27, -36, 337]]
        tails.tube(list(sample(paths, 4)), lambda i: 1.4+.86*sin(i*pi/20))
    tails.tube(list(sample([[26, -38, 329], [27, -40, 334], [27, -40, 340]], 5)), 4.6)
    for h in (332, 336):
        tails.tube([(27+4.63*cos(a), -40+4.63*sin(a), h+.55*cos(a))
                    for a in np.arange(20)*tau/20], .55, MOON, loop=True, sides=6)
    for path in [
        [(27, -38, 335, 3), (23, -43, 354, 5), (23, -44, 378, 5.6), (20, -42, 399, 6.2)],
        [(28, -38, 335, 3), (31, -42, 359, 5), (34, -44, 396, 6),
         (34, -46, 429, 6), (36, -48, 451, 7.5)],
    ]:
        rows = []
        for x, y, h, w in sample(path, 7):
            row = []
            for u in [-1, -.94, -.84, -.7, -.25, .25, .67, .84, .94, 1.]:
                tone = .95 + .18*cos(5*u) - .48*g((abs(u)-1)/.05) + .56*g((abs(u)-.84)/.06)
                row.append(tails.v((x+u*w, y+.86*u*cos(.09*h)+.29*cos(5*u), h-.44*w*u), tone))
            rows.append(row)
        tails.grid(rows, wrap=False)
    jewel.tube([(33.8+1.74*cos(t), -44, 349+6.4*sin(t)) for t in np.arange(24)*tau/24],
               .72, loop=True)
    jewel.tube([(33.8+1.74*cos(t), -44, 358+3.4*sin(t)) for t in np.arange(24)*tau/24],
               .72, loop=True)
    arc = np.linspace(-1.22, -6.37, 36)
    jewel.tube([(36+8*cos(t), -47, 369+8.8*sin(t)) for t in arc],
               lambda i: .16+3.18*sin(i*pi/35), sides=12)
    for piece in (tails, jewel):
        obj = piece.finish()
        _assign(obj, rig, [leg_weights(*p) for p in piece.points])
        flutter(obj, rig, {
            'Skirt.Swing': lambda x, y, h: np.column_stack((12.+.12*x, .04*y, .04*x)) *
                np.clip((h-332)/117, 0, 1)[:, None]**1.5,
            'Skirt.Twist': lambda x, y, h: np.column_stack((.21*y, -.13*x, .04*y)) *
                np.clip((h-332)/117, 0, 1)[:, None]**1.5,
            'Skirt.Fold': lambda x, y, h: np.column_stack((.07*x, -.05*x+16*np.clip((h-394)/57, 0, 1)**1.2, .01*x)) *
                np.clip((h-337)/85, 0, 1)[:, None],
        })


def leg_weights(x, y, h):
    t = smooth((h-347)/115)
    return {'Hips': (1-t)**2, 'Bend.UpperLeg.L': 2*t*(1-t), 'UpperLeg.L': t*t}


def sandal(rig, sign, side):
    base = Panel('Sandal.Sole'+side, '392840', 'Leather', .5)
    arch = Panel('Sandal.Straps'+side, MOON, 'Satin', .32, accent=True)
    rows = []
    path = [[35, -50], [48, -46], [56, -39], [58, -22], [55, 1], [50, 21], [46, 41],
            [39, 46], [27, 46], [19, 41], [17, 27], [18, 4], [16, -15], [16, -36],
            [19, -46], [25, -50], [35, -50]]
    edge = list(sample(path, 4))[:-1]
    for h, width, shade in [(770.14, .975, .87), (770.2, 1, 1.17), (771, 1.015, .72),
                            (772, 1.012, .44), (773, 1., .8), (779, 1., .87), (780.5, .98, .48)]:
        row = []
        for x, y in edge:
            heel = smooth((y-3)/24)
            lift = 3.1*(1.-heel)*smooth((h-773)/7) - 1.6*heel*smooth((775-h)/4)
            row.append(base.v((sign*(35.5+(x-35.5)*width), y*width, h-lift), shade))
        rows.append(row)
    base.grid(rows, reverse=sign < 0)
    uv = [((x-15)/46, (y+51)/100) for x, y in edge]
    base.face(rows[0], uv, reverse=sign < 0)
    base.face(rows[-1], uv, reverse=sign > 0)
    skin = bpy.data.objects['Skin.CrownToFeet'].data
    points = arr(skin.vertices, 'co', 3)/SCALE+ORIGIN
    faces = [p.vertices[:] for p in skin.polygons if points[p.vertices[0], 2] > 710]
    tree = BVHTree.FromPolygons(points, faces)
    for cuff in (-1, 1):
        rows = []
        for j, tone in [(-5, .5), (-4.3, .9), (-2, 1.), (.5, 1.16), (4, .9), (5, .48)]:
            row = []
            for a in np.linspace(-pi/2, pi/2, 29):
                x = 36.6 + 21.7*sin(a)
                y = -18+j+cuff*(4.4+1.6*sin(a))
                lift = np.interp(y, [-34, -28, -21, -14, -7, 0], [18, 22, 25, 27, 31, 37])
                h = 770.6-(lift+1.2*cos(j*.32))*cos(a)
                # Медиальный край выше латерального. Огибаем подъём каждой стопы.
                origin = np.array([sign*36.6, y, 762])
                direction = np.array([sign*x, y, h])-origin
                norm = np.linalg.norm(direction)
                direction /= norm
                hit = tree.ray_cast(origin, direction)[3]
                if hit is not None:
                    radius = max(norm*.934, hit+2.65+cos(j*.31)*.37)
                    radius += (norm-radius)*smooth((abs(a)-1.21)/.36)
                    point = origin+direction*radius
                else:
                    point = (sign*x, y, h)
                row.append(arch.v(point, tone))
            rows.append(row)
        arch.grid(rows, wrap=False, reverse=sign > 0)
    arch.tube([(sign*(36.2+.09*j), -18+j, 742.8-.47*j+.019*j*j) for j in np.linspace(-7, 7, 11)],
              lambda i: 3.55+.9*g((i-5)/3))
    for piece in (base, arch):
        obj = piece.finish()
        _assign(obj, rig, [{'AnkleFoot'+side: 1-smooth((-y-12)/27),
                            'Toe'+side: smooth((-y-12)/27)} for x, y, h in piece.points])
