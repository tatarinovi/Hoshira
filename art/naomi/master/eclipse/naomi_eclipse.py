"""Наоми • Eclipse. Сечения в единицах листа Body 02, h направлена вниз."""
from collections import Counter, defaultdict
from math import cos, sin, atan2, exp, pi, tau
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

COLLECTION = '10 Eclipse'
SCALE = np.array((.00236, .00236, -.00236))
ORIGIN = np.array((0., 0., 124.25))
SILVER, LILAC, BLACK = 'cec1dc', 'd592e2', '24172c'


def g(x):
    return exp(-x*x)


def sat(x):
    return min(1.,max(0.,x))


def smooth(x):
    x = sat(x)
    return x*x*(3.-2.*x)


def lin(s):
    return np.array([((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6
                     for v in bytes.fromhex(s)])


def material(kind, base):
    name = 'Eclipse • '+kind
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials['Naomi • Jersey'].copy()
    mat.name = name
    mat.diffuse_color = (*lin(base),1.)
    ramp = next(n for n in mat.node_tree.nodes if n.type == 'VALTORGB')
    if kind == 'Silver':
        for e, shade in zip(ramp.color_ramp.elements,(.21,.56,.77,1.16)):
            e.color = (shade*.98,shade,shade*1.08,1.)
    return mat


def arr(seq, prop, width, dtype='f'):
    out = np.empty((len(seq),width),dtype)
    seq.foreach_get(prop,out.ravel())
    return out


def sample(path, n=5):
    """Гладкая направляющая через все точки, включая обе крайние."""
    v = np.array(path,float)
    for i,(b,c) in enumerate(zip(v,v[1:])):
        a,d = v[max(0,i-1)],v[min(len(v)-1,i+2)]
        for t in np.arange(n)/n:
            yield b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)))
    yield v[-1]


class Part:
    """Несколько островов выкройки, общие материал и назначение в риге."""
    def __init__(self,name,base='503d58',kind='Gabardine',ink=.6):
        self.name,self.base,self.kind,self.ink = name,base,kind,ink
        self.points,self.faces,self.colors,self.tex = [],[],[],[]
        self.rgb = lin(base)

    def v(self,p,tone=1.,tint=None):
        self.points.append(p)
        self.colors.append((self.rgb if tint is None else lin(tint))*tone)
        return len(self.points)-1

    def face(self,q,uv,reverse=False):
        self.faces.append(q[::-1] if reverse else q)
        self.tex.extend(uv[::-1] if reverse else uv)

    def grid(self,rows,wrap=True,reverse=False,loop=False):
        m,n = len(rows)-int(not loop),len(rows[0])-int(not wrap)
        for i in range(m):
            a,b = rows[i],rows[(i+1)%len(rows)]
            for j in range(n):
                k = (j+1)%len(a)
                self.face([a[j],b[j],b[k],a[k]],[(j/n,i/m),(j/n,(i+1)/m),
                           ((j+1)/n,(i+1)/m),((j+1)/n,i/m)],reverse)

    def tube(self,line,radius,tint=None,sides=8,loop=False):
        path = [Vector(p) for p in line]
        rows = []
        for i,p in enumerate(path):
            after = path[(i+1)%len(path)] if loop or i+1<len(path) else p
            before = path[i-1] if loop or i else p
            axis = (after-before).normalized()
            if not i:
                right = Vector((0,-1,0)) if abs(axis.y)<.9 else Vector((0,0,1))
            up = axis.cross(right).normalized()
            right = up.cross(axis)
            r = float(radius(i)) if callable(radius) else radius
            row = []
            for j in range(sides):
                normal = right*cos(j*tau/sides)+up*sin(j*tau/sides)
                shade = .84+.25*(-normal.y)-.16*normal.z
                if self.kind == 'Silver':
                    shade = .7-.18*normal.y+.56*g((normal.z+.48)/.33)+.57*g((normal.x+.47)/.26)
                row.append(self.v(p+r*normal,shade,tint))
            rows.append(row)
        self.grid(rows,reverse=False,loop=loop)
        if not loop:
            uv = [(.5+.48*sin(i*tau/sides),.5+.48*cos(i*tau/sides)) for i in range(sides)]
            self.face(rows[0],uv)
            self.face(rows[-1],uv,True)

    def finish(self):
        mesh = bpy.data.meshes.new('Eclipse.'+self.name)
        mesh.from_pydata((np.asarray(self.points)-ORIGIN)*SCALE,[],self.faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name,mesh)
        bpy.data.collections[COLLECTION].objects.link(obj)
        obj['kind'] = 'Eclipse.'+self.kind
        mesh.materials.append(material(self.kind,self.base))
        mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),bool))
        rgba = np.column_stack([self.colors,np.ones(len(self.points))]).astype('f')
        attr = mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
        attr.data.foreach_set('color',rgba.ravel())
        mesh.color_attributes.active_color = attr
        uv = mesh.uv_layers.new(name='Atelier')
        uv.data.foreach_set('uv',np.array(self.tex,dtype='f').ravel())
        if self.ink:
            mesh.materials.append(bpy.data.materials['Graphite'])
            mod = obj.modifiers.new('Ink','SOLIDIFY')
            mod.use_flip_normals = True
            mod.use_rim = False
            mod.offset = 1.
            mod.thickness = self.ink*SCALE[0]
            mod.material_offset = 1
            mod.show_viewport = False
        return obj


class Tailor:
    def __init__(self):
        obj = bpy.data.objects['Skin.CrownToFeet']
        skin = obj.data
        arms = {g.index for g in obj.vertex_groups if g.name.startswith('Region.Arm')}
        self.arm = {v.index for v in skin.vertices if any(g.group in arms for g in v.groups)}
        self.xyz = arr(skin.vertices,'co',3)/SCALE+ORIGIN
        self.normals = arr(skin.vertices,'normal',3)*[1,1,-1]
        self.uv = arr(skin.uv_layers['Atelier'].data,'uv',2)
        self.faces = [f for f in skin.polygons if 162 < self.xyz[f.vertices[0],2] < 460]

    def cut(self,piece,border,allowance):
        """Пересечь край с рёбрами, сохранить корректные углы UV на швах."""
        coords = {}
        dist = np.array([border(*p) for p in self.xyz])
        for f in self.faces:
            vs = list(f.vertices)
            if piece.name=='Turtleneck' and self.arm.issuperset(vs):
                continue
            if max(dist[vs])<0:
                continue
            data = {}
            for j,b in enumerate(vs):
                a = vs[j-1]
                if (dist[a]>=0)!=(dist[b]>=0):
                    t = dist[a]/(dist[a]-dist[b])
                    if .003<t<.997:
                        p = self.xyz[a]+t*(self.xyz[b]-self.xyz[a])
                        normal = self.normals[a]+t*(self.normals[b]-self.normals[a])
                        u,v = self.uv[f.loop_indices[j-1]],self.uv[f.loop_indices[j]]
                        key = (min(a,b),max(a,b))
                        if key not in coords:
                            coords[key] = piece.v(*allowance(p,normal))
                        data[coords[key]] = u+t*(v-u)
                    elif dist[a if t<.5 else b]<0:
                        k = j-1 if t<.5 else j
                        idx = vs[k]
                        if idx not in coords:
                            coords[idx] = piece.v(*allowance(self.xyz[idx],self.normals[idx]))
                        data[coords[idx]] = self.uv[f.loop_indices[k]]
                if dist[b]>=0:
                    if b not in coords:
                        coords[b] = piece.v(*allowance(self.xyz[b],self.normals[b]))
                    data[coords[b]] = self.uv[f.loop_indices[j]]
            if len(data)>=3:
                piece.face(list(data),list(data.values()))
        edges = Counter(tuple(sorted((a,b))) for f in piece.faces for a,b in zip(f,f[1:]+f[:1]))
        boundary = defaultdict(list)
        for (a,b),n in edges.items():
            if n==1:
                boundary[a].append(b)
                boundary[b].append(a)
        loops = []
        while boundary:
            i = next(iter(boundary))
            loop = []
            while i in boundary:
                loop.append(i)
                a,b = boundary.pop(i)
                i = a if a in boundary else b
            loops.append(loop)
        p = np.array(piece.points)
        for ids in loops:
            for _ in range(4):
                a = p[ids]
                p[ids] = .52*a+.24*(np.roll(a,1,0)+np.roll(a,-1,0))
        piece.points = p
        piece.finish()
        return [p[ids] for ids in loops]


def front(top_tree,x,h,depth,back=False):
    side = 1 if back else -1
    p = top_tree.ray_cast((x,100*side,h),(0,-side,0))[0]
    if p is None:
        raise ValueError(('Вне ткани',x,h))
    return x,p.y+depth*side,h


def jersey(tailor):
    top = Part('Turtleneck','503e58','Knit',.62)
    def cut(x,y,h):
        # Узкая пройма, расширяющаяся к нижнему краю дельты.
        shoulder = 34.2+.00355*max(h-193,0)**2-abs(x)
        armpit = h-248+.0043*(y-7)**2
        return min(h-171,326-h,54-abs(x),max(shoulder,armpit))
    def fit(p,n):
        x,y,h = p
        offset = 1.26+.96*g((h-194)/7)+.22*g((h-245)/30)
        offset += .93*g((h-238)/12)*g((abs(x)-41)/8)*smooth(-y/14)
        q = p+n*offset
        if y<0:
            # Натянутое полотно переходит с груди на рёбра плавной дугой.
            b = np.interp(h,[205,211,219,227,233,238,243,248,253,258,263,268,273,280,290,300],
                           [21,27,30,37,43,48,51.5,54.1,55,54.5,52.6,49.2,42.3,35.8,32.8,31.1])
            fill = -b+.0032*x*x+.046*max(abs(x)-24,0)**2
            q[1] -= max(0,q[1]-fill)*smooth((-y-8)/16)*smooth((h-203)/14)
        if y>16:
            q[1] += 1.74*g(x/6)*g((h-237)/66)
        tone = 1-.24*g((h-270)/9)*smooth(-y/24)-.25*g((h-310)/9)
        tone *= 1-.18*g((h-181)/7)-.12*g(x/11)*smooth(y/30)
        return q,tone
    edges = tailor.cut(top,cut,fit)
    top_tree = BVHTree.FromPolygons(top.points,top.faces)
    trim = Part('Armhole','d88ada','Piping',.27)
    for loop in edges:
        if abs(loop[:,0].mean())>24:
            trim.tube(loop,lambda i:.91-.4*smooth((loop[i,2]-235)/12),loop=True)
        elif loop[:,2].mean()<180:
            trim.tube(loop,.86,'38273f',loop=True)
    trim.finish()
    seams = Part('PrincessSeams','da90ea','Piping',.18)
    for back in (False,True):
        for sign in (-1,1):
            path = [(23,312),(23,298),(26,279),(32,262),(39,250),(42.1,242)] if back else [
                    (24,312),(24,298),(26,281),(29,270),(35,262),(39,253),(41,245)]
            line = [Vector(front(top_tree,x*sign,h,.52,back)) for x,h in sample(path,7)]
            target = min((p for loop in edges if abs(loop[:,0].mean())>24 for p in loop),
                         key=lambda p:(line[-1]-Vector(p)).length)
            anchor = line[-1]
            for t in np.linspace(.12,1,9):
                position = anchor.lerp(Vector(target),t)
                q,normal,_,_ = top_tree.find_nearest(position)
                line.append(q-normal*.38)
            seams.tube(line,lambda i:1.13-.45*smooth((252-line[i].z)/10))
    seams.finish()
    return top_tree


def shorts(tailor):
    def fit(p,n):
        x,y,h = p
        q = p+n*(1.21-.72*g(x/6)*smooth((h-398)/15))
        if y>30:
            q[1] += 11*g(x/12)*g((h-398)/22)
        if y<0 and h<401:
            q[1] -= 4*g(x/17)*g((h-391)/15)
        return q,.92-.27*g((h-427)/2)
    piece = Part('Shorts','47334e','Knit',.57)
    tailor.cut(piece,lambda x,y,h:min(h-322,427-h-.06*(abs(x)-33),79-abs(x)),fit)


def gloves(tailor,sign,label):
    piece = Part('Mitts'+label,'49354f','Kid',.47)
    def cut(x,y,h):
        dx = sign*x-141
        u,v = .92*dx-.39*(h-375),.39*dx+.92*(h-375)
        return min(v+9,37.1-v+.125*u,30.5-v-.54*max(0,u-17) if u>17 else 90,38-abs(u))
    def fit(p,n):
        x,y,h = p
        v = .39*(sign*x-141)+.92*(h-375)
        return p+n*1.12,.94-.21*g((v-33)/3)+.11*g((v-18)/7)
    edges = tailor.cut(piece,cut,fit)
    trim = Part('Mitts.Binding'+label,'35223e','Kid',.18)
    for loop in edges:
        trim.tube(loop,.28,loop=True)
    trim.finish()
    band = Part('Cuff'+label,'543a5c','Kid',.42)
    rows = []
    for t,r,tint in [(-11,0,None),(-10.6,.65,None),(-8,.57,None),(-7.7,.58,LILAC),
                     (-4.9,.54,LILAC),(-4.6,.52,None),(-1.7,.24,None),(-1.3,0,BLACK)]:
        row = []
        for a in np.arange(32)*tau/32:
            u = (12.2+r)*sin(a)
            row.append(band.v((sign*(141+.882*u+.394*t),-5-.068*t-(9.6+r-.09*t)*cos(a),
                               375+.92*t-.47*u),1,tint))
        rows.append(row)
    band.grid(rows,reverse=sign<0)
    band.finish()


def crescent(piece,project,size,thickness):
    # Две окружности с общей хордой. Обводка, выпуклая середина и изнанка.
    rows = []
    for t in np.linspace(.007,.993,32):
        a = -1.61-4.56*t
        b = -2.14-3.50*t
        x,y = cos(a),sin(a)
        dx,dy = .365+.748*cos(b)-x,-.365+.748*sin(b)-y
        row = []
        for u,z,brightness in [(0,0,.78),(.075,.68,1.),(.45,1.,1.15),(.92,.66,.99),
                                 (1,0,.74),(.86,-.52,.64),(.09,-.52,.59)]:
            q = project(size*(x+u*dx),size*(y+u*dy),z*thickness)
            row.append(piece.v(q,brightness))
        rows.append(row)
    piece.grid(rows,reverse=True)


def contour(a,h,ease=0):
    # Объём вокруг бёдер, от эллипса талии к пологой дуге у подола.
    sections = [(307,39,-32.4,38),(314,42.2,-32.8,38),(323,46.7,-34,38),
                (336,53.5,-35.5,39.7),(348,59,-36.9,46),(360,64.5,-38.6,55.5),
                (372,69,-40,63.3),(385,73.1,-41.8,68.5),(398,76.5,-43.6,70.1),
                (412,79,-45.5,71.7),(435,82,-48.6,74)]
    h0,w,f,b = sections[0]
    for h1,w1,f1,b1 in sections[1:]:
        if h<=h1:
            t = (h-h0)/(h1-h0)
            w,f,b = w+t*(w1-w),f+t*(f1-f),b+t*(b1-b)
            break
        h0,w,f,b = h1,w1,f1,b1
    s,c = sin(a),cos(a)
    form = smooth((h-340)/30)
    x = (w+ease)*s*(1+.11*form*c*c)
    y = .5*(b+f)-(.5*(b-f)+ease)*c*(1+.24*form*s*s)
    return x,y,h


def skirt():
    # Круговая подкладка за подвижными складками.
    lining = Part('Skirt.Lining','392740','Gabardine',.48)
    rows = []
    for h in np.linspace(318,414,23):
        row = []
        for a in np.arange(96)*tau/96:
            ht = h+smooth((h-380)/34)*(5-13*g((a-.28)/.34)-13*g((a-tau-.28)/.34))
            row.append(lining.v(contour(a,ht),.75))
        rows.append(row)
    lining.grid(rows)
    lining.finish()
    # По два угла на каждую складку, чтобы следующий клин заходил под отворот.
    pieces = [(-.48,.48,435,403,3.5),(.414,1.19,435,411,1.9),
              (1.127,1.93,411,417,1.5),(1.86,2.52,425,430,2.4),
              (2.45,3.87,430,412,1.8),(3.80,4.67,422,416,2.1),
              (4.59,5.397,418,424,1.9),(5.31,5.88,422,424,1.7)]
    for idx,(a0,a1,h0,h1,r) in enumerate(pieces):
        panel = Part('Skirt.Panel.%02d'%(idx+1),'503e58','Gabardine',.51)
        def pattern(u,h,d=0):
            flare = smooth((h-315)/100)
            theta = a0+(a1-a0)*u
            theta += .085*sin(2*theta)*(1-flare)
            extra = r+.74*sin(u*pi)-1.3*smooth((u-.78)/.22) if idx else r+.4*sin(u*pi)
            return contour(theta,h,d+(.52+.48*flare)*extra)
        rows = []
        for k in range(30):
            row = []
            for u in np.linspace(0,1,25 if not idx else 17):
                hem = h0+(h1-h0)*u
                h = 316+(hem-327)*k/22 if k<=22 else hem+[-9.7,-9.38,-5.1,-4.77,-.54,0,.02][k-23]
                d = -.98 if k==29 else .03
                shade = (.98+.035*sin(2*pi*u)-.34*g(u/.094)-.2*g((1-u)/.085)
                         -.3*g((h-324)/12)-.2*g((h-hem)/3))
                tint = LILAC if k in (24,25) else BLACK if k>=28 else None
                row.append(panel.v(pattern(u,h,d),shade,tint))
            for j,delta in ((0,0),(-1,1)):
                h = panel.points[row[j]][2]
                vertex = panel.v(pattern(delta,h,d-1.08),.59,BLACK)
                row.insert(0 if j==0 else len(row),vertex)
            rows.append(row)
        panel.grid(rows,wrap=False)
        panel.finish()
        if idx==1:
            moon = Part('Skirt.Moon','e2a2f3','Piping',.35)
            crescent(moon,lambda x,y,z:pattern(.34+x/61,396+y,.83+z),8.65,.43)
            moon.finish()


def ring(piece,center,radius,width,axis=(1,0,0),axis2=(0,0,1),n=32):
    pts = [Vector(center)+Vector(axis)*radius*cos(t)+Vector(axis2)*radius*sin(t)
           for t in np.arange(n)*tau/n]
    piece.tube(pts,width,loop=True)


def belt():
    band = Part('Waist','403049','Kid',.48)
    leather = Part('Belt','59435e','Kid',.6)
    for piece,levels in [(band,[(307,0),(307.3,.7),(310,.95),(321,1.35),(324,1.1),(325,.3)]),
                         (leather,[(311,1.08),(311.4,2.8),(312,3.3),(322.6,3.4),
                                   (323.6,3.1),(324.2,1.45)])]:
        rows = []
        for h,d in levels:
            row = []
            for a in np.arange(80)*tau/80:
                q = contour(a,h+1.93*cos(a),d)
                light = .85-.21*g((h-324)/1.5)+.14*g((h-312)/1.9)
                light += .19*sin(3*a+.4)**2-.35*sum(g((cos(a-k)-1)/.003) for k in (-2.44,-1.48,-.54,.745,1.61,2.44))
                row.append(piece.v(q,light))
            rows.append(row)
        piece.grid(rows)
        piece.finish()
    seams = Part('Belt.Piping','72597a','Kid',.092)
    for h in [312.52,322.16]:
        path = [contour(a,h+1.93*cos(a),3.37) for a in np.arange(104)*tau/104]
        seams.tube(path,.175,loop=True,sides=6)
    seams.finish()
    keepers = Part('Keepers','4c3855','Kid',.5)
    for a in (-2.44,-1.48,-.54,.745,1.61,2.44):
        rows = []
        for h,d in [(309,.2),(309.6,1.9),(311.6,4.37),(323,4.37),(325,3),(325.6,1.)]:
            rows.append([keepers.v(contour(a+v,h+1.93*cos(a),d+offset),.98+offset*.62)
                         for v,offset in [(-.062,-.87),(-.055,0),(0,.16),(.055,0),(.062,-.87)]])
        keepers.grid(rows,wrap=False)
    keepers.finish()
    buckle = Part('Buckle',SILVER,'Silver',.54)
    path = []
    for i in range(4):
        for angle in np.linspace(i*pi/2,(i+1)*pi/2,7):
            x = 8.15*(1 if i in [0,3] else -1)+1.4*cos(angle)
            h = 6*(1 if i<2 else -1)+1.4*sin(angle)
            path.append((x+5,-39.34+.009*(x+5)**2-.11*h,319.4+h))
    buckle.tube(path,1.18,loop=True)
    buckle.tube([(-4.45,-39.42,319),(-2,-40.45,319),(1,-39.15,319.4),(1,-37.4,319.4)],.78)
    buckle.finish()
    pin = Part('Holes','211629','Kid',.08)
    for x in (1,10,19):
        ring(pin,(x,-36.88+.0075*x*x,319.6),.64,.51,n=12)
    pin.finish()
    pendant = Part('Fob','cfbfd8','Silver',.39)
    ring(pendant,(-23.1,-34.8,319),1.12,.61,n=16)
    pendant.tube([(-23.1,-35.3,319),(-24.5,-35.7,325),(-25,-35.4,328)],.82)
    ring(pendant,(-25,-35.5,329),2.1,.7,n=20)
    ring(pendant,(-25.5,-36.7,334),2.98,.75,axis=(.38,1,0),n=18)
    ring(pendant,(-26.6,-38.7,345.2),8.13,1.52)
    pendant.finish()


def jewellery(top_tree):
    chain = Part('Necklace','d9ccdf','Silver',.25)
    path = []
    # Лицевая часть свободно провисает от основания воротника, задняя
    # проходит по верхней дуге за шеей, повторяя изменения глубины.
    for i in range(128):
        a = tau*i/128
        h = 180.4+18.7*max(0.,cos(a))**2.65+1.38*max(0.,-cos(a))**2
        center = Vector((0.,7.,h))
        normal = Vector((sin(a),-cos(a),0.))
        p = top_tree.ray_cast(center,normal)[0]
        path.append(p+normal*.7)
    for _ in range(10):
        path = [.25*path[i-1]+.5*p+.25*path[(i+1)%len(path)] for i,p in enumerate(path)]
    for i,p in enumerate(path):
        n = Vector((p.x,p.y-7,0)).normalized()
        q = top_tree.ray_cast((0.,7.,p.z),n)[0]
        if (p-q).dot(n)<.55:
            path[i] = q+n*.55
    chain.tube(path,.47,loop=True)
    _,y,h = path[0]
    ring(chain,(0,y-.8,h+1.14),1.14,.49,n=18)
    chain.finish()
    pendant = Part('Pendant','d5a6ee','Silver',.36)
    crescent(pendant,lambda x,y,d:front(top_tree,.84+x,206.17+y,1.35+d),5.73,.87)
    pendant.finish()

    zipline = Part('Zip.Tape','b3a2be','Hardware',.28)
    zipper = Part('Zip.Teeth','dbd3df','Silver',.08)
    # У подмышки молния поворачивает с передней части на бок.
    samples = [(27.4,193.7),(26.8,201),(22.3,207),(12,214),(-5,222),
               (-22,231),(-33,240)]
    track = [Vector(front(top_tree,x,h,.96)) for x,h in sample(samples,11)]
    # После диагонали управляем углом обхода сечения. Так кривая
    # не срывается на другую сторону в точке касания силуэта.
    angle = atan2(-track[-1].x,-track[-1].y)
    for a,h in sample([(angle,240),(.81,247),(.968,255),(1.086,264),
                       (1.182,272),(1.39,286),(1.57,306),(1.58,311)],10):
        n = Vector((-sin(a),-cos(a),0))
        p = top_tree.ray_cast((0.,0.,h),n)[0]
        track.append(p+n*.99)
    for _ in range(15):
        track = [track[0]]+[.25*a+.50*b+.25*c for a,b,c in zip(track,track[1:],track[2:])]+[track[-1]]
    dist = np.r_[0,np.cumsum(np.linalg.norm(np.diff(track,axis=0),axis=1))]
    xyz = np.array(track)
    line = [Vector([np.interp(t,dist,v) for v in xyz.T]) for t in np.arange(0,dist[-1],1.02)]
    for sign in (-1,1):
        rail = []
        for i,p in enumerate(line):
            tangent = line[min(i+1,len(line)-1)]-line[max(0,i-1)]
            normal = -top_tree.find_nearest(p)[1]
            across = tangent.cross(normal).normalized()
            rail.append(p+sign*across*1.05+normal*.18)
            if sign==1:
                zipper.tube([p+across*.91+normal*.29,p-across*.91+normal*.29],.346,sides=6)
        zipline.tube(rail,.43)
    zipline.tube(line,.69,'42354e')
    zipline.finish()
    zipper.finish()
    pull = Part('Zip.Pull','d7ccdf','Silver',.31)
    pull.tube([front(top_tree,27.42,h,1.52) for h in [193.5,196.6]],1.62)
    path = [front(top_tree,27.55+1.13*sin(a),201.64-5.45*cos(a),1.93) for a in np.arange(28)*tau/28]
    pull.tube(path,.73,loop=True)
    pull.finish()


def build():
    collection = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(collection)
    tailor = Tailor()
    top = jersey(tailor)
    jewellery(top)
    shorts(tailor)
    skirt()
    belt()
    for sign,label in [(1,'.L'),(-1,'.R')]:
        gloves(tailor,sign,label)
        boots(sign,label)
    bpy.context.view_layer.update()
    return collection


def bind(rig):
    """Единый переход веса через складки, несгибаемый рант и подошва."""
    import naomi_rig
    for obj in bpy.data.collections[COLLECTION].objects:
        name = obj.name.split('.')[1]
        if name in ('Platform','Laces','Eyelets','Bow','Boot'):
            label = obj.name[-2:]
            rows = []
            for v in obj.data.vertices:
                w = smooth((-v.co.z*1000-1338)/133)
                rows.append({'Shin'+label:1-w,'AnkleFoot'+label:w})
            naomi_rig._assign(obj,rig,rows)
        elif name in ('Armhole','PrincessSeams','Turtleneck','Zip','Necklace','Pendant'):
            rows = []
            for v in obj.data.vertices:
                x,y,z = v.co*1000
                side = '.L' if x>=0 else '.R'
                if z > -164:
                    neck = smooth((z+156)/32)
                    w = {'Neck':neck,'Chest':1-neck}
                else:
                    chest = smooth((z+405)/130)
                    spine = smooth((z+525)/135)
                    w = {'Chest':chest,'Spine':(1-chest)*spine,'Hips':(1-chest)*(1-spine)}
                shoulder = smooth((abs(x)-31)/94)*smooth((z+264)/77)*smooth((-126-z)/44)
                w = {key:value*(1-shoulder) for key,value in w.items()}
                w['Shoulder'+side] = shoulder
                rows.append(w)
            naomi_rig._assign(obj,rig,rows)
        elif name == 'Skirt':
            rows = []
            for v in obj.data.vertices:
                x,y,h = np.array(v.co)/SCALE+ORIGIN
                w = smooth((h-343)/121)
                side = '.L' if x>=0 else '.R'
                share = .5*smooth((29-abs(x))/29)
                other = '.R' if side=='.L' else '.L'
                rows.append({'Hips':(1-w)**2,'Bend.UpperLeg'+side:2*w*(1-w),
                             'UpperLeg'+side:w*w*(1-share),'UpperLeg'+other:w*w*share})
            naomi_rig._assign(obj,rig,rows)
        else:
            naomi_rig.bind(obj,rig)
    bpy.context.view_layer.update()


# Высота, передний и задний край, полуширина у подъёма и у пятки,
# округлость поперечного профиля по мере перехода к носку.
BOOT = [(689,7.3,44,15.6,15.6,0),(690,6.4,44.7,16.2,16.2,0),
        (693,6.4,44.7,16.3,16.3,0),(695,6.7,44.3,16,16,0),
        (700,6.9,43.5,15.8,15.5,0),(710,6,42,15.6,15.2,0),
        (720,4.3,41.2,15.4,15.2,.08),(726,1.2,41.1,15.5,15.8,.12),
        (731,-3.8,41.5,15.9,16.1,.15),(736,-10.5,42.3,16.6,16.2,.18),
        (740,-18.4,43.2,17.9,16.4,.22),(742,-24.5,43.9,18.7,16.5,.25),
        (744,-33.3,44.4,19.9,16.6,.29),(746,-42,44.9,20.5,16.7,.30),
        (749,-47,45.7,21.2,16.8,.32),(752,-49.7,46.3,21.8,16.8,.34),
        (757,-51,46.8,22.15,16.9,.35),(763,-51.5,47.2,22.36,17,.36),
        (770,-51.3,47.1,22.5,17,.36)]


def shoe_point(sign,a,h,pad=0):
    h0,f,b,w,r,t = BOOT[0]
    for h1,f1,b1,w1,r1,t1 in BOOT[1:]:
        if h<=h1:
            u = (h-h0)/(h1-h0)
            f,b,w,r,t = (f+u*(f1-f),b+u*(b1-b),w+u*(w1-w),r+u*(r1-r),t+u*(t1-t))
            break
        h0,f,b,w,r,t = h1,f1,b1,w1,r1,t1
    c,s = cos(a),sin(a)
    y = (b+f)/2-((b-f)/2+pad)*c*(1+t*.47*s*s)
    fore = smooth((22-y)/35)
    cx = 33+.73*smooth((701-h)/14)+3.45*fore
    x = cx+s*(r+(w-r)*fore+pad)*(1+t*c*c)
    return sign*x,y,h


def boots(sign,label):
    shell = Part('Boot'+label,'47334e','Kid',.64)
    rows = []
    for h,*_ in BOOT:
        row = []
        for a in np.arange(64)*tau/64:
            x,y,z = shoe_point(sign,a,h)
            tone = 1-.24*g((h-692)/3)-.3*g((h-768)/4)+.18*g((h-752)/7)
            tone -= .2*g((y-3)/13)*g((h-739)/12)
            row.append(shell.v((x,y,z),tone))
        rows.append(row)
    shell.grid(rows,reverse=sign<0)
    shell.finish()
    cuff = Part('Boot.Collar'+label,'473249','Kid',.42)
    rows = []
    for h,d in [(693,-2),(689.1,-1.7),(688.7,-.8),(689.2,.22),(690,.38),(693,.46),(693.6,-.1)]:
        rows.append([cuff.v(shoe_point(sign,a,h,d),1+.22*d) for a in np.arange(48)*tau/48])
    cuff.grid(rows,reverse=sign<0)
    cuff.finish()
    platform(sign,label)
    # Швы носка и фигурного задника лежат на границе с союзкой.
    stitching = Part('Boot.Seams'+label,'2d1e38','Kid',.17)
    last = BVHTree.FromPolygons(shell.points,shell.faces)
    for rear in (True,False):
        pts = []
        for x in np.linspace(-1,1,56):
            if rear:
                a = pi+1.87*x
                h = 740.1+29*x*x
                q = shoe_point(sign,a,h,.25)
            else:
                y = -26.9+5.4*x*x
                radial = Vector((sign*sin(x*pi/2),0,-cos(x*pi/2)))
                p = last.ray_cast((sign*36.5,y,769),radial)[0]
                q = p+radial*.37 if p is not None else shoe_point(sign,1.18*x,769)
            pts.append(q)
        stitching.tube(pts,.46)
    stitching.tube([shoe_point(sign,pi,h,.24) for h in np.linspace(694,740,17)],.46)
    stitching.finish()
    eyelets = Part('Eyelets'+label,'ac8fac','Silver',.23)
    facing = Part('Boot.Facing'+label,'503957','Kid',.47)
    edges = Part('Boot.Edges'+label,'302139','Kid',.24)
    lace = Part('Laces'+label,'dc98e4','Lacing',.34)
    def upper(u,h,d):
        a = .465+.05*g((h-729)/10)+.04*g((h-698)/9)
        return Vector(shoe_point(sign,u*a,h,d))
    for side in (-1,1):
        rows = []
        for h in np.linspace(693,741.6,26):
            row = []
            for u in np.linspace(.77,2.33,12):
                x,y,z = upper(u*side,h,.79-.65*smooth((u-1.4)/.92))
                z += 1.74*g((h-693)/2)*g((u-.77)/.28)
                row.append(facing.v((x,y,z),.87+.16*g((u-1.18)/.41)))
            rows.append(row)
        facing.grid(rows,wrap=False,reverse=sign*side<0)
        edges.tube([facing.points[r[0]] for r in rows],.51)
        edges.tube([facing.points[r[-1]] for r in rows],.34)
    levels = [703,711,718,724,729,733.7,737.7]
    for i,h in enumerate(levels):
        for side in (-1,1):
            q = upper(side*1.05,h,1.19)
            u = (upper(side*1.16,h,1.15)-upper(side*.94,h,1.15)).normalized()
            v = (upper(side*1.05,h+.5,1.15)-upper(side*1.05,h-.5,1.15)).normalized()
            ring(eyelets,q,1.14,.47,u,v,n=14)
            if i==0:
                continue
            path = []
            for t in np.linspace(0,1,13):
                z = h+(levels[i-1]-h)*t
                d = 1.34+sin(pi*t)*(1.21 if side<0 else 3.46)
                p = upper(side*(1.-2*t),z,d)
                p.z -= 2.37*sin(pi*t)*smooth((h-724)/14)
                path.append(p)
            lace.tube(path,.92)
    lace.tube([upper(t,738.14-.82*cos(t*pi/2),1.44+2.1*cos(t*pi/2)) for t in np.linspace(-1,1,23)],1)
    facing.finish()
    edges.finish()
    eyelets.finish()
    lace.finish()
    bow = Part('Bow'+label,'e39bea','Lacing',.34)
    x,y,h = upper(0.,703,3.8)
    for side in (-1,1):
        loop = [(1,1,0),(7,.2,.15),(15,1,4.6),(19.4,2,10.6),(18,2.5,14),
                (12,2.1,12.74),(6,-1,8),(1,-.6,1.1)]
        bow.tube(sample([(x+side*u,y+v,h+t) for u,v,t in loop],4),1.21)
        tail = [(0,-.8,0),(4,-1,7),(8,-2.2,15),(11,-5.8,23),(11.84,-9.7,29.3)]
        path = list(sample([(x+side*u,y+v,h+t) for u,v,t in tail],5))
        bow.tube(path,.95)
        bow.tube(path[-3:],1.04,'dac5df')
    bow.tube([(x,y-1.1,h-2.5),(x,y-1.6,h),(x,y-1.57,h+2.6)],2.2,sides=12)
    bow.finish()


def platform(sign,label):
    sole = Part('Platform'+label,'46314c','Rubber',.72)
    rows = []
    for z,d,brightness in [(770.64,-1.14,.6),(768.3,-.54,.65),(768.1,.38,1.1),(768.53,1.47,1.18),
                           (769.8,2.01,.92),(770.45,1.52,.53),(771.12,2,.77),
                           (772.8,2.07,.96),(782,2.23,.92),(786,2.08,.84),
                           (786.79,1.44,.66),(787,.29,.5)]:
        row = []
        for a in np.arange(96)*tau/96:
            x,y,_ = shoe_point(sign,a,770,d)
            arch = 5.7*smooth((y+13)/23)*smooth((16-y)/4.5)
            h = z-arch*smooth((z-772)/12)-g((y+53)/10)*.84
            row.append(sole.v((x,y,h),brightness))
        rows.append(row)
    sole.grid(rows,reverse=sign<0)
    # Поперечный настил замыкает подошву, повторяя вырез между каблуком и рантом.
    for ids,reverse in [(rows[0],sign<0),(rows[-1],sign>0)]:
        for j in range(48):
            face = list(dict.fromkeys([ids[j],ids[j+1],ids[-j-1],ids[-j]]))
            uv = [((abs(sole.points[i][0])-10)/50,(sole.points[i][1]+55)/110) for i in face]
            sole.face(face,uv,reverse)
    sole.finish()
