"""Третий проход по существующим слоям волос. Смещения заданы в мм."""
import bpy
import numpy as np
from refine_hair import bell, smooth


def contour(points, name):
    # Единое поле для оболочки, широких прядей и тонких накладок.
    # Все веса вычисляются в координатах второго прохода.
    x, y, z = points.T
    width = smooth((np.abs(x)-61)/46)*smooth((z+116)/114)
    back = smooth((y-64)/90)*smooth((z+100)/88)
    dome = smooth((z-28)/124)
    crest = 3.2+5.8*bell((x+15)/43)

    # Вытягиваем свод со стороны каскада. Нижняя часть остаётся
    # на прежнем месте у шеи и в точках перехода через плечо.
    dx = -.054*x*width
    dy = -5.6*back
    dz = dome*crest

    # За ухом поднимаем кромку, не обрывая её при повороте к затылку.
    ear = smooth((x-62)/24)*bell((y-25)/24)*bell((z-10)/30)
    dz += 5.3*ear
    dy += 2.2*ear

    # В анфас край идёт по ресницам. Смещение поперёк лба оставляет
    # просвет в профиль, где глаз уже прикрыт более дальней частью дуги.
    lid = bell((x+49)/26)*bell((z-15)/32)*smooth((-y-42)/24)
    dx += 5.4*lid
    dz -= 1.15*lid*smooth((x+59)/17)
    dy += 6.5*bell((x+72)/23)*bell((z-7)/23)*smooth((-y-45)/20)

    # В профиль открыть щёку. Боковые слои проходят позади височной пряди,
    # к плечу снова выходят вперёд. Участок над ресницами отводим меньше.
    if not name.startswith(('Hair.Temple.','Hair.Flyaway.Cheek')):
        side = smooth((-x-45)/30)*smooth((-y-2)/31)
        dy += side*(11.8*bell((z+59)/69)+3.8*bell((z-8)/26))*smooth((z+158)/61)
        dy += 2.1*bell((x+52)/13)*bell((z-12)/10)*smooth((-y-59)/9)
    if name.startswith(('Hair.Temple.Right','Hair.Flyaway.Cheek')):
        dy += 4.4*bell((z+13)/24)
        dx -= 2.5*bell((z-5)/18)
        tip = smooth((-z-14)/33)
        dy -= 4.5*tip
        if name.endswith('Cheek'):
            dz += 7.4*tip
            dx += 4.1*tip
            dy += 2.3*tip
            # У кончика дуга непрерывна и лежит рядом с тонким виском.
            shift = smooth((-z-15)/20)*(-32.8+.32*(z+dz)-y-dy)
            bend = shift[:-2].reshape(56,16)
            bend[:] = bend.mean(axis=1,keepdims=True)
            dy += shift
    if name=='Hair.Fringe.Part':
        dy -= 6.15*bell((x-61)/20)*bell((z-32)/22)
    # Отдельный изгиб на уровне уха, кончик собирается с большой прядью.
    if name=='Hair.Cascade.Short':
        dx -= 7.1*smooth((-z-43)/48)
        dy += 4.4*smooth((-z-52)/41)
    if name=='Hair.Cascade.Filament':
        dy -= 4.4*bell((z+128)/39)
    if name=='Hair.Cascade.Inner':
        dy -= 3.2*bell((z+110)/27)

    # Вытягиваем дугу до шеи. Нижняя прядь выходит из-под соседней
    # плавно, иначе её ребро обрывается поперёк затылка.
    if name == "Hair.Fall.Inlay":
        dy += 4.1*bell((z+79)/45)
    dx -= 5.2*bell((x+9)/50)*bell((z+72)/56)*smooth((y-56)/39)

    # В левом повороте камеры дальний висок остаётся за подбородком.
    if name == "Hair.Temple.Left":
        tip = smooth((-z-47)/46)
        dx -= 6.2*tip
        dz += 2.4*tip

    x += dx
    y += dy
    z += dz


def apply():
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH' or not obj.name.startswith('Hair.'):
            continue
        mesh = obj.data
        xyz = np.empty((len(mesh.vertices), 3), 'f')
        mesh.vertices.foreach_get('co', xyz.ravel())
        points = xyz.astype(float)*1000
        contour(points, obj.name)
        xyz[:] = points*.001
        mesh.vertices.foreach_set('co', xyz.ravel())
        # Светлее фиолетовые полутона в глубине боба, без обесцвечивания туши.
        color = mesh.color_attributes['Pigment'].data
        sample = np.empty((len(color),4),'f')
        color.foreach_get('color',sample.ravel())
        lift = .085+.14*bell((points[:,2]+72)/88)
        sample[:,:3] *= 1+lift[:,None]*np.array([1.0,1.08,.90])
        color.foreach_set('color',sample.ravel())
        mesh.update()
