"""Tailored haori shell with lined bell sleeves and raised thread work."""
from math import asin
from studio import (V, Surface, clamp, cos, curve, pi, shade, side,
                    sin, smooth, srgb, TAU)
from figure import trunk, arm_weight

# height, outer half width, front and back depth, lapel opening, trim width
CUT = curve([(185, 33, 28, -42, 23, 6),
             (190, 50, 43, -50, 30, 10),
             (197, 68, 55, -53, 37, 16),
             (209, 86, 62, -57, 41, 18),
             (233, 95, 77, -61, 46, 19),
             (268, 94, 95, -63, 49, 20),
             (300, 90, 90, -65, 45, 20),
             (338, 92, 83, -68, 41, 20),
             (366, 96, 90, -71, 42, 20),
             (400, 107, 94, -80, 41, 21),
             (448, 115, 99, -90, 42, 22),
             (500, 122, 103, -93, 44, 22),
             (554, 127, 110, -95, 47, 23),
             (560, 127, 110, -95, 47, 23)],2)


def section(z):
    for a,b in zip(CUT,CUT[1:]):
        if z <= b[0]:
            t = clamp((z-a[0])/(b[0]-a[0]))
            return tuple(x+(y-x)*t for x,y in zip(a,b))
    return CUT[-1]


def fabric(a, row, inner=0):
    z,w,f,b,x,_ = row
    ripple = (1.35*cos(9*a+z*.004) + .74*sin(13*a)) * smooth(243,535,z) - inner
    radius = w+ripple
    # Straight opening with a tiny return towards the centre near the lapel.
    depth = (f+b)*.5 + ((f-b)*.5+ripple)*cos(a)
    y = z + smooth(475,560,z)*(3.6-3.6*cos(a)) + (1-smooth(185,208,z))*4*(1-cos(a))
    return V((radius*sin(a),depth,y))


def coat_weights(x,f,h):
    if h<361:
        return trunk(x,f,h)
    k = smooth(361,526,h)
    lr = smooth(-56,56,x)
    return {"Pelvis":1-k, "Hem.L":k*lr, "Hem.R":k*(1-lr)}


def jacket():
    mesh = Surface("Haori • open panels", "07 Haori", coat_weights)
    surfaces = []
    for inner in (0,2.25):
        rows=[]
        for row in CUT:
            h,w,f,b,x,border = row
            inner_angle = asin(x/w)
            start = asin(min(.97,(x+border)/w))
            angles = [inner_angle,inner_angle+.06*(start-inner_angle),(inner_angle+start)*.5,
                      start-.05*(start-inner_angle)]
            angles += [start+(pi-start)*j/21 for j in range(22)]
            angles += [TAU-a for a in reversed(angles[:-1])]
            ring = []
            for a in angles:
                p = fabric(a,row,inner)
                k = .80+.16*cos(4*a+.004*h)+.13*cos(a*10+.008*h)
                ring.append(mesh.point(p, color=shade(srgb("452940"),k)))
            rows.append(ring)
        surfaces.append(rows)
        def dye(i):
            def choose(j):
                if inner:
                    return "Lining"
                if j<4 or j>=len(rows[0])-5 or i<2:
                    return "Silk"
                return "Velvet"
            return choose
        mesh.grid(rows,dye,False,False)
    for i in (0,-1):
        mesh.bridge(surfaces[0][i],surfaces[1][i],"Silk" if i==0 else "Plum ink",False)
        mesh.bridge([r[i] for r in surfaces[0]], [r[i] for r in surfaces[1]],"Silk",False)
    mesh.finish()


def sleeve(s):
    mesh = Surface("Haori • bell sleeve"+side[s],"07 Haori",
                   lambda x,f,h:arm_weight(s,min(419,h)))
    keys = [(203,69,0,9,14),(210,74,0,19,31),(226,80,-1,25,44),
            (262,90,-3,30,49),(314,108,-4,33,51),
            (365,124,-5,39,54),(406,137,-6,45,58),
            (454,143,-7,50,61),(459,144,-7,50,62),(466,144,-7,50,62),
            (473,144,-7,50,62),(480,144,-7,50,62),(501,145,-7,51,63)]
    seams = {7,9}
    shells=[]
    for liner in (0,2):
        rows=[]
        for h,x,f,w,d in curve(keys,2):
            line = []
            for j in range(32):
                a = TAU*j/32
                wave = smooth(240,480,h)
                drape = (cos(5*a-.013*h)+.55*cos(3*a))*wave*1.9 - liner
                u = sin(a)
                v = cos(a)
                point = (s*(x+(w+drape)*u), f + (d+drape)*v,
                         h+wave*(-32*u-32*v-11))
                value = (.94+.13*cos(a*6-.009*h)-.27*max(-u,0)+.11*cos(3*a))
                line.append(mesh.point(point,color=shade(srgb("42263f"),value)))
            rows.append(line)
        shells.append(rows)
        def dye(i):
            if liner:
                return "Lining"
            return "Silk" if i//2 in seams else "Velvet"
        mesh.grid(rows,dye,True,False)
    mesh.bridge(shells[0][-1],shells[1][-1],"Plum ink")
    mesh.face(shells[0][0],"Aubergine")
    mesh.face(shells[1][0],"Lining")
    mesh.finish()


def embroidery():
    # Lay the motif on the moving shell in material coordinates, including
    # the slight flare at the bottom. The same rig weights follow the hem.
    mesh = Surface("Moon and susuki", "07 Haori", coat_weights)
    def panel(x,z,front=False):
        row = section(z)
        a = asin(min(.995, max(-.995, x/row[1])))
        return fabric(a if front else pi-a,row,-.82)
    rows=[]
    for j in range(27):
        a = j/26
        t = (pi*.31+pi*1.5*a)
        p = V((31*cos(t),31*sin(t)))
        q = V((9+24*cos(t+.48*(a-.5)), -6+24*sin(t+.48*(a-.5))))
        # Taper the ends so the two circular arcs meet in a sharp point.
        q = p.lerp(q,sin(pi*a)**.55)
        rows.append([mesh.point(panel(-30-v.x,285+v.y)) for v in (p,q)])
    mesh.grid(rows,"Moonlight",False,False)
    def blade(p0,p1,p2,w,front=False):
        strips=[]
        for k in range(12):
            t = k/11
            a,b,c=V(p0),V(p1),V(p2)
            p = a*(1-t)**2 + b*2*(1-t)*t + c*t*t
            direction = ((b-a)*(1-t)+(c-b)*t).normalized()
            n = V((-direction.y,direction.x))
            width = w*(.04+sin(pi*(t*.94+.06))**.78)
            strips.append([mesh.point(panel(*(p+n*width*k), front=front)) for k in (-1,1)])
        mesh.grid(strips,"Moonlight",False,False)
    for a,b,c,front in [
        ((77,553),(36,412),(-11,381),False),
        ((49,551),(8,458),(-29,440),False),
        ((115,550),(111,468),(65,440),False),
        ((73,558),(56,477),(78,451),True),
        ((80,555),(78,511),(92,500),True)]:
        blade(a,b,c,1.45,front)
        d = 1 if front else -1
        length = 28 if front else 56
        for j in range(11):
            q = j/10
            x = c[0]+d*q*length*.62
            z = c[1]-length*(.98*q-.36*q*q)
            blade((x,z),(x+d*length*.33,z-length*(.34-.019*j)),
                  (x+d*length*(.72-.033*j),z-length*(.33-.026*j)),(.43 if j%2 else .82),front)
    for a,b,c in [((74,557),(95,493),(117,511)),((72,556),(86,466),(109,474)),
                  ((64,430),(74,403),(89,401)),((83,558),(98,510),(115,516))]:
        blade(a,b,c,1.,True)
    for a,b,c in [((23,554),(-6,499),(-78,463)),((63,542),(79,480),(36,416)),
                  ((78,552),(88,512),(117,495)),((56,554),(-11,463),(-87,495))]:
        blade(a,b,c,1.75)
    mesh.finish(False)


def haori():
    jacket()
    for s in side:
        sleeve(s)
    embroidery()
