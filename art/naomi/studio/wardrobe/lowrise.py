"""Локальная правка посадки поверх зафиксированной сборки 08, размеры в мм."""
import sys
from pathlib import Path
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from master.portable import data
from master.eclipse import hem
from studio.wardrobe.assemble import WardrobePackage


def smooth(t):
    u = np.clip(t, 0, 1)
    return u*u*(3-2*u)


def fit(name, points):
    outfit, part = name.split('.', 1)
    x, y, h = points.T
    if outfit == 'Nova' and part.startswith(
            ('Waist', 'Belt', 'Buckle', 'Keepers', 'Holes', 'Skirt.')):
        # Переносим весь запах, окантовку и подкладку. На каждой
        # вертикали от пояса до подола сохраняется длина полотна.
        back = smooth((y+75)/165)
        dh = 65 - 12*back
        a = np.interp(h,[470,510,560,625,650],[1,.76,.38,.05,0])
        dx = x*(.285*a + .061*smooth((485-h)/45))
        dy = (y*.097 + 1)*a
        dy += 26*smooth((y-10)/70)*smooth((h-430)/100)*smooth((665-h)/100)
        dy -= 3*smooth(-y/55)*a
        if part == 'Buckle':
            dx = np.full_like(x, x.mean()*.285)
            dy = np.full_like(y, -10.)
        return dx, dy, dh
    if outfit == 'Lunaria' and part.startswith(('Shorts','Obi')):
        # Шаговый шов и низ шорт остаются на месте.
        a = smooth((590-h)/86) if part.startswith('Shorts') else np.ones_like(h)
        dh = (33 - 10*smooth((y+70)/155))*a
        dx = x*.12*a
        dy = (y*.086 + 2)*a + 11*smooth(y/70)*smooth((593-h)/70)
        dy -= 4*smooth(-y/60)*a
        if part.startswith('Obi.'):
            dx = np.full_like(x, 8)
            dy = -9 - .12*np.clip(h-500,0,100)
            dh *= smooth((750-h)/200)
        return dx, dy, dh


def reweight(obj, i, values):
    for g in list(obj.data.vertices[i].groups):
        obj.vertex_groups[g.group].remove([i])
    for key, weight in values.items():
        if weight > 1.e-6:
            group = obj.vertex_groups.get(key) or obj.vertex_groups.new(name=key)
            group.add([i], float(weight), 'REPLACE')


def adjust(obj):
    mesh = obj.data
    scale = np.array([1000.,1000.,-1000.])
    points = data(mesh.vertices,'co',3)*scale
    change = fit(obj.name,points)
    if change is None:
        return
    delta = np.column_stack(change)
    # Переносим существующие ключи ткани вместе с базисом. Амплитуда
    # движения у ремня меньше, свободный нижний край остаётся прежним.
    keys = mesh.shape_keys
    if keys:
        for key in keys.key_blocks:
            xyz = data(key.data,'co',3)*scale
            if key.name.startswith('Skirt.') and '.Skirt.' in obj.name:
                xyz = points + (xyz-points)*smooth((points[:,2:3]-465)/105)
            key.data.foreach_set('co', ((xyz+delta)/scale).astype('f').ravel())
    mesh.vertices.foreach_set('co', ((points+delta)/scale).astype('f').ravel())
    if ".Skirt." in obj.name:
        hem._bind(obj, (points+delta)/scale)
    for i in np.flatnonzero(abs(delta[:,2]) > .001).tolist():
        x, y, h = points[i]+delta[i]
        if obj.name.startswith('Lunaria.Obi.'):
            t = smooth((h-519)/264)
            weights = {'Hips':(1-t)**2,'Bend.UpperLeg.L':2*t*(1-t),'UpperLeg.L':t*t}
        elif h < 549 and '.Skirt.' not in obj.name:
            spine = .15*smooth((525-h)/40)
            weights = {'Spine':spine,'Hips':1-spine}
        else:
            continue
        reweight(obj,i,weights)
    mesh.update()


if __name__ == '__main__':
    out = Path(sys.argv[sys.argv.index('--')+1]).resolve()
    out.mkdir(parents=True,exist_ok=True)
    if any((out/name).exists() for name in ('Naomi-Wardrobe.blend', 'Wardrobe.glb')):
        raise FileExistsError('Используйте новый рабочий каталог')
    scene = bpy.context.scene
    assert not scene.get('Wardrobe.LowRise') and Path(bpy.data.filepath).parent != out
    for obj in scene.objects:
        if obj.type=='MESH' and obj.name.startswith(('Nova.', 'Lunaria.')):
            adjust(obj)
    scene['Wardrobe.LowRise'] = 1
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Naomi-Wardrobe.blend'), compress=True)
    (out/'Naomi-Wardrobe.blend').chmod(0o600)
    WardrobePackage().write_catalogue(out)
