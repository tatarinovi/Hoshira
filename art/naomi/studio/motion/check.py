"""Проверка в изолированной копии Blender. Входной .blend никогда не сохраняется."""
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from studio.motion import library
from master.eclipse.hem import CHANNELS


def neutral(rig):
    assert not rig.animation_data.action
    for bone in rig.pose.bones:
        assert bone.location.length < 1e-6 and abs(bone.rotation_quaternion.w-1) < 1e-6, bone.name
    assert not any(v for k, v in rig.items() if isinstance(v, float))


def bake(rig, path):
    dest = Path(path).resolve()
    assert not dest.exists() and dest.suffix == '.blend'
    old_actions = set(bpy.data.actions.keys())
    library.build(rig)
    bpy.context.scene.frame_set(1)
    neutral(rig)
    assert set(bpy.data.actions.keys()) == old_actions | set(library.LENGTHS)
    bpy.ops.wm.save_as_mainfile(filepath=str(dest), compress=True)
    dest.chmod(0o600)


def channels(action, length):
    assert tuple(action.frame_range) == (1, length+1)
    assert len(action.slots) == 1 and action.use_fake_user
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    seam = {}
    for c in curves:
        key = c.data_path, c.array_index
        values = np.array([k.co.y for k in c.keyframe_points])
        assert np.isfinite(values).all(), key
        if action.name not in ('Dock.Rest','Headset.On','Headset.Off'):
            assert abs(values[0]-values[-1]) < 1e-6, key
        if key[0]!='pose.bones["Root"].location':
            assert abs(values).max() <= 1.00001, key
        if c.data_path.endswith('rotation_quaternion'):
            assert np.max(abs(np.diff(values))) < .16, (action.name, key)
        seam[key] = values[0]
    assert sum('"Hair.' in k for k, i in seam) == 19*4
    assert all((f'["{name}"]', 0) in seam for name in CHANNELS)
    return seam


def check(rig):
    scene = bpy.context.scene
    assert scene.render.fps / scene.render.fps_base == 30
    bones = rig.pose.bones
    # При проверке костей не требуется вычислять контуры и скиннинг.
    for obj in scene.objects:
        if obj.type == "MESH":
            for mod in obj.modifiers:
                mod.show_viewport = False
    common = None
    for name, length in library.LENGTHS.items():
        clip = bpy.data.actions[name]
        seam = channels(clip, length)
        if common is None:
            common = seam
        assert seam.keys() == common.keys()
        if name=='Dock.Breathe':
            # Сравниваем матрицы костей на стыке. У q и −q одинаковая ориентация.
            rig.animation_data.action = bpy.data.actions['Dock.Rest']
            rig.animation_data.action_slot = rig.animation_data.action.slots[0]
            scene.frame_set(library.LENGTHS['Dock.Rest']+1)
            endpoint = np.array([b.matrix.copy() for b in bones])
            heights = []
        elif name not in ('Headset.On','Headset.Off'):
            assert all(abs(v-common[k]) < 1e-5 for k, v in seam.items()), name
        else:
            if name == 'Headset.Off':
                assert all(abs(v-common[k]) < 1e-5 for k, v in seam.items()), name
                seam = { (c.data_path, c.array_index): c.keyframe_points[-1].co.y for c in clip.layers[0].strips[0].channelbags[0].fcurves }
            assert seam['["Phones.Down"]',0]>.99 and seam['["Phones.Side"]',0]>.9
            for c in clip.layers[0].strips[0].channelbags[0].fcurves:
                if c.data_path.endswith('rotation_quaternion'):
                    continue
                assert abs(c.keyframe_points[-1 if name=='Headset.On' else 0].co.y-common[c.data_path,c.array_index])<1e-5, c.data_path
        rig.animation_data.action = clip
        rig.animation_data.action_slot = clip.slots[0]
        peaks = [0., 0.]
        wrists = []
        for f in range(1, length+2):
            scene.frame_set(f)
            if name=='Dock.Breathe':
                if f==1:
                    assert np.max(abs(np.array([b.matrix.copy() for b in bones])-endpoint))<.0001
                heights.append([bones[k].tail.z for k in ('Chest','Hand.L')])
                continue
            if name=='Dock.Rest':
                from studio.motion.dock import STOP, DISTANCE
                from studio.motion import stride
                root=bones['Root']
                if f-1<=STOP:
                    stride.check(bones,f-1)
                if f==length+1:
                    assert abs(root.head.x-(DISTANCE+.059))<1e-5
                    assert bones['Head'].head.x+0.5 < bones['Hips'].head.x
                    assert abs(bones['Head'].head.z-bones['Hips'].head.z)<.14
                continue
            wrists.append([bones['Hand'+side].head.z for _,side in library.SIDES])
            standing = []
            for i, (s, side) in enumerate(library.SIDES):
                foot = bones['AnkleFoot'+side]
                rest = foot.bone.head_local
                gap = foot.head.z-rest.z
                peaks[i] = max(peaks[i], gap)
                assert gap > -.00001
                standing.append(abs(gap) < .00001)
                if name not in ('Turn.90','Edge.Back'):
                    assert (foot.head-rest).length < .00001
                    assert (foot.tail-foot.bone.tail_local).length < .00001
                if name == 'Edge.Lean' and 59 <= f <= 150:
                    palm = bones['Hand'+side]
                    if f == 59:
                        if i == 0:
                            targets = []
                        targets.append(palm.tail.copy())
                    assert (palm.head-Vector((s*.225, -.256, -.489))).length < .00001
                    assert (palm.tail-targets[i]).length < .00001
            assert any(standing), (name, f)
            if name=='Headset.On' and f==length+1:
                from mathutils import Quaternion
                for bone in bones:
                    path=bone.path_from_id('rotation_quaternion')
                    if (path,0) in common:
                        start=Quaternion(tuple(common[path,i] for i in range(4)))
                        assert abs(start.dot(bone.rotation_quaternion))>0.99999, bone.name
            if name=='Stretch' and f==97:
                assert min(bones['Hand'+side].tail.z for _,side in library.SIDES) > .19
            if name == 'Turn.90' and 75 <= f <= 100:
                root = bones['Root']
                facing = (root.tail-root.head).normalized()
                assert (facing-Vector((1, 0, 0))).length < .00001
        if name=='Dock.Breathe':
            motion=np.ptp(heights,axis=0)
            print('Грудная клетка и кисть, размах в мм', motion*1000)
            assert motion[0]>.002 and motion[1]>.145
        if name in ('Petting','Music.Nod','Headset.On'):
            excursions = np.ptp(wrists,axis=0)
            if name=="Petting":
                # Одна ладонь у сердца, второе запястье остаётся внизу.
                assert max(excursions)>.25 and .015<min(excursions)<.09, excursions
                continue
            if name=='Music.Nod':
                assert .025<min(excursions) and max(excursions)<.19,excursions
            else:
                assert max(excursions)>.25 and min(excursions)>.1, excursions
        if name == 'Turn.90':
            assert .029 < min(peaks) < .031
        print(name, length+1, 'кадров, стык и опоры проверены', flush=True)


def intersect(left, right):
    # Вдали от начала координат BVH с float32 иногда сообщает контакт
    # у близких складок ушной раковины. Проверяем кандидата разделяющими
    # осями в локальных координатах с двойной точностью.
    a, b = left.astype('d') - left[0], right.astype('d') - left[0]
    u, v = np.roll(a,-1,axis=0)-a, np.roll(b,-1,axis=0)-b
    n, m = np.cross(u[0],u[1]), np.cross(v[0],v[1])
    axes = [n,m,*np.cross(u,n),*np.cross(v,m)]
    axes.extend(np.cross(u[:,None],v[None,:]).reshape(-1,3))
    for axis in axes:
        p, q = a@axis, b@axis
        if p.max()<q.min() or q.max()<p.min():
            return False
    return True


def contacts(rig, mode, step, names):
    # Временная конфигурация только в памяти этого процесса.
    assert mode in ('DQ', 'LBS') and step > 0
    layer = bpy.context.view_layer
    for name in ('04 Cat ears', '11 Clips', '12 Headphones'):
        layer.layer_collection.children[name].exclude = False
    layer.update()
    for obj in bpy.context.scene.objects:
        for m in obj.modifiers:
            if m.type == 'ARMATURE':
                m.use_deform_preserve_volume = mode == 'DQ'
            if m.name == 'Ink':
                m.show_viewport = False
    body = bpy.data.objects['Skin.CrownToFeet']
    parts = list(bpy.data.collections['10 Eclipse'].objects)
    parts += [o for o in bpy.data.collections['03 Hair'].objects
              if o.name not in ('Hair.Scalp', 'Hair.Temple.Back')]
    issues = []
    for name in names or library.LENGTHS:
        clip = bpy.data.actions[name]
        rig.animation_data.action = clip
        rig.animation_data.action_slot = clip.slots[0]
        for f in range(1, library.LENGTHS[name]+2, step):
            bpy.context.scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            mesh = body.evaluated_get(dg).data
            xyz = np.empty((len(mesh.vertices), 3), dtype='f')
            tri = np.empty((len(mesh.loop_triangles), 3), dtype='i')
            mesh.vertices.foreach_get('co', xyz.ravel())
            mesh.loop_triangles.foreach_get('vertices', tri.ravel())
            surface = BVHTree.FromPolygons(xyz, tri, all_triangles=True)
            if any(i < j and set(tri[i]).isdisjoint(tri[j]) and intersect(xyz[tri[i]],xyz[tri[j]])
                   for i, j in surface.overlap(surface)):
                issues.append((name, f, body.name))
            for obj in parts:
                if surface.overlap(BVHTree.FromObject(obj, dg)):
                    issues.append((name, f, obj.name))
        print(name, mode, 'контакты', [row for row in issues if row[0] == name], flush=True)
    assert not issues, issues


if __name__ == '__main__':
    rig = bpy.data.objects['NaomiRig']
    neutral(rig)
    args = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    if not args:
        check(rig)
    elif args[0] == 'build':
        bake(rig, args[1])
    elif args[0] == 'contacts':
        contacts(rig, args[1], int(args[2]), args[3:])
    else:
        raise ValueError(args)
