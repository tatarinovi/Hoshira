"""Проверочный комплект по силуэту листа 7. Оба слоя отделяются от кожи."""
import bpy
import numpy as np
from collections import Counter, defaultdict
from studio import collection,lin,material
from finish import line_mat


def build(B):
    collection('06 Fitting')
    for top in [True,False]:
        piece(B,top)


def interpolate(a,b,d):
    return a+(b-a)*d


def borders(p,top):
    """Расстояния от двух кривых кроя. У бокового шва они сходятся в узкую полосу."""
    x,y,h=p
    u=abs(x)
    if top:
        front=np.clip((11-y)/32,0,1)
        upper=229+34.9*(1-np.sin(min((np.hypot(u,4.5)-4.5)/38,1)*np.pi/2))**1.61
        upper+=.070*max(u-38,0)**2
        start=interpolate(240,upper,front)
        # На боку вырез идёт по глубине, поэтому низ не заворачивается
        # под объёмом чашки даже в профиль.
        hem=273.75-6.7*np.exp(-(u/12.6)**2)-.007*max(0,u-24)**2
        depth=np.clip((2-y)/35,0,1)
        end=interpolate(259.5,hem,depth*depth*(3-2*depth))
        side=1.5-.034*(h-249)**2-y
        # Углы бокового шва скруглены на расстоянии нескольких рёбер.
        def blend(a,b):
            return min(a,b)-max(0.,9-abs(a-b))**2/36
        return blend(h-start,side),blend(end-h,side),side
    else:
        front=np.clip((25-y)/43,0,1)
        t=min(1,u/60)
        start=359.5+(1-t*t)*interpolate(5.5,17.5,front)
        end=366+interpolate(51*(1-t)**1.2,50*(1-t)**1.6,front)
    return h-start,end-h


def pattern(B,top):
    # Обрезка по обеим границам. В точке пересечения один индекс для
    # соседних граней, в том числе на шве UV.
    pos=[]; normal=[]; tex=[]; faces=[]; lookup={}
    area='Trunk' if top else 'Pelvis'
    for f,(q,kind) in enumerate(zip(B.faces,B.sections)):
        if kind!=area:
            continue
        lo,hi=(225,278) if top else (355,420)
        if max(B.p[q,2])<lo or min(B.p[q,2])>hi:
            continue
        poly=[np.concatenate([B.p[i],B.normals[i],B.uv[f][i]]) for i in q]
        for k in range(3 if top else 2):
            line=[borders(pt[:3],top)[k] for pt in poly]
            patch=[]
            for i,b in enumerate(poly):
                l,r=line[i-1],line[i]
                if (l>=0)!=(r>=0):
                    a=poly[i-1]
                    t=l/(l-r)
                    t=0 if t<.004 else 1 if t>.996 else t
                    patch.append(interpolate(a,b,t))
                if r>=0:
                    patch.append(b)
            poly=patch
        patch={tuple(a[:3].round(6)):a for a in poly}
        if len(patch)<3:
            continue
        coords={}
        for key,pt in patch.items():
            if key not in lookup:
                lookup[key]=len(pos)
                pos.append(pt[:3])
                normal.append(pt[3:6])
            coords[lookup[key]]=pt[6:]
        faces.append(list(coords))
        tex.append(coords)
    return np.array(pos),np.array(normal),tex,faces


def fabric():
    mat=bpy.data.materials.get('Naomi • Jersey')
    if mat:
        return mat
    mat=material('Hair').copy()
    mat.name='Naomi • Jersey'
    tree=mat.node_tree
    mix=next(a for a in tree.nodes if a.type=='MIX_RGB' and a.location.x==-50)
    out=next(a for a in tree.nodes if a.type=='EMISSION')
    tree.links.new(mix.outputs[0],out.inputs[0])
    for node in list(tree.nodes):
        if node.type not in ('NEW_GEOMETRY','VERTEX_COLOR','MAP_RANGE','VECT_MATH',
                             'EMISSION','OUTPUT_MATERIAL','VALTORGB') and node!=mix:
            tree.nodes.remove(node)
    ramp=next(n for n in tree.nodes if n.type=='VALTORGB')
    for k,(t,rgb) in zip(ramp.color_ramp.elements,[(0.,(.34,.29,.42)),(.35,(.55,.48,.64)),
                                                (.455,(.79,.74,.84)),(.99,(1.25,1.23,1.21))]):
        k.position=t
        k.color=(*rgb,1)
    mat.diffuse_color=(*lin('503859'),1)
    return mat


def relax_edge(pos,faces):
    # После обрезки сетки граница состоит из отрезков разной длины.
    # Сглаживаем только край, взвешивая соседей по длине дуги.
    edges=Counter(tuple(sorted((a,b))) for q in faces for a,b in zip(q,q[1:]+q[:1]))
    neighbors=defaultdict(list)
    for (a,b),count in edges.items():
        if count==1:
            neighbors[a].append(b)
            neighbors[b].append(a)
    for _ in range(3):
        old=pos.copy()
        for i,(l,r) in neighbors.items():
            a,b=old[l]-old[i],old[r]-old[i]
            u,v=np.linalg.norm(a),np.linalg.norm(b)
            pos[i]+=.47*(a*v+b*u)/(u+v)


def piece(B,top):
    from figure import orient
    P,N,tex,faces=pattern(B,top)
    x,y,h=P.T
    N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-6)
    g=lambda r:np.exp(-r*r)
    dist=np.full(len(P),.00152 if top else .00157)
    if top:
        dist-=.00062*g((abs(x)-45)/7)*g((h-237)/18)
    else:
        dist-=.00087*g(x/11)*g((h-416)/24)
    pos=(P-[0,0,124.25])*[.00236,.00236,-.00236]+dist[:,None]*N
    if top:
        pos[:,1]-=.009*g(x/7)*g((h-261)/10)*(y<0)
        relax_edge(pos,faces)
    else:
        pos[:,1]+=.009*g(x/11)*g((h-393)/20)*np.clip((y-27)/16,0,1)
        pos[:,1]-=.004*g(x/13)*g((h-399)/11)*(y<-5)
    name='Fit.'+('Top' if top else 'Briefs')
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(pos,[],faces)
    orient(mesh)
    n=np.array([v.normal[:] for v in mesh.vertices])
    if np.mean(np.sum(n*N,axis=1))<0:
        mesh.flip_normals()
        mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    collection('06 Fitting').objects.link(obj)
    obj['kind']='Jersey'
    tint=np.array(lin('523a5c'))
    rgb=tint[None,:]*(1-.21*g((h[:,None]-(270 if top else 407))/7))
    if top:
        rgb*=1-.21*g(x[:,None]/9)*(y[:,None]<0)
    rgba=np.column_stack((rgb,np.ones(len(P)))).astype('f')
    pigment=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    pigment.data.foreach_set('color',rgba.ravel())
    mesh.color_attributes.active_color=pigment
    uv=mesh.uv_layers.new(name='Atelier')
    arr=np.zeros((len(mesh.loops),2),'f')
    for f in mesh.polygons:
        for vert,k in zip(f.vertices,f.loop_indices):
            arr[k]=tex[f.index][vert]
    uv.data.foreach_set('uv',arr.ravel())
    mesh.materials.append(fabric())
    mesh.materials.append(line_mat('Graphite','302039'))
    mod=obj.modifiers.new('Ink','SOLIDIFY')
    mod.use_flip_normals=True
    mod.use_rim=False
    mod.thickness=.00135
    mod.offset=1.
    mod.material_offset=1
    if top:
        # Открытая кайма не должна давать вторую кромку в три четверти.
        # Уменьшаем толщину только на последних двух рядах обводки.
        group=obj.vertex_groups.new(name='InkFalloff')
        for i,p in enumerate(P):
            group.add([i],float(np.clip(min(borders(p,True))/4.4,0,1)),'REPLACE')
        mod.vertex_group=group.name
        mod.thickness_vertex_group=.07
    mod.show_viewport=False
