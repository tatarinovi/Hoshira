"""Контрольные ракурсы и круговой облёт тела. Запускать после открытия мастера."""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from figure import ANGLES, CENTER, UNIT, EYE
from studio import lin, CENTER as PORTRAIT


def clay(sc,wire):
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look='AgX - Medium High Contrast'
    sc.cycles.use_denoising=True
    sc.cycles.samples=10
    sc.cycles.max_bounces=1
    bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND')
    world=sc.world.node_tree
    ray=world.nodes.new('ShaderNodeLightPath')
    mix=world.nodes.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.112,.108,.13,1)
    mix.inputs[2].default_value=(.78,.72,.9,1)
    world.links.new(ray.outputs['Is Camera Ray'],mix.inputs[0])
    world.links.new(mix.outputs[0],bg.inputs[0])
    for o in sc.objects:
        if o.type=='MESH':
            for mod in o.modifiers:
                if mod.name in ('Ink','Over fringe'):
                    mod.show_render=False
    mat=bpy.data.materials.new('Stone')
    mat.use_nodes=True
    tree=mat.node_tree
    tree.nodes.clear()
    d=tree.nodes.new('ShaderNodeBsdfDiffuse')
    d.inputs[0].default_value=(*lin('c6c1bf'),1)
    tree.links.new(d.outputs[0],tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    for obj in sc.objects:
        if obj.type=='MESH':
            obj.data.materials[0]=mat
    if wire:
        # Исходные рёбра сетки, диагонали при триангуляции не рисуем.
        sc.cycles.use_denoising=False
        sc.cycles.samples=10
        nt=mat.node_tree
        geo=nt.nodes.new('ShaderNodeNewGeometry')
        dot=nt.nodes.new('ShaderNodeVectorMath')
        dot.operation='DOT_PRODUCT'
        dot.inputs[1].default_value=(-.45,-.45,.77)
        nt.links.new(geo.outputs['Normal'],dot.inputs[0])
        remap=nt.nodes.new('ShaderNodeMapRange')
        remap.inputs['From Min'].default_value=-1.
        remap.inputs['To Min'].default_value=.22
        nt.links.new(dot.outputs['Value'],remap.inputs[0])
        surface=nt.nodes.new('ShaderNodeEmission')
        nt.links.new(remap.outputs[0],surface.inputs[0])
        nt.links.new(surface.outputs[0],next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL').inputs[0])
        lines=bpy.data.materials.new('Edges')
        lines.use_nodes=True
        nodes=lines.node_tree
        out=next(i for i in nodes.nodes if i.type=='OUTPUT_MATERIAL')
        e=nodes.nodes.new('ShaderNodeEmission')
        e.inputs[0].default_value=(*lin('412d51'),1)
        nodes.links.new(e.outputs[0],out.inputs[0])
        ob=bpy.data.objects['Skin.CrownToFeet']
        ob.data.materials[1]=lines
        mod=ob.modifiers.new('Cage','WIREFRAME')
        mod.use_replace=False
        mod.use_even_offset=False
        mod.thickness=.00034
        mod.material_offset=1
    for i,xyz in enumerate([(-1.48,-1.1,1.5),(1.,1.,.94),(.9,-1.25,.38)]):
        light=bpy.data.lights.new('Softbox','AREA')
        light.energy=[146,97,12][i]
        light.shape='DISK'
        light.size=1.32
        ob=bpy.data.objects.new('Softbox',light)
        sc.collection.objects.link(ob)
        ob.location=Vector(xyz)+CENTER
        ob.rotation_euler=(CENTER-ob.location).to_track_quat('-Z','Y').to_euler()


def render(out,mode,size,angles):
    sc=bpy.context.scene
    sc.render.use_persistent_data=True
    sc.cycles.samples=16 if size>=1400 else 10
    sc.cycles.use_animated_seed=False
    sc.render.dither_intensity=0
    cam=sc.camera
    if mode in ('clay','clayclose','wire','anatomy','surface','jersey','probe','level'):
        clay(sc,mode=='wire')
    if mode=='level':
        # Тонкая рейка на уровне пола, только в сеансе технического рендера.
        # Высоту задаёт система координат, она не зависит от вершин стоп.
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.,0.,(EYE-770)*UNIT-.001))
        plane=bpy.context.object
        plane.dimensions=(.7,.7,.002)
        material=bpy.data.materials.new('Datum')
        material.use_nodes=True
        tree=material.node_tree
        node=tree.nodes.new('ShaderNodeEmission')
        node.inputs[0].default_value=(*lin('5a456c'),1)
        tree.links.new(node.outputs[0],next(n for n in tree.nodes if n.type=='OUTPUT_MATERIAL').inputs[0])
        plane.data.materials.append(material)
        plane.visible_diffuse=False
        plane.visible_shadow=False
    if mode in ('wire','anatomy','surface','probe'):
        bpy.data.collections['03 Hair'].hide_render=True
        bpy.data.collections['06 Fitting'].hide_render=True
    if mode in ('jersey','fitted'):
        bpy.data.collections['03 Hair'].hide_render=True
        if mode=='jersey':
            for obj in sc.objects:
                if obj.type=='MESH' and obj.name!='Fit.Top':
                    obj.hide_render=True
    out.mkdir(parents=True,exist_ok=True)
    # Ширина и высота поля в единицах листа.
    views={'full':(0,0,413.5,468,780),'hand':(153,-5,406,96,100),
           'dorsal':(-153,-5,406,96,100),'shoulder':(0,2,197,200,128),
           'feet':(0,3,730,185,126),'knee':(0,10,531,155,155),
           'elbow':(95,8,288,98,113),'back':(0,0,238,239,200),
           'portrait':(0,0,EYE+.033/UNIT,.434/UNIT,.434/UNIT),
           'torso':(0,-11,241,148,114),'scapula':(0,12,265,183,185),
           'arm':(90,7,281,158,211),'instep':(0,-1,747,160,124),
           'ground':(0,0,747,129,66)}
    def shot(zone,a,filename):
        x,y,h,w,t=views[zone]
        if mode=='wire':
            bpy.data.objects['Skin.CrownToFeet'].modifiers['Cage'].thickness=.00036 if zone=='hand' else .00072
        focus=Vector((x,y,EYE-h))*UNIT
        ang=math.radians(a)
        pitch=math.radians({'feet':15,'instep':45}.get(zone,0))
        pivot=PORTRAIT
        cam.location=pivot+1.8*Vector((math.sin(ang)*math.cos(pitch),-math.cos(ang)*math.cos(pitch),math.sin(pitch)))
        cam.rotation_euler=(pivot-cam.location).to_track_quat('-Z','Y').to_euler()
        cam.data.ortho_scale=max(w,t)*UNIT
        cam.data.shift_y=(focus-pivot).dot(cam.rotation_euler.to_matrix() @ Vector((0,1,0)))/cam.data.ortho_scale
        cam.data.shift_x=(focus-pivot).dot(Vector((math.cos(ang),math.sin(ang),0)))/cam.data.ortho_scale
        sc.render.resolution_x=round(size*w/max(w,t))
        sc.render.resolution_y=round(size*t/max(w,t))
        sc.render.filepath=str(out/filename)
        bpy.ops.render.render(write_still=True)
    if mode=='orbit':
        sc.cycles.samples=8
        start,end=angles or (0,180)
        for f in range(start,end):
            shot('full',2*f,f'{f:04d}.png')
    elif mode in ('color','clay','desk'):
        if mode=='desk':
            views['full']=(0,0,413.5,460,726)
            sc.cycles.samples=32
        for a in (angles or ANGLES):
            shot('full',a,f'{mode}_{a:+04d}.png')
    else:
        zones={'hand':[0,47,90,180],'dorsal':[0,180],
               'shoulder':[0,45,90,180],'feet':[0,60,90,180],'knee':[0,65,180],
               'elbow':[0,75,180],'back':[145,180]}
        if mode in ('anatomy','wire'):
            zones={'shoulder':[0,40,180],'back':[145,180]} if mode=='anatomy' else {
                'hand':[0,180],'shoulder':[0,45,180],'knee':[0,90],'elbow':[10],'feet':[32]}
        if mode=='footcheck':
            zones={'feet':[0,60,90,180]}
        if mode=='level':
            zones={'ground':[0,-90,180]}
        if mode in ('surface','fitted','jersey','probe'):
            zones={'torso':angles or [0,-45,-90]}
            if mode in ('surface','probe'):
                zones.update(scapula=[145,180],arm=[0,105,180])
            if mode=='surface':
                zones.update(instep=[0,140])
            if mode=='probe':
                sc.cycles.samples=5
        if mode=='port':
            sc.cycles.samples=20
            zones={'portrait':[0,45,-90]}
        if mode=='test':
            zones={'shoulder':[0,45,180],'hand':[0,180],'feet':[32]}
        for zone,aa in zones.items():
            for a in aa:
                shot(zone,a,f'{mode}_{zone}_{a:+04d}.png')


if __name__=='__main__':
    out,mode,size,*aa=sys.argv[sys.argv.index('--')+1:]
    render(Path(out).resolve(),mode,int(size),list(map(int,aa)))
