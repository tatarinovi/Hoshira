"""Общие координаты эскизов в мм. В файле Blender одна единица равна метру."""
import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
VIEWS = (0, 45, 90, 135, 180, -90, -45)
CENTER = Vector((0, 0, -.033))
FRAME = .434
PAINT = 'Pigment'


def lin(c):
    if isinstance(c, str):
        c = bytes.fromhex(c.lstrip('#'))
    return tuple(((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in c[:3])


def collection(name):
    if name not in bpy.data.collections:
        coll = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(coll)
    return bpy.data.collections[name]


def material(kind):
    name = 'Naomi • ' + kind
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*lin(dict(Skin='ffcab6', Hair='59375f', Ear='ffbea6',
                                  Cat='653f6d', Eye='784882').get(kind, '382336')),1)
    tree = mat.node_tree
    tree.nodes.clear()

    def node(key, x, y):
        n = tree.nodes.new('ShaderNode'+key)
        n.location = x,y
        return n
    link = tree.links.new
    geo = node('NewGeometry', -1050, 100)
    pigment = node('VertexColor', -320, 470)
    pigment.layer_name = PAINT
    color = pigment.outputs['Color']
    if kind in ('Skin','Ear','Hair','Cat'):
        skin = kind in ('Skin','Ear')
        key = node('VectorMath', -830, 210)
        key.operation = 'DOT_PRODUCT'
        key.inputs[1].default_value = (-.21,-.61,.765) if skin else (-.39,-.45,.806)
        key.label = 'Направление света'
        link(geo.outputs['Normal'],key.inputs[0])
        light = node('MapRange',-600, 210)
        light.inputs['From Min'].default_value = -1
        link(key.outputs['Value'], light.inputs[0])
        ramp = node('ValToRGB',-380,160)
        ramp.label = 'Мягкая граница тени'
        stops = [(.05,(.78,.51,.45)),(.198,(.89,.70,.64)),(.246,(.93,.847,.79)),
                 (.58,(1,1,1)), (1,(1.02,1.035,1.05))] if skin else [
                     (.02,(.52,.43,.56)),(.39,(.66,.57,.69)),(.45,(.89,.86,.94)),
                     (.9,(1.07,1.065,1.1))]
        ramp.color_ramp.elements.remove(ramp.color_ramp.elements[-1])
        for i,(pos,shade) in enumerate(stops):
            e = ramp.color_ramp.elements.new(pos) if i else ramp.color_ramp.elements[0]
            e.position, e.color = pos, (*shade,1)
        link(light.outputs[0],ramp.inputs[0])
        mix = node('MixRGB',-50,310)
        mix.blend_type = 'MULTIPLY'
        mix.inputs[0].default_value = 1
        link(color,mix.inputs[1])
        link(ramp.outputs[0],mix.inputs[2])
        color = mix.outputs[0]
    em = node('Emission',200,300)
    link(color,em.inputs[0])
    out = node('OutputMaterial',450,300)
    link(em.outputs[0],out.inputs[0])
    return mat


def mesh(name, verts, faces, colors, uvs, kind):
    """colors: один #RRGGBB или список #RRGGBB / sRGB 0..255 по вершинам."""
    data = bpy.data.meshes.new(name)
    points = np.asarray(verts,dtype=float).reshape(-1,3)
    assert np.isfinite(points).all()
    data.from_pydata((points*.001).tolist(), [], faces)
    data.update()
    obj = bpy.data.objects.new(name,data)
    group = dict(Hair='03 Hair',Cat='04 Cat ears',Skin='01 Anatomy',
                 Ear='01 Anatomy').get(kind,'02 Features')
    collection(group).objects.link(obj)
    obj['kind'] = kind
    data.materials.append(material(kind))
    data.polygons.foreach_set('use_smooth', np.ones(len(data.polygons),dtype=bool))
    attr = data.color_attributes.new(name=PAINT,type='FLOAT_COLOR',domain='POINT')
    if isinstance(colors,str):
        rgb = np.tile(lin(colors),(len(points),1))
    else:
        rgb = np.array([lin(c) for c in colors])
    rgba = np.ones((len(points),4),dtype='f')
    rgba[:,:3] = rgb
    attr.data.foreach_set('color',rgba.ravel())
    data.color_attributes.active_color = attr
    ids = np.empty(len(data.loops),dtype='i')
    data.loops.foreach_get('vertex_index', ids)
    uv = data.uv_layers.new(name='Atelier')
    coords = np.asarray(uvs,dtype='f')
    if len(coords)==len(points):
        coords=coords[ids]
    assert coords.shape == (len(ids),2) and np.isfinite(coords).all(), name
    uv.data.foreach_set('uv',coords.ravel())
    return obj


def frame(scene,angle):
    cam = bpy.data.cameras.new(f'Portrait {angle:+04d}')
    cam.type = 'ORTHO'
    cam.ortho_scale = FRAME
    cam.clip_start = .01
    obj = bpy.data.objects.new(cam.name,cam)
    collection('05 Cameras').objects.link(obj)
    a = math.radians(angle)
    obj.location = CENTER + Vector((math.sin(a),-math.cos(a),0))*1.8
    obj.rotation_euler = (CENTER-obj.location).to_track_quat('-Z','Y').to_euler()
    obj['angle'] = angle
    return obj


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.name='Naomi • Portrait'
    sc.render.engine='CYCLES'
    sc.cycles.device='CPU'
    sc.cycles.samples=18
    sc.cycles.max_bounces=1
    sc.cycles.transparent_max_bounces=48
    sc.cycles.use_denoising=False
    sc.cycles.use_adaptive_sampling=False
    sc.render.resolution_x = sc.render.resolution_y = 1080
    sc.render.resolution_percentage=100
    sc.view_settings.view_transform = 'Standard'
    sc.render.image_settings.file_format='PNG'
    sc.render.image_settings.color_mode='RGB'
    sc.render.film_transparent=False
    sc.render.use_file_extension=True
    sc.render.dither_intensity=0
    sc.render.image_settings.compression=45
    sc.world=bpy.data.worlds.new('Iris')
    sc.world.use_nodes=True
    bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND')
    bg.inputs[0].default_value=(*lin('e4def4'),1)
    for a in (*VIEWS,31,-31):
        obj = frame(sc,a)
        if not a:
            sc.camera=obj
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            s=area.spaces.active
            s.region_3d.view_perspective='CAMERA'
            s.region_3d.view_camera_zoom=14
            s.region_3d.view_distance=.62
            s.region_3d.view_location=CENTER
            s.clip_start=.001
            s.overlay.show_overlays=False
            s.shading.color_type='VERTEX'
    return sc
