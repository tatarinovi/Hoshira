"""Наоми. Дополнительный рельеф для взрослой базы Body 02. Локальные величины в мм."""
import hashlib
import sys
from math import cos, sin, pi, sqrt, exp, hypot, radians
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from detail_nodes import binding
from studio import lin
from layer_invariants import DIGEST, LAYER

SKIN = 'Skin.CrownToFeet'
STUDY = 'Anatomy • Study'
FIT = '06 Fitting'


def bell(t):
    return exp(-t*t)


def smooth(t):
    t = max(0., min(1., t))
    return t*t*(3.-2.*t)


def array(container, key, size, typ='f'):
    a = np.empty((len(container), size), dtype=typ)
    container.foreach_get(key, a.ravel())
    return a


class Surface:
    def __init__(self, obj):
        mesh = obj.data
        mesh.calc_loop_triangles()
        self.pos = array(mesh.vertices, 'co', 3).astype(float)*1000
        self.normals = array(mesh.vertices, 'normal', 3)
        self.faces = array(mesh.loop_triangles, 'vertices', 3, 'i')
        self.tree = BVHTree.FromPolygons(self.pos, self.faces, all_triangles=True)
        self.pigment = array(mesh.attributes['Pigment'].data,'color',4)
        self.light = array(mesh.attributes['LightResponse'].data,'value',1).ravel() if 'LightResponse' in mesh.attributes else None

    def bind(self, start, direction):
        p, n, index, distance = self.tree.ray_cast(start, direction)
        if p is None or n.dot(Vector(direction)) < .35:
            raise ValueError((start, direction, p, n))
        ids = self.faces[index]
        a,b,c = self.pos[ids]
        s,t = np.linalg.lstsq(np.array([b-a,c-a]).T, np.array(p)-a, rcond=None)[0]
        w = np.maximum([1-s-t,s,t], 0.)
        w /= w.sum()
        normal = w @ self.normals[ids]
        normal /= np.linalg.norm(normal)
        return ids,w,w@self.pos[ids],normal,w@self.pigment[ids],w@self.light[ids]


def breast(u, v, side):
    # Почти круглый край на сетке из квадов. У центра шаг меньше.
    a,b = u*sqrt(1-.5*v*v), v*sqrt(1-.5*u*u)
    r = hypot(a,b)
    k = .60+.40*r
    x,z = 21.4*a*k,21.9*b*k
    radius = hypot(x,z*.982)
    rim = smooth((20.35-radius)/5.6)
    # Плавный переход по касательной и отдельные ряды у основания соска.
    base = .34*bell(radius/11.3) + .13*bell(radius/5.85)
    crown = .62*exp(-(radius/3.75)**4) + .025*bell((radius-2.55)/.62)
    areola = smooth((15.3-radius)/3.95)
    center = smooth((4.7-radius)/2.25)
    rgb = np.array(lin('ed998c'))*(1.-center)+np.array(lin('d87973'))*center
    return ((side*68.0+x, -54., -307.+z), (0.,-1.,0.), (base+crown)*rim,
            rgb, (.57+.27*center)*areola, rim)


def vulva(u, v, side):
    # Продольная координата следует дуге от лобкового возвышения к промежности.
    # Бока сужаются там, где поверхность уходит между бёдрами.
    a = 55.-49.*v
    w = np.interp(a,[6,19,41,58,65,74,79,84,89,95,104],
                  [14.5,22,22.2,19,15.8,12.55,10.7,8.7,7.1,5.8,3.65])
    x = w*u*(.69+.31*u*u)
    t = radians(a)
    side_falloff = smooth((1-abs(u))/.29)
    rim = side_falloff*smooth((1-abs(v))/.22)
    # Наружные складки расходятся плавной дугой, внутренние сходятся у
    # передней спайки. В центре остаётся углубление между валиками.
    mid = x - .18*sin((a-41)*pi/26)*bell((a-73)/23)
    d = abs(mid)
    span = smooth((a-27)/24)*smooth((101-a)/20)
    mons = .53*bell((a-32)/17)*bell(x/12)
    breadth = (6.35+2.15*bell((a-55)/17))*min(1.,w/16)
    outer = 1.96*bell((d-breadth)/(.54*breadth+.94))*span
    outer *= (.69+.31*bell((a-58)/16))*(1.-.86*smooth((a-73)/17))
    inner_x = (.92+1.94*bell((a-68)/11))*min(1.,w/12)
    inner = 1.03*bell((d-inner_x)/(1.08+.23*bell((a-68)/9)))
    inner *= smooth((a-45)/10)*smooth((87-a)/11)
    hood = .93*bell((a-50-1.8*d)/4.4)*bell(d/2.84)
    vestibule = smooth((a-50)/9)*smooth((88-a)/10)*bell(d/(1.65+.55*bell((a-69)/9)))
    join = .21*bell((a-83)/3)*bell(d/2.2)
    height = (mons+outer+inner+hood+join+.10*span)*(1-.64*vestibule)*rim
    fold = span*bell(d/(.86*breadth+.45))
    depth = min(1.,.56*fold+.31*vestibule+.18*inner)
    tint = np.array(lin('ef9d8f'))*(1-depth)+np.array(lin('b7575b'))*depth
    opacity = rim*min(.85,.14*mons+.15*outer+.43*fold+.32*vestibule+.08*inner)
    return ((x,0.,-602.), (0.,-cos(t),-sin(t)), height, tint, opacity, rim)


def patch(coll, group, skin, surface, garment, name, coords, nu, nv, side=0, *, profile=None):
    anchors,weights,points,normals,colors,lights,blend,heights,uv = ([] for i in range(9))
    faces = []
    for j in range(nv+1):
        for i in range(nu+1):
            u,v = i/nu,j/nv
            start,ray,height,tint,opacity,rim = coords(2*u-1,2*v-1,side)
            ids,coef,p,n,color,key = surface.bind(start,ray)
            # Ограничитель не подгоняет крой. Сохраняем запас между слоями.
            distance = garment.tree.find_nearest(p)[3]
            if distance < .46:
                raise ValueError((name, p, distance))
            if profile is not None:
                height,tint,opacity,rim = profile(p,2*u-1,2*v-1,distance)
            else:
                height = min(height,.68*distance-.08)
            anchors.append(ids)
            weights.append(coef)
            points.append(p)
            normals.append(n)
            color[:3] += opacity*(tint-color[:3])
            colors.append(color)
            lights.append(key)
            blend.append(rim)
            heights.append(height)
            uv.append((u,v))
            if i and j:
                k = len(uv)-1
                faces.append([k-nu-2,k-nu-1,k,k-1])
    p = np.asarray(points)
    n = np.asarray(normals)
    # В уплотнённом варианте край прилегает ближе к исходным граням.
    gap = .145 if profile is None else .080 + .065*np.asarray(blend)[:,None]
    ref = (p+n*gap)*.001
    final = ref + np.asarray(heights)[:,None]*n*.001
    me = bpy.data.meshes.new(name)
    me.from_pydata(ref, [], faces)
    me.update()
    if (array(me.vertices,'normal',3)*n).sum()<0:
        me.flip_normals()
    me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),dtype=bool))
    me.materials.append(skin.data.materials[0])
    ob = bpy.data.objects.new(name,me)
    coll.objects.link(ob)
    ob['kind'] = 'Skin'
    ob['attachment'] = SKIN
    ob['fit'] = 'Fit.Top' if side else 'Fit.Briefs'
    layer = me.uv_layers.new(name='Atelier')
    corners = array(me.loops,'vertex_index',1,'i').ravel()
    layer.data.foreach_set('uv', np.asarray(uv,'f')[corners].ravel())
    paint = me.color_attributes.new(name='Pigment', type='FLOAT_COLOR', domain='POINT')
    paint.data.foreach_set('color',np.asarray(colors,'f').ravel())
    me.color_attributes.active_color = paint
    def write(key,kind,values,prop='value'):
        attr = me.attributes.new(key,kind,'POINT')
        attr.data.foreach_set(prop,np.asarray(values,'i' if kind=='INT' else 'f').ravel())
    for attr,indices in zip('ABC',np.asarray(anchors).T):
        write('Anchor.'+attr,'INT',indices)
    for attr,values in [('Base.Point',p*.001),('Base.Normal',n),('Weights',weights)]:
        write(attr,'FLOAT_VECTOR',values,'vector')
    write('RimBlend','FLOAT',blend)
    write('LightResponse','FLOAT',lights)
    ob.shape_key_add(name='Basis')
    relief = ob.shape_key_add(name='Relief',from_mix=False)
    relief.data.foreach_set('co',final.astype('f').ravel())
    relief.value = 1.
    ob.active_shape_key_index = 1
    ob.modifiers.new('Surface attachment','NODES').node_group = group
    me.update()
    print(name,len(p),min(heights),max(heights))
    return ob


def build(path):
    if path.exists() or hashlib.sha256(Path(bpy.data.filepath).read_bytes()).hexdigest()!=DIGEST:
        raise ValueError('Ожидаются контрольная копия Body 02 и свободный путь')
    sc = bpy.context.scene
    main = bpy.context.view_layer
    col = bpy.data.collections.new(LAYER)
    sc.collection.children.link(col)
    skin = sc.objects[SKIN]
    group = binding(skin)
    surface = Surface(skin)
    chest = Surface(sc.objects['Fit.Top'])
    for sign,tag in [(1,'L'),(-1,'R')]:
        patch(col,group,skin,surface,chest,'Detail.Areola.'+tag,breast,34,34,sign)
    patch(col,group,skin,surface,Surface(sc.objects['Fit.Briefs']),
          'Detail.Vulva',vulva,36,76)
    study = sc.view_layers.new(STUDY)
    study.layer_collection.children[FIT].exclude = True
    study.use = False
    main.layer_collection.children[LAYER].exclude = True
    sc.render.use_single_layer = True
    bpy.context.window.view_layer = main
    bpy.context.view_layer.update()
    path.parent.mkdir(parents=True,exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)


if __name__=='__main__':
    build(Path(sys.argv[sys.argv.index('--')+1]).resolve())
