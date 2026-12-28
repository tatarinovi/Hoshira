"""Facial contours, sculpted ears and animated eyelids."""
from studio import (V, Surface, clamp, cos, curve, exp, pi,
                    paint, shade, side, sin, smooth, sqrt, srgb, tube, world, TAU)

# Chin, lips, nose and orbital rim on a common contour.
PROFILE = [(35, 22, 20, -35), (54, 40, 38, -54), (75, 49, 47, -58),
           (95, 50, 49, -57), (105, 50, 47, -54), (113, 49, 46, -52),
           (121, 46.8, 48.5, -47), (129, 43.7, 50.5, -41),
           (135, 40.7, 51.1, -33), (140, 37.2, 51.2, -25),
           (146, 31.4, 49.9, -17), (151, 24.7, 47.1, -7),
           (157, 14.4, 44.6, 9), (162, 5.9, 43.1, 27), (164.1, 1, 40.1, 33)]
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
    nose = 4.76 * exp(-((z-130)/3.8)**2 - (x/4.7)**2) + 2.25*exp(-((z-125)/7)**2 - (x/4.8)**2)
    lip = 1.79*exp(-((z-143.5)/2.8)**2 - (x/6.5)**2)
    smile = 2.36*exp(-((z-143)/6.7)**2 - ((abs(x)-12)/7.6)**2)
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
            cheek = exp(-((abs(x)-25)/14)**2 - ((z-128)/8)**2) * smooth(0, 25, f)
            shadow = .19*(1-smooth(92, 112, z)) + .30*smooth(32, 47, abs(x))
            shadow += .13*smooth(142,164,z)*(1-smooth(12,35,f))
            under_lip = exp(-((z-149)/1.8)**2-(x/7)**2)
            color = shade((1., .66-.097*cheek-.047*under_lip, .526-.075*cheek-.032*under_lip), 1-shadow)
            row.append(mesh.point((x, f, z), color=color))
        rings.append(row)
    mesh.grid(rings, "Blush")
    mesh.finish()
    detail = Surface("Smile and brows", "01 Face", "Head")
    def line(points, ink):
        path = [(x,face_y(x,z)+.38,z,r) for x,z,r in curve(points,5)]
        tube(detail,path,ink,1,8,.45)

    paint("Lip", "b46354", .80, sheen=.08)
    paint("Glint", "ffeede", .75, sheen=.05)
    line([(-10.3,144.1,.22),(-8.8,144.5,.51),(-5,145.3,.31),
          (.4,145.6,.26),(6,144.6,.32),(9.9,143.1,.59),(11.2,142.2,.08)],"Lip")
    line([(-5.2,146.5,.09),(-.7,146.7,.38),(3,146.3,.21),(5.6,145.9,.03)],"Glint")
    line([(-1.75,130.8,.05),(-1.24,132.5,.29),(-.17,133.7,.1)],"Rose")
    line([(.46,125.8,.06),(.62,128.1,.63),(1.1,130.1,.1)],"Glint")
    for s in side:
        line([(s*x,z+(1.97 if s<0 else 0),r) for x,z,r in
              [(6,98,.17),(14,95.8,.97),(24,94,1.11),(32,94,.72),(36,94.3,.08)]],"Plum ink")
        auricle(detail,s)
    detail.finish()


def auricle(mesh, s, offset=0, forward=0, skin="Porcelain", shadow="Rose"):
    """Tapered ear shell with a raised outer helix and recessed concha."""
    rings = []
    # The ear faces partly forwards and widens towards the temple.
    contours = [(1,-2),(.97,.6),(.80,2.9),(.68,2.3),(.56,.3),(.34,-1.6),(.04,-1.7)]
    if forward:
        contours = [(1,-2),(.97,.6),(.86,2.9),(.76,2.3),(.65,-.45),(.45,-1.6),(.04,-1.7)]
    for size,relief in contours:
        ring = []
        for i in range(32):
            a=TAU*i/32
            h=size*sin(a)
            t=10.8*size*cos(a)*(1-.16*h)-2.7*h
            ring.append(mesh.point((s*(49.3+offset+relief*.82+t*(.57+.023*forward)),1+forward+relief*.57-t*(.82-.027*forward),115.6+.14*forward+(14.6+.19*forward)*h)))
        rings.append(ring)
    mesh.grid(rings,lambda i: skin if i<4 else shadow)
    if forward:
        tube(mesh,[(s*(49.3+offset+t*.86),1+forward-t*.46,z,r)
                   for t,z,r in [(-6,116,.04),(-3,112,.77),(1,111.67,1.17),
                                 (4,113.36,.71),(5.5,116,.05)]],skin,4,10)
    tube(mesh,[(s*(49.25+offset+t*.57+1.2),2+forward-t*(.82-.027*forward),z+.14*forward,r)
         for t,z,r in [(-4,110,.1),(-1.3,112.9,1.03),(.4,115.9,1.14),
                        (-.83,118.4,.91),(-3.92,121,.27)]],skin,3,8)


def eye(s, surface=face_y, *, soft=False):
    """An almond-shaped cornea. The open and shut contours share vertices."""
    mesh = Surface("Eye"+side[s], "01 Face", "Head")
    closed = []
    def point(x, z, depth, blink_z, color=None):
        if soft:
            x = 22.8+(x-22)*.972-.74*s
            z = 111.58+(z-113)*.92+.092*(x-22)+(.59 if s<0 else -.42)
            blink_z -= 2
        closed.append(world((s*x,surface(s*x,blink_z)+depth*.58,blink_z)))
        return mesh.point((s*x, surface(s*x,z)+depth,z),color=color)

    def eyelid(u):
        # The outer corners tilt up. The lower contour has a flatter sweep.
        v = sin(pi*u)
        shift = 2.23 if s<0 and not soft else 0
        top = 113.1-6.20*u-3.21*v**.76 + shift
        bottom = 113.4-5.1*u+8.23*v**.67 + shift
        if soft:
            corner = (4.52 if s<0 else 3.78)*(1-u)**(6 if s<0 else 9)
            bottom += corner-1.09*v**3-1.04*(1-u)**2*sin(2*pi*u)
            top += corner-.45*v - (1.42 if s>0 else 0)*sin(2*pi*u)*(1-u)**4
        return top,bottom,116.9-3.5*u+1.7*v

    # Vary pigment with radius, height and angle inside the iris. The upper
    # lid cuts the top of the iris and casts a plum-coloured shadow.
    def pigment(x,z,v):
        dx = x - 21.9 - (.65*s if soft else 0)
        dz = z - (111.15 if soft else 112.8 if s>0 else 115.03)
        r = sqrt((dx/6.45)**2+(dz/7.34)**2)
        if soft:
            r *= .97
        def mix(a,b,k):
            return a.lerp(b,k)
        white = V(srgb("fff7ef"))*(.26+.74*smooth(.1,.75,v))
        if soft:
            white = V(srgb("d9baa8"))*(.12+.76*smooth(.28,.92,v))
        if r>1.05:
            return white
        color = mix(V(srgb("491838")),V(srgb("d88cee")),smooth(-4.0,6.5,dz))
        color *= .93+.081*sin(5.8*dx+.63*dz)+.09*cos(2.5*dx-dz*.45)
        color *= 1+.22*exp(-((r-.68)/.12)**2)*smooth(.2,5,dz)
        color = mix(V(srgb("411239")),color,smooth(.3,.48,r))
        color = mix(color,V(srgb("461b41")),smooth(.77,.97,r))
        if soft:
            color = mix(V(srgb("30142c")),V(srgb("91548f")),smooth(-3,6,dz))
            color *= .96+.04*sin(5.8*dx+.63*dz)+.06*cos(2.5*dx-dz*.45)
            color = mix(V(srgb("190e1c")),color,smooth(.38,.51,r))
            color = mix(color,V(srgb("351a2c")),smooth(.75,1,r))
            white = V(srgb("dbb2a1"))*(.32+.68*smooth(.06,.82,v))
        color = mix(color,white,smooth(.9,1.02,r))
        return color*(.43+.57*smooth(.10,.67,v))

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
    for dx,dz,rx,rz in [(-3,-1.76,.88,.76),(3.78,2.68,.61,.93),(-2.96,3.52,.65,.36)]:
        if soft:
            if dz>0:
                continue
            dx,dz,rx,rz=2.62,-3.3 if s>0 else -2,.46,.49
        ring=[]
        for j in range(16):
            a = TAU*j/16
            x = 21.9+s*dx+rx*cos(a)
            z = (112.88 if s>0 or soft else 115.08)+dz+rz*sin(a)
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
                width = .14+1.72*sin(pi*u)**.72+(2.65 if soft else 2.74)*u
                if soft:
                    width += .43*(1-u)**3
                z = upper+.47
                blink_width = width*.68
            elif which==1:
                width = (.17 if soft else .025)+.12*u+.98*u**7
                z = lower+.12
                blink_width = .24
            else:
                width = .66*sin(pi*u)**.85+.035
                z = upper-3.7-1.9*u+(.21 if soft else 0)
                blink_width = .1
            rows.append([point(x,z-width*k,.74 if which==0 else .54,
                               h+.55-blink_width*k) for k in (0,1)])
        crease = "Contour" if soft else "Rose"
        mesh.grid(rows if s>0 else rows[::-1],crease if which==2 else "Plum ink",False,False)
    wings = [[(31.8,106),(34,103.9),(42.1,101.9),(37,108.8),(32.7,112.6)],
                 [(29.8,104.5),(34.5,100.72),(33.1,105.6)],
                 [(33.8,106.5),(39.4,101.1),(37,106.3)]]
    if soft:
        wings = [[(31.1,105.8),(34.5,104.1),(38,104.1),(41.8,103.1),
                  (39.4,106.96),(36.1,110.5),(34.2,112.3),(34.3,108.4)],
                 [(26.8,104.7),(29.7,102.6),(30.36,101.6),(30.5,103.62)],
                 [(31,104.4),(35.2,102.92),(36.7,101.5),(35.8,103.9)],
                 [(35.6,105.1),(40.1,102.6),(38.9,104.3)]]
        for x, span in [(26,1.1),(29.1,1.45),(31.4,1.9),(33.5,1.7)]:
            _, z, h = eyelid((x-10.4)/25.4)
            tip = [point(x-.94,z-.43,.78,h),point(x+.73,z-.9,.79,h),
                   point(x+span,z+.16+span*.16,.79,h+.5)]
            mesh.face(tip if s<0 else tip[::-1],"Brow")
    for wing in wings:
        points = []
        for x,z in wing:
            z += 2.2 if s<0 and not soft else 0
            if soft:
                _, _, closed_z = eyelid(clamp((x-10.4)/25.4))
                points.append(point(x,z,.81+max(0,x-33)*.57,closed_z-1+(z-105)*.26))
            else:
                points.append(point(x,z,.76+max(0,x-33)*.95,113+(z-106)*.52))
        mesh.face(points if s<0 else points[::-1],"Plum ink")
    obj = mesh.finish(False)
    obj.shape_key_add(name="Basis")
    key = obj.shape_key_add(name="Blink")
    for p,q in zip(key.data,closed,strict=True):
        p.co = q
    return key
