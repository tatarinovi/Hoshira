"""Взгляд Наоми. Направляющие в пикселях анфаса, глубина в мм."""
from bisect import bisect_right
from math import cos, pi, sin, sqrt


def mix(a, b, t):
    t = max(0, min(t, 1))
    return tuple(x+(y-x)*t for x, y in zip(a, b))


def curve(points, x):
    """Кубическая интерполяция нескольких границ по общей абсциссе."""
    i = min(len(points)-2, max(0, bisect_right(points, (x, 999))-1))
    a,b,c,d = [points[max(0,min(len(points)-1,j))] for j in range(i-1,i+3)]
    span = c[0]-b[0]
    t = max(0,min(1,(x-b[0])/span))
    return tuple(q+(r-q)*t*t*(3-2*t)+span*t*(1-t)*(
        (1-t)*(r-p)/(c[0]-a[0])-t*(s-q)/(d[0]-b[0]))
        for p,q,r,s in zip(a[1:],b[1:],c[1:],d[1:]))


# Край белка. Крайний наружный угол прикрыт ресницами.
OPEN = [(256.5,313.9,313.9),(261,309.6,319.5),(267,305,323.2),
        (274,302.2,324.8),(283,301,324.7),(290,301.3,324.2),
        (294,302.1,323.6),(299,303.4,320.1),(303,305,315.6),
        (305.5,306.2,311.5),(306,307,307)]
# Отдельные верхняя и нижняя границы каждого мазка.
BROW = [(251.5,278.3,278.3),(258,273.3,276.5),(266,270.7,275),
        (277,269.6,274.1),(286,269.9,274.2),(296,271.8,275.1),
        (305,274.9,276.9),(312.3,279.8,279.8)]
FOLD = [(256.7,302.7,302.7),(260,297.3,299.4),(267,292.3,294.1),
        (279,289.3,290.9),(289,289.7,290.9),(297,291.6,292.6),
        (305,296,296)]
LINER = [(255,315.5,315.5),(260,308.5,311.7),(268,300.2,305.9),
         (276,296.3,302.4),(284,294.9,301.6),(292,295.4,302.4),
         (299,297.9,304.1),(304,300.5,306.7),(309,302.9,308.5),
         (314.6,304.4,304.4)]
WING = [(298.6,320.9,320.9),(302.5,314.1,316.6),(304.7,305.4,314),
        (306,304.4,312.6),(310.5,305.4,308.4),(314.6,304.4,304.4)]
LASHES = [
    [(255.3,309,309),(260,304.2,306.5),(266,300.3,302.2),(271,300,300)],
    [(286,296.3,296.3),(289.3,294.8,297.2),(291.3,293.1,295.6),(293.5,290.6,290.6)],
    [(298,298.9,298.9),(300.6,297.4,300.1),(303.8,297.2,298.5),(307,295.6,295.6)]]
LOWER = [
    [(266.1,324,324),(274,324.1,325),(284,324,325.3),
     (291,323.7,325),(293.4,324.5,324.5)],
    [(294,323.9,323.9),(297,321.6,322.2),(300.5,318.1,319.3),(303,315.5,315.5)],
    [(292,324,324),(293.1,324,324.9),(294.7,326.2,326.2)]]


def eye(mesh, surface, sign):
    # Геометрия зеркальна по горизонтали с поправкой на более низкий правый глаз.
    label = '.L' if sign == 1 else '.R'
    dx,dy = (0,0) if sign == 1 else (1.55,2.25)

    def point(u,v):
        return sign*(u-232+dx)/1.2, (314-v-dy)/1.2

    def globe(x,z):
        # Наклонная пологая поверхность глаза с плавным переходом к уголкам.
        d = abs(x)-40
        y = -64.7+.355*d+.008*d*d+.00195*max(0,d-7)**3+.004*(z-1)**2
        face = surface(x,z)-.53
        front = (y+face-sqrt((y-face)**2+.64))*.5
        # Сводим бортик к коже у виска, особенно под наружным уголком.
        t = min(1,max(0,(d-5)/15))
        return front + t*t*(3-2*t)*(face-front)

    def band(name, columns, rows, depth, color, kind='Eye'):
        """Пояс между двумя линиями. На концах сходится в одну вершину."""
        verts, colors, faces = [], [], []
        for i,(u,a,b) in enumerate(columns):
            assert b >= a, (name,u,a,b)
            strip = []
            for j in range(rows+1):
                if j and b-a < .0001:
                    strip.append(strip[0])
                    continue
                f = j/rows
                v = a+(b-a)*f
                x,z = point(u,v)
                y = depth(x,z,f)
                strip.append(len(verts))
                verts.append((x,y,z))
                colors.append(color(u,v,f))
            if i:
                for j in range(rows):
                    quad = (prev[j],strip[j],strip[j+1],prev[j+1])
                    face = tuple(dict.fromkeys(quad))
                    faces.append(face[::-1] if sign>0 else face)
            prev = strip
        xs,_,zs = zip(*verts)
        left,low = min(xs),min(zs)
        width,height = max(xs)-left,max(zs)-low
        uv = [((x-left)/width,(z-low)/height) for x,y,z in verts]
        mesh('Eye.'+name+label,verts,faces,colors,uv,kind)

    def columns(points, n):
        for i in range(n+1):
            u = points[0][0]+(points[-1][0]-points[0][0])*i/n
            yield u,*curve(points,u)

    def white(u,v,f):
        shadow = .385-.00016*(u-281)**2
        return mix((198,155,167),(255,235,238),(f-shadow)*6+.48)

    aperture = list(columns(OPEN,90))
    band('Sclera',aperture,32,lambda x,z,f: globe(x,z),white)

    def oval(cx,cy,rx,ry,n,clip=False):
        for i in range(n+1):
            t = pi*i/n
            u,h = cx-rx*cos(t),ry*sin(t)
            a,b = cy-h,cy+h
            if clip:
                top,bottom = curve(OPEN,u)
                a,b = max(a,top-.25),min(b,bottom+.12)
            yield u,a,b

    # Обрезка по векам сохраняет характерный почти горизонтальный низ радужки.
    cx,cy,rx,ry = 279.35,310.85,14.45,16.45

    def violet(u,v,f):
        a,b = (u-cx)/rx,(v-cy)/ry
        r = sqrt(a*a+b*b)
        base = mix((47,24,55),(141,81,158),(b+.53)*1.2)
        base = mix(base,(194,125,198),(b-.385+.23*sign*a-.20*a*a)*8+.42)
        rim = mix((33,12,43),(80,47,85),b+.18)
        return mix(base,rim,(r-.835-.036*b)*13)

    band('Iris',oval(cx,cy,rx,ry,96,True),64,
         lambda x,z,f: globe(x,z)-.11,violet)
    band('Pupil',oval(cx-.58,310.55,3.88,6.36,36),14,
         lambda x,z,f: globe(x,z)-.18,
         lambda u,v,f: mix((39,16,54),(64,29,82),f))
    # Единственный блик в обоих глазах слева от зрачка.
    band('Glint',oval(cx-6.48*sign,306.8,1.67,1.91,24),10,
         lambda x,z,f: globe(x,z)-.24,
         lambda u,v,f: mix((255,251,255),(231,203,247),f))

    def lid(x,z,f):
        return (1-f)*(globe(x,z)-.26)+f*(surface(x,z)+.45)-.36*sin(pi*f)
    band('LowerLid',[(u,b,b+min(1.65,(b-a)*.25)) for u,a,b in aperture],6,lid,
         lambda u,v,f: mix((240,160,145),(255,201,177),f),'Skin')
    band('UpperLid',[(u,a-min(5.3,(b-a)*.42),a) for u,a,b in aperture],8,
         lambda x,z,f: lid(x,z,1-f),
         lambda u,v,f: mix((255,206,183),(206,130,118),f),'Skin')

    def stroke(name, guide, depth, pigment, n=48):
        band(name,columns(guide,n),6,depth,pigment)

    stroke('Brow',BROW,lambda x,z,f: surface(x,z)-.38-.25*sin(pi*f),
           lambda u,v,f: mix((54,31,54),(101,68,91),sin(pi*f)))
    stroke('Crease',FOLD,lambda x,z,f: surface(x,z)-.28,
           lambda u,v,f: mix((241,158,128),(169,83,69),sin(pi*f)))
    stroke('Liner',LINER,lambda x,z,f: globe(x,z)-.73-.4*sin(pi*f),
           lambda u,v,f: mix((30,13,24),(59,33,38),sin(pi*f)),84)
    stroke('Wing',WING,lambda x,z,f: globe(x,z)-.67,
           lambda u,v,f: (40,20,26))
    for i,guide in enumerate(LASHES):
        stroke('Lash'+str(i+1),guide,lambda x,z,f: globe(x,z)-.61,
               lambda u,v,f: (43,19,25),24)
    for i,guide in enumerate(LOWER):
        stroke('Kohl'+str(i+1),guide,lambda x,z,f: globe(x,z)-.46,
               lambda u,v,f: mix((117,63,67),(72,37,45),sin(pi*f)),32)


def build(mesh,surface):
    for sign in (1,-1):
        eye(mesh,surface,sign)
