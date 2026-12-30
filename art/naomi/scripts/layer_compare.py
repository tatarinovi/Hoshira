"""Сравнение трёх серий рендеров и сборка листа в одежде из кадров Cycles."""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image
import numpy as np


ANGLES = [0,-45,-90,-135,180,135,90,45]


def sheet(images, out):
    args = ['ffmpeg','-loglevel','error','-y']
    filters = []
    layout = []
    for i,(a,path) in enumerate(zip(ANGLES,images)):
        args.extend(['-i',str(path)])
        label = ('+' if a>0 and a!=180 else '')+str(a).replace('-','−')+'°'
        filters.append(f'[{i}:v]scale=390:650:flags=lanczos,pad=390:704:0:0:color=0xfbf9ff,'
                       f"drawtext=font='DejaVu Sans':text='{label}':fontsize=24:fontcolor=0x49345b:"
                       f'x=(w-text_w)/2:y=667[v{i}]')
        layout.append(f'{i%4*398}_{i//4*707}')
    filters.append(''.join(f'[v{i}]' for i in range(8))+'xstack=inputs=8:layout='+
                   '|'.join(layout)+':fill=0xfbf9ff,pad=1648:1556:32:112:color=0xfbf9ff,'
                   "drawtext=font='DejaVu Sans\\:style=Bold':text='Наоми   /   Проверка посадки':"
                   'fontsize=36:fontcolor=0x392747:x=32:y=25,'
                   "drawtext=font='DejaVu Sans':text='Body 02    •    Анатомический слой и базовый комплект включены одновременно':"
                   'fontsize=21:fontcolor=0x755784:x=33:y=73')
    subprocess.run([*args,'-filter_complex',';'.join(filters),'-frames:v','1',str(out)],check=True)


def compare(ref,raw,dest):
    rows,images=[],[]
    for angle in ANGLES:
        name = f'color_{angle:+04d}.png'
        images.append(raw/'combined'/name)
        a,b,c = [np.asarray(Image.open(folder/name),dtype='i2') for folder in
                 (ref,raw/'base',raw/'combined')]
        assert a.shape==b.shape==c.shape==(1560,936,3)
        assert np.array_equal(a,b), f'Расхождение с Body 02, {angle}°'
        delta = np.abs(c-b)
        rows.append(dict(angle=angle,base_changed_px=0,combined_changed_px=int(np.any(delta,axis=2).sum()),
                         max_channel_delta=int(delta.max())))
        assert delta.max()<=1 and rows[-1]['combined_changed_px']<=10
    dest.mkdir(parents=True,exist_ok=True)
    (dest/'fit.json').write_text(json.dumps(rows,indent=2)+'\n')
    sheet(images,dest/'fit.png')


if __name__=='__main__':
    compare(*map(Path,sys.argv[1:]))
