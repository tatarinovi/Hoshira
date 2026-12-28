"""Naomi A2. Model the face front, cheeks, swept fringe and side parting."""
from math import cos, exp, pi, sin, sqrt
from mathutils import Vector
from studio import (Surface, blend, clamp, curve, paint, shade, side, smooth,
                    srgb, TAU, tube)
import portrait

# Height, half-width, front and back depths of the skull.
SECTIONS = curve([
    (35,6,5,-11),(42,30,29,-42),(56,48,46,-59),(80,54,53,-66),
    (95,51,52,-63),(108,48,48,-57),(115,47,48,-54),
    (124,42.8,50,-47),(132,39.8,51,-37),(140,35.8,51,-27),
    (148,29.45,50,-17),(155,22.25,48,-4),(163,13.3,46,10),
    (168.6,5.8,42,27),(169.54,.9,38,35)], 14)


def depth(x, z):
    for a, b in zip(SECTIONS, SECTIONS[1:]):
        if z <= b[0]:
            t = clamp((z-a[0])/(b[0]-a[0]))
            r, f, back = (u+t*(v-u) for u, v in zip(a[1:], b[1:]))
            break
    else:
        return 36
    u = min(1, abs(x)/r)
    nose = (4.87*exp(-((z-133.5)/5.24)**2-(x/5.94)**2) + 3.46*exp(-((z-123)/14)**2-(x/5.5)**2)
            + 1.91*exp(-((z-134.15)/3.11)**2-((abs(x)-4.6)/2.78)**2))
    lips = 2.12*exp(-((z-147)/5.7)**2-(x/8.5)**2)
    dimple = 1.65*exp(-((z-143)/5)**2-((abs(x)-11)/5)**2)
    cheek = 1.5*exp(-((z-125)/8)**2-((abs(x)-24)/11)**2)
    return (back+f+(f-back)*sqrt(1-u**2.35))*.5 + nose+lips-dimple+cheek


def sculpt():
    paint("Plum silk","532e48",.54,sheen=.068,tint=True)
    paint("Barrette","ce95df",.36,.18)
    paint("Violet glass","754773",.53,sheen=.05,tint=True)
    paint("Blush","fdd2bc",.67,sheen=.14,tint=True)
    paint("Smile","884035",.75,sheen=.05)
    paint("Tint","c57060",.57,sheen=.15)
    paint("Lower lip","e88875",.55,sheen=.22)
    paint("Glint","fdbba8",.65,sheen=.05)
    paint("Ear","efb297",.7,sheen=.05)
    paint("Concha","c78068",.7,sheen=.04)
    paint("Contour","a65c4c",.7,sheen=.05)
    paint("Brow","603f3f",.62,sheen=.08)
    paint("Blossom","ffe4c7",.56,sheen=.16)
    mesh = Surface("A2 • cheeks and jaw", "01 Face", "Head")
    rows = []
    for z, r, f, b in SECTIONS:
        ring = []
        for j in range(176):
            a = TAU*j/176
            x = r*sin(a)
            y = depth(x,z) if cos(a)>0 else .5*(f+b+(f-b)*cos(a))
            u = abs(x)
            blush = exp(-((u-27)/13)**2-((z-126)/9)**2)
            flush = .30*exp(-(x/8)**2-((z-134)/6)**2)
            shadow = exp(-((u-23)/18)**2 - ((z-110)/9.6)**2)
            lips = exp(-(x/12)**2-((z-147)/4.2)**2)
            c = Vector(srgb("f8c9ad")).lerp(Vector(srgb("ee9982")),blush*.41+flush)
            c = c.lerp(Vector(srgb("834439")),shadow*.70)
            # Ambient colour of the lid, eyeliner and ala on the cheek.
            lid = 113.1-.11*(u-11)+4.2*sin(pi*clamp((u-10)/26))
            c = c.lerp(Vector(srgb("914539")),.36*exp(-((u-24)/14)**4-((z-lid)/2.18)**2))
            c = c.lerp(Vector(srgb("9d5346")),.6*exp(-((u-3.78)/1.64)**2-((z-136.61)/.88)**2))
            c = c.lerp(Vector(srgb("cb6752")),lips*.82)
            c *= 1-.38*exp(-((x+6.52)/4.4)**2-((z-124)/14)**2)
            c *= 1-.23*exp(-((x+1)/5.8)**2-((z-137.6)/2.1)**2)
            c *= 1+.28*exp(-(x/4.1)**2-((z-132.6)/3.1)**2)
            c *= 1-.33*exp(-(x/7)**2-((z-152)/2.6)**2)-.07*exp(-(x/5)**2-((z-137)/1.8)**2)
            scalp = smooth(46,57,z)*(1-smooth(88,109,z))*smooth(36,49,u)
            c = c.lerp(Vector(srgb("2d1929")),max(scalp,1-smooth(39,70,z)))
            ring.append(mesh.point((x-1.6*smooth(145,169,z),y,z),color=shade(c,(1-.11*smooth(122,161,z))*
                                 (1-.18*smooth(33,50,u))*(.84+.16*smooth(70,105,z)))))
        rows.append(ring)
    mesh.grid(rows,"Blush")
    mesh.finish()
    face = Surface("A2 • brows and lips","01 Face","Head")

    def stroke(points, ink):
        tube(face,[(x,depth(x,z)+.24,z,r) for x,z,r in curve(points,5)],ink,1,9,.46)

    # Each lip has a rolled contour with a recess at the join.
    for lower in (False, True):
        bands=[]
        for i in range(49):
            u=i/24-1
            x=u*14
            y=148.25-2.23*u*u-.58*u
            span=max(.01,1-u*u)
            height=4.6*span**1.39 if lower else -(2.85-.92*exp(-(x/2.2)**2))*span
            bands.append([face.point((x,depth(x,y+height*t)+.18+span*(.72*(1-t)+.83*sin(pi*t)),
                                      y+height*t)) for t in (0,.18,.38,.6,.77,.94,1)])
        face.grid(bands,"Lower lip" if lower else "Tint",False,False)
    tube(face,[(x,depth(x,z)+.91,z,r) for x,z,r in curve([
        (-14.6,145.78,.08),(-11,147.11,.65),(-4,148.03,.72),(1,148.25,.71),
        (10,146.56,.64),(13,145.12,.47),(14.6,143.6,.05)],4)],"Smile",1,9,.48)
    tube(face,[(x,depth(x,148.8)+1.75,149.82-.13*x,r) for x,r in [(1,.02),(3,.28),(5,.01)]],
         "Glint",2,8)
    stroke([(-1.14,133.45,.04),(-.22,133.34,.53),(.71,133.45,.04)],"Blossom")
    for s in side:
        stroke([(s*x,z,r) for x,z,r in [(6.85,98.33,.24),(9,97.3,1.50),(17,94.51,1.56),
                  (25,93.1,1.24),(30,93.48,.9),(36,95.54,.04)]],"Brow")
        stroke([(s*x,z,r) for x,z,r in [(2.54,137.18,.02),(3.8,136.62,.36),(4.9,136.98,.03)]],"Contour")
        portrait.auricle(face,s,offset=-5.2,forward=13,skin="Ear",shadow="Concha")
    face.finish()
    return [portrait.eye(s,depth,soft=True) for s in side]


def bob():
    # Two surfaces meet under a blunt curved hem. Swift changes of angle
    # move the opening off-centre, leaving the clipped temple uncovered.
    shell = Surface("A2 • graduated bob","02 Hair","Head")
    sections = curve([
        (26,1,1,0,0),(28,15,16,0,0),(37,36,39,0,0),
        (49,50,53,0,0),(57,59,61,.03,.35),(68,64,67,.23,.63),
        (84,67,71,.52,.92),(102,71,74,.85,1.32),
        (118,78,77,1.06,1.96),(137,81,76,1.14,1.95),
        (153,77,72,1.19,1.57),(164,67,64,1.26,1.42),
        (168,56,55,1.46,1.56),(166,48,47,1.67,1.81)],6)
    outer,inner=[],[]
    for h,w,d,left,right in sections:
        ring,lining=[],[]
        for j in range(193):
            a=right+(TAU-left-right)*j/192
            t=smooth(16,87,h)
            v=smooth(116,168,h)
            streak = 14*a+.41*sin(4*a)+.035*h
            ridges = cos(streak)+.33*cos(2*streak) - .45*cos(3*streak)
            curl = (.42+.53*v)*ridges*t
            recess = 6.5*smooth(0,-.8,cos(a))*smooth(28,49,h)*(1-smooth(78,105,h))
            x = (w+curl-recess)*sin(a)+6*(1-t)-3*t-(4+5*t)*smooth(30,71,h)*smooth(-.8,1,sin(a))
            f = (d+curl-recess)*cos(a)-8
            z = h+v*(3*sin(7*a+.5)+3*cos(a))+2*sin(a)*(1-t)*smooth(25,41,h)
            dye = .64+.105*ridges*t+.26*exp(-((h-58+10*sin(3*a))/14)**2)
            weights = blend("Head","Hair"+side[1 if x>0 else -1],smooth(87,167,h))
            ring.append(shell.point((x,f,z),color=shade(srgb("48293f"),dye),bone=weights))
            lining.append(shell.point((x-5*smooth(25,46,h)*sin(a),f-6*smooth(25,46,h)*cos(a),z-1.6*v+3*(1-v)),bone=weights))
        outer.append(ring)
        inner.append(lining)
    shell.face(outer[0][:-1],"Bob")
    shell.face(inner[0][:-1],"Plum ink")
    shell.grid(outer,"Bob",False,False)
    shell.grid(inner,"Plum ink",False,False)
    for k in (0,-1):
        shell.bridge(inner[k],outer[k],"Aubergine",False)
        shell.bridge([row[k] for row in inner],[row[k] for row in outer],"Aubergine",False)
    shell.finish()

    def strand(name, guide, angle, intensity, joint):
        mesh=Surface(name,"02 Hair","Head")
        path=curve(guide,8)
        rows=[]
        for i,(x,y,z,w,d) in enumerate(path):
            u=i/(len(path)-1)
            t=(Vector(path[min(len(path)-1,i+1)][:3])-Vector(path[max(i-1,0)][:3])).normalized()
            a=angle[0]+(angle[1]-angle[0])*u
            lateral=Vector((sin(a),cos(a),-.13)).cross(t).normalized()
            normal=t.cross(lateral).normalized()
            ring=[]
            for j in range(64):
                k=TAU*j/64
                v=sin(k)
                p=Vector((x,y,z))+max(w,.04)*v*lateral+max(d,.05)*cos(k)*normal
                spec=exp(-((p.z-60-6*v)/6.7)**2)
                tint=(.35+.48*cos(k)+.69*spec+.10*sin(26*v+u*3)+.11*sin(11*v))*(1-.47*v**4)
                tint+=.39*exp(-((v+.74)/.113)**2)*smooth(.76,.27,u)
                tint+=.29*exp(-((v-.52)/.14)**2)
                if name.endswith("crown sweep"):
                    tint += (3.9*exp(-((v+.01)/.205)**2)+.81*exp(-((v+.65)/.05)**2))*exp(-((u-.385)/.105)**2)
                    tint *= 1+.08*cos(12*v)+.085*sin(36*v+2*u)
                if name.endswith("swept fringe"):
                    tint += 2.2*exp(-((z-61-3*v)/5.5)**2)
                    tint *= .86+.12*cos(15*v-1.6*u)+.06*sin(31*v-2*u)
                follow = 0 if name.endswith(("temple point","pinned fringe")) else smooth(84,150,z)
                weights=blend("Head","Hair"+side[joint],follow)
                ring.append(mesh.point(p,color=shade(srgb("452b3c"),intensity*tint),bone=weights))
            rows.append(ring)
        mesh.grid(rows,"Plum silk")
        mesh.finish()

    strand("A2 • swept fringe",[(21,28,34,3,2),(16,44,41,12,5),
        (3,53,53,23,6),(-10,56,71,21,8),(-29,53,94,14,6),
        (-45,47,109,6,3),(-61,43,119,.15,.1)],(-.05,-.51),1,-1)
    strand("A2 • temple point",[(23,34,38,1,1),(19,46,54,8,4),
        (10,54,74,8,5),(-.52,56,92,5,3),(-14,52,112.3,.15,.1)],(-.15,-.1),1.04,-1)
    strand("A2 • crown sweep",[(23,42,47,1,1),(22,50,39,8,6),(11,52,31,12,9),(-10,53,33,13,10),
        (-33,53,51,16,12),(-53,44,79,16,12),(-65,40,104,14,10),
        (-76,25,127,14,9),(-70,22,144,14,9),(-54,19,155,9,6),
        (-42,14,159,4,4),(-40,11,158,.2,.1)],(-.24,-.84),1.13,-1)
    strand("A2 • flyaway", [(-32,8,50,1,1),(-64,14,70,3.6,2.7),(-88,8,99,5.8,4.2),
        (-101,3,119,5,4.1),(-99,3,136,3.4,2.6),(-86,4,146,2,1.5),
        (-68,5,151,.1,.1)],(-.5,-1),1.05,-1)
    strand("A2 • pinned fringe",[(15,17,32,1,1),(22,34,37,10,5),(27,47,44,10,8),
        (38,43,61,12,8),(46,33,81,10,7),(46,26,97,5,4),(43,23,113,3,3),
        (36,24,131,.1,.1)],(.64,1.02),.97,1)
    strand("A2 • parting",[(8,14,34,2,2),(26,23,37,11,7),(42,26,51,12,8),
        (53,26,66,13,6),(58,11,89,10,5),(59,-12,107,7,3),(53,-29,123,.3,.2)],
        (.65,1.44),.88,1)
    # Curved rear locks overlap from crown to nape. Their roots stay
    # inside the cap, even when the head turns before the ends follow.
    for i,angle in enumerate([2.11,2.61,3.13,3.66,4.14]):
        path=[]
        for h,r,w,d in [(26.5,4,2,1.1),(33,26,10,4),(50,48,15,7),(72,61,17,7),
                         (98,69,21,9),(130,72,22,10),(151,64,20,10),
                         (161,52,13,6),(162,39,4,2)]:
            k=angle+.045*sin(h*.056+i)
            path.append((r*sin(k)-1-9*smooth(25,65,h),r*cos(k)-8,h+1.6*sin(3*i),w,d))
        strand("A2 • nape fall "+str(i),path,(angle,angle),.77,1 if angle<pi else -1)
    strand("A2 • temple underlayer",[(25,5,38,3,2),(44,12,51,12,5),
        (53,12,72,17,6),(57,6,92,16,5),(53,-4,113,8,4),
        (53,-10,135,.4,.4)],(1.3,1.74),.78,1)
    for s,b in side.items():
        w=1.12 if s<0 else .86
        strand("A2 • jaw curl"+b,[(s*27*w,-14,49,6,2),(s*65*w,-16,94,14,6),
            (s*70*w,-26,123,16,7),(s*66*w,-11,148,16,8),(s*51*w,3,158,12,6),
            (s*38*w,8,162,6,4),(s*26*w,12,157,.2,.2)],(s*1.6,s*.7),.91,s)
        strand("A2 • nape"+b,[(s*33,-32,45,3,2),(s*46,-41,109,17,9),
            (s*43,-33,145,22,10),(s*33,-22,159,16,8),
            (s*14,-19,153,4,3)],(s*2.2,s*1.28),.67,s)
    strand("A2 • tucked hair", [(44,-1,59,1,1),(61,0,95,5,5),(67,-4,120,7,6),
        (66,-2,139,8,7),(58,2,152,5,5),(43,10,158,.1,.1)],(1.48,1.82),.96,1)
    strand("A2 • soft hem",[(-42,-9,63,3,2),(-61,4,90,16,9),(-73,2,121,14,11),
        (-66,3,150,15,9),(-51,6,159,9,6),(-39,4,164,.1,.1)],(-1.43,-1.7),.76,-1)
    strand("A2 • inside of bob",[(32,-20,67,5,4),(43,-20,109,14,9),
        (44,-8,140,14,9),(38,2,153,15,7),(28,8,157,8,5),
        (23,14,153,.3,.2)],(1.7,.98),.59,1)
    strand("A2 • inner curl", [(-46,6,74,3,2),(-55,18,98,10,7),(-54,24,123,12,8),
        (-49,24,142,15,7),(-37,18,154,11,5),(-22,12,158,.2,.1)],(-.9,-1.24),.53,-1)
    strand("A2 • lower strand", [(-50,21,82,1,1),(-56,25,117,13,7),(-53,20,142,14,7),
        (-39,16,157,12,6),(-24,14,161,.1,.1)],(-1.3,-1.72),.87,-1)
    strand("A2 • outer wisp",[(38,4,50,1,1),(58,5,80,3,2.1),(70,5,121,4.7,3),
        (76,2,144,4,3.8),(72,-1,154,2.8,2.7),(61,-4,162,.14,.12)],(1.48,1.78),1.04,1)
    pins=Surface("Lilac slides","02 Hair","Head")
    for x,z in [(45,71.5),(49.95,84.4)]:
        rings=[]
        for radius,h in [(1,-2),(1,1.45),(.91,1.98),(.64,1.98),(.59,1.45),(.59,-2)]:
            ring=[]
            for dx,dz in [(-.5,-10),(5.65,1.2),(.5,10),(-5.65,-1.2)]:
                xx=x+dx*radius
                zz=z+dz*radius
                ring.append(pins.point((xx+.5*h,48.25-.84*(xx-46)-.54*(zz-71)+h,zz)))
            rings.append(ring)
        pins.grid(rings+[rings[0]],lambda i: "Lining" if i in (0,4,5) else "Barrette",True,False)
    obj=pins.finish()
    for poly in obj.data.polygons:
        poly.use_smooth=False


def build():
    blinks=sculpt()
    bob()
    return blinks
