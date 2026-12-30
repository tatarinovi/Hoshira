"""Монтаж контрольных листов из готовых PNG. Без ретуши и изменения проекций."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

folder,refs=map(Path,sys.argv[1:3])
INK='#34203f'
AMETHYST='#79557d'
PAPER='#faf8fd'
angles=[-90,-45,0,45,90,135,180]


def label(im,xy,text,size=22,accent=False,center=False):
    try:
        f=ImageFont.truetype('DejaVuSans.ttf' if accent else 'DejaVuSans-Bold.ttf',size)
    except OSError:
        f=ImageFont.load_default(size)
    ImageDraw.Draw(im).text(xy,text,fill=AMETHYST if accent else INK,font=f,
                            anchor='mm' if center else 'lm')


def shot(mode,angle,side=None,group='close'):
    im=Image.open(folder/group/f'{mode}_{angle:+04d}.png').convert('RGB')
    return im if side is None or im.width==side else im.resize((side,side),Image.Resampling.LANCZOS)


def grid(file,title,details,columns,rows,side,group='close'):
    gap=10 if side<200 else 14
    pad=26
    width=pad*2+(side+gap)*len(columns)-gap
    height=126+len(rows)*(side+gap)+pad-gap
    page=Image.new('RGB',(width,height),PAPER)
    label(page,(pad,32),title,25)
    label(page,(pad,67),details,16,True)
    for i,a in enumerate(columns):
        x=pad+i*(side+gap)
        label(page,(x+side//2,103),f'{a:+d}°' if a and a!=180 else f'{a}°',18,False,True)
        for j,mode in enumerate(rows):
            page.paste(shot(mode,a,side,group),(x,126+(side+gap)*j))
    page.save(folder/file)


grid('turn.png','Наоми    /    Семь ракурсов','Сверху — цвет, снизу — свет на геометрии.   Blender Cycles    •    434 мм в кадре',
     angles,['toon','clay'],376)
grid('desktop.png','Наоми    /    Рабочий стол','Кадры 120 × 120 без увеличения    •    голова около 73 px    •    экран 1080p, масштаб 100 %',
     angles,['toon','clay'],120,'desktop')
grid('structure.png','Наоми    /    Непрерывная основа','Сверху — голова и плечевой пояс. Снизу — та же основа с глазами и прядями.',
     [0,45,90,180],['anatomy','clay'],388)
grid('ears.png','Наоми    /    Кошачьи ушки','Одна причёска. Во втором ряду включена коллекция 04 Cat ears.',
     [0,45,90,180],['toon','ears'],364)
grid('features.png','Наоми    /    Посадка глаз и прядей','Портрет с выключенными волосами и в сборе. Одинаковые камеры.',
     [-45,0,45,90],['bare','toon'],390)
page=Image.new('RGB',(1516,548),PAPER)
for i,(mode,a,caption) in enumerate([('toon',0,'Анфас'),('toon',31,'Поворот на 31°'),('clay',31,'Объём в том же ракурсе')]):
    x=12+502*i
    label(page,(x+246,26),caption,20,False,True)
    page.paste(shot(mode,a,490),(x,46))
page.save(folder/'portrait.png')

if (refs/'head.png').exists():
    # На листе стороны и пробор не отражаются. Исходная шкала 1,2 px/мм.
    reference=Image.open(refs/'head.png').convert('RGB')
    specs=[(0,232,314,32,94),(31,596,311,404,91),(90,973,314,790,94),
           (-45,997,911,795,691),(-90,615,911,410,691),(180,223,914,26,694)]
    page=Image.new('RGB',(3*400+4*16,78+2*582+18),PAPER)
    label(page,(16,26),'Наоми    /    Лист №1 и модель',25)
    label(page,(16,58),'В каждой паре слева фрагмент рисунка, справа рендер. Верхний поворот в три четверти снят ближе к углу рисунка.',16,True)
    # Два столбца пар по три ряда, в масштабе исходного листа.
    sheet=Image.new('RGB',(1660,1852),PAPER)
    sheet.paste(page.crop((0,0,page.width,78)),(0,0))
    for i,(angle,u0,v0,left,top) in enumerate(specs):
        x=16+(i%2)*822
        y=86+(i//2)*583
        label(sheet,(x+200,y+20),'Рисунок',19,True,True)
        label(sheet,(x+608,y+20),f'Blender   {angle}°',19,False,True)
        sheet.paste(reference.crop((left,top,left+400,top+520)),(x,y+43))
        im=shot('toon',angle,521)
        dx=round(260.5+left-u0)
        dy=round(260.5+top-v0-39.6)
        view=Image.new('RGB',(400,520),im.getpixel((0,0)))
        view.paste(im,(-dx,-dy))
        sheet.paste(view,(x+408,y+43))
    sheet.save(folder/'reference.png')
