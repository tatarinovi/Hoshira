"""Camera-independent diffuse bands over the existing local dye and UV layers."""
import bpy

# Artist colours in sRGB. The reference has warm ivory, not grey fleece.
SWATCH = {
    "Oat":"f3dece", "Sand":"c5a794", "Canvas":"fff0e3", "Heather":"c2a0bf",
    "Pleat":"997595", "Jersey":"493343", "Seam":"604256", "Rib":"583953",
    "Lavender":"ca9bd1", "Milk":"ffdebd", "Honey":"ffcab2", "Mauve":"98568d",
    "Gold":"f3a043", "Camisole":"382138", "Aubergine":"382039",
}


def rgb(code):
    return (*[((c / 255 + .055) / 1.055) ** 2.4 for c in bytes.fromhex(code)], 1)


def ink():
    group = bpy.data.node_groups.new('A2 • Velvet cel', 'ShaderNodeTree')
    group.interface.new_socket(name="Pigment", in_out='INPUT', socket_type='NodeSocketColor')
    group.interface.new_socket(name="Ink", in_out='INPUT', socket_type='NodeSocketFloat')
    group.interface.new_socket(name="Surface", in_out='OUTPUT', socket_type='NodeSocketShader')

    def add(kind, x, y):
        node = group.nodes.new(('Node' if kind.startswith('Group') else 'ShaderNode')+kind)
        node.location = (x,y)
        return node

    pigment = add('GroupInput', -860, 455)
    normal = add('NewGeometry', -1040, 130)
    light = add('VectorMath', -830, 130)
    light.operation = 'DOT_PRODUCT'
    light.inputs[1].default_value = (.38,-.748,.54)
    group.links.new(normal.outputs['Normal'],light.inputs[0])
    bands = add('ValToRGB',-605,120)
    ramp = bands.color_ramp
    ramp.elements.remove(ramp.elements[1])
    for step, tone in [(0,'bba7b6'),(.05,'c6b0ba'),(.09,'ddccd2'),
                       (.43,'e4d7da'),(.47,'faf1ef'),(.82,'fffafa'),(.85,'ffffff')]:
        (ramp.elements[0] if not step else ramp.elements.new(step)).color = rgb(tone)
    group.links.new(light.outputs['Value'],bands.inputs['Fac'])

    def multiply(left, right, x, y, amount):
        mix = add('MixRGB', x, y)
        mix.blend_type = 'MULTIPLY'
        group.links.new(left, mix.inputs[1])
        group.links.new(right, mix.inputs[2])
        mix.inputs[0].default_value = amount
        return mix.outputs[0]

    base = multiply(pigment.outputs[0],bands.outputs[0],-275,395,.88)
    contact = add('AmbientOcclusion',-280,121)
    contact.inputs['Distance'].default_value = .044
    contact.samples = 4
    fill = multiply(base,contact.outputs['AO'], -65,375,.69)
    edge = add('LayerWeight', -280,-125)
    edge.inputs['Blend'].default_value = .5
    rim = add('MapRange',-60,-107)
    group.links.new(edge.outputs['Facing'],rim.inputs[0])
    rim.inputs[1].default_value = .77
    rim.inputs[2].default_value = .94
    amount = add('Math',148,-10)
    amount.operation = 'MULTIPLY'
    group.links.new(rim.outputs[0],amount.inputs[0])
    group.links.new(pigment.outputs[1],amount.inputs[1])
    outline = add('MixRGB',356,265)
    group.links.new(amount.outputs[0],outline.inputs[0])
    group.links.new(fill,outline.inputs[1])
    outline.inputs[2].default_value = rgb("281629")
    emit = add('Emission',562,265)
    group.links.new(outline.outputs[0],emit.inputs[0])
    group.links.new(emit.outputs[0],add("GroupOutput",762,265).inputs[0])
    return group


def apply():
    group = ink()
    for mat in bpy.data.materials:
        tree = mat.node_tree
        bsdf = tree.nodes.get("Principled BSDF") if tree else None
        if not bsdf:
            continue
        if mat.name in SWATCH:
            mat.diffuse_color = rgb(SWATCH[mat.name])
        tone = tree.nodes.new("ShaderNodeGroup")
        tone.node_tree = group
        tone.location = (0,295)
        source = bsdf.inputs["Base Color"]
        if source.is_linked:
            tree.links.new(source.links[0].from_socket, tone.inputs[0])
        else:
            tone.inputs[0].default_value = mat.diffuse_color
        tone.inputs[1].default_value = .75
        if mat.name in ('Blush','Ear','Honey','Barrette','Canvas','Milk','Porcelain'):
            tone.inputs[1].default_value = .46
        if mat.name in ('Violet glass','Tint','Smile','Lower lip','Blossom','Glint','Brow'):
            tone.inputs[1].default_value = .08
        for line in list(bsdf.outputs[0].links):
            tree.links.new(tone.outputs[0],line.to_socket)
        tree.nodes.remove(bsdf)
