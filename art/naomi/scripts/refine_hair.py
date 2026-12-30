"""Второй проход по существующим сеткам причёски. Размеры в миллиметрах."""
import bpy
import numpy as np


def smooth(t):
    t = np.clip(t, 0, 1)
    return t*t*(3-2*t)


def bell(t):
    return np.exp(-t*t)


def fit_crown(points):
    # Общая деформация сохраняет посадку подкладки, тонких прядей и пробора.
    x, y, z = points.T
    dome = smooth((z-25)/130)
    x *= 1-.037*dome
    y -= 5*smooth((y-48)/115)*smooth((z+102)/125)
    # Сводим обе стороны к пробору. Дальние дуги не должны торчать над ним
    # отдельными бугорками при взгляде от открытого уха.
    side = smooth((x-7)/31)
    z -= dome*(9.5-side*(8.4+2.4*bell((y+46)/45)))


def draw(name, points, x, t, seed, slim):
    """Ломаная лента света с короткими штрихами по росту волос."""
    front = name.startswith('Fringe.')
    outer = name.startswith(('Fringe.', 'Crown.', 'Fall.'))
    px, py, z = (points[:, :, j] for j in range(3))
    flow = x-.056*np.sin(4*t+seed)
    base = (82+3*np.cos(seed)+3*front+6*slim+8*bell((z-72)/77)
            +12*bell((z+168)/74)-14*bell(t/.16)-17*bell((t-1)/.15))
    edge = np.abs(x)
    shadow = smooth((np.abs(flow)-.64-.09*np.sin(8*t+seed))/.077)
    tone = base-10*shadow-22*edge**14
    # Края блика расходятся по разным волокнам и не образуют белую полосу.
    band = z-79-9*np.sin((px+py)/62)+3*np.cos(12*x+seed)
    brush = np.cos(10*flow+seed)**6
    glint = smooth((11+6*brush-np.abs(band))/6)
    shine = (15*glint+18*brush*bell((band+4*brush)/9))*smooth((1-edge)*4)
    if not slim:
        # Один ряд вершин на каждый тонкий штрих. Длины соседних штрихов
        # разные, их концы сходят на нет под следующей широкой прядью.
        split = x+.44+.022*np.cos(6*t+seed)
        strokes = (10*bell((split+.104)/.065)-21*bell(split/.051)
                   -23*bell((x-.329)/.047)*bell((t-.48-.11*np.cos(seed))/.31)
                   -22*bell((flow-.79+.04*np.cos(seed+t*6))/.056))
        tone += strokes*np.sin(np.pi*t)**.5
    light = shine*(1.1 if front else 1 if outer else .24)
    # Светлая гряда связана высотой, короткие блики расходятся по волокнам.
    fleck = bell((band+1.7)/6.4)*(.27+.73*brush)*smooth((1-edge)*3)
    light += (13 if front else 17 if outer else 4)*fleck
    r = tone+light
    return np.stack([r, .62*tone-2+.56*light, 1.055*tone+4+1.12*light], axis=-1)


def paint(mesh, name, rings, top, x, t, seed):
    count = len(mesh.vertices)
    rgb = np.empty((count, 3))
    rgb[:] = (47, 26, 53)
    surface = rgb[:-2].reshape(rings.shape)
    surface[:, :top+1] = draw(name, rings[:, :top+1], x[:, :top+1], t, seed, top==10)
    rgba = np.ones((count, 4), 'f')
    rgba[:, :3] = ((rgb/255+.055)/1.055)**2.4
    mesh.color_attributes['Pigment'].data.foreach_set('color', rgba.ravel())


def follow(centres, support):
    # Перенос смещений с лицевой стороны основной пряди на её тонкую накладку.
    original, delta = support
    result = []
    for point in centres:
        d = ((original-point)**2).sum(axis=1)
        w = np.exp((d.min()-d)/14)
        result.append((delta*w[:, None]).sum(axis=0)/w.sum())
    return np.array(result)


def reshape(mesh, name, points, supports):
    # В обеих исходных сетках за кольцами следуют остриё и центр корня.
    slim = len(points)==56*16+2
    n, top, back = (56, 10, 6) if slim else (90, 28, 10)
    rings = points[:-2].reshape(n, top+back, 3)
    original = rings[:, :top+1].copy()
    axis = (rings[:, 0]-rings[:, top])*.5
    centre = (rings[:, 0]+rings[:, top])*.5
    seed = .63*sum(map(ord, name))
    i = np.arange(top+back)[None, :]
    x = np.cos(np.pi*np.where(i<=top, i/top, 1+(i-top)/back))
    t = np.arange(n)[:, None]/n
    s = t+.4*t*(1-t)*(2*t-1)
    spine = centre[:, None, :]
    width = axis[:, None, :]*x[:, :, None]
    ridge = rings-spine-width

    end = smooth((s-.57)/.43)
    narrow = 1.04-.38*end
    depth = .67-.22*end
    lift = np.zeros_like(centre)
    if slim:
        narrow = .64-.26*end
        depth = .54-.18*end
        if name.startswith('Silk.'):
            lift += follow(centre, supports[name[5:]])
    elif name.startswith('Fringe.'):
        depth = .61-.26*end
        if name=='Fringe.Wisp':
            narrow = .68-.32*end
        elif name=='Fringe.Part':
            # Увести толстый нижний край за висок к верхней части уха.
            narrow = 1.04-.46*smooth((s-.34)/.65)
            lift[:, 2] = (3*bell((s-.78)/.22))[:, 0]
            lift[:, 0] = (-3*smooth((s-.48)/.43))[:, 0]
        else:
            narrow = 1-.47*smooth((s-.53)/.46)
            lift[:, 0] -= 9*end[:, 0]
            lift[:, 2] -= 7.1*bell((s[:, 0]-.67)/.185)+3*end[:, 0]
    elif name=='Crown.Left.01':
        lift[:, 1] = -5*bell((s[:, 0]-.38)/.25)
        narrow += .09*bell((s-.4)/.3)
    elif name.startswith('Temple.'):
        narrow = .83-.49*end
        depth = .72-.29*end
    elif name.startswith(('Cascade.', 'Nape.')):
        narrow = .96-.43*end
        depth = .76-.33*end
        if name=='Cascade.Inner':
            narrow = 1.09-.34*end
            lift[:, 1] -= 3*bell((s[:, 0]-.68)/.24)
        if name in ('Cascade.Middle', 'Cascade.Long'):
            body = bell((s-.70)/.24)
            narrow += .21*body
            depth += .23*body
            lift[:, 0] += 3*body[:, 0]
    if name.startswith('Temple.Left'):
        root = 1-smooth((s[:, 0]-.08)/.38)
        lift[:, 0] += root*(7 if slim else 8)
        lift[:, 1] += smooth((s[:, 0]+.1)/.4)*(2.2 if slim else -1)
    # Сохраняем зазор над плечом и небольшой веер свободных кончиков.
    lead = {'Cascade.Middle': 5, 'Cascade.Long': 1, 'Cascade.Bend': 3}
    if name in lead:
        lift[:, 1] -= lead[name]*smooth((-centre[:, 2]-73)/90)
    if name=='Nape.Left.02':
        lift[:, 0] += 6*end[:, 0]
    if name=='Nape.Left.03':
        lift[:, 0] += 8*end[:, 0]
    if name=='Fall.Center':
        lift[:, 2] += 12.4*bell(s[:, 0]/.145)
        lift[:, 1] -= 6.2*bell(s[:, 0]/.16)
        narrow += .33*bell(s/.16)
    if name=='Fall.Left':
        lift[:, 0] -= 4.5*bell((s[:, 0]-.10)/.105)
    if name.startswith(('Crown.', 'Fall.')):
        depth *= .85+.062*np.sin(seed)
        narrow *= 1.043+.025*np.sin(seed)
    if name=='Crown.Left.01':
        lift[:, 2] += 4.7*bell((centre[:, 1]-15)/33)
    if name=='Fringe.Part':
        lift[:, 2] += 3.25*smooth((centre[:, 1]+57)/50)
    if name in ('Flyaway.Left','Flyaway.Left.Front'):
        lift[:, 0] -= 6*bell((s[:, 0]-.33)/.19)
    if name=='Cascade.Filament':
        lift[:, 0] += 6*bell((s[:, 0]-.14)/.16)
    points[-2] += lift[-1]

    # Приподнимаем края относительно гребня, оставляя изнанку выпуклой.
    # Небольшая бороздка уходит в сторону вместе с тёмным штрихом.
    flow = x-.085*np.sin(4*t+seed)
    groove = bell((flow+.45+.07*np.cos(6*t+seed))/.091)
    crest = ridge[:, top//2:top//2+1]
    roll = (1-x**4)**.63*(1-.036*groove+.062*x*np.sin(seed))
    ridge[:, :top+1] = crest*roll[:, :top+1, None]
    rings[:] = (spine+lift[:, None, :]+width*narrow[:, :, None]
                +ridge*depth[:, :, None])
    points[-1] = centre[0]+lift[0]
    if not slim:
        # Интерполированное расстояние до пары тонких штрихов.
        # Отрицательная сторона измеряется в мм по ширине каждого сечения.
        dist = (x+.46+.045*np.sin(6*t+seed))*(x-.30+.066*np.cos(5*t+seed))
        dist *= np.linalg.norm(axis, axis=1)[:,None]
        fade = smooth((s-.08)/.32)*smooth((.98-s)/.27)*(i<=top)
        for key, field in (('Filament',dist),('StrokeWeight',fade)):
            attr=mesh.attributes.new(key,'FLOAT','POINT')
            attr.data.foreach_set('value', np.append(field.ravel(),[0.,0.]).astype('f'))
        delta = rings[:, :top+1]-original
        supports[name] = original.reshape(-1, 3), delta.reshape(-1, 3)
    fit_crown(points)
    paint(mesh, name, rings, top, x, t, seed)


def apply():
    supports = {}
    objects = [o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('Hair.')]
    for obj in sorted(objects, key=lambda o: o.name.startswith('Hair.Silk.')):
        mesh = obj.data
        xyz = np.empty((len(mesh.vertices), 3), 'f')
        mesh.vertices.foreach_get('co', xyz.ravel())
        xyz *= 1000
        if obj.name=='Hair.Scalp':
            fit_crown(xyz)
        else:
            reshape(mesh, obj.name[5:], xyz, supports)
        xyz *= .001
        mesh.vertices.foreach_set('co', xyz.ravel())
        mesh.update()
