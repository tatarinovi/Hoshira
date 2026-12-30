"""Посадка ресниц на подводку портрета 05. Меняется только Y, расчёт в мм."""

import bpy
import numpy as np


def apply():
    touched = []
    objects = bpy.context.scene.objects
    for side in ('L', 'R'):
        liner = objects[f'Eye.Liner.{side}']
        # В gaze.eye у подводки 83 сечения по 7 точек и два острых конца.
        verts = liner.data.vertices
        if len(verts) != 83 * 7 + 2:
            raise ValueError(f'Неизвестная сетка подводки {liner.name}')
        upper = verts[:1] + verts[1:-1][::7] + verts[-1:]
        xs, ys, zs = np.array([tuple(v.co) for v in upper]).T * 1000
        xs = abs(xs)

        # В профиль средняя ресница смотрит вперёд, внешняя — к виску.
        for index, slope in enumerate((.49, 1.03, .51), 1):
            obj = objects[f'Eye.Lash{index}.{side}']
            for v in obj.data.vertices:
                x, _, z = v.co
                hit, point, _, _ = liner.ray_cast((x, -.2, z), (0, 1, 0))
                if hit:
                    depth = point.y * 1000
                else:
                    # Выше края плавно загибаем свободный конец к зрителю.
                    u = abs(x) * 1000
                    rise = z * 1000 - np.interp(u, xs, zs)
                    depth = np.interp(u, xs, ys) - slope * rise**2 / (rise + .48)
                # Подводка закрывает корень. Зазор исключает пересечение граней.
                v.co.y = (depth + .10) * .001
            obj.data.update()
            touched.append(obj.name)
    return touched
