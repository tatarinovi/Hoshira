"""Дуги челюсти и закрытой улыбки на поперечных петлях версии 04, в мм."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

from refine import array
from refine_skin import step, bell

SKIN='Skin.CrownToShoulders'
STROKES=('Accent.Smile','Accent.Vermilion','Accent.LipLight')


def smile(x):
    r=x/17
    return -61.32+4.48*r*r-.28*r**4+.38*r


def mandible(p):
    # Оставляем низ подбородка на петле 84. От него до вершины
    # подподбородочной выемки ход дуги в глубину составляет 34 мм.
    depth=[71.99,71.51,71.08,70.64,70.09,69.40,68.54,67.45,66.22,
           64.89,63.40,61.52,58.95,55.28,50.08,43.82,37.36,31.64,
           27.33,24.54,22.32,20.58,19.24,18.26,17.60,17.16,16.90,
           16.74,16.66]
    height=[95.82,95.10,93.84,92.13,90.31,88.89,88.34,88.68,89.85,
            91.74,94.06,96.79,99.76,102.94]
    arc=np.cos(np.arange(-96,96)*np.pi/96)
    for i,d in enumerate(depth,73):
        row=p[i]
        width=step(.23,.97,arc)*step(0,-12,row[:,1])
        row[:,1]-=(d+row[96,1])*width
        if 85<=i<85+len(height):
            row[:,2]-=(height[i-85]+row[96,2])*width


def lips(p):
    # Контур верхней губы, линия смыкания и отдельная дуга нижней.
    # Центральный разрез задаёт глубину. К уголкам высота обеих дуг
    # уменьшается, петли сходятся вдоль приподнятой линии улыбки.
    depth=[84.03,83.65,83.54,83.75,83.79,82.86,80.95,80.48,80.85,
           80.55,79.16,77.17,75.22,73.85,72.80]
    baseline=p[64,96,2]
    for i,d in enumerate(depth,58):
        row=p[i]
        x,y,z=row.T
        u=abs(x)
        front=step(28,14,u)*step(-54,-68,y)
        taper=step(17,4,u)
        # Опорная линия проходит через уголки и втягивается в щёку.
        rise=smile(np.clip(x,-17,17))-baseline
        z+=front*(rise-(z-z[96]))*bell((i-64)/5.5)
        # Плавная касательная к щеке исключает резкую впадину рядом с уголком.
        weight=step(32,18,u)*step(-55,-68,y)*step(57,61,i)*step(73,68,i)
        side=69.95-.295*(i-64)
        arch=side+(d-side)*np.exp(-(x/15.6)**2)
        arch+=.26*bell((u-4.8)/3.6)*bell((i-61.7)/1.32)
        arch-=.63*bell((i-64)/1.23)*bell((u-12)/6)
        # К уголку складка уходит назад. Её поперечное сечение постепенно
        # распрямляется, без провала на границе со щекой.
        reach=np.minimum(14.5,u)+4.5*np.tanh(np.maximum(0,u-14.5)/4.5)
        turn=80.95-.866*(np.hypot(reach,4)-4)
        correction=turn-(69.95+11.0*np.exp(-(x/15.6)**2)-.63*bell((u-12)/6))
        arch+=.30*correction*bell((i-64)/4.65)*step(0,6,u)
        y-=front*(d+y[96])*taper
        y-=weight*(arch+y)


def strokes(skin):
    # Привязка к поверхности после лепки. Положение штрихов тянется
    # по складке, светлая кромка остаётся на нижней выпуклости.
    tree=BVHTree.FromPolygons([v.co*1000 for v in skin.vertices],
                              [p.vertices[:] for p in skin.polygons])
    t,a=np.indices((57,5)).reshape(2,-1).astype(float)
    t/=56
    a/=4
    f=2*t-1
    arch=np.maximum(0,np.sin(np.pi*t))
    for name in STROKES:
        mesh=bpy.data.objects[name].data
        if name==STROKES[0]:
            x=17*f
            corner=bell((abs(x)-15.45)/1.5)
            width=.07+(.83+.94*corner)*arch**.29
            z=smile(x)+(a-.5)*width
            push=.23
            # В центре линия растворяется в тёплом пигменте, акцент у уголков.
            pigment=mesh.color_attributes['Pigment'].data
            rgba=array(pigment,'color',4)
            tint=((np.array([237,128,99])/255+.055)/1.055)**2.4
            rgba[:,:3]+=(tint-rgba[:,:3])*(.67*bell((x/9.5)**2))[:,None]
            pigment.foreach_set('color',rgba.ravel())
        elif name==STROKES[1]:
            x=11.4*f
            z=smile(x)-.73-a*(.04+1.55*arch)
            push=.13
        else:
            x=3.05*f+.35
            z=smile(x)-3.56+.28*f+(a-.5)*(.06+1.21*arch)
            push=.13
        for v,xx,zz in zip(mesh.vertices,x,z):
            hit=tree.ray_cast((xx,-150,zz),(0,1,0))[0]
            assert hit is not None
            v.co=(xx*.001,(hit.y-push)*.001,zz*.001)
        mesh.update()


def apply():
    skin=bpy.data.objects[SKIN].data
    coords=array(skin.vertices,'co',3)
    p=coords.astype(float).reshape(142,192,3)*1000
    mandible(p)
    lips(p)
    coords[:]=p.reshape(-1,3)*.001
    skin.vertices.foreach_set('co',coords.ravel())
    skin.update()
    # Угол видимой челюсти в трёх четвертях. Не дублируем контур
    # подбородка линией от щеки там, где две границы уже почти сошлись.
    fade=skin.attributes["JawWeight"].data
    weights=array(fade,"value",1).reshape(p.shape[:2])
    weights[73:91]*=step(9,24,abs(p[73:91,:,0]))
    fade.foreach_set("value",weights.ravel())
    strokes(skin)
