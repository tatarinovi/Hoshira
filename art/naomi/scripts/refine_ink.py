"""Тональная шкала портрета и настройка уже существующих контуров Cycles."""
import bpy
from studio import lin


def apply():
    for name,stops in {
        'Skin':[(.04,(.85,.63,.57)),(.115,(.956,.882,.843)),(.215,(.989,.962,.945)),
                (.48,(1,1,1)),(.99,(1.009,1.018,1.03))],
        'Hair':[(.08,(.61,.55,.65)),(.375,(.69,.602,.72)),
                (.418,(.964,.924,.972)),(.938,(1.012,1.012,1.038))],
    }.items():
        tree=bpy.data.materials['Naomi • '+name].node_tree
        ramp=next(n for n in tree.nodes if n.type=='VALTORGB')
        # Устанавливаем позиции, не меняя порядок соседних стопов.
        for pt,(pos,rgb) in zip(list(ramp.color_ramp.elements),stops):
            pt.position=pos
            pt.color=(*rgb,1)
        if name=='Skin':
            shade=next(n for n in tree.nodes if n.label=='Тень чёлки')
            shade.inputs[2].default_value=(.958,.75,.69,1.)
    ink=bpy.data.objects['Skin.CrownToShoulders'].modifiers['Ink']
    ink.properties.inputs.Socket_2.value=.00123
    ink.properties.inputs.Socket_3.value=-.004
    sepia=bpy.data.materials['Sepia'].node_tree
    shade=next(n for n in sepia.nodes if n.type=='MIX_RGB')
    shade.inputs[1].default_value=(*lin('361e2a'),1)
    shade.inputs[2].default_value=(*lin('fdc4a6'),1)
    jaw()
    strokes()


def jaw():
    """Тонкая линия по нижней границе челюсти, только в косых ракурсах."""
    t=bpy.data.materials['Naomi • Skin'].node_tree
    connect=t.links.new

    def node(kind,x,y,op=None):
        n=t.nodes.new('ShaderNode'+kind)
        n.location=x,y
        if op:
            n.operation=op
        return n

    dist=node('Attribute',-680,-300)
    dist.attribute_name='JawFold'
    mask=node('Attribute',-440,-510)
    mask.attribute_name='JawWeight'
    ab=node('Math',-460,-300,'ABSOLUTE')
    connect(dist.outputs['Fac'],ab.inputs[0])
    w=node('MapRange',-230,-300)
    w.inputs['From Max'].default_value=1.06
    w.inputs['To Min'].default_value=1.
    w.inputs['To Max'].default_value=0.
    connect(ab.outputs[0],w.inputs[0])
    side=node('VectorMath',-470,-810,'DOT_PRODUCT')
    side.inputs[1].default_value=(0.,-1.,0.)
    connect(next(n for n in t.nodes if n.type=='NEW_GEOMETRY').outputs['Incoming'],side.inputs[0])
    slope=node('MapRange',-220,-700)
    slope.inputs['From Min'].default_value=.993
    slope.inputs['From Max'].default_value=.872
    slope.inputs['To Max'].default_value=.96
    connect(side.outputs['Value'],slope.inputs[0])
    profile=node('MapRange',-225,-1020)
    profile.inputs['From Min'].default_value=.18
    profile.inputs['From Max'].default_value=.62
    connect(side.outputs['Value'],profile.inputs[0])
    arc=node('Math',0,-795,'MULTIPLY')
    connect(profile.outputs[0],arc.inputs[0])
    connect(slope.outputs[0],arc.inputs[1])
    fade=node('Math',0,-560,'MULTIPLY')
    connect(arc.outputs[0],fade.inputs[0])
    connect(mask.outputs['Fac'],fade.inputs[1])
    weight=node('Math',220,-260,'MULTIPLY')
    connect(w.outputs[0],weight.inputs[0])
    connect(fade.outputs[0],weight.inputs[1])
    tint=node('MixRGB',480,215)
    tint.label='Изгиб челюсти'
    tint.inputs[2].default_value=(*lin('612e2a'),1.)
    e=next(n for n in t.nodes if n.type=='EMISSION')
    connect(weight.outputs[0],tint.inputs[0])
    connect(e.inputs[0].links[0].from_socket,tint.inputs[1])
    connect(tint.outputs[0],e.inputs[0])
    e.location.x=735
    next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL').location.x=945


def strokes():
    """Заострённые штрихи вдоль уже существующих лент волос."""
    t=bpy.data.materials['Naomi • Hair'].node_tree

    def node(kind,x,y):
        n=t.nodes.new('ShaderNode'+kind)
        n.location=(x,y)
        return n

    dist=node('Attribute',-785,-295)
    dist.attribute_name='Filament'
    mask=node('Attribute',-365,-530)
    mask.attribute_name='StrokeWeight'
    ab=node('Math',-562,-295)
    ab.operation='ABSOLUTE'
    line=node('MapRange',-345,-270)
    line.inputs['From Max'].default_value=.79
    line.inputs['To Min'].default_value=.72
    line.inputs['To Max'].default_value=0.
    weight=node('Math',-104,-190)
    weight.operation='MULTIPLY'
    tint=node('MixRGB',176,225)
    tint.label='Штрихи по прядям'
    tint.inputs[2].default_value=(*lin('22112a'),1.)
    em=next(n for n in t.nodes if n.type=='EMISSION')
    for a,b in [(dist.outputs['Fac'],ab.inputs[0]),(ab.outputs[0],line.inputs[0]),
                (mask.outputs['Fac'],weight.inputs[0]),(line.outputs[0],weight.inputs[1]),
                (weight.outputs[0],tint.inputs[0]),(em.inputs[0].links[0].from_socket,tint.inputs[1]),
                (tint.outputs[0],em.inputs[0])]:
        t.links.new(a,b)
    em.location.x=435
    next(n for n in t.nodes if n.type=='OUTPUT_MATERIAL').location.x=676
