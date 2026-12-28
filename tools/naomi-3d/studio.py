"""Shared mesh vocabulary for Naomi. Coordinates are pixels of Haori.png.

x is measured from her centre, depth towards the viewer, height from the
top of the reference. Meshes and joint locations are exported in metres.
"""
from math import cos, sin, pi, sqrt, exp
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector as V

S = 1.73 / 968
TAU = 2 * pi
ROOT = Path(__file__).parent
SCENE = bpy.context.scene
materials = {}
parts = []
groups = {}
side = {1: ".L", -1: ".R"}


def world(p):
    return V((p[0], -p[1], 982 - p[2])) * S


def clamp(t):
    return min(1., max(0., t))


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def curve(keys, divisions=3):
    """Local cubic interpolation through silhouette landmarks."""
    result = []
    for i in range(len(keys) - 1):
        a, b = keys[max(0, i-1)], keys[i]
        c, d = keys[i+1], keys[min(i+2, len(keys)-1)]
        for j in range(divisions):
            t = j / divisions
            result.append(tuple(y + .5 * t * ((z-x) + t * (2*x - 5*y + 4*z - w
                                + t * (3*y - x - 3*z + w))) for x, y, z, w in zip(a, b, c, d)))
    return result + [keys[-1]]


def srgb(code):
    return tuple(((c / 255 + .055) / 1.055) ** 2.4 if c > 10 else c / (255 * 12.92)
                 for c in bytes.fromhex(code))


def paint(name, code, rough=.55, metal=0, sheen=.26, *, tint=False):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    mat.diffuse_color = (*srgb(code), 1)
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    bsdf.inputs['Base Color'].default_value = mat.diffuse_color
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    bsdf.inputs['Specular IOR Level'].default_value = sheen
    if tint:
        node = tree.nodes.new('ShaderNodeVertexColor')
        node.location = (-400, 300)
        node.layer_name = 'Dye'
        tree.links.new(node.outputs['Color'], bsdf.inputs['Base Color'])
    materials[name] = mat


def palette():
    paint("Porcelain", "ffdbc7", .72, sheen=.11)
    paint("Rose", "e89487", .64, sheen=.1)
    paint("Plum ink", "211122", .75, sheen=.03)
    paint("Aubergine", "352035", .55, sheen=.21)
    paint("Bob", "472c46", .64, sheen=.038, tint=True)
    paint("Velvet", "402639", .66, sheen=.13, tint=True)
    paint("Camisole", "372338", .72, sheen=.15)
    paint("Nail", "f1af9f", .31)
    paint("Silk", "b77eb7", .47, sheen=.32)
    paint("Moonlight", "f0b8ee", .38, .16)
    paint("Iris metal", "d484e4", .47, .20)
    paint("Lining", "814680", .55)
    paint("Shorts", "362138", .76, sheen=.12)
    paint("Cuffs", "482d46", .66, sheen=.12)
    paint("Stockings", "55344b", .72, sheen=.18, tint=True)
    paint("Sole", "261b2e", .65, sheen=.18)
    paint("Leather", "422639", .42, sheen=.30)
    paint("Silver", "dfd3e7", .29, .7)
    paint("Graphite", "38323e", .33, .28)
    paint("Cushion", "201c28", .64)


def collection(name):
    if name not in groups:
        groups[name] = bpy.data.collections.new(name)
        SCENE.collection.children.link(groups[name])
    return groups[name]


def weights(bone, p):
    w = bone(*p) if callable(bone) else bone
    return {w: 1} if isinstance(w, str) else w


def blend(a, b, t):
    return {a: 1 - t, b: t}


class Surface:
    """One editable object with optional colour and armature weights."""
    def __init__(self, name, category, bone):
        self.name = name
        self.category = category
        self.bone = bone
        self.xyz = []
        self.faces = []
        self.inks = []
        self.tint = {}
        self.bind = {}

    def point(self, p, *, color=None, bone=None):
        i = len(self.xyz)
        self.xyz.append(world(p))
        if color is not None:
            self.tint[i] = color
        for name, value in weights(bone or self.bone, p).items():
            if value > .00001:
                self.bind.setdefault((name, round(value, 5)), []).append(i)
        return i

    def face(self, verts, paint):
        self.faces.append(tuple(verts))
        self.inks.append(paint)

    def bridge(self, start, end, ink, loop=True):
        for j in range(len(start) if loop else len(start)-1):
            k = (j+1) % len(start)
            self.face((start[j], end[j], end[k], start[k]), ink(j) if callable(ink) else ink)

    def grid(self, rows, ink, loop=True, caps=True):
        for i in range(len(rows)-1):
            self.bridge(rows[i], rows[i+1], ink(i) if callable(ink) else ink, loop)
        if caps:
            self.face(rows[0], self.inks[-1])
            self.face(rows[-1][::-1], self.inks[-1])

    def finish(self, closed=True):
        m = bpy.data.meshes.new(self.name)
        m.from_pydata(self.xyz, [], self.faces)
        m.update()
        order = list(dict.fromkeys(self.inks))
        for k in order:
            m.materials.append(materials[k])
        for f, ink in zip(m.polygons, self.inks):
            f.material_index = order.index(ink)
            f.use_smooth = True
        if closed:
            bm = bmesh.new()
            bm.from_mesh(m)
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            bm.to_mesh(m)
            bm.free()
        if self.tint:
            # glTF multiplies COLOR_0 into every submaterial. Neutral corners
            # keep the lining, eyeliner and silk trim independent of the dye.
            dye = m.color_attributes.new(name="Dye", type='BYTE_COLOR', domain='CORNER')
            dyed = {i for i,mat in enumerate(m.materials)
                    if any(n.type == "VERTEX_COLOR" for n in mat.node_tree.nodes)}
            for poly in m.polygons:
                for k in poly.loop_indices:
                    rgb = self.tint[m.loops[k].vertex_index] if poly.material_index in dyed else (1.,1.,1.)
                    dye.data[k].color = (*rgb, 1)
        ob = bpy.data.objects.new(self.name, m)
        collection(self.category).objects.link(ob)
        for (name, value), indices in self.bind.items():
            g = ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)
            g.add(indices, value, 'REPLACE')
        parts.append(ob)
        return ob


def loft(mesh, keys, ink, count=24, div=2, modify=None, dye=None, power=1):
    # Cross sections (height, centre x, centre depth, half width, half depth).
    rows = []
    for h, x, y, rx, ry in curve(keys, div):
        ring = []
        for j in range(count):
            a = j * TAU / count
            def signed(u):
                return abs(u)**power * (-1 if u < 0 else 1)
            p = (x + rx*signed(sin(a)), y + ry*signed(cos(a)), h)
            if modify:
                p = modify(p, a)
            ring.append(mesh.point(p, color=dye(h, a) if dye else None))
        rows.append(ring)
    mesh.grid(rows, ink)


def tube(mesh, points, ink, divisions=2, sides=8, flat=1., axis=(0, 1, 0)):
    # Parallel transport of a rounded or flattened cross section.
    path = curve(points, divisions)
    ring_axis = V(axis)
    rows = []
    for i, (*p, radius) in enumerate(path):
        d = (V(path[min(i+1, len(path)-1)][:3]) - V(path[max(0, i-1)][:3])).normalized()
        r = d.cross(ring_axis)
        if r.length < .0001:
            r = d.orthogonal()
        r.normalize()
        ring_axis = r.cross(d).normalized()
        rows.append([mesh.point(V(p) + max(.03, radius) * (r*cos(j*TAU/sides)
                     + ring_axis*flat*sin(j*TAU/sides))) for j in range(sides)])
    mesh.grid(rows, ink)


def ellipsoid(mesh, origin, radii, ink, n=16, m=9, tilt=0.):
    rows = []
    for i in range(m+1):
        b = ((i/m)-.5) * (pi-.045)
        ring = []
        for j in range(n):
            a = j * TAU/n
            x = sin(a)*radii[0]*cos(b)
            y = cos(a)*radii[1]*cos(b)
            ring.append(mesh.point((origin[0] + x*cos(tilt)-y*sin(tilt),
                                    origin[1] + y*cos(tilt)+x*sin(tilt), origin[2]+sin(b)*radii[2])))
        rows.append(ring)
    mesh.grid(rows, ink)


def shade(color, factor):
    return tuple(clamp(c*factor) for c in color)
