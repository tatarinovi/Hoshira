"""Проверка мастер-сцены, геометрии, костей и отдельно импортированного GLB."""
import sys
import json
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
from studio import VIEWS, setup, FRAME, PAINT

paths=[Path(p).resolve() for p in sys.argv[sys.argv.index('--')+1:]]
output=paths[0]
output.mkdir(parents=True,exist_ok=True)
scene=bpy.context.scene
figure='Skin.CrownToFeet' in scene.objects
if figure:
    from figure import HEIGHT,CENTER
cams={o['angle']:o for o in scene.objects if o.type=='CAMERA' and
      (not figure or o.name.startswith('Figure '))}
assert set(cams)>=set(VIEWS)
assert all(c.data.type=='ORTHO' and abs(c.data.ortho_scale-(HEIGHT if figure else FRAME))<1e-6
           for c in cams.values())
assert bpy.data.collections['04 Cat ears'].hide_render
assert bpy.data.collections['04 Cat ears'].hide_viewport
assert set(bpy.data.objects['Cat'].data.bones.keys())=={'Cat.L','Cat.R'}
assert not [i for i in bpy.data.images if i.type=='IMAGE' and not i.packed_file]
atlas={}
eye_parts={}
hair_parts={}
for obj in scene.objects:
    if obj.type!='MESH':
        continue
    data=obj.data
    assert data.uv_layers and len(data.materials) and data.color_attributes.get(PAINT)
    colors=np.empty(len(data.vertices)*4,'f')
    data.color_attributes[PAINT].data.foreach_get('color',colors)
    assert np.isfinite(colors).all()
    uv=np.empty(len(data.loops)*2,'f')
    data.uv_layers[0].data.foreach_get('uv',uv)
    assert np.isfinite(uv).all() and np.ptp(uv)>0
    if obj.name.startswith('Cat.'):
        assert obj.vertex_groups[0].name=='Cat.'+obj.name[-1]
        assert all(v.groups[0].weight==1 for v in data.vertices)
    b=bmesh.new()
    b.from_mesh(data)
    assert all(e.link_faces and len(e.link_faces)<=2 for e in b.edges)
    assert all(v.link_faces for v in b.verts)
    assert all(f.calc_area()>1e-14 for f in b.faces),obj.name
    boundary=sum(e.is_boundary for e in b.edges)
    if obj.name.startswith('Fit.'):
        assert all(v.is_manifold for v in b.verts)
        assert all(e.is_boundary or e.is_contiguous for e in b.edges)
        assert len(b.verts)-len(b.edges)+len(b.faces)=={'Fit.Top':1,'Fit.Briefs':-1}[obj.name]
    elif not obj.name.startswith(('Eye.','Accent.')):
        assert boundary==0 and b.calc_volume(signed=True)>0,obj.name
    if not obj.name.startswith('Accent.'):
        tree=BVHTree.FromBMesh(b)
        if obj.name.startswith('Hair.'):
            hair_parts[obj.name]=tree
        if obj.name.startswith('Eye.'):
            for other,other_tree in eye_parts.items():
                assert not tree.overlap(other_tree), (obj.name,other)
            eye_parts[obj.name]=tree
        contacts=[(i,j) for i,j in tree.overlap(tree) if i<j and not
                  set(data.polygons[i].vertices[:])&set(data.polygons[j].vertices[:])]
        assert not contacts, (obj.name,len(contacts))
    b.free()
    atlas[obj.name]=[len(data.vertices),len(data.loop_triangles),boundary]
assert ('Skin.CrownToFeet' if figure else 'Skin.CrownToShoulders') in atlas and len(eye_parts)==32
if figure:
    assert {'Fit.Top','Fit.Briefs'}<=atlas.keys()
    skin=bpy.data.objects['Skin.CrownToFeet']
    surface=BVHTree.FromPolygons([v.co[:] for v in skin.data.vertices],
                                 [p.vertices[:] for p in skin.data.polygons])
    for name,hair_tree in hair_parts.items():
        if name!='Hair.Scalp':
            assert not surface.overlap(hair_tree),name
for strand,hair_tree in hair_parts.items():
    for part,eye_tree in eye_parts.items():
        assert not hair_tree.overlap(eye_tree),(strand,part)
report={'blender':bpy.app.version_string,'angles':sorted(cams),'meshes':atlas,'imports':{}}
report['eye_hair_pairs_checked']=len(eye_parts)*len(hair_parts)
for path in paths[1:]:
    sc=setup()
    bpy.ops.import_scene.gltf(filepath=str(path), disable_bone_shape=True)
    objects=[o for o in sc.objects if o.type=='MESH']
    names={o.name for o in objects}
    assert {o for o in atlas if not o.startswith('Cat.')}<=names
    assert all(o.data.uv_layers and o.data.color_attributes for o in objects)
    assert all(len(o.data.loop_triangles)==atlas[o.name][1] for o in objects)
    bones=sum(len(o.data.bones) for o in sc.objects if o.type=='ARMATURE')
    assert bones==(2 if 'ears' in path.stem else 0)
    assert len(names)==sum(bones>0 or not name.startswith('Cat.') for name in atlas)
    sc.render.resolution_x=sc.render.resolution_y=640
    sc.cycles.samples=8
    for angle in [0,45,180]:
        sc.camera=next(o for o in sc.objects if o.type=='CAMERA' and o['angle']==angle)
        if figure:
            sc.camera.location.z=CENTER.z
            sc.camera.data.ortho_scale=HEIGHT
            sc.render.resolution_x=480
            sc.render.resolution_y=800
        sc.render.filepath=str(output/f'{path.stem}_{angle:+04d}.png')
        bpy.ops.render.render(write_still=True)
    report['imports'][path.name]=dict(meshes=len(objects),bones=bones,
                                      triangles=sum(len(o.data.loop_triangles) for o in objects))
(output/'inspection.json').write_text(json.dumps(report,indent=2)+'\n')
print(report['imports'])
