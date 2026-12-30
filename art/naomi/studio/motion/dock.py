"""Подход к доку. Перемещения корня записываются в Action."""
from mathutils import Vector
from .library import ease

STOP=193
DISTANCE=2.56
FLOOR=-1.555
DURATION=360


def pose(rig,t):
    from . import stride, recline
    return (stride if t<=STOP else recline).pose(rig,t)


def ground(rig, clip):
    """Привязываем подошвы, затем край юбки к опоре. Расчёт только при сборке."""
    import bpy
    scene = bpy.context.scene
    previous = scene.frame_current
    basis = [(pb,pb.matrix_basis.copy()) for pb in rig.pose.bones]
    properties = {k: v for k,v in rig.items() if isinstance(v,float)}
    animation = rig.animation_data
    assert animation.action is None
    root = rig.pose.bones['Root']
    origin = root.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,1))
    curves = clip.layers[0].strips[0].channelbags[0].fcurves
    tracks = [curves.find(root.path_from_id('location'),index=i) for i in range(3)]
    supports = [ob for ob in bpy.data.collections['10 Eclipse'].objects
                if ob.name.startswith(('Eclipse.Platform.', 'Eclipse.Skirt.', 'Eclipse.Boot.'))]
    supports.append(bpy.data.objects['Skin.CrownToFeet'])
    previous_ink = [(m,m.show_viewport) for ob in supports for m in ob.modifiers if m.name=='Ink']
    corrections = []
    try:
        for m,_ in previous_ink:
            m.show_viewport = False
        animation.action = clip
        animation.action_slot = clip.slots[0]
        loop = clip.name == 'Dock.Breathe'
        for f in ([1] if loop else range(STOP+1, DURATION+2)):
            scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            height = min(o.evaluated_get(dg).bound_box[0][2] for o in supports)
            if loop:
                # При дыхании высоту опоры удерживаем по точке стыка.
                corrections.append((1, FLOOR-height))
            else:
                corrections.append((f,(FLOOR-height)*ease(f,STOP+1,STOP+6)))
        for curve, weight in zip(tracks,origin):
            if abs(weight)<1e-6:
                continue
            if loop:
                for key in curve.keyframe_points:
                    key.co.y += weight*corrections[0][1]
            else:
                for f,dz in corrections:
                    key=curve.keyframe_points[f-1]
                    assert key.co[0]==f
                    key.co.y+=weight*dz
        for curve in tracks:
            curve.update()
    finally:
        scene.frame_set(1)
        animation.action = None
        for pb,matrix in basis:
            pb.matrix_basis = matrix
        for k,v in properties.items():
            rig[k]=v
        for m,flag in previous_ink:
            m.show_viewport = flag
        scene.frame_set(previous)
