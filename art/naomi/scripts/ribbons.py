"""Проход 05. Изменение сохранённых мешей головы и контроль сохранности портрета."""
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from refine import snapshot
from detail import paint
from jaw import SKIN, STROKES
import jaw
import finish
import ribbon_back
import ribbon_front
import ribbon_paint

CHECKPOINT='a668fae3f31770c43190d153aa416f47b8deeea2434c2acbf01cde2856b71bb1'


def profile(vertices):
    # Не зависим от пигмента и тёмных волос. Выемка лежит между низом
    # подбородка и началом шеи. Высота передней точки задана от нижней.
    v=vertices.reshape(-1,192,3).astype(float)*1000
    yz=v[:,96,1:]
    low=80+yz[80:88,1].argmin()
    high=87+yz[87:96,1].argmax()
    a,b=yz[low],yz[high]
    chin=yz[71:low+1][::-1]
    f=np.interp(a[1]+10,chin[:,1],chin[:,0])
    return dict(chin_bottom=a.round(3).tolist(), neck_bend=b.round(3).tolist(),
                chin_front=[round(f,3),round(a[1]+10,3)],
                horizontal_mm=round(b[0]-f,3), bottom_to_bend_mm=round(b[0]-a[0],3),
                rise_mm=round(b[1]-a[1],3), lip_section=yz[58:73].round(3).tolist())


def gauge(vertices):
    # Сечения толстых прядей. Расстояние по прямой между кромками
    # и между серединами лицевой и изнаночной поверхностей.
    strips=[a[1][:-2].reshape(90,38,3)[18:65] for k,a in vertices.items()
            if k.startswith('Hair.') and len(a[1])==90*38+2]
    s=np.concatenate(strips).astype(float)*1000
    width=np.linalg.norm(s[:,0]-s[:,28],axis=1)
    thick=np.linalg.norm(s[:,14]-s[:,33],axis=1)
    return dict(count=len(strips),median_width_mm=round(np.median(width),3),
                median_thickness_mm=round(np.median(thick),3),
                median_ratio=round(np.median(width/thick),3))


def verify(a,b,original):
    assert a.keys()==b.keys()
    final=paint()
    result=dict(checkpoint=CHECKPOINT,cameras={},meshes={},protected=[],
                profile=[profile(frame[SKIN][1]) for frame in (a,b)],
                ribbons=[gauge(frame) for frame in (a,b)])
    for name,first in a.items():
        last=b[name]
        if name in original and not name.startswith('Hair.') and name!=STROKES[0]:
            assert original[name]==final[name],name
        if len(first)!=2:
            assert first==last,name
            result['cameras'][name]=first
            continue
        assert first[0]==last[0],name
        v,w=first[1],last[1]
        if name==SKIN:
            p,q=[s.reshape(142,192,3) for s in (v,w)]
            assert np.array_equal(p[:,:,0],q[:,:,0])
            assert np.array_equal(p[:58],q[:58]) and np.array_equal(p[102:],q[102:])
            assert np.array_equal(p[73:85,:,2],q[73:85,:,2])
            assert p[:91,:,2].min()==q[:91,:,2].min()
            assert np.array_equal(p[:,48:49],q[:,48:49])
            assert np.array_equal(p[p[:,:,1]>=0],q[p[:,:,1]>=0])
        elif name not in STROKES and (not name.startswith('Hair.') or name=='Hair.Scalp'):
            assert np.array_equal(v,w),name
            result['protected'].append(name)
        d=np.linalg.norm(w-v,axis=1)*1000
        result['meshes'][name]=dict(topology_uv=first[0],vertices=len(d),
              moved=int(np.count_nonzero(d)),max_mm=round(float(d.max()),4))
    assert len(result['meshes'])==120 and len(result['cameras'])==9
    return result


def run():
    dest=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    source=Path(bpy.data.filepath).resolve()
    if dest==source or dest.exists():
        raise ValueError('Укажите свободный путь для версии 05')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=CHECKPOINT:
        raise ValueError('Нужен оригинальный мастер checkpoints/04')
    initial,colors=snapshot(),paint()
    jaw.apply()
    ribbon_front.apply()
    ribbon_back.apply()
    ribbon_paint.apply()
    finish.fringe(refresh=True)
    bpy.context.view_layer.update()
    report=verify(initial,snapshot(),colors)
    (dest.parent/'review').mkdir(parents=True,exist_ok=True)
    (dest.parent/'review'/'changes.json').write_text(json.dumps(report,indent=2)+'\n')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)


if __name__=='__main__':
    run()
