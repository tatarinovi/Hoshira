"""Sculpted bob. Each guide is in the same local space as the face and rig."""
from studio import (V, Surface, blend, cos, curve, exp, sin, smooth, srgb,
                    side, shade, TAU)

PLUM = srgb("56334f")


def lock(mesh, guide, angle, tone, index, joint=None):
    """Sweep a shallow lens along a lock, painting the ribbon on both sides."""
    path = curve(guide, 6)
    rings = []
    for i, (x,y,z,width,depth) in enumerate(path):
        u = i/(len(path)-1)
        tangent = (V(path[min(i+1,len(path)-1)][:3])-V(path[max(i-1,0)][:3])).normalized()
        if angle is None:
            # Crown paths run front to back. Keep their width in the
            # head's lateral direction, even at a horizontal tangent.
            radial = tangent.cross(V((1,0,0)))
        else:
            a = angle[0]*(1-u)+angle[1]*u
            radial = V((sin(a),cos(a),-.15))
        across = radial.cross(tangent).normalized()
        normal = tangent.cross(across).normalized()
        line = []
        weights = blend("Head",joint,smooth(85,166,z)) if joint else "Head"
        for j in range(24):
            t = TAU*j/24
            v,c = sin(t),cos(t)
            # The gently convex centre rolls into a fine dark tapered edge.
            p = V((x,y,z)) + across*(v*max(.04,width)) + normal*max(.04,depth)*c*abs(c)**.95
            # The top follows one dome even where transverse lock sections
            # meet. This also removes spikes from near-horizontal root keys.
            if p.z < 35:
                cap = 15.4+.0065*(p.x-2)**2+.0038*(p.y-3)**2
                p.z += smooth(32,18,p.z)*max(0.,cap-p.z)*.77
            h = 62+3*sin(.6*index)+3.6*v+1.9*cos(9*v+index)
            glint = exp(-((p.z-h)/8.3)**2)*(.78+.29*sin(8*v+index))
            fade = exp(-((p.z-63)/34)**2)
            highlight = exp(-((v+.57)/.12)**2)*fade
            threads = .98+.07*cos(18*v+3*u+index)+.06*sin(25*v+5*u)
            color = (.63+.30*c+.13*fade+glint*1.29+highlight*.54
                     +.24*exp(-((z-147)/19)**2)) * (1-.98*abs(v)**2.9)
            color *= tone*threads*(1-.26*smooth(.83,1,u))
            line.append(mesh.point(p,color=shade(PLUM,color),bone=weights))
        rings.append(line)
    mesh.grid(rings,"Bob")


def undercut():
    # Hold the dark contact shadow inside the moving hair silhouette. The
    # surface retreats behind the ear before the shorter outer locks end.
    core = Surface("Bob • core","02 Hair","Head")
    rows = []
    for h,w,d,start in curve([
            (21,7,10,0),(33,33,34,0),(51,46,46,0),(68,53,52,.1),
            (84,54,57,.59),(96,54,59,1.35),(113,53,62,1.94),
            (137,46,56,2.1),(154,32,42,2.4),(161,20,32,2.66)],3):
        rows.append([core.point((w*sin(a),d*cos(a)-13,h))
                     for a in [start+(TAU-2*start)*k/39 for k in range(40)]])
    core.grid(rows,"Aubergine",False,False)
    core.finish(False)


def sweep(s):
    mesh = Surface("Bob • sweep"+side[s],"02 Hair","Head")
    joint = "Hair"+side[s]
    # The nape tier is slightly shorter towards the centre at the back.
    for j in range(8):
        a = 1.54+.221*j
        wave = sin(3.4*j+.78*s)
        guide = []
        for h,rx,ry,bend,width,depth in [
                (22,9,10,-.26,1,.4),(33,33,35,-.18,8,4),(59,51,57,-.10,10,5),
                (88,58,65,.12,11,5),(112,61,70,.25,12,5),
                (137,62,67,.1,11,4.6),(154,54,61,.07,9,4.2),
                (167+3*wave,44,53,.11,4.4,2.7),(177+2*wave,28,43,.18,.09,.06)]:
            a2 = a+bend+.078*wave
            k = smooth(110,170,h)
            guide.append((s*(rx+wave*2.5)*sin(a2)+6*(1-smooth(22,60,h)),
                          (ry+wave*3)*cos(a2)-11,h-k*j*.74,width,depth))
        lock(mesh,guide,(s*(a-.19),s*(a+.16)),.72+.17*wave,j,joint)
    # Longer tips remain visible between the clefts of the upper tier.
    for j in range(6):
        a = 1.64+.271*j
        guide = []
        wave = cos(1.94*j+.3*s)
        for h,rx,ry,bend,width,depth in [
                (53,49,53,-.15,1,.4),(80,60,68,-.11,6,3),
                (106,69,74,.18,10,4),(132,73,76,.13,10,4.1),
                (151,69,70,.04,6,3.5),(164,61,62,.07,4,2.1),
                (171,48,52,.14,.08,.05)]:
            a2=a+bend+.07*sin(1.7*j+.036*h)
            k=smooth(118,171,h)
            guide.append((s*(rx+wave*2)*sin(a2),(ry+wave*2)*cos(a2)-10,
                          h+k*(4.3*wave+.4*j),width,depth))
        lock(mesh,guide,(s*(a-.21),s*(a+.15)),.81+.13*wave,j+3,joint)
    # Layers which arc from the cowlick to the temple and across the back.
    # The parting shifts left near the crown and converges towards the nape.
    for j in range(6):
        a = 1.84+.21*j
        wave = sin(1.8*j+.28*s)
        guide = []
        for h,rx,ry,bend,width,depth in [
                (23,3,6,-.33,1.2,1),(19,21,25,-.28,6,3),
                (36,43,45,-.22,10,4.6),(60,58,63,-.18,12,5.6),
                (85,66,71,-.04,12.2,5.6),(107,72,79,.10,12,5.4),
                (124,74,81,.18,9,4.7),(136,74,81,.28,5.1,3.3),
                (143,72,80,.42,.1,.1)]:
            k = smooth(93,145,h)
            a2=a+bend*(1-.06*j)+s*.038+.09*wave*k
            guide.append((s*(rx+wave)*sin(a2)+6*(1-smooth(21,64,h)),
                          (ry+wave)*cos(a2)-12,h+k*(wave*7-2.6*j),width,depth))
        lock(mesh,guide,(s*(a-.19),s*(a+.20)),.86+.08*wave,j+2,joint)
    guide = [(s*x,y,z,w,d) for x,y,z,w,d in [
        (36,8,35,.32,.2),(54,10,55,2.4,1.4),(65,9,85,3.1,2.1),
        (81,-6,108,2.8,1.9),(85,-26,130,2.2,1.6),
        (78,-38,142,1.35,.9),(67,-52,152,.11,.09)]]
    lock(mesh,guide,(s*.94,s*2.22),.89,4,joint)
    for offset in (0,1):
        guide = [(s*x,y,z,w,d) for x,y,z,w,d in [
            (30,23,42,.3,.1),(52,4,77,5,2.8),(65+7*offset,-33,103,6,3.8),
            (70+8*offset,-34,127,5.6,3.7),(68+7*offset,-35,149,5.4,2.8),
            (61+10*offset,-23,163-4*offset,3,1.4),(51+13*offset,-17,174-6*offset,.09,.09)]]
        lock(mesh,guide,(s*.93,s*1.54),1+.17*offset,offset+4,joint)
    if s==1:
        lock(mesh,[(7,3,19,2,1),(4,-21,18,10,4),(-1,-54,30,13,6),
           (-6,-80,58,15,5),(-7,-93,84,15,5),(-3,-98,104,12,5),
           (7,-101,122,6,2.8),(20,-99,132,.1,.1)],None,1.04,2,joint)
    mesh.finish()


def temple(s):
    mesh = Surface("Temple"+side[s],"02 Hair","Head")
    def ribbon(guide,angle,tone,index):
        lock(mesh,[(x*s,y,z,w,d) for x,y,z,w,d in guide],(s*angle[0],s*angle[1]),tone,index,"Hair"+side[s])
    ribbon([(3,19,27,1,.6),(24,34,29,10,4.8),(41,34,45,13,6),
            (52,24,67,12,6),(56,11,82,10,5),(57,-9,92,9,4),
            (58,-36,112,7,4),(61,-34,137,6,3),(49,-11,163,.12,.12)],
           (.44,1.83),.85,5)
    ribbon([(8,23,18,1,.3),(27,29,24,9,4),(45,28,42,10,4),
            (57,17,66,11,4.7),(63,-2,87,9,5.2),(66,-33,110,8,4.1),
            (70,-34,135,7,3.4),(69,-23,153,4,2),(56,-23,167,.14,.1)],
           (.48,1.63),.92,2)
    ribbon([(7,32,32,2.4,1),(26,45,45,9,4.9),(40,43,70,10,5.6),
            (43,36,96,8,4.3),(42,26,124,7.2,4),(38,25,150,4.7,2.55),
            (30,28,170,.08,.08)],(.53,1.17),.87,7)
    ribbon([(13,40,40,.5,.4),(32,46,60,6,3.8),(40,41,89,5,3),
            (42,37,112,4.4,2.9),(37,35,126,2.86,2.3),(29,36,135,.1,.1)],
           (.52,.84),.87,3)
    if s<0:
        ribbon([(6,8,19,.2,.1),(26,32,25,1.6,.9),(45,33,42,2.2,1.4),
                (67,29,68,2,1.4),(81,22,94,1.6,1),(78,14,109,.08,.04)],
               (.38,1.3),1.08,8)
    mesh.finish()


def fringe():
    mesh = Surface("Parting and fringe","02 Hair","Head")
    def bang(points, angle, tone, i):
        lock(mesh,points,(angle,angle*.78),tone,i)
    # The lifted roots follow the parting into the crown. Both banks
    # turn smoothly into the nape when viewed from above.
    for s in side:
        guide = [(s*x+6,y,z+s*1.6,w,d) for x,y,z,w,d in [
            (0,32,31,.32,.23),(6,25,23,6,4),(12,11,20,10,4.3),
            (19,-13,20,12,4.5),(23,-38,29,11,4.3),
            (30,-53,45,10,3.7),(35,-58,65,5,2.8),(37,-63,85,.1,.1)]]
        lock(mesh,guide,None,.96,4)
    # Short overlapping arches around the cowlick, then the two side sweeps.
    for s in side:
        for j in range(3):
            f = j*9
            h = j*5
            bang([(6,6+f,25+h,.64,.6),(s*9+6,8+f,22+h+s*1.5,9,4),
                  (s*27,7+f,23+h,11,4.4),(s*42,3+f,36+h,11,4.9),
                  (s*54,1+f,54+h,10,4),(s*60,-4+f,74+h,6,3),
                  (s*59,-16+f,94+h,.11,.1)],s*1.1,.83+j*.031,j)
    bang([(6,22,27,.5,.4),(-13,37,29,9,4),(-33,43,41,13,6),
          (-47,40,65,11,5.1),(-53,31,88,10,4.6),(-55,15,112,8,4.2),
          (-59,9,139,6,3),(-50,6,159,3,1.5),(-41,0,169,.06,.06)],-.78,.82,7)
    bang([(6,33,32,.7,.5),(-12,45,34,10,4.5),(-29,51,53,13,5),
          (-38,46,79,10,5),(-41,41,105,8,4.3),(-38,38,123,4,2.8),
          (-28,35,135,.09,.1)],-.54,.89,5)
    bang([(6,28,30,.3,.3),(19,44,36,10,4.8),(35,44,52,11,5),
          (45,37,72,10,4.7),(51,25,91,8,4),(55,10,102,.1,.1)],.67,.82,3)
    bang([(6,36,32,.5,.5),(17,49,40,10,4.9),(22,54,62,10,5.3),
          (27,50,83,7,3.7),(31,43,94,4.5,2.5),(36,39,104,.1,.1)],.33,.95,1)
    # An inner sweep closes the forehead gap without filling the silhouette.
    bang([(6,36,41,.2,.3),(-4,47,61,8,4),(-8,52,83,12,4),(-10,52,99,7,4),
          (-7,47,113,.1,.1)],-.1,.72,3)
    # A broad, gently rounded central fringe and two finer split ends.
    bang([(6,36,36,.3,.3),(-11,49,42,10,5),(-22,55,64,10,5.7),
          (-25,54,89,6,3.8),(-24,50,108,.1,.2)],-.34,.91,4)
    bang([(5,37,34,.6,.4),(5,55,50,10,5),(5,59,75,9,4.7),
          (4,57,94,5,3.5),(-2,54,111,.1,.1)],.14,.93,5)
    bang([(5,38,34,.3,.4),(-4,55,48,10,5.6),(-6,62,65,13.8,5.7),
          (-8,63,85,12.3,5.4),(-9,59,101,7.2,3.8),(-7,48,114,.13,.12)],-.12,1.1,6)
    # Conceal the root of the guide fan with two continuous parted wisps.
    for s in side:
        bang([(6,35,40,.6,.4),(s*9+6,37,35,6,3.5),(s*26+5,39,38,8,3.6),
              (s*39,39,51,6,3.6),(s*50,32,74,3.4,2.8),
              (s*59,18,95,.1,.1)],s*.77,1.03,3)
        bang([(6,16,28,.4,.4),(s*7+6,19,23,9,4.3),(s*24+4,19,26,11,4.7),
              (s*41,20,37,9,4.1),(s*55,15,58,6,3),(s*64,4,86,.1,.1)],
              s*.63,.89,6)
    for angle,points in [
            (-.37,[(1,39,36,.4,.4),(-14,54,55,3,1.6),(-21,58,79,2,1.3),
                   (-19,57,99,1,.6),(-15,53,109,.05,.05)]),
            (.24,[(4,39,37,.3,.3),(11,58,57,2.5,1.1),(11,61,77,1.9,.87),
                  (6,60,99,1,.43),(-2,55,112,.05,.05)])]:
        bang(points,angle,.87,6)
    mesh.finish()


def bob():
    undercut()
    for s in side:
        sweep(s)
        temple(s)
    fringe()
    pins = Surface("Twin diamond slides","02 Hair","Head")
    # Each slide is a solid bevelled ring. Sharing the last and first
    # edge prevents a gap at the join when viewed in profile.
    for z,x in [(77,51.7),(90.5,54.0)]:
        rings=[]
        for radius,lift in [(1.,0),(1.,1.75),(.91,2.09),(.62,2.09),(.54,1.75),(.54,0)]:
            ring=[]
            for u,v in [(-1.3,-9),(6.15,-.43),(1.3,9),(-6.15,.43)]:
                dx = u*radius
                ring.append(pins.point((x+dx+.61*lift,35-1.12*(x+dx-52)+.79*lift,z+v*radius)))
            rings.append(ring)
        rings.append(rings[0])
        pins.grid(rings,lambda i: "Aubergine" if i in (0,4,5) else "Iris metal",True,False)
    obj=pins.finish()
    for poly in obj.data.polygons:
        poly.use_smooth=False
