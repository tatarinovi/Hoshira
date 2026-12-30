"""Проверка амбушюр, переключения причёски и посадки при движении."""
from pathlib import Path
import json
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from stage import SC, MAIN, RIG, pose, setup, accessories, shot


def inspect(folder):
    raw=folder/'raw'
    setup()
    skin=SC.objects['Skin.CrownToFeet']
    cups=bpy.data.collections['12 Headphones'].objects
    hair=bpy.data.collections['03 Hair']
    layer=MAIN.layer_collection.children['03 Hair']
    def toggle(on):
        accessories(*(['12 Headphones'] if on else []))
        MAIN.update()
        keys=[o.data.shape_keys.key_blocks['Headset.Press'] for o in hair.objects if o.data.shape_keys and 'Headset.Press' in o.data.shape_keys.key_blocks]
        assert keys and all(k.value==int(on) for k in keys)
        return len(keys)
    for name,on in [('off',False),('on',True),('reset',False)]:
        count=toggle(on)
        if name=='on':
            for angle in (0,45,-45,90,-90,180):
                shot(raw/f'fit_{angle}.png',angle,(0,0,-.018),.425,640,640,12)
            layer.exclude=True
            for angle in (0,60,-60,180):
                shot(raw/f'check_{angle}.png',angle,(0,0,-.018),.425,640,640,10)
            layer.exclude=False
    accessories('04 Cat ears','11 Clips','12 Headphones')
    # Без Ink оцениваем расстояния именно до поверхности кожи и валика.
    for obj in [skin,*cups,*hair.objects]:
        if 'Ink' in obj.modifiers:
            obj.modifiers['Ink'].show_viewport=False
    MAIN.update()
    graph=bpy.context.evaluated_depsgraph_get()
    head=BVHTree.FromObject(skin,graph)
    from padding import hair_tree
    compressed=hair_tree()
    data={'press_morphs':count,'mm':{},'motion':{}}
    for side in ('L','R'):
        cup=cups['Headphones.Cup.'+side]
        bvh=BVHTree.FromObject(cup,graph)
        group=skin.vertex_groups['Ear.Helix.'+side].index
        auricle=[v.co for v in skin.data.vertices if any(g.group==group for g in v.groups)]
        clear=min(bvh.find_nearest(p)[-1]*1000 for p in auricle)
        # Третье кольцо нового профиля — основание мягкой кромки.
        ring=[head.find_nearest(v.co)[-1]*1000 for v in cup.data.vertices[160:240]]
        seat=[min(d,compressed.find_nearest(v.co*1000)[-1]) for d,v in zip(ring,cup.data.vertices[160:240])]
        data['mm'][side]=dict(seat_mean=round(np.mean(seat),2),seat_min=round(min(seat),2),helix_clearance=round(clear,2),inner_ring_mean=round(np.mean(ring),2),
            inner_ring_min=round(min(ring),2),inward_shift=13 if side=='L' else 37)
        assert clear>0 and np.mean(seat)<5
    for clip in ('Hair','Body','Snap','Step'):
        pose(clip,1)
        found=[]
        for f in range(1,182):
            SC.frame_set(f)
            graph=bpy.context.evaluated_depsgraph_get()
            surface=BVHTree.FromObject(skin,graph)
            for part in cups:
                if surface.overlap(BVHTree.FromObject(part,graph)):
                    found.append((f,part.name))
        data['motion'][clip]=dict(frames=181,skin_contacts=found)
    (folder/'headphones.json').write_text(json.dumps(data,indent=2)+'\n')
    print(data)
    assert not any(v['skin_contacts'] for v in data['motion'].values())


if __name__=='__main__':
    inspect(Path(sys.argv[sys.argv.index('--')+1]).resolve())
