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
grid('desktop.png','Наоми    /    Рабочий стол','Кадры 120 × 120 без увеличения    •    голова около 71 px    •    экран 1080p, масштаб 100 %',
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

# Обе версии сняты из файлов .blend с одинаковыми настройками на одном компьютере.
comparison_angles=(0,45,90,180)


def compare_models(style,file,title):
    side=433
    page=Image.new('RGB',(128+4*(side+12),132+side*2),PAPER)
    label(page,(22,29),title,25)
    label(page,(22,62),'Blender Cycles    /    Один серый материал, два источника света, контуры отключены',16,True)
    for i,angle in enumerate(comparison_angles):
        x=116+(side+12)*i
        label(page,(x+side//2,97),f'{angle}°',18,False,True)
        for j,(caption,path) in enumerate([('До','before'),('После','close')]):
            y=108+(side+10)*j
            if i==0:
                label(page,(56,y+side//2),caption,21,False,True)
            page.paste(shot(style,angle,side,path),(x,y))
    page.save(folder/file)


if (folder/'before').exists():
    compare_models('clay','clay_history.png','Наоми    /    Форма головы и прядей')
    compare_models('anatomy','anatomy.png','Наоми    /    Щёки, подбородок, шея и ключицы')
    if (refs/'head.png').exists():
        # Масштаб соответствует исходному листу. В 45° сохраняем центр головы
        # и настоящий поворот камер, даже если поворот на рисунке меньше.
        windows=[(0,32,94,232,314),(45,404,91,596,311),(-45,795,691,997,911),
                 (90,790,94,973,314),(-90,410,691,615,911),(180,26,694,223,914)]
        page=Image.new('RGB',(1388,3428),PAPER)
        label(page,(28,36),'Наоми    /    Проверка головы по шести ракурсам',30)
        label(page,(28,79),'Единый масштаб. На поворотах в три четверти обе версии сняты при точных ±45°.',18,True)
        for j,caption in enumerate(['Эталон · лист №1','До · 05','После · 06']):
            label(page,(308+j*426,132),caption,22,False,True)
        for i,(a,left,top,cx,cy) in enumerate(windows):
            y=159+544*i
            label(page,(53,y+260),f'{a:+d}°'.replace('-','−') if abs(a) in (45,90) else f'{a}°',23,False,True)
            page.paste(reference.crop((left,top,left+400,top+520)),(108,y))
            for j,path in enumerate(('before','close')):
                image=shot('toon',a,521,path)
                framed=Image.new('RGB',(400,520),image.getpixel((0,0)))
                framed.paste(image,(round(cx-left-260.5),round(cy+39.6-top-260.5)))
                page.paste(framed,(534+426*j,y))
            if i==0:
                page.crop((0,108,1388,693)).save(folder/'front.png')
        page.save(folder/'history.png')

        # Участок 48 × 51 мм. За исходную точку берём уровень глаз
        # независимо от положения рта на конкретном рисунке.
        page=Image.new('RGB',(1160,874),PAPER)
        label(page,(22,30),'Наоми    /    Обе губы и переход к подбородку',25)
        for j,caption in enumerate(('Эталон · лист №1','До · 05','После · 06')):
            label(page,(262+352*j,81),caption,20,False,True)
        for i,(sign,rx,ry) in enumerate(((1,973,314),(-1,615,911))):
            y=107+i*375
            label(page,(45,y+184),'+90°' if sign>0 else '−90°',19,False,True)
            for j,path in enumerate((None,'before','close')):
                if path:
                    img=shot('toon',sign*90,group=path)
                    scale=img.width/434
                    cx,cy=img.width/2,img.height/2-33*scale
                else:
                    img=reference
                    cx,cy,scale=rx,ry,1.2
                x=cx-77*sign*scale
                crop=img.crop((round(x-24*scale),round(cy+49*scale),
                               round(x+24*scale),round(cy+100*scale)))
                page.paste(crop.resize((346,368),Image.Resampling.LANCZOS),(89+352*j,y))
        page.save(folder/'lips.png')

    # Прямая проверка изменений с одинаковым полем обзора обеих версий.
    for mode,output,title in [('toon','details.png','Чёлка, профиль и затылок'),
                              ('clay','detail_clay.png','Те же ракурсы в сером материале')]:
        page=Image.new('RGB',(1716,1308),PAPER)
        label(page,(20,28),'Наоми    /    '+title,26)
        label(page,(20,64),'Сверху версия 05, снизу версия 06. Один масштаб и одни камеры в обоих рядах.',17,True)
        for i,angle in enumerate((90,180,-90)):
            x=18+i*564
            label(page,(x+274,100),{90:'+90°',180:'180°',-90:'−90°'}[angle],19,False,True)
            for j,group in enumerate(('before','close')):
                img=shot(mode,angle,group=group)
                left={90:193,180:135,-90:77}[angle]
                page.paste(img.crop((left,25,left+802,879)).resize(
                    (550,586),Image.Resampling.LANCZOS),(x,122+j*594))
        page.save(folder/output)

if (folder/'before'/'relief_+000.png').exists():
    page=Image.new('RGB',(1684,800),PAPER)
    label(page,(22,29),'Наоми    /    Шея и плечи',25)
    label(page,(22,63),'Только геометрия    •    Одинаковый боковой свет, без волос, контуров и штрихов на коже',16,True)
    for i,a in enumerate((0,45)):
        x=110+784*i
        label(page,(x+385,96),f'{a}°',18,False,True)
        for j,(caption,path) in enumerate([('До','before'),('После','close')]):
            y=110+343*j
            if i==0:
                label(page,(54,y+165),caption,20,False,True)
            page.paste(shot('relief',a,group=path).resize((770,331),Image.Resampling.LANCZOS),(x,y))
    page.save(folder/'shoulders.png')

# Пары на общей шкале. Один пиксель рисунка соответствует 1/1,2 мм.
# В исходных кадрах центр расположен на 33 мм ниже плоскости глаз.
views=[(0,232,314,32,94),(180,223,914,26,694),
       (45,596,311,404,91),(-45,997,911,795,691),
       (90,973,314,790,94),(-90,615,911,410,691)]


def caption(angle):
    return f'{angle:+d}°'.replace('-','−') if angle not in (0,180) else f'{angle}°'


def fitted(angle,u,v,left,top):
    # Одинаковый масштаб и перенос только в плоскости кадра, без растяжения.
    px=round(.434*1200)
    raw=shot('toon',angle,px)
    result=Image.new('RGB',(400,520),raw.getpixel((0,0)))
    result.paste(raw,(round(u-left-px/2),round(v-top+33*1.2-px/2)))
    return result


if (refs/'head.png').is_file():
    output=folder/'pairs'
    output.mkdir(exist_ok=True)
    sheet=Image.new('RGB',(1680,1836),PAPER)
    label(sheet,(24,32),'Наоми    /    Head Turnaround',27)
    label(sheet,(24,66),'Один масштаб для шести ракурсов    •    Blender Cycles    •    камеры ±45° повёрнуты на точный угол',17,True)
    for i,(a,u,v,l,t) in enumerate(views):
        pair=Image.new('RGB',(808,562),PAPER)
        label(pair,(200,20),'Эталон    '+caption(a),19,True,True)
        label(pair,(608,20),'Модель    '+caption(a),19,False,True)
        pair.paste(reference.crop((l,t,l+400,t+520)),(0,42))
        pair.paste(fitted(a,u,v,l,t),(408,42))
        sheet.paste(pair,(24+(i%2)*824,94+(i//2)*581))
        pair.save(output/f'pair_{a:+04d}.png')
    sheet.save(folder/'comparison.png')

page=Image.new('RGB',(1604,1188),PAPER)
label(page,(24,30),'Наоми    /    Объём',26)
label(page,(24,64),'Один материал без текстур    •    отключены обводка и вынос бровей    •    Blender Cycles',17,True)
for i,a in enumerate((-45,0,45,-90,180,90)):
    x,y=24+(i%3)*524,83+(i//3)*552
    label(page,(x+254,y+16),caption(a),18,False,True)
    page.paste(shot('clay',a,508),(x,y+36))
page.save(folder/'clay.png')

# Свои крупные планы из Cycles, без цифрового увеличения кадров общего вида.
# Реальная ширина 125 мм равна 150 пикселям исходного рисунка.
def jaw_plate(style, angles, name, title, with_ref=False):
    width=500
    height=380
    page=Image.new('RGB',(118+(width+12)*(3 if with_ref else 2),
                         138+(height+12)*len(angles)),PAPER)
    label(page,(26,31),'Наоми    /    '+title,27)
    info=('Лист №1 и два рендера в одном масштабе. В ракурсе −90° часть челюсти скрыта волосами.'
          if with_ref else 'Геометрия без пигмента, волос, штрихов и обводки. Одинаковое освещение на обеих версиях.')
    if style=="smile" and not with_ref:
        info="Цветные рендеры из Blender. Ширина кадра 125 мм, высота 95 мм."
    label(page,(26,68),info,17,True)
    columns=[('before','До · 05'),('close','После · 06')]
    if with_ref:
        columns.insert(0,(None,'Эталон · лист №1'))
    for j,(key,cap) in enumerate(columns):
        x=104+j*(width+12)
        label(page,(x+width//2,105),cap,21,False,True)
        for i,a in enumerate(angles):
            y=130+i*(height+12)
            if not j:
                label(page,(54,y+height//2),caption(a),21,False,True)
            if key:
                frame=shot(style,a,group=key)
            else:
                # Центр крупного плана Y = −56, Z = −78 мм относительно глаз.
                cx,cy={0:(232,314),90:(973,314),-90:(615,911)}[a]
                left=round(cx-56*1.2*a/90-75)
                top=round(cy+78*1.2-57)
                frame=reference.crop((left,top,left+150,top+114))
            page.paste(frame.resize((width,height),Image.Resampling.LANCZOS),(x,y))
    page.save(folder/name)


if (folder/'before'/'smile_+000.png').exists():
    if (refs/'head.png').exists():
        jaw_plate('smile',(0,90,-90),'jaw.png','Улыбка и нижняя челюсть',True)
    jaw_plate('sculpt',(0,90,-90),'jaw_clay.png','Рельеф губ и нижняя дуга челюсти')
    jaw_plate('smile',(45,-45),'smile_turn.png','Уголки губ на поворотах')


def inspect_sheet(name, heading, subtitle, rows, columns, width=386):
    # Каждый ряд объединяет рендеры при одном угле камеры и ширине поля.
    def cell(zone,a,group,mode):
        return shot(zone+'-'+mode,a,group=group)
    heights=[round(width*img.height/img.width) for img in
             (cell(z,a,*columns[0][:2]) for z,a in rows)]
    x0,pad=137,10
    page=Image.new('RGB',(x0+(width+pad)*len(columns)+8,139+sum(heights)+pad*len(rows)),PAPER)
    label(page,(24,30),'Наоми    /    '+heading,26)
    label(page,(24,64),subtitle,17,True)
    for i,(_,_,title) in enumerate(columns):
        label(page,(x0+i*(width+pad)+width//2,105),title,19,False,True)
    y=129
    for (zone,a),h in zip(rows,heights):
        label(page,(67,y+h//2-15),caption(a),20,False,True)
        stamp=(a%360)/60
        label(page,(67,y+h//2+16),f'{stamp:.2f} с'.replace('.',','),16,True,True)
        for i,(group,mode,_) in enumerate(columns):
            frame=cell(zone,a,group,mode)
            page.paste(frame.resize((width,h),Image.Resampling.LANCZOS),(x0+i*(width+pad),y))
        y+=h+pad
    page.save(folder/name)


if (folder/'close'/'root-volume_+090.png').exists():
    inspect_sheet('technical.png','Ухо, губы и переход к шее',
                  'Съёмка без волос. В последней колонке отключены пигмент, обводка и все штрихи.',
                  [('root',60),('mouth',90),('chin',60),('chin',-90)],
                  [('before','bare','05  ·  до'),('close','bare','06  ·  после'),
                   ('close','clean','06  ·  без контура'),('close','volume','06  ·  clay')],365)
    options=[('close','toon','Цвет'),('close','flat','Без контура'),
             ('close','bare','Без волос'),('close','clean','Без обоих'),('close','volume','Clay без волос')]
    for zone,views,title in [
        ('root',[36,60,90,120,-90],'Посадка уха'),
        ('mouth',[0,60,90,-90],'Смыкание губ'),
        ('chin',[60,90,102,-90,-66,-48],'Челюсть и шея'),
        ('lash',[90,-90],'Посадка ресниц')]:
        inspect_sheet(zone+'.png',title,'Мастер 06    •    время указано для соответствующего кадра 360°    •    Blender Cycles',
                      [(zone,a) for a in views],options,378)
    inspect_sheet('attachment.png','Соединение раковины и виска',
                  'Без волос, контуров и пигмента. Нормали в мировых координатах. Длина луча AO 12 мм.',
                  [('root',a) for a in (60,90,120)],
                  [('before','normal','05  ·  нормали'),('close','normal','06  ·  нормали'),
                   ('before','ao','05  ·  AO'),('close','ao','06  ·  AO')])
    inspect_sheet('clay_join.png','Форма без штрихов и цвета',
                  'Одинаковый свет внутри каждой пары. Пигмент, элементы лица поверх кожи и волосы отключены.',
                  [('root',60),('root',120),('mouth',90),('chin',90),('chin',-66)],
                  [('before','volume','05  ·  до'),('close','volume','06  ·  после')],440)
