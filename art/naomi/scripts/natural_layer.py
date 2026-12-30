"""Локальная редакция анатомического слоя Наоми. Расстояния в мм."""
import hashlib
import sys
from math import atan2, cos, sin, hypot, exp
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
from anatomy_layer import Surface, SKIN, LAYER, breast, vulva, smooth, bell, patch
from studio import lin

PRIOR = '3f328202394eda0f28f81c2746d632ea9632deb946922960335b0bcb5589a43a'


def room(h,distance):
    # Плавная стыковка с пределом вместо горизонтального среза.
    limit = distance-.145-max(.19,.16*distance)
    band = min(.23,limit*.52)
    assert band > 0
    return min(h,limit)-max(0,band-abs(h-limit))**2/(4*band)


def chest(surface,side):
    # Сечение в касательной плоскости даёт разные проекции на два ската.
    origin,ray = breast(0,0,side)[:2]
    _,_,center,normal,*_ = surface.bind(origin,ray)
    ex = np.cross([0,0,1],normal)
    ex /= np.linalg.norm(ex)
    ez = np.cross(normal,ex)
    rose = np.array(lin('dc897d' if side>0 else 'dd8a80'))
    warm = np.array(lin('c86462'))
    accent = np.array(lin('ed9a89'))
    def form(p,u,v,distance):
        delta = p-center
        x = side*(delta@ex) - .32 - .15*side
        z = delta@ez + .38 + .24*side
        r = hypot(x+.072*z,z*(.933+.018*side))
        angle = atan2(z,x)
        # У перехода оттенок рассеивается в коже. Поверхность слегка наклонена.
        boundary = 13.28+.19*side+.34*sin(3*angle+.5*side)+.23*cos(5*angle+side)
        boundary += .11*sin(9*angle-side)+.09*cos(13*angle-1.)
        mask = .55*smooth((boundary+3.15-r)/6.6)+.45*smooth((boundary+1.42-r)/3.3)
        rim = smooth((1-hypot(u*(1-.5*v*v)**.5,v*(1-.5*u*u)**.5))/.21)
        q = hypot(x-.21+.046*z,z*1.048+.25)
        pedestal = .36*bell(r/10.2)+.075*bell((r-7.75)/3.8)
        crown = .57*exp(-(q/3.3)**2.65)+.116*bell(q/2.55)
        root = bell((q-4.22)/.92)
        # Малые складки разного шага и высоты, без сплошного кольца.
        dimples = 0.
        for i in range(8):
            phase = .7854*i+.14*sin(i*2.6+side)+.31*side
            span = 8.7+1.65*cos(4.3*i+side)
            rr = hypot(x-span*cos(phase),z-span*sin(phase))
            dimples += (.034+.018*cos(i*1.77))*bell(rr/(1.14+.14*sin(i+side)))
        height = pedestal+crown-.055*root+dimples
        inner = smooth((4.82-q)/2.56)
        diffuse = .11*bell((r-8.6)/3.9)+.14*bell((q-2.1)/1.18)
        pigment = rose+inner*(warm-rose)+diffuse*(accent-rose)
        pigment *= 1+.018*sin(.94*x+.31*z)*cos(.7*z)+.27*dimples
        opacity = mask*(.41+.215*inner+.085*root+.20*bell(r/9.45))
        return room(max(0,height)*rim,distance), pigment, opacity*rim, rim
    return form


def pelvis(p,u,v,distance):
    # Продольные дуги с несимметричными скатами. К концу складки затухают.
    a = 55.-49.*v
    x = p[0]
    mid = (.38*sin((a-53)/9)+.2*cos((a-45)/5))*bell((a-64)/24)
    d = abs(x-mid)
    side = (x-mid)/hypot(x-mid,1.65)
    rim = smooth((1-abs(u))/.29)*smooth((1-abs(v))/.23)
    width = 1.-.59*smooth((a-52)/35)
    envelope = smooth((a-23)/26)*smooth((96-a)/24)
    crest = (4.55+3.68*bell((a-51.5)/18)+side*.42)*width
    spread = 1.24+.53*crest+.45*side*bell((a-46)/13)
    outer = bell((d-crest)/spread)*envelope
    inner_axis = (1.38+2.06*bell((a-65-1.1*side)/12)+.19*side)*width
    pleat = bell((d-inner_axis)/(.92+.43*width+.14*side))
    pleat *= smooth((a-40-.7*side)/12)*smooth((87-a)/13)
    junction = bell((a-46-1.88*d)/4.9)*bell(d/2.96)
    center = bell(d/(1.02+.71*bell((a-64)/10)))
    valley = center*smooth((a-46)/10)*smooth((86-a)/12)
    arc = .54*bell((a-30)/17)*bell(x/13)
    main = (1.30+1.06*bell((a-53)/16)+.14*side)*outer
    smaller = (1.43+.13*side*sin(a/5))*pleat+.99*junction
    tail = 1-.81*smooth((a-67)/16)
    relief = arc + tail*(main+smaller+.22*envelope)*(1-.68*valley)
    # Насыщенность плавно уходит на боковых поверхностях.
    soft = bell(d/(1.4+.59*crest))*envelope
    seam = center*smooth((a-34)/14)*smooth((90-a)/14)
    factor = min(1,.38*soft+.46*seam+.22*pleat+.11*junction)
    tint = np.array(lin('f2a18f'))*(1-factor)+np.array(lin('a64b53'))*factor
    coverage = .12*arc+.25*outer+.38*soft+.18*pleat+.18*seam
    return room(relief*rim,distance),tint,rim*min(.86,coverage),rim


def differential(group):
    # Второй расчёт без высоты даёт геометрическую нормаль на том же
    # разбиении. Вычитание исключает из освещения изломы опорной сетки.
    def new(kind,label,x,y):
        n=group.nodes.new(kind)
        n.location=(x,y)
        n.label=label
        return n
    def by(label):
        return next(n for n in group.nodes if n.label==label)
    link=group.links.new
    position=new('GeometryNodeSetPosition','Опора без высоты',-26,-535)
    link(by('Редактируемые точки').outputs[0],position.inputs['Geometry'])
    link(by('Положение опоры').outputs[0],position.inputs['Position'])
    sample=new('GeometryNodeSampleIndex','Нормаль без высоты',239,-497)
    sample.data_type='FLOAT_VECTOR'
    sample.domain='POINT'
    index=new('GeometryNodeInputIndex','Индекс вершины',-38,-870)
    normal=new('GeometryNodeInputNormal','Нормаль поверхности',-23,-764)
    link(position.outputs[0],sample.inputs['Geometry'])
    link(normal.outputs[0],sample.inputs['Value'])
    link(index.outputs[0],sample.inputs['Index'])
    link(sample.outputs[0],by('Рельеф над кожей').inputs[1])


def local_light(skin,group):
    # Передаём в материал нормаль той же точки без рельефа после деформации.
    out = next(n for n in group.nodes if n.type=='GROUP_OUTPUT')
    ref = next(n for n in group.nodes if n.label=='Нормаль тела')
    store = group.nodes.new('GeometryNodeStoreNamedAttribute')
    store.location = (1970,1300)
    store.label = 'Нормаль основания'
    store.data_type,store.domain = 'FLOAT_VECTOR','POINT'
    store.inputs['Name'].default_value='SurfaceNormal'
    out.location = (2220,1300)
    group.links.new(out.inputs['Geometry'].links[0].from_socket,store.inputs['Geometry'])
    group.links.new(ref.outputs[0],store.inputs['Value'])
    group.links.new(store.outputs[0],out.inputs['Geometry'])
    mat = skin.data.materials[0].copy()
    mat.name = 'Naomi • Relief'
    tree = mat.node_tree
    link = tree.links.new
    def node(kind,name,x,y):
        n = tree.nodes.new('ShaderNode'+kind)
        n.label = name
        n.location = x,y
        return n
    # Коэффициент опирается на разницу реальных нормалей. На границе он
    # равен единице, поэтому свет с обеих сторон совпадает с материалом тела.
    a=node('Attribute','Опора',40,-990)
    a.attribute_name='SurfaceNormal'
    world=node('VectorTransform','В мировые координаты',255,-990)
    world.vector_type,world.convert_from,world.convert_to='NORMAL','OBJECT','WORLD'
    link(a.outputs['Vector'],world.inputs[0])
    normal=node('NewGeometry','Форма',255,-540)
    delta=node('VectorMath','Наклон поверхности',485,-720)
    delta.operation='SUBTRACT'
    link(normal.outputs['Normal'],delta.inputs[0])
    link(world.outputs[0],delta.inputs[1])
    dot=node('VectorMath','Падающий свет',704,-720)
    dot.operation='DOT_PRODUCT'
    dot.inputs[1].default_value=(-.32,-.37,.87)
    link(delta.outputs[0],dot.inputs[0])
    shade=node('MapRange','Светотень',918,-690)
    shade.inputs['From Min'].default_value=-.28
    shade.inputs['From Max'].default_value=.28
    shade.inputs['To Min'].default_value=.74
    shade.inputs['To Max'].default_value=1.26
    shade.interpolation_type='SMOOTHSTEP'
    link(dot.outputs['Value'],shade.inputs[0])
    em=next(n for n in tree.nodes if n.type=='EMISSION')
    em.location=(1440,300)
    next(n for n in tree.nodes if n.type=='OUTPUT_MATERIAL').location=(1660,300)
    gain=node('MixRGB','Сила рельефа',1180,300)
    gain.blend_type='MULTIPLY'
    strength=node('Attribute','Регулятор на объекте',919,-91)
    strength.attribute_type='OBJECT'
    strength.attribute_name='ReliefLight'
    link(strength.outputs['Fac'],gain.inputs[0])
    link(em.inputs[0].links[0].from_socket,gain.inputs[1])
    link(shade.outputs[0],gain.inputs[2])
    link(gain.outputs[0],em.inputs[0])
    return mat


def run(path):
    assert not path.exists()
    if hashlib.sha256(Path(bpy.data.filepath).read_bytes()).hexdigest()!=PRIOR:
        raise ValueError('Нужен мастер первой редакции слоя')
    scene = bpy.context.scene
    skin = scene.objects[SKIN]
    surface = Surface(skin)
    garments = {key: Surface(scene.objects['Fit.'+key]) for key in ('Top','Briefs')}
    coll = bpy.data.collections[LAYER]
    group = coll.objects[0].modifiers['Surface attachment'].node_group
    differential(group)
    mat = local_light(skin,group)
    for name,side in [('Detail.Areola.L',1),('Detail.Areola.R',-1),('Detail.Vulva',0)]:
        old = coll.objects[name]
        # Уплотняем только три накладки. Исходные объекты сохраняют свои имена.
        old_mesh = old.data
        old.name = old_mesh.name = name+'.Source'
        if side:
            layer = patch(coll,group,skin,surface,garments['Top'],name,breast,68,68,
                          side,profile=chest(surface,side))
        else:
            layer = patch(coll,group,skin,surface,garments['Briefs'],name,vulva,72,152,
                          profile=pelvis)
        assert layer.name == name
        layer.data.materials[0] = mat
        layer['ReliefLight'] = .68 if side else .39
        layer.id_properties_ui('ReliefLight').update(min=0.,max=1.,default=layer['ReliefLight'],
            description='Вклад локальной светотени в материале без изменения высоты')
        bpy.data.objects.remove(old,do_unlink=True)
        bpy.data.meshes.remove(old_mesh)
    bpy.context.view_layer.update()
    path.parent.mkdir(parents=True,exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)


if __name__=='__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]).resolve())
