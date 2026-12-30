"""Пятый проход. Объём и направление лент от пробора до шеи, в мм."""
import bpy
import numpy as np

from refine_hair import bell, smooth, follow


# Ширина полотна и пера, наклон полотна, изгиб и сдвиг острия.
SHAPES = {
    'Crown.Left.01':  (1.00, .96,  .23, ( 1, -4,  1), (  2,   6, -5)),
    'Crown.Left.02':  (1.04, .95,  .19, ( 1,  0,  0), ( -1,  -4, -9)),
    'Crown.Left.03':  (1.04, .89,  .23, (-2,  2,  1), (  3,   3,  2)),
    'Crown.Left.04':  (1.05,1.04,  .12, (-3,  2, -1), (  4,   3,  5)),
    'Crown.Right.01': (1.02, .87,  .12, ( 1,  0,  1), (  0,   0,  1)),
    'Crown.Right.02': (1.18,1.01,  .27, ( 1,  4, -1), (  1,   3,  1)),
    'Crown.Right.03': (1.08,1.15, -.04, ( 0,  7,  0), (  2,  -4,  5)),
    'Crown.Right.04': (1.08, .89,  .10, (-1,  2,  1), (  4,  -6, -7)),
    'Fall.Left':      (1.08,1.21, -.13, ( 5, -1,  0), ( -9,   2, -3)),
    'Fall.Curl':      (1.18,1.05,  .18, ( 6,  4,  0), (  9,  22,  3)),
    'Fall.Center':    (1.12,1.36, -.12, ( 2,  1,  0), (  3,  -6,  0)),
    'Fall.Inlay':     (1.15,1.09,  .11, ( 2,  0,  2), ( 15,  -5, -9)),
    'Fall.Right.01':  (1.14,1.16,  .07, ( 2,  0,  0), ( -6,  -5,  7)),
    'Fall.Right.02':  (1.03,1.20, -.12, ( 1, -2,  2), (  9,  10,  5)),
    'Fall.Right.03':  (1.12,1.05, -.13, (-1,  1,  1), (  5,   2, -7)),
    'Nape.Left.01':   (1.06,1.35, -.11, ( 1, -1,  1), (  4,  -4,  1)),
    'Nape.Left.02':   (1.22,1.18,  .25, ( 1,  0,  0), (  1,  -4,  1)),
    'Nape.Left.03':   (1.07, .85, -.14, ( 2,  4,  0), (  2,  10,  1)),
    'Nape.Left.04':   (1.11, .97,  .18, ( 0, -2, -1), ( -2,   4,  2)),
    'Nape.Center':    (1.08,1.48, -.18, ( 0,  1,  0), (  2,  -3,  3)),
    'Nape.Fold':      (1.16,1.10,  .24, (-2,  0,  0), (  4,  11,  5)),
    'Curl.Left':      (1.15, .92,  .23, (-1,  4,  1), (  1,   4,  9)),
}


# Непрерывная опора под расходящимися от пробора лентами.
ORIGIN = np.array([0, 28, 14])
RADII = np.array([119, 129, 147])


def envelope():
    samples = []
    for name in SHAPES:
        if name.startswith(('Crown.', 'Fall.')):
            mesh = bpy.context.scene.objects['Hair.'+name].data
            xyz = np.empty((len(mesh.vertices), 3), 'f')
            mesh.vertices.foreach_get('co', xyz.ravel())
            samples.extend(xyz[:-2].reshape(90, 38, 3)[::3, 14]*1000)
    points = np.array(samples)
    return points, np.linalg.norm((points-ORIGIN)/RADII, axis=1)


def lay(rings, centre, axis, normal, shell, u, body, end):
    # Плавная опора в месте перекрытия. По ширине средняя линия ленты
    # приближается к огибающей, толщина лицевой и изнаночной дуги сохранена.
    points, lengths = shell
    span = np.linspace(-1,1,5)
    guide = (centre+.96*normal)[:, None, :]+axis[:, None, :]*span[None, :, None]
    distance = ((guide[:, :, None, :]-points)**2).sum(axis=3)
    weight = np.exp(-distance/1100)
    target = (weight@lengths)/weight.sum(axis=2)
    ray = guide-ORIGIN
    scale = target / np.linalg.norm(ray/RADII, axis=2)
    shift = ray*(scale-1)[:, :, None]
    for _ in range(3):
        shift[1:-1] = .25*(shift[:-2]+2*shift[1:-1]+shift[2:])
    # Кубическая аппроксимация не оставляет граней на широких участках.
    blend = np.vander(u, 4) @ np.linalg.pinv(np.vander(span, 4))
    offset = blend @ shift
    rings += (.93*body*(1-end))[:, :, None]*offset


def ribbon(name, points, support, shell):
    silk = support is not None
    n, top, back = (56, 10, 6) if silk else (90, 28, 10)
    rings = points[:-2].reshape(n, top+back, 3)
    original = rings[:, :top+1].copy()
    centre = .5*(rings[:, 0]+rings[:, top])
    axis = rings[:, 0]-centre
    normal = rings[:, top//2]-centre
    t = np.arange(n)[:, None]/n
    t = t+.4*t*(1-t)*(2*t-1)
    body = smooth((t-.025)/.26)
    end = smooth((t-.54)/.46)
    width, feather, bank, bend, tip = SHAPES[name]
    if silk:
        shift = follow(centre, support)
        for _ in range(6):
            shift[1:-1] = .25*(shift[:-2]+2*shift[1:-1]+shift[2:])
        scale = 1.20-.25*end
        shift -= (.50+.24*(1-body))*normal
        points[-2] += shift[-1]
    else:
        scale = 1+(width-1)*body+(feather-width)*end
        shift = (body*(1-end))*bend+end*tip
        if name.startswith(('Crown.', 'Fall.')) and name!='Fall.Inlay':
            shift[:, 2] -= .70*bell(t[:, 0]/.042)
        if name=='Fall.Curl':
            # Кромка укрывает нижний слой и поворачивает к шее.
            shift += bell((t-.71)/.22)*[3, 1, 2]
        if name=='Fall.Center':
            shift += bell((t-.63)/.22)*[-5, 1, 0]
            scale *= 1-.56*bell(t/.145)
            shift += bell(t/.090)*[0,-2,-5]
            shift[:, 1] -= 4.5*bell((t[:, 0]-.87)/.085)*smooth((1-t[:, 0])/.10)
        if name=='Fall.Inlay':
            shift += bell((t-.66)/.22)*[1, 2, 0]
            scale *= 1-.82*bell(t/.30)
        if name=='Fall.Right.01':
            shift += bell((t-.65)/.22)*[5, 0, 0]
        if name=='Crown.Left.01':
            shift += bell((t-.69)/.20)*[9, 4, 6]
            scale *= 1-.27*bell((t-.60)/.20)
        if name=="Nape.Left.03":
            # Продлеваем видимую диагональ в глубину следующего слоя.
            shift += bell((t-.65)/.21)*[3.0, 5.5, -2.3]*smooth((1-t)/.15)
            scale *= 1-.18*bell((t-.81)/.22)
        points[-2] += tip

    # Сечение из двух параллельных дуг с общей линией по обеим кромкам.
    # Отклонение гребня и поворот плоскости меняются по ходу ленты.
    u = np.r_[np.cos(np.arange(top+1)*np.pi/top),
              -np.cos(np.arange(1,back)*np.pi/back)][None, :]
    face = np.arange(top+back)<=top
    tilt = bank*body*(1-1.38*end)
    camber = .40+.24*(1-u*u)*(1+bank*u)+tilt*u
    roll = (1-u**4)**.56*np.where(face,.32,-.43)
    profile = camber+roll
    rings[:] = ((centre+shift)[:, None, :]+(axis*scale)[:, None, :]*u[:, :, None]
                +normal[:, None, :]*profile[:, :, None])
    if not silk and name.startswith(('Crown.', 'Fall.')):
        lay(rings, centre+shift, axis*scale, normal, shell, u.ravel(), smooth(t/.20), smooth((t-.60)/.30))
        if name=='Fall.Curl':
            rings[:, :, 1] += 6.6*bell((t-.70)/.16)*smooth((1-t)/.13)
        if name=='Fall.Left':
            rings += bell((t-.50)/.20)[:, :, None]*[1.4, 2., .6]
        if name=='Fall.Right.01':
            rings[:, :, 1] += 2.*bell((t-.55)/.18)
        if name=='Fall.Center':
            rings[:, :, 1] += 2.*bell((t-.36)/.24)*smooth(t/.10)
        if name=='Crown.Left.01':
            rings[:, :, 0] += 4.0*bell((t-.54)/.37)*body*smooth((1-t)/.18)
        if name=='Crown.Left.02':
            rings[:, :, 0] += 1.6*bell((t-.56)/.27)*body*smooth((1-t)/.18)
        if name=='Crown.Left.04':
            rings += bell((t-.56)/.255)[:, :, None]*[2.7, 5.9, -.4]
        if name=='Crown.Left.03':
            rings += bell((t-.61)/.19)[:, :, None]*[3.7, 4.6, -.8]
    points[-1] = centre[0]+shift[0]+normal[0]*.40
    return original.reshape(-1, 3), (rings[:, :top+1]-original).reshape(-1, 3)


def apply():
    shell = envelope()
    for name in SHAPES:
        support = None
        for prefix in ('Hair.', 'Hair.Silk.'):
            obj = bpy.context.scene.objects.get(prefix+name)
            if obj is None:
                assert prefix=='Hair.Silk.', name
                continue
            mesh = obj.data
            xyz = np.empty((len(mesh.vertices), 3), 'f')
            mesh.vertices.foreach_get('co', xyz.ravel())
            points = xyz.astype(float)*1000
            support = ribbon(name, points, support, shell)
            xyz[:] = points*.001
            mesh.vertices.foreach_set('co', xyz.ravel())
            mesh.update()
