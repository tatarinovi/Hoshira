"""Сверка открытой копии с Body 02 без сохранения изменений в .blend.

local/b anatomy/master.blend -P scripts/layer_invariants.py -- local/invariants.json
"""
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np

BASE = Path(__file__).resolve().parents[1] / 'checkpoints/body02/master.blend'
DIGEST = '5aacfff04e7a4986df308c7535212348cc4d401ecfa87a5e4aa819b4ba682bc4'
LAYER = '08 Anatomy detail'


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(',', ':')).encode()).hexdigest()


def name(item):
    return item.name if item is not None else None


def settings(item):
    # Не сравниваем вычисляемые поля (время исполнения, адреса, счётчики ссылок).
    result = {}
    for prop in item.bl_rna.properties:
        if prop.is_readonly or prop.identifier == 'tag':
            continue
        value = getattr(item, prop.identifier)
        if prop.type == 'POINTER':
            value = name(value)
        elif getattr(prop, 'is_array', False):
            value = tuple(value)
        result[prop.identifier] = value
    return result


def node_graph(tree):
    """Кроме имени группы важны её связи, параметры и цвета внутри узлов."""
    if tree is None:
        return None
    nodes = {}
    for node in tree.nodes:
        sockets = [(s.identifier, settings(s).get('default_value'))
                   for s in (*node.inputs, *node.outputs)]
        ramp = None
        if node.type == 'VALTORGB':
            ramp = (settings(node.color_ramp), [settings(e) for e in node.color_ramp.elements])
        nodes[node.name] = (node.bl_idname, settings(node), sockets, ramp)
    links = sorted((l.from_node.name, l.from_socket.identifier, l.to_node.name,
                    l.to_socket.identifier, l.is_muted) for l in tree.links)
    return digest((nodes, links))


def modifier(mod):
    data = settings(mod)
    if mod.type == 'NODES':
        data['inputs'] = {k: v.to_dict() for k, v in mod.properties.inputs.items()}
        data['graph'] = node_graph(mod.node_group)
    return mod.type, data


def buffer_hash(items, prop, width, dtype):
    values = np.empty(len(items) * width, dtype)
    items.foreach_get(prop, values)
    return hashlib.sha256(values).hexdigest()


def mesh_data(obj):
    mesh = obj.data
    # В атрибутах Blender 5 хранятся также координаты, индексы рёбер, углы,
    # UV и слои цвета. Неизвестный тип атрибута останавливает проверку.
    formats = {'FLOAT_VECTOR': ('vector', 3, 'f'), 'FLOAT2': ('vector', 2, 'f'),
               'FLOAT_COLOR': ('color', 4, 'f'), 'FLOAT': ('value', 1, 'f'),
               'BOOLEAN': ('value', 1, '?'), 'INT': ('value', 1, 'i'),
               'INT32_2D': ('value', 2, 'i')}
    for attr in mesh.attributes:
        key = '/'.join((attr.name, attr.domain, attr.data_type))
        yield key, buffer_hash(attr.data, *formats[attr.data_type])
    yield 'faces', buffer_hash(mesh.polygons, 'loop_start', 1, 'i')
    yield 'layers', ([a.name for a in mesh.attributes], name(mesh.uv_layers.active),
                     [a.name for a in mesh.uv_layers if a.active_render],
                     name(mesh.color_attributes.active_color), mesh.color_attributes.render_color_index,
                     mesh.has_custom_normals, name(mesh.shape_keys))
    yield 'materials', [(s.link, name(s.material)) for s in obj.material_slots]
    yield 'groups', [(g.name, g.lock_weight) for g in obj.vertex_groups]
    if obj.vertex_groups:
        yield 'weights', digest([(v.index, g.group, g.weight)
                                 for v in mesh.vertices for g in v.groups])


def snapshot(obj):
    parts = dict(
        object=(obj.type, name(obj.data), dict(obj.items()), tuple(obj.color),
                obj.hide_render, obj.hide_viewport, obj.hide_select,
                sorted(c.name for c in obj.users_collection)),
        transform=(name(obj.parent), obj.parent_type, obj.parent_bone, obj.rotation_mode,
                   tuple(obj.location), tuple(obj.rotation_euler), tuple(obj.rotation_quaternion),
                   tuple(obj.rotation_axis_angle), tuple(obj.scale), tuple(obj.delta_location),
                   tuple(obj.delta_rotation_euler), tuple(obj.delta_rotation_quaternion),
                   tuple(obj.delta_scale), [tuple(row) for row in obj.matrix_parent_inverse]),
        modifiers=[modifier(m) for m in obj.modifiers],
        constraints=[c.type for c in obj.constraints], animated=obj.animation_data is not None)
    if obj.type == 'MESH':
        parts.update(mesh_data(obj))
    elif obj.type == 'CAMERA':
        parts['camera'] = (settings(obj.data), settings(obj.data.dof), settings(obj.data.stereo))
    elif obj.type == 'ARMATURE':
        parts['bones'] = [(settings(b), name(b.parent), tuple(b.head_local), tuple(b.tail_local),
                           [tuple(row) for row in b.matrix_local]) for b in obj.data.bones]
        parts['pose'] = [(p.name, tuple(p.location), tuple(p.scale), p.rotation_mode,
                          tuple(p.rotation_quaternion), tuple(p.rotation_euler)) for p in obj.pose.bones]
    return parts


def run(path):
    if hashlib.sha256(BASE.read_bytes()).hexdigest() != DIGEST:
        raise ValueError('Изменилась контрольная копия Body 02')
    scene = bpy.context.scene
    errors = []
    if set(scene.objects) != set(bpy.data.objects) or len(set(scene.objects.keys())) != len(scene.objects):
        errors.append('Есть объекты вне основной сцены или повторяющиеся имена')
    with bpy.data.libraries.load(str(BASE), link=True) as (src, dst):
        dst.scenes = src.scenes
    reference, = dst.scenes
    old = {o.name: snapshot(o) for o in reference.objects}
    new = {o.name: snapshot(o) for o in scene.objects if o.name in old}
    added = [o for o in scene.objects if o.name not in old]
    for key in sorted(old):
        if key not in new:
            errors.append('Нет объекта ' + key)
        elif old[key] != new[key]:
            fields = sorted(k for k in old[key].keys() | new[key].keys()
                            if old[key].get(k) != new[key].get(k))
            errors.append(key + ' — ' + ', '.join(fields))
    for obj in added:
        if [c.name for c in obj.users_collection] != [LAYER]:
            errors.append('Неверная коллекция ' + obj.name)
    if name(reference.camera) != name(scene.camera):
        errors.append('Изменилась активная камера')
    for c in reference.collection.children:
        current = scene.collection.children.get(c.name)
        if not current or (c.hide_viewport, c.hide_render) != (current.hide_viewport, current.hide_render):
            errors.append('Изменилась коллекция ' + c.name)
    materials = {slot.material for o in reference.objects for slot in o.material_slots if slot.material}
    for mat in sorted(materials, key=name):
        current = bpy.data.materials.get((mat.name, None))
        if (not current or tuple(current.diffuse_color) != tuple(mat.diffuse_color)
                or node_graph(current.node_tree) != node_graph(mat.node_tree)):
            errors.append('Изменился материал ' + mat.name)
    report = dict(checkpoint=DIGEST, objects=len(old), added=len(added),
                  meshes=sum(o.type == 'MESH' for o in reference.objects),
                  cameras=sum(o.type == 'CAMERA' for o in reference.objects),
                  before=digest(old), after=digest(new), errors=errors)
    path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    if errors:
        raise ValueError(errors)


if __name__ == '__main__':
    run(Path(sys.argv[sys.argv.index('--') + 1]))
