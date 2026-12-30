"""Вёрстка контрольных листов из PNG Cycles без ретуши или перерисовки."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json
import shutil
import numpy as np

OUT=Path(__file__).resolve().parent/'review'
RAW=OUT/'raw'
FONT=Path('/usr/share/fonts/noto')


def font(name, size):
    return ImageFont.truetype(str(FONT/('Noto'+name+'.ttf')),size)


def sheet(stem, title, tag, items, cols, w):
    items=list(items)
    h=round(w*Image.open(RAW/(items[0][0]+'.png')).height/Image.open(RAW/(items[0][0]+'.png')).width)
    pad=32
    gap=12
    rows=(len(items)+cols-1)//cols
    width=pad*2+cols*(w+gap)-gap
    canvas=Image.new('RGB',(width,106+rows*(h+64)+16),'#f8f7fc')
    draw=ImageDraw.Draw(canvas)
    draw.text((pad,46),title,fill='#321f3e',font=font('Serif-Medium',42),anchor='lm')
    draw.text((width-pad,50),'NAOMI    /    '+tag,fill='#754c86',font=font('Sans-Medium',21),anchor='rm')
    draw.line((pad,87,width-pad,87),'#cec8dd',2)
    for i,(key,label) in enumerate(items):
        x=pad+(i%cols)*(w+gap)
        y=106+(i//cols)*(h+64)
        im=Image.open(RAW/(key+'.png')).convert('RGB')
        assert abs(im.width/im.height-w/h)<.002
        canvas.paste(im.resize((w,h),Image.Resampling.LANCZOS),(x,y))
        draw.text((x+w/2,y+h+25),label,anchor='mm',font=font('Sans-Medium',22),fill='#3c2851')
    canvas.save(OUT/(stem+'.png'),optimize=True)


def accessories():
    report={}
    for a in (0,60):
        read=lambda x:np.asarray(Image.open(RAW/f'{x}_{a}.png').convert('RGB'))
        ref=read('base')
        counts={k:int((read(k)!=ref).any(axis=2).sum()) for k in ('ears','clips','phones','all','reset')}
        assert counts['reset']==0 and min(counts[k] for k in ('ears','clips','phones','all'))>350
        report[a]=counts
    (OUT/'switches.json').write_text(json.dumps({'changed_pixels':report},indent=2)+'\n')


def layout():
    accessories()
    sheet('adjustments','Посадка и отделка','RC4   /   RC5',
          [(tag+'_'+part,title+'   ·   '+tag.upper()) for tag in ('rc4','rc5')
           for part,title in (('ears','Ушки и наушники'),('arm','Пройма'),('toe','Носок и подошва'))],3,478)
    sheet('secondary','Вторичное движение','RC5   /   CYCLES',
          [(f'test{f}'+suffix,title+'   ·   '+mode)
           for suffix,mode in (('.Off','без инерции'),('','с инерцией'))
           for f,title in ((60,'Поворот'),(51,'Шаг'),(118,'Посадка'),(139,'Сидя'))],4,405)
    sheet('headset_motion','Ушки и наушники','RC5   /   QC.SNAP',
          [(f'pair_{f}',f'Кадр {f}') for f in (22,65,104)],3,456)
    sheet('armholes','Проймы при подъёме рук','RC5   /   QC.BODY',
          [('rc5_arm','Спереди'),('reach_back','Со спины')],2,496)
    sheet('headset','Посадка наушников','RC3   /   RC5',
          [('rc3_0','До  ·  0°'),('phones_0','После  ·  0°'),
           ('rc3_60','До  ·  60°'),('phones_60','После  ·  60°')],2,502)
    sheet('headset_fit','Чашки и обод','RC5   /   CYCLES',
          [(f'fit_{a}',f'{a}°') for a in (0,45,90,180,-90,-45)],3,398)
    sheet('headset_ears','Проверка без волос','RC5   /   CYCLES',
          [(f'check_{a}',f'{a}°') for a in (0,60,180,-60)],4,340)
    sheet('turnaround','Eclipse','01     •     CYCLES',
          [(f'turn_{a:+04d}',f'{a:+d}°' if a not in (0,180) else f'{a}°')
           for a in (0,45,90,135,180,-135,-90,-45)],4,420)
    sheet('poses','Проверка деформаций','02     •     QC.BODY',
          [(f'pose{f:03d}',f'{f:03d}    {caption}') for f,caption in zip((1,31,61,91,121,151),
           ('Покой','Кулак','Подъём рук','Разворот','Приседание','Посадка'))],3,432)
    sheet('expressions','Мимика','03     •     QC.FACE',
          [(f'face{f:03d}',f'{f:03d}    {caption}') for f,caption in zip((10,31,61,91,121,151),
           ('Нейтральное','Улыбка','Моргание','Довольная','Удивление','Подмигивание'))],3,412)
    sheet('voice','Артикуляция','04     •     QC.VOICE',
          [(f'voice{f:03d}',f'{f:03d}    {caption}') for f,caption in zip((21,41,61,81,101,121,141,162),
           ('A','I','E','U','O','M','F','Челюсть'))],4,350)
    groups=['base','ears','clips','phones','all']
    sheet('accessories','Съёмные аксессуары','05     •     VIEWLAYER',
          [(f'{k}_{a}',caption) for a in (0,60) for k,caption in zip(groups,
           ('Без аксессуаров','Ушки','Заколки','Наушники','Вместе'))],5,336)
    sheet('hands','Кисть в митенке','06     •     QC.BODY',
          [('hand1','001    Покой'),('hand31','031    Кулак')],2,584)
    sheet('mix','Совмещение контроллеров','07     •     NAOMI RIG',
          [('mix0','Улыбка и взгляд'),('mix1','Подмигивание и E'),('mix2','Удивление и O'),('mix3','Прищур и M')],4,338)
    sheet('reach','Подъём рук','08     •     101°   /   113°',
          [('pose061','Тестовый клип  ·  101°'),('extended_DQ','DQS  ·  113°'),('extended_LBS','LBS  ·  113°')],3,416)
    for stem in ('desktop','cover','detail','boots'):
        shutil.copyfile(RAW/(stem+'.png'),OUT/(stem+'.png'))


if __name__=='__main__':
    layout()
