import bpy
import numpy as np
from math import sin, cos, pi
from mathutils.bvhtree import BVHTree
from mathutils import Vector


def hair_tree():
    points,tri=[],[]
    for o in bpy.data.collections['03 Hair'].objects:
        m=o.data
        target='Headset.Press'
        data=m.shape_keys.key_blocks[target].data if m.shape_keys and target in m.shape_keys.key_blocks else m.vertices
        start=len(points)
        points.extend(v.co*1000 for v in data)
        tri.extend(tuple(i+start for i in t.vertices) for t in m.loop_triangles)
    return BVHTree.FromPolygons(points,tri,all_triangles=True)

def build():
    tree=hair_tree()
    for side,s in zip('LR',(1,-1)):
        mesh=bpy.data.objects['Headphones.Cup.'+side].data
        # Прогиб валика меняется по окружности. Положение корпуса и шарнира
        # относительно уха остаётся прежним.
        samples=[]
        for i in range(320):
            theta=2*pi*i/320
            outer=-60.
            for radius in np.arange(28.5,42.6,.5):
                u,v=radius*cos(theta),radius*1.157*sin(theta)
                p=tree.ray_cast((160*s,12+u,-14+v),(-s,0,0),110)[0]
                if p:
                    shell=(100 if s>0 else 103)-.042*u+.094*v
                    outer=max(outer,s*p.x-shell)
            samples.append(outer)
        limit=np.maximum.reduce([np.roll(samples,i) for i in range(-6,7)])
        limit=np.mean([np.roll(limit,i) for i in range(-3,4)],axis=0)[::4]
        for i,depth in enumerate(limit):
            row=[mesh.vertices[i+r*80] for r in range(9)]
            surface=lambda v:(100 if s>0 else 103)-.042*(v.co.y*1000-12)+.094*(v.co.z*1000+14)
            heights=np.array([v.co.x*1000*s-surface(v) for v in row])
            ratio=np.clip((depth+1.2)/heights.min(),.075,1.)
            for v,h in zip(row,heights):
                v.co.x=s*.001*(surface(v)+min(0,h)*ratio+max(0,h))
        mesh.update()
    band=bpy.data.objects['Headphones.Band'].data
    for j in range(-56,57):
        t=j*pi/112
        normal=Vector((sin(t),0,cos(t)))
        d=(6.6*np.exp(-((j+41)/11.8)**2) + 5.5*np.exp(-((j-31)/16)**2)
           +2.5*np.exp(-((j+11)/14)**2))
        d*=min(1,(56-abs(j))/7)
        for k in range(18):
            band.vertices[(j+56)*18+k].co+=normal*(d*.001)
    band.update()
