"""Точечная доводка нижнего профиля без изменения ширины и высоты лица."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from jaw import SKIN, STROKES
from refine import array
from refine_skin import step


def apply():
    skin=bpy.data.objects[SKIN].data
    xyz=array(skin.vertices,'co',3)
    p=xyz.astype(float).reshape(142,192,3)*1000
    # Удлиняем касательную в выемке перед шеей. Вершина дуги (91)
    # и все сечения подбородка, включая нижнюю точку (84), закреплены.
    arc=[(50.10,93.91),(44.20,92.32),(38.37,90.54),(32.71,89.01),None,
         (23.30,88.89),(20.23,90.41),(18.16,92.64),(16.95,95.31),
         (16.41,98.04),(16.23,100.76),(16.26,103.49),(16.41,106.28),
         (16.56,109.67)]
    for j,target in enumerate(arc,87):
        if target:
            row=p[j]
            weight=step(38,8,abs(row[:,0]))*step(1,-16,row[:,1])
            row[:,1:]-=(row[96,1:]+target)*weight[:,None]
    # На 60° виден стык двух касательных к разным сечениям шеи.
    # Переход растягиваем по бокам, исключая центральное сечение.
    for j in range(86,101):
        x,y,z=p[j].T
        w=step(85,91,j)*step(101,92,j)*step(33,14,abs(x))*step(-2,-16,y)
        z+=.57*w*(z[96]-z)
        y-=1.08*w*step(2,15,abs(x))
    # Сохраняем контур уголков и дугу анфаса. Две отдельные выпуклости
    # смыкаются на петле 64, у нижней плавный переход в подбородок.
    for j,d in enumerate([84.03,83.73,83.78,84.09,84.02,82.98,81.00,80.61,
                          81.10,80.90,79.56,77.52,75.45,73.94,72.81],58):
        x,y,z=p[j].T
        weight=step(-55,-69,y)*step(17,2,abs(x))
        y-=(y[96]+d)*weight
    xyz[:]=p.reshape(-1,3)*.001
    skin.vertices.foreach_set('co',xyz.ravel())
    skin.update()
    tree=BVHTree.FromPolygons([v.co*1000 for v in skin.vertices],
                              [f.vertices[:] for f in skin.polygons])
    for name in STROKES:
        mesh=bpy.data.objects[name].data
        for v in mesh.vertices:
            x,y,z=v.co*1000
            co=tree.ray_cast((x,-150,z),(0,1,0))[0]
            v.co.y=(co.y-(.18 if name==STROKES[0] else .105))*.001
        mesh.update()
    # Сохраняем редактируемые узлы 05, но убираем дополнительный штрих на щеке.
    t=skin.materials[0].node_tree
    mix=next(n for n in t.nodes if n.label=='Изгиб челюсти')
    # Для трёх четвертей используем широкую полутень только снизу.
    # Она начинается у геометрического перегиба и затухает к шее.
    old=mix.inputs[0].links[0].from_node
    fold=array(skin.attributes['JawFold'].data,'value',1).ravel()
    x,y,z=xyz.T*1000
    w=step(-1.6,2.6,fold)*step(10,4,fold)*step(5,-18,y)
    w*=step(6,25,abs(x))*step(62,41,abs(x))
    val=skin.attributes.new('UnderJaw','FLOAT','POINT')
    val.data.foreach_set('value',(.147*w).astype('f'))
    field=t.nodes.new('ShaderNodeAttribute')
    field.attribute_name='UnderJaw'
    field.location=(0,-85)
    t.links.new(field.outputs['Fac'],old.inputs[0])
    mix.label='Полутень под челюстью'
    mix.inputs[2].default_value=(.39,.087,.048,1)


def outline(first):
    ob=bpy.data.objects[SKIN]
    mesh=ob.data
    coords=array(mesh.vertices,'co',3)*1000
    u,y,z=coords.T
    # В профиль обращённая к затылку сторона контура проступала поверх
    # носа. Смещаем только её вдоль оптической оси, сохраняя масштаб.
    retreat=step(-39,-64,y)*step(27,3,z)*step(-85,-63,z)
    retreat*=.038
    retreat+=.030*step(1,-14,y)*step(-63,-77,z)*step(-113,-99,z)
    width=np.ones(len(coords),'f')
    rows,idx=np.indices((25,84))
    edge=step(2,10,rows)*step(15,12,rows)
    free=step(35,54,idx)*step(86,74,idx)
    width[first:]=np.tile((step(4,0,rows)+edge*(.04+.56*free)).ravel(),2)
    # За свободным краем оставляем небольшой отступ. К внутренним
    # складкам и мочке он увеличивается, чтобы обводка не дублилась.
    retreat[first:]=np.tile((-0.0024*edge*free).ravel(),2)
    group=ob.modifiers['Ink'].node_group
    def node(tag,x,y):
        n=group.nodes.new(tag)
        n.location=(x,y)
        return n
    def field(name,values,x,y):
        a=mesh.attributes.new(name,'FLOAT','POINT')
        a.data.foreach_set('value',values.astype('f').ravel())
        n=node('GeometryNodeInputNamedAttribute',x,y)
        n.data_type='FLOAT'
        n.inputs['Name'].default_value=name
        return n.outputs['Attribute']
    link=group.links.new
    grow,push=sorted([n for n in group.nodes if n.type=='VECT_MATH' and n.operation=='SCALE'],
                      key=lambda n:-n.location.y)
    factor=node('ShaderNodeMath',-545,285)
    factor.operation='MULTIPLY'
    link(grow.inputs['Scale'].links[0].from_socket,factor.inputs[0])
    link(field('InkWidth',width,-820,475),factor.inputs[1])
    link(factor.outputs[0],grow.inputs['Scale'])
    delta=node('ShaderNodeVectorMath',-145,-480)
    delta.operation='MULTIPLY'
    delta.inputs[1].default_value=(-1.,-1.,0.)
    link(push.inputs[0].links[0].from_socket,delta.inputs[0])
    add=node('ShaderNodeVectorMath',45,-400)
    add.operation='SCALE'
    link(delta.outputs[0],add.inputs[0])
    # Сохраняем обводку анфаса без изменений. Полный отступ с 44°.
    side=node('ShaderNodeVectorMath',-705,-640)
    side.operation='DOT_PRODUCT'
    side.inputs[1].default_value=(0.,-1.,0.)
    link(push.inputs[0].links[0].from_socket,side.inputs[0])
    ramp=node('ShaderNodeMapRange',-490,-635)
    ramp.interpolation_type='SMOOTHERSTEP'
    ramp.inputs['From Min'].default_value=.947
    ramp.inputs['From Max'].default_value=.72
    link(side.outputs['Value'],ramp.inputs[0])
    depth=node('ShaderNodeMath',-35,-705)
    depth.operation='MULTIPLY'
    link(ramp.outputs[0],depth.inputs[0])
    link(field('InkDepth',retreat,-251,-780),depth.inputs[1])
    link(depth.outputs[0],add.inputs['Scale'])
    offset=next(n.inputs['Offset'] for n in group.nodes if n.type=='SET_POSITION')
    base=offset.links[0].from_socket
    total=node('ShaderNodeVectorMath',256,-260)
    total.operation='ADD'
    link(base,total.inputs[0])
    link(add.outputs[0],total.inputs[1])
    link(total.outputs[0],offset)


def contact_shadow():
    # Плавно ограничиваем проекцию передней чёлки за виском.
    # Прежнее жёсткое отсечение в 12 мм проходило через середину раковины.
    skin=bpy.data.objects[SKIN].data
    mask=skin.attributes['FringeShade'].data
    values=array(mask,'value',1).ravel()
    x,y,z=array(skin.vertices,'co',3).T*1000
    values*=1-step(-14,12,y)*step(57,66,abs(x))
    mask.foreach_set('value',values)
