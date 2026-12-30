"""Проход 06. Техническая правка только в сцене 05, с контролем защищённых участков."""
import hashlib
import json
from pathlib import Path
import sys

import bpy
import bmesh
from mathutils.bvhtree import BVHTree
import numpy as np

sys.path.insert(0,str(Path(__file__).resolve().parent))
from refine import array, snapshot
from detail import paint
from jaw import SKIN, STROKES
from ribbons import profile
import auricle
import transition
import seating_lash
import seating_hair
import finish

EXPECTED='df9907dba20729d03107f6187516ec763845cb828b3edfc9d77a2c3c9d914683'
EARS=('Ear.Helix.L','Ear.Helix.R')


def shell(name):
    mesh=bpy.data.objects[name].data
    return BVHTree.FromPolygons([v.co[:] for v in mesh.vertices],
                                [p.vertices[:] for p in mesh.polygons])


def continuity():
    # Независимая проверка после сшивки. У сферы без ручек и проколов χ = 2.
    data=bpy.data.objects[SKIN].data
    b=bmesh.new()
    b.from_mesh(data)
    assert all(v.is_manifold for v in b.verts)
    assert all(e.is_manifold and e.is_contiguous and e.smooth for e in b.edges)
    assert all(f.smooth and f.calc_area()>1e-14 for f in b.faces)
    assert not data.has_custom_normals
    assert b.calc_volume(signed=True)>0
    b.verts.ensure_lookup_table()
    seen={b.verts[0]}
    visit=list(seen)
    while visit:
        pt=visit.pop()
        for edge in pt.link_edges:
            nb=edge.other_vert(pt)
            if nb not in seen:
                visit.append(nb)
                seen.add(nb)
    assert len(seen)==len(b.verts)
    assert len(b.verts)-len(b.edges)+len(b.faces)==2
    tree=BVHTree.FromBMesh(b)
    b.faces.ensure_lookup_table()
    assert not [(i,j) for i,j in tree.overlap(tree) if i<j and
                not set(b.faces[i].verts).intersection(b.faces[j].verts)]
    result=dict(vertices=len(b.verts),faces=len(b.faces),components=1,
                open_edges=0,flipped_edges=0,self_contacts=0,euler=2)
    b.free()
    return result


def run():
    src=Path(bpy.data.filepath).resolve()
    dest=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    if dest.exists() or src==dest or hashlib.sha256(src.read_bytes()).hexdigest()!=EXPECTED:
        raise ValueError('Нужны мастер 05 и свободный выходной путь')
    original=snapshot()
    pigments=paint()
    old=original[SKIN][1]
    tree=shell(SKIN)
    report=dict(checkpoint=EXPECTED,old_intersections={
        name:len(tree.overlap(shell(name))) for name in (*EARS,'Hair.Fringe.Part')})
    transition.apply()
    skin=bpy.data.objects[SKIN].data
    updated=array(skin.vertices,'co',3)
    p,q=(v.reshape(142,192,3) for v in (old,updated))
    assert np.array_equal(p[:,:,0],q[:,:,0])
    rows=np.arange(142)[:,None]
    x,y,z=p.transpose(2,0,1)*1000
    lips=(rows>=58)&(rows<=72)&(abs(x)<17)&(y<-55)
    neck=(rows>=86)&(rows<=100)&(abs(x)<38)&(y<1)
    assert np.array_equal(p[~(lips|neck)],q[~(lips|neck)])
    assert np.array_equal(p[lips,2],q[lips,2])
    report['profile']=[profile(v) for v in (old,updated)]
    for key in ('chin_bottom','chin_front','neck_bend','horizontal_mm','rise_mm'):
        assert report['profile'][0][key]==report['profile'][1][key]
    for area,name in ((neck,'neck'),(lips,'lips')):
        move=np.linalg.norm(q[area]-p[area],axis=1)*1000
        report[name]=dict(moved=int(np.count_nonzero(move)),max_mm=round(float(move.max()),4))
    prior=array(skin.color_attributes['Pigment'].data,'color',4)
    keep=auricle.attach()
    lashes=seating_lash.apply()
    seating_hair.apply()
    finish.fringe(refresh=True)
    transition.contact_shadow()
    transition.outline(int(keep.sum()))
    bpy.context.view_layer.update()
    current=snapshot()
    newpaint=paint()
    assert set(current)==set(original)-set(EARS)
    assert np.array_equal(updated[keep],current[SKIN][1][:keep.sum()])
    final=bpy.data.objects[SKIN].data
    assert np.array_equal(prior[keep],array(final.color_attributes['Pigment'].data,'color',4)[:keep.sum()])
    report['joined_skin']=continuity()
    report['joined_skin']['retained']=int(keep.sum())
    report['changes']={}
    report['cameras']={}
    report['unchanged']=[]
    tree=shell(SKIN)
    for name,item in current.items():
        orig=original[name]
        if name==SKIN:
            continue
        if len(item)!=2:
            assert orig==item
            report['cameras'][name]=item
            continue
        assert item[0]==orig[0] and pigments[name]==newpaint[name],name
        v,w=orig[1],item[1]
        if name.startswith('Hair.'):
            if not name.startswith(('Hair.Silk.','Hair.Flyaway.')) and name!='Hair.Temple.Right':
                assert np.array_equal(v[-2],w[-2]),name
        elif name in (*STROKES,*lashes):
            assert np.array_equal(v[:,[0,2]],w[:,[0,2]])
        else:
            assert np.array_equal(v,w),name
        if np.array_equal(v,w):
            report['unchanged'].append(name)
            continue
        delta=np.linalg.norm(w-v,axis=1)*1000
        stats=report['changes'][name]=dict(moved=int(np.count_nonzero(delta)),
                                           max_mm=round(float(delta.max()),4))
        if name not in STROKES:
            stats['skin_contacts']=len(tree.overlap(shell(name)))
            assert not stats['skin_contacts'],(name,stats)
    assert len(current)==118+9
    assert len(report['cameras'])==9 and len(lashes)==6
    print('Проверка кожи',report['joined_skin'])
    (dest.parent/'review').mkdir(parents=True,exist_ok=True)
    (dest.parent/'review'/'changes.json').write_text(json.dumps(report,indent=2)+'\n')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)


if __name__=='__main__':
    run()
