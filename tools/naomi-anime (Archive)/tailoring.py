"""Retouch the sculpt in local space, preserving surface UVs."""
from math import exp
import bpy
S=1.73/968


def apply(scene):
    for ob in scene.objects:
        if ob.type != 'MESH' or not ob.name.startswith('A2 • '):
            continue
        for v in ob.data.vertices:
            x,y,z = v.co/S
            h = 982-z
            if ob.name.endswith("cheeks and jaw"):
                # Give the chin a rounder transition into the jaw below the smile.
                v.co.x += S*x*.083*exp(-((h-158)/10)**2)
                v.co.z += S*.88*exp(-((h-169)/4)**2)
            elif ob.name.endswith("swept fringe"):
                v.co.x += S*(2.4*exp(-((h-67)/28)**2)-3.4*exp(-((h-115)/12)**2))
            elif ob.name.endswith("temple point"):
                v.co.x += S*2.7*exp(-((h-81)/21)**2)
            elif ob.name.endswith("pinned fringe"):
                v.co.x -= S*2.4*exp(-((h-121)/16)**2)
            elif ob.name.endswith("flyaway"):
                v.co.x -= S*1.65*exp(-((h-117)/19)**2)
            elif ob.name.endswith('outer wisp'):
                v.co.x += S*4*exp(-((h-131)/22)**2)
        ob.data.update()
