"""Регулируемая обратная оболочка для контура в Cycles."""
import bpy
from studio import lin


def line_mat(name,c):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    mat.use_backface_culling=True
    mat.diffuse_color=(*lin(c),1)
    t=mat.node_tree
    t.nodes.clear()
    def add(s,x,y):
        n=t.nodes.new('ShaderNode'+s)
        n.location=x,y
        return n
    g=add('NewGeometry',-300,300)
    e=add('Emission',-300,-100)
    e.inputs[0].default_value=(*lin(c),1)
    a=add('BsdfTransparent',-300,-280)
    mix=add('MixShader',-40,100)
    out=add('OutputMaterial',200,100)
    for src,target in ((g.outputs['Backfacing'],mix.inputs[0]),(e.outputs[0],mix.inputs[1]),
                       (a.outputs[0],mix.inputs[2]),(mix.outputs[0],out.inputs[0])):
        t.links.new(src,target)
    return mat


def build(mesh,surface):
    fringe()
    varnish()
    brows()
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':
            continue
        skin=obj.name.startswith(('Skin.','Ear.'))
        width=obj.get('ink',1.12 if obj.name.startswith('Skin.Crown') else 0.)
        if not width:
            continue
        mat=line_mat('Sepia','542934') if skin else line_mat('Aubergine','241327')
        obj.data.materials.append(mat)
        if obj.name.startswith('Skin.Crown'):
            silhouette(obj, mat)
            nose_ink(mat)
            continue
        mod=obj.modifiers.new('Ink','SOLIDIFY')
        mod.use_flip_normals=True
        mod.use_rim=False
        mod.thickness=.001*width
        mod.offset=1.
        mod.material_offset=1
        mod.show_viewport=False


def silhouette(obj, mat):
    """Отодвигаем обводку от камеры, чтобы мелкий рельеф носа не давал двойную линию."""
    g=bpy.data.node_groups.new('Face contour','GeometryNodeTree')
    g.is_modifier=True
    g.interface.new_socket(name='Geometry',in_out='INPUT',socket_type='NodeSocketGeometry')
    g.interface.new_socket(name='Geometry',in_out='OUTPUT',socket_type='NodeSocketGeometry')
    for label,size in (('Thickness',.00128),('Retreat',-.012)):
        v=g.interface.new_socket(name=label,in_out='INPUT',socket_type='NodeSocketFloat')
        v.subtype='DISTANCE'
        v.default_value=size

    def node(kind,x,y,op=None):
        nd=g.nodes.new(kind)
        nd.location=x,y
        if op:
            nd.operation=op
        return nd
    inp=node('NodeGroupInput',-820,180)
    norm=node('GeometryNodeInputNormal',-580,0)
    cam=node('GeometryNodeInputActiveCamera',-1150,-260)
    info=node('GeometryNodeObjectInfo',-950,-260)
    info.transform_space='RELATIVE'
    axis=node('ShaderNodeVectorMath',-725,-260,'NORMALIZE')
    push=node('ShaderNodeVectorMath',-360,-230,'SCALE')
    grow=node('ShaderNodeVectorMath',-360,0,'SCALE')
    delta=node('ShaderNodeVectorMath',-135,-80,'ADD')
    lift=node('GeometryNodeSetPosition',100,0)
    flip=node('GeometryNodeFlipFaces',300,0)
    ink=node('GeometryNodeSetMaterial',500,0)
    ink.inputs['Material'].default_value=mat
    join=node('GeometryNodeJoinGeometry',720,320)
    out=node('NodeGroupOutput',930,320)
    for a,b in [(cam.outputs[0],info.inputs['Object']),(info.outputs['Location'],axis.inputs[0]),
                (axis.outputs[0],push.inputs[0]),(inp.outputs[2],push.inputs['Scale']),
                (norm.outputs[0],grow.inputs[0]),(inp.outputs[1],grow.inputs['Scale']),
                (grow.outputs[0],delta.inputs[0]),(push.outputs[0],delta.inputs[1]),
                (delta.outputs[0],lift.inputs['Offset']),(inp.outputs[0],lift.inputs[0]),
                (lift.outputs[0],flip.inputs[0]),(flip.outputs[0],ink.inputs[0]),
                (ink.outputs[0],join.inputs[0]),(inp.outputs[0],join.inputs[0]),(join.outputs[0],out.inputs[0])]:
        g.links.new(a,b)
    obj.modifiers.new('Ink','NODES').node_group=g
    obj.modifiers["Ink"].show_viewport=False


def fringe(refresh=False):
    # Мягкая проекция на кожу от реальных прядей по трём направлениям.
    # Отдельный вес позволяет регулировать интенсивность на готовой модели.
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    parts=[o for o in bpy.context.scene.objects if o.name.startswith(('Hair.Fringe','Hair.Temple','Hair.Crown'))]
    if not parts:
        return
    v,f=[],[]
    for ob in parts:
        start=len(v)
        v.extend([p.co.copy() for p in ob.data.vertices])
        f.extend([tuple(start+i for i in p.vertices) for p in ob.data.polygons])
    tree=BVHTree.FromPolygons(v,f)
    directions=[Vector((x,-1,z)).normalized() for x,z in ((-.02,.48),(.04,.61),(-.05,.35))]
    obj=bpy.data.objects['Skin.CrownToShoulders']
    layer=(obj.data.attributes['FringeShade'] if refresh else
           obj.data.attributes.new('FringeShade','FLOAT','POINT'))
    for p in obj.data.vertices:
        x,y,z=p.co
        if z<-.061 or y>.012 or z>.131:
            layer.data[p.index].value=0
            continue
        total=0
        for ray in directions:
            _,_,_,d=tree.ray_cast(p.co,ray,.068)
            if d is not None:
                total+=max(0,min(1,(.068-d)/.054))
        layer.data[p.index].value=min(1,total/2.5)
    if refresh:
        return
    mat=obj.data.materials[0]
    t=mat.node_tree
    e=next(n for n in t.nodes if n.type=='EMISSION')
    src=e.inputs[0].links[0].from_socket
    shade=t.nodes.new('ShaderNodeAttribute')
    shade.attribute_name='FringeShade'
    shade.location=(-40,-80)
    tint=t.nodes.new('ShaderNodeMixRGB')
    tint.label='Тень чёлки'
    tint.blend_type='MULTIPLY'
    tint.inputs[2].default_value=(.92,.68,.64,1.)
    tint.location=(220,230)
    t.links.new(shade.outputs['Fac'],tint.inputs[0])
    t.links.new(src,tint.inputs[1])
    t.links.new(tint.outputs[0],e.inputs[0])
    e.location.x=470
    next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL').location.x=705


def varnish():
    """Тонкие поперечные блики и продольные растяжки поверх основного пигмента."""
    import numpy as np
    for ob in bpy.context.scene.objects:
        if ob.get('kind')!='Hair' or ob.name=='Hair.Scalp':
            continue
        data=ob.data
        n=len(data.vertices)
        color=data.color_attributes['Pigment']
        cols=np.empty((n,4),'f')
        xyz=np.empty((n,3),'f')
        uvs=np.empty((len(data.loops),2),'f')
        ids=np.empty(len(data.loops),'i')
        data.vertices.foreach_get('co',xyz.ravel())
        color.data.foreach_get('color',cols.ravel())
        data.uv_layers[0].data.foreach_get('uv',uvs.ravel())
        data.loops.foreach_get('vertex_index',ids)
        coords=np.empty((n,2),'f')
        coords[ids]=uvs
        u,v=coords.T
        z=xyz[:,2]*1000
        seed=sum(map(ord,ob.name))*.51
        x=np.cos(u*np.pi*1.37)
        mid=(u<.72)*(u>.01)*(v>.08)*np.maximum(0,np.sin(np.pi*np.clip((v-.08)/.92,0,1)))**.46
        dark=(np.exp(-((x-.33-.14*np.sin(v*5+seed))/.085)**2)
              +.8*np.exp(-((x+.64+.085*np.sin(v*7+seed))/.068)**2))
        edge=np.exp(-((x+.78+.05*np.sin(v*5+seed))/.065)**2)
        streak=1-.36*mid*dark+.34*edge*mid
        f=z-81+7*np.sin(5*x+seed)+6*np.cos(seed)+3.5*np.cos(x*14)
        gleam=np.exp(-(f/7.2)**2)*np.exp(-(x/.83)**2)*mid
        gleam*=.22+.94*np.cos(9*x+seed)**4
        gain=streak+.36*gleam
        cols[:,:3]*=gain[:,None]
        cols[:,:3]+=gleam[:,None]*np.array((.052,.009,.035))
        assert np.isfinite(cols).all()
        color.data.foreach_set('color',cols.ravel())


def brows():
    """Условность рисунка №1. Сдвиг туши вдоль луча только около анфаса."""
    g=bpy.data.node_groups.new('Brow through fringe','GeometryNodeTree')
    g.is_modifier=True
    for direction in ('INPUT','OUTPUT'):
        g.interface.new_socket(name='Geometry',in_out=direction,socket_type='NodeSocketGeometry')
    def node(kind,x,y,op=None):
        n=g.nodes.new(kind)
        n.location=x,y
        if op:
            n.operation=op
        return n
    start=node('NodeGroupInput',-210,330)
    camera=node('GeometryNodeInputActiveCamera',-1220,70)
    info=node('GeometryNodeObjectInfo',-1030,70)
    info.transform_space='RELATIVE'
    axis=node('ShaderNodeVectorMath',-830,70,'NORMALIZE')
    dot=node('ShaderNodeVectorMath',-610,-20,'DOT_PRODUCT')
    dot.inputs[1].default_value=(0,-1,0)
    ramp=node('ShaderNodeMapRange',-405,-100)
    ramp.interpolation_type='SMOOTHSTEP'
    for key,value in [('From Min',.78),('From Max',.992),('To Max',.054)]:
        ramp.inputs[key].default_value=value
    offset=node('ShaderNodeVectorMath',-150,30,'SCALE')
    move=node('GeometryNodeSetPosition',70,230)
    end=node('NodeGroupOutput',285,230)
    for a,b in [(camera.outputs[0],info.inputs['Object']),(info.outputs['Location'],axis.inputs[0]),
                (axis.outputs[0],dot.inputs[0]),(dot.outputs[1],ramp.inputs[0]),
                (ramp.outputs[0],offset.inputs['Scale']),(axis.outputs[0],offset.inputs[0]),
                (start.outputs[0],move.inputs[0]),(offset.outputs[0],move.inputs['Offset']),
                (move.outputs[0],end.inputs[0])]:
        g.links.new(a,b)
    for o in bpy.data.objects:
        if o.name.startswith('Eye.Brow'):
            mod=o.modifiers.new('Over fringe','NODES')
            mod.node_group=g
            mod.show_viewport=False


def nose_ink(mat):
    # При косом свете линия на переносице мягче, чем на силуэте.
    t=mat.node_tree
    a=t.nodes.new('ShaderNodeAttribute')
    a.attribute_name='NoseFade'
    a.location=(-1160,-260)
    geo=next(n for n in t.nodes if n.type=='NEW_GEOMETRY')
    dot=t.nodes.new('ShaderNodeVectorMath')
    dot.operation='DOT_PRODUCT'
    dot.inputs[1].default_value=(0,-1,0)
    dot.location=(-980,-20)
    scale=t.nodes.new('ShaderNodeMapRange')
    scale.inputs['From Max'].default_value=.53
    scale.location=(-790,-40)
    k=t.nodes.new('ShaderNodeMath')
    k.operation='MULTIPLY'
    k.location=(-600,-120)
    shade=t.nodes.new('ShaderNodeMixRGB')
    shade.inputs[1].default_value=(*lin('442533'),1)
    shade.inputs[2].default_value=(*lin('da8a70'),1)
    shade.location=(-435,-220)
    em=next(n for n in t.nodes if n.type=='EMISSION')
    for src,dst in [(geo.outputs['Incoming'],dot.inputs[0]),(dot.outputs[1],scale.inputs[0]),
                    (scale.outputs[0],k.inputs[0]),(a.outputs['Fac'],k.inputs[1]),
                    (k.outputs[0],shade.inputs[0]),(shade.outputs[0],em.inputs[0])]:
        t.links.new(src,dst)
    data=bpy.data.objects['Skin.CrownToShoulders'].data
    mask=data.attributes.new('NoseFade','FLOAT','POINT')
    for p in data.vertices:
        x,y,z=p.co
        if y<-.070 and -.060<z<.004:
            mask.data[p.index].value=max(0,min(1,(.021-abs(x))/.009))
