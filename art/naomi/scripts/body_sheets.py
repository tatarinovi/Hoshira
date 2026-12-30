"""Контрольные листы. Только размещение исходных кадров, подписи и масштаб."""
from pathlib import Path
import sys
import json
from PIL import Image,ImageDraw,ImageFont
import numpy as np

out=Path(sys.argv[1])
refs=Path(sys.argv[2])
raw=out/'raw'
paper='#faf9fd'
dark='#30213f'
soft='#73547d'
pale='#e0d9e8'
angles=(0,-45,-90,180,45,90)
columns={0:(7,233,38,429),-45:(7,626,444,797),-90:(7,928,831,1030),
         -135:(7,1240,1070,1410),180:(7,1648,1450,1846),
         45:(3,638,476,823),90:(7,928,831,1030)}
meta={'frame':{'height':780,'width':468,'center_y':413.5,'mm_per_unit':2.36},
      'reference':{}}


def label(page,x,y,s,size=21,weight=True,color=dark,anchor='lm'):
    font=ImageFont.truetype('DejaVuSans-Bold.ttf' if weight else 'DejaVuSans.ttf',size)
    ImageDraw.Draw(page).text((x,y),s,fill=color,font=font,anchor=anchor)


def title(w,h,text,note,tag='02'):
    im=Image.new('RGB',(w,h),paper)
    label(im,30,33,text,29)
    label(im,30,74,note,17,False,soft)
    label(im,w-30,33,'NAOMI   /   '+tag,19,True,soft,'rm')
    ImageDraw.Draw(im).line((30,99,w-30,99),pale,width=2)
    return im


def degrees(a):
    return ('+' if 0<a<180 else '')+str(a).replace('-','−')+'°'


def load(kind,a):
    directory=out/'before' if kind.startswith('v1/') else raw
    key=kind.removeprefix('v1/')
    return Image.open(directory/f'{key}_{a:+04d}.png').convert('RGB')


def resize(image,w):
    return image.resize((w,round(image.height*w/image.width)),Image.Resampling.LANCZOS)


def reference(a):
    sheet,x,l,r=columns[a]
    img=Image.open(refs/('body.png' if sheet==7 else 'rig.png')).convert('RGB')
    scale=1. if sheet==7 else 714/859
    center=413.5 if sheet==7 else 510.5
    b,t=round(center-363/scale),round(center+363/scale)
    meta['reference'][a]=dict(sheet=sheet,crop=[l,b,r,t],axis=x,scale=scale)
    # Вокруг кадра добавлены поля, чтобы не захватывать соседнюю позу.
    source=img.crop((l,b,r,t))
    plate=Image.new('RGB',(800,1560),img.getpixel((l,b)))
    source=source.resize((round((r-l)*2*scale),1452),Image.Resampling.LANCZOS)
    plate.paste(source,(400-round((x-l)*2*scale),54))
    return plate


def full(kind,a):
    im=load(kind,a)
    w=round(im.height*400/780)
    return im.crop(((im.width-w)//2,0,(im.width+w)//2,im.height))


def trio(style,a):
    n=columns[a][0]
    caption='№7   ·   эталон' if n==7 else '№3   ·   A-поза'
    if a==90:
        caption='№7   ·   −90°'
    left=reference(a)
    return [(caption,left),('01   ·   до',full('v1/'+style,a)),('02   ·   после',full(style,a))]


def compare():
    folder=out/'pairs'
    folder.mkdir(exist_ok=True)
    for style in ('color','clay'):
        name='Цвет' if style=='color' else 'Clay'
        k=308
        row=round(k*1.95)+104
        step=3*k+38
        grid=title(2*step+40,118+3*row,'Пропорции    /    '+name,
            'В каждой тройке слева рисунок, в центре Body 01, справа Body 02. Для +45° взят лист №3. У +90° показан встречный профиль №7.')
        for j,a in enumerate((0,180,-45,45,-90,90,-135)):
            width=672
            images=trio(style,a)
            note=('На исходных ростовых листах только профиль −90°. Рисунок не отражён. Модели показаны со стороны открытого уха.'
                  if a==90 else 'Одно поле камеры для обеих сцен Blender. Эталон приведён к общей высоте от макушки до пола.')
            plate=title(3*width+84,180+round(width*1.95),name+'    /    '+degrees(a),note)
            x=30+step*(j%2)
            y=110+row*(j//2)
            if j<6:
                label(grid,x,y+22,degrees(a),24,True,dark)
                ImageDraw.Draw(grid).line((x+87,y+22,x+3*k+8,y+22),pale,width=2)
            for i,(text,im) in enumerate(images):
                u=30+i*(width+12)
                label(plate,u+width//2,127,text,22,True,dark,'mm')
                plate.paste(resize(im,width),(u,151))
                if j<6:
                    left=x+i*(k+5)
                    label(grid,left+k//2,y+56,text,18,True,soft,'mm')
                    grid.paste(resize(im,k),(left,y+78))
            prefix='view' if style=='color' else 'clay'
            plate.save(folder/f'{prefix}_{a:+04d}.png')
        grid.save(out/f'compare_{style}.png')
    (out/'views.json').write_text(json.dumps(meta,indent=2)+'\n')


def before_after(name,title_text,desc,kind,views,captions,size):
    # Для каждой версии свой ряд. Проекция и линейный масштаб одинаковы.
    rows=[[resize(load(ver+kind,a),size) for a in views] for ver in ('v1/','')]
    h=rows[0][0].height
    step=size+10
    page=title(len(views)*step+56,2*h+255,title_text,desc)
    for j,(tag,images) in enumerate(zip(('01     /     до','02     /     после'),rows)):
        y=110+j*(h+68)
        label(page,30,y+23,tag,22)
        for i,(im,cap) in enumerate(zip(images,captions)):
            x=30+i*step
            label(page,x+size-6,y+24,cap,18,True,soft,'rm')
            page.paste(im,(x,y+49))
    page.save(out/(name+'.png'))


def changes():
    angles=[0,-45,-90]
    titles=['Анфас','−45°','Профиль']
    for key,name,desc,source in (
        ('thorax','Грудная клетка    /    геометрия','Отключены волосы, топ, обводка и окраска. Нейтральный материал Cycles.','surface'),
        ('top','Временный топ    /    крой и объём','Только меш Fit.Top. Для проверки формы без тела сняты обводка и окраска.','jersey'),
        ('fit','Посадка топа    /    лист №7','Одинаковые ракурсы, материалы и освещение. Волосы отключены для проверки проймы.','fitted')):
        before_after(key,name,desc,source+'_torso',angles,titles,600)
    before_after('arms_delta','Руки    /    от плеча до запястья','Угол A-позы сохранён. Показан рельеф без обводки и окраски.',
                 'surface_arm',[0,105,180],['Анфас','+105°','Сзади'],490)
    before_after('back_delta','Спина    /    лопатки и поясница','Положение камеры, направление света и диффузный материал общие для двух сцен.',
                 'surface_scapula',[145,180],['+145°','Сзади'],698)
    for part,caption,aa,cc in [
            ('hand','Кисть',[0,47,90,180],['Ладонь','+47°','Профиль','Тыл кисти']),
            ('feet','Стопы',[0,60,90,180],['Анфас','+60°','Профиль','Пятки'])]:
        for mode,tag,suffix in [('close','цвет',''),('clayclose','clay','_clay')]:
            before_after(part+'_delta'+suffix,caption+'    /    '+tag,
                         'Одинаковая постановка в сцене. Масштаб, направление камеры и свет совпадают.',
                         mode+'_'+part,aa,cc,470)
    before_after('instep','Стопы    /    вид сверху','Камера наклонена на 45°. Видны длины пальцев и очертания пяток.',
                 'surface_instep',[0,140],['Спереди','Сзади под углом'],750)
    before_after('level','Опора стоп    /    высота пола','Горизонтальные камеры. Верхняя грань рейки на отметке −1523,97 мм. Стопы в профиль перекрываются.',
                 'level_ground',[0,-90,180],['Анфас','−90°','Сзади'],695)
    details('loops_lower','Сетка    /    ноги и локоть','Показаны рёбра базовой геометрии без материала и контура.',
            ['Стопы 32°','Колено 90°','Локоть 10°'],[[('wire_feet',32),('wire_knee',90),('wire_elbow',10)]],600)


def strip(style,views,w,file):
    v=load(style,0)
    if style=='desk':
        w=v.width
    h=v.height if style=='desk' else round(w*1.95)
    page=title((w+6)*len(views)+54,h+176,
        {'desk':'Масштаб рабочего стола','color':'A-поза    /    круговой обзор','clay':'A-поза    /    clay'}[style],
        'Кадры без увеличения. При высоте экрана 1080 px и масштабе 100% на фигуру приходится около 313 px.'
        if style=='desk' else 'Одна статическая сетка. Все кадры сняты в Blender Cycles после повторного открытия мастера.')
    for i,a in enumerate(views):
        x=30+(w+6)*i
        label(page,x+w//2,123,degrees(a),19,True,soft,'mm')
        img=load('desk',a) if style=='desk' else resize(full(style,a),w)
        page.paste(img,(x,146))
    page.save(out/(file+'.png'))


def details(file,name,desc,captions,groups,width):
    images=[[resize(load(kind,a),width) for kind,a in row] for row in groups]
    heights=[max(im.height for im in row) for row in images]
    page=title(len(captions)*(width+9)+51,161+sum(heights)+9*len(groups),name,desc)
    for i,caption in enumerate(captions):
        label(page,30+(width+9)*i+width//2,125,caption,19,True,soft,'mm')
    y=150
    for k,row in enumerate(images):
        for j,img in enumerate(row):
            page.paste(img,(30+j*(width+9),y+(heights[k]-img.height)//2))
        y+=heights[k]+9
    page.save(out/(file+'.png'))


def closeups():
    for file,zone,name,aa,captions,w in [
        ('hands','hand','Кисть   /   пять пальцев',(0,47,90,180),['Ладонь','Поворот 47°','Профиль','Тыльная сторона'],460),
        ('shoulders','shoulder','Плечевой пояс',(0,45,90,180),['Анфас','Поворот 45°','Профиль','Спина'],530),
        ('feet','feet','Стопы',(0,60,90,180),['Анфас','Поворот 60°','Профиль','Пятки'],492),
        ('knees','knee','Колени',(0,65,180),['Анфас','Поворот 65°','Сзади'],530),
        ('elbows','elbow','Локти',(0,75,180),['Анфас','Поворот 75°','Сзади'],490)]:
        details(file,name,'Верхний ряд снят в цвете, нижний в нейтральном материале при боковом свете.',
                captions,[[(kind+'_'+zone,a) for a in aa] for kind in ('close','clayclose')],w)
    details('anatomy','Ключицы и лопатки','Для проверки непрерывности кожи отключены волосы, комплект и обводка.',
            ['0°','+40°','180°'],[[('anatomy_shoulder',a) for a in (0,40,180)]],650)
    details('loops','Топология суставов','Показаны рёбра полигонов из мастера. Указано направление камеры.',
            ['Плечо 45°','Ладонь 0°','Колени 0°'],
            [[('wire_shoulder',45),('wire_hand',0),('wire_knee',0)]],610)
    details('spine','Спина и плечи','Слева поворот на 145°, справа вид со спины.',
            ['Три четверти','180°'],[[(mode+'_back',a) for a in (145,180)] for mode in ('close','anatomy')],740)


def head():
    modes=('before','port')
    diffs={}
    page=title(1542,1002,'Сохранность головы    /    v06',
        'Сверху контрольная копия, снизу ростовая сцена. Обе сняты портретными камерами с полем 434 мм.')
    for i,a in enumerate([0,45,-90]):
        pair=[load(s+'_portrait',a) for s in modes]
        diff=np.abs(np.asarray(pair[0],int)[:815]-np.asarray(pair[1],int)[:815])
        diffs[a]=dict(mean_rgb=float(diff.mean()),max_channel=int(diff.max()),rows=815)
        label(page,271+500*i,126,degrees(a),21,True,soft,'mm')
        for j,v in enumerate(pair):
            page.paste(resize(v.crop((110,0,970,730)),488),(26+500*i,150+421*j))
    page.save(out/'head.png')
    (out/'head.json').write_text(json.dumps(diffs,indent=2)+'\n')


def pose():
    # Дополнительная проверка разведения рук и постановки стоп по листу №3.
    src=Image.open(refs/'rig.png').convert('RGB')
    page=title(1764,961,'Нейтральная A-поза','Слева в паре лист №3. Высота нормирована по всей фигуре. Пропорции модели заданы листом №7.')
    for col,(a,x,l,r) in enumerate(((0,266,43,475),(180,1268,1047,1489))):
        s=src.crop((l,74,r,948))
        p=Image.new('RGB',(480,939),src.getpixel((l,74)))
        p.paste(s,(240-x+l,33))
        for i,img in enumerate((p,full('color',a))):
            u=30+col*860+i*427
            label(page,u+210,124,('№3   /   ' if i==0 else 'Модель   /   ')+degrees(a),19,True,dark,'mm')
            page.paste(resize(img,415),(u,147))
    page.save(out/'pose.png')


def profiles():
    # Сравниваются только внешние границы строк по высоте, без деформации рендеров.
    # На №7 Наоми смотрит вправо. Берём ширину и вынос вперёд от его оси.
    ref=np.asarray(Image.open(refs/'body.png').convert('RGB'),int)
    h=np.arange(224,766)
    origin=928
    rgb=ref[224:766,830:1030]
    source=(rgb[:,:,2]-rgb[:,:,0]<15)|(rgb[:,:,1]<170)
    def ends(m,step,offset):
        assert np.all(np.any(m,axis=1))
        return np.stack([m.argmax(axis=1),m.shape[1]-1-m[:,::-1].argmax(axis=1)],axis=1)*step+offset
    target=ends(source,1,830-origin)
    sheet=title(1430,1362,'Контур тела    /    профиль','Контроль ниже плеч. Серая область задана краями рисунка №7, фиолетовая линия показывает границы 3D-проекции.')
    report={}
    for col,a in enumerate((-90,90)):
        im=np.asarray(load('color',a),int)
        m=np.max(abs(im-im[0,0]),axis=2)>29
        current=ends(m[2*h-47],.5,-m.shape[1]/4+.25)
        goal=target if a==-90 else -target[:,::-1]
        dev=abs(current-goal)
        report[a]=dict(mean=float(dev.mean()),median=float(np.median(dev)),
                          p95=float(np.percentile(dev,95)),maximum=float(dev.max()),
                          y_at_max=int(h[np.argmax(dev)//2]))
        plot=ImageDraw.Draw(sheet)
        cx=350+730*col
        label(sheet,cx,145,'Blender   /   '+degrees(a),24,True,dark,'mm')
        def path(points):
            return [(cx+float(x)*2,196+i*2) for i,x in enumerate(points)]
        plot.polygon(path(goal[:,0])+path(goal[:,1])[::-1],fill='#ded9e7')
        for row,caption in ((250,'Грудь'),(300,'Талия'),(390,'Таз'),(532,'Колено'),(600,'Икра'),(707,'Щиколотка')):
            y=196+(row-224)*2
            plot.line((cx-219,y,cx+212,y),fill='#cbc1d6',width=1)
            label(sheet,cx+225,y,caption,15,False,soft)
        for edge in current.T:
            plot.line(path(edge),fill='#643b77',width=3)
        label(sheet,cx,1318,'Медиана расхождения   %.1f px'%np.median(dev),20,False,dark,'mm')
    sheet.save(out/'profiles.png')
    (out/'profiles.json').write_text(json.dumps(dict(sheet=7,px_mm=2.36,rows=[224,765],view=report),
                                               indent=2)+'\n')



def clavicle():
    # Лист 2, фронт, 291 пиксель от темени до подбородка. Высота головы
    # без волос равна 232,104 мм. Нижняя точка подбородка совмещена по Y.
    reference=Image.open(refs/'base.png').convert('RGB')
    plate=title(1656,595,'Шея и ключицы   /   анфас',
                'Общий масштаб по высоте головы без волос. Линия подбородка совмещена по вертикали.')
    ratio=291/232.104
    h0=124.25
    top=147
    bottom=229
    for i,caption in enumerate(('Лист №2    /    Base Head','Модель    /    без волос и комплекта')):
        label(plate,426+i*803,125,caption,20,True,soft,'mm')
    w=182
    for i in range(2):
        if i==0:
            f=2.36*ratio
            y0=396-96.104*ratio
            cx=336
            image=reference
        else:
            image=load('anatomy_shoulder',0)
            f=image.width/200
            y0=(124.25-197)*f+image.height/2
            cx=image.width/2
        box=(cx-w*f/2,y0+(top-h0)*f,cx+w*f/2,y0+(bottom-h0)*f)
        tile=image.crop(tuple(round(v) for v in box)).resize((793,357),Image.Resampling.LANCZOS)
        plate.paste(tile,(30+i*803,156))
    label(plate,30,553,'При переходе к телу сохранены шея и центральная часть ключиц v06. Боковые ряды продолжаются в плечи.',19,False,soft)
    plate.save(out/'clavicle.png')


if __name__=='__main__':
    if (refs/'body.png').is_file() and (refs/'rig.png').is_file():
        compare()
    for style in ('color','clay','desk'):
        strip(style,(-135,-90,-45,0,45,90,135,180),290,style if style!='desk' else 'desktop')
    closeups()
    changes()
    head()
    if (refs/'rig.png').is_file():
        pose()
    if (refs/'body.png').is_file():
        profiles()
    if (refs/'base.png').is_file():
        clavicle()
