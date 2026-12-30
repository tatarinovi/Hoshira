"""Ушная раковина и отдельные сужающиеся штрихи по рельефу кожи."""
from math import pi, cos, sin, exp
import bpy
from mathutils.bvhtree import BVHTree
from anatomy import blend, ga, lips


def loop(shape,t):
    n=len(shape)
    i=int(t*n)
    u=t*n-i
    a,b,c,d=(shape[(i+j)%n] for j in (-1,0,1,2))
    return tuple(B+(C-B)*u*u*(3-2*u)+.5*u*(1-u)*((1-u)*(C-A)-u*(D-B))
                 for A,B,C,D in zip(a,b,c,d))


def auricle(mesh,sign):
    # Локальная плоскость ушной раковины развёрнута вперёд.
    border=[(0,12),(-8,10),(-15,4),(-19,-8),(-20,-24),(-18,-39),
            (-12,-43),(-5,-41),(3,-34),(13,-23),(18,-12),(18,-2),(14,7),(8,11)]
    root=[(-1,-4),(-6,-6),(-11,-10),(-11,-17),(-9,-24),(-9,-32),
          (-7,-33),(-4,-31),(0,-27),(6,-24),(9,-17),(10,-12),(8,-7),(4,-5)]
    profile=[(.03,-11,'c57b65'),(.5,-8,'dc9070'),(.91,-4,'eb9a7e'),
             (.99,-1,'f4a689'),(1,1,'ffb398'),(.97,3,'ffcaac'),
             (.89,5,'ffd1b5'),(.79,4,'ffc3a5'),(.74,1.5,'d88265'),(.70,.4,'c7775c'),
             (.59,0,'f5a181'),(.48,2,'ffb996'),(.41,2.5,'ffbf9e'),
             (.32,.5,'f39a7d'),(.23,-2,'d3785f'),(.13,-3,'c56a55'),(.03,-3,'c76a55')]
    verts,faces,colors,uvs=[],[],[],[]
    n=84
    for j,(r,e,c) in enumerate(profile):
        for i in range(n):
            t=i/n
            a,z=loop(border,t)
            b,w=loop(root,t)
            if r<.5:
                a=-3+(b+3)*r*2
                z=-19+(w+19)*r*2
            else:
                a=b+(a-b)*(2*r-1)
                z=w+(z-w)*(2*r-1)
            # Козелок и мягкая мочка.
            bump=5.4*ga((a+10)/3.4)*ga((z+21)/4.2) if j>6 else 0
            lobe=ga((z+38)/9)
            depth=e*(1-.56*lobe)+bump
            x=77.6+.67*a+.74*depth+.02*z
            y=18.5+.74*a-.67*depth+.06*z
            verts.append((sign*x,y,z))
            colors.append(blend(bytes.fromhex(c),(255,196,167),min(1,bump*.20+lobe*.86)))
            if j:
                k=(j-1)*n+i
                m=(j-1)*n+(i+1)%n
                f=(k,m,m+n,k+n)
                uv=[(i/n,(j-1)/18),((i+1)/n,(j-1)/18),((i+1)/n,j/18),(i/n,j/18)]
                faces.append(f if sign>0 else f[::-1])
                uvs.extend(uv if sign>0 else uv[::-1])
    for num in (0,len(profile)-1):
        face=tuple(range(num*n,(num+1)*n))
        if (num==0)==(sign>0):
            face=face[::-1]
        faces.append(face)
        uvs.extend([(.5+.03*cos(i*2*pi/n),.946+.03*sin(i*2*pi/n)) for i in face])
    ear=mesh('Ear.Helix.'+('L' if sign==1 else 'R'),verts,faces,colors,uvs,'Ear')
    ear['ink']=.97


def build(mesh,surface):
    for sign in [-1,1]:
        auricle(mesh,sign)
    data=bpy.data.objects['Skin.CrownToShoulders'].data
    tree=BVHTree.FromPolygons([v.co*1000 for v in data.vertices],[p.vertices[:] for p in data.polygons])
    def stroke(name,func,c,offset=.24,n=56,m=4):
        v,f,uv,cols=[],[],[],[]
        for i in range(n+1):
            t=i/n
            for j in range(m+1):
                a=j/m
                x,z=func(t,a)
                point=tree.ray_cast((x,-130,z),(0,1,0))[0]
                v.append((x,point.y-offset-.05*sin(pi*a),z))
                uv.append((t,a))
                cols.append(c(t,a) if callable(c) else c)
                if i*j:
                    k=i*(m+1)+j
                    f.append((k-m-2,k-1,k,k-m-1))
        if (v[m][2]-v[0][2])*(v[m+1][0]-v[0][0]) < (v[m][0]-v[0][0])*(v[m+1][2]-v[0][2]):
            f=[cell[::-1] for cell in f]
        mesh('Accent.'+name,v,f,cols,uv,'Ink')
    def smile(t,a):
        x=33.6*(t-.5)
        tip=ga((abs(x)-15.5)/1.5)
        return (x,lips(x)+(a-.5)*(.08+(.95+1.1*tip)*sin(pi*t)**.25))
    stroke('Smile',smile,lambda t,a:blend((50,21,26),(163,67,59),ga((t-.5)/.3)))
    stroke('Vermilion',lambda t,a:(20*(t-.5),-62.4+1.4*(2*t-1)**2-a*(.05+1.65*sin(pi*t))),
           lambda t,a:blend((249,141,119),(255,176,151),a),.12)
    stroke('LipLight',lambda t,a:(6*(t-.5),-64.8+(a-.5)*(.05+1.1*sin(pi*t))+.3*t),'ffe4d2')
    stroke('NoseShade',lambda t,a:(.45+1.2*t+(a-.5)*(.08+1.65*sin(pi*t)**.7),-31.8-8.5*t),
           lambda t,a:blend((215,104,81),(252,167,139),abs(2*t-1)*.77),.18)
    stroke('NoseLight',lambda t,a:(-.7+.65*t+(a-.5)*(.09+2.95*sin(pi*t**1.25)), -21.-10.1*t),
           lambda t,a:blend((255,229,209),(255,195,168),abs(2*a-1)*.44),.23)
    for sign in [-1,1]:
        def collar(t,a):
            u=8+83*t
            z=-174.5+6*(1-ga(u/18))+4.5*(u/96)**2
            return (sign*u,z+(a-.5)*(.04+1.23*sin(pi*t)**.55))
        stroke('Clavicle.'+('L' if sign>0 else 'R'),collar,
               lambda t,a: blend((229,138,110),(251,176,145),.18+.82*t),.11)
