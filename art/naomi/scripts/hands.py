"""Кисти Naomi. Координаты листа № 7 до перевода в метры."""
from math import cos, pi, sin, sqrt, tanh

from extremities import _digit, _roots, _strip


def _thumb(mesh, opening, hand_point, suffix):
    # У основания сначала вытягиваем перепонку со стороны указательного,
    # затем поворачиваем ось пястной кости к ладони.
    last = opening
    first = len(mesh.p)
    for u, v, s, angle, width, depth, web in [
        (16.35, -2.45, 19.25, .135, 7.4, 5.45, .6),
        (18.25, -3.9, 23.35, .36, 5.92, 4.82, .65),
        (19.84, -5, 26.55, .7, 4.7, 4.2, .4),
        (20.95, -5.7, 28.55, .89, 4.16, 3.84, 0),
    ]:
        row = []
        for i in range(12):
            a = i * pi / 6
            x = sin(a) * width
            saddle = web * max(0, -sin(a)) ** 2
            row.append(mesh.v(hand_point(u + x * sin(angle) + saddle * .4,
                                         v - cos(a) * depth - saddle,
                                         s - x * cos(angle) + saddle)))
        mesh.bridge(last, row)
        last = row
    mesh.tag('Thenar' + suffix, list(range(first, len(mesh.p))))

    def place(t, x, z):
        angle, turn = .925 + .31 * t, .86 * t
        across = x * cos(turn) + z * sin(turn)
        height = z * cos(turn) - x * sin(turn)
        return hand_point(20.95 + t * (10.45 - 2.8 * t) + across * sin(angle),
                          -5.7 - t * (3.8 + 1.55 * t) + height,
                          28.55 + 14.25 * t - across * cos(angle) + height * .29)

    _digit(mesh, last, [
        (.105, 3.94, 3.61, .12), (.23, 3.62, 3.32, .26),
        (.34, 3.45, 3.22, .21), (.425, 3.53, 3.34, .11),
        (.49, 3.69, 3.52, -.29), (.55, 3.53, 3.33, -.01),
        (.61, 3.32, 3.07, .26), (.68, 3.25, 2.91, .42),
        (.76, 3.23, 2.85, .54), (.85, 3.09, 2.69, .44),
        (.93, 2.56, 2.18, .22), (.978, 1.61, 1.26, .07),
    ], place, place(1, 0, 0), 'Thumb' + suffix)


def _finger(mesh, root, point, u, v, s, length, radius, drift, bend, name):
    # Сгиб распределён между суставами. Вдоль фаланг наклон почти
    # постоянный, кольца у сустава плавно поворачиваются вместе с осью.
    def place(t, x, z):
        slope = bend * .18
        drop = slope * t
        for joint, weight in ((.41, .51), (.685, .31)):
            delta = t - joint
            arc = sqrt(delta * delta + .065 ** 2)
            drop += bend * weight * .5 * (delta + arc)
            slope += bend * weight * .5 * (1 + delta / arc)
        # У кончиков поперечное смещение нарастает медленнее.
        reach = drift * (1.48 - .48 * t) * t
        z /= sqrt(1 + slope * slope)
        return point(u + reach + x, v - length * drop + z,
                     s + length * t + slope * z - drift * (1.48 - .96 * t) * x / length)

    # Параметр, полуширина, тыльный радиус и рельеф подушечки.
    # Отрицательная добавка затрагивает только ладонную часть сгиба.
    profile = [
        (.085, 1.01, 1.09, .062), (.18, .976, 1.008, .114),
        (.29, .935, .94, .095), (.36, .971, .978, .036),
        (.41, 1.016, 1.034, -.142), (.46, .982, .964, -.009),
        (.53, .922, .886, .094), (.59, .896, .851, .108),
        (.642, .899, .855, .055), (.685, .93, .906, -.099),
        (.725, .901, .834, .019), (.764, .88, .78, .123),
        (.823, .867, .752, .193), (.886, .83, .709, .205),
        (.943, .726, .59, .143), (.981, .463, .356, .066),
    ]
    sections = [(t, w * radius, d * radius, p * radius) for t, w, d, p in profile]
    _digit(mesh, root, sections, place, place(1, 0, 0), name)


def hand(mesh, ring, side):
    """Открытое запястье из 20 вершин. Локальные оси вдоль костей ладони."""
    suffix = '.L' if side == 1 else '.R'
    first = len(mesh.p)

    def point(u, v, s):
        angle = .403 + .092 * (1 - tanh(s / 7))
        return (side * (141 + cos(angle) * u + .392 * s + .47 * tanh(s / 6)),
                -5 + v, 375 + .92 * s - sin(angle) * u)

    last = ring
    palm = []
    # Слева мизинец, справа указательный. Пястный свод, подушечки
    # гипотенара и тенара заданы разными контурами ладони и тыла кисти.
    for s, left, right, front, back in [
        (3, -10.5, 10.9, [3.1, 5.4, 7, 7.6, 7.7, 8, 7.6, 6, 3.4],
         [2.9, 4.9, 6.25, 7.1, 7.35, 7.1, 6.6, 5.3, 3.2]),
        (7, -10.7, 11.6, [3.4, 6, 7.6, 7.4, 7.2, 8.4, 9.1, 7.7, 3.6],
         [2.5, 4.7, 6, 6.7, 7.1, 6.9, 6.2, 4.9, 3]),
        (13, -10.9, 12.1, [4.1, 6.8, 7.9, 7, 6.65, 8.5, 10.2, 9.6, 5],
         [2, 4.4, 5.8, 6.6, 6.9, 6.8, 6.2, 5.2, 3.6]),
        (19, -11.95, 13.3, [4.3, 7.1, 7.6, 6.6, 5.9, 7.2, 9.6, 9.3, 5],
         [1.9, 4.1, 5.7, 6.5, 6.9, 6.9, 6.25, 5.1, 3.5]),
        (25, -12.45, 14.1, [4.1, 6.6, 6.7, 5.8, 5.2, 5.6, 7.2, 7.5, 5.6],
         [1.9, 3.9, 5.2, 6.5, 6.5, 6.85, 5.8, 5.2, 3.3]),
        (31, -12.65, 15.1, [3.8, 6.3, 6.15, 5.8, 5.4, 5.5, 5.1, 5.65, 3.9],
         [1.9, 4.5, 4.85, 6.2, 5.9, 6.55, 5.25, 5.9, 3.4]),
        (36, -12.7, 16.35, [3.8, 6.25, 5.5, 5.9, 5.25, 5.4, 4.4, 5.35, 3.3],
         [1.85, 4.3, 4.25, 5.85, 5.1, 6.45, 4.8, 5.65, 3.1]),
    ]:
        row = [None] * 20
        curve = max(0, (s - 19) / 12)
        for j, (a, b) in enumerate(zip(front, back)):
            x = left + (right - left) * (.052 + .112 * j)
            h = s + curve * (-2.6, -2.1, -1, .1, .8, 1.1, 1.1, .8, .4)[j]
            for idx, v in [(j - 4, -a), (14 - j, b)]:
                if s in (13, 19) and idx == 4:
                    continue
                row[idx] = mesh.v(point(x, v, h))
        row[15] = mesh.v(point(left, -1, s - 2.7 * curve))
        if s not in (13, 19):
            row[5] = mesh.v(point(right - .28, -1.35, 25.2) if s == 25
                            else point(right, -.9, s + .3 * curve))
        _strip(mesh, last, row, (3, 4, 5) if 7 < s <= 25 else ())
        palm.append(row)
        last = row

    a, b, c, d = palm[1:5]
    # Начало кольца большого пальца на ладонной стороне.
    opening = [c[3], b[3], a[3], a[4], a[5], a[6],
               b[6], c[6], d[6], d[5], d[4], d[3]]
    width = [-12.1, -8.8, -5.5, -1.9, 1.7, 5.46, 9.22, 12.9, 16.58]
    arc = [36.4, 37.6, 39.1, 40.55, 41.6, 42.1, 41.75, 41.25, 40.5]
    back = [1.45, 3.85, 3.3, 4.7, 3.9, 5.2, 3.65, 4.8, 2.35]
    front = [3.65, 5.4, 4.45, 4.95, 3.75, 4.4, 3.5, 4.65, 2.9]
    rim = [None] * 20
    for i, (x, s) in enumerate(zip(width, arc)):
        rim[i - 4] = mesh.v(point(x, -front[i], s))
        rim[14 - i] = mesh.v(point(x, back[i], s - 2.35))
    rim[15] = mesh.v(point(-12.65, -1.15, 35.75))
    rim[5] = mesh.v(point(16.95, -.15, 39.35))
    mesh.bridge(last, rim)
    mesh.tag('Palm' + suffix, list(range(first, len(mesh.p))))
    _thumb(mesh, opening, point, suffix)

    webs = [point(width[i], -.3, arc[i] - .75) for i in (2, 4, 6)]
    # Концы в системе ладони, радиус, глубина основания, разведение и сгиб.
    specs = [('Little', 59.25, 2.97, -1.15, .43, .474),
             ('Ring', 67.85, 3.29, -.32, .16, .387),
             ('Middle', 72.05, 3.46, .39, -.72, .302),
             ('Index', 67.65, 3.37, .06, -.14, .225)]
    for j, (root, spec) in enumerate(zip(_roots(mesh, rim, webs), specs)):
        name, end, radius, v, drift, bend = spec
        u, s = width[2 * j + 1], arc[2 * j + 1]
        _finger(mesh, root, point, u, v, s, end - s, radius, drift, bend, name + suffix)
