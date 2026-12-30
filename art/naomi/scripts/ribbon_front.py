"""Ленты чёлки, висков и переднего каскада. Координаты в миллиметрах."""
import bpy
import numpy as np
from refine_hair import bell, smooth, follow

ZONES = ('Fringe.', 'Cascade.', 'Temple.', 'Flyaway.')


def shape(name, spine):
    """Смещение центров от корня до острия и размах между кромками."""
    x, y, z = spine.T
    offset = np.zeros_like(spine)
    dx, dy, dz = offset.T
    width = np.ones_like(x)
    if name.startswith('Cascade.'):
        # Перед поворотом к ключице оставить массу у плеча. Разводим
        # последние сантиметры соседних лент в глубину и по ширине.
        arc = bell((z+153)/64)
        hook = smooth((-z-172)/54)
        if name == 'Cascade.Long':
            # Ближняя кромка доходит до чёлки у дальнего глаза при +45°.
            dy -= 9.5*bell((z-1)/35)
            dx -= 6.3*bell((z+76)/46)
            width += .115*bell((z+5)/36)
            dx -= 10*arc + 2*hook
            dy -= 6*arc+5*bell((z+142)/51)+5*bell((z+72)/43)
            dz -= 4*bell((z+198)/25)
            width += .12*bell((z+98)/71)-.31*hook
        elif name in ('Cascade.Flick', 'Cascade.Filament'):
            dx -= 9*arc+3*hook
            dy += 6*bell((z+165)/43)
            if name == 'Cascade.Filament':
                dx += 5*bell((z+109)/36)
                dy += 4*bell((z+41)/35)
            if name == 'Cascade.Flick':
                dx += 3*hook
                dy -= 3*bell((z+124)/34)
            dz += 3*hook
            width += .24*arc
        elif name == 'Cascade.Middle':
            dx -= 6*arc+3.8*bell((z+76)/43)
            dy -= 5*arc
            width += .26*arc-.23*hook
        elif name == 'Cascade.Bend':
            dx -= 4*bell((z+108)/36)
            dy -= 7*bell((z+100)/62)+6*smooth((-z-120)/35)
            dz -= 3*bell((z+140)/18)
            width += .08*bell((z+60)/42)
        elif name == 'Cascade.Inner':
            width += .12*bell((z+110)/23)-.18*smooth((-z-104)/39)
            side = smooth((-z-59)/75)
            dx -= 11*side+4*bell((z+124)/33)
            dy -= 15*side-4*smooth((-z-125)/25)
        elif name == 'Cascade.Short':
            dx += 4*smooth((-z-55)/36)
            dy -= 7*bell((z+60)/31)
            width *= 1.12
        # Разгрузить профиль у подбородка, сохранив выход перед плечом.
        relief = {'Cascade.Long': 11, 'Cascade.Bend': 15, 'Cascade.Filament': 11,
                  'Cascade.Short': 5, 'Cascade.Flick': 6, 'Cascade.Inner': 3,
                  'Cascade.Middle': 6}
        dy += relief.get(name, 0)*bell((z+85)/37)
    elif name == 'Fringe.Wisp':
        # Под основной чёлкой тонкая дуга возвращается к переносице.
        near = smooth((35-z)/31)
        dx += 1.6*bell((z-35)/20)+2*near
        dy -= 1.8*bell((z-45)/31)
        dz -= 2.6*near
        width += .16*bell((z-33)/25)
    elif name in ('Fringe.Sweep', 'Fringe.Veil', 'Flyaway.Fringe'):
        side = smooth((-x-49)/46)
        dy -= 4*bell((x+46)/33)+8*side
        dz += 4*side
        if name == 'Fringe.Sweep':
            dx -= 1.8*bell((x+48)/24)
            dy -= 1.8*bell((x+20)/34)
            width += .04*bell((x+25)/32)
        if name == 'Fringe.Veil':
            width += .08*bell((x+43)/39)
    elif name == 'Fringe.Crest':
        dy -= 3*bell((z-12)/32)
        dz += 11*smooth((18-z)/38)
        dy += 7*smooth((15-z)/32)
        dy -= 3*smooth((26-z)/30)
    elif name == 'Fringe.Part':
        width -= .06*bell((z-47)/23)
        dy -= 1.8*bell((z-38)/22)
    elif name == 'Temple.Back':
        side = smooth((y+19)/17)
        dx += 8.5*side
        dy += 3*side
        dz += 2*side
        width += .56*side
    elif name == 'Temple.Left':
        dx += 3.9*bell((z+16)/35)
        dy += 1.5*bell((z+62)/25)
        dz -= 3*smooth((-z-38)/54)
    elif name == 'Temple.LeftFine':
        dx += 3*bell((z+16)/34)
        dy -= 3*smooth((-z-18)/42)
    elif name == 'Temple.Right':
        dx -= 6*bell((z+8)/24)
        dy -= 2.3*smooth((-z-21)/23)
        dz += 2*smooth((-z-10)/28)
        width *= 1.09
    elif name == 'Flyaway.Cheek':
        dx -= 3*bell((z+14)/22)
        dz += 2*smooth((-z-10)/28)
    elif name in ('Flyaway.Left', 'Flyaway.Left.Front'):
        # Непрерывный внешний изгиб за ухом начинается под боковым слоем.
        if name == 'Flyaway.Left.Front':
            dx -= 7*smooth((z+22)/43)*smooth((69-z)/44)
            dy += 19*smooth((70-z)/80)
        else:
            dx -= 15*smooth((84-z)/69)
    elif name == 'Flyaway.Left.Back':
        # Уложить заднюю свободную дугу под крупными затылочными лентами.
        dy -= 15*bell((z-16)/57)
    elif name == 'Flyaway.Right.Fore':
        dy += 2.4*bell((z+8)/48)
    elif name == 'Flyaway.Right.Back':
        dx -= 4*bell((z+105)/55)
        dy -= 9*bell((z+105)/51)
    return offset, width


def reshape(name, points, supports):
    slim = len(points) == 56*16+2
    n, top, back = (56, 10, 6) if slim else (90, 28, 10)
    rings = points[:-2].reshape(n, top+back, 3)
    original = rings[:, :top+1].copy()
    mid = (rings[:, 0]+rings[:, top])/2
    axis = (rings[:, 0]-rings[:, top])/2
    spine = np.vstack((mid, points[-2]))
    shift, span = shape(name, spine)
    silk = name.startswith('Silk.')
    if silk:
        shift += follow(spine, supports[name[5:]])
    # В старой сетке высоты гребня снаружи и изнутри местами менялись
    # независимо. Обе поверхности строим от единой изогнутой середины.
    t = np.arange(n)/n
    fade = smooth(t/.12)
    ridge = rings[:, top//2]-mid
    h = np.linalg.norm(ridge, axis=1)
    normal = ridge/h[:, None]
    # Развернуть тонкую прядь у переносицы в профиль и постепенно
    # открыть лицевую сторону длинной ленты при повороте к ключице.
    z = mid[:, 2]
    if name == 'Fringe.Wisp':
        axis[:, 1] += 4.6*bell((z-39)/36)*smooth((z-4.65)/11)
    if name == 'Cascade.Long':
        axis[:, 1] -= .11*axis[:, 0]*bell((z+134)/75)

    if name in ('Fringe.Wisp', 'Cascade.Long'):
        normal = np.cross(np.gradient(spine+shift,axis=0)[:-1], axis)
        normal /= np.linalg.norm(normal, axis=1)[:, None]
    radius = np.linalg.norm(axis, axis=1)
    depth = np.minimum(h, radius*(.42 if slim else .255))
    if silk:
        depth *= .57
    if name.startswith('Flyaway.'):
        depth = .75*h
    i = np.arange(top+back)
    a = np.pi*np.where(i<=top, i/top, 1+(i-top)/back)
    across = np.cos(a)
    # Толщина сходит на нет у обеих кромок. На изнанке сохраняется
    # лёгкая вогнутость, вершина сгиба переходит с одной стороны на другую.
    bend = .41*(1-across**2)*(1+.22*across*np.sin(5*t[:, None]))
    profile = bend+.59*np.sin(a)
    section = (axis[:, None]*across[None, :, None]*span[:-1, None, None]
               + normal[:, None]*(depth[:, None]*profile)[:, :, None])
    if name == 'Fringe.Veil':
        # Скрытая верхняя кромка заходит под боковую прядь у виска.
        reach = bell((z-34)/26)*smooth((z+10)/28)
        overlap = reach[:, None]*smooth((.25-across)/1.25)
        section[:, :, 1] += 8*overlap
        section[:, :, 2] += 3*overlap
    # Корневой веер исходной формы остаётся скрытым под пробором.
    rings += fade[:, None, None]*(mid[:, None]+section-rings) + shift[:-1, None]
    points[-2] += shift[-1]
    points[-1] += shift[0]
    if not slim:
        delta = rings[:, :top+1]-original
        supports[name] = original.reshape(-1, 3), delta.reshape(-1, 3)


def apply():
    supports = {}
    for obj in sorted(bpy.context.scene.objects, key=lambda o: o.name.startswith('Hair.Silk.')):
        if obj.type != 'MESH' or not obj.name.startswith('Hair.'):
            continue
        name = obj.name[5:]
        if not name.removeprefix('Silk.').startswith(ZONES):
            continue
        mesh = obj.data
        coords = np.empty((len(mesh.vertices),3), 'f')
        mesh.vertices.foreach_get('co', coords.ravel())
        points = coords.astype(float)*1000
        reshape(name, points, supports)
        coords[:] = points*.001
        mesh.vertices.foreach_set('co', coords.ravel())
        mesh.update()
