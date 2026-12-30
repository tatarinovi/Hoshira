"""Стопы Naomi по листу № 7. Высота h растёт вниз, опорная плоскость h=770."""
from math import cos, pi, sin
from extremities import _nail, _roots, _strip, _tip


def _heel(mesh, ring, point):
    """Лодыжки на разных уровнях, ахиллово сухожилие сужается над пяткой."""
    last = ring
    heel = []
    # Высота, полуширина, центр по y, передний и задний радиусы, две лодыжки.
    for h, w, y, front, back, inner, outer in [
        (713, 11.65, 25, 14.65, 13.7, .12, 0),
        (719, 11.55, 25.3, 15.45, 12.8, .48, .1),
        (724, 11.55, 25.4, 16.75, 12.05, 1.77, .55),
        (728, 11.7, 25.3, 18.7, 11.85, 1.95, 1.25),
        (732, 12, 25, 20.65, 12.2, .89, 2.32),
        (741, 12.15, 25, 21.65, 12.9, .18, .77),
        (751, 12.5, 25.4, 21, 16.6, 0, .1),
        (761, 13.35, 25.8, 20.25, 18.65, 0, 0),
        (767.5, 12.4, 26, 18.65, 17.45, 0, 0),
        (769.35, 10.65, 26.6, 15.2, 14.2, 0, 0),
        (770, 8.2, 27.1, 11.2, 10.75, 0, 0),
        (770, 4.45, 27.5, 6.3, 6.15, 0, 0),
    ]:
        row = []
        tendon = max(0, 1 - abs(h - 734) / 21)
        # Внутренний свод начинается на передней границе пяточной подушки.
        rise = 4.25 if h == 767.5 else (1.5 if h == 769.35 else 0)
        for i in range(24):
            if 732 < h < 767.5 and (i < 4 or i > 20):
                row.append(None)
                continue
            u, v = sin(pi * i / 12), -cos(pi * i / 12)
            bone = (inner if u < 0 else outer) * abs(u) ** 9
            x = 33 + u * (w * (1 - .42 * tendon * max(0, v) ** 2) + bone)
            depth = y + v * (front if v < 0 else back)
            depth += 1.4 * tendon * max(0, v) ** 12
            z = h - rise * max(0, -v) ** 2 * (1 - u)
            row.append(mesh.v(point(x, depth, z)))
        _strip(mesh, last, row,
               (20, 21, 22, 23, 0, 1, 2, 3) if 732 < h <= 767.5 else ())
        heel.append(row)
        last = row
    _tip(mesh, last, point(33, 27.5, 770))
    a, b, c, d, e = heel[4:9]
    return (a[:5] + [b[4], c[4], d[4]] + e[4::-1] + e[20:][::-1]
            + [d[20], c[20], b[20]] + a[20:])


def _arch(mesh, last, point):
    # Поперечные сечения от внутреннего края к внешнему. На подошве
    # заданы просветы над полом. Площадки опоры занимают несколько рядов,
    # чтобы после сглаживания сохранить контакт под I и V плюсневыми костями.
    for y, x, w, h, curve, turn, rise in [
        (1.4, 34, 12.85, 735.3, 6.1, .3,
         [11.5, 10.2, 9.4, 8.5, 7.5, 6.4, 5.1, 3.95, 3, 2.5, 4.0]),
        (-5.2, 35, 14.4, 740.4, 5, 1.6,
         [10.2, 9.1, 8.1, 7, 5.6, 4.2, 2.9, 1.65, .81, .65, 2.4]),
        (-11.6, 35.95, 16.45, 744.7, 3.7, 2.7,
         [6.1, 4.8, 3.85, 3.15, 2.7, 2.14, 1.49, .68, .15, .35, 2.25]),
        (-17.5, 36.65, 17.95, 747.7, 3.25, 3.65,
         [3.85, .8, .32, .29, .68, .75, .55, .18, 0, 0, 1.95]),
        (-21.7, 36.95, 18.85, 749.6, 2.8, 4.1,
         [2.6, 0, 0, 0, .1, .25, .14, 0, 0, 0, 1.77]),
        (-25, 36.95, 18.95, 751.45, 2.25, 4.35,
         [2.3, 0, 0, 0, 0, .08, .02, 0, 0, 0, 1.55]),
        (-27.9, 37.05, 18.55, 753.65, 1.6, 4.4,
         [2.6, 0, 0, 0, .1, .28, .26, 0, 0, 0, 1.84]),
    ]:
        row = [None] * 24
        for i in range(-5, 6):
            f = i / 5
            d = y + curve * f * f + turn * f
            high = h + 5.7 * f * f + 3.55 * f + 1.35 * f ** 6
            high += .61 * (i % 2) * max(0, (-y - 11) / 17)
            u = x + w * .919 * f
            row[i] = mesh.v(point(u, d, high))
            row[12 - i] = mesh.v(point(u, d, 770 - rise[i + 5]))
        for sign in (-1, 1):
            p, q = mesh.p[row[5 * sign]], mesh.p[row[12 - 5 * sign]]
            row[6 * sign] = mesh.v(point(x + sign * w, p[1] + .6, .38 * p[2] + .62 * q[2]))
        mesh.bridge(last, row)
        last = row
    return last


# Отдельные сечения двухфалангового большого пальца и согнутых малых.
# Доля длины, полуширина в долях радиуса, высота спинки, просвет снизу.
_HALLUX = [
    (.12, 1.01, 1.16, 1.28), (.24, .98, 1.065, 1.92),
    (.34, .965, 1.055, 2.2), (.41, .99, 1.09, 1.72),
    (.49, .985, 1.055, .77), (.55, .96, 1.01, .21),
    (.62, .98, .99, 0), (.73, 1.01, .966, 0),
    (.84, .987, .92, 0), (.91, .89, .83, .46),
    (.977, .615, .67, 1.68),
]
_LESSER = [
    (.14, .99, 1.22, 1.65), (.24, .965, 1.25, 2.4),
    (.32, 1, 1.29, 2.91), (.39, .998, 1.25, 2.66),
    (.49, .91, 1.108, 1.72), (.56, .88, 1.042, .68),
    (.63, .922, 1, 0), (.73, .982, .947, 0),
    (.83, .996, .88, 0), (.921, .855, .766, .45),
    (.976, .555, .642, 1.35),
]


def _toe(mesh, root, point, spec, index, suffix):
    x0, y0, x1, y1, radius, height, tilt, bend, roll = spec
    first = len(mesh.p)
    rings = [root]
    profile = _LESSER if index else _HALLUX
    for j, (t, scale, top, gap) in enumerate(profile):
        # Первые фаланги продолжают лучи плюсны, ногти наклонены к краям.
        center = x0 + (x1 - x0) * t + bend * sin(t * pi)
        forward = y0 + (y1 - y0) * t
        roof = height * top
        row = []
        for u, z in [(0, 0), (-.59, .075), (-1, .43), (-.83, .87),
                     (0, 1), (.83, .87), (1, .43), (.59, .075)]:
            dx = radius * scale * u * (1 + .04 * t)
            pad = 0 if gap == 0 and z < .1 else z
            rise = gap + (roof - gap) * pad + u * roll * pad * t
            depth = forward + dx * (tilt * (1 - t) + roll * .25 * t)
            row.append(mesh.v(point(center + dx, depth, 770 - rise)))
        cut = len(profile) - 5 < j <= len(profile) - 2
        _strip(mesh, rings[-1], row, (3, 4) if cut else ())
        rings.append(row)
    # Для окраски ногтя берём внутренний контур и середину ложа.
    bed = rings[-5:-1]
    _nail(mesh, bed)
    border = 2 * len(bed) + 2
    mesh.tag('ToeNail' + str(index + 1) + suffix,
             [*range(len(mesh.p) - border, len(mesh.p)), *(r[4] for r in bed[1:-1])])
    _tip(mesh, rings[-1], point(x1, y1, 770 - height * .395))
    mesh.tag('Toe' + str(index + 1) + suffix, list(range(first, len(mesh.p))))


def foot(mesh, ring, side):
    """Кольцо голени из 24 вершин переходит в пятку, свод и пять пальцев."""
    suffix = '.L' if side == 1 else '.R'
    first = len(mesh.p)

    def point(x, y, h):
        return side * x, y, h

    last = _arch(mesh, _heel(mesh, ring, point), point)
    width = [19.5, 24.35, 29.2, 32.8, 36.4, 39.7, 43, 46.05, 49.1, 51.9, 54.7]
    arc = [-31.8, -32.7, -33.1, -32.7, -32, -31.1, -30, -28.85, -27.5, -25.55, -23.8]
    top = [759.2, 755, 757.2, 756.9, 758.5, 758, 759.6, 759.4, 761.1, 760.9, 763.2]
    sole = [767, 769.55, 768.1, 769, 768.4, 769, 768.5, 769.1, 768.6, 769.1, 767.7]
    rim = [None] * 24
    for i, x in enumerate(width):
        rim[i - 5] = mesh.v(point(x, arc[i], top[i]))
        rim[17 - i] = mesh.v(point(x, arc[i] - .75, sole[i]))
    rim[18] = mesh.v(point(18.95, -31.5, 763.25))
    rim[6] = mesh.v(point(55.2, -23.9, 765.65))
    mesh.bridge(last, rim)
    mesh.tag('Foot' + suffix, list(range(first, len(mesh.p))))
    webs = [point(width[i], arc[i] - .35, (top[i] + sole[i]) / 2) for i in (2, 4, 6, 8)]
    underside = [rim[12 - i] for i in range(24)]
    # Кончик, радиус, высота, направление основания, изгиб оси, скат ногтя.
    specs = [(25.42, -46.65, 5.27, 11.35, -.12, -.16, -.44),
             (33.96, -44.35, 3.5, 9.1, .13, .08, -.08),
             (40.54, -41.8, 3.27, 8.48, .3, .31, .21),
             (46.68, -37.96, 2.99, 7.89, .39, .41, .49),
             (52.28, -33.38, 2.6, 6.89, .25, .23, .53)]
    for i, (root, spec) in enumerate(zip(_roots(mesh, underside, webs), specs)):
        start = width[2 * i + 1], arc[2 * i + 1]
        _toe(mesh, root[:1] + root[:0:-1], point, start + spec, i, suffix)
