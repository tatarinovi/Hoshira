"""Сопоставление двух исходных видеопотоков без изменения скорости или угла."""
from pathlib import Path
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFont

old,new,review=map(Path,sys.argv[1:])
indices=(18,30,45,51,60,135,147,156)
page=Image.new('RGB',(1828,1554),'#faf8fd')
draw=ImageDraw.Draw(page)


def text(x,y,label,size,accent=False,anchor='lm'):
    font=ImageFont.truetype('DejaVuSans.ttf' if accent else 'DejaVuSans-Bold.ttf',size)
    draw.text((x,y),label,font=font,fill='#79557d' if accent else '#34203f',anchor=anchor)


text(22,29,'Наоми    /    Контрольные кадры поворота',27)
text(22,65,'Фрагменты двух MP4 без масштабирования. Одинаковые координаты кадра и номер отсчёта при 30 кадрах/с.',17,True)
for col in range(2):
    text(300+col*910,109,'05  ·  до',20,anchor='mm')
    text(702+col*910,109,'06  ·  после',20,anchor='mm')
for j,video in enumerate((old,new)):
    select='+'.join('eq(n\\,'+str(i)+')' for i in indices)
    raw=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-i',str(video),
        '-vf','select='+select,'-fps_mode','passthrough','-pix_fmt','rgb24','-f','rawvideo','-'])
    n=900*900*3
    assert len(raw)==n*len(indices)
    for k,index in enumerate(indices):
        im=Image.frombytes('RGB',(900,900),raw[k*n:(k+1)*n])
        x,y=910*(k//4),137+352*(k%4)
        angle=index*2 if index<90 else index*2-360
        if j==0:
            text(x+54,y+137,f'{index/30:.1f} с'.replace('.',','),19,anchor='mm')
            text(x+54,y+165,f'{angle:+}°'.replace('-','−'),17,True,'mm')
            text(x+54,y+196,f'№ {index}',14,True,'mm')
        left=230 if angle>0 else 300
        page.paste(im.crop((left,282,left+394,624)),(x+106+404*j,y))
page.save(review/'frames.png')

# Фиксированное расположение панелей на всём протяжении ролика.
subprocess.run(['ffmpeg','-v','error','-nostdin','-n','-i',str(old),'-i',str(new),
    '-filter_complex','[0:v][1:v]hstack=inputs=2:shortest=1','-an','-c:v','libx264',
    '-preset','medium','-threads','5','-crf','14','-pix_fmt','yuv420p','-movflags','+faststart',
    str(new.parent/'Naomi-05-06.mp4')],check=True)
