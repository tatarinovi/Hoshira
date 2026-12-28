"""Local fabric tones from A2. Anchor the UVs once, independent of the playback camera."""
import bpy
from array import array


def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3-2*t)


def glaze(img):
    group = bpy.data.node_groups.new('A2 • cloth pigments','ShaderNodeTree')
    group.interface.new_socket(name="Cel",in_out="INPUT",socket_type="NodeSocketShader")
    group.interface.new_socket(name="Surface",in_out="OUTPUT",socket_type="NodeSocketShader")

    def add(kind,x,y):
        node=group.nodes.new(kind)
        node.location=(x,y)
        return node

    uv=add('ShaderNodeUVMap',-690,-140)
    uv.uv_map="Tailoring"
    paint=add('ShaderNodeTexImage',-485,-140)
    paint.image=img
    paint.extension='CLIP'
    group.links.new(uv.outputs[0],paint.inputs[0])
    emission=add('ShaderNodeEmission',-165,-140)
    group.links.new(paint.outputs[0],emission.inputs[0])
    mask=add('ShaderNodeAttribute',-195,270)
    mask.attribute_name='Fabric coverage'
    mix=add('ShaderNodeMixShader',90,125)
    group.links.new(mask.outputs['Fac'],mix.inputs[0])
    group.links.new(add('NodeGroupInput',-180,51).outputs[0],mix.inputs[1])
    group.links.new(emission.outputs[0],mix.inputs[2])
    group.links.new(mix.outputs[0],add('NodeGroupOutput',330,147).inputs[0])
    return group


def weight(name,r,g,b):
    # Reject neighbouring pigments where skin, piping or pleats overlap.
    if name.startswith('Balloon sleeve') or name=='Open bomber':
        return .68*smooth(.52,.75,r)*smooth(.5,.71,g)*smooth(.02,.09,r-b)
    if name=='Scoop tee':
        return .75*smooth(.39,.30,r)*smooth(.12,.19,r)*smooth(.05,.01,g-b)
    if name=='Box pleats':
        return .74*smooth(.06,.13,b-g)*smooth(.48,.57,r)*smooth(.91,.82,r)
    if name.startswith('Tights'):
        return .46*smooth(.46,.35,r)*smooth(.11,.18,r)*smooth(.08,.02,b-r)
    return 0.


def apply(scene,camera,pixel):
    scene.frame_set(211)
    img=bpy.data.images['Human-A2.png']
    width,height=img.size
    assert (width,height)==(1536,1024)
    colors=array('f',[0])*len(img.pixels)
    img.pixels.foreach_get(colors)
    graph=bpy.context.evaluated_depsgraph_get()
    valid={'Jersey','Heather','Oat','Stockings'}
    used=set()
    for ob in scene.objects:
        if ob.type!='MESH' or not ob.name.startswith(('Scoop tee','Balloon sleeve','Open bomber','Box pleats','Tights')):
            continue
        mesh=ob.data
        posed=ob.evaluated_get(graph)
        view=camera.matrix_world.inverted() @ posed.matrix_world
        direction=view.to_3x3()
        coords=[]
        weights=[]
        for v in posed.data.vertices:
            p=view @ v.co/pixel
            x,h=300+p.x,512-p.y
            if ob.name=='Balloon sleeve.R':
                x+=5*smooth(194,152,x)
            if ob.name=='Tights.L':
                x+=5*smooth(675,801,h)
            coords.append((x/width,1-h/height))
            factor=smooth(.04,.51,(direction @ v.normal).z)
            i=4*((height-1-int(h))*width+int(x))
            total=1.
            for off in (0,-2,2,-2*width,2*width):
                idx = i+off*4
                total=min(total,weight(ob.name,colors[idx],colors[idx+1],colors[idx+2]))
            weights.append(total*factor)
        layer = mesh.uv_layers.get('Tailoring') or mesh.uv_layers.new(name='Tailoring',do_init=False)
        layer.data.foreach_set("uv",array('f',(c for loop in mesh.loops for c in coords[loop.vertex_index])))
        cover = mesh.attributes.get('Fabric coverage') or mesh.attributes.new('Fabric coverage','FLOAT','POINT')
        cover.data.foreach_set("value",array('f',weights))
        for mat in mesh.materials:
            if mat.name in valid:
                used.add(mat)
    group=bpy.data.node_groups.get('A2 • cloth pigments') or glaze(img)
    for mat in used:
        tree=mat.node_tree
        if tree.nodes.get("Woven colour"):
            continue
        out=tree.nodes['Material Output']
        layer=tree.nodes.new('ShaderNodeGroup')
        layer.node_tree=group
        layer.name='Woven colour'
        layer.location=(360,290)
        out.location.x=620
        tree.links.new(out.inputs[0].links[0].from_socket,layer.inputs[0])
        tree.links.new(layer.outputs[0],out.inputs[0])


def filter_edges():
    """Suppress other materials inside the footprint of a coarse triangle."""
    group=bpy.data.node_groups['A2 • cloth pigments']
    if not any(n.name=='Registered fabric' for n in group.nodes):
        group.interface.new_socket(name="Low",in_out="INPUT",socket_type="NodeSocketFloat")
        group.interface.new_socket(name="High",in_out="INPUT",socket_type="NodeSocketFloat")
        inp=next(n for n in group.nodes if n.type=='GROUP_INPUT')
        tex=next(n for n in group.nodes if n.type=='TEX_IMAGE')
        attr=next(n for n in group.nodes if n.type=='ATTRIBUTE')
        mix=next(n for n in group.nodes if n.type=='MIX_SHADER')
        sep=group.nodes.new("ShaderNodeSeparateColor")
        sep.location=(-350,575)
        group.links.new(tex.outputs[0],sep.inputs[0])
        last=attr.outputs['Fac']
        for j,op in enumerate(('GREATER_THAN','LESS_THAN')):
            gate=group.nodes.new('ShaderNodeMath')
            gate.operation=op
            gate.location=(-160,740-j*180)
            group.links.new(sep.outputs[0],gate.inputs[0])
            group.links.new(inp.outputs[j+1],gate.inputs[1])
            product=group.nodes.new("ShaderNodeMath")
            product.operation='MULTIPLY'
            product.location=(55+j*185,460)
            group.links.new(gate.outputs[0],product.inputs[0])
            group.links.new(last,product.inputs[1])
            last=product.outputs[0]
        product.name="Registered fabric"
        group.links.new(last,mix.inputs[0])
    for name,lo,hi in [('Heather',.205,.716),('Stockings',.006,.17),
                       ('Oat',.355,1.01),('Jersey',.007,.102)]:
        node=bpy.data.materials[name].node_tree.nodes["Woven colour"]
        node.inputs[1].default_value=lo
        node.inputs[2].default_value=hi
