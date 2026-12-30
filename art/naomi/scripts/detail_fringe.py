"""Подгонка глубины чёлки к дуге лба. Расстояния в миллиметрах."""
import bpy
import numpy as np

from refine_hair import bell, smooth


def apply():
    for obj in bpy.context.scene.objects:
        if not (obj.name.startswith(('Hair.Fringe.', 'Hair.Silk.Fringe.'))
                or obj.name == 'Hair.Flyaway.Fringe'):
            continue
        mesh = obj.data
        xyz = np.empty((len(mesh.vertices), 3), 'f')
        mesh.vertices.foreach_get('co', xyz.ravel())
        x, y, z = xyz.astype(float).T*1000

        # Общая дуга для широких прядей и тонких накладок. У виска
        # плоскость отсчёта отступает назад, у пробора сдвиг затухает.
        side = smooth((-x-12)/68)*smooth((z-12)/22)*smooth((93-z)/49)
        depth = -y-80+23*side
        shift = .38*np.logaddexp(0, depth/2)*2*smooth((132-z)/38)

        # Лёгкий кончик виден в профиль на фоне просвета над переносицей.
        if obj.name == 'Hair.Fringe.Wisp':
            shift -= 4.5*bell((z-26)/24)
        else:
            shift += 2.6*bell((z-29)/21)*smooth((-y-70)/17)*smooth((9-x)/22)
        # Оставляем просвет над внешним краем подводки и ресницами.
        shift -= 1.8*bell((x+55)/13)*bell((z-12)/8)*bell((y+61)/11)
        # Обводка на другом виске проходит перед кончиком левой брови.
        shift -= 2.2*bell((x-66)/13)*bell((z-29)/11)*bell((y+46)/15)

        xyz[:, 1] = (y+shift)*.001
        mesh.vertices.foreach_set('co', xyz.ravel())
        mesh.update()
