"""Локальная правка рельефа и рисунка ушей на сетке первого прохода."""
import bpy
from anatomy import blend, ga
from studio import PAINT, lin

# Существующие ряды от тыльной стороны через завиток в чашу раковины.
RING = 84
TINT = ('cd826b', 'df9379', 'eda184', 'ffbfa0', 'ffc6a8',
        'ffd0b6', 'ffd4bc', 'ffcfb4', 'f4ac8a', '773027',
        'ee9979', 'ffc1a0', 'ffc6a7', 'f4a17d', '772f20',
        'ef9e7f', 'e58c70')


def relief(a, z, depth, j):
    # Координаты в мм, вдоль уха и по нормали к плоскости раковины.
    lobe = ga((z+38)/10)
    tragus = ga((a+10)/4.0)*ga((z+21)/4.5)
    fork = ga((z+8-.34*a)/3.7)*ga((a+2)/7)
    hollow = ga((a-4)/4)*ga((z+3)/4)
    if j >= 5:
        d = (2.45, 3.25, 2.8, 2.1, 1.78, 1.64, 1.94,
             2.25, 1.45, .92, .45, .34)[j-5]
        depth = d*(1-.84*lobe) + 1.4*lobe + 3.85*tragus + 1.7*fork - 1.1*hollow
        if j >= 15:
            depth = d + (tragus if j == 15 else 0)
    tint = bytes.fromhex(TINT[j])
    if j >= 7:
        tint = blend(tint, (199, 111, 86), hollow)
        tint = blend(tint, (255, 204, 173), fork*.83 + tragus*(1 if j < 14 else .2))
        tint = blend(tint, (255, 198, 168), lobe*1.68)
        if j == 9:
            tint = blend(tint, (244, 165, 132), ga((z+20)/12))
        if j == 14:
            tint = blend(tint, (255, 178, 143), .56*ga((z+23)/5)*ga((a-1)/6))
    return depth, tint


def apply():
    for side, sign in [('L', 1), ('R', -1)]:
        data = bpy.data.objects['Ear.Helix.'+side].data
        assert len(data.vertices) == RING*len(TINT)
        pigment = data.color_attributes[PAINT].data
        points = [v.co.copy() for v in data.vertices]
        for v in data.vertices:
            j = v.index//RING
            # Подтягиваем края штриха к тёмному ряду.
            p = points[v.index]
            if j in (8, 10, 13, 15):
                step = RING if j in (8, 13) else -RING
                p = p.lerp(points[v.index+step], .34*ga((p.z*1000+5)/17))
            elif j == 16:
                p = p.lerp(points[v.index-RING], .3)
            x, y, z = p*1000
            x = sign*x-77.6-.02*z
            y = y-18.5-.06*z
            a = (.67*x+.74*y)/(.67**2+.74**2)
            depth = (.74*x-.67*y)/(.67**2+.74**2)
            # Углубление расширяется под ножкой завитка и сужается к мочке.
            weight = ga((j-14)/3.1)
            a += weight*(.9*ga((a-2)/5) - 1.6*ga((a+7)/4)*ga((z+21)/9))
            z += weight*(1.55*ga((z+12)/4) - 2.1*ga((z+26)/5))
            depth, tint = relief(a, z, depth, j)
            # Мочка уходит к щеке, верхняя дуга слегка отведена назад.
            a *= .925
            z = -16 + .914*(z+16)
            x = 77.2+.615*a+.79*depth+.066*z
            y = 18.8+.79*a-.615*depth+.078*z
            v.co = (sign*x*.001, y*.001, z*.001)
            pigment[v.index].color = (*lin(tint), 1)
        data.update()
