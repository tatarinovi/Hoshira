"""Посадка отдельных прядей версии 05. Координаты в миллиметрах."""
import bpy
import numpy as np

from refine_hair import smooth, bell, follow


def adjust(name, rings):
    # t идёт вдоль пряди, u одинаково задаёт обе стороны ленты от края до края.
    top, back = 28, 10
    t = np.arange(len(rings))[:, None]/len(rings)
    u = np.r_[np.cos(np.arange(top+1)*np.pi/top), -np.cos(np.arange(1, back)*np.pi/back)]
    axis = (rings[:, :1] - rings[:, top:top+1])/2

    def patch(distance):
        return bell(distance)*smooth(3-abs(distance))

    def move(mask, x=0, y=0, z=0):
        rings[:] += mask[:, :, None]*[x, y, z]

    def taper(mask):
        rings[:] -= axis*(mask*u)[:, :, None]

    if name == 'Fringe.Part':
        # Край чёлки прячет корень височной пряди под дугой над ухом.
        move(smooth((t-.518)/.26)*smooth((1-t)/.14), x=13.5, z=3.4)
        taper(-.13*patch((t-.73)/.1))
    elif name == 'Fringe.Veil':
        move(patch((t-.595)/.15)*smooth((.08-u)/.8), x=-.94, y=-2.28)
    elif name == 'Cascade.Long':
        # Внутреннюю кромку у кожи оставляем на месте. Наружная уходит под верхний слой.
        root = .43*smooth((.32-t)/.23)
        rings[:] += root[:, :, None]*axis
        taper(root)
        move(patch((t-.178)/.075)*smooth((.8-u)/1.2),x=3.65,y=3.1,z=-1.35)
        move(patch((t-.232)/.047)*smooth((.6-u)/1.4),x=3.4,y=2.8)
    elif name == 'Crown.Right.01':
        move(patch((t-.66)/.11), x=-1.5, y=-3.2)
        # Доводим перекрытие над длинной прядью при повороте на −45°.
        move(patch((t-.679)/.078)*smooth((.85-u)/1.42),x=-4.2,y=-3.1,z=-4.1)
    elif name == 'Fall.Right.01':
        # У затылка сужаем рёбра перед местом, где их срезал соседний слой.
        move(patch((t-.88)/.12)*smooth((1-t)/.085), y=7.5, x=3, z=1.8)
        taper(.45*patch((t-.81)/.12))
    elif name == 'Fall.Right.02':
        move(smooth((.18-t)/.18), x=3, z=1)
    elif name == 'Fall.Right.03':
        move(patch((t-.905)/.11)*smooth((1-t)/.05), x=-4, y=3)
    elif name == 'Crown.Right.04':
        move(patch((t-.86)/.115)*smooth((1-t)/.09), x=-5, y=3)
        taper(.18*patch((t-.81)/.12))
    elif name == 'Nape.Left.01':
        move(patch((t-.74)/.18)*smooth((1-t)/.17), x=2.75, z=-1.1, y=-3.25)
    elif name == 'Nape.Left.02':
        move(patch((t-.75)/.18)*smooth((1-t)/.27), x=-.5, y=1.5, z=1.2)
    elif name == 'Nape.Left.04':
        # Закрываем просвет со стороны уха, оставляя край у шеи на месте.
        move(patch((t-.74)/.13)*smooth((1-t)/.15)*smooth((.8-u)/1.6), x=6.5, z=-1.4)


def apply():
    for name in ('Fringe.Part', 'Fringe.Veil', 'Cascade.Long', 'Crown.Right.01',
                 'Fall.Right.01', 'Fall.Right.02', 'Fall.Right.03', 'Crown.Right.04',
                 'Nape.Left.01', 'Nape.Left.02', 'Nape.Left.04'):
        for prefix in ('Hair.', 'Hair.Silk.'):
            obj = bpy.context.scene.objects.get(prefix + name)
            if obj is None:
                assert prefix == 'Hair.Silk.'
                continue
            mesh = obj.data
            xyz = np.empty((len(mesh.vertices), 3), 'f')
            mesh.vertices.foreach_get('co', xyz.ravel())
            points = xyz.astype(float)*1000
            n, top, back = (90, 28, 10) if prefix == 'Hair.' else (56, 10, 6)
            rings = points[:-2].reshape(n, top+back, 3)
            if prefix == 'Hair.':
                original = rings.copy()
                adjust(name, rings)
                shift = rings-original
                points[-1] += shift[0, top//2]
                support = (original[:, :top+1].reshape(-1, 3), shift[:, :top+1].reshape(-1, 3))
            else:
                # У тонкой накладки свой шаг. Смещение переносим по ближайшей поверхности.
                offset = follow(rings[:, top//2], support)
                if name == 'Cascade.Long':
                    # Накладка начинается ниже корня, уже на открытом участке.
                    offset *= .35
                    offset += smooth((.19-np.arange(n)/n)/.18)[:, None]*[5.7,3.6,-1.2]
                for _ in range(3):
                    offset[1:-1] = .25*(offset[:-2]+2*offset[1:-1]+offset[2:])
                rings += offset[:, None]
                points[-2] += offset[-1]
                points[-1] += offset[0]
            xyz[:] = points*.001
            mesh.vertices.foreach_set('co', xyz.ravel())
            mesh.update()

    clear_roots()


def clear_roots():
    from mathutils.bvhtree import BVHTree
    skin=bpy.data.objects['Skin.CrownToShoulders'].data
    tree=BVHTree.FromPolygons([v.co*1000 for v in skin.vertices],[p.vertices[:] for p in skin.polygons])
    for name in ['Temple.Right','Flyaway.Cheek','Cascade.Inner','Cascade.Middle',
                 'Cascade.Bend','Cascade.Short','Nape.Fold','Nape.Center','Temple.Back']:
        mesh=bpy.data.objects['Hair.'+name].data
        count=len(mesh.vertices)
        points=np.empty((count,3),'f')
        mesh.vertices.foreach_get('co',points.ravel())
        v=points.astype(float)*1000
        stride=38 if count==3422 else 16
        rows=v[:-2].reshape(-1,stride,3)
        if name=='Flyaway.Cheek':
            fade=smooth((-.012-points[:,2])/.030)
            v+=fade[:,None]*[-2.34,-1.74,1.75]
        if name=='Cascade.Inner':
            # Внутренний слой огибает правую раковину снаружи.
            t=np.arange(len(rows))
            wide=np.interp(t,[0,8,12,20,25,28,34,39],[12,7.9,7.1,15.3,16.6,15.8,5.6,0])
            for _ in range(5):
                wide[1:-1]=(wide[:-2]+2*wide[1:-1]+wide[2:])/4
            rows[:,:,0]-=wide[:,None]
            v[-1,0]-=wide[0]
        # Сдвигаем сечения вместе с изнанкой. Расстояние до кожи учитывает
        # обе раковины, толщина ленты при сдвиге сохраняется.
        for _ in range(3):
            shift=np.zeros((len(rows),3))
            for index,row in enumerate(rows):
                margin=0.
                for p in row:
                    q,n,_,_=tree.find_nearest(p)
                    gap=(p-q).dot(n)
                    if gap<margin:
                        margin=gap
                        shift[index]=np.array(n)*(.46-gap)
            if not shift.any():
                break
            for _ in range(8):
                shift[1:-1]=.25*(shift[:-2]+2*shift[1:-1]+shift[2:])
            rows+=shift[:,None]
            v[-2]+=shift[-1]
            v[-1]+=shift[0]
        points[:]=v*.001
        mesh.vertices.foreach_set('co',points.ravel())
        mesh.update()
