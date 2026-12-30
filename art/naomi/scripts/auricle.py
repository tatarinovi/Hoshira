"""Сшивка обеих раковин с висками. Расстояния в мм, локальные сечения от затылка к щеке."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from features import loop
from refine import array
from studio import lin
from jaw import SKIN


def ring(keys):
    return np.array([loop(keys,i/84) for i in range(84)])


def prepare(source, side, shell):
    # Локальные координаты сечений — Y, Z и высота над поверхностью виска.
    # Первый ряд лежит точно на исходной коже. Второй и третий формируют
    # отворот сзади и широкую пологую ножку со стороны щеки.
    outer=ring([(16,18),(7,16),(-2,10),(-7,-5),(-8,-22),(-7,-38),
                (3,-47),(14,-44),(24,-37),(31,-25),(35,-12),(35,1),(31,12),(24,17)])
    base=ring([(15,6,.42),(9,6,.25),(3,2,.16),(-1,-9,.10),(-2,-23,.13),(-1,-35,.18),
               (4,-39,.45),(10,-36,.60),(15,-31,.72),(19,-26,.85),(23,-17,.86),
               (23,-7,.83),(22,0,.68),(19,4,.53)])
    back=ring([(15,5,2.1),(9,5,.66),(4,1,.38),(0,-9,.2),(-1,-23,.22),(0,-35,.32),
               (4,-39,1.4),(10,-35,2.4),(14,-31,3.3),(18,-26,3.8),(21,-17,4.4),
               (21,-7,4.4),(21,0,3.8),(19,4,3.2)])
    rim=ring([(17,11,3.1),(10,8,1.9),(5,0,.68),(1,-9,.34),(0,-23,.40),(1,-35,.65),
              (5,-41.35,2.65),(11,-39,5.5),(17,-33,9.4),(25,-23,14.6),(30,-12,17.4),
              (30,-2,16.4),(28,6,13),(23,10,7.9)])
    summit=ring([(15.1,7.6,5.7),(9.5,5.6,3.45),(6,-1,1.5),(2,-10,.62),(1,-23,.75),
                 (2,-35,1.2),(5,-39,4.25),(9.8,-37.2,7.55),(15.2,-31.6,11.4),
                 (22.6,-22.7,16.9),(26.9,-12.9,18.9),(27.6,-4.4,17.9),
                 (25.3,3.4,14.4),(21.1,6.9,10.3)])
    # Источник нормали, координаты поверхности и цвет в точке прикрепления.
    def sample(y,z):
        hit,_,face,_=shell.ray_cast((120,y,z),(-1,0,0))
        indices=list(face_ids[face])
        facet=xyz[indices]
        distance=np.linalg.norm(facet-np.asarray(hit),axis=1)
        tint=np.average(col[indices],axis=0,weights=1/(.01+distance)**2)
        return hit.x,tint

    xyz,col,face_ids=source
    old=bpy.data.objects['Ear.Helix.'+side].data
    sign=1 if side=='L' else -1
    original=array(old.vertices,'co',3).astype(float).reshape(17,84,3)*1000
    original[:,:,0]*=sign
    pigment=array(old.color_attributes['Pigment'].data,'color',4).astype(float).reshape(17,84,4)
    def convert(profile):
        return np.array([[sample(y,z)[0]+d,y,z] for y,z,d in profile])
    root=convert(np.c_[outer,np.zeros(84)])
    rows=[root,convert(base),convert(back),convert(rim),convert(summit)]
    # Козелок и противозавиток берём с исходной раковины.
    # Рельеф выстраиваем по нормали к её плоскости, не вдоль луча камеры.
    front=ring([(0,),(.5,),(1,),(1,),(1,),(1,),(.62,),(.12,),(0,),(0,),(0,),(0,),(0,),(0,)])
    for j in range(7,17):
        pts=original[j].copy()
        if j<=11:
            target=ring([(5.,),(1.7,),(.8,),(.6,),(1.,),(1.45,),(4.,),(6.,),(8.,),
                         (10.,),(12.,),(11.,),(10.,),(8.,)])
            if j<10:
                t=(j-6)/4
                pts[:,1:]+=(1-t)*front*(rows[4][:,1:]-original[6,:,1:])
            for i,pt in enumerate(pts):
                h=sample(*pt[1:])[0]
                a=pt[0]-h
                if j<=10:
                    b=(1-t)*summit[i,2]+t*target[i,0] if j<10 else target[i,0]
                    a+=front[i,0]*(max(a,b)-a)
                pt[0]=h+max(.52,a)
        rows.append(pts)
    rows=np.array(rows)
    f=front[:,0].clip(0,1)
    # Возвышение завитка и впадина ушной чаши.
    for j,d in [(4,.05),(5,.22),(6,-.15),(7,-.45),(8,-.34),(9,.10),(10,.21),
                (11,.09),(12,-.18),(13,-.43),(14,-.68)]:
        rows[j]+=np.array([.79,-.615,0])[None,:]*(d*(1-.91*f))[:,None]
    # Поддерживающие ряды: округлая обратная сторона и оттянутый край.
    def tangent(a,b,c,d,t):
        return b+(c-b)*t*t*(3-2*t)+.5*t*(1-t)*((1-t)*(c-a)-t*(d-b))
    rounded=[rows[0]]
    for j in range(5):
        a,b,c,d=rows[[max(j-1,0),j,j+1,j+2]]
        for t in [1/3,2/3]:
            p=tangent(a,b,c,d,t)
            if not j:
                for k,point in enumerate(p):
                    point[0]=sample(*point[1:])[0]+base[k,2]*t**2
            rounded.append(p)
        rounded.append(c)
    rounded=np.array(rounded+list(rows[6:]))
    # Расслабляем только новые ряды и их переход к исходной чаше.
    for _ in range(3):
        a=rounded.copy()
        rounded[1:17]=.40*a[1:17]+.19*(a[:16]+a[2:18])+.11*(
            np.roll(a[1:17],1,axis=1)+np.roll(a[1:17],-1,axis=1))
    # Более широкое основание мочки, касательная к нижней дуге
    # почти горизонтальна, в стороне козелка смещение сходит к нулю.
    level,index=np.indices(rounded.shape[:2])
    mass=np.exp(-((index-43.5)/6.9)**2-((level-10)/7.4)**2)*np.minimum(1,level/5)
    rounded[:,:,2]-=2.18*mass
    rounded[:,:,1]+=.45*mass
    rounded[:,:,0]+=.37*mass
    rounded[:,:,0]*=sign
    tone=np.array([sample(y,z)[1] for y,z in outer])
    # Цвет у основания непрерывен. На внутренней стороне сохраняем пигмент 05.
    colors=[]
    for j in range(len(rounded)):
        if j<12:
            c=np.array([*lin(('ffcab4','ffc7b2','efa98f','f2ad94')[j//3]),1.])
            weight=(j/11)**1.4*(1-.98*f[:,None])
            colors.append(tone+(c-tone)*weight)
        else:
            k=j-8 if j>=15 else 6
            inside=pigment[k].copy()
            w=np.clip((j-10)/5,0,1)*(1-f[:,None]*np.clip((19-j)/3,0,1))
            inside[:,:3]*=np.array([.995,.94,.93]) if k<9 else 1.
            colors.append(tone+(inside-tone)*w)
    return rounded,np.array(colors)


def attach():
    ob=bpy.data.objects[SKIN]
    src=ob.data
    xyz=array(src.vertices,'co',3).astype(float)*1000
    col=array(src.color_attributes['Pigment'].data,'color',4)
    faces=[tuple(p.vertices) for p in src.polygons]
    uv=array(src.uv_layers[0].data,'uv',2)
    weights={a.name:array(a.data,'value',1).ravel() for a in src.attributes
             if a.domain=='POINT' and a.data_type=='FLOAT'}
    shell=BVHTree.FromPolygons(xyz,faces)
    # Небольшие окна по исходным петлям, остальная часть кожи не перестраивается.
    indices=np.arange(len(xyz)).reshape(142,192)
    keep=np.ones(len(xyz),bool)
    windows=[]
    for side,left,right in [('L',139,156),('R',36,53)]:
        p=indices[24:64,left:right+1]
        keep[p[1:-1,1:-1]]=False
        perimeter=np.r_[p[0,:-1],p[:-1,-1],p[-1,:0:-1],p[:0:-1,0]]
        windows.append((side,perimeter))
    remap=np.cumsum(keep)-1
    points=list(xyz[keep])
    colors=list(col[keep])
    cells=[]
    mapping=[]
    groups={}
    for i,cell in enumerate(faces):
        if all(keep[k] for k in cell):
            cells.append(tuple(remap[k] for k in cell))
            p=src.polygons[i]
            mapping.extend(uv[p.loop_start:p.loop_start+p.loop_total])
    for side,boundary in windows:
        ear,paint=prepare((xyz,col,faces),side,shell)
        start=len(points)
        points.extend(ear.reshape(-1,3))
        colors.extend(paint.reshape(-1,4))
        ids=np.arange(start,len(points)).reshape(-1,84)
        groups[side]=list(range(start,len(points)))
        # У каждой раковины свой UV-остров в свободной части развёртки.
        def angle(pt):
            x,y,z=pt
            return np.arctan2((z+16)/31,(y-12)/21)%(2*np.pi)
        theta=np.unwrap([angle(p) for p in ear[0]])
        assert min(np.diff(theta))>0
        center=np.array([.111 if side=='L' else .52,.055])
        radius=np.array([.091 if side=='L' else -.091,.049])
        tex={}
        def project(k,r,t):
            tex[k]=center+radius*r*np.array([np.cos(t),np.sin(t)])
        def add(cell):
            if side=='R':
                cell=cell[::-1]
            cells.append(cell)
            mapping.extend(tex[k] for k in cell)
        for v in boundary:
            project(remap[v],1.,angle(xyz[v]))
        for j,row in enumerate(ids):
            for i,v in enumerate(row):
                project(v,.85-.83*j/(len(ids)-1),theta[i])
        # Стягиваем контуры по углу, без внутренних граней и двойных рёбер.
        events=sorted((angle(points[k]),0,k) for k in remap[boundary])
        events+=sorted((angle(points[k]),1,k) for k in ids[0])
        pair=[events[len(boundary)-1][2],events[-1][2]]
        for _,inner,k in sorted(events):
            add((pair[0],k,pair[1]))
            pair[inner]=k
        for row,nxt in zip(ids,ids[1:]):
            for i in range(84):
                add((row[i-1],row[i],nxt[i],nxt[i-1]))
        add(tuple(ids[-1]))
    mesh=bpy.data.meshes.new('Skin • attached ears')
    mesh.from_pydata((np.array(points)*.001).tolist(),[],cells)
    mesh.update()
    mesh.polygons.foreach_set('use_smooth',np.ones(len(cells),bool))
    for mat in src.materials:
        mesh.materials.append(mat)
    mesh.uv_layers.new(name='Atelier').data.foreach_set('uv',np.array(mapping,'f').ravel())
    c=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    c.data.foreach_set('color',np.array(colors,'f').ravel())
    mesh.color_attributes.active_color=c
    for key,w in weights.items():
        a=mesh.attributes.new(key,'FLOAT','POINT')
        a.data.foreach_set('value',np.pad(w[keep],(0,len(points)-int(keep.sum()))))
    ob.data=mesh
    for side,ids in groups.items():
        name='Ear.Helix.'+side
        ob.vertex_groups.new(name=name).add(ids,1.,'REPLACE')
        bpy.data.objects.remove(bpy.data.objects[name],do_unlink=True)
    mesh.update()
    return keep
