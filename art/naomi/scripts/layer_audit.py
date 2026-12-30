"""Контроль опор, краёв и зазоров после открытия файла. Все пробы только в памяти."""
import json
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Matrix

sys.path.insert(0,str(Path(__file__).resolve().parent))
from anatomy_layer import SKIN, FIT, LAYER, STUDY, array


def geometry(mesh):
    mesh.calc_loop_triangles()
    points = array(mesh.vertices,'co',3).astype(float)*1000
    faces = array(mesh.loop_triangles,'vertices',3,'i')
    return points, faces, BVHTree.FromPolygons(points,faces,all_triangles=True)


def topology(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    assert all(len(f.verts)==4 and f.calc_area()>0 for f in bm.faces)
    assert all(e.is_boundary or e.is_contiguous for e in bm.edges)
    assert all(v.is_manifold for v in bm.verts)
    assert len(bm.verts)-len(bm.edges)+len(bm.faces)==1
    boundary = sum(e.is_boundary for e in bm.edges)
    bm.free()
    uv = array(mesh.uv_layers['Atelier'].data,'uv',2)
    assert np.all((uv>=0)&(uv<=1)) and len(uv)==len(mesh.polygons)*4
    cells = uv.reshape((-1,4,2))
    assert np.all(np.linalg.det(cells[:,1:3]-cells[:,0:1])>0)
    return dict(vertices=len(mesh.vertices),quads=len(mesh.polygons),boundary=boundary)


def influences(z):
    def falloff(t):
        v = np.clip(t,0.,1.)
        return v*v*(3.-2.*v)
    thorax = falloff((-z-.185)/.11)*falloff((z+.49)/.135)
    pelvis = falloff((-z-.49)/.18)*falloff((z+.92)/.17)
    return thorax, pelvis


def warp(coords, direction):
    x,y,z = coords.astype(float).T
    thorax, pelvis = influences(z)
    turn = direction*np.deg2rad(8*thorax-6*pelvis)
    sn,cs = np.sin(turn),np.cos(turn)
    return np.stack([x*cs-y*sn,x*sn+y*cs-.003*direction*thorax,
                     z+.004*direction*pelvis],axis=1).astype('f')


def test_armature(objects):
    # Только для проверки модификатора в памяти. К деталям веса не добавляем.
    bones = bpy.data.armatures.new('Probe')
    rig = bpy.data.objects.new('Probe',bones)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    names = ['Probe.Chest','Probe.Pelvis','Probe.Static']
    for name,z in zip(names,[-.32,-.675,-1.]):
        bone = bones.edit_bones.new(name)
        bone.head,bone.tail = (0.,0.,z),(0.,0.,z+.12)
    bpy.ops.object.mode_set(mode='OBJECT')
    for obj, coords in objects.items():
        chest,pelvis = influences(coords[:,2].astype(float))
        for name,weights in zip(names,[chest,pelvis,1.-chest-pelvis]):
            group = obj.vertex_groups.new(name=name)
            for i in np.flatnonzero(weights>0):
                group.add([int(i)],float(weights[i]),'REPLACE')
        mod = obj.modifiers.new('Test Only','ARMATURE')
        mod.object = rig
        obj.modifiers.move(len(obj.modifiers)-1,0)
    return rig


def sample(ob, dg, body, surface, garment, strength):
    mesh = ob.data
    evaluated = ob.evaluated_get(dg).data
    assert evaluated.has_custom_normals
    xyz, tri, tree = geometry(evaluated)
    pa, norm = body
    def read(name):
        return array(mesh.attributes[name].data,'vector',3).astype(float)
    ids = np.column_stack([array(mesh.attributes['Anchor.'+a].data,'value',1,'i') for a in 'ABC'])
    weights = read('Weights')
    assert ids.min()>=0 and ids.max()<len(pa) and weights.min()>=0
    assert np.allclose(weights.sum(axis=1),1.)
    center = np.einsum('ij,ijk->ik',weights,pa[ids])
    axis = np.einsum('ij,ijk->ik',weights,norm[ids])
    axis /= np.linalg.norm(axis,axis=1,keepdims=True)
    base = read('Base.Point')*1000
    keys = mesh.shape_keys.key_blocks
    def offset(key):
        return array(keys[key].data,'co',3).astype(float)*1000-base
    dist = np.sum(((1-strength)*offset('Basis')+strength*offset('Relief'))*read('Base.Normal'), axis=1)
    target = center+dist[:,None]*axis
    diff = np.linalg.norm(target-xyz,axis=1)
    # Сравнение по треугольникам, включая середины граней при оценке зазоров.
    a,b,c = xyz[tri].transpose((1,0,2))
    n = np.cross(b-a,c-a)
    tested = np.concatenate([xyz,(a+b+c)/3])
    flipped = (np.einsum('ij,ij->i',n,axis[tri].mean(axis=1))<=0).sum()
    selfhits = sum(1 for i,j in tree.overlap(tree) if i<j and set(tri[i]).isdisjoint(tri[j]))
    result = dict(motion_mm=round(float(np.linalg.norm(center-base,axis=1).max()),5),
                  error_mm=round(float(diff.max()),7),inverted=int(flipped),self_hits=selfhits)
    for label,other in [('skin',surface),('garment',garment)]:
        result[label+'_hits'] = len(tree.overlap(other))
        result[label+'_gap_mm'] = round(min(other.find_nearest(p)[3] for p in tested),6)
    print(ob.name,result,flush=True)
    return result


def run(out):
    sc = bpy.context.scene
    main = bpy.context.view_layer
    active = main.layer_collection.children
    assert main.name=='ViewLayer' and active[LAYER].exclude and not active[FIT].exclude
    assert main.use and sc.render.use_single_layer and not sc.view_layers[STUDY].use
    other = sc.view_layers[STUDY].layer_collection.children
    assert not other[LAYER].exclude and other[FIT].exclude
    details = list(bpy.data.collections[LAYER].objects)
    assert all(not o.visible_get() for o in details)
    bpy.context.window.view_layer = sc.view_layers[STUDY]
    bpy.context.view_layer.update()
    assert all(o.visible_get() for o in details)
    assert not any(o.visible_get() for o in bpy.data.collections[FIT].objects)
    bpy.context.window.view_layer = main
    active[LAYER].exclude = False
    main.update()
    assert len(details)==3 and all(ob.visible_get() for ob in details)
    meta = {o.name:topology(o.data) for o in details}
    skin = sc.objects[SKIN]
    clothes = [sc.objects[name] for name in ('Fit.Top','Fit.Briefs')]
    initial = {o:array(o.data.vertices,'co',3) for o in [skin]+clothes}
    assert all(o.matrix_world.is_identity for o in [skin]+clothes+details)
    errors, runs = [], {}
    rig = None
    for label, amount, ink, turn in [('basis',0.,False,0),('half',.5,False,0),('full',1.,False,0),
                                    ('ink',1.,True,0),('left',1.,True,1),('right',1.,False,-1),
                                    ('boneA',1.,False,1),('boneB',1.,False,-1)]:
        for o in details:
            o.data.shape_keys.key_blocks['Relief'].value = amount
        skin.modifiers['Ink'].show_viewport=ink
        for obj, points in initial.items():
            obj.data.vertices.foreach_set('co',(points if label.startswith('bone') else warp(points,turn)).ravel())
            obj.data.update()
        if label.startswith('bone'):
            rig = rig or test_armature(initial)
            for name,pitch,yaw in [('Probe.Chest',7,12),('Probe.Pelvis',-9,-8)]:
                rig.pose.bones[name].matrix_basis = (Matrix.Rotation(np.deg2rad(turn*yaw),4,'Y') @
                                                      Matrix.Rotation(np.deg2rad(turn*pitch),4,'X'))
        main.update()
        dg = bpy.context.evaluated_depsgraph_get()
        # В проходе с Ink измеряем кожу без дублирующей оболочки контура.
        def source(o):
            return o.evaluated_get(dg).data if rig else o.data
        surface = geometry(source(skin))[2]
        body = (array(source(skin).vertices,'co',3).astype(float)*1000,
                array(source(skin).vertices,'normal',3))
        garments = {o.name:geometry(source(o))[2] for o in clothes}
        print(label)
        runs[label]={}
        for ob in details:
            stats=sample(ob,dg,body,surface,garments[ob['fit']],amount)
            if (stats['error_mm']>.001 or stats['inverted'] or stats['self_hits']
                or stats['skin_hits'] or stats['garment_hits'] or
                (turn and stats['motion_mm']<2) or stats['garment_gap_mm']<.1):
                errors.append(label+'/'+ob.name)
            runs[label][ob.name]=stats
    out.write_text(json.dumps(dict(topology=meta,tests=runs,errors=errors),indent=2)+'\n')
    if errors:
        raise ValueError(errors)


if __name__=='__main__':
    run(Path(sys.argv[sys.argv.index('--')+1]))
