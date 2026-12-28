"""Fitted short jacket, jersey, skirt lining and accessories in A2 units."""
import bpy
from math import sin, cos, exp
from studio import (S, TAU, Surface, materials, parts, srgb, shade,
                    smooth, curve, loft, tube, blend, side)
from figure import trunk

JACKET = "10 • Bolero"
BODY = "03 Body"
OUTFIT = "04 Outfit"


def material(name, color, skin=False, tint=False):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    mat.diffuse_color = (*srgb(color), 1)
    tree = mat.node_tree
    tree.nodes.remove(tree.nodes["Principled BSDF"])
    node = tree.nodes.new("ShaderNodeGroup")
    node.node_tree = bpy.data.node_groups["A2 • Soft skin" if skin else "A2 • Velvet cel"]
    node.inputs[0].default_value = mat.diffuse_color
    node.inputs[1].default_value = .37 if skin else .58
    if tint:
        color = tree.nodes.new('ShaderNodeVertexColor')
        color.layer_name = 'Dye'
        color.location = (-290, 40)
        tree.links.new(color.outputs[0], node.inputs[0])
    tree.links.new(node.outputs[0], tree.nodes['Material Output'].inputs[0])
    materials[name] = mat


def discard(*names):
    for name in names:
        obj = bpy.data.objects[name]
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if not data.users:
            bpy.data.meshes.remove(data)


def prepare():
    for suffix in side.values():
        discard('Balloon sleeve'+suffix, 'Cuff binding'+suffix, 'Collar'+suffix, 'A2 • hand'+suffix)
    discard('Hood • moon', 'Open bomber')
    material("Silhouette", 'ffceb3', skin=True, tint=True)
    material("Buff", 'db8e93', skin=True)
    material("Nail silk", 'ffe3d9', skin=True)
    material("Cashmere", 'f2dccc', tint=True)
    material("Mercerised", '483446', tint=True)
    for name, rgb in (("Hem", "8c617e"), ("Butter", "fff0da"), ("Grosgrain", "342133"),
                      ("Satin", "d2a4d5"), ("Binding", "6f4a66"), ("Moonstone", "ffd28a"),
                      ("Rosewood", "513449"), ("Cord", "ab709f"), ("Inseam", "432f46")):
        material(name, rgb)


def bind():
    rig = bpy.data.objects["Naomi"]
    for obj in parts:
        obj.parent = rig
        arm = obj.modifiers.new("Naomi • joints", 'ARMATURE')
        arm.object = rig
        bpy.context.view_layer.update()
        if obj.name.startswith(('Arm and hand', 'Bolero sleeve', 'Knit sleeve')):
            mod = obj.modifiers.new("Tailored curves", 'SUBSURF')
            mod.levels = 1
            mod.render_levels = 2 if obj.name.startswith('Arm') else 1


def jersey():
    discard("Scoop tee")
    material("Chiffon skin", "ffccb2", skin=True)
    bpy.data.objects["Waist"].data.materials[0] = materials["Chiffon skin"]
    shirt = Surface("Fitted jersey", OUTFIT, trunk)
    sections = curve([(217,46,39,32), (220,53,43,32), (224,73,53,31),
                      (237,80,65,21), (251,78,73,11), (270,80,76,8),
                      (282,78,74,7), (298,72,65,7), (317,64,58,7),
                      (339,60,55,7), (345,62,55,7), (350,61,55,7),
                      (361,62,55,7), (364,61,55,7)], 4)
    rows = []
    for z, rx, ry, drop in sections:
        ring = []
        for j in range(96):
            a = TAU*j/96
            front = max(0., cos(a))
            neck = 1-smooth(220,258,z)
            h = z+neck*(13*front**4-drop*.76*sin(a)**2-19*max(0.,-cos(a)))
            h += 1.2*sin(2*a+.021*z)*smooth(290,364,z)
            crease = sin(.23*z+6*cos(a+.5))*exp(-((z-331+14*sin(a))/23)**2)
            ripple = 1.25*crease + .85*sin(5*a+.35*z)*smooth(297,349,z)
            f = 7*smooth(215,255,z)+(ry+ripple)*cos(a)
            f += max(0.,-cos(a))*((ry-54)*smooth(220,233,z))
            f += (2+4*sin(2.4*a)**2)*front*exp(-((z-265)/24)**2)
            shade_factor = .86+.12*front+.09*crease+.035*cos(a*42)
            shade_factor -= .24*front*exp(-((z-302+5*cos(6*a))/12)**2)
            tone = shade(srgb("4c374b"), shade_factor)
            ring.append(shirt.point(((rx+ripple)*sin(a),f,h),color=tone))
        rows.append(ring)

    def edging(i):
        if i in (0,1,2,49,50,51):
            return "Grosgrain"
        return "Hem" if i in (3,48) else "Mercerised"
    shirt.grid(rows, edging, caps=False)
    shirt.finish()


def bolero():
    coat = Surface("Cropped jacket", JACKET, trunk)
    rows, inside = [], []
    edges = {s:[] for s in side}
    for h,w,d,f,angle in curve([
        (182,46,44,-6,1.30),(184,52,49,-6,1.23),(192,66,55,-5,1.10),
        (201,81,63,-5,.93),(218,88,70,-3,.82),(238,89,80,1,.75),
        (260,88,89,6,.68),(278,87,89,7,.64),(299,81,78,6,.61),
        (321,74,68,6,.59),(335,72,65,6,.56),(337,72,65,6,.56),
        (340,71,64,6,.56),(345,71,64,6,.56),(346,70,63,6,.56)], 4):
        row, inner = [], []
        for j in range(81):
            a = angle+(TAU-2*angle)*j/80
            flap = exp(-((min(a,TAU-a)-angle)/.24)**2)
            lapel = flap*(1-smooth(213,260,h))
            fold = (1.2*sin(6*a+.06*h)+.95*cos(.24*h+6*a))*smooth(254,320,h)
            z = h+lapel*28+flap*4*smooth(290,340,h)+.8*cos(4*a+.02*h)
            x = (w+fold+lapel*2)*sin(a)
            y = f+(d+fold)*cos(a)+flap*(3+lapel*3)
            y += max(0.,-cos(a))*((d-64)*smooth(195,211,h))
            light = .92+.05*fold+.09*cos(a)-.11*lapel
            row.append(coat.point((x,y,z),color=shade(srgb("f6e5d7"), light)))
            inner.append(coat.point((x-2*sin(a), y-2*cos(a),z)))
            if j in (0,80):
                edges[1 if not j else -1].append((x,y,z))
        rows.append(row)
        inside.append(inner)
    coat.grid(rows,lambda i:"Binding" if i in (0,43,44,55) else
              "Satin" if i in (45,46) else "Cashmere",False,False)
    coat.grid(inside,"Rosewood",False,False)
    for k in (0,-1):
        coat.bridge(rows[k],inside[k], "Binding",False)
        coat.bridge([r[k] for r in rows],[r[k] for r in inside],"Binding",False)
    # Piping, seam and the two zipper tapes follow the cut of the opening.
    for sign, pts in edges.items():
        tube(coat, [(x,y,z,1.65) for x,y,z in pts], "Grosgrain",1,9)
        tube(coat, [(x+sign*3.1,y-.1,z,.8) for x,y,z in pts], "Moonstone",1,8)
        tube(coat, [(x+sign*6,y-2.2,z,.65) for x,y,z in pts], "Cord",1,7)
    x,y,z = edges[1][-4]
    tube(coat, [(x+4,y+2,z-3,2),(x+3,y+4,z+3,1.4),(x,y+6,z+12,2.4)],
         "Moonstone",3,9,.55)
    coat.finish()


def skirt():
    discard("Skirt lining")
    shell = bpy.data.objects["Box pleats"]
    mesh = shell.data
    # Leave the face UVs alone. The old skirt mask projected creases from a
    # different silhouette, so keep its pigment only as a light fabric wash.
    for point in mesh.attributes["Fabric coverage"].data:
        point.value *= .22
    mesh.materials.append(materials["Binding"])
    mesh.materials.append(materials["Satin"])
    for poly in mesh.polygons:
        if poly.index < 15*126:
            ring = poly.index // 126
            if ring == 11:
                poly.material_index = 3
            if ring >= 13:
                poly.material_index = 2
    # Same flare as the outside, open hem. Keep the yoke attached to the pelvis.
    def flare(x,y,z):
        return blend("Pelvis","Hem"+side[1 if x>0 else -1],smooth(392,519,z))

    slip = Surface("Skirt lining", OUTFIT, flare)
    rows = []
    for h,w,d in curve([(395,72,61),(423,86,71),(452,95,78),(480,103,84),
                        (503,105,87),(510,106,88),(512,106,88)], 3):
        row = []
        for j in range(84):
            a = j*TAU/84
            fold = 1.15*cos(14*a)*smooth(420,507,h)
            row.append(slip.point(((w+fold)*sin(a),(d+fold)*cos(a)+2,
                                  h-3*sin(a)**2)))
        rows.append(row)
    slip.grid(rows,lambda i:"Binding" if i>=15 else "Rosewood", caps=False)
    slip.finish()

    # Opaque under-shorts, a waist gusset and separate hem bands. The legs
    # follow the same skin weights as the corresponding section of the tights.
    shorts = Surface("Lined shorts", OUTFIT, "Pelvis")
    loft(shorts,[(394,0,3,68,60),(407,0,3,76,62),(430,0,1,86,65),
                 (449,0,0,89,66),(459,0,0,76,57),(467,0,0,44,40)], "Inseam",64,3)
    for s,b in side.items():
        rows = []
        for h,x,w,d in curve([(426,43,41,60),(448,45,46,66),(458,46,47,66),
                              (476,46,47,65.8),(478,46,47,65.8),
                              (481,46,47,65.5),(483,46,46.6,65.5)],3):
            ring = []
            for j in range(44):
                a = TAU*j/44
                weight = blend("Pelvis","Thigh"+b,smooth(410,500,h))
                ring.append(shorts.point((s*max(.15,x+w*sin(a)),d*cos(a),h),bone=weight))
            rows.append(ring)
        shorts.grid(rows,lambda i:"Hem" if i in (12,13) else "Grosgrain",caps=False)
    shorts.finish()
    # Chamfered belt keeper on the side of the waistband.
    band = Surface("Belt clasp",OUTFIT,"Pelvis")
    for start in (.64,.81):
        points = []
        for a,h in [(start,381),(start+.21,381),(start+.21,393),(start,393),(start,381)]:
            w = 70+(h-381)*.65
            points.append((w*sin(a), (w-6)*cos(a)+6,h,1.3))
        tube(band,points,"Moonstone",1,10)
    band.finish()


def finish_seams():
    for name in ("Knit sleeve.L","Knit sleeve.R","Bolero sleeve.L","Bolero sleeve.R",
                 "Fitted jersey","Box pleats","Skirt lining","Lined shorts"):
        mod = bpy.data.objects[name].modifiers.new("Folded seam","SOLIDIFY")
        mod.thickness = S*.65
        mod.offset = -1
        mod.use_rim = True


def make():
    skirt()
    jersey()
    bolero()
