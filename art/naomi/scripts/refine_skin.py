"""Локальная пластика существующих петель головы и плеч. Все смещения в мм."""
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree


def bell(x):
    return np.exp(-x*x)


def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def clavicle(u):
    return -176.1+7.3*(1-bell(u/17))-1.5*bell((u-58)/30)+5.7*(u/98)**2


def edit(data):
    xyz=np.empty((len(data.vertices),3),'f')
    data.vertices.foreach_get('co',xyz.ravel())
    p=xyz.reshape((-1,192,3)).astype(float)*1000.
    # Номер сечения отделяет нижний край челюсти от начала шеи на той же высоте.
    ring=np.arange(len(p))[:,None]
    arc=np.cos(np.arange(-96,96)*np.pi/96)[None,:]
    x,y,z=p.copy().transpose(2,0,1)
    u=abs(x)
    front=step(-.03,.40,arc)
    face=step(94,84,ring)*step(-11,-25,z)
    cheek=front*step(12,27,u)*bell((u-43)/23)*bell((z+42)/26)
    p[:,:,1]-=face*(3.7*cheek+1.65*bell((u-29)/19)*bell((z+69)/23)*front)
    # Нижний овал. Сохраняем линию скул у ушей, раскрываем углы под щеками.
    p[:,:,0]+=x*face*(
        .031*bell((z+47)/18)*step(-.38,.15,arc)
        +.077*bell((z+77)/20)*step(-.2,.54,arc))
    p[:,:,2]+=face*front*bell((ring-84)/11)*(
        1.65*bell(u/15)-.44*bell((u-25)/19))
    # Тот же подбородок в профиль. Сводим выступ под нижней губой мягкой дугой.
    p[:,:,1]+=face*front*(
        1.1*bell(u/12)*bell((z+56)/10)
        +1.38*bell(u/14)*bell((z+68)/4.6)
        -2.1*bell(u/18)*bell((z+87)/9))
    # Затухание рельефа носа на щеках и сведение короткой верхней губы к уголкам.
    p[:,:,1]+=face*front*(
        .9*bell(u/7)*bell((z+33)/6)
        -.85*bell(u/13)*bell((z+59)/2.1)
        -.68*bell(u/13)*bell((z+63.3)/2.4))
    # Плавность горизонтальных сечений при разном шаге исходной сетки.
    side=step(13,32,u)
    weight=step(28,37,ring)*step(113,103,ring)*(
        .22+.57*side+.14*step(72,82,ring))*(1-.98*bell((u/17)**2)*bell((z+58)/17))
    for _ in range(15):
        p[1:-1]+=(.5*(p[:-2]+p[2:])-p[1:-1])*weight[1:-1,:,None]
    # Сглаживаем именно траекторию закругления нижнего края, оставляя высоту губ.
    for _ in range(6):
        f=(np.roll(p,1,1)+np.roll(p,-1,1))*.5-p
        p+=f*(.76*bell((ring-84)/10)*step(-.5,.35,arc))[:,:,None]
    # Смягчение излома у переднего края жевательной мышцы.
    p[:,:,0]+=np.sign(x)*step(23,37,u)*step(-.53,.17,arc)*step(93,80,ring)*(
        1.47*bell((p[:,:,2]+64)/8.2)-1.18*bell((p[:,:,2]+77)/6.8))
    # Нижняя челюсть и шея не должны давать второй выступ на наружной дуге.
    p[:,:,0]-=np.sign(x)*step(19,34,u)*step(.82,.14,arc)*bell((ring-89)/6)*2.55
    p[:,:,2]+=step(.66,.24,arc)*step(-.46,.19,arc)*bell((ring-85)/9)*1.9
    for _ in range(8):
        d=(np.roll(p,1,1)+np.roll(p,-1,1))*.5-p
        p+=d*(.74*bell((ring-82)/13)*step(.92,.44,arc)*step(-.7,-.22,arc))[:,:,None]
    # Непрерывная дуга между щекой и подбородком, без впадины над шеей.
    p[:,:,0]+=np.sign(x)*step(15,32,u)*step(-.26,.53,arc)*step(93,84,ring)*(
        1.11*bell((p[:,:,2]+73)/6.4)-.38*bell((p[:,:,2]+55)/12))
    # Трапеции, обе головки грудино-ключично-сосцевидной мышцы и малая ямка
    # над рукояткой грудины. У исходника удаляем узкий прямой валик ключицы.
    neck=step(92,101,ring)*step(137,127,ring)
    near=neck*np.maximum(arc,0)
    q=9+(z+176)*.41
    prev=-174.5+6*(1-bell(u/18))+4.5*(u/96)**2
    p[:,:,1]+=near*(3.1*bell((z-prev)/3.8)*bell((u-51)/48)*(1-bell(u/11))
                      +2.95*bell((u-q)/4.8)*bell((z+145)/28)
                      -2.7*bell((u-52)/27)*bell((z+161)/7))
    f=clavicle(u)
    scm=6.4+(z+174)*.392+1.6*bell((z+137)/15)
    ridge=bell((u-49)/55)*step(3,15,u)
    p[:,:,1]+=near*(
        -4.66*bell((z-f)/5.5)*ridge
        -1.85*bell((z-f+4)/9.4)*ridge
        +3.45*bell((z-f-8.2)/6.2)*bell((u-47)/26)
        +1.8*bell((z+174)/6)*bell(u/7.4)
        -3.6*bell((u-scm)/5.6)*bell((z+142)/32)
        -1.8*bell((u-scm-10)/8.7)*bell((z+153)/17)
        -1.3*bell(x/8.4)*bell((z+126)/12)
        -2.8*bell((u-120)/26)*bell((z+194)/20)
        +2.0*bell((u-98)/10)*bell((z+210)/20))
    p[:,:,0]+=neck*x*(.026*bell((z+112)/21)-.035*bell((z+149)/15))
    p[:,:,2]+=neck*(
        1.7*bell((u-57)/24)*bell((z+156)/15)
        -1.08*bell((u-105)/21)*bell((z+166)/14)
        +1.65*bell((u-128)/24)*bell((z+176)/16))
    p[:,:,1]+=neck*np.maximum(-arc,0)*(
        2.7*bell((u-15)/11)*bell((z+145)/37)
        -2.35*bell(x/8)*bell((z+175)/38)
        +4*bell((u-65)/32)*bell((z+186)/27))
    # Плавная граница основания шеи и дельтовидных мышц.
    w=neck*(.48-.39*front*bell((z-f)/10))
    for _ in range(3):
        p[1:-1]+=(.5*(p[:-2]+p[2:])-p[1:-1])*w[1:-1,:,None]
    # Округлость дельты и граница плеча с верхом грудной клетки.
    cap=step(113,124,ring)
    outer=bell((u-126)/24)
    p[:,:,1]+=cap*step(-.05,.35,arc)*(
        -12*outer*bell((z+211)/34)+4.2*bell((u-100)/10)*bell((z+219)/30))
    p[:,:,1]+=cap*step(.05,-.45,arc)*7.2*outer*bell((z+217)/35)
    p[:,:,1]+=cap*step(.08,-.51,arc)*bell((z+205)/20)*3.8
    p[:,:,0]+=cap*x*.015*bell((u-147)/25)*bell((z+204)/21)
    data.vertices.foreach_set('co',(p*.001).astype('f').ravel())
    data.update()
    return p,ring,arc


def project(data):
    """Заново прижимаем имеющиеся штрихи к отредактированному рельефу."""
    tree=BVHTree.FromPolygons([v.co*1000 for v in data.vertices],
                              [poly.vertices[:] for poly in data.polygons])
    for ob in bpy.context.scene.objects:
        if not ob.name.startswith('Accent.'):
            continue
        for v in ob.data.vertices:
            x,y,z=v.co*1000
            if ob.name.startswith('Accent.Clavicle'):
                u=abs(x)
                z+=clavicle(u)-(-174.5+6*(1-bell(u/18))+4.5*(u/96)**2)
                lift=.16
            else:
                lift=.20 if 'Smile' in ob.name else .16
            hit=tree.ray_cast((x,-160,z),(0,1,0))[0]
            assert hit is not None
            v.co=(.001*x,.001*(hit.y-lift),.001*z)
        ob.data.update()


def apply():
    skin=bpy.data.objects['Skin.CrownToShoulders'].data
    p,r,a=edit(skin)
    project(skin)
    complexion(skin,p,r,a)


def complexion(skin,p,ring,arc):
    x,y,z=p.transpose(2,0,1)
    u=abs(x)
    front=step(-.3,.65,arc)
    face=front*step(92,80,ring)
    cols=np.broadcast_to([255.,203.,182.],p.shape).copy()

    def glaze(color,amount):
        cols[:]+=(color-cols)*np.clip(amount,0,1)[:,:,None]

    glaze([255,219,197],.31*face*bell((z+28)/68)*bell(x/52))
    glaze([255,151,130],.43*face*bell((u-48)/20)*bell((z+25)/15))
    glaze([235,135,112],.38*face*bell((u-42)/26)*bell((z-10)/12))
    glaze([255,169,140],.36*face*bell(x/10)*bell((z+34)/11))
    glaze([252,143,129],.44*face*bell(x/15)*bell((z+61-3.45*(x/17)**2)/2.8))
    glaze([255,171,141],.24*face*bell((u-62)/21)*bell((z+14)/57))
    # Узкая тёплая кромка сгиба проходит от подбородка до уха. Под ней отдельная
    # область падающей тени, привязанная к задней поверхности, а не к экрану.
    fold=ring-84+15*step(.84,-.046,arc)
    under=step(0,4,fold)*step(-118,-112,z-.46*(np.sqrt(x*x+36)-6)+.15*(y+17))
    dist=skin.attributes.new('JawFold','FLOAT','POINT')
    dist.data.foreach_set('value',fold.astype('f').ravel())
    fade=skin.attributes.new('JawWeight','FLOAT','POINT')
    fade.data.foreach_set('value',(np.ones_like(z)*step(-.08,.48,arc)).astype('f').ravel())
    glaze([226,136,105],.72*under*step(.09,.93,arc))
    glaze([230,147,115],.63*step(.95,.18,arc)*bell((z+71-.58*y)/33)*bell((y-4)/37))
    glaze([198,109,87],.09*bell((fold-2.5)/2.7)*front)
    neck=step(98,108,ring)*front
    scm=6.4+(z+174)*.392+1.6*bell((z+137)/15)
    glaze([237,135,104],.37*neck*bell((u-scm)/5)*bell((z+151)/24))
    glaze([255,224,198],.47*neck*bell((u-scm-7)/5)*bell((z+155)/20))
    k=z-clavicle(u)
    glaze([241,142,110],.56*neck*bell((k-1)/3.6)*bell((u-49)/65)*step(5,16,u))
    glaze([255,223,202],.42*neck*bell((k+5)/4)*bell((u-52)/49))
    glaze([241,138,96],.38*neck*bell((k+10)/5)*bell((u-50)/32))
    glaze([221,123,103],.26*neck*bell((u-103)/9)*bell((z+221)/22))
    back=step(0,-.72,arc)*step(97,107,ring)
    glaze([232,135,107],.19*back*bell((u-4)/9)*bell((z+184)/38))
    glaze([255,219,197],.48*back*bell((u-37)/31)*bell((z+179)/22))
    glaze([255,217,192],.38*neck*bell((u-128)/17)*bell((z+207)/24))
    rgba=np.ones((len(skin.vertices),4),'f')
    rgba[:,:3]=((cols.reshape((-1,3))/255+.055)/1.055)**2.4
    skin.color_attributes['Pigment'].data.foreach_set('color',rgba.ravel())
