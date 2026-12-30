"""Финальная правка сохранённого мастера 02. X и Z лица защищены."""
from pathlib import Path
import hashlib
import json
import sys
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from refine import snapshot, array
from refine_skin import bell, step, clavicle
import finish

BASE = '35cb0031a54af2a1e13c57fe931e09b73995086f40f36a1524e71a12f850d04e'
SKIN = 'Skin.CrownToShoulders'


def surface():
    skin = bpy.data.objects[SKIN].data
    v = array(skin.vertices, 'co', 3).reshape(-1, 192, 3)
    x,y,z = v.astype(float).transpose(2,0,1)*1000
    u = np.abs(x)
    row = np.arange(len(v))[:,None]
    arc = np.cos(np.arange(-96,96)*np.pi/96)[None,:]
    # Спинка носа, переход к кончику и изгиб под губами по двум профилям.
    # Только глубина. Ставим ограничители вне центра и перед подбородком.
    bridge = (2.92*bell((z+4)/15)+2.65*bell((z+17)/9.6)
              -.54*bell((z+32)/3.5)-.42*bell((z+47)/8))
    lips = (-.48*bell((z+55)/4.6)+1.72*bell((z+64.5)/3.8)
            +2.86*bell((u-17.7)/8.1)*bell((z+58.2)/7))
    fold = 2.98*bell((z+79.9)/10.4)
    profile = step(79,75,row)*step(18,11,z)*step(-92,-85,z)*step(.81,.93,arc)*step(30,19,u)
    dy = profile*(bridge*bell(u/12.8)+lips+fold*bell(u/17))
    # Под губой кривая снова становится выпуклой без излома у нижнего края.
    mask = step(68,73,row)*step(79,76,row)*step(22,14,u)*step(.83,.94,arc)
    for _ in range(4):
        dy[1:-1] += .7*mask[1:-1]*(.5*(dy[2:]+dy[:-2])-dy[1:-1])
    v[:,:,1] += dy*.001

    # Щёки. Снижаем долю розовой глазури, не меняя пигмент у глаз и на губах.
    pigments = skin.color_attributes['Pigment'].data
    col = array(pigments,'color',4).reshape(*x.shape,4)
    blush = (.48*step(.02,.7,arc)*step(16,32,u)*step(-4,-16,z)
             *bell((z+24)/18)*bell((u-49)/25)*step(-54,-37,z))
    paper = ((np.array([255,206,185])/255+.055)/1.055)**2.4
    col[:,:,:3] += blush[:,:,None]*(paper-col[:,:,:3])
    # Смягчаем поперечную полосу под мочкой, оставляя кромку челюсти.
    ear_shadow = step(-.47,-.12,arc)*step(.76,.25,arc)*step(94,80,row)*bell((z+54)/41)
    for _ in range(38):
        col[1:-1] += .8*ear_shadow[1:-1,:,None]*(.5*(col[2:]+col[:-2])-col[1:-1])
    pigments.foreach_set('color',col.ravel())

    # Ключица. Две протяжённые дуги и небольшая ямка у края грудины.
    # Горизонтальный разрез уходит назад над валиком и вперёд под ним.
    front = step(.07,.62,arc)*step(98,109,row)*step(134,128,row)
    k = z-clavicle(u)
    band = step(4,15,u)*step(100,71,u)
    ridge = band*(1.82*bell((k-5.7)/4.8)-2.38*bell((k+.9)/4.7)
                  -1.22*bell((k+6.8)/8.9))
    tendon = 7.7+(z+173)*.377
    sternum = (.18*bell(u/8.6)*bell((z+174)/8.0)
               -.94*bell((u-tendon)/5.5)*bell((z+148)/23)
               +.88*bell((u-tendon-8.2)/8)*bell((z+150)/16))
    v[:,:,1] += .001*front*(ridge+sternum)
    # Разгружаем основание шеи, сглаживаем переход к акромиону и дельте.
    shoulder = step(101,111,row)*step(134,126,row)
    v[:,:,2] += .001*shoulder*(
        1.52*bell((u-52)/24)*bell((z+154)/16)
        -.72*bell((u-84)/23)*bell((z+164)/13)
        +.92*bell((u-121)/22)*bell((z+175)/17))
    v[:,:,1] += .001*shoulder*step(.25,-.58,arc)*(
        1.36*bell((u-62)/31)*bell((z+164)/17)
        -1.04*bell((u-23)/11)*bell((z+147)/27))
    v[:,:,0] += .001*shoulder*np.sign(x)*(
        1.05*bell((z+152)/13)*bell((u-60)/27)-.86*bell((z+137)/13)*bell((u-43)/13))
    # Разнесённые медиальные концы обеих ключиц над яремной ямкой.
    weight = front*bell(u/18)*bell((z+171)/15)
    for _ in range(4):
        f = v[:,:,1]
        f += .56*weight*(.5*(np.roll(f,1,axis=1)+np.roll(f,-1,axis=1))-f)
        f[1:-1] += .29*weight[1:-1]*(.5*(f[2:]+f[:-2])-f[1:-1])
    skin.vertices.foreach_set('co',v.ravel())
    skin.update()
    return skin


def accents(skin):
    tree=BVHTree.FromPolygons([v.co*1000 for v in skin.vertices],
                              [p.vertices[:] for p in skin.polygons])
    for ob in bpy.context.scene.objects:
        if not ob.name.startswith('Accent.'):
            continue
        for point in ob.data.vertices:
            x,_,z = point.co*1000
            if 'Clavicle' in ob.name:
                z += .45*bell((abs(x)-33)/22)-.62*bell((abs(x)-80)/23)
                offset = .36+.34*bell((abs(x)-14)/8)
            else:
                offset = .20 if 'Smile' in ob.name else .16
            hit=tree.ray_cast((x,-160,z),(0,1,0))[0]
            assert hit is not None
            point.co=(x*.001,(hit.y-offset)*.001,z*.001)
        ob.data.update()


def ears():
    # Чуть выше видимый край завитка. Корень остаётся в коже виска.
    for side in ('L','R'):
        data=bpy.data.objects['Ear.Helix.'+side].data
        for p in data.vertices:
            x,y,z = p.co*1000
            p.co.y -= .001*(1.45+.36*bell((z-3)/13)-.092*(y-17))
            p.co.x += .001*np.sign(x)*.98*step(68,76,abs(x))
            p.co.z += .001*(.054*(z+15.55)+.28)
        data.update()


def verify(a,b):
    assert a.keys()==b.keys()
    result={'checkpoint':BASE,'cameras':{},'meshes':{}}
    for name,first in a.items():
        last=b[name]
        if len(first)!=2:
            assert first==last,name
            result['cameras'][name]=first
            continue
        assert first[0]==last[0],name
        p,q=first[1],last[1]
        dist=np.linalg.norm(q-p,axis=1)*1000
        if name.startswith(('Cat.','Eye.')):
            assert np.array_equal(p,q),name
        if name==SKIN:
            p,q=[s.reshape(-1,192,3) for s in (p,q)]
            assert np.array_equal(p[:98,:,[0,2]],q[:98,:,[0,2]])
            assert np.array_equal(p[79:98],q[79:98])
            assert np.array_equal(p[:98][abs(p[:98,:,0])>.030],q[:98][abs(p[:98,:,0])>.030])
            result['landmarks_mm']={key:[(s[i,j].astype(float)*1000).round(3).tolist() for s in (p,q)]
                   for key,i,j in [('bridge',35,96),('nose',45,96),('lip',65,96),
                                   ('cheek',54,116),('chin',84,96),('neck',109,107),
                                   ('clavicle',122,108),('shoulder',117,139)]}
        result['meshes'][name]={'topology_uv':first[0],'vertices':len(dist),
                    'moved_0.01mm':int((dist>.01).sum()),'max_mm':round(float(dist.max()),4)}
    assert len(result['meshes'])==120 and len(result['cameras'])==9
    return result


def run():
    dest=Path(sys.argv[sys.argv.index('--')+1]).resolve()
    source=Path(bpy.data.filepath).resolve()
    if dest==source or dest.exists():
        raise ValueError('Для выхода нужен новый файл')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=BASE:
        raise ValueError('Вход должен совпадать с checkpoints/02/master.blend')
    initial=snapshot()
    accents(surface())
    ears()
    import polish_hair
    polish_hair.apply()
    finish.fringe(refresh=True)
    bpy.context.view_layer.update()
    report=verify(initial,snapshot())
    (dest.parent/'review').mkdir(parents=True,exist_ok=True)
    (dest.parent/'review'/'changes.json').write_text(json.dumps(report,indent=2)+'\n')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)


if __name__=='__main__':
    run()
