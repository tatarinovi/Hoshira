"""Привязка независимого рельефа к треугольникам исходной сетки до обводки."""
import bpy


def binding(skin):
    group = bpy.data.node_groups.new('Naomi • Surface attachment', 'GeometryNodeTree')
    group.is_modifier = True
    for io in ('INPUT', 'OUTPUT'):
        group.interface.new_socket(name='Geometry', in_out=io, socket_type='NodeSocketGeometry')
    link = group.links.new

    def node(kind, label, x, y):
        n = group.nodes.new(kind)
        n.label = label
        n.location = x, y
        n.width = 166
        return n

    def attr(name, kind, x, y):
        n = node('GeometryNodeInputNamedAttribute', name, x, y)
        n.data_type = kind
        n.inputs['Name'].default_value = name
        return n.outputs['Attribute']

    def vec(op, a, b, label, x, y):
        n = node('ShaderNodeVectorMath', label, x, y)
        n.operation = op
        link(a, n.inputs[0])
        if b is not None:
            link(b, n.inputs['Scale'] if op == 'SCALE' else n.inputs[1])
        return n.outputs['Value'] if op == 'DOT_PRODUCT' else n.outputs[0]

    info = node('GeometryNodeObjectInfo', 'Деформируемая поверхность', -1600, 660)
    info.transform_space = 'RELATIVE'
    info.inputs['Object'].default_value = skin
    ids = [attr('Anchor.' + key, 'INT', -1600, 150-i*300) for i,key in enumerate('ABC')]
    weights = node('ShaderNodeSeparateXYZ', 'Барицентрические веса', -1360, 1120)
    link(attr('Weights', 'FLOAT_VECTOR', -1600, 1120), weights.inputs[0])
    src = node('NodeGroupInput', 'Редактируемые точки', 20, 1300)
    out = node('NodeGroupOutput', 'Результат', 1970, 1300)
    position = node('GeometryNodeInputPosition', 'Координаты', -1350, 780).outputs[0]
    normal = node('GeometryNodeInputNormal', 'Нормали', -1350, -180).outputs[0]

    def weighted(field, label, y):
        terms = []
        for i, index in enumerate(ids):
            height = y - 285*i
            n = node('GeometryNodeSampleIndex', label + ' / ' + 'ABC'[i], -1070, height)
            n.domain = 'POINT'
            n.data_type = 'FLOAT_VECTOR'
            n.clamp = False
            link(info.outputs['Geometry'], n.inputs['Geometry'])
            link(field, n.inputs['Value'])
            link(index, n.inputs['Index'])
            terms.append(vec('SCALE', n.outputs['Value'], weights.outputs[i], 'Вклад ' + 'ABC'[i], -850, height))
        ab = vec('ADD', *terms[:2], 'A + B', -640, y)
        return vec('ADD', ab, terms[2], label, -435, y-160)

    center = weighted(position, 'Положение опоры', 880)
    axis = vec('NORMALIZE', weighted(normal, 'Направление', -80), None, 'Нормаль тела', -218, -228)
    origin = attr('Base.Point', 'FLOAT_VECTOR', -225, 650)
    rest = attr('Base.Normal', 'FLOAT_VECTOR', -225, 405)
    # Позиция сетки остаётся редактируемой. Переносим смещение центра
    # и поворачиваем нормальную составляющую вместе с изгибом тела.
    moved = vec('SUBTRACT', center, origin, 'Сдвиг', 18, 840)
    delta = vec('SUBTRACT', position, origin, 'Рельеф', 18, 582)
    amount = vec('DOT_PRODUCT', delta, rest, 'Высота рельефа', 243, 573)
    rotation = vec('SUBTRACT', axis, rest, 'Поворот нормали', 234, 114)
    correction = vec('SCALE', rotation, amount, 'Поворот рельефа', 452, 546)
    shift = vec('ADD', moved, correction, 'Общее смещение', 675, 880)
    move = node('GeometryNodeSetPosition', 'Следовать за телом', 890, 1300)
    link(src.outputs[0], move.inputs['Geometry'])
    link(shift, move.inputs['Offset'])
    # Кромка наследует направление поверхности тела, в центре используется
    # реальная нормаль рельефа. При сгибе пересчитываем обе составляющие.
    ramp = attr('RimBlend', 'FLOAT', 724, 316)
    change = vec('SUBTRACT', normal, axis, 'Рельеф над кожей', 474, 46)
    fade = vec('SCALE', change, ramp, 'Сопряжение края', 923, 505)
    joined = vec('ADD', axis, fade, 'Плавный переход', 1140, 724)
    result = vec('NORMALIZE', joined, None, 'Нормали', 1364, 887)
    seam = node('GeometryNodeSetMeshNormal', 'Направление на границе', 1620, 1300)
    seam.mode, seam.domain = 'FREE', 'POINT'
    link(move.outputs['Geometry'], seam.inputs['Mesh'])
    link(result, seam.inputs['Custom Normal'])
    link(seam.outputs[0], out.inputs[0])
    return group
