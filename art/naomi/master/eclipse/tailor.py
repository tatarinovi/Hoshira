"""Локальная правка выкройки Eclipse из RC4 с сохранением раскраски, UV и привязки."""
import bpy
import numpy as np


def _smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3-2*t)


def _bell(x):
    return np.exp(-x*x)


def _last(p):
    # Сечения в единицах исходной выкройки. h растёт от макушки к полу.
    x,y,h=p.T/np.array([2.36,2.36,-2.36])[:,None]
    h+=124.25
    u=np.abs(x)-36.45
    toe=_smooth(-8,-50,y)*_smooth(738,746,h)
    # У большого пальца оставляем запас, внешний край уводим к подъёму.
    side=_smooth(-14,16,u)
    p[:,0]-=np.sign(x)*2.36*toe*(.90+u*.094-1.6*side*_bell((y+30)/9))
    p[:,1]+=2.36*toe*(3.9*side-.88)
    p[:,2]-=2.36*toe*(2.2+5.4*(u/20)**2)*_smooth(765,750,h)
    # Тонкий рант и вырез перед каблуком сохраняют профиль.
    p[:,2]+=2.36*(4*np.clip((h-771)/16,0,1)+1.25*toe*_smooth(771,782,h))


def _armhole(p):
    # Одно поле перемещений для полотна, двух кантов и молнии, в миллиметрах.
    x,y,z=p.T.copy()
    u=np.abs(x)
    front=_smooth(0,-40,y)
    back=_smooth(22,60,y)
    shoulder=_smooth(48,87,u)
    lift=_bell((z+255)/44)*shoulder
    p[:,0]+=np.sign(x)*lift*(front*(3+6*_bell((z+260)/33))+3.5*back)
    p[:,1]+=shoulder*(back-front)*2.4*_bell((z+226)/43)
    p[:,2]+=shoulder*_bell((z+286)/33)*(4.2+3*front)
    p[:,2]-=shoulder*_bell((z+155)/14)*1.4


def _shoulder(obj,p):
    # Низ проймы следует за ключицей. У заднего шва вес сходит на нет,
    # чтобы при подъёме руки кант не вдавливался в дельтовидную мышцу.
    x,y,z=p.T
    amount=.56*_smooth(74,108,np.abs(x))*_bell((z+281)/39)*_smooth(-65,8,y)*_smooth(58,24,y)
    for i in np.where(amount>.001)[0]:
        v=obj.data.vertices[i]
        name="Shoulder"+(".L" if x[i]>0 else ".R")
        vg=obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
        scale=amount[i]
        w={g.group:g.weight*(1-scale) for g in v.groups}
        w[vg.index]=w.get(vg.index,0.)+scale
        for k,value in w.items():
            obj.vertex_groups[k].add([int(i)],value,"REPLACE")


def _reach(obj,rig,p):
    # При подъёме руки ключица уводит низ проймы в сторону от рёбер.
    # Притачиваем кант и прилегающее полотно с одинаковой поправкой.
    x,y,z=p.T
    for sign,side in [(1,'L'),(-1,'R')]:
        mask=_smooth(78,108,x*sign)*_smooth(59,20,y)
        front=_smooth(-10,-68,y)
        peak=287-22*front
        dx=(9.25-1.6*front)*mask*_bell((z+peak)/32)*_smooth(-326,-285,z)
        lip=mask*_smooth(-48,-78,y)*_smooth(-297,-260,z)*_smooth(-200,-241,z)
        active=np.flatnonzero(dx+lip>.015)
        if not len(active):
            continue
        if not obj.data.shape_keys:
            obj.shape_key_add(name='Basis',from_mix=False)
        key=obj.shape_key_add(name='ArmholeLift.'+side,from_mix=False)
        for i in active:
            key.data[i].co.x-=sign*(dx[i]+2.2*lip[i])*.001
            key.data[i].co.y+=4.8*lip[i]*.001
            key.data[i].co.z-=3.6*lip[i]*.001
        driver=key.driver_add('value').driver
        var=driver.variables.new()
        var.name='lift'
        var.type='TRANSFORMS'
        target=var.targets[0]
        target.id=rig
        target.bone_target='Shoulder.'+side
        target.transform_space='LOCAL_SPACE'
        target.transform_type='ROT_X'
        target.rotation_mode='QUATERNION'
        # В QC.Body ключицы поднимаются на 15°, sin(15°/2) ≈ 0,1305.
        driver.expression=f'min(1,max(0,({-sign}*lift-0.0001)/0.1304))'
        assert driver.is_simple_expression


def build(rig):
    for obj in bpy.data.collections['10 Eclipse'].objects:
        name=obj.name.split('.')[1]
        if name not in ('Boot','Platform','Turtleneck','Armhole','PrincessSeams','Zip'):
            continue
        assert obj.parent==rig
        verts=obj.data.vertices
        buf=np.empty(len(verts)*3,'f')
        verts.foreach_get('co',buf)
        xyz=buf.reshape((-1,3)).astype(float)*1000
        if name in ('Boot','Platform'):
            _last(xyz)
        else:
            _armhole(xyz)
            _shoulder(obj,xyz)
        verts.foreach_set('co',(xyz*.001).astype('f').ravel())
        obj.data.update()
        if name in ("Turtleneck","Armhole","PrincessSeams","Zip"):
            _reach(obj,rig,xyz)
    bpy.context.view_layer.update()
