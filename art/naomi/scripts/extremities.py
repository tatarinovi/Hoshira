"""Кисти и стопы Naomi. Координаты листа № 7 до перевода в метры."""
from math import cos, pi, sin, sqrt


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
