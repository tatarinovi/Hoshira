"""Сборка парных фильмов WebGL. Ничего не ретуширует и не заменяет кадры."""
import sys
import subprocess
from pathlib import Path
from PIL import Image
import numpy as np


def validate(file):
    with Image.open(file) as img:
        frame=np.asarray(img.convert('RGB'))
    h=(len(frame)-64-76-16)//2
    w=(frame.shape[1]-32-16)//3
    sizes=np.zeros((2,3))
    for row in range(2):
        y=102+(38+h)*row
        for column in range(3):
            x=16+column*(w+8)
            pixels=frame[y:y+h,x:x+w]
            sizes[row,column]=np.count_nonzero(pixels[:,:,1]<120)
    assert sizes.min()>2000 and np.max(np.abs(1-sizes[0]/sizes[1]))<.13,(file,sizes)


def encode(folder,target):
    for name in ('Snap','Step','Hem','Gear'):
        src=folder/name
        for i in range(1,181):
            validate(src/f'{i:04}.jpg')
        dst=target/(name+'.mp4')
        subprocess.run(['ffmpeg','-v','error','-y','-nostdin','-framerate','30','-start_number','1',
            '-i',str(src/'%04d.jpg'),'-frames:v','180','-an','-c:v','libx264','-threads','5',
            '-preset','fast','-crf','14','-vf','scale=in_range=full:out_range=tv:out_color_matrix=bt709',
            '-pix_fmt','yuv420p','-color_primaries','bt709','-colorspace','bt709','-color_trc','bt709',
            '-movflags','+faststart',str(dst)],check=True)
        print(name,dst.stat().st_size,flush=True)


if __name__=='__main__':
    encode(*map(Path,sys.argv[1:]))
