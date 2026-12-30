"""Нативные рендеры сохранённой сцены без изменения исходника."""
import sys
from pathlib import Path
import bpy
sys.path.insert(0,str(Path(__file__).resolve().parent))
from studio import VIEWS, lin
args=sys.argv[sys.argv.index('--')+1:]
dest,mode,size=args[:3]
style=mode
zone=''
if '-' in mode:
    zone,mode=mode.split('-')
    assert zone in ('root','chin','lash','mouth','side')
    assert mode in ('toon','bare','clean','flat','clay','volume','ao','normal')
    # Убираем также дорисованный сгиб челюсти, если он есть в старой сцене.
    if mode in ('clean','flat'):
        for ob in bpy.context.scene.objects:
            ink=ob.modifiers.get('Ink')
            if ink:
                ink.show_render=False
        for node in bpy.data.materials['Naomi • Skin'].node_tree.nodes:
            if node.label=='Изгиб челюсти':
                node.mute=True
                node.id_data.links.new(node.inputs[1].links[0].from_socket,
                    next(n for n in node.id_data.nodes if n.type=='EMISSION').inputs[0])
        mode='bare' if mode=='clean' else 'toon'
    if mode in ('volume','ao','normal'):
        mode='base' if zone=='lash' else 'anatomy'

if mode=='sculpt':
    mode='anatomy'
angles=list(map(int,args[3:])) or VIEWS
sc=bpy.context.scene
sc.render.resolution_x=sc.render.resolution_y=int(size)
sc.cycles.samples=20 if int(size)>=960 or int(size)<240 else 8
if mode=='ears':
    bpy.data.collections['04 Cat ears'].hide_render=False
if mode in ('base','bare','anatomy','wire','relief'):
    bpy.data.collections['03 Hair'].hide_render=True
    if mode in ('anatomy','wire','relief'):
        bpy.data.collections['02 Features'].hide_render=True
        for obj in sc.objects:
            if obj.name.startswith('Eye.'):
                obj.hide_render=True
    if mode=='bare':
        for obj in sc.objects:
            if obj.type=='MESH' and obj.name.startswith('Eye.Brow'):
                obj.modifiers['Over fringe'].show_render=False
        skin=bpy.data.objects['Skin.CrownToShoulders'].data
        skin.attributes.remove(skin.attributes['FringeShade'])
if mode in ('clay','base','anatomy','wire','relief'):
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look='AgX - Medium High Contrast'
    bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND')
    bg.inputs[0].default_value=(.28,.265,.32,1)
    mat=bpy.data.materials.new('Porcelain')
    mat.use_nodes=True
    tree=mat.node_tree
    tree.nodes.clear()
    d=tree.nodes.new('ShaderNodeBsdfDiffuse')
    d.inputs[0].default_value=(*lin('c6c2be'),1)
    tree.links.new(d.outputs[0],tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    if mode=='wire':
        wire=tree.nodes.new('ShaderNodeWireframe')
        wire.use_pixel_size=True
        wire.inputs['Size'].default_value=.75
        tint=tree.nodes.new('ShaderNodeMixRGB')
        tint.inputs[1].default_value=(*lin('eee5de'),1)
        tint.inputs[2].default_value=(*lin('42345e'),1)
        tree.links.new(wire.outputs[0],tint.inputs[0])
        tree.links.new(tint.outputs[0],d.inputs[0])
    world=sc.world.node_tree
    ray=world.nodes.new('ShaderNodeLightPath')
    mix=world.nodes.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.28,.265,.32,1)
    mix.inputs[2].default_value=(1.35,1.25,1.53,1)
    world.links.new(ray.outputs['Is Camera Ray'],mix.inputs[0])
    world.links.new(mix.outputs[0],bg.inputs[0])
    for o in bpy.data.objects:
        if o.type=='MESH':
            for m in o.modifiers:
                if m.name in ('Ink','Over fringe'):
                    m.show_render=False
            o.data.materials[0]=mat
    sc.cycles.use_denoising=mode!='wire'
    sc.cycles.samples=6 if int(size)<600 else 12
    sc.cycles.max_bounces=1
    lamps=[(-.45,-.55,.65),(.25,.55,.3)]
    if style=='sculpt' or zone in ('mouth','chin'):
        lamps=[(-.39,-.52,.22),(.45,-.06,.15)]
        sc.cycles.samples=16
    if mode=='relief':
        lamps=[(-.49,-.16,.27),(.32,-.58,-.32)]
        sc.render.resolution_y=round(int(size)*.43)
        sc.cycles.samples=18
        mix.inputs[1].default_value=(.105,.095,.12,1)
    if zone=='root':
        lamps=[(.32,-.34,.23),(.18,.37,-.02)]
    for i,xyz in enumerate(lamps):
        light=bpy.data.lights.new('Softbox','AREA')
        light.energy=[15,13][i]
        light.shape='DISK'
        light.size=.48
        ob=bpy.data.objects.new('Softbox',light)
        sc.collection.objects.link(ob)
        ob.location=xyz
        aim=-ob.location
        if style=='sculpt' or zone in ('mouth','chin'):
            aim.y-=.056
            aim.z-=.078
            light.energy=[8,3.5][i]
            light.size=.245
        if mode=='relief':
            aim.z-=.158
            light.energy=[15,3][i]
            light.size=.24
        if zone=='root':
            light.energy=[6,1.8][i]
            light.size=.215
            aim.x+=.076
        ob.rotation_euler=aim.to_track_quat('-Z','Y').to_euler()
if style in ('root-ao','root-normal'):
    # Диагностика на реальных поверхностях, без пигмента и обратной оболочки.
    sc.view_settings.view_transform='Standard'
    sc.view_settings.look='None'
    sc.cycles.use_denoising=False
    tree.nodes.clear()
    emit=tree.nodes.new('ShaderNodeEmission')
    tree.links.new(emit.outputs[0],tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    if style=='root-ao':
        occlusion=tree.nodes.new('ShaderNodeAmbientOcclusion')
        occlusion.inputs['Distance'].default_value=.012
        occlusion.samples=8
        tree.links.new(occlusion.outputs['AO'],emit.inputs[0])
    else:
        normal=tree.nodes.new('ShaderNodeNewGeometry')
        encode=tree.nodes.new('ShaderNodeVectorMath')
        encode.operation='MULTIPLY_ADD'
        encode.inputs[1].default_value=encode.inputs[2].default_value=(.5,.5,.5)
        tree.links.new(normal.outputs['Normal'],encode.inputs[0])
        tree.links.new(encode.outputs[0],emit.inputs[0])
        sc.view_settings.view_transform='Raw'
for angle in angles:
    if zone:
        from math import radians, sin, cos
        from mathutils import Vector
        from studio import CENTER
        theta=radians(angle)
        sc.camera=next(o for o in sc.objects if o.type=='CAMERA' and o['angle']==0)
        cam=sc.camera
        cam.location=CENTER+1.8*Vector((sin(theta),-cos(theta),0))
        cam.rotation_euler=(CENTER-cam.location).to_track_quat('-Z','Y').to_euler()
        # Сдвиг поля оставляет ось и центр вращения из orbit.py.
        x,y,z,width,ratio={
            'root':(76,16,-16,78,1.0),'chin':(15,-40,-75,158,.72),
            'mouth':(0,-72,-65,58,.8),'lash':(43,-61,0,88,.76),
            'side':(28,-29,-44,203,.87)}[zone]
        cam.data.ortho_scale=width*.001
        cam.data.shift_x=((x if angle>0 else -x if angle<0 else 0)*cos(theta)+y*sin(theta))/width
        cam.data.shift_y=(z+33)/width
        sc.render.resolution_y=round(int(size)*ratio)
        sc.render.use_persistent_data=True
        if mode in ('base','anatomy','clay'):
            sc.cycles.samples=18 if int(size)>600 else 8
    else:
        sc.camera=next(o for o in sc.objects if o.type=='CAMERA' and o['angle']==angle)
    if style in ('smile','sculpt'):
        # Та же ортографическая ось. Поле 125 × 95 мм вокруг нижней челюсти.
        sc.camera.location.y-=.056
        sc.camera.location.z=-.078
        sc.camera.data.ortho_scale=.125
        sc.render.resolution_y=round(int(size)*.76)
    if mode=='relief':
        sc.camera.location.z=-.159
        sc.camera.data.ortho_scale=.364
    sc.render.filepath=str(Path(dest).resolve()/f'{style}_{angle:+04d}.png')
    bpy.ops.render.render(write_still=True)
