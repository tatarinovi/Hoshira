"""Clothes, hands, headphones and shoes for the A2 turnaround."""
from math import sin, cos, exp, sqrt, pi
from studio import (Surface, blend, collection, curve, ellipsoid, loft, paint,
                    shade, side, smooth, srgb, tube, TAU, V)
from figure import trunk


def fabric():
    paint("Honey","eab095",.73,sheen=.05)
    paint("Oat","dfc6ad",.74,sheen=.13)
    paint("Canvas","f2dec6",.62,sheen=.18)
    paint("Sand","c5a58e",.76,sheen=.11)
    paint("Jersey","412c3e",.77,sheen=.08)
    paint("Seam","52384c",.78,sheen=.08)
    paint("Rib","593751",.67,sheen=.16)
    paint("Heather","b895c8",.72,sheen=.16)
    paint("Pleat","a480b5",.65,sheen=.12)
    paint("Lavender","caa2df",.65,sheen=.16)
    paint("Mauve","856191",.52,sheen=.2)
    paint("Gold","ffa94c",.38,.38)
    paint("Milk","f6d5bd",.46,.18)


def upper():
    skin=Surface("Shoulders","03 Body",trunk)
    def tone(h,a):
        return shade(srgb("ffd6bc"),(.36+.59*smooth(149,194,h))*(1-.12*exp(-((h-208)/4)**2)))
    def clavicle(p,a):
        x,y,h=p
        return x,y+1.6*max(0,cos(a))*exp(-((h-206+abs(x)*.25)/4)**2)*smooth(0,16,abs(x)),h
    loft(skin,[(131,0,-6,16,14),(154,0,-7,18,19),(173,0,-7,19,21),
        (187,0,-5,23,22),(200,0,-5,48,31),(217,0,-3,75,43),
        (227,0,-1,76,45),(241,0,2,68,46),(254,0,5,60,46)],
        "Blush",52,4,clavicle,tone)
    skin.finish()

    waist=Surface("Waist","03 Body",trunk)
    loft(waist,[(326,0,7,53,47),(358,0,7,55,50),(379,0,6,57,51),(402,0,4,61,56)],
         "Porcelain",40,3)
    waist.finish()
    shirt=Surface("Scoop tee","04 Outfit",trunk)
    # Continuous circular binding around a wide, lowered neckline.
    sections=curve([(218,59,48,38),(220,61,50,37),(224,69,55,30),
                     (237,75,62,18),(264,76,68,8),(278,75,68,8),
                     (294,71,64,7),(316,63,56,7),(339,61,55,7),
                     (348,62,55,7),(358,61,54,7),(364,61,55,7)],4)
    rows=[]
    for z,rx,ry,drop in sections:
        ring=[]
        for j in range(72):
            a=TAU*j/72
            h=z+12*max(0,cos(a))**4*(1-smooth(220,261,z))-(1-smooth(220,258,z))*(drop*.76*sin(a)**2+15*max(0,-cos(a)))
            h+=1.2*sin(2*a+.021*z)*smooth(290,364,z)
            ripple=1.35*sin(.25*z-4.1*a)*exp(-((z-331+14*sin(a))/21)**2)
            f=(7*smooth(215,255,z)+(ry+ripple)*cos(a))
            f+=3.8*sin(2.4*a)**2*max(0,cos(a))*exp(-((z-263)/23)**2)
            ring.append(shirt.point(((rx+ripple)*sin(a),f,h)))
        rows.append(ring)
    shirt.grid(rows,lambda i:"Seam" if i<4 or i>=len(rows)-3 else "Jersey",True,False)
    shirt.finish()


def jacket():
    # A fleece shell with a real inside surface, rolled piping and zipper.
    jacket=Surface("Open bomber","04 Outfit",trunk)
    outer,inner=[],[]
    edges={s:[] for s in side}
    for h,w,d,f,angle in curve([
        (187,57,50,-7,1.27),(192,74,60,-4,1.07),(203,91,67,-5,.88),
        (227,93,76,0,.79),(255,95,84,5,.73),(281,97,88,7,.70),
        (316,99,81,6,.68),(352,103,84,5,.65),(373,103,84,4,.65),
        (387,96,79,4,.68),(392,95,77,2,.68),(404,99,79,2,.69),
        (413,99,80,2,.69),(416,96,79,2,.69)],3):
        row,lining=[],[]
        for j in range(73):
            a=angle+(TAU-2*angle)*j/72
            flap=exp(-((min(a,TAU-a)-angle)/.24)**2)
            fold=(1.34*sin(6*a+h*.026)+1.4*cos(.19*h+5*a)*smooth(344,371,h))*smooth(206,283,h)
            z=h+flap*(30*(1-smooth(192,260,h))+8*smooth(279,393,h))
            z+=1.8*cos(4*a+.02*h)
            x=(w+fold)*sin(a)
            y=(d+fold)*cos(a)+f+flap*(10+6*(1-smooth(246,313,h)))
            row.append(jacket.point((x,y,z)))
            lining.append(jacket.point((x-3.1*sin(a),y-3.1*cos(a),z)))
            if j in (0,72):
                edges[1 if j==0 else -1].append((x,y,z))
        outer.append(row)
        inner.append(lining)
    jacket.grid(outer,lambda i:"Rib" if i>=30 else "Oat",False,False)
    jacket.grid(inner,"Sand",False,False)
    for k in (0,-1):
        jacket.bridge(outer[k],inner[k],"Oat",False)
        jacket.bridge([r[k] for r in outer],[r[k] for r in inner],"Canvas",False)
    for s,path in edges.items():
        tube(jacket,[(x,y+1,z,2.4) for x,y,z in path],"Canvas",1,9)
        tube(jacket,[(x-1.6*s,y+1.2,z,1.05) for x,y,z in path[5:]],"Sand",1,8)
        x,y,z=path[-2]
        ellipsoid(jacket,(x,y+3,z-2),(3.1,2.3,5),"Gold")
        if s==1:
            tube(jacket,[(x,y+4,z-4,2.4),(x,y+5,z+4,3.8),(x+1,y+6,z+9,3.2)],"Gold",2,9,.42)
    jacket.finish()
    # Double-bent hood with a visible lining below the nape.
    hood=Surface("Hood • moon","04 Outfit",trunk)
    rim=[]
    rows=[]
    for j in range(77):
        a=.76+(TAU-1.52)*j/76
        c,u=cos(a),sin(a)
        end=abs(j-38)/38
        top=196+22*end**3.8
        w=83+9*end**7
        f=94+9*end
        prof=[(w-12,f-14,top+14),(w-9,f-10,top+1),
              (w,f,top-3),(w+3,f+5,top+5),
              (w+2,f+9,top+21),(w-2,f+6,top+42),
              (w-15,f-8,top+68),(w-22,f-23,top+74)]
        row=[]
        for rx,ry,h in curve(prof,3):
            bend=1-end**3
            p=(u*rx,c*ry-3,top+(h-top)*bend+11*end**10)
            row.append(hood.point(p))
        rim.append((u*w,c*f-3,top-3+11*end**10,1.7))
        rows.append(row)
    hood.grid(rows,"Oat",False,False)
    tube(hood,rim,"Canvas",1,8)
    tube(hood,[(x,-106+.006*x*x+.2*(h-193),h+24,r) for x,h,r in [(8,184,.1),(-1,187,3),(-7,195,5),
                  (-6,205,5.1),(3,211,4),(12,209,2.3),(18,203,.2)]],"Rib",3,10,.55)
    hood.finish()


def arm(s):
    b=side[s]

    def attach(x,y,z):
        if z<267:
            return blend("Chest","UpperArm"+b,smooth(188,251,z))
        if z<393:
            return blend("UpperArm"+b,"Forearm"+b,smooth(280,355,z))
        return blend("Forearm"+b,"Hand"+b,smooth(435,460,z))

    sleeve=Surface("Balloon sleeve"+b,"04 Outfit",attach)
    def gather(p,a):
        x,f,h=p
        t=smooth(203,257,h)
        fold=exp(-((h-329-s*7*sin(a))/22)**2)*cos(h*.23+3*a)
        bottom=smooth(355,415,h)
        r=2.2*fold+bottom*1.6*cos(a*7+.026*h)
        return x+r*sin(a), f+r*cos(a), h-s*sin(a)*12*t
    loft(sleeve,[(h,s*x,f,r,d) for h,x,f,r,d in [
        (198,79,0,9,13),(205,85,0,24,29),(225,92,0,32,41),
        (254,103,-1,35,43),(292,116,-5,37,44),(317,125,-6,39,45),
        (344,136,-4,45,48),(370,146,0,47,51),(389,151,3,44,47),
        (398,154,5,37,42),(404,155,6,22,25),(414,155,6,18,19)]],
        "Oat",36,4,gather)
    loft(sleeve,[(h,s*x,6,r,r*1.11) for h,x,r in
        [(400,155,23),(405,155,26),(418,156,26),(423,157,25.5),
         (431,159,25),(438,161,24),(441,161,23)]],
        lambda i:"Lavender" if 3<=i<4 else "Rib",32,1,
        lambda p,a:(p[0],p[1],p[2]-s*8*sin(a)))
    sleeve.finish()
    # Fingers taper and curl towards the palm at rest.
    hand=Surface("A2 • hand"+b,"03 Body",attach)
    loft(hand,[(z,s*x,y,w,d) for z,x,y,w,d in [
        (418,156,7,12,15),(438,161,8,11,12),(448,163,9,10,11),
        (461,167,10,12,13),(473,171,11,12.6,13),(478,173,12,11,12),
        (484,174,13,8,9)]],"Honey",24,3)
    tube(hand,[(s*x,y,z,r) for x,y,z,r in [(160,15,453,5),(159,21,463,5.7),
        (157,25,471,4.8),(155,28,478,3.8),(156,29,482,2.4),(157,29,483,.6)]],
        "Honey",3,10)
    for i in range(4):
        x=166.4+5.1*i
        f=22-5.2*i
        angle=1.1*(i-1)
        h=[511,516,513,502][i]
        tube(hand,[(s*xx,y,z,r) for xx,y,z,r in [
            (x-6,f-3,467,2.4),(x-2,f-1,475,4.39),(x+2+angle*.55,f+1,490,4.02),
            (x+2+angle,f+6,h-7,3.78),(x+1+angle,f+8,h-3,3.1),(x+angle,f+9,h,.8)]],
            "Honey",3,12)
        ellipsoid(hand,(s*(x+2.67+angle),f+7,h-4),(.86,1.98,2.93),"Nail",10,6)
    hand.finish()


def skirt():
    def flare(x,y,z):
        weight=smooth(392,519,z)
        return blend("Pelvis","Hem"+side[1 if x>0 else -1],weight)
    skirt=Surface("Box pleats","04 Outfit",flare)
    # Each pleat returns under the next panel, leaving a small pocket of shadow.
    rows=[]
    for h,w,d in curve([(389,72,61),(409,83,70),(448,100,83),
                        (503,113,96),(521,119,99),(525,118,98)],3):
        ring=[]
        for i in range(14):
            for u,offset in [(-.5,-1),(-.47,1),(-.22,2),(.27,2),
                             (.48,1),(.5,0),(.45,-4),(.38,-7),(.47,-6)]:
                t=smooth(389,485,h)
                a=(i+u)*TAU/14
                k=1+offset*(.28+.72*t)/100
                ring.append(skirt.point((k*w*sin(a),k*d*cos(a)+2,
                                            h-t*(3.3*sin(a)**2+.95*cos(14*a)))))
        rows.append(ring)
    skirt.grid(rows,lambda i:lambda k:"Pleat" if k%9>=5 else "Heather",True,False)
    loft(skirt,[(374,0,6,60,55),(376,0,6,64,59),(390,0,5,71,63),
                (398,0,4,79,68),(400,0,4,79,68)],"Heather",52,2)
    tube(skirt,[(79*sin(a/10),68*cos(a/10)+4,398,1.3) for a in range(-32,33)],
         "Pleat",1,7)
    skirt.finish()
    lining=Surface("Skirt lining","04 Outfit",flare)
    loft(lining,[(395,0,3,68,59),(425,0,2,78,67),
         (451,0,0,87,73),(468,0,0,89,72)],"Rib",36,3)
    lining.finish()
    for s,b in side.items():
        def leg(x,y,z):
            if z<510:
                return blend("Pelvis","Thigh"+b,smooth(410,500,z))
            if z<863:
                return blend("Thigh"+b,"Shin"+b,smooth(608,683,z))
            return blend("Shin"+b,"Foot"+b,smooth(871,937,z))
        tights=Surface("Tights"+b,"03 Body",leg)
        def knit(h,a):
            intensity=(.5+.5*smooth(493,578,h))*(.91+.09*cos(2*a))
            return shade(srgb("493244"),intensity*(1-.18*exp(-((h-649)/15)**2)*max(0,-cos(a))))
        loft(tights,[(z,s*x,f,w,d) for z,x,f,w,d in [
            (422,43,-2,40,58),(457,46,0,46,65),(503,46,1,44,63),
            (539,45,4,41,57),(590,41,6,35,44),(619,37,8,31,34),
            (644,36,9,30,33),(664,36,8,29,33),(688,37,-3,31,39),
            (723,38,-10,32,43),(748,38,-11,30,40),(790,37,-10,25,33),
            (838,35,-9,20,24),(893,33,-7,16,19),(911,33,-7,16,20),
            (926,33,-3,17,21),(943,33,5,17,25),(956,33,17,16,29)]],
            "Stockings",32,3,dye=knit)
        tights.finish()


def sneaker(s):
    shoe=Surface("Court sneaker"+side[s],"06 Footwear","Foot"+side[s])
    def pos(x,f,z):
        return (s*(33+.10*f+x),f,z)
    for h,t,r,ink in [(961,981.8,29,"Canvas"),(977,982,29.3,"Sand")]:
        loft(shoe,[(h,0,27,r-1,69),(h+1,0,27,r,70),
                   (t-1,0,27,r,70),(t,0,27,r-1,69)],
             ink,44,1,lambda p,a:pos(*p),power=.61)
    rows=[]
    for f,w,h in curve([(-40,3,924),(-37,14,914),(-32,20,913),(-21,23,916),
                          (-7,23.5,917),(7,23,914),(19,23,907),(29,23,910),
                          (42,23,927),(54,24.5,936),(69,26,942),
                          (78,24,944),(86,19,946),(91,10,951),(92,3,958)],3):
        ring=[]
        for j in range(40):
            a=TAU*j/40
            x=w*abs(sin(a))**.81*(-1 if sin(a)<0 else 1)
            z=966-(966-h)*max(0,cos(a))**.8
            ring.append(shoe.point(pos(x,f,z)))
        rows.append(ring)
    shoe.grid(rows,lambda i:"Rib" if i<9 or i>=33 else "Oat")
    for direction in [-1,1]:
        tube(shoe,[(*pos(direction*x,f,h),r) for x,f,h,r in [
            (17,-26,939,4),(19,-11,938,6),(20,2,941,7),
            (22,10,947,7),(23,17,958,6),(22,19,965,4)]],
            "Lavender",3,10,.32,axis=(1,0,0))
        tube(shoe,[(*pos(direction*x,f,h),r) for x,f,h,r in [
            (8,13,911,2),(14,24,916,4),(16,44,934,4),(17,63,943,3)]],"Canvas",2,10)
    for i,(f,h) in enumerate([(23,906),(32,912),(41,922),(50,930),(59,936)]):
        tube(shoe,[(*pos(x,f+2*sin(.19*x+i),h+.034*x*x),1.86)
            for x in [-15,-11,-6,0,6,11,15]],"Mauve",2,8)
    shoe.finish()


def headset():
    group=collection("08 Headphones")
    band=Surface("Plum headband",group.name,"Headphones")
    guide=[(-38,38,200),(-63,13,188),(-56,-22,181),
           (-33,-42,178),(0,-51,177),(33,-42,178),(52,-22,181),
           (59,13,188),(42,38,200)]
    tube(band,[(*v,6) for v in guide],"Rib",5,16,1.87,axis=(0,0,1))
    tube(band,[(x*.9,f*.9,z,5) for x,f,z in guide],"Camisole",5,14,2.1,axis=(0,0,1))
    band.finish()
    for s,b in side.items():
        cup=Surface("Crescent cup"+b,group.name,"Headphones")
        a=.85
        def local(dx,dy,dz):
            return (4+s*(36+dx*cos(a)+dy*sin(a)-dz*.24),
                    40+dy*cos(a)-dx*sin(a)+.21*dz,207+dz)
        for offset,w,d,h,ink in [(-11,27,11,29,"Camisole"),
              (0,26,9,29,"Rib"),(5,25,9,28,"Aubergine"),(10,21,6,24,"Rib")]:
            rows=[]
            for j in range(24):
                t=(j/23-.5)*(pi-.025)
                ring=[]
                for k in range(40):
                    u=TAU*k/40
                    ring.append(cup.point(local(w*sin(u)*cos(t),offset+d*sin(t),
                                                h*cos(u)*cos(t))))
                rows.append(ring)
            cup.grid(rows,ink)
        tube(cup,[(*local(s*x,15.9-.009*(x*x+z*z),z),r) for x,z,r in
            [(4,-10,.2),(-2,-9,2.3),(-7,-3,3.8),(-6,4,3.8),(1,9,2.9),(8,7,.16)]],
            "Milk",4,10,.49,axis=(s*sin(a),cos(a),0))
        cup.finish()
    return group


def build():
    fabric()
    upper()
    skirt()
    jacket()
    for s in side:
        arm(s)
        sneaker(s)
    return headset()
