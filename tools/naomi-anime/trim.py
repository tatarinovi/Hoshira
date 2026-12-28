"""Bound, editable piping on the cuffs, sweatshirt and court shoes."""
from math import sin, cos, exp, pi
import bpy
import bmesh
from mathutils import Vector as V

S = 1.73/968


def form(name, owner, bone, sections):
    old=bpy.data.objects.get(name)
    if old:
        mesh=old.data
        bpy.data.objects.remove(old,do_unlink=True)
        if not mesh.users:
            bpy.data.meshes.remove(mesh)
    obj=bpy.data.objects[owner]
    coords=[]
    faces=[]
    ids=[]
    names=[]
    for rows,swatch,closed in sections:
        if swatch not in names:
            names.append(swatch)
        start=len(coords)
        for row in rows:
            for x,f,h in row:
                coords.append((x*S,-f*S,(982-h)*S))
        m=len(rows[0])
        for i in range(len(rows) if closed else len(rows)-1):
            a=start+i*m
            b=start+((i+1)%len(rows))*m
            for j in range(m):
                k=(j+1)%m
                faces.append((a+j,b+j,b+k,a+k))
                ids.append(names.index(swatch))
        if not closed:
            faces.extend([tuple(range(start,start+m)),tuple(range(len(coords)-1,len(coords)-m-1,-1))])
            ids.extend([names.index(swatch)]*2)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(coords,[],faces)
    mesh.update()
    for title in names:
        mesh.materials.append(bpy.data.materials[title])
    for p in mesh.polygons:
        p.material_index=ids[p.index]
        p.use_smooth=True
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    new=bpy.data.objects.new(name,mesh)
    obj.users_collection[0].objects.link(new)
    new.vertex_groups.new(name=bone).add(list(range(len(coords))),1,'REPLACE')
    new.parent=obj.parent
    new.modifiers.new('Naomi • joints','ARMATURE').object=obj.parent
    return new


def pipe(path):
    rows=[]
    normal=V((0,1,0))
    for i,(x,f,h,r) in enumerate(path):
        axis=(V(path[min(len(path)-1,i+1)][:3])-V(path[max(0,i-1)][:3])).normalized()
        cross=axis.cross(normal).normalized()
        normal=cross.cross(axis).normalized()
        rows.append([V((x,f,h))+r*(cos(a*pi/5)*cross+sin(a*pi/5)*normal) for a in range(10)])
    return rows


def apply():
    for side,b in [(-1,'.R'),(1,'.L')]:
        rings=[]
        # A low padded rim that rises into a separate tongue.
        rim=[]
        for i in range(64):
            t=pi*i/32
            row=[]
            for j in range(12):
                a=j*pi/6
                f=-5+(28+3*cos(a))*cos(t)
                x=side*(33+.10*f)+(20+.8*cos(t)+3.6*cos(a))*sin(t)
                h=915-4*cos(t)-7*max(0,cos(t))**8+5.8*sin(a)
                row.append((x,f,h))
            rim.append(row)
        rings.append((rim,"Canvas",True))
        for level,radius in [(970,29.28),(977,29.4)]:
            edge=[]
            for i in range(88):
                a=i*pi/44
                row=[]
                for j in range(8):
                    t=j*pi/4
                    f=27+(70+.74*cos(t))*abs(cos(a))**.61*(1 if cos(a)>0 else -1)
                    x=(radius+.74*cos(t))*abs(sin(a))**.61*(1 if sin(a)>0 else -1)
                    row.append((side*(33+.10*f+x),f,level+.76*sin(t)))
                edge.append(row)
            rings.append((edge,"Sand",True))
        for i in range(4):
            path=[]
            for j in range(12):
                u=j/11
                f=23+i*9+9*u
                x=-14+28*u
                h=898+i*7+6*u+5*(x/15)**2
                path.append((side*(33+f*.10+x),f,h,1.34))
            rings.append((pipe(path),"Mauve",False))
        form('Court trim'+b,'Court sneaker'+b,'Foot'+b,rings)

        # The upturned lapels turn back on themselves at the zipper.
        lapel=[]
        for i in range(30):
            u=i/29
            x=86-24*u
            depth=17+67*(1-(1-u)**1.62)
            h=200+19*u+26*u*u
            w=2.2+9.4*sin(pi*u)**.88
            lapel.append([(side*(x+w*cos(j*pi/8)),depth+3.1*sin(j*pi/8),
                           h+cos(j*pi/8)*w*(.8-u)) for j in range(16)])
        fold=[]
        for u in [i/30 for i in range(31)]:
            x=86-24*u-(2.2+9.4*sin(pi*u)**.88)
            fold.append((side*x,18+67*(1-(1-u)**1.62),200+19*u+26*u*u-(.8-u)*(86-24*u-x),1.1))
        form('Collar'+b,'Open bomber','Chest',[(lapel,'Oat',False),(pipe(fold),'Canvas',False)])
        # Piping around the top of the ribbed wrist, attached to the forearm.
        rim=[]
        for i in range(48):
            t=pi*i/24
            rim.append([(side*161+(22.2+2.55*cos(a*pi/5))*sin(t),
                        6+(24.9+2.55*cos(a*pi/5))*cos(t),
                        439-side*6*sin(t)+2.75*sin(a*pi/5)) for a in range(10)])
        form('Cuff binding'+b,'Balloon sleeve'+b,'Forearm'+b,[(rim,'Rib',True)])
