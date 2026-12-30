"""Кисти и стопы Naomi. Координаты листа № 7 до перевода в метры."""
from math import cos, pi, sin, sqrt, tanh


def _strip(mesh, a, b, skip=()):
    for k in range(len(a)):
        if k not in skip:
            j = (k + 1) % len(a)
            mesh.face([a[k], a[j], b[j], b[k]])


def _tip(mesh, ring, point):
    mid = mesh.v(point)
    for k in range(1, len(ring), 2):
        mesh.face([mid, ring[k - 1], ring[k], ring[(k + 1) % len(ring)]])


def _nail(mesh, rows):
    """Вложенный контур ложа занимает часть тыльных граней последней фаланги."""
    n = len(rows[0])
    k = n // 2
    border = ([r[k - 1] for r in rows] + [rows[-1][k]]
              + [r[k + 1] for r in reversed(rows)] + [rows[0][k]])
    last = border
    for inset, lift in [(0.09, -0.018), (0.17, 0.032)]:
        outline = []
        for i, idx in enumerate(border):
            j = i if i < len(rows) else 2 * len(rows) - i
            row = rows[max(0, min(len(rows) - 1, j))]
            edge = mesh.p[idx]
            center = mesh.p[rows[len(rows) // 2][k]]
            normal = [b - a for a, b in zip(mesh.p[row[0]], mesh.p[row[k]])]
            norm = sqrt(sum(x * x for x in normal))
            height = lift * norm + (0.12 if i == len(rows) else 0)
            outline.append(mesh.v(tuple(
                a + inset * (b - a) + height * d / norm
                for a, b, d in zip(edge, center, normal))))
        mesh.bridge(outline, last)
        last = outline
    # Средний ряд ложа повторяет изгиб подушечки.
    mids = [last[-1], *(r[k] for r in rows[1:-1]), last[len(rows)]]
    for j in range(1, len(rows)):
        mesh.face([mids[j - 1], mids[j], last[j], last[j - 1]])
        mesh.face([last[-j - 1], last[-j - 2], mids[j], mids[j - 1]])


def _digit(mesh, root, sections, place, tip, name):
    """Срезы со стороны подушечки к ногтю. На кончике сечение уплощается."""
    first = len(mesh.p)
    n = len(root)
    k = n // 2
    rings = [root]
    for j, (t, width, thick, pad) in enumerate(sections):
        row = []
        for i in range(n):
            a = i * 2 * pi / n
            x, z = sin(a), -cos(a)
            if t > 0.66 and z > 0:
                z = z ** 0.72
            row.append(mesh.v(place(t, x * width, z * thick + min(0, z) * pad)))
        # Два столбца на тыльной стороне займёт ложе ногтя.
        cut = len(sections) - 5 < j <= len(sections) - 2
        _strip(mesh, rings[-1], row, (k - 1, k) if cut else ())
        rings.append(row)
    _nail(mesh, rings[-5:-1])
    _tip(mesh, rings[-1], tip)
    mesh.tag(name, list(range(first, len(mesh.p))))


def _roots(mesh, rim, webs):
    """Поперечные рёбра в глубине межпальцевых промежутков общие для соседей."""
    m = len(rim) // 4
    rails = [rim[-m]] + [mesh.v(p) for p in webs] + [rim[m]]
    for i in range(len(rails) - 1):
        k = 2 * i - m + 2
        j = 2 * m - k
        yield [rim[k], rim[k + 1], rails[i + 1], rim[j - 1], rim[j],
               rim[j + 1], rails[i], rim[k - 1]]


def _thumb(mesh, opening, hand_point, suffix):
    # Первая пястная кость развёрнута к ладони. Её край образует седло
    # между основанием указательного пальца и первой фалангой большого.
    last = opening
    first = len(mesh.p)
    for u, v, s, angle, width, depth in [
        (15.7, -2.1, 19, .18, 7.45, 4.85),
        (17.25, -3.5, 23, .415, 5.72, 4.32),
        (18.4, -4.6, 26, .695, 4.25, 3.95),
    ]:
        row = []
        for i in range(12):
            a = i * pi / 6
            x = sin(a) * width
            row.append(mesh.v(hand_point(u + x * sin(angle), v - cos(a) * depth,
                                         s - x * cos(angle))))
        mesh.bridge(last, row)
        last = row
    mesh.tag('Thenar' + suffix, list(range(first, len(mesh.p))))

    def place(t, x, z):
        angle, turn = 0.91 + .28 * t, .68 * t
        across = x * cos(turn) + z * sin(turn)
        return hand_point(18.4 + t * (10.3 - 1.45 * t) + across * sin(angle),
                          -4.6 - 4.9 * t + z * cos(turn) - x * sin(turn),
                          26 + 15.2 * t - across * cos(angle) + z * .21)

    _digit(mesh, last, [
        (.10, 3.81, 3.57, .16), (.20, 3.64, 3.34, .14),
        (.34, 3.21, 3.12, .21), (.43, 3.24, 3.16, .09),
        (.49, 3.33, 3.23, -.10), (.55, 3.24, 3.03, .06),
        (.61, 3.02, 2.85, .21), (.68, 2.97, 2.78, .31),
        (.76, 2.96, 2.76, .36), (.85, 2.85, 2.63, .30),
        (.93, 2.32, 2.04, .17), (.978, 1.40, 1.22, .03),
    ], place, place(1, 0, 0), 'Thumb' + suffix)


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
        (19, -11.1, 12.8, [4.3, 7.1, 7.6, 6.6, 5.9, 7.2, 9.6, 9.3, 5],
         [1.9, 4.1, 5.7, 6.5, 6.9, 6.9, 6.25, 5.1, 3.5]),
        (25, -11.3, 13.4, [4.1, 6.6, 6.7, 5.8, 5.2, 5.6, 7.2, 7.5, 5.6],
         [1.9, 3.9, 5.2, 6.5, 6.5, 6.85, 5.8, 5.2, 3.3]),
        (30, -11.3, 14.3, [3.7, 6, 6.2, 6.1, 5.7, 5.65, 5.35, 5.6, 3.7],
         [1.85, 4.65, 4.8, 6.1, 5.8, 6.55, 5, 5.8, 3.15]),
    ]:
        row = [None] * 20
        curve = max(0, (s - 19) / 11)
        for j, (a, b) in enumerate(zip(front, back)):
            x = left + (right - left) * (.052 + .112 * j)
            h = s + curve * (-2.6, -2.1, -1, .1, .8, 1.1, 1.1, .8, .4)[j]
            for idx, v in [(j - 4, -a), (14 - j, b)]:
                if s in (13, 19) and idx == 4:
                    continue
                row[idx] = mesh.v(point(x, v, h))
        row[15] = mesh.v(point(left, -1, s - 2.7 * curve))
        if s not in (13, 19):
            row[5] = mesh.v(point(right - .4, -1.6, 24.4) if s == 25
                            else point(right, -.9, s + .3 * curve))
        _strip(mesh, last, row, (3, 4, 5) if 7 < s <= 25 else ())
        palm.append(row)
        last = row

    a, b, c, d = palm[1:5]
    # Начало кольца большого пальца на ладонной стороне.
    opening = [c[3], b[3], a[3], a[4], a[5], a[6],
               b[6], c[6], d[6], d[5], d[4], d[3]]
    width = [-10.6, -7.65, -4.7, -1.45, 1.8, 5.2, 8.6, 11.9, 15.2]
    arc = [33, 34, 35.5, 37, 38, 38.3, 38, 37.5, 36.5]
    back = [1.4, 3.6, 3.1, 4.65, 3.6, 5.05, 3.4, 4.55, 2.1]
    front = [3.2, 5.2, 4.3, 4.7, 3.5, 4.1, 3.1, 4.25, 2.6]
    rim = [None] * 20
    for i, (x, s) in enumerate(zip(width, arc)):
        rim[i - 4] = mesh.v(point(x, -front[i], s))
        rim[14 - i] = mesh.v(point(x, back[i], s - 2.35))
    rim[15] = mesh.v(point(-11.25, -1.1, 32))
    rim[5] = mesh.v(point(15.6, -.1, 35))
    mesh.bridge(last, rim)
    mesh.tag('Palm' + suffix, list(range(first, len(mesh.p))))
    _thumb(mesh, opening, point, suffix)

    webs = [point(width[i], -.3, arc[i] - .75) for i in (2, 4, 6)]
    specs = [('Little', -10.7, 58.8, 2.62, -1.2, 5.7),
             ('Ring', -3.1, 68.2, 2.93, -.35, 4.6),
             ('Middle', 3.9, 72.25, 3.1, .38, 3.85),
             ('Index', 14.1, 66.9, 3.01, .15, 3.3)]
    for j, (root, spec) in enumerate(zip(_roots(mesh, rim, webs), specs)):
        name, u1, s1, radius, v0, curl = spec
        u0, s0 = width[2 * j + 1], arc[2 * j + 1]
        length = s1 - s0

        def place(t, x, z):
            dx = (u1 - u0) / length
            dz = -2 * curl * t / length
            return point(u0 + (u1 - u0) * t + x, v0 - curl * t * t + z,
                         s0 + length * t - dx * x - dz * z)

        profile = [
            (.079, 1.015, 1.095, .082), (.17, .977, 1.014, .108),
            (.30, .931, .955, .081), (.365, .96, .976, .044),
            (.408, .995, 1.01, -.04), (.449, .974, .945, .032),
            (.54, .894, .88, .079), (.63, .854, .829, .062),
            (.681, .882, .87, -.03), (.72, .866, .81, .03),
            (.764, .833, .773, .103), (.819, .826, .743, .16),
            (.888, .786, .694, .171), (.943, .677, .573, .113),
            (.982, .43, .34, .06),
        ]
        _digit(mesh, root, [(t, w * radius, d * radius, p * radius)
                            for t, w, d, p in profile], place,
               place(1, 0, 0), name + suffix)


def foot(mesh, ring, side):
    """Переход голени в пятку. Из проёма на подъёме выходит плюсна."""
    suffix = '.L' if side == 1 else '.R'
    first = len(mesh.p)

    def point(x, y, h):
        return side * x, y, h

    last = ring
    heel = []
    for h, w, y, front, back, inner, outer in [
        (714, 11.7, 25.5, 14.6, 13.2, .25, 0),
        (720, 11.9, 25.8, 15.3, 12.4, .86, .24),
        (725, 12.1, 26, 16.1, 11.7, 1.77, .77),
        (730, 12.5, 26, 17.6, 11.45, 1.12, 1.8),
        (736, 12.6, 26, 19.9, 11.8, .3, 1.52),
        (745, 12.45, 26, 21, 13.4, 0, .18),
        (754, 12.92, 26, 21, 17.05, 0, 0),
        (762, 13.3, 26, 21, 18.95, 0, 0),
        (767, 11.2, 26, 18, 16.6, 0, 0),
        (769.45, 8.75, 27, 13.7, 12.9, 0, 0),
        (770, 5.85, 27.5, 9.4, 9.9, 0, 0),
        (770, 3.2, 27.7, 5, 5.65, 0, 0),
    ]:
        row = []
        for i in range(24):
            if 736 < h < 767 and (i < 4 or i > 20):
                row.append(None)
                continue
            a = pi * i / 12
            u, v = sin(a), -cos(a)
            bone = (inner if u < 0 else outer) * abs(u) ** 9
            achilles = .24 * max(0, 1 - abs(h - 734) / 23) * max(0, v) ** 2
            x = 33 + u * (w * (1 - achilles) + bone)
            z = h - (1.25 * (1 - u) if h == 767 and v < 0 else 0) * v ** 2
            row.append(mesh.v(point(x, y + v * (front if v < 0 else back), z)))
        _strip(mesh, last, row, (20, 21, 22, 23, 0, 1, 2, 3)
               if 736 < h <= 767 else ())
        heel.append(row)
        last = row
    _tip(mesh, last, point(33, 27.7, 770))
    a, b, c, d, e = heel[4:9]
    last = (a[:5] + [b[4], c[4], d[4]] + e[4::-1] + e[20:][::-1]
            + [d[20], c[20], b[20]] + a[20:])
    # Верх ступни круче у первого луча, наружный край опирается на пол.
    for y, x, w, h, floor, arch, flare in [
        (1.2, 33.8, 12.95, 741.2, 767.3, 4.7, 6.6),
        (-5.6, 34.7, 14.5, 746.5, 768.2, 5.2, 5.4),
        (-12.6, 35.8, 16.3, 750.75, 769.45, 3.35, 4.05),
        (-18.2, 36.5, 17.72, 753.3, 770, 1.42, 3.65),
        (-23.3, 36.85, 18.45, 755.4, 770, .42, 3.85),
    ]:
        row = [None] * 24
        for i in range(-5, 6):
            f = i / 5
            u = .923 * f
            d = y + flare * (f * f + max(0, -y / 25) * (f - .4))
            high = h + (3.8 * f * f + 2.45 * f) + .95 * f ** 6
            low = floor - arch * (.5 - .73 * f) - 2.48 * f ** 6
            row[i] = mesh.v(point(x + w * u, d, high))
            row[12 - i] = mesh.v(point(x + w * u, d, min(770, low)))
        for sign in (-1, 1):
            j = sign * 5
            p, q = mesh.p[row[j]], mesh.p[row[12 - j]]
            row[6 * sign] = mesh.v(point(x + sign * w, p[1] + .65, (p[2] + q[2]) / 2))
        mesh.bridge(last, row)
        last = row

    width = [19.5, 24.3, 29.1, 32.55, 36, 39.25, 42.5, 45.55, 48.6, 51.4, 54.2]
    arc = [-28, -29.9, -30.3, -30, -29.1, -28.2, -27.2, -26.1, -24.5, -23, -21.3]
    top = [759, 756.15, 757.6, 757.45, 758.6, 758.6, 760, 759.8, 761, 760.95, 762.7]
    sole = [766.7, 769.3, 768.3, 769.45, 768.7, 769.5, 768.6, 769.4, 768.5, 769.3, 767.55]
    rim = [None] * 24
    for i, x in enumerate(width):
        rim[i - 5] = mesh.v(point(x, arc[i], top[i]))
        rim[17 - i] = mesh.v(point(x, arc[i] - 1, sole[i]))
    rim[18] = mesh.v(point(18.6, -28.5, 763.25))
    rim[6] = mesh.v(point(55.1, -21.7, 765.25))
    mesh.bridge(last, rim)
    mesh.tag('Foot' + suffix, list(range(first, len(mesh.p))))

    webs = [point(width[i], arc[i] - .35, (top[i] + sole[i]) / 2) for i in (2, 4, 6, 8)]
    underside = [rim[12 - i] for i in range(24)]
    specs = [(25.35, -46, 4.75, 5.62), (33.8, -45.35, 3.25, 4.91),
             (40.62, -43.4, 3.02, 4.53), (46.95, -40.4, 2.84, 4.27),
             (52.78, -36.5, 2.53, 3.74)]
    for i, (root, spec) in enumerate(zip(_roots(mesh, underside, webs), specs)):
        x1, y1, radius, height = spec
        x0, y0 = width[2 * i + 1], arc[2 * i + 1]
        tilt = (arc[2 * i + 2] - arc[2 * i]) / (width[2 * i + 2] - width[2 * i])

        def place(t, x, z):
            h = 769.95 - height + (.16 if i else 0) * sin(t * pi) + .27 * t
            y = y0 + (y1 - y0) * t + (.095 * z - tilt * x) * max(0, 1 - t / .55)
            return point(x0 + (x1 - x0) * t - x, y, min(770, h - z))

        profile = [
            (.155, 1.015, 1.055, -.095), (.265, .943, 1.02, -.12),
            (.355, .948, 1.068, -.21), (.427, .982, 1.11, -.21),
            (.495, .963, 1.019, -.14), (.565, .913, .942, -.06),
            (.642, .982, .886, .07), (.751, 1.01, .866, .146),
            (.841, .975, .826, .15), (.928, .825, .686, .11),
            (.977, .545, .43, .03),
        ]
        sections = [(t, w * radius, d * height, p * height) for t, w, d, p in profile]
        _digit(mesh, root[:1] + root[:0:-1], sections, place, place(1, 0, 0),
               'Toe' + str(i + 1) + suffix)
