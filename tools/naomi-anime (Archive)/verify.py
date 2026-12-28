"""Check the packed A2 drawing, the editable rig and the entire saved animation."""
from pathlib import Path
import math
import sys
import bpy

path=Path(sys.argv[sys.argv.index('--')+1]).resolve()
if path.is_dir():
    path=path/'Naomi-A2-Ink.blend'
if not bpy.app.background or bpy.data.filepath:
    raise RuntimeError("Run in a fresh Blender worker")
bpy.ops.wm.open_mainfile(filepath=str(path),load_ui=False)
scene=bpy.context.scene
objects=scene.objects
rig=objects['Naomi']
reference=Path(__file__).resolve().parents[1]/'naomi-3d (Archive)'/'Human-A2.png'
assert bpy.data.images[reference.name].packed_file.data==reference.read_bytes()
assert bpy.data.collections['09 Reference • A2'].hide_render
assert scene.camera.name=='A2 • gesture' and scene.frame_current==211
assert objects['Portrait'].data.type==scene.camera.data.type=='ORTHO'
assert (scene.frame_start,scene.frame_end,scene.render.fps)==(1,240,30)
assert scene.view_settings.view_transform=='Standard'
assert not any(o.type=='LIGHT' for o in objects)
assert not any(n.type=='BSDF_PRINCIPLED' for mat in bpy.data.materials if mat.node_tree
               for n in mat.node_tree.nodes)
meshes=[o for o in objects if o.type=='MESH']
assert len(meshes)==52 and len(rig.pose.bones)==23
for obj in meshes:
    assert not obj.data.validate(),obj.name
    assert obj.parent==rig and obj.modifiers[0].object==rig,obj.name
    assert all(g.name in rig.data.bones for g in obj.vertex_groups)
    for vertex in obj.data.vertices:
        assert abs(sum(g.weight for g in vertex.groups)-1)<1e-4,(obj.name,vertex.index)
        assert all(math.isfinite(x) for x in vertex.co),obj.name
for name in ('Eye.L','Eye.R','A2 • cheeks and jaw','A2 • swept fringe','A2 • crown sweep'):
    mesh=objects[name].data
    for view in ('Portrait','Gesture'):
        assert mesh.uv_layers.get(view) and mesh.attributes.get(view+' coverage'),name
for name in ('Scoop tee','Open bomber','Box pleats','Tights.L','Balloon sleeve.R'):
    mesh=objects[name].data
    assert mesh.uv_layers.get('Tailoring') and mesh.attributes.get('Fabric coverage'),name

strand=objects['A2 • flyaway'].data
assert strand.uv_layers.get('Portrait') and strand.attributes.get('Portrait coverage')
hair=strand.shape_keys.key_blocks
blink=[objects['Eye.'+s].data.shape_keys.key_blocks['Blink'] for s in 'LR']
for name in ('Wave','Follow'):
    assert all((u.co-v.co).length<1e-7 for u,v in
               zip(hair['Basis'].data[:64],hair[name].data[:64]))
    assert max((u.co-v.co).length for u,v in zip(hair['Basis'].data,hair[name].data))>.002


def pose():
    return {b.name:rig.matrix_world @ b.matrix for b in rig.pose.bones}


def difference(a,b):
    return max(abs(value) for row in a-b for value in row)


scene.frame_set(1)
initial=pose()
peak=dict.fromkeys(initial,0.)
samples=[]
lowest=[]
for f in range(1,242):
    scene.frame_set(f)
    current=pose()
    for name,matrix in current.items():
        delta=difference(matrix,initial[name])
        if f in (181,241) or (f<=181 and name.startswith('Foot.')):
            assert delta<2e-5,(name,f,delta)
        peak[name]=max(peak[name],delta)
    assert abs(blink[0].value-blink[1].value)<.001
    if f in (39,40,116):
        assert blink[0].value>.999
    if f in (38,41):
        assert .05<blink[0].value<.95
    if f in (1,181,211,241):
        assert blink[0].value<.001
        assert abs(hair['Wave'].value)+abs(hair['Follow'].value)<.001
        assert abs(hair['Lean fit'].value-(1 if f==211 else 0))<.001
    samples.append((hair['Wave'].value,hair['Follow'].value))
    graph=bpy.context.evaluated_depsgraph_get()
    contact=[]
    for suffix in ('.L','.R'):
        shoe=objects['Court sneaker'+suffix].evaluated_get(graph)
        transform=shoe.matrix_world
        contact.append(min((transform @ v.co).z for v in shoe.data.vertices))
    lowest.append(min(contact))
    assert abs(min(contact))<.0001 and max(contact)<.026,(f,contact)
assert max(abs(x-y) for x,y in samples)>.12
for name in ('Head','Chest','Pelvis','Hair.L','Hand.R','Foot.L'):
    assert peak[name]>.005,(name,peak[name])
print('Checked',path)
print('A2 PNG packed,',len(meshes),'meshes,',len(initial),'bones, 241 frames including seam')
print('Max sole contact error in mm:',max(map(abs,lowest))*1000)
