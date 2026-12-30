"""Плечевой пояс и руки. Единицы построения — координаты листа 7."""
from math import exp, cos, sin, pi, sqrt, tau
import numpy as np


def bell(v):
    return exp(-v*v)


def shoulder(B, sample):
    # Ворот основания оставляет ключицы и верх трапеций из портрета 06.
    # После одного разбиения 96 рёбер дадут точную границу из 192.
    top=[B.v(p) for p in sample(21440,96)]
    ring=[B.v(p) for p in sample(21824,48)]
    for i in range(24):
        a,b,c,d,e=(top[(i*4+k)%96] for k in range(5))
        f,g,h=(ring[(i*2+k)%48] for k in range(3))
        B.face([a,b,g,f])
        B.face([b,c,d,g])
        B.face([d,e,h,g])
    # Первый ряд оката находится на верхней дуге дельтовидной мышцы.
    roots=[[B.v(p) for p in sample(22208,48)]]
    B.bridge(ring, roots[0])
    B.tag('Clavicle',top+ring+roots[0])
    return top,roots


def trunk(B,roots):
    # h, полуширина, передняя и задняя проекция грудной клетки,
    # дополнительный объём передней дуги на рёбрах, край подмышки.
    sections=[
        (199,54,20.7,36.8, .0, 48,-13,30),
        (204,51,23.3,38, .0, 45,-16,33),
        (211,49,26.5,39.4,.6, 43,-16.8,34),
        (219,47,29,40.2,2.6, 42,-15.5,33.5),
        (227,46,30.6,40,8, 41,-13,30),
        (233,46.4,31.8,39.7,13,40,-9,25),
        (238,47,32.7,39,17.5),
        (243,47.6,33.5,38,21.3),
        (248,47.8,34,37,23),
        (253,47.2,34.4,36.5,23.2),
        (258,46.3,34.2,36,21.5),
        (263,45,33.2,35.7,18.1),
        (267,43.5,32.5,35.5,13.3),
        (270,42.1,32,35,8.1),
        (273,40.7,31.7,35,3.7),
        (277,39.4,31.4,35,1.8),
        (283,38.2,31,35,1.1),
        (290,36.9,30.6,35.4,.65),
        (296,36.2,30.2,35.8,.23),
        (300,36,30,36,0)]
    seam={}
    for k,(h,width,front,back,proj,*socket) in enumerate(sections):
        ring=[]
        for i in range(48):
            side=1 if i<=24 else -1
            j=i if side==1 else 48-i
            if k<5 and 9<j<15:
                ring.append(None)
                continue
            a=tau*j/48
            sn,cs=sin(a),cos(a)
            x=width*sn
            y=(back-front)/2-(back+front)*.5*cs
            z=h
            if j<12:
                # Две плавные выпуклости с общей грудиной и боковым переходом.
                spread=15.8+1.6*bell((h-247)/16)
                bulge=exp(-abs((x-23.7)/spread)**2.22)
                y-=proj*bulge*min(1,cs*3.5)
                x+=(2.0*bell((h-249)/17)+.9*bell((h-228)/16))*bell((j-8)/2.4)
                y-=1.5*bell((h-224)/17)*bell((j-6)/3)
                y+=1.6*bell((h-225)/24)*bell(x/4.6)
            elif j>=13:
                # Лопатки и паравертебральная борозда.
                y+=4.1*bell((x-25)/14)*bell((h-220)/23)
                y+=1.8*bell((x-15)/12)*bell((h-243)/28)
                y-=2.8*bell(x/5.6)*min(1,(300-h)/14)*min(1,(h-196)/18)
            if socket:
                xx,fy,by=socket
                if j<=9 or j>=15:
                    w=max(0,1-(min(abs(j-9),abs(j-15))/4))**2
                    y+=w*((fy if j<=9 else by)-y)
                    x+=w*(xx-x)
                else:
                    t=(j-9)/6
                    x=xx+6.4*sin(pi*t)
                    y=fy+(by-fy)*t
                    z=h-1.7*sin(pi*t)
            if j==0 or j==24:
                x=0.
            ring.append(B.v((side*x,y,z)))
        old=roots[-1]
        for i in range(48):
            q=(old[i-1],old[i],ring[i],ring[i-1])
            if None not in q:
                B.face(q)
        roots.append(ring)
        if h in (211,227,243,253,267,273,283,300):
            B.tag('Thorax.%03d'%h,[i for i in ring if i is not None])
    B.tag('Waist',ring)
    return ring


def downsample(B,old,ring,side):
    """24 → 20, полюса на прямом участке в стороне от сгиба локтя."""
    for start in (0,6,12,18):
        k=start//6*5
        a,b,c,d,e,f,g=[old[(start+j)%24] for j in range(7)]
        p,q,r,s,t,u=[ring[(k+j)%20] for j in range(6)]
        for face in ((a,b,q,p),(b,c,r,q),(c,d,r),(d,e,s,r),(e,f,t,s),(f,g,u,t)):
            B.face(face)


def arm(B,roots,side):
    label='.L' if side>0 else '.R'
    def pt(r,i):
        return roots[r][side*i%48]
    ring=([pt(r,9) for r in (3,2,1)]+[pt(0,j) for j in range(9,15)]
          +[pt(r,15) for r in range(6)]+[pt(6,j) for j in range(15,9,-1)]
          +[pt(6,9),pt(5,9),pt(4,9)])
    B.tag('Axilla'+label,ring)
    # Каркас дельты. Сечения сначала почти вертикальны, к низу
    # разворачиваются перпендикулярно плечевой кости.
    for k,(fx,fy,by,fh,xx,xh,ix,ih) in enumerate([
        (48,-18,35.5,212,59.2,198,47.3,235.3),
        (52.8,-17.2,35.5,215,63.8,202,47.6,238.2),
        (57.2,-15.4,34,220,68.4,208.5,48.7,242.6),
        (61.2,-13.9,32,226,71.8,216,50.1,246.4),
        (65.3,-12.7,30.5,234,75.7,226,52.6,251.4),
        (69.2,-11.5,29.4,242,80.4,235.3,55,256),
        (73.3,-10.6,28.7,250,86,243.2,59.4,258.8),
        (78.6,-10.3,28,260,92.8,252.5,64.5,268.1)]):
        nxt=[]
        for i in range(24):
            a=tau*i/24
            sn,cs=sin(a),cos(a)
            # При подмышке контур чуть вогнут на внутренней стороне.
            x=fx+(xx-fx if sn>0 else fx-ix)*sn
            h=fh+(xh-fh if sn>0 else fh-ih)*sn
            if sn<0 and k<5:
                h+=1.25*cs*cs*abs(sn)
            y=(fy+by)/2-(by-fy)/2*cs
            if sn>0 and k<=3:
                x+=1.3*sn*cs*cs
            nxt.append(B.v((side*x,y,h)))
        B.bridge(ring,nxt)
        ring=nxt
        if k in (1,3,5,7):
            B.tag('Deltoid.%02d'%k+label,ring)
    # Ряд локтя, гребень локтевой кости, сгибатели предплечья и запястье.
    for k,(h,cx,cy,rad,depth,dx) in enumerate([
        (270,84.2,8.9,15.2,18,.49),(278,88.7,9.7,14.6,16.9,.5),
        (283,91.4,10,14.15,16.1,.50),(287,93.5,10.2,14.05,15.8,.51),
        (291,95.8,10.0,14.65,16.3,.515),(295,98.2,9.4,15.3,16.7,.515),
        (300,101.6,8.2,15.85,17.4,.53),(307,106.2,6.7,16.3,17.7,.54),
        (316,112,4.8,16.1,17.1,.54),(326,118.2,2.8,15.15,15.7,.51),
        (338,125,.1,13.6,13.65,.495),(349,130.4,-2,12,11.9,.47),
        (360,135.2,-3.7,10.8,10.3,.46),(366,137.6,-4.3,10.5,9.4,.46),
        (370,139.1,-4.65,10.9,8.85,.47),(373,140.2,-4.9,10.65,8.32,.475),
        (375,141,-5,10.8,8.1,.475)]):
        nxt=[]
        for i in range(20):
            a=i*tau/20
            sn,cs=sin(a),cos(a)
            tip=bell((h-288)/5.1)
            x=cx+rad*(sqrt(1-dx*dx) if h<375 else .88)*sn
            y=cy-depth*cs
            t=h-rad*dx*sn
            y+=tip*(1.95*max(0,-cs)**5+1.45*max(0,cs)**5)
            t+=1.2*tip*max(0,-cs)**6
            x+=.8*bell((h-308)/11)*max(0,sn)**3-.7*bell((h-299)/12)*max(0,-sn)**3
            if h==375:
                x,y,t=141+10.8*.88*sn,-5-8.1*cs,375-10.8*.475*sn
            nxt.append(B.v((side*x,y,t)))
        if k==0:
            downsample(B,ring,nxt,side)
        else:
            B.bridge(ring,nxt)
        ring=nxt
        if 283<=h<=295 or h in (307,349,370,375):
            B.tag(('Elbow' if h<300 else 'Forearm' if h<360 else 'Wrist')+'.%03d'%h+label,ring)
    return ring
