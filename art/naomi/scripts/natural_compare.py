"""Проверка попадания материала в кадр при фиксированной геометрии и сравнительный лист."""
import json
from pathlib import Path
import subprocess
import sys

import numpy as np
from PIL import Image

from layer_compare import ANGLES, sheet


def rgb(file):
    with Image.open(file) as im:
        assert im.size==(936,1560) and im.mode=='RGB'
        return np.asarray(im,dtype='i2')


def changed(x,y):
    return int(np.any(x!=y,axis=2).sum())


def compare(ref,prior,raw,out):
    out.mkdir(exist_ok=True,parents=True)
    rows,images=[],[]
    for angle in ANGLES:
        name=f'color_{angle:+04d}.png'
        initial,base,combined,probe=[rgb(d/name) for d in
                                     (ref,raw/'base',raw/'combined',raw/'probe')]
        images.append(raw/'combined'/name)
        count=changed(combined,base)
        deviation=int(np.abs(combined-base).max())
        rows.append(dict(angle=angle,base_changed_px=changed(initial,base),
                         combined_changed_px=count,max_channel_delta=deviation,
                         original_tolerance_met=(deviation<=1 and count<=10),
                         probe_changed_px=changed(combined,probe)))
    front='color_+000.png'
    control=changed(rgb(raw/'study'/front),rgb(raw/'control'/front))
    report=dict(angles=rows,control_changed_px=control)
    (out/'fit.json').write_text(json.dumps(report,indent=2)+'\n')
    # Видимый материал меняет цвет в контроле, но скрыт в каждом ракурсе.
    assert control>0
    assert all(not r['base_changed_px'] and not r['probe_changed_px'] for r in rows)
    print('Кадры вне первоначального допуска', [r['angle'] for r in rows if not r['original_tolerance_met']])
    sheet(images,out/'fit.png')
    # Сравнение без комплекта только в локальном каталоге контрольных кадров.
    filters=("hstack=inputs=2,pad=1932:1656:30:72:color=0xfbf9ff,"
             "drawtext=font='DejaVu Sans':text='До    /    Слой 01':fontsize=30:"
             "fontcolor=0x423058:x=46:y=22,"
             "drawtext=font='DejaVu Sans':text='После    /    Слой 02':fontsize=30:"
             "fontcolor=0x423058:x=982:y=22")
    subprocess.run(['ffmpeg','-v','error','-y','-i',str(prior/front),'-i',str(raw/'study'/front),
                    '-filter_complex',filters,'-frames:v','1',str(raw/'compare.png')],check=True)


if __name__=='__main__':
    compare(*map(Path,sys.argv[1:]))
