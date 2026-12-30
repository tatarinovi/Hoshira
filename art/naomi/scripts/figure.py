"""Наоми • Тело 02. Граница берётся непосредственно из утверждённого портрета."""
from collections import defaultdict
import hashlib
from pathlib import Path
import sys
import math
import bpy
import bmesh
import numpy as np
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from studio import collection, lin, CENTER as PORTRAIT
from body_audit import REFERENCE, EXPECTED, SKIN, HEAD, array
import thorax

UNIT=.00236
EYE=124.25
CENTER=Vector((0.,0.,(EYE-413.5)*UNIT))
ANGLES=(0,45,-45,90,-90,135,-135,180)
HEIGHT=780*UNIT


class Builder:
    """Каркас без дублирования точек между соседними сечениями."""
    def __init__(self):
        self.p=[]
        self.faces=[]
        self.groups=defaultdict(set)
        self.sections=[]
        self.section='Clavicle'

    def v(self,p):
        self.p.append(tuple(p))
        return len(self.p)-1

    def face(self,q):
        assert len(set(q))==len(q) and len(q)>2
        self.faces.append(list(q))
        self.sections.append(self.section)

    def bridge(self,a,b):
        assert len(a)==len(b)
        for j in range(len(a)):
            self.face([a[j-1],a[j],b[j],b[j-1]])

    def tag(self,name,ids):
        self.groups[name].update(ids)

    def refine(self,top):
        # Одно разбиение Catmull–Clark только ниже среза портрета.
        # Отслеживаем происхождение вершин и границ для групп и примерки.
        raw=np.array(self.p,dtype=float)
        faces=np.array([np.mean(raw[q],axis=0) for q in self.faces])
        ef=defaultdict(list)
        ve=defaultdict(set)
        vf=defaultdict(list)
        for i,q in enumerate(self.faces):
            for j,b in enumerate(q):
                a=q[j-1]
                ef[min(a,b),max(a,b)].append(i)
                ve[a].add(b)
                ve[b].add(a)
                vf[b].append(i)
        vertex=raw.copy()
        for i,neighbors in ve.items():
            n=len(neighbors)
            if n==len(vf[i]):
                vertex[i]=(faces[vf[i]].mean(axis=0)+raw[list(neighbors)].mean(axis=0)+(n-2)*raw[i])/n
        p=list(vertex)+list(faces)
        ei={}
        for (a,b),linked in ef.items():
            assert 0<len(linked)<=2
            ei[a,b]=ei[b,a]=len(p)
            p.append((raw[a]+raw[b]+faces[linked].sum(axis=0)*int(len(linked)>1))/(4 if len(linked)>1 else 2))
        edge=[v for j,i in enumerate(top) for v in (i,ei[i,top[(j+1)%len(top)]])]
        quads=[]
        zones=[]
        for i,(q,z) in enumerate(zip(self.faces,self.sections)):
            for j,a in enumerate(q):
                quads.append([a,ei[a,q[(j+1)%len(q)]],len(raw)+i,ei[a,q[j-1]]])
                zones.append(z)
        for group in self.groups.values():
            group.update([ei[a,b] for a,b in ef if a in group and b in group])
            group.update([len(raw)+i for i,q in enumerate(self.faces) if group.issuperset(q)])
        self.faces,self.p,self.sections=quads,np.array(p),np.array(zones)
        return edge


def orient(m):
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bm.calc_volume(signed=True)<0:
        bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
    bm.to_mesh(m)
    bm.free()
    m.polygons.foreach_set('use_smooth',np.ones(len(m.polygons),dtype=bool))
    m.update()


def body_uv(P,F,parts):
    # Проекции передней и задней половин отдельно. Разрезы включают границы
    # рук, щиколоток и кистей. Геометрия конвертов в сцене не сохраняется.
    data=bpy.data.meshes.new('Tailor')
    data.from_pydata(P,[],F)
    orient(data)
    obj=bpy.data.objects.new('Tailor',data)
    bpy.context.scene.collection.objects.link(obj)
    normals=array(data.polygons,'normal',3)
    side=normals[:,1]<0
    soles=np.char.startswith(parts,'Foot')
    side[soles]=normals[soles,2]<0
    chart={}; border=set()
    for i,q in enumerate(F):
        for j,b in enumerate(q):
            a=q[j-1]
            key=min(a,b),max(a,b)
            region=(parts[i],side[i])
            if chart.setdefault(key,region)!=region:
                border.add(key)
    for e in data.edges:
        e.use_seam=e.key in border
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    data.uv_layers.new(name='Atelier')
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.unwrap(method='CONFORMAL',margin=.002,margin_method='FRACTION')
    bpy.ops.object.mode_set(mode='OBJECT')
    uv=array(data.uv_layers.active.data,'uv',2)
    assert len(data.polygons)==len(F)
    out=[]
    for f in data.polygons:
        out.append({data.loops[i].vertex_index:uv[i] for i in f.loop_indices})
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.meshes.remove(data)
    return out,border


def relief(B):
    x,y,h=B.p.T
    g=lambda v:np.exp(-v*v)
    # Небольшой рельеф живота, гребней таза и трапеций.
    y+=((1.85*g(x/2.1)*g((h-327)/3.4)+.68*g(x/4.5)*g((h-306)/19)
        -.72*g((abs(x)-13)/9)*g((h-323)/22))*(y<-8))
    # Ость лопатки идёт от акромиона к позвоночнику. Рельеф сходит
    # на нет у подмышки и не задевает окат или боковой контур талии.
    u=abs(x)
    blade=g((u-24+.24*(h-222))/11)*g((h-224)/21)
    spine=g(x/4.5)*(.7*g((h-244)/46)+1.85*g((h-303)/24))
    lumbar=g((u-11)/7)*g((h-301)/31)
    crest=g((h-216+.38*(u-23))/5.1)*g((u-27)/14)
    angle=g((u-19)/7)*g((h-240)/9)
    inset=g((u-12+.15*(h-224))/4.2)*g((h-222)/16)
    mask=np.clip((y-17)/12,0,1)*np.clip((h-195)/13,0,1)*np.clip((340-h)/14,0,1)
    y+=mask*(2.83*blade+1.18*crest+1.2*angle-.83*inset+1.1*lumbar-spine)
    # Свод ладони и поворот запястья сохраняют видимость межпальцевых промежутков.
    hand=(abs(x)>114)&(h>358)&(h<456)
    u=.92*(abs(x)-141)-.39*(h-375)
    v=.39*(abs(x)-141)+.92*(h-375)
    ang=.29*np.clip((v+13)/34,0,1)*hand
    shift=u*(np.cos(ang)-1)+(y+5)*np.sin(ang)
    y+=(y+5)*(np.cos(ang)-1)-u*np.sin(ang)
    y-=1.25*g((u-9)/6)*g((v-17)/7)*hand*(y<-8)
    y-=1.5*np.clip((v-37)/28,0,1)**2*hand
    x+=.92*shift*np.sign(x)
    h-=.39*shift
    # Переход к грудной клетке, наружные углы коленной чашечки и свод стопы.
    y+=1.27*g((abs(abs(x)-27)-10)/3.5)*g((h-537)/10)*(y<13)
    y-=.73*g((abs(x)-27)/8)*g((h-540)/9)*(y<12)
    # Перераспределить ряды на окате, сохранить границу с портретом.
    F=np.asarray(B.faces)
    i,j=F.ravel(),np.roll(F,-1,axis=1).ravel()
    a=np.r_[i,j]
    b=np.r_[j,i]
    count=np.maximum(np.bincount(a),1)
    w=np.clip((h-194)/7,0,1)*g((abs(x)-45)/15)*g((h-215)/22)*.72
    w+=g((abs(x)-79)/16)*g((h-257)/25)*.54
    w+=.26*g((h-241)/18)*g((abs(x)-43)/8)*np.clip(-y/17,0,1)
    w+=.22*g((h-264)/14)*g((abs(x)-21)/18)*np.clip((-y-20)/17,0,1)
    w+=g((abs(x)-141)/10)*g((h-375)/6)*.24
    w+=.73*g((h-417)/17)*np.clip((y-32)/13,0,1)*g((abs(x)-29)/24)
    w+=.26*g((h-531)/16)
    w+=.57*g((h-285)/23)*np.clip((y-22)/10,0,1)
    w+=.43*g((h-272)/16)*np.clip((y-22)/10,0,1)
    w+=.18*g((h-298)/10)*g((abs(x)-95)/13)
    w[h<196]=0
    for k in range(4):
        avg=np.stack([np.bincount(a,weights=t[b])/count for t in B.p.T],axis=-1)
        B.p+=w[:,None]*(avg-B.p)


def body_color(B):
    x,y,h=B.p.T
    g=lambda t:np.exp(-t*t)
    arm=np.abs(x)>73
    tint=(.35*g((h-288)/10)*arm +.3*g((h-373)/10)*arm+.45*g((h-419)/23)*arm+
          .18*g((h-218)/18)*g((np.abs(x)-59)/14)+.38*g((h-531)/17)+
          .33*g((h-717)/11)+.37*g((h-759)/12))
    color=np.ones((len(x),4),'f')
    color[:,:3]=np.array(lin('ffcab7'))+tint[:,None]*(np.array(lin('f29b8b'))-lin('ffcab7'))
    # Дополнительная мягкая тональная ступень. Цвет хранится в Pigment,
    # в Cycles поверх него остаётся исходное освещение лица и шеи.
    n=B.normals
    illumination=n@np.array([-.42,-.47,.78])
    t=np.clip((illumination+.37)/.91,0,1)
    t=t*t*(3-2*t)
    shade=(1-t)*.45+np.clip(-illumination-.14,0,1)*.42
    shade+=.52*(1-abs(n[:,1]))**2
    shade+=.33*g((abs(x)-46)/6)*g((h-237)/11)*np.clip((y-25)/-14,.25,1)
    shade+=.55*g((h-275)/5)*(abs(x)<43)*(y<0)
    shade+=.25*g(x/6)*g((h-455)/62)
    shade+=1.34*g(x/1.88)*g((h-327)/4.15)*(y<0)
    shade+=.33*g(x/5.2)*g((h-321)/14)*(y<0)
    shade+=.16*g((abs(x)-19)/6)*g((h-311)/28)*(y<0)
    shade+=.83*g(x/3.1)*g((h-244)/14)*(y<-17)
    shade+=.25*g(x/5)*g((h-302)/59)*(y>22)
    shade+=.27*g((abs(x)-21)/5)*g((h-222)/17)*(y>25)
    shade+=.48*g((abs(abs(x)-27)-10)/3.55)*g((h-540)/9)*(y<16)
    shade+=.24*g((abs(x)-27)/8)*g((h-547)/3.5)*(y<8)
    rear=g((h-416)/15)*np.clip((y-24)/15,0,1)
    shade*=1-.86*rear
    shade+=.55*g((h-420+.012*(abs(x)-21)**2)/3.35)*np.clip((y-32)/12,0,1)*g((abs(x)-17)/17)
    shade+=.19*g((h-385)/21)*g((abs(x)-31)/21)*np.clip((y-24)/8,0,1)
    shade+=.23*g((h-335)/16)*g(x/4)*(y>25)
    u=.92*(abs(x)-141)-.39*(h-375)
    v=.39*(abs(x)-141)+.92*(h-375)
    shade+=.97*g((u-(11-.33*v))/1.85)*g((v-18)/8)*(y<-7)
    shade+=.24*g((v-28)/3)*g((u-3)/11)*(y<-7)
    shade+=.22*g((h-384)/15)*g((abs(x)-148)/12)
    shade*=1-.4*g((h-768)/16)
    fade=np.clip((h-194)/16,0,1)
    color[:,:3]*=1-(np.minimum(shade,1.32)*fade)[:,None]*np.array([.073,.31,.34])
    for name,ids in B.groups.items():
        if name.startswith('ToeNail'):
            color[list(ids),:3]=.72*color[list(ids),:3]+.28*np.array(lin('ffd2c9'))
        elif 'Nail' in name:
            color[list(ids),:3]=lin('ffd2c9')
    return color


def install(obj,B,edge,uv,border):
    old=obj.data
    points=array(old.vertices,'co',3)
    # Сохранены исходные петли до середины ключиц и все вершины ушных раковин.
    keep=np.r_[0:21632,26048:len(points)]
    remap=np.full(len(points),-1,int)
    remap[keep]=np.arange(len(keep))
    headfaces=[]; head_verts=[]
    prior=array(old.uv_layers['Atelier'].data,'uv',2)
    for f in old.polygons:
        vs=remap[list(f.vertices)]
        if min(vs)<0:
            continue
        headfaces.append(vs.tolist())
        head_verts.append({v:prior[k] for v,k in zip(vs,f.loop_indices)})
    refs=21440+(np.arange(192)+96)%192
    available=np.ones(len(B.p),bool)
    available[edge]=False
    idx=np.zeros(len(B.p),int)
    idx[edge]=refs
    idx[available]=np.arange(available.sum())+len(keep)
    v=np.vstack([points[keep],B.xyz[available]])
    faces=headfaces+idx[B.faces].tolist()
    m=bpy.data.meshes.new(SKIN)
    m.from_pydata(v,[],faces)
    orient(m)
    for mat in old.materials:
        m.materials.append(mat)
    oldgroups={g.name:[remap[v.index] for v in old.vertices if remap[v.index]>=0 and
                        any(a.group==g.index for a in v.groups)] for g in obj.vertex_groups}
    obj.vertex_groups.clear()
    obj.data=m
    obj.name=SKIN
    for name,ids in oldgroups.items():
        obj.vertex_groups.new(name=name).add([int(i) for i in ids],1.,'REPLACE')
    for name,ids in B.groups.items():
        if ids:
            obj.vertex_groups.new(name=name).add(idx[sorted(ids)].tolist(),1.,'REPLACE')
    for section in sorted(set(B.sections)):
        ids=np.unique(np.array(B.faces)[B.sections==section])
        obj.vertex_groups.new(name='Region.'+section).add(idx[ids].tolist(),1.,'REPLACE')
    obj.vertex_groups.new(name='Join.06').add(refs.tolist(),1.,'REPLACE')
    B.normals=array(m.vertices,"normal",3)[idx]
    pigment=array(old.color_attributes['Pigment'].data,'color',4)
    attr=m.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',np.vstack((pigment[keep],body_color(B)[available])).astype('f').ravel())
    m.color_attributes.active_color=attr
    for a in old.attributes:
        if a.data_type=='FLOAT' and a.domain=='POINT':
            val=array(a.data,'value',1).ravel()
            added=np.full(len(B.p),dict(InkWidth=1.22,JawFold=80.).get(a.name,0.),'f')
            if a.name=='InkWidth':
                x,y,h=B.p.T
                added[(abs(x)>122)&(h>355)]=.69
                added[(h>253)&(h<275)&(y<-16)&(abs(x)<46)]=.82
                added[h>733]=.67
                toes=(h>745)&(y<-22)
                added[toes]=.052+.255*np.clip((-y[toes]-31)/11,0,1)
            if a.name=='InkDepth':
                x,y,h=B.p.T
                added+=.006*np.clip((h-731)/18,0,1)*np.clip((-y-12)/10,0,1)
            m.attributes.new(a.name,'FLOAT','POINT').data.foreach_set('value',np.r_[val[keep],added[available]])
    # Отклик теней от материала лица плавно убывает ниже ключиц.
    # На сохранённой части исходная доля света равна 1.
    x,y,h=B.p.T
    weight=1.-np.clip((h-194)/18,0,1)*(.43+.47*np.clip((y-8)/22,0,1))
    light=m.attributes.new('LightResponse','FLOAT','POINT')
    light.data.foreach_set('value',np.r_[np.ones(len(keep)),weight[available]].astype('f'))
    tree=m.materials[0].node_tree
    field=tree.nodes.new('ShaderNodeAttribute')
    field.attribute_name='LightResponse'
    field.location=(-340,690)
    multiply=next(n for n in tree.nodes if n.type=='MIX_RGB' and n.blend_type=='MULTIPLY'
                  and n.inputs[1].is_linked and n.inputs[1].links[0].from_node.type=='VERTEX_COLOR')
    tree.links.new(field.outputs['Fac'],multiply.inputs[0])
    tex=m.uv_layers.new(name='Atelier')
    coords=np.zeros((len(m.loops),2),'f')
    converter=np.full(len(v),-1,int)
    converter[idx]=np.arange(len(idx))
    for i,f in enumerate(m.polygons):
        for vert,k in zip(f.vertices,f.loop_indices):
            coords[k]=(head_verts[i][vert] if i<len(headfaces) else
                       uv[i-len(headfaces)][converter[vert]]+np.array((1.,0.)))
    tex.data.foreach_set('uv',coords.ravel())
    cuts={tuple(sorted((idx[a],idx[b]))) for a,b in border}
    cuts.update(tuple(sorted((refs[i-1],refs[i]))) for i in range(len(refs)))
    for e in m.edges:
        e.use_seam=e.key in cuts
    m.update()
    B.uv=uv
    bpy.data.meshes.remove(old)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    print('Сетка',len(v),len(faces),'в том числе новых вершин',available.sum())


def studio():
    sc=bpy.context.scene
    sc.name='Naomi • Proportions'
    for a in ANGLES:
        data=bpy.data.cameras.new(f'Figure {a:+04d}')
        data.type='ORTHO'
        data.clip_start=.01
        data.ortho_scale=HEIGHT
        cam=bpy.data.objects.new(data.name,data)
        collection('07 Body cameras').objects.link(cam)
        angle=math.radians(a)
        cam.location=PORTRAIT+1.8*Vector((math.sin(angle),-math.cos(angle),0))
        cam.data.shift_y=(CENTER.z-PORTRAIT.z)/HEIGHT
        cam.rotation_euler=(PORTRAIT-cam.location).to_track_quat('-Z','Y').to_euler()
        cam['angle']=a
        if not a:
            sc.camera=cam
    sc.render.resolution_x=960
    sc.render.resolution_y=1600
    sc.render.resolution_percentage=100
    sc.cycles.samples=16
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_camera_zoom=0
            space.region_3d.view_distance=2.6
            space.region_3d.view_location=CENTER
            space.region_3d.view_perspective='CAMERA'
            space.shading.color_type='VERTEX'
            space.overlay.show_overlays=False


def build(dest):
    import lower,hands,feet
    if dest.exists() or hashlib.sha256(Path(bpy.data.filepath).read_bytes()).hexdigest()!=EXPECTED:
        raise ValueError('Нужны свободный выходной путь и контрольная копия 06')
    obj=bpy.data.objects[HEAD]
    old=array(obj.data.vertices,'co',3).astype(float)
    def sample(i,n):
        pts=old[i+((96+np.arange(n)*192//n)%192)]/UNIT
        pts[:,2]=EYE-pts[:,2]
        return pts
    B=Builder()
    top,roots=thorax.shoulder(B,sample)
    B.section='Trunk'
    waist=thorax.trunk(B,roots)
    B.section='Pelvis'
    legs=lower.build(B,waist)
    for sign,label in [(1,'.L'),(-1,'.R')]:
        B.section='Arm'+label
        wrist=thorax.arm(B,roots,sign)
        B.section='Hand'+label
        hands.hand(B,wrist,sign)
        B.section='Foot'+label
        feet.foot(B,legs[sign],sign)
    edge=B.refine(top)
    B.p[edge]=sample(21440,192)
    relief(B)
    B.xyz=(B.p-[0,0,EYE])*[UNIT,UNIT,-UNIT]
    uv,border=body_uv(B.xyz,B.faces,B.sections)
    install(obj,B,edge,uv,border)
    import fitting
    fitting.build(B)
    studio()
    bpy.context.view_layer.update()
    dest.parent.mkdir(parents=True,exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)


if __name__=='__main__':
    build(Path(sys.argv[sys.argv.index('--')+1]).resolve())
