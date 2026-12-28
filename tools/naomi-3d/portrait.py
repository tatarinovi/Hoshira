"""Sculpted profile, eyelids and individually tapered locks."""
from studio import (S, V, Surface, blend, clamp, cos, curve, ellipsoid, exp, pi,
                    paint, shade, side, sin, smooth, sqrt, srgb, tube, world, TAU)

# Chin, lips, nose and orbital rim on a common contour.
PROFILE = [(35, 22, 20, -35), (54, 40, 38, -54), (75, 49, 47, -58),
           (95, 50, 49, -57), (105, 50, 47, -54), (113, 49, 47, -52),
           (121, 48, 48.5, -49), (129, 45, 49, -43), (137, 40, 48.3, -36),
           (144, 33, 48.6, -23), (151, 23, 45.5, -7), (157, 13.5, 43, 9),
           (162, 5.7, 40, 25), (164.1, 1.1, 36, 31)]
SECTIONS = curve(PROFILE, 6)


def profile(z):
    for a, b in zip(SECTIONS, SECTIONS[1:]):
        if z <= b[0]:
            t = clamp((z-a[0])/(b[0]-a[0]))
            return [x + (y-x)*t for x, y in zip(a[1:], b[1:])]
    return PROFILE[-1][1:]


def face_y(x, z):
    r, front, back = profile(z)
    root = sqrt(max(0, 1 - abs(x/r)**2.52))
    nose = 5.12 * exp(-((z-129)/4.35)**2 - (x/4.15)**2) + 2.64*exp(-((z-123)/9)**2 - (x/4.7)**2)
    lip = 1.14*exp(-((z-144)/3.8)**2 - (x/5.5)**2)
    smile = 1.4*exp(-((z-143)/5)**2 - ((abs(x)-11)/5)**2)
    return .5*(front+back + (front-back)*root) + nose + lip - smile


def face():
    paint("Violet glass", "a658ad", .44, sheen=.09, tint=True)
    paint("Blush", "ffddc9", .8, sheen=.09, tint=True)
    mesh = Surface("Naomi • face", "01 Face", "Head")
    rings = []
    for z, r, front, back in SECTIONS:
        row = []
        for j in range(96):
            a = j*TAU/96
            x = sin(a)*r
            f = face_y(x, z) if cos(a)>0 else (front+back + (front-back)*cos(a))*.5
            cheek = exp(-((abs(x)-26)/13)**2 - ((z-129)/6.5)**2) * smooth(0, 25, f)
            shadow = .15*(1-smooth(92, 112, z)) + .26*smooth(33, 48, abs(x))
            color = shade((1., .642-.084*cheek, .522-.067*cheek), 1 - shadow)
            row.append(mesh.point((x, f, z), color=color))
        rings.append(row)
    mesh.grid(rings, "Blush")
    mesh.finish()
    detail = Surface("Smile and brows", "01 Face", "Head")
    def line(points, ink):
        tube(detail, [(x, face_y(x,z)+.24, z, r) for x,z,r in points], ink, 3, 6)
    paint("Lip", "b45250", .65)
    line([(-10,144,.2),(-7,145,.4),(-1,146,.4),(5,145.3,.41),(9,143.7,.52),(11,142,.12)], "Lip")
    line([(-1.8,130,.15),(-1.8,133,.3),(-.6,134,.1)], "Rose")
    for s in side:
        line([(s*x,z,r) for x,z,r in [(7,98,.12),(15,95.5,1),(24,94,1.03),(32,94,.64),(36,95,.06)]], "Plum ink")
        ellipsoid(detail, (s*47, 1, 117), (8.7, 10.3, 14.4), "Porcelain")
        ellipsoid(detail, (s*53.3, 5, 117), (2.1, 5.6, 8.4), "Rose")
        tube(detail,[(s*x,y,z,r) for x,y,z,r in [(51,7,126,.2),(54,6,122,1.4),
             (55,3,120,1.3),(55,2,117,1.5),(54,3,114,1.6),(53,7,113,1.3),(51,10,115,.33)]],"Porcelain",3,9)
        tube(detail,[(s*x,y,z,r) for x,y,z,r in [(50,1,129,.1),(53,-4,122,1.7),
             (54,-6,112,2.1),(53,-3,106,2.3),(52,3,105,2.6),(52,10,110,1.1),
             (52,10,116,.18)]],"Porcelain",3,9)
    detail.finish()


def eye(s):
    """An almond-shaped cornea. The open and shut contours share vertices."""
    mesh = Surface("Eye"+side[s], "01 Face", "Head")
    closed = []
    def point(x, z, depth, blink_z, color=None):
        closed.append(world((s*x,face_y(s*x,blink_z)+depth*.58,blink_z)))
        return mesh.point((s*x, face_y(s*x,z)+depth,z),color=color)

    def eyelid(u):
        v = sin(pi*u)
        h = 111.7 - 5.35*u + (1.35 if s<0 else 0)
        return h - 2.4*v**.83, h + 2.6*u + 2.4*(1-u) + 6.3*v**.72, 116-3*u+1.74*v

    # Vary pigment with radius, height and angle inside the iris. The upper
    # lid cuts the top of the iris and casts a plum-coloured shadow.
    def pigment(x,z,v):
        dx = x - 22.15
        dz = z - (112.86 if s>0 else 114.21)
        r = sqrt((dx/6.64)**2+(dz/7.45)**2)
        def mix(a,b,k):
            return a.lerp(b,k)
        white = V(srgb("fff3ee"))*(.46+.54*smooth(.01,.54,v))
        if r>1.05:
            return white
        color = mix(V(srgb("51214b")),V(srgb("e898f8")),smooth(-5,6,dz))
        color *= .9+.095*sin(5.8*dx+.63*dz)
        color = mix(V(srgb("391330")),color,smooth(.29,.42,r))
        color = mix(color,V(srgb("461b41")),smooth(.82,.97,r))
        color = mix(color,white,smooth(.96,1.04,r))
        return color*(.47+.53*smooth(.04,.42,v))

    rows=[]
    for i in range(33):
        v = i/32
        line = []
        for j in range(61):
            u = j/60
            x = 10.4+25.4*u
            top,bottom,h = eyelid(u)
            z = top*(1-v)+bottom*v
            arch = 1.1*sin(pi*u)*sin(pi*v)
            line.append(point(x,z,.36+arch,h+.28*(v-.5),pigment(x,z,v)))
        rows.append(line)
    mesh.grid(rows if s<0 else rows[::-1], "Violet glass", False, False)
    # Painterly accents, not tied to a single viewing direction.
    for dx,dz,rx,rz in [(-3,-1.65,1.14,.95),(3.6,2.6,.53,.63),(-1.7,4.7,.6,.39)]:
        ring=[]
        for j in range(16):
            a = TAU*j/16
            x = 22.15+s*dx+rx*cos(a)
            z = (112.65 if s>0 else 114)+dz+rz*sin(a)
            u=(x-10.4)/25.4
            top,bottom,h=eyelid(u)
            depth=.57+1.1*sin(pi*u)*sin(pi*(z-top)/(bottom-top))
            ring.append(point(x,z,depth,h-.05,(1.,.96,1.)))
        mesh.face(ring[::-1] if s>0 else ring,"Violet glass")
    # Tapered liner, wing, outer lashes and eyelid crease.
    for which in range(3):
        rows = []
        for i in range(35):
            u = i/34
            x = 10.4+25.4*u
            upper,lower,h = eyelid(u)
            if which==0:
                width = .39+1.82*sin(pi*u)**.8+2.27*u
                z = upper+.47
                blink_width = width*.68
            elif which==1:
                width = .08+.4*u+.6*u**9
                z = lower+.12
                blink_width = .24
            else:
                width = .54*sin(pi*u)**.64+.04
                z = upper-4.1
                blink_width = .1
            rows.append([point(x,z-width*k,.74 if which==0 else .54,
                               h+.55-blink_width*k) for k in (0,1)])
        mesh.grid(rows if s>0 else rows[::-1],"Rose" if which==2 else "Plum ink",False,False)
    for wing in [[(32,107),(34,103.7),(41,101),(38,106.4),(34,109.7)],
                 [(32,105),(36,100.8),(35,105.8)]]:
        points = []
        for x,z in wing:
            z += 1.35 if s<0 else 0
            points.append(point(x,z,1.23+max(0,x-35)*.86,113+(z-106)*.52))
        mesh.face(points if s<0 else points[::-1],"Plum ink")
    obj = mesh.finish(False)
    obj.shape_key_add(name="Basis")
    key = obj.shape_key_add(name="Blink")
    for p,q in zip(key.data,closed,strict=True):
        p.co = q
    return key


def strand(mesh, keys, normals, tone, *, bone=None, strand_index=0):
    # Each guide runs away from the parting and sweeps over the skull.
    # The elliptical section lies in the local normal plane of the guide.
    rings = []
    path = curve(keys, 4)
    for i, (x,y,z,width,depth) in enumerate(path):
        u = i/(len(path)-1)
        d = (V(path[min(i+1,len(path)-1)][:3])-V(path[max(i-1,0)][:3])).normalized()
        a = normals[0]*(1-u)+normals[1]*u
        n = V((sin(a),cos(a),-.16))
        r = n.cross(d).normalized()
        n = d.cross(r).normalized()
        line = []
        for j in range(20):
            t = TAU*j/20
            v = sin(t)
            p = V((x,y,z)) + r*(v*max(.04,width)) + n*max(.04,depth)*.80*cos(t)*(1-.34*v**2)
            # Concentrate the highlight across the crown and taper both
            # edges in ink like the painted bob on the reference sheet.
            h = 61 + 6*cos(strand_index*3.7) + v*3
            gloss = exp(-((p.z-h)/7.5)**2)*(.65+.35*sin(6*v+strand_index))
            gleam = exp(-((v+.54)/.16)**2) * exp(-((p.z-61)/37)**2)*.24
            filament = (.94 + .064*cos(15*v + 3*u + strand_index) + .08*sin(23*v+u))
            value = (.56 + .33*max(0,cos(t)) + gloss*.84 + gleam
                     + .16*exp(-((z-147)/22)**2)) * (1-.87*abs(v)**4)
            value *= (1-.39*smooth(.82,1,u)) * tone*filament
            line.append(mesh.point(p, color=shade(srgb("67395b"),value),
                           bone=blend("Head",bone,smooth(80,166,z)) if bone else None))
        rings.append(line)
    mesh.grid(rings, "Bob")
    # Thin reflected strands follow the moving surface and share its weights.
    if max(p[3] for p in keys) < 7:
        return
    for j,highlight in ((1,1.34),(18,.46)):
        strips=[]
        for i,ring in enumerate(rings):
            u=i/(len(rings)-1)
            if not .09<u<.88:
                continue
            t=.5+.3*sin(4.8*u+strand_index*2.32)
            first,second = (mesh.xyz[ring[k]] for k in (j,j+1))
            h=sin(pi*(u-.09)/.79)**1.3
            def trace(k):
                pos = first.lerp(second,t+k*h*.072)
                # A very small lift avoids coincident faces with the lock.
                pos += (pos-(mesh.xyz[ring[10]]+mesh.xyz[ring[0]])*.5)*.024
                x,y,z = pos / S
                z=982-z
                return mesh.point((x,-y,z),color=shade(srgb('663955'),highlight*tone),
                           bone=blend("Head",bone,smooth(80,166,z)) if bone else None)
            strips.append([trace(-1),trace(1)])
        mesh.grid(strips,"Bob",False,False)


def hair():
    # This opaque core stops behind the ears, leaving a gap under the tips.
    core = Surface("Bob • core","02 Hair","Head")
    rows = []
    path = curve([(19,7,9,0),(28,32,37,0),(53,54,57,0),(69,58,61,.06),
                  (81,59,63,.49),(93,60,65,1.18),(104,61,68,1.58),
                  (126,61,65,1.81),(142,56,57,1.9),(153,39,48,2.1),(159,24,39,2.16)],3)
    for h, radius, depth, start in path:
        row = []
        for j in range(40):
            a = start+(TAU-2*start)*j/39
            row.append(core.point((radius*sin(a),depth*cos(a)-12,h)))
        rows.append(row)
    core.grid(rows,"Aubergine",False,False)
    core.finish(False)
    for s in side:
        back = Surface("Bob • sweep"+side[s],"02 Hair","Head")
        bone = "Hair"+side[s]
        # A curved asymmetric crown, then outward at the cheek and a
        # soft return toward the nape. Leave negative space around tips.
        for j in range(8):
            a = 1.60+j*.212
            wave = sin(j*3.7+.62*s)
            keys = []
            for h,r,depth,off,span,thick in [
                (19,5,10,-.19,2,1),(22+1.8*s,25,29,-.28,9,4),
                (43,46,49,-.19,12,7),(72,59,64,-.11,13,7),
                (105,68,68,.13,14,8),(132,72,72,.07,13,7),
                (154,67,63,.02,9,5),(168+4*wave,56,55,.08,5,2.1),
                (174+4*wave,46,46,.18,.1,.1)]:
                u = smooth(19,75,h)
                aa = a+off+.061*sin(.045*h+2.3*j)+s*.10*u
                keys.append((s*sin(aa)*(r+wave*2)+5*(1-u),
                             cos(aa)*depth-12,h,span,thick))
            strand(back,keys,(s*(a-.43),s*(a+.25)),.79+.19*wave,bone=bone,strand_index=j)
        # Lighter locks over the lower shell.
        for j in range(5):
            a = 1.58+j*.335
            pts = [(s*rx*sin(a+t), ry*cos(a+t)-12,h,w,d)
                   for h,rx,ry,t,w,d in [
                      (43,47,54,-.37,1,1),(76,63,69,-.29,6,4),
                      (108,71,74,.09,8,4),(137,76,76,.05,7,4),
                      (154+2*j,71,71,.11,4,2),(165+2*j,60,61,.23,.12,.1)]]
            strand(back,pts,(s*(a-.3),s*(a+.3)),.82+.13*cos(j),bone=bone,strand_index=j+2)
        # Slim curved strands detach at the silhouette.
        pts = [(s*x,y,z,w,d) for x,y,z,w,d in [
            (26,7,27,.2,.2),(51,13,52,2.4,1.6),(65,10,84,2.6,2),
            (80,-11,112,2.8,2),(83,-27,130,2.1,1.6),
            (78,-37,143,1.4,1),(66,-48,151,.08,.06)]]
        strand(back,pts,(s*.93,s*2.24),1.1,bone=bone,strand_index=5)
        for j in range(5):
            # A shorter upper tier fans out from the crown. Tips sweep in,
            # with a stagger across the part instead of mirrored seams.
            a = 1.63 + .32*j + s*.065
            pts = []
            for h,r,off,w,d in [
                    (18,4,-.43,1.3,1),(22,27,-.28,7,4.3),(41,52,-.19,11,6),
                    (70,67,-.16,13,6),(96,77,-.03,12,5),
                    (116,81,.06,9,4.7),(128,82,.18,5,3.4),(142,79,.32,.09,.04)]:
                t = a + off
                dz = (5*sin(j*4.6+s*.4)+2*s)*smooth(88,142,h)
                pts.append((s*r*sin(t)+4*(1-smooth(18,48,h)),r*cos(t)-12,h+dz,w,d))
            strand(back,pts,(s*(a-.27),s*(a+.14)),.82+.07*j,bone=bone,strand_index=6+j)
        for j in range(3):
            pts = [(s*x,y,z,w,d) for x,y,z,w,d in [
              (20,18,26,.16,.1),(44,20,47,2.5,1.5),(60+2*j,6,73+3*j,4,2.6),
              (66+j*3,-2,91+5*j,3,2.2),(73+3*j,-17,104+8*j,2,1.5),
              (78+3*j,-32,119+9*j,1,.7),(70+3*j,-55,130+8*j,.06,.06)]]
            strand(back,pts,(s*.99,s*2.1),.8+.15*j,bone=bone,strand_index=j)
        back.finish()
        temple = Surface("Temple"+side[s],"02 Hair","Head")
        def wisp(pts,n,tone,shade_id):
            strand(temple,[(s*x,y,z,w,d) for x,y,z,w,d in pts],
                   (s*n[0],s*n[1]),tone,bone=bone,strand_index=shade_id)
        wisp([(3,20,23,1,.6),(22,34,29,11,5),(41,35,49,12,7),(52,22,72,13,7),
              (57,-3,86,9,6),(61,-22,108,9,5),(65,-15,133,8,4),(62,-11,152,6,4),(50,-9,172,.15,.1)],
             (.43,1.65),.84,5)
        wisp([(6,26,26,2,1),(27,40,43,10,7),(39,40,73,9,7),(43,34,95,8,5),
              (42,27,121,6,5),(39,24,148,4,3),(33,15,164,.13,.1)],
             (.46,1.06),.82,7)
        wisp([(13,36,32,.2,.3),(32,44,63,6,5),(41,40,88,5,4),
              (43,36,110,4.5,4),(36,33,125,3,2),(29,34,135,.1,.1)],
             (.52,.75),.87,3)
        if s<0:
            wisp([(6,8,18,.2,.2),(25,32,26,1.6,.9),(45,33,42,1.6,1.1),
                  (66,28,69,1.5,1.1),(81,23,94,1.4,1),(78,16,111,.04,.04)],
                 (.38,1.1),.95,8)
        temple.finish()
    fringe = Surface("Parting and fringe","02 Hair","Head")
    def bang(points, angle, tone, i):
        strand(fringe,points,(angle,angle*.77),tone,strand_index=i)
    bang([(5,14,19,1,.4),(-11,22,19,9,4.5),(-31,35,33,13,7),(-45,32,60,12,6),
          (-54,24,90,9,6),(-59,8,118,8,5),(-53,2,149,4,3),(-42,0,169,.06,.06)],-.85,.74,8)
    bang([(5,24,27,2,1),(-11,39,32,11,7),(-31,48,53,13,7),(-40,44,80,11,6.8),
          (-43,40,106,8,5),(-39,38,123,4,2.5),(-30,35,134,.09,.1)],-.52,.8,1)
    bang([(6,35,35,2,.5),(-13,48,39,10,6),(-22,54,64,10,6),(-24,52,87,6,4),
          (-24,51,109,.1,.2)],-.35,.76,4)
    bang([(6,18,21,.3,.3),(22,28,25,10,5),(36,37,48,13,7),
          (48,34,72,12,7),(54,18,91,9,4),(57,6,102,.1,.1)],.65,.88,2)
    bang([(5,30,30,.5,.5),(18,47,39,10,6),(23,53,63,10,5),
          (28,50,82,7,4),(33,45,94,4,2.5),(36,39,105,.1,.1)],.34,.85,3)
    bang([(5,33,33,.5,.5),(5,54,52,10,6),(5,59,76,8,5),
          (3,57,93,5,3),(-2,55,110,.1,.1)],.13,.88,5)
    bang([(4,32,31,1,.5),(-3,49,43,9,6),(-6,61,65,13,6),(-9,62,87,11,4.7),
          (-9,60,103,5.4,2.9),(-7,55,114,.2,.1)],-.12,1,7)
    for sign in (-1,1):
        for offset in range(2):
            bang([(5,19+10*offset,21+offset*5,.2,.2),
                  (sign*9+4,9+9*offset,23+5*offset,7,3),
                  (sign*22,-6+6*offset,26+5*offset,9,4),
                  (sign*29,-20,29+6*offset,11,5),
                  (sign*39,-43,48+6*offset,7,4),
                  (sign*47,-53,71,.1,.1)], sign*1.55,.8,offset)
        bang([(5,16,25,1,.3),(sign*10,23,21,7,3),(sign*25,21,28,9,4),
              (sign*43,19,41,10,6),(sign*55,15,62,8,5),(sign*60,-3,94,.13,.08)],
              sign*.83,.84,3)
    for sign in (-1,1):
        # Bridge the temporal ridge between the fringe and the back.
        bang([(5,16,21,.18,.18),(sign*23,19,23+sign,9,4),
              (sign*43,14,34,12,5),(sign*55,5,55,12,6),
              (sign*64,-4,81,10,5),(sign*69,-13,98,7,4),
              (sign*75,-18,119,4,3),(sign*77,-24,135,.1,.1)],
              sign*1.34,.85,7)
    # Shade the fringe from underneath without closing the slit over the brow.
    bang([(-1,32,45,.2,.2),(-7,50,59,14,7),(-9,53,80,10,6),
          (-10,54,98,6,5),(-7,53,113,.06,.06)],-.18,.61,3)
    # Fine breaks around the parting and wisps grazing the eyebrows.
    for guide,angle in [
        ([(5,38,33,.2,.2),(-8,57,47,2,1.4),(-15,63,69,2.7,.88),
          (-16,63,95,1.8,.9),(-10,61,111,.04,.04)],-.27),
        ([(4,36,34,.3,.3),(9,58,56,2.6,1.4),(10,62,76,1.8,.7),
          (6,60,98,1,.4),(-2,56,113,.05,.07)],.21),
        ([(-1,35,39,.3,.3),(-15,56,58,3,1.4),(-21,58,80,2,1.2),
          (-19,57,99,1,.6),(-15,53,107,.05,.05)],-.4),
        ([(6,35,35,.4,.4),(19,52,58,2,1.1),(26,56,75,2,.8),
          (29,53,87,1,.5),(34,46,102,.05,.05)],.39)]:
        bang(guide,angle,.89,4)
    fringe.finish()
    pins = Surface("Twin diamond slides", "02 Hair", "Head")
    for z,x in [(77,50),(91,53)]:
        pts = [(x+u, 40-.68*(x+u-50),z+v,1.65)
               for u,v in [(0,-7),(5,0),(0,7),(-5,0),(0,-7)]]
        tube(pins,pts,"Iris metal",1,8)
    pins.finish()
