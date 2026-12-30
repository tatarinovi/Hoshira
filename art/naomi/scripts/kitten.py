"""Съёмные ушки. Чаши и пряди подвязаны к двум независимым костям."""
from math import sin, cos, pi, hypot
import bpy
from studio import collection


# Посадка на объём внешних прядей. Общая для сеток и осей поворота.
def mount(side, point):
    x, y, z = point
    return side*(x+4), y-3, z+2


TIP = (98,-5,177)

# Горизонтальные сечения. Z, пределы X, передний и задний планы Y.
LEVELS = [
    (60, 52, 70,  1, 30),
    (69, 36, 81, -8, 37),
    (86, 26, 97, -17, 44),
    (106, 21, 105, -21, 50),
    (127, 22, 107, -23, 47),
    (143, 31, 106.5, -22, 38),
    (154, 47, 105, -20, 28),
    (164, 67, 104, -16, 16),
    (172, 85, 102, -12, 6),
    (176, 93, 100.5, -9, -1),
    (176.8, 96, 99.5, -7, -3),
]

# По окружности от внутреннего края через углубление к внешнему
# валику и обратно по выпуклой задней стенке.
SECTION = [
    (0, .17, '44284c'), (.04, .08, '513057'), (.14, .02, '613966'),
    (.24, .00, '663e69'), (.31, .01, '523057'), (.35, .04, '381e42'),
    (.36, .06, '220d2b'), (.37, .10, '33183d'), (.40, .19, '683559'),
    (.49, .32, '955578'), (.63, .43, 'b16a8d'), (.74, .47, 'af688d'),
    (.82, .47, '9c597e'), (.875, .46, '733d65'), (.903, .445, '321733'),
    (.926, .45, '532f56'), (.957, .47, '714572'), (.99, .52, '57325d'),
    (1., .59, '43254b'), (.97, .735, '4a2950'), (.89, .87, '523058'),
    (.77, .97, '5f3765'), (.65, 1., '643a68'), (.48, .95, '663a69'),
    (.3, .82, '5e3562'), (.13, .61, '57315a'), (.03, .38, '482850'),
]


def spline(rows, steps, closed=False):
    for i in range(len(rows) if closed else len(rows)-1):
        a, b, c, d = (rows[k % len(rows) if closed else min(max(k,0), len(rows)-1)]
                      for k in range(i-1,i+3))
        for j in range(steps):
            t = j / steps
            yield tuple(y + t*.5*(z-x + t*(2*x-5*y+4*z-w + t*(3*(y-z)+w-x)))
                        for x,y,z,w in zip(a,b,c,d))
    if not closed:
        yield rows[-1]


def shell():
    contour = list(spline([(x,y,*bytes.fromhex(rgb)) for x,y,rgb in SECTION], 2, True))
    for z, x0, x1, y0, y1 in spline(LEVELS, 4):
        tint = .76+.27*min(1, (z-60)/105)
        # У вершины цвет ободка переходит на внутреннюю сторону чаши.
        edge = min(1, max(0, (z-169)/3))
        yield [((x0+u*(x1-x0), y0+v*(y1-y0), z),
                tuple(c*tint*(1-edge)+e*edge for c,e in zip((r,g,b), (90,52,93))))
               for u,v,r,g,b in contour]


# Центры корней, контрольные точки изгиба, острые концы, ширина.
FAN = [
    ((49, -5, 128), (67, -19, 150), (87, -3, 155), 6.2),
    ((48, -4, 125), (70, -18, 146), (91, -1, 147), 7.0),
    ((48, -4, 122), (72, -21, 139), (94,  2, 138), 7.8),
    ((51, -3, 119), (74, -23, 133), (95,  5, 127), 8.5),
    ((53, -2, 116), (71, -19, 128), (94,  6, 119), 8.5),
    ((56,  0, 113), (76, -14, 121), (92,  6, 111), 7.5),
    ((61,  1, 111), (76, -11, 116), (88,  7, 104), 6.0),
]


def tuft(root, arc, end, size):
    for i in range(1,21):
        t = i / 21
        u = 1-t
        x,y,z = (u*u*a+2*t*u*b+t*t*c for a,b,c in zip(root,arc,end))
        dx, dz = (u*(arc[k]-root[k])+t*(end[k]-arc[k]) for k in (0,2))
        width = size * sin(pi*t)**.95
        shade = .57+.43*sin(t*2.1)
        ring = []
        for j in range(16):
            a = pi*j/8
            h = width*sin(a)/hypot(dx,dz)
            p = (x-h*dz,y+.78*width*cos(a),z+h*dx)
            rgb = ((242+8*sin(a))*shade, (181+14*sin(a))*shade, (220+9*sin(a))*shade)
            ring.append((p,rgb))
        yield ring


def body(mesh, name, side, rings, start, end):
    """Замкнутая поверхность с разрезом UV вдоль первой образующей."""
    rings = list(rings)
    m, n = len(rings), len(rings[0])
    verts, colors = map(list, zip(*(item for row in rings for item in row)))
    verts.extend((start,end))
    colors.extend((colors[0],colors[-1]))
    faces, uv = [], []

    def face(indices, coords):
        faces.append(indices[::side])
        uv.extend(coords[::side])

    for j in range(n):
        k = (j+1)%n
        u, v = j/n, (j+1)/n
        face((m*n,k,j), (((u+v)/2,0), (v,1/(m+1)), (u,1/(m+1))))
        for i in range(m-1):
            a,b = i*n+j,i*n+k
            s,t = (i+1)/(m+1), (i+2)/(m+1)
            face((a,b,b+n,a+n), ((u,s), (v,s), (v,t), (u,t)))
        face((m*n+1,(m-1)*n+j,(m-1)*n+k),
             (((u+v)/2,1), (u,m/(m+1)), (v,m/(m+1))))
    return mesh(name,[mount(side,p) for p in verts],faces,colors,uv,'Cat')


def build(mesh, surface):
    sides = [(1,'L'),(-1,'R')]
    rig = bpy.data.objects.new('Cat', bpy.data.armatures.new('Cat'))
    collection('04 Cat ears').objects.link(rig)
    rig.show_in_front = True
    previous = bpy.context.view_layer.objects.active
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for side, suffix in sides:
        bone = rig.data.edit_bones.new('Cat.' + suffix)
        bone.head = tuple(c*.001 for c in mount(side, (72,10,116)))
        bone.tail = tuple(c*.001 for c in mount(side, TIP))
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.context.view_layer.objects.active = previous
    for side, suffix in sides:
        ear = body(mesh,'Cat.Shell.'+suffix,side,shell(), (61,15,57), TIP)
        ear['ink'] = .8
        objects = [ear]
        for i, (root,arc,end,width) in enumerate(FAN):
            objects.append(body(mesh,f'Cat.Tuft.{i+1:02}.{suffix}',side,
                                tuft(root,arc,end,width),root,end))
        for obj in objects:
            group = obj.vertex_groups.new(name='Cat.'+suffix)
            group.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
            obj.parent = rig
            obj.modifiers.new('Armature','ARMATURE').object = rig
