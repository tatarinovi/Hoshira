"""Переносимые пигменты GLB из повторно открытой сцены, без перезаписи .blend."""
import sys
import json
import struct
from pathlib import Path
import bpy

dest=Path(sys.argv[sys.argv.index('--')+1]).resolve()
# Обычная поставка GLB содержит только базовую модель. Экспортёр может
# обойти и исключённые слои, поэтому отделяем их в сеансе экспорта.
detail=bpy.data.collections.get('08 Anatomy detail')
if detail:
    for part in list(detail.objects):
        bpy.data.objects.remove(part,do_unlink=True)
cats=bpy.data.collections.get('04 Cat ears')
if cats and "--ears" not in sys.argv:
    for part in list(cats.objects):
        bpy.data.objects.remove(part,do_unlink=True)
elif cats:
    cats.hide_viewport=cats.hide_render=False
materials={}
for ob in bpy.context.scene.objects:
    if ob.type!='MESH':
        continue
    for m in list(ob.modifiers):
        if m.name in ('Ink','Over fringe'):
            ob.modifiers.remove(m)
    kind=ob['kind']
    if kind not in materials:
        mat=bpy.data.materials.new('GLB • '+kind)
        mat.use_nodes=True
        t=mat.node_tree
        t.nodes.clear()
        paint=t.nodes.new('ShaderNodeVertexColor')
        paint.layer_name='Pigment'
        e=t.nodes.new('ShaderNodeBsdfPrincipled')
        e.inputs['Roughness'].default_value=1.0
        out=t.nodes.new('ShaderNodeOutputMaterial')
        t.links.new(paint.outputs['Color'],e.inputs[0])
        t.links.new(e.outputs[0],out.inputs[0])
        materials[kind]=mat
    ob.data.materials.clear()
    ob.data.materials.append(materials[kind])
bpy.context.view_layer.update()
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_animations=False,
                         export_vertex_color='ACTIVE',export_all_vertex_colors=False,
                         export_extras=True,export_yup=True,export_cameras=False,export_lights=False)

# Blender экспортирует Emission + атрибут как белый источник.
# Цвет хранится в COLOR_0, явно помечаем материал как неосвещаемый.

raw=dest.read_bytes()
length=struct.unpack_from('<I',raw,12)[0]
doc=json.loads(raw[20:20+length])
for mat in doc['materials']:
    mat.setdefault('extensions',{})['KHR_materials_unlit']={}
    mat['pbrMetallicRoughness']={'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1}
if 'KHR_materials_unlit' not in doc.setdefault('extensionsUsed',[]):
    doc['extensionsUsed'].append('KHR_materials_unlit')
data=json.dumps(doc,ensure_ascii=False,separators=(',',':')).encode()
data+=b' '*(-len(data)%4)
tail=raw[20+length:]
dest.write_bytes(struct.pack('<4sIII4s',b'glTF',2,20+len(data)+len(tail),len(data),b'JSON')+data+tail)
