"""Проверка длины дуги по горизонтали на двух независимых серых рендерах."""
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image


def measure(path, sign):
    with Image.open(path) as source:
        pixels=np.asarray(source.convert('RGB')).astype(float)
    h,w=pixels.shape[:2]
    assert (w,h)==(900,684)
    # Единая ось глубины только для расчёта. Рендеры остаются исходными.
    scale=w/125
    raw=pixels[:,::sign]
    silhouette=np.max(np.abs(raw-raw[0,0]),axis=2)>14
    base=np.where(silhouette,np.arange(h)[:,None],0).max(axis=0)
    # Берём середину плоского экстремума на самом крайнем ряду.
    x=np.arange(w)
    lowest=base[375:485].max()
    upper=base[540:698].min()
    chin=x[(x>375)&(x<485)&(base==lowest)].mean()
    bend=x[(x>540)&(x<698)&(base==upper)].mean()
    front=np.flatnonzero(silhouette[round(lowest-10*scale)])[0]
    return dict(horizontal_mm=round((bend-front)/scale,2),
                bottom_to_bend_mm=round((bend-chin)/scale,2),
                rise_mm=round((lowest-upper)/scale,2))


def compare(folder):
    model=json.loads((folder/'changes.json').read_text())['profile']
    report={}
    for i,group in enumerate(('before','close')):
        report[group]={}
        for a in (90,-90):
            result=measure(folder/group/f'sculpt_{a:+04d}.png',1 if a>0 else -1)
            assert all(abs(value-model[i][name])<1 for name,value in result.items()),result
            report[group][str(a)]=result
    assert model[0]['chin_bottom'][1]==model[1]['chin_bottom'][1]
    assert model[1]["horizontal_mm"]==model[0]['horizontal_mm']
    (folder/'profile_check.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':
    compare(Path(sys.argv[1]))
