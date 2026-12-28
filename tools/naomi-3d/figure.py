"""Anatomical volumes, articulated hands, fitted clothes and shoes."""
from studio import (Surface, blend, cos, curve, ellipsoid, exp, loft,
                    shade, side, sin, smooth, srgb, tube, TAU)


def trunk(x, f, z):
    if z < 193:
        return blend("Neck", "Chest", smooth(153, 193, z))
    if z < 315:
        return blend("Chest", "Spine", smooth(264, 315, z))
    return blend("Spine", "Pelvis", smooth(316, 371, z))


def chest():
    skin = Surface("Neck and shoulders", "03 Body", trunk)
    def clavicle(p,a):
        x,f,z = p
        y = 201-.115*abs(x)
        ridge = exp(-((z-y)/3.1)**2)*smooth(0,14,abs(x))*(1-smooth(28,58,abs(x)))
        return x,f+1.42*ridge*max(0,cos(a)),z
    def skin_tone(h,a):
        warmth = smooth(154,191,h)
        shadow = .26*exp(-((h-202+4*abs(sin(a)))/2.8)**2)*abs(sin(a))*max(0,cos(a))
        return shade(srgb("ffd7bf"), (.44+.56*warmth)*(1-shadow))
    loft(skin, [(135,0,-6,15,15),(151,0,-7,18,18),(173,0,-9,19,19),
                (185,0,-8,24,23),(198,0,-7,49,30),(211,0,-6,74,40),
                (223,0,-3,78,47),(236,0,1,75,52),(249,0,3,65,48)],
         "Blush",56,5,clavicle,skin_tone)
    skin.finish()
    jersey = Surface("Square neck • silk jersey", "04 Outfit", trunk)
    def neckline(p,a):
        x,f,z = p
        # Bound neckline, a slight dip in front and a rounded bust.
        return x, f+3*sin(3*a)**2*max(0,cos(a))*exp(-((z-265)/26)**2), z-11*sin(a)**2*(1-smooth(238,256,z))
    loft(jersey,[(235,0,3,77,55),(237,0,4,78,56),(241,0,5,78,57),
                 (254,0,10,80,66),(269,0,12,79,71),(285,0,11,75,68),
                 (307,0,8,66,60),(327,0,8,62,56),(338,0,9,61,56),
                 (352,0,9,62,56),(368,0,9,61,54)], "Camisole", 40, 3,neckline)
    border = [(77*sin(a/16),3+55*cos(a/16),235-11*sin(a/16)**2,.9) for a in range(-13,14)]
    tube(jersey, border,"Cuffs",2,8)
    jersey.finish()
    necklace = Surface("Pendant chain", "05 Jewellery", trunk)
    tube(necklace,[(0,-29,176,.68),(-14,-23,177,.66),(-20,-9,179,.65),(-22,6,185,.68),(-21,17,191,.68),(-17,25,199,.69),
                   (-8,35,211,.71),(0,42,219,.78),(8,35,211,.71),(17,25,199,.74),
                   (21,17,191,.68),(22,6,185,.68),(20,-9,179,.65),(14,-23,177,.66),(0,-29,176,.68)],"Silver",4,6)
    ellipsoid(necklace,(0,43,220),(1.5,1.5,1.8),"Silver")
    tube(necklace,[(1,44,221,.28),(-3,45,222,1.65),(-4,47,226,2.15),
                   (-2,49,229,2.1),(2,50,230,1.6),(6,49,227,.12)],"Iris metal",3,9)
    necklace.finish()


def lower():
    mesh = Surface("Shorts • high waist", "04 Outfit", "Pelvis")
    loft(mesh, [(354,0,6,66,59),(366,0,5,70,65),(385,0,2,78,70),(412,0,-1,87,74),
                (436,0,-4,92,77),(453,0,-4,92,75),(460,0,-4,86,71),
                (466,0,-3,67,67),(470,0,-3,49,62)],"Shorts",36,3,power=.86)
    tube(mesh,[(0,f,z,r) for f,z,r in [(69,361,.55),(72,386,.68),(73.1,415,.73),
        (73.4,438,.68),(70.8,451,.7),(66,465,.7),(61,472,.38),(52,480,.2)]],"Plum ink",3,7)
    tube(mesh,[(12,69,363,.46),(12,71.8,386,.5),(12,72.5,417,.54),(10,73,426,.59),
               (7,73.1,431,.53),(1,73.4,435,.37)],"Plum ink",3,6)
    for s in side:
        tube(mesh,[(s*x,f,z,r) for x,f,z,r in [(1,71.4,450,.29),(10,72.1,444,.7),
            (19,71.8,440,1.4),(30,70.3,433,1.7),(40,68,431,.16)]],"Shorts",4,8)
    mesh.finish()
    sash = Surface("Obi", "04 Outfit", trunk)
    def folds(p,a):
        x,f,z=p
        twist=z+1.9*sin(2*a+.05*z)
        bulge=(.7*sin(.72*z+3*a)+.42*cos(z*.93+2*a))*smooth(337,344,z)*(1-smooth(356,364,z))
        return x+bulge*sin(a), f+bulge*cos(a), twist
    loft(sash,[(337,0,8,63,58),(339,0,8,66,61),(344,0,8,67,62),
               (356,0,7,70,64),(363,0,6,72,66),(365,0,6,70,65)],
         "Silk", 42,5,folds)
    sash.finish()
    for s, suffix in side.items():
        def leg(x,f,z):
            if z < 499:
                return blend('Pelvis', 'Thigh'+suffix, smooth(410,499,z))
            if z < 870:
                return blend('Thigh'+suffix, 'Shin'+suffix,smooth(610,675,z))
            return blend('Shin'+suffix,'Foot'+suffix,smooth(871,936,z))
        shorts = Surface("Shorts"+suffix,"04 Outfit",leg)
        for h,ink in [(0,"Shorts"),(1,"Cuffs")]:
            shape = [(435,44,-2,46,68),(456,46,-2,48,71),(478,46,-2,48,71),
                     (497,45,-2,46,67)] if not h else [
                         (485,46,-2,47,69),(487,46,-2,48.5,70),(503,45,-1,47,69),(506,45,-1,46,67)]
            loft(shorts,[(v,s*x,y,w,d) for v,x,y,w,d in shape],ink,28,2,
                 lambda p,a:(p[0],p[1],p[2]-s*6*sin(a)-2*cos(a)),power=.91)
        shorts.finish()
        tights = Surface("Stocking"+suffix, "03 Body", leg)
        def dye(h,a):
            return shade(srgb("5e3953"), (.54+.46*smooth(490,568,h))*(.82+.18*cos(2*a))
                         * (1-.22*exp(-((h-649)/14)**2)*max(0,-cos(a))))
        shape = [(473,44,0,41,62),(493,44.8,1,44,64),(524,44.7,3,43.3,60),
                 (557,43,4,40,53),(592,40,6,35,43),(624,37,8,31,34),
                 (644,36,9,30,34),(660,36,9,29,33),(678,36,-1,28,35),
                 (710,37,-8,31,42),(737,37,-10,31.4,42),(770,37,-10,29,38),
                 (806,35,-10,25,29),(848,34,-10,20,23),(879,33,-8,17,21),
                 (902,33,-6,17,20),(919,33,0,18,26),(938,33,9,19,35),
                 (948,33,17,20,34),(957,33,23,21,32)]
        loft(tights,[(v,s*x,y,w,d) for v,x,y,w,d in shape],"Stockings",24,2,dye=dye)
        tights.finish()
        shoe(s)


def shoe(s):
    suffix = side[s]
    shoe = Surface("Mary Jane"+suffix, "06 Footwear", "Foot"+suffix)
    x = s*33
    def sole(p,a):
        return (p[0] + (p[1]-12)*s*.035, p[1], p[2]-.8*cos(a))
    for top, radius, ink in [(970,27.6,"Sole"), (965,27.3,"Silk"),(962,27.1,"Leather")]:
        h = 981.2 if ink=="Sole" else top+6
        loft(shoe,[(top,x,27,radius-1.4,64.6),(top+1.3,x,27,radius,66.2),
                   (h-1.6,x,27,radius,66.3),(h,x,27,radius-1.4,65)],
             ink,32,1,sole,power=.68)
    # Sections along the foot, toe cap at the front, counters at the back.
    rows=[]
    for f, width, top in curve([(-37,6,944),(-34,15,924),(-27,20,917),(-14,22,919),
                                (2,23,925),(28,22,937),(48,24,943),
                                (67,25.1,945),(82,21,948),(89,14,951),(91,9,955),(91.6,2,959)],3):
        ring=[]
        for j in range(24):
            a=TAU*j/24
            u = abs(sin(a))**.82 * (-1 if sin(a)<0 else 1)
            v = max(0,cos(a))**.87
            ring.append(shoe.point((x+width*u+s*.035*(f-12),f,
                                     964.5-(964.5-top)*v)))
        rows.append(ring)
    shoe.grid(rows,"Leather")
    for sign in (-1,1):
        # A band rests against the front of the tights before crossing over
        # the vamp. Each end is buried in the leather at the side seam.
        pts = [(x+sign*dx, f, z+.94*sign, 3.7) for dx,f,z in [
            (18.7,-14,931),(20.2,-6,921),(19.4,5,917),(16.7,17,918),
            (9,27,921),(0,34,925),(-9,38,932),(-16,39,940),
            (-20,40,947),(-20,41,953)]]
        tube(shoe,pts,"Silk",3,12,.34,axis=(0,1,-.28))
    tube(shoe,[(x+s*22,f,z,1.22) for f,z in [(-14,916),(-4,919),(-6,927),(-16,924),(-14,916)]],
         "Silver",1,6)
    tube(shoe,[(x+s*22.2,-13,921,.76),(x+s*22.6,-9,922,.8),(x+s*22.1,-4,923,.63)],
         "Silver",1,6)
    shoe.finish()


def arm_weight(s,z):
    suffix = side[s]
    if z < 255:
        return blend("Chest","UpperArm"+suffix, smooth(192,254,z))
    if z < 410:
        return blend("UpperArm"+suffix,"Forearm"+suffix,smooth(304,367,z))
    return blend("Forearm"+suffix, "Hand"+suffix,smooth(447,482,z))


def arm(s):
    suffix = side[s]
    mesh = Surface("Arm"+suffix,"03 Body",lambda x,y,z:arm_weight(s,z))
    loft(mesh, [(h,x*s,f,w,d) for h,x,f,w,d in [
        (221,78,0,10,11),(240,86,0,21,21),(300,107,0,22,22),
        (335,120,0,19,20),(371,131,1,21,21),(411,143,3,16,17),
        (455,151,5,12,14),(475,153,9,11,13),(500,155,13,11,13)]],
        "Porcelain",18,2)
    mesh.finish()
    hand = Surface("Hand"+suffix,"03 Body",lambda x,y,z:arm_weight(s,z))
    loft(hand,[(z,s*x,y,w,d) for z,x,y,w,d in [
        (460,152,7,10,12),(480,153,9,11,14),(494,155,12,13,16),
        (508,156,14,13,17),(516,156,14,11,16),(522,157,15,8,14)]],
         "Porcelain",18,2)
    tube(hand,[(s*x,y,z,r) for x,y,z,r in [(149,19,488,6),(145,25,503,6.4),
            (144,27,515,5.5),(145,31,527,4.1),(144,32,533,2.2),(144,32,534,.6)]],"Porcelain",3,10)
    for j in range(4):
        y = 26-j*8
        x = 158+(2-abs(j-1.5))*2.6
        end = [554,561,557,544][j]
        tube(hand,[(s*(x-3),y,508,4.9),(s*x,y,521,4.3),(s*(x-1),y+1,536-j*1.6,4.1),
                   (s*(x-6),y+3,end-7,3.6),(s*(x-12),y+4,end-2,2.8),
                   (s*(x-13),y+4,end,.9)],"Porcelain",3,12)
        ellipsoid(hand, (s*(x-6.5),y+3,end-5.2),(2.25,2.38,3.9),"Nail",12,7)
    hand.finish()


def body():
    chest()
    lower()
    for s in side:
        arm(s)

def headset():
    """Removable graphite headphones resting around the collar."""
    from studio import collection
    group = collection("08 Headphones")
    band = Surface("Headband",group.name,"Headphones")
    for radius, ink,depth in [(4,"Graphite",0),(2.6,"Cushion",3.4)]:
        guide=[(-37,43,195),(-38,12,183),(-32,-19,178),(-18,-33,176),(0,-35,175),
               (18,-33,176),(32,-19,178),(38,12,183),(37,43,195)]
        tube(band,[(x,f,z+depth,radius) for x,f,z in guide],ink,4,12,.74,axis=(0,0,1))
    band.finish()
    for s,b in side.items():
        cup = Surface("Moon"+b,group.name,"Headphones")
        a = s*.49
        def local(x,y,z):
            return (s*29+cos(a)*x+sin(a)*y,56+cos(a)*y-sin(a)*x,204+z)
        for y,w,d,h,ink in [(-5,17,8,20,"Cushion"),(1,17.7,7.4,20.1,"Graphite"),
                           (5,16.7,4.7,18.9,"Iris metal"),(7,15.4,4.5,17.8,"Graphite")]:
            ellipsoid(cup,local(0,y,0),(w,d,h),ink,28,16,-a)
        tube(cup,[(*local(x,11.6,z),r) for x,z,r in [
            (2,-7,.14),(-3,-5,1.7),(-5,0,2.4),(-2,5,2.4),(3,6,1.32),(6,3,.13)]],
            "Moonlight",4,10,.5)
        tube(cup,[(*local(s*x,y,z),r) for x,y,z,r in [
            (6,-13,-12,2.1),(14,-8,-9,2),(17,-2,-5,2),(17,0,1,1.6)]],"Graphite",3,9)
        cup.finish()
    return group
