"""Garment and accessory detail in the unposed mesh, sizes in A2 design units."""
from math import exp
import bpy
from mathutils import Vector as V

S = 1.73/968


def ease(t):
    t = min(1.,max(0.,t))
    return t*t*(3-2*t)


def apply():
    for ob in bpy.context.scene.objects:
        if ob.type!='MESH':
            continue
        name=ob.name
        side=1 if name.endswith('.L') else -1
        if name.startswith('A2 • hand'):
            # No wrist collapse when the arm bends back to the headphones.
            for v in ob.data.vertices:
                h=982-v.co.z/S
                f=ease((h-437)/16)
                ob.vertex_groups['Forearm'+name[-2:]].add([v.index],1-f,'REPLACE')
                ob.vertex_groups['Hand'+name[-2:]].add([v.index],f,'REPLACE')
        if name.startswith(('Eye','A2 •','Lilac')):
            continue
        for v in ob.data.vertices:
            x,y,z = v.co/S
            h = 982-z
            if name=='Box pleats':
                # Clear the forward knee. Deepen the hem of each folded insert.
                flare=ease((h-395)/100)
                y -= 18*flare*ease((-y-8)/61)
                if v.index < 16*126:
                    k = v.index%9
                    if k>=5:
                        y *= 1-.028*flare
                        x *= 1-.028*flare
                x *= 1+.038*flare
            elif name=='Scoop tee':
                h += 9*ease((267-h)/42)*ease((-y+5)/45)
                y -= 1.8*exp(-((h-317-.31*x)/7.2)**2)*ease(-y/28)
            elif name.startswith('Crescent cup'):
                x=4+(x-4)*1.018
                h-=3
            elif name=='Plum headband':
                h-=3
            elif name.startswith('Balloon sleeve'):
                if h<400 and v.index<1620:
                    t=exp(-((h-371-side*(x-140*side)*.43)/10.4)**2)
                    y+=7.7*t*ease(-y/31)
                    x-=side*4*t*ease((abs(x)-146)/31)
                elif v.index>=1620:
                    h += 1
            elif name.startswith('Court sneaker'):
                h-=min(7,max(0,(942-h)*.24))
            elif name.startswith('Tights'):
                drop=ease((h-889)/36)
                y+=6*drop
                x-=.7*side*drop
            v.co=V((x,y,982-h))*S
        ob.data.update()
