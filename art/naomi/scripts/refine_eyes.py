"""Локальная правка взгляда на сетках первого портрета Наоми."""

from math import atan2, exp, hypot, pi, sin

import bpy

from anatomy import surface
from gaze import mix
from studio import PAINT, lin


def bell(t):
    return exp(-t*t)


def iris(a, b):
    """Координаты эллипса, положительное направление вправо и вниз на рисунке."""
    r = hypot(a, b)
    angle = atan2(b, a)
    # Тень от ресниц, дуга рассеянного света снизу и тёмный ободок.
    base = mix((42, 20, 49), (164, 101, 180), (b+.53)*.95)
    base = mix(base, (203, 137, 211), (b-.36+.13*a-.47*a*a)*5.3)
    fiber = sin(28*angle+.9*sin(5*angle)) + .6*sin(47*angle+3*r)
    base = mix(base, (238, 174, 245), (.08+.049*fiber)*bell((r-.62)/.21))
    base = mix(base, (210, 147, 222), .29*bell((hypot(a, .8*b)-.35)/.055))
    # Узкое отражение на противоположном от главного блика крае роговицы.
    base = mix(base, (227, 171, 240), .34*bell((a-.57+.29*b)/.11)*bell((b+.25)/.16))
    rim = mix((31, 13, 40), (99, 52, 102), b+.22)
    return mix(base, rim, (r-.83-.042*b)*10)


def refine(part, u, v, f, sign):
    """Смещения в плоскости исходника в пикселях, вперёд по глубине в мм."""
    # В профиль белок у переносицы сужается. Подъём общий для всех слоёв.
    dome = 2.27*bell((u-269)/8.9)*bell((v-311)/15)
    lower = (.5*bell((u-278)/10)-1.12*bell((u-297)/7)
             -.38*bell((u-263)/6))
    upper = .67*bell((u-278)/12)-.35*bell((u-299)/9)
    upper = lower + (upper-lower)*max(0, min(1, (u-256.5)/4, (306-u)/4))
    if part == 'Brow':
        t = (u-251.5)/60.8
        lift = .63*bell((t-.12)/.21)-.39*bell((t-.67)/.25)
        ink = mix((49, 31, 52), (98, 65, 90), sin(pi*f)*(.5+.42*bell((t-.38)/.24)))
        return -lift+(f-.5)*sin(2*pi*t)*.36, 0, ink
    if part == 'Crease':
        warm = mix((255, 190, 161), (174, 90, 79), sin(pi*f)**.7)
        return upper*.51+.29*(f-.5)-.26*bell((u-294)/12), 0, warm
    if part == 'Sclera':
        edge = bell((u-258)/6)+bell((u-304)/5)
        shadow = .38-.00018*(u-281)**2
        white = mix((185, 138, 153), (255, 244, 245), (f-shadow)*5+.64)
        white = mix(white, (233, 172, 170), edge*.47+.14*f*f)
        return upper*(1-f)+lower*f, dome, white
    if part == 'Iris':
        a, b = (u-279.35)/14.45, (v-310.85)/16.45
        shift = upper*max(0, -b)*1.55 + lower*max(0, b)*1.2
        return shift, dome, iris(sign*a, b)
    if part == 'Pupil':
        a, b = (u-278.77)/3.88, (v-310.55)/6.36
        ink = mix((36, 13, 46), (79, 38, 94), .65*b+.46)
        ink = mix(ink, (36, 13, 44), (hypot(a, b)-.59)*2.9)
        return .29-.42*b, dome, ink
    if part == 'Glint':
        a, b = (sign*(u-279.35)+6.48)/1.67, (v-306.8)/1.91
        light = mix((255, 255, 255), (212, 162, 225), (hypot(a+.2, b+.19)-.52)*1.35)
        return -.42*a+.09*b, dome+.09, light
    if part == 'LowerLid':
        color = mix((234, 150, 138), (255, 202, 181), f)
        return lower, dome*(1-f), color
    if part == 'UpperLid':
        color = mix((255, 218, 192), (197, 110, 106), f*f)
        return upper, dome*f+.79*sin(pi*f)*bell((u-274)/22), color
    if part.startswith('Kohl'):
        color = mix((183, 95, 91), (96, 47, 56), sin(pi*f))
        return lower, dome+(.06 if part == 'Kohl3' else 0), color

    ink = mix((28, 12, 25), (67, 39, 46), sin(pi*f)*bell((u-285)/21))
    if part == 'Liner':
        curl = .12*sin(pi*f)+.91*bell((u-293)/15)*bell((f-.09)/.59)
        return upper+.84*(1-f)*bell((u-280)/15), dome+curl, ink
    if part == 'Wing':
        return -.36*bell((u-304)/5), dome, (40, 19, 26)
    if part == 'Lash1':
        return upper*.9+.61*bell((u-263)/5), dome+.79*bell((u-256)/4), ink
    if part == 'Lash2':
        return upper+.84*bell((u-293.5)/2.5), dome+.53, ink
    if part == 'Lash3':
        return upper+.6*bell((u-307)/2.1), dome+.42, ink
    raise ValueError(part)


def apply():
    """Применить один раз к открытой сцене checkpoints/01/master.blend."""
    # Ряды между верхним и нижним краями, обе крайние колонки сведены в точку.
    rows = dict(Sclera=32, Iris=64, Pupil=14, Glint=10, UpperLid=8)
    for obj in bpy.context.scene.objects:
        if not obj.name.startswith('Eye.'):
            continue
        _, part, side = obj.name.split('.')
        sign, dx, dy = (1, 0, 0) if side == 'L' else (-1, 1.55, 2.25)
        mesh = obj.data
        colors = mesh.color_attributes[PAINT].data
        n = rows.get(part, 6)
        end = {'LowerLid': 0, 'UpperLid': 1}.get(part, .5)
        assert (len(mesh.vertices)-2) % (n+1) == 0, obj.name
        for i, vertex in enumerate(mesh.vertices):
            x, y, z = vertex.co * 1000
            u = 232 + sign*1.2*x - dx
            v = 314 - 1.2*z - dy
            corner = i in (0, len(mesh.vertices)-1)
            f = end if corner else (i-1) % (n+1) / n
            dv, front, color = refine(part, u, v, f, sign)
            if part == 'UpperLid' and corner:
                # В исходной ленте эти две вершины лежат на стороне кожи.
                front += 1.28
            if part in ('Brow', 'Crease'):
                front = surface(x, z) - surface(x, z-dv/1.2)
            if part in ('Liner', 'Wing'):
                x -= sign*1.48*max(0, (u-305)/10)**1.8
            vertex.co = x*.001, (y-front)*.001, (z-dv/1.2)*.001
            colors[i].color = (*lin(color), 1)
        mesh.update()


def orbits():
    """Сохраняем посадку всех слоёв на чуть менее наклонной глазнице."""
    from refine_skin import step
    import numpy as np
    for obj in bpy.context.scene.objects:
        if not obj.name.startswith(('Eye.', 'Skin.Crown')):
            continue
        data=obj.data
        p=np.empty((len(data.vertices),3),'f')
        data.vertices.foreach_get('co',p.ravel())
        x,y,z=(p*1000).T
        u=abs(x)
        depth=(3.65*np.exp(-((u-54)/16)**2)-1.35*np.exp(-((u-23)/10)**2))
        p[:,1]-=.001*depth*step(-19,-44,y)*np.exp(-((z+.6)/21)**2)
        data.vertices.foreach_set('co',p.ravel())
        data.update()
