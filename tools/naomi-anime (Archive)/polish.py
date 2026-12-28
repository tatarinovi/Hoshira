"""Edge accents, shaded temple behind the fringe and the crescent inlays."""
from math import sin,cos,pi,exp
import bpy
from mathutils import Vector as V

S = 1.73/968


def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3-2*t)


def inlay(side):
    cup=bpy.data.objects['Crescent cup'+('.R' if side<0 else '.L')]
    assert len(cup.data.vertices)==4050
    # Cross sections sweep from the upper horn to the tip facing the neck.
    for v in cup.data.vertices[3840:]:
        i,j=divmod(v.index-3840,10)
        t=i/20
        a=-1.87+t*3.93
        radius=.10+4.45*sin(pi*t)**1.17
        section=pi*j/5
        dx=1.5-(8.25+radius*cos(section))*cos(a)
        dz=(8.25+radius*cos(section))*sin(a)
        dy=16.48-.009*(dx**2+dz**2)+.32*radius*sin(section)
        x=4+side*(36+dx*cos(.85)+dy*sin(.85)-dz*.24)*1.018
        depth=40+dy*cos(.85)-dx*sin(.85)+.21*dz
        v.co=V((x,-depth,982-204-dz))*S
    cup.data.update()


def sculpt():
    for side in (-1,1):
        inlay(side)
    # Bring a lock in front of the far ear and taper the inner corner of the eye.
    for name in ('A2 • inner curl','A2 • pinned fringe','A2 • swept fringe','A2 • temple point',
                 'A2 • brows and lips','A2 • cheeks and jaw','Shoulders'):
        ob=bpy.data.objects[name]
        for v in ob.data.vertices:
            x,y,z=v.co/S
            h=982-z
            if name.endswith('inner curl'):
                a=exp(-((h-121)/24)**2)
                y-=18*a
                x+=5*a
            elif name.endswith("pinned fringe"):
                h+=5*smooth(102,131,h)
                x-=1.4*smooth(101,130,h)
            elif name.endswith("swept fringe"):
                x-=3.9*smooth(50,91,h)*smooth(122,98,h)
                h+=3.8*smooth(80,113,h)
            elif name.endswith("temple point"):
                x-=2.2*smooth(68,111,h)
            elif name.endswith("brows and lips"):
                if x < -36:
                    y+=7*smooth(-36,-47,x)
                elif x>34:
                    x-=1.3*smooth(34,44,x)
            elif name.endswith('cheeks and jaw'):
                x+=.043*x*smooth(117,146,h)*smooth(168,155,h)
            elif name=='Shoulders':
                x*=1+.105*exp(-((h-168)/18)**2)
            v.co=V((x,y,982-h))*S
        ob.data.update()
    # Less saturated tights, golden stitching and pale skin tones in shadow.
    for name,rgb in [('Honey',(.955,.508,.345)),('Oat',(.917,.745,.625)),
                     ('Rib',(.108,.047,.093)),('Mauve',(.424,.171,.383))]:
        tree=bpy.data.materials[name].node_tree
        base=next(n for n in tree.nodes if n.type=='GROUP' and n.node_tree.name=='A2 • Velvet cel')
        base.inputs[0].default_value=(*rgb,1)
    for name in ('Tights.L','Tights.R'):
        ob=bpy.data.objects[name]
        for col in ob.data.color_attributes['Dye'].data:
            r,g,b,a=col.color
            col.color=(r*1.04,g*1.34,b*1.1,a)


def wash():
    # Keep neutral fabric free from shadows cast by the crossed leg.
    group=bpy.data.node_groups['A2 • cloth pigments']
    if not group.nodes.get('Gesture wash'):
        mask=group.nodes.new("ShaderNodeValue")
        mask.name="Gesture wash"
        mask.location=(335,735)
        for f,value in ((181,.24),(211,.97),(241,.24)):
            mask.outputs[0].default_value=value
            mask.outputs[0].keyframe_insert(data_path="default_value",frame=f)
        product=group.nodes.new("ShaderNodeMath")
        product.operation='MULTIPLY'
        product.location=(456,525)
        group.links.new(mask.outputs[0],product.inputs[0])
        group.links.new(group.nodes['Registered fabric'].outputs[0],product.inputs[1])
        mix=next(n for n in group.nodes if n.type=='MIX_SHADER')
        group.links.new(product.outputs[0],mix.inputs[0])


def soften():
    # Keep the tucked ends of the hood behind both lapels.
    hood=bpy.data.objects['Hood • moon']
    for v in hood.data.vertices:
        x,y,z=v.co/S
        end=smooth(27,65,-y)
        x+=end*(14 if x>0 else -14)
        y+=12*end
        v.co=V((x,y,z))*S
    hood.data.update()
    # Cover the distant ear with the inside edge of the bob.
    curl=bpy.data.objects['A2 • inner curl']
    for v in curl.data.vertices:
        x,y,z=v.co/S
        t=exp(-((982-z-122)/16)**2)*smooth(-52,-36,x)
        v.co.x+=t*5.8*S
        v.co.y-=t*3*S
    curl.data.update()
    # A soft, coloured edge on the padded cups, lit from above.
    for name in ('Camisole','Rib','Aubergine','Honey'):
        tree=bpy.data.materials[name].node_tree
        base=next(n for n in tree.nodes if n.type=='GROUP' and n.node_tree.name=='A2 • Velvet cel')
        if tree.nodes.get('Upper rim'):
            continue
        skin=name=='Honey'
        if skin:
            base.inputs[1].default_value=.18
        normal=tree.nodes.new('ShaderNodeNewGeometry')
        normal.location=(-970,180)
        dot=tree.nodes.new('ShaderNodeVectorMath')
        dot.operation='DOT_PRODUCT'
        dot.inputs[1].default_value=(-.41,-.19,.89)
        dot.location=(-765,165)
        tree.links.new(normal.outputs['Normal'],dot.inputs[0])
        ramp=tree.nodes.new('ShaderNodeMapRange')
        ramp.location=(-525,145)
        ramp.inputs[1].default_value=.04 if skin else .29
        ramp.inputs[2].default_value=.97
        ramp.inputs[4].default_value=.4 if skin else .62
        tree.links.new(dot.outputs['Value'],ramp.inputs[0])
        dye=tree.nodes.new('ShaderNodeMixRGB')
        dye.name='Upper rim'
        dye.location=(-240,230)
        dye.inputs[1].default_value=(.82,.367,.258,1) if skin else base.inputs[0].default_value
        dye.inputs[2].default_value=(1.,.778,.587,1) if skin else (.32,.154,.277,1)
        tree.links.new(ramp.outputs[0],dye.inputs[0])
        tree.links.new(dye.outputs[0],base.inputs[0])

def tuck():
    # The piping and the lining disappear into the collar above the zip.
    for name in ('Hood • moon','Open bomber'):
        obj=bpy.data.objects[name]
        for v in obj.data.vertices:
            x,y,z=v.co/S
            h=982-z
            if name=='Open bomber':
                x+=(1 if x>0 else -1)*smooth(243,220,h)*smooth(3,20,-y)*15
            elif x<0:
                x-=8*smooth(20,40,-y)*smooth(258,230,h)
                y+=7*smooth(20,40,-y)
            else:
                x-=6*smooth(32,54,-y)
                y+=6*smooth(35,51,-y)
            v.co=V((x,y,z))*S
        obj.data.update()

def accents():
    # Keep a continuous warm shadow on skin, even in a three-quarter view.
    skin=bpy.data.node_groups['A2 • Velvet cel'].copy()
    skin.name='A2 • Soft skin'
    fill=next(node for node in skin.nodes if node.type=='AMBIENT_OCCLUSION')
    fill.outputs['AO'].links[0].to_node.inputs[0].default_value=.27
    fill.inputs['Distance'].default_value=.019
    bands=next(node for node in skin.nodes if node.type=='VALTORGB')
    ramp=bands.color_ramp
    while len(ramp.elements)>1:
        ramp.elements.remove(ramp.elements[-1])
    ramp.elements[0].color=(.76,.61,.58,1)
    ramp.elements.new(.38).color=(.94,.845,.82,1)
    ramp.elements.new(.85).color=(1.,.992,.985,1)
    ramp.interpolation='EASE'
    for name in ('Blush','Ear','Honey'):
        tree=bpy.data.materials[name].node_tree
        base=next(n for n in tree.nodes if n.type=='GROUP' and n.node_tree.name=='A2 • Velvet cel')
        base.node_tree=skin
    for name in ('Shoulders','Tights.L','Tights.R'):
        mesh=bpy.data.objects[name].data
        dye=mesh.color_attributes['Dye']
        for loop in mesh.loops:
            idx=loop.vertex_index
            x,y,z=mesh.vertices[idx].co/S
            h=982-z
            col=dye.data[loop.index]
            r,g,b,a=col.color
            if name=='Shoulders':
                # Paint the underside of the chin in the neck's rest space.
                gradient=smooth(203,159,h+.22*x)
                warmth=1-.31*gradient
                shade=1-.2*gradient-.105*smooth(228,211,h)
                col.color=(r*shade*1.06,g*shade*warmth,b*shade*warmth,a)
            else:
                # Broad silk sheen on the shin and a darker inside seam.
                angle=(idx%32)*pi/16
                band=exp(-((h-660)/116)**2)
                highlight=max(0.,cos(angle+.2))**3
                if name.endswith('.L'):
                    weight=1+band*(.28+.72*highlight)
                else:
                    weight=1-.55*band*max(0.,cos(angle-.66))
                col.color=(r*weight*1.035,g*weight,b*weight*.94,a)
    lock=bpy.data.objects['A2 • temple point']
    for v in lock.data.vertices:
        height=982-v.co.z/S
        pull=smooth(91,112,height)
        v.co.z+=4.35*pull*S
        v.co.x+=.6*pull*S
    lock.data.update()
    # Extend the folded edge into the shoulder and curl its lower tip inward.
    for suffix in ('.L','.R'):
        lapel=bpy.data.objects['Collar'+suffix]
        for v in lapel.data.vertices:
            x,y,z=v.co/S
            h=982-z
            v.co.y+=S*(smooth(205,243,h)*17+4*smooth(66,88,abs(x)))
            v.co.x+=S*(1 if x>0 else -1)*(smooth(65,88,abs(x))*4-smooth(213,241,h)*4)
        lapel.data.update()
