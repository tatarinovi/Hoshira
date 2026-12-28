"""High-top sneakers on a shaped last. Tongue and laces share a profile."""
import bpy
from math import sin, cos, pi, exp
from mathutils import Vector
from studio import Surface, TAU, side, tube, curve, loft, smooth, ellipsoid
from wardrobe import discard, material


def shoe(s, suffix):
    discard("Court sneaker"+suffix, "Court trim"+suffix)
    mesh = Surface("High top"+suffix, "06 Footwear", "Foot"+suffix)

    def pos(x, f, z):
        return s*(33+.112*f+x), f, z

    def sole(p, a):
        x,f,h = p
        w = 1-.08*exp(-((f-7)/24)**2)-.075*max(-cos(a),0)
        lift = 7*smooth(78,109,f)**2+2*smooth(33,48,-f)
        return pos(x*w, f, h-lift)

    def section(h, r, d):
        return (h,0,31,r,d)

    for profile, ink in [
        ([(970,31.8,77),(978,32,77.4),(981,30.5,76),(982,29,74.5)],"Rubber"),
        ([(955,29.3,74),(957,31,76.7),(963,32,77.6),(974,32.4,78),
          (976,32,77.6),(977,31.3,77)],"Butter"),
        ([(969,32.2,77.9),(970,32.6,78.2),(971,32.4,78.15)],"Sole stripe")]:
        loft(mesh, [section(*p) for p in profile], ink, 76, 1, sole, power=.74)

    # Last and toe reinforcement.
    steps = curve([(-43,2,928),(-39,17,918),(-32,23,916),(-19,25,917),
                   (-6,25,916),(10,25,914),(22,25,905),(30,24,908),
                   (42,24,921),(54,25,931),(66,27,937),(76,28,939),
                   (87,26,940),(97,21,942),(102,14,946),(104,2,952)],4)
    rows = []
    for f,w,h in steps:
        row = []
        for j in range(56):
            a = TAU*j/56
            x = w*abs(sin(a))**.81*(-1 if sin(a)<0 else 1)
            z = 961-(961-h)*max(0,cos(a))**.8
            row.append(mesh.point(pos(x,f,z)))
        rows.append(row)
    mesh.grid(rows,lambda i:"Suede" if i<9 else "Leather" if i<46 else "Satin")

    # Ankle cushioning and pull loop.
    rim = []
    for i in range(68):
        a = TAU*i/68
        row = []
        for j in range(12):
            b = TAU*j/12
            x = (21+4.4*cos(b))*sin(a)
            f = -6+(28+4.4*cos(b))*cos(a)
            h = 914-4*cos(a)-6*max(0.,cos(a))**8+5*sin(b)
            row.append(mesh.point(pos(x,f,h)))
        rim.append(row)
    mesh.grid(rim+[rim[0]], "Butter", caps=False)
    tube(mesh,[(*pos(0,f,h),r) for f,h,r in [(-40,941,4),(-44,920,4.7),
         (-42,908,4.8),(-34,910,4.7),(-32,921,4)]],"Cord",4,10,.37)

    # Follow the same curved top for the eyelets, soft tongue and crossing laces.
    def tongue(x, f, offset=0):
        k = next(i for i,step in enumerate(steps) if step[0] >= f)
        start, end = steps[k-1], steps[k]
        _,w,z = Vector(start).lerp(Vector(end),(f-start[0])/(end[0]-start[0]))
        slope = (1-abs(x/w)**(2/.81))**.4
        return pos(x,f,961-(961-z)*slope+offset)

    for sign in (-1,1):
        for addon, color, size in [(0,"Satin",5.5),(-1,"Binding",1.3)]:
            tube(mesh,[(*pos(sign*(x+addon),f,h+size-4),r*size) for x,f,h,r in [
                (23,-25,928,.57),(25,-13,926,.97),(25.5,1,934,1.05),
                (25,9,942,.9),(24,17,956,.39)]],color,3,10,.32,axis=(1,0,0))
        tube(mesh,[(*tongue(sign*15,f),4.2) for f in range(19,75,5)],
             "Butter",2,12)
        for f in range(26,72,11):
            ellipsoid(mesh,tongue(sign*14,f,-3.3),(3.1,2.9,2.9),"Moonstone",12,7)
    for i in range(4):
        for sign in (-1,1):
            path = []
            for j in range(13):
                t = j/12
                f = 26+11*(i+t)
                path.append((*tongue(sign*(28*t-14),f,-2.2-1.6*sign*sin(pi*t)**2),1.85))
            tube(mesh,path,"Cord" if sign>0 else "Binding",2,8,.78,axis=(0,0,1))
    mesh.finish()


def make():
    for name,color in (("Rubber","76505b"),("Sole stripe","d4a9a0"),
                       ("Suede","825d75"),("Leather","eedaca")):
        material(name, color)
    for s,suffix in side.items():
        shoe(s,suffix)


def plant(scene):
    """Reuse the original step, adjusting the two local foot heights for new soles."""
    rig = bpy.data.objects["Naomi"]
    for s,suffix in side.items():
        bone = rig.pose.bones["Foot"+suffix]
        inverse = bone.bone.matrix_local.inverted()
        soles = [inverse @ v.co for v in bpy.data.objects["High top"+suffix].data.vertices
                 if v.co.z < .06]
        keys = []
        for f in range(181,242):
            scene.frame_set(f)
            transform = rig.matrix_world @ bone.matrix
            frame = transform @ bone.matrix_basis.inverted()
            height = min((transform @ p).z for p in soles)
            t = min(f-181,241-f)/30
            target = (.018*sin(pi*min(1.,t/.49))**2 if s==-1 else
                      .025*sin(pi*max(0.,(t-.50)/.50))**2)
            offset = frame.to_3x3().inverted() @ Vector((0,0,target-height))
            keys.append((f, bone.location+offset))
        for f,loc in keys:
            bone.location = loc
            bone.keyframe_insert(data_path="location",frame=f,group=bone.name)
    scene.frame_set(211)
