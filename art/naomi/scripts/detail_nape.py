"""Четвёртый проход. Разделение прядей у затылка на сетках версии 03, в мм."""
import bpy
import numpy as np

from refine_hair import bell, smooth, follow


# Ширина в середине и в нижней трети, сдвиг дуги и кончика, положение
# бороздки поперёк пряди и яркость. Положительный Y направлен назад.
SHAPES = {
    'Fall.Left':      (1.03, .95, ( 1, 2, 1), ( -4, 3,  3), -.43, .94),
    'Fall.Curl':      ( .82, .66, (-2, 1, 0), ( -4, 6,  9),  .30,1.06),
    'Fall.Center':    (1.04, .94, ( 1, 1, 0), ( -1, 0, -1), -.18,1.04),
    'Fall.Inlay':     ( .76, .69, (-3, 3, 0), (-12, 4,  5),  .36, .81),
    'Fall.Right.01':  ( .91, .76, (-2, 1, 0), (-13, 7, 16), -.51,1.09),
    'Fall.Right.02':  (1.08,1.02, ( 1,-1, 0), (  0, 3, -3),  .34, .90),
    'Fall.Right.03':  ( .90, .76, ( 1, 1, 0), (  4, 0, 11), -.43,1.05),
    'Nape.Left.01':   (1.00,1.00, ( 0, 0, 0), (  0, 0,  0), -.39, .89),
    'Nape.Left.02':   (1.03, .91, ( 0, 0, 0), (  0,-2,  0),  .32,1.05),
    'Nape.Left.03':   ( .82, .68, ( 1, 1, 0), (  1, 4,  3), -.45, .89),
    'Nape.Left.04':   (1.02,1.04, ( 0, 1, 0), (  0, 2,  0),  .33, .91),
    'Nape.Center':    (1.05, .92, ( 2, 1, 0), (  6,-2,  8), -.43, .79),
    'Nape.Fold':      (1.01,1.04, ( 0, 0, 0), (  0, 1, -1),  .31, .83),
    'Crown.Left.03':  ( .98, .81, ( 0, 0, 0), (  3, 6,  5), -.42, .96),
    'Crown.Left.04':  (1.01, .77, ( 0, 1, 0), ( -4, 4, -8),  .32,1.03),
    'Crown.Right.04': ( .96, .79, ( 0, 1, 0), (  2, 0,  7), -.47, .93),
}


def lock(name, points, colors):
    width, end, bend, tip, split, light = SHAPES[name]
    rings = points[:-2].reshape(90, 38, 3)
    original = rings[:, :29].copy()
    face = colors[:-2, :3].reshape(90, 38, 3)[:, :29]
    axis = (rings[:, 0]-rings[:, 28])*.5
    u = np.cos(np.arange(29)*np.pi/28)[None, :]
    t = np.arange(90)[:, None]/90
    t = t+.4*t*(1-t)*(2*t-1)
    body = smooth((t-.11)/.27)
    tail = smooth((t-.52)/.44)
    if name.startswith('Crown.'):
        body = smooth((t-.39)/.27)
        tail = smooth((t-.64)/.32)
    width = 1+(width-1)*body+(end-width)*tail
    lift = np.array(bend)*body*(1-tail)+np.array(tip)*tail
    if name == 'Fall.Center':
        # Корень уходит под пробор. Дуга поворачивает к шее с задержкой.
        lift += np.array([0,-4.0,-4.2])*bell(t/.16)
        lift += np.array([7.1,.3,0])*bell((t-.52)/.22)
        width *= 1-.18*bell((t-.5)/.29)
    if name == 'Fall.Curl':
        lift += np.array([0,1,2])*bell((t-.22)/.18)
    if name == 'Fall.Inlay':
        lift += np.array([0,1.4,1.2])*bell((t-.31)/.16)-np.array([0,2,0])*bell(t/.17)
        lift[:,0] += 6.4*bell((t[:,0]-.54)/.24)
    if name == 'Fall.Right.01':
        # Выводим гребень на поверхность до сужения пряди. В исходной
        # сетке он нырял поперёк соседней пряди и давал поперечный стык.
        lift += np.array([-1,6.6,-2.2])*bell((t-.795)/.16)
        lift[:,0] += 4.2*bell((t[:,0]-.48)/.22)
        width *= 1-.16*bell((t-.72)/.27)
    if name == 'Fall.Right.02':
        lift[:, 0] -= 4*bell((t[:, 0]-.74)/.16)
        lift[:, 1] -= 1.65*bell((t[:, 0]-.69)/.17)

    # Раскрываем края относительно середины, сохраняя толщину изнанки.
    x = np.r_[u.ravel(), -np.cos(np.arange(1,10)*np.pi/10)]
    rings += lift[:, None, :]+((width-1)[:, :, None]*axis[:, None, :])*x[None, :, None]
    points[-2] += tip
    points[-1] += lift[0]

    # Неглубокая канавка с асимметричным бликом тянется вдоль верхней дуги.
    # Широкая и тонкая части сечения снова сходятся перед кончиком.
    crest = rings[:, 14]-.5*(rings[:, 0]+rings[:, 28])
    wave = u-split+.085*np.sin(6*t+10*split)
    mask = body*smooth((1-t)/.22)*(1-u**6)
    groove = bell(wave/.116)
    shine = bell((wave+.17)/.15)
    relief = (.096*shine-.22*groove)*mask
    rings[:, :29] += crest[:, None, :]*relief[:, :, None]
    value = ((light-1)*body+mask*(.18*shine-.42*groove)-.29*body*u**8)
    face *= 1+value[:, :, None]
    return original.reshape(-1, 3), (rings[:, :29]-original).reshape(-1, 3)


def silk(name, points, support):
    rings = points[:-2].reshape(56, 16, 3)
    center = (rings[:, 0]+rings[:, 10])*.5
    shift = follow(center, support)
    # Сглаживаем смещения по длине, корни остаются погружёнными.
    for _ in range(4):
        shift[1:-1] = .25*(shift[:-2]+2*shift[1:-1]+shift[2:])
    if name.startswith('Fall.'):
        t = np.arange(56)[:, None]/56
        bulge = smooth((t-.11)/.35)*smooth((1-t)/.34)
        shift[:, 1:2] += 1.7*bulge
        rings += .37*bulge[:, :, None]*(rings-center[:, None, :])
    rings += shift[:, None, :]
    points[-2] += shift[-1]
    points[-1] += shift[0]


def apply():
    for name in SHAPES:
        for prefix in ('Hair.', 'Hair.Silk.'):
            obj = bpy.context.scene.objects.get(prefix+name)
            if obj is None:
                assert prefix == 'Hair.Silk.', name
                continue
            data = obj.data
            coords = np.empty((len(data.vertices), 3), 'f')
            data.vertices.foreach_get('co', coords.ravel())
            points = coords.astype(float)*1000
            if prefix == 'Hair.':
                pigment = data.color_attributes['Pigment'].data
                colors = np.empty((len(pigment), 4), 'f')
                pigment.foreach_get('color', colors.ravel())
                support = lock(name, points, colors)
                pigment.foreach_set('color', colors.ravel())
            else:
                silk(name, points, support)
            coords[:] = points*.001
            data.vertices.foreach_set('co', coords.ravel())
            data.update()
