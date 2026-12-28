"""Continuous quad surface from the shoulder to the five fingertips."""
import bpy
from math import sin, cos, pi, exp, atan2
from mathutils import Quaternion, Vector as V
from studio import S, TAU, Surface, smooth, blend, shade, srgb, side, curve, world
from wardrobe import BODY, JACKET, OUTFIT

# Ring cross sections (torso to wrist) in illustration space.
ARM = [(65, 1, 194, 9, 12), (74, 3, 201, 20, 22), (83, 4, 223, 25, 26),
       (88, 4, 238, 24, 25), (97, 3, 258, 22, 23), (105, 0, 282, 20, 21),
       (114, -3, 305, 17.4, 18), (119,-5,319,16.3,17.2), (125,-4,332,17,18),
       (130,-2,348,18,18), (138,1,369,16.7,16), (146,4,392,13.7,14),
       (155,7,419,11.3,11.1), (160,8,437,10.6,9.3), (163,8,448,11,9)]

# Shoulder and wrist landmarks in the headphone view. The arm is foreshortened.
BENT = [(258,0,184), (245,2,190), (236,2,205), (226,2,222), (215,1,242),
        (201,2,271), (186,9,301), (181,23,313), (183,39,307), (188,53,291),
        (195,66,270), (202,76,250), (212,85,224), (218,88,209), (222,87,200)]

SKIN = srgb("ffd0b6")
ROSE = srgb("e78f81")


def blush(amount):
    return tuple(a+(b-a)*amount for a,b in zip(SKIN,ROSE))


def axes(tangent, across, sign):
    t = tangent.normalized()
    u = (across - across.project(t)).normalized()
    v = sign*t.cross(u)
    return u, v


def rectangular(j, count=16):
    # The perimeter of the transverse palm grid. Fingers share the web edges.
    if j <= count:
        return 2*j/count-1, 1.
    if j <= count+4:
        return 1., 1-(j-count)/2
    if j <= count*2+4:
        return 1-(j-count-4)*2/count, -1.
    return -1., -1+(j-count*2-4)/2


def rounded(j, count=16):
    x,y = rectangular(j,count)
    return x*(1-.5*y*y)**.5, y*(1-.5*x*x)**.5


def skin_weights(b, z):
    if z < 270:
        return blend("Chest", "UpperArm"+b, smooth(191,239,z))
    if z < 388:
        return blend("UpperArm"+b, "Forearm"+b, smooth(298,341,z))
    return blend("Forearm"+b, "Hand"+b, smooth(432,453,z))


def correction(obj, coords):
    # Invert the actual blended skin matrix so the same vertices form the bent arm.
    rig = bpy.data.objects['Naomi']
    scene = bpy.context.scene
    cam = bpy.data.objects['A2 • gesture']
    scene.frame_set(211)
    transform = cam.matrix_world.inverted() @ rig.matrix_world
    scale = cam.data.ortho_scale/1024
    obj.shape_key_add(name="Basis")
    key = obj.shape_key_add(name="Reach", from_mix=False)
    matrices = []
    for group in obj.vertex_groups:
        b = rig.pose.bones[group.name]
        matrices.append(transform @ b.matrix @ b.bone.matrix_local.inverted())
    assert len(coords)==len(key.data)
    for vertex, pos in zip(obj.data.vertices, coords, strict=True):
        x,f,h = pos
        terms = [matrices[g.group]*g.weight for g in vertex.groups]
        m = sum(terms[1:], terms[0])
        key.data[vertex.index].co = m.inverted() @ V(((x-300)*scale, (512-h)*scale, f*scale-4))
    for f,v in ((181,0.),(211,1.),(241,0.)):
        key.value = v
        key.keyframe_insert(data_path='value', frame=f)


def arm_mesh(s, bent, layer):
    b = side[s]
    bare = layer=='skin'
    short = layer=='shirt'
    name,group = {'skin':('Arm and hand',BODY), 'shirt':('Knit sleeve',OUTFIT),
                  'jacket':('Bolero sleeve',JACKET)}[layer]
    mesh = Surface(name+b, group, 'Hand'+b)
    rest = curve(ARM,4)
    path = curve(BENT,4) if bent else [(s*x,y,h) for x,y,h,w,d in rest]
    path = [V(p) for p in path]
    rows = []
    for i,(_,_,height,w,d) in enumerate(rest):
        t = i/4
        if short and t>4.5 or layer=='jacket' and t>13.25:
            break
        tangent = path[min(i+1,len(path)-1)] - path[max(i-1,0)]
        across = V((s*.70, -.72, 0.))
        if bent:
            across = V((-.7,-.72,0)).lerp(V((.40,.53,.74)),smooth(5,13,t))
        u,v = axes(tangent,across,s)
        center = path[i]
        row = []
        for j in range(40):
            a,c = rounded(j)
            if bare:
                crease = exp(-((t-7)/.55)**2)
                tone = blush(.04+.17*crease+.10*smooth(11,14,t)+.13*max(0.,-c))
                extra = 0.
            elif short:
                extra = 3.4+1.4*exp(-((t-4.25)/.17)**2)
                tone = shade(srgb('483346'), .81+.17*c)
            else:
                gather = smooth(10,12,t)*(1-smooth(12,12.85,t))
                extra = 7.3+3.1*exp(-((t-3.1)/1.9)**2)+gather*(4+1.6*cos(j*.94))
                extra += sin(6*t+1.5*a-1.6*c)*exp(-((t-8)/2.1)**2)*1.6
                extra -= 3.1*smooth(12,12.5,t)
                tone = shade(srgb("f6e1d3"), .9+.07*c+.05*sin(6*t+a))
            p = center + u*(w+extra)*a + v*(d+extra)*c
            row.append(mesh.point(p,color=tone,bone=skin_weights(b,height)))
        rows.append(row)
    if not bare:
        def fabric(i):
            t=i/4
            if short:
                return 'Satin' if t==4 else 'Mercerised'
            if t>=12.25:
                return "Satin" if t==12.75 else "Grosgrain"
            if t in (3.,3.25):
                return "Binding" if t==3 else "Satin"
            return 'Cashmere'
        mesh.grid(rows,fabric,True,False)
        mesh.face(rows[0], 'Mercerised' if short else 'Cashmere')
        return mesh
    mesh.grid(rows,'Silhouette',True,False)
    mesh.face(rows[0], 'Silhouette')
    palm(mesh, rows[-1], path[-1], u, v, s, bent)
    return mesh


def palm(mesh, wrist, base, start_u, start_v, s, bent):
    # Flatten the metacarpals over the length of the palm, keeping a thumb web.
    if bent:
        axis = V((.70,-.47,-.58)).normalized()
        across = V((.36,.55,.72))
    else:
        axis = V((s*.22,.08,1.)).normalized()
        across = V((s*.75,-.67,0.))
    u,v = axes(axis,across,s)
    center = base+axis*31
    rings = [wrist]
    for i in range(1,9):
        t=i/8
        w=11+4.15*smooth(.0,.68,t)-.55*t
        d=9+1.05*sin(t*pi)-4.5*t*t
        origin=base.lerp(center,t)
        row=[]
        for j in range(40):
            if 3 <= i <= 5 and 37 <= j <= 39:
                row.append(None)  # interior of the thumb opening
                continue
            x,y=rectangular(j)
            a,c=rounded(j)
            flat=smooth(0.,1.,t)
            a+=flat*(x-a)
            c+=flat*(y*(1-.18*x*x)-c)
            p=(origin + start_u.lerp(u,flat)*a*w + start_v.lerp(v,flat)*c*d
               - axis*(t*t*(3.7*x*x+1.75*x)))
            row.append(mesh.point(p,color=blush(.07+.14*t*t+.06*abs(a))))
        rings.append(row)
        for j in range(40):
            if 3<=i<=6 and j>=36:
                continue
            k=(j+1)%40
            prev=rings[-2]
            mesh.face((prev[j],prev[k],row[k],row[j]),'Silhouette')
    rim = rings[-1]
    webs = [[rim[i%40] for i in (0,39,38,37,36)]]
    for k in (4,8,12):
        front, back = rim[k],rim[36-k]
        web = [front]
        for j in (1,2,3):
            p = mesh.xyz[front].lerp(mesh.xyz[back],j/4)
            web.append(mesh.point((p.x/S,-p.y/S,982-p.z/S),color=blush(.34)))
        webs.append(web+[back])
    webs.append(rim[16:21])
    for k in range(4):
        base_ring = (rim[4*k:4*k+4]+webs[k+1][:4]
                     +[rim[36-i] for i in range(4*k+4,4*k,-1)]+webs[k][:0:-1])
        if bent:
            guide = [
              [(251,62,162),(264,55,151),(274,45,149),(281,39,150)],
              [(256,68,162),(267,60,152),(280,50,151),(289,44,154)],
              [(257,72,166),(267,65,158),(277,57,156),(284,51,157)],
              [(255,76,172),(263,68,166),(271,62,162),(278,54,162)]][k]
        else:
            guide=[]
            for length, bend in ((.17,0.),(.45,.055),(.76,.24),(1.,.50)):
                a = ((k-1.5)*7.42 + (-2.45,-1.2,-.25,1.8)[k]*length)
                dist = (29,32.5,29.3,21.5)[k]
                p = (center + u*a + axis*(length*dist-(0,0,1.3,4.)[k])
                     - v*((.56+.24*k)*bend*dist))
                guide.append(p)
        finger(mesh,base_ring,k,guide,u,s)
    # The thumb branches from the radial side of the palm instead of the wrist.
    ring = ([rings[i][36] for i in range(2,6)]+rings[6][36:40]
            +[rings[i][0] for i in range(6,2,-1)]+[rings[2][j] for j in (0,39,38,37)])
    if bent:
        guide = [(237,70,181),(245,59,180),(250,53,175),(255,49,171)]
    else:
        guide = [base+axis*h-u*a-v*d for h,a,d in
                 ((18,15,2),(24,18,6),(31,19.5,10),(37,18,13))]
    finger(mesh,ring,4,guide,axis,s)


def finger(mesh, ring, k, guide, across, s):
    origin=sum((mesh.xyz[i] for i in ring), V())/len(ring)
    p0=V((origin.x/S,-origin.y/S,982-origin.z/S))
    points=[V(p) for p in curve([p0]+guide,4)]
    radius=(3.90,3.85,3.55,3.15,4.45)[k]
    prev=ring
    for i in range(1,len(points)):
        t=i/(len(points)-1)
        tangent=points[min(i+1,len(points)-1)]-points[i-1]
        u,v=axes(tangent,across,s)
        across=u
        size=radius*(1-.38*t+.045*exp(-((t-.45)/.09)**2)+.04*exp(-((t-.76)/.065)**2))
        size*=max(.10,(1-smooth(.86,1.,t)**2)**.5)
        row=[]
        for j in range(16):
            a,c = rounded(j,4)
            p = points[i]+size*(a*u+c*v*.91)
            color = blush(.05+.18*t+.12*exp(-((t-.49)/.1)**2)+.08*(1-c))
            row.append(mesh.point(p,color=color))
        mesh.bridge(prev,row,lambda j:(('Buff' if t<.9 else 'Nail silk') if j in (1,2) and .74<t<.97 else 'Silhouette'))
        prev=row
    mesh.face(prev,'Silhouette')


def roll():
    # Carry pronation in the skeleton. Linear blends of two nearly opposite
    # palm orientations otherwise flatten the wrist halfway to the cup.
    bones = bpy.data.objects['Naomi'].pose.bones
    for name, angle in (('Forearm.R', 46), ('Hand.R', 111)):
        bone = bones[name]
        bone.rotation_quaternion = bone.rotation_quaternion @ Quaternion((0,1,0), angle*pi/180)
        bone.keyframe_insert(data_path='rotation_quaternion', frame=211, group=name)
        bpy.context.view_layer.update()
    bpy.context.scene.frame_set(211)


def make():
    roll()
    for s in (-1,1):
        for layer in ('skin','shirt','jacket'):
            mesh=arm_mesh(s,False,layer)
            obj=mesh.finish()
            if s==-1:
                pose=arm_mesh(s,True,layer)
                correction(obj,[(p.x/S,-p.y/S,982-p.z/S) for p in pose.xyz])
