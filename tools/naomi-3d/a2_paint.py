"""Bind both views to the posed meshes once, independently of the playback camera."""
from array import array
import bpy
from studio import parts, ROOT, S, smooth, SCENE
from rig import GESTURE, FRAMES, A2_FRAMES


def paint_group(image, view):
    tree = bpy.data.node_groups.new("A2 • "+view, "ShaderNodeTree")
    tree.interface.new_socket(name="Sculpt", in_out='INPUT', socket_type='NodeSocketShader')
    tree.interface.new_socket(name="Surface", in_out='OUTPUT', socket_type='NodeSocketShader')

    def node(t, x, y):
        n = tree.nodes.new(t)
        n.location = (x, y)
        return n

    link = tree.links.new
    uv = node("ShaderNodeUVMap", -750, -50)
    uv.uv_map = view
    tex = node("ShaderNodeTexImage", -535, -50)
    tex.image = image
    tex.extension = 'CLIP'
    tex.interpolation = 'Linear'
    link(uv.outputs[0], tex.inputs[0])
    strength = node("ShaderNodeValue", -540, 410)
    strength.name = "Paint strength"
    if view == 'Gesture':
        for frame,value in ((FRAMES+1,0),(GESTURE,1),(A2_FRAMES+1,0)):
            strength.outputs[0].default_value = value
            strength.outputs[0].keyframe_insert(data_path="default_value",frame=frame)
    else:
        strength.outputs[0].default_value = 1
    region = node("ShaderNodeAttribute", -540, 275)
    region.attribute_name = view+' coverage'
    mask = node("ShaderNodeMath", -210, 390)
    mask.operation = 'MULTIPLY'
    link(strength.outputs[0], mask.inputs[0])
    link(region.outputs['Fac'], mask.inputs[1])
    ink = node("ShaderNodeEmission", -205, -30)
    link(tex.outputs[0], ink.inputs[0])
    mix = node("ShaderNodeMixShader", 45, 205)
    link(mask.outputs[0], mix.inputs[0])
    link(node("NodeGroupInput", -200, 190).outputs[0], mix.inputs[1])
    link(ink.outputs[0], mix.inputs[2])
    link(mix.outputs[0], node("NodeGroupOutput", 285, 200).inputs[0])
    return tree


def coverage(name, x, f, z, facing, red, blue, px, py):
    # Work in the original portrait frame. Eyes alone carry irises and
    # lashes so that closing the lids reveals clean skin.
    if name.startswith('Eye'):
        return .9
    if name.startswith('A2 • cheeks'):
        orbit = max(abs(abs(x)-23)/18, abs(z-110.2)/10.5)
        edge = smooth(.34,.78,facing)*smooth(16,35,f)*smooth(64,78,z)
        if z < 104:
            edge *= smooth(90,105,z)
        return (.96*edge*smooth(1,1.48,orbit)*smooth(.43,.64,red)
                *smooth(.87,.75,blue)*smooth(41,32,abs(x)))
    if name.startswith('A2 • brows'):
        if abs(x)>38:
            return .5*smooth(.44,.64,red)*smooth(.83,.66,blue)*smooth(42,47,abs(x))
        if z<101:
            return .55*smooth(.69,.46,red)
        return .94
    if name == 'Lilac slides':
        return 0
    if name == 'Shoulders':
        return (.86*smooth(.25,.68,facing)*smooth(.41,.70,red)
                *smooth(214,190,z)*smooth(169,182,z)*smooth(26,18,abs(x)))
    # Stay off the metal pins and the boundary of the hairline, where
    # the artwork contains both materials in adjacent texels.
    pins = max(abs(px-481-.46*(py-276))/31,abs(py-276)/59)
    edge = smooth(.88,1.24,pins)*smooth(-11,27,f)*smooth(.01,.32,facing)
    # Samples from the 8-bit PNG are sRGB, not linear shading values.
    hair = smooth(.64,.45,red)*smooth(.65,.50,blue)
    if name.endswith("crown sweep"):
        hair = max(hair,smooth(.945,.855,red)*smooth(.94,.82,blue)*smooth(339,299,px))
    if name.endswith("temple point"):
        return 0
    if name.endswith("pinned fringe"):
        hair *= smooth(270,215,py)*smooth(352,397,px)
    if name.endswith("swept fringe"):
        hair *= smooth(370,333,px)*smooth(447,360,py)
    return .91*edge*hair*smooth(636,584,py)


def gesture_coverage(name, x, f, z, facing, red, blue, px, py):
    # The full figure has a darker far eye, a narrower smile and a curl
    # crossing the temple. Keep its extra pigments local to the pose.
    if name.startswith('Eye'):
        return .28
    if name.startswith("A2 • cheeks"):
        jaw = smooth(.22,.68,facing)*smooth(34,24,abs(x))*smooth(11,26,f)
        eye = max(abs(abs(x)-23)/18,abs(z-110.2)/10.7)
        return (.79*jaw*smooth(.98,1.35,eye)*smooth(.33,.51,red)
                *smooth(164,156,z)*smooth(106,122,z))
    if name.startswith("A2 • brows"):
        return .72 if abs(x)<17 and z>126 else 0
    if name.endswith('swept fringe'):
        return .84*smooth(.05,.46,facing)*smooth(.51,.32,red)*smooth(310,267,px)
    if name.endswith('crown sweep'):
        return .45*smooth(.08,.46,facing)*smooth(.67,.44,red)*smooth(274,191,px)*smooth(485,400,py)
    return 0


def apply(camera, view="Portrait"):
    image = bpy.data.images.load(str(ROOT/'Human-A2.png'),check_existing=True)
    if not image.packed_file:
        image.pack()
    tree = paint_group(image,view)
    second = view == "Gesture"
    # Read the source colours at mesh sites only to exclude adjacent
    # features from the transfer. The unmodified sheet is the UV texture.
    pixels = array('f', [0]) * len(image.pixels)
    image.pixels.foreach_get(pixels)
    width, height = image.size
    graph = bpy.context.evaluated_depsgraph_get()
    camera_view = camera.matrix_world.inverted()
    materials = set()
    brush = gesture_coverage if second else coverage
    for obj in parts:
        if obj.users_collection[0].name not in ('01 Face','02 Hair') and obj.name != 'Shoulders':
            continue
        if second and obj.users_collection[0].name != "01 Face" and not obj.name.endswith(("swept fringe", "crown sweep")):
            continue
        mesh = obj.data
        posed = obj.evaluated_get(graph)
        transform = camera_view @ posed.matrix_world
        normals = transform.to_3x3()
        coords = []
        factors = array('f')
        for origin, point in zip(mesh.vertices, posed.data.vertices, strict=True):
            p = (transform @ point.co)/camera.data.ortho_scale
            # The lower-left portrait occupies 720/3054 of the sheet width.
            px, py = 720*(.5+p.x), 720*(.5-p.y)
            if second:
                u, v = (731+px)/5299, 1-py*1.5/5299
            else:
                u, v = (1239+px)/3054, 1-(1044+py)/2036
            coords.append((u,v))
            i = 4*(int(v*height)*width+int(u*width))
            x, y, h = origin.co/S
            facing = (normals @ point.normal).z
            factors.append(brush(obj.name,x,-y,982-h,facing,pixels[i],pixels[i+2],px,56+py))
        if obj.name.startswith('Eye'):
            for poly in mesh.polygons:
                ink = mesh.materials[poly.material_index].name
                if ink == 'Violet glass':
                    continue
                for index in poly.vertices:
                    factors[index] = .39 if ink == 'Plum ink' and not second else 0
        layer = mesh.uv_layers.new(name=view,do_init=False)
        layer.data.foreach_set("uv",array('f',(c for loop in mesh.loops for c in coords[loop.vertex_index])))
        attr = mesh.attributes.new(view+' coverage','FLOAT','POINT')
        attr.data.foreach_set('value',factors)
        materials.update(mesh.materials)
    for mat in materials:
        shader = mat.node_tree
        out = shader.nodes.get('Material Output')
        base = out.inputs[0].links[0].from_socket
        group = shader.nodes.new('ShaderNodeGroup')
        group.node_tree = tree
        group.location = (350+235*second,290)
        out.location.x = 620+235*second
        shader.links.new(base,group.inputs[0])
        shader.links.new(group.outputs[0],out.inputs[0])
