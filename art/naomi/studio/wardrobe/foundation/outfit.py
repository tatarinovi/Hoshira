"""Постоянный слой гардероба по выкройке листа №7."""
import bpy
import numpy as np

from master.eclipse.naomi_eclipse import arr, lin

COLLECTION = '16 Basics'


def build(rig):
    """Переносим только трикотаж с UV и весами, не подключая коллекцию примерки."""
    source = bpy.data.objects['Fit.Briefs']
    if source.parent != rig or COLLECTION in bpy.data.collections:
        raise ValueError('Нужна копия RC5.1 без ранее добавленного слоя Basics')
    group = bpy.data.collections.new(COLLECTION)
    bpy.context.scene.collection.children.link(group)
    briefs = source.copy()
    briefs.data = source.data.copy()
    briefs.name = briefs.data.name = 'Basics.Briefs'
    briefs['kind'] = 'Basics.Jersey'
    group.objects.link(briefs)
    # Между слоями не нужен наружный ободок поверх прилегающих шорт.
    briefs.modifiers.remove(briefs.modifiers['Ink'])
    mat = source.data.materials[0].copy()
    mat.name = 'Basics • Plum'
    mat.diffuse_color = (*lin('422c50'), 1.)
    briefs.data.materials.clear()
    briefs.data.materials.append(mat)
    pigment = briefs.data.color_attributes['Pigment'].data
    rgba = arr(pigment, 'color', 4)
    rgba[:, :3] *= lin('422c50')/lin('523a5c')
    pigment.foreach_set('color', rgba.ravel())
    bpy.context.view_layer.update()
    return group


def adjust_lining():
    """Только на копии гардероба. Выравнивает ткань на стыке клиньев Eclipse."""
    lining = bpy.data.objects['Eclipse.Skirt.Lining']
    pigment = lining.data.color_attributes['Pigment'].data
    rgba = arr(pigment, 'color', 4)
    rgba[:, :3] = .87*lin('503e58')
    pigment.foreach_set('color', rgba.ravel())
    lining.data.update()
