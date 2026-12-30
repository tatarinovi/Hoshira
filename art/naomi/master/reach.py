"""Дополнительная проверка прежнего предельного подъёма с теми же углами, что в RC2."""
from math import radians
from pathlib import Path
import json
import sys
import bpy
from mathutils import Quaternion

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE/'rig')]
from validate_pose import tree
from stage import RIG, SC, setup, shot
import naomi_rig as body


def check(out):
    setup()
    skin=SC.objects[body.SKIN]
    pieces=list(bpy.data.collections['10 Eclipse'].objects)
    for ob in [skin]+pieces:
        if 'Ink' in ob.modifiers:
            ob.modifiers['Ink'].show_viewport=False
    tests=[]
    for method in ('DQ','LBS'):
        for obj in [skin]+pieces:
            next(m for m in obj.modifiers if m.type=='ARMATURE').use_deform_preserve_volume=method=='DQ'
        for t in (0.,.25,.5,.75,1.):
            body.body_pose(RIG,61)
            for s,side in body.SIDES:
                body.rotate(RIG,'Shoulder'+side,body.Y,-s*(15+17*t))
                body.rotate(RIG,'UpperArm'+side,body.Y,-s*(86-5*t))
                p=RIG.pose.bones['UpperArm'+side]
                axis=p.bone.matrix_local.to_3x3().transposed()@body.X
                p.rotation_quaternion=p.rotation_quaternion@Quaternion(axis,radians(-19+4*t))
            bpy.context.view_layer.update()
            dg=bpy.context.evaluated_depsgraph_get()
            surf,_,tri=tree(skin,dg)
            hits=sum(1 for i,j in surf.overlap(surf) if i<j and set(tri[i]).isdisjoint(tri[j]))
            collisions={piece.name:n for piece in pieces if (n:=len(surf.overlap(tree(piece,dg)[0])))}
            result=dict(mode=method,angle_deg=101+12*t,self_contacts=hits,eclipse=collisions)
            tests.append(result)
            print(result,flush=True)
            if t==1:
                shot(out/'raw'/f'extended_{method}.png',18,(0,0,-.593),2.05,720,1080,12)
    (out/'reach.json').write_text(json.dumps(tests,indent=2)+'\n')


if __name__=='__main__':
    check(Path(sys.argv[sys.argv.index('--')+1]).resolve())
