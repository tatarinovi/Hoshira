"""Косы, чулочная вязка и резинка. Один атлас, две упакованные карты."""
from math import tau

import bpy
import numpy as np

BODY = (.024, .467)
SLEEVE = (.516, .852)
RIB = (.902, .982)


def _pack(suffix, data):
    name = 'Afterglow.Knit.' + suffix
    height, width, _ = data.shape
    img = bpy.data.images.new(name, width, height, alpha=False)
    img.colorspace_settings.name = 'Non-Color' if suffix == 'Normal' else 'sRGB'
    rgba = np.ones((height, width, 4), 'f')
    rgba[:, :, :3] = data
    img.pixels.foreach_set(rgba.ravel())
    img.update()
    img.pack()
    return img


def _braid(x, phase):
    """Проекция трёх огибающих нитей со сменой порядка в перекрёстках."""
    z = np.zeros_like(x + phase)
    for i in range(3):
        a = phase + i * tau / 3
        d = (x - np.sin(a)) / (.70 + .18 * np.abs(np.cos(a)))
        top = .85 + .19 * np.cos(a)
        cord = (1 - d**2).clip(0, 1)**.64
        z = np.maximum(z, top * cord - .06 * np.cos(9 * d + .4 * a))
    return z


def textures(size=1024):
    # Координата V растёт от подола к плечу. Строки между полосами
    # не пустуют, чтобы на уменьшенных копиях не появлялась кайма.
    v, u = (
        (np.arange(size, dtype='f')[:, None] + .5) / size,
        (np.arange(size, dtype='f')[None, :] + .5) / size)
    h = np.zeros((size, size), 'f')
    tone = np.ones_like(h)
    for lower, upper, strip, count, rows in [
        (0, .492, BODY, 162, 62), (.492, .878, SLEEVE, 74, 54), (.878, 1., RIB, 176, 13)
    ]:
        region = slice(round(lower * size), round(upper * size))
        t = (v[region] - strip[0]) / (strip[1] - strip[0])
        cell = np.abs((u * count) % 1 - .5) * 2
        h[region] += .065 * np.sin(tau * (t * rows - .53 * cell)) - .053 * np.cos(tau * u * count)
        if strip == BODY:
            x = u % .5 - .25
            for dx, w, step in [(0, .021, 3.14), (-.077, .0105, -4.5), (.077, .0105, 4.5)]:
                q = (x - dx) / w
                cable = _braid(q, tau * step * t)
                mask = np.exp(-((q / 1.9)**8).clip(0, 50))
                h[region] += mask * (1.15 * cable - .23)
                tone[region] += mask * (.42 * cable - .355)
            h[region] += .059 * np.cos(tau * u * 44) * (np.abs(x) > .104)
        elif strip == RIB:
            h[region] += .21 * np.cos(tau * u * 88) - .045 * np.cos(tau * u * 176)
            tone[region] -= .076 * (1 - np.cos(tau * u * 88))
        else:
            h[region] += .047 * np.cos(tau * u * 22)
    h += .022 * np.random.default_rng(420).standard_normal(h.shape, dtype='f')
    dy, dx = np.gradient(h)
    dx[:, 0] = dx[:, -1] = .5 * (h[:, 1] - h[:, -2])
    normals = np.stack([-dx * 2, -dy * 1.7, np.ones_like(dx)], axis=2)
    normals /= np.linalg.norm(normals, axis=2, keepdims=True)
    # Рисованное светотеневое разделение прядей также видно в unlit.
    light = .936 * tone + .18 * h - .64 * dx - .54 * dy
    color = (1.055 * light.clip(.23, 1.)**(1/2.4) - .055)[:, :, None]
    return _pack('Color', color), _pack('Normal', .5 * normals + .5)


def material(name, rgb, maps):
    mat = bpy.data.materials['Naomi • Jersey'].copy()
    mat.name = name
    mat.diffuse_color = (*rgb, 1.)
    tree = mat.node_tree
    def node(kind, x, y):
        n = tree.nodes.new('ShaderNode' + kind)
        n.location = (x, y)
        return n
    def link(a, port, b, dest):
        tree.links.new(a.outputs[port], b.inputs[dest])
    tint = node('MixRGB', -120, 555)
    tint.name = 'Accent'
    tint.label = 'Оттенок ткани'
    tint.blend_type = 'MULTIPLY'
    tint.inputs[0].default_value = 1
    tint.inputs[2].default_value = (1, 1, 1, 1)
    pigment = next(n for n in tree.nodes if n.type == 'VERTEX_COLOR')
    base = pigment.outputs['Color'].links[0].to_node
    link(pigment, 'Color', tint, 1)
    if maps:
        color = node('TexImage', -115, 315)
        normal = node('TexImage', -902, -410)
        color.image, normal.image = maps
        relief = node('NormalMap', -560, -410)
        relief.inputs['Strength'].default_value = .61
        light = next(n for n in tree.nodes if n.type == 'VECT_MATH')
        link(normal, 'Color', relief, 'Color')
        link(relief, 'Normal', light, 0)
        fabric = node('MixRGB', 220, 470)
        fabric.blend_type = 'MULTIPLY'
        fabric.inputs[0].default_value = 1
        link(tint, 'Color', fabric, 1)
        link(color, 'Color', fabric, 2)
        tint = fabric
    link(tint, 'Color', base, 1)
    return mat
