"""Build the editable Roblox model and its isolated Studio inspection place."""

import argparse
import copy
import math
from pathlib import Path
import random
import xml.etree.ElementTree as ET


class Vec(tuple):
    def __new__(cls, x=0., y=0., z=0.):
        return super().__new__(cls, (x, y, z))

    def __add__(self, other):
        return Vec(*(a + b for a, b in zip(self, other)))

    def __sub__(self, other):
        return Vec(*(a - b for a, b in zip(self, other)))

    def __mul__(self, scale):
        return Vec(*(a * scale for a in self))

    def __truediv__(self, scale):
        return self*(1/scale)

    def dot(self, other):
        return sum(a * b for a, b in zip(self, other))

    def cross(self, other):
        x, y, z = self
        a, b, c = other
        return Vec(y*c-z*b, z*a-x*c, x*b-y*a)

    @property
    def length(self):
        return math.sqrt(self.dot(self))

    def unit(self):
        return self * (1/self.length)


V = Vec
O, X, Y, Z = V(), V(1), V(0, 1), V(0, 0, 1)
IDENTITY = X, Y, Z
SMOOTH, METAL, NEON = 272, 1088, 288
PALE, SHADE, CRACK = (126, 123, 154), (104, 97, 131), (13, 9, 19)
VOID, BLACK, CLOTH, EDGE = (1, 0, 1), (5, 3, 7), (26, 22, 39), (49, 47, 69)
HAIR, SILVER_HAIR, SHADOW_HAIR = (177, 179, 208), (219, 220, 244), (108, 111, 156)
STEEL, RIM, IRON = (109,119,153), (188,202,237), (67,72,98)
ICE, ICE_EDGE, ICE_DARK = (169,191,223), (218,240,255), (82,111,158)
randomizer = random.Random(195)


def num(value):
    return format(value, ".7g") if isinstance(value, float) else str(value)


def xml(parent, tag, value=None, **attributes):
    child = ET.SubElement(parent, tag, attributes)
    if value is not None:
        child.text = num(value)
    return child


def root():
    return ET.Element("roblox", version="4")


def item(parent, kind, name):
    item.count += 1
    obj = xml(parent, "Item", **{"class": kind, "referent": f"RBX{item.count}"})
    xml(xml(obj, "Properties"), "string", name, name="Name")
    return obj


item.count = 0


def prop(obj, kind, name, value):
    xml(obj[0], kind, value, name=name)


def ref(obj, name, target):
    prop(obj, "Ref", name, target.attrib["referent"])


def boolean(obj, name, value):
    prop(obj, "bool", name, str(value).lower())


def coords(obj, kind, name, axes, values):
    node = xml(obj[0], kind, name=name)
    for key, value in zip(axes, values):
        xml(node, key, value)


def vector(obj, name, size):
    coords(obj, "Vector3", name, ("X", "Y", "Z"), size)


def frame(obj, name, pos, basis=IDENTITY):
    coords(obj, "CoordinateFrame", name,
           ("X", "Y", "Z", *(f"R{r}{c}" for r in range(3) for c in range(3))),
           (*pos, *(basis[c][r] for r in range(3) for c in range(3))))


def color3(obj, name, color):
    coords(obj, "Color3", name, ("R","G","B"), (c/255 for c in color))


def turn(degrees):
    cos, sin = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    return V(cos,sin), V(-sin,cos), Z


def toward(target, camera):
    back = (camera-target).unit()
    right = Y.cross(back).unit()
    return right, back.cross(right), back


def tint(color, offset):
    return tuple(max(0, min(c+offset, 255)) for c in color)


def mix(a, b, t):
    return a*(1-t) + b*t


class Builder:
    def __init__(self):
        self.transforms = {}

    def part(self, parent, name, at, size, color, *, basis=IDENTITY, kind="Part",
             shape=1, material=SMOOTH, support=None, fixed=False, invisible=False,
             selectable=False, collide=False):
        obj = item(parent, kind, name)
        self.transforms[obj] = at, basis
        frame(obj, "CFrame", at, basis)
        vector(obj, "size", size)
        prop(obj, "Color3uint8", "Color3uint8", 0xff000000 + sum(
            c << shift for c, shift in zip(color, (16, 8, 0))
        ))
        prop(obj, "token", "Material", material)
        if kind == "Part":
            prop(obj, "token", "shape", shape)
        for surface in ("TopSurface", "BottomSurface"):
            prop(obj, "token", surface, 0)
        for key, value in {
            "Anchored": fixed, "CanCollide": collide, "CanTouch": False,
            "CanQuery": selectable or collide, "Massless": support is not None
        }.items():
            boolean(obj, key, value)
        if invisible:
            prop(obj, "float", "Transparency", 1)
        if support is not None:
            # Store the rest pose explicitly. Studio's binary loader does not infer
            # the rest offsets of a hand-authored WeldConstraint.
            joint = item(obj, "Weld", "Union")
            ref(joint, "Part0", support)
            ref(joint, "Part1", obj)
            self.local_frame(joint, "C0", support, at, basis)
            frame(joint, "C1", O)
        return obj

    def local_frame(self, obj, name, part, at, axes=IDENTITY):
        position, basis = self.transforms[part]
        frame(obj, name, V(*(axis.dot(at - position) for axis in basis)),
              tuple(V(*(axis.dot(column) for axis in basis)) for column in axes))

    def motor(self, name, parent, child, pivot):
        motor = item(parent, "Motor6D", name)
        for part, endpoint, offset in ((parent,"Part0","C0"),(child,"Part1","C1")):
            ref(motor, endpoint, part)
            self.local_frame(motor, offset, part, pivot)
        return motor

    def segment(self, folder, name, a, b, width, depth, color, support, material=SMOOTH):
        diff = b-a
        if diff.length < .008:
            return
        u = diff.unit()
        reference = Z if abs(u.dot(Z)) < .92 else X
        side = u.cross(reference).unit()
        self.part(folder, name, mix(a,b,.5), V(width,diff.length,depth), color,
                  basis=(side,u,side.cross(u)), support=support, material=material)

    def triangle(self, folder, name, a, b, c, color, support, depth=.035,
                 material=SMOOTH):
        # Drop a perpendicular to the longest edge. Each half is a WedgePart.
        a,b,c = max(((a,b,c),(b,c,a),(c,a,b)), key=lambda p: (p[1]-p[0]).length)
        edge = (b-a).unit()
        foot = a + edge*((c-a).dot(edge))
        height = (c-foot).length
        if height < .009:
            return
        up = (c-foot).unit()
        for outer in (a,b):
            width = (foot-outer).length
            if width < .008:
                continue
            back = (foot-outer).unit()
            self.part(folder, name, mix(outer,c,.5), V(depth,height,width), color,
                      basis=(up.cross(back),up,back), kind="WedgePart",
                      support=support, material=material)

    def quad(self, folder, name, a,b,c,d, color, support, depth=.035, material=SMOOTH):
        self.triangle(folder,name,a,b,c,color,support,depth,material)
        self.triangle(folder,name,a,c,d,color,support,depth,material)

    def disk(self, folder, name, center, radius, depth, color, support, material=SMOOTH):
        return self.part(folder,name,center,V(depth,radius*2,radius*2),color,
                         basis=(Z,Y,X*-1),shape=2,support=support,material=material)

    def local(self, part, point):
        at, basis = self.transforms[part]
        return at + sum_vectors(direction*distance for direction, distance in zip(basis,point))


def sum_vectors(values):
    total = O
    for value in values:
        total += value
    return total


def mirrored(side, point):
    return V(side*point[0], *point[1:])


def figure(builder, scene, stage):
    model = item(scene,"Model","BossReloj_Estudio")
    root_part = builder.part(model,"HumanoidRootPart",V(0,9),V(2,2,1),BLACK,
                             fixed=True,invisible=True)
    ref(model,"PrimaryPart",root_part)
    ac = item(model,"AnimationController","AnimationController")
    item(ac,"Animator","Animator")
    parts, folders = {}, {}
    for name in ("Rostro","Cuernos","Melena","Pecho","Manto","Alas","Relojeria"):
        folders[name] = item(model,"Folder",name)

    def body(name, at, size, color, parent, pivot, angle=0, hidden=False):
        new = builder.part(model,name,at,size,(103,108,123) if stage==0 else color,
                           basis=turn(angle),invisible=hidden,selectable=True)
        builder.motor(name+"Joint", parent, new, pivot)
        parts[name] = new
        return new

    torso = body("Torso",V(0,11.90),V(3.42,3.22,1.72),BLACK,root_part,V(0,10.7))
    body("Cintura",V(0,9.66),V(2.46,1.5,1.4),BLACK,torso,V(0,10.18))
    body("Cuello",V(0,13.74),V(1.02,.93,.92),SHADE,torso,V(0,13.45))
    head = body("Head",V(0,14.98,-.12),V(1.26,1.62,1.22),PALE,torso,V(0,14.18))
    for side,suffix in ((1,"L"),(-1,"R")):
        m = lambda point: mirrored(side,point)
        a = body("UpperArm"+suffix,m((2.38,12.05,0)),V(1.68,2.48,1.66),CRACK,torso,
                 m((1.68,13.02,0)),11*side)
        b = body("Forearm"+suffix,m((2.98,9.72,-.18)),V(2.04,2.46,1.90),CRACK,a,
                 m((2.66,10.84,-.1)),14*side)
        body("Fist"+suffix,m((3.19,8.32,-.28)),V(1.94,.65,1.8),CRACK,b,
             m((3.19,8.65,-.23)),14*side)
        leg = body("Leg"+suffix,m((1.04,4.85,0)),V(1.65,8.4,1.44),BLACK,torso,m((1.02,9,0)))
        body("Foot"+suffix,m((1.32,.47,-.3)),V(2.42,.94,2.1),PALE,leg,m((1.32,.89,-.08)))
        body("WingRoot"+suffix,m((1.48,12.54,2.65)),V(.3,.3,.3),BLACK,torso,
             m((1.48,12.54,2.65)),hidden=True)
        body("HairLateral"+suffix,m((.48,15.55,.2)),V(.2,.2,.2),HAIR,head,
             m((.48,15.55,.2)),hidden=True)
    body("HairBack",V(0,15.46,.51),V(.2,.2,.2),HAIR,head,V(0,15.46,.51),hidden=True)
    body("Halo",V(0,14.87,2.20),V(.3,.3,.3),STEEL,torso,V(0,14.87,2.20),hidden=True)
    build_silhouette(builder, model, parts, folders, stage)
    if stage >= 1:
        build_character_details(builder, model, parts, folders)
    if stage >= 2:
        build_clocks(builder, model, parts, folders)
    return model


def build_silhouette(b, model, p, f, stage):
    wing_color = (63,67,86) if stage==0 else (12,9,17)
    for side,suffix in ((1,"L"),(-1,"R")):
        m = lambda point: mirrored(side,point)
        wing = p["WingRoot"+suffix]
        ends = [
            (1.48,12.54,2.65),(3.22,13.65,3.05),(5.68,16.78,3.82),
            (6.36,17.10,4.04),(6.15,16.84,4.02),(7.42,17.24,4.10),
            (9.20 if side==1 else 8.94,17.44,4.36),
            (8.24,16.95,4.18),(7.71,15.50,4.18),(7.63,14.12,4.12),
            (7.27,15.00,4.25),(6.69,13.54,4.19),(6.83,12.61,4.61),
            (7.28,11.40,4.46),(8.95 if side==1 else 8.45,9.00,4.22),
            (7.82,9.58,4.36),(7.21,10.63,4.27),(6.61,10.31,4.17),
            (6.12,10.65,4.07),(5.45,9.83,3.97),(4.40,10.10,3.40),(3.23,10.96,3.04)
        ]
        # Piecewise fans follow the ribs so the inner boundary keeps its cutouts.
        centers = [(5.0,13.4,4.1),(6.75,15.55,4.5),(7.54,16.55,4.44),
                   (6.43,12.28,4.38),(5.64,11.66,4.2)]
        map_center = [0,0,1,1,2,2,2,2,1,1,1,3,3,3,3,3,4,4,4,4,0,0]
        for i, idx in enumerate(map_center):
            a,c = m(ends[i]),m(ends[(i+1)%len(ends)])
            d = m(centers[idx])
            paint = tint(wing_color, (0,3,13,5,20,7,0)[i%7])
            b.triangle(f["Alas"],"Membrana_"+suffix,a,c,d,paint,wing,.10)
            if stage>0 and i%3!=2:
                # Keep the accents in the parent triangle on both sides of the membrane.
                patch = [mix(mix(a,c,t),d,u) for t,u in
                         ((.07,.12),(.30,.17),(.76,.64),(.45,.52),(.28,.55),(.15,.31))]
                for side_z in (-1,1):
                    offset=Z*.072*side_z
                    for j in range(1,len(patch)-1):
                        b.triangle(f["Alas"],"Desgarro_"+suffix,patch[0]+offset,
                                   patch[j]+offset,patch[j+1]+offset,
                                   (36,33,51) if i%4==0 else (25,22,37),wing,.026)
            next_idx = map_center[(i+1)%len(ends)]
            if next_idx != idx:
                b.triangle(f["Alas"],"Pliegue_"+suffix,c,m(centers[idx]),m(centers[next_idx]),
                           tint(wing_color,10),wing,.09)
        # Join the central fans along the span.
        for i,j,k in ((0,1,3),(1,2,3),(0,3,4)):
            b.triangle(f["Alas"],"Union_"+suffix,*(m(centers[n]) for n in (i,j,k)),
                       tint(wing_color,6),wing,.09)
        for j in range(6):
            a,c = m(ends[j]),m(ends[j+1])
            d = mix(m(centers[map_center[j]]),mix(a,c,.58),.65)
            b.triangle(f["Alas"],"Arista_"+suffix,a,c,d-Z*.045,EDGE if stage else wing_color,wing,.06)
        lower = [(3.1,10.5,3.06),(6,8.75,3.70),(8.2,6.9,4.2),(7.4,7.08,4.30),
                 (7.62,4.24,4.55),(7.4,2.3,4.57),(6.9,4.48,4.35),(6.52,5.01,4.09),
                 (5.68,4.32,3.83),(5.75,6.68,3.82),(4.77,5.83,3.3),(4.11,7.97,3.32)]
        middle = m((6.11,7.50,4.16))
        for i,a in enumerate(lower):
            c=m(lower[(i+1)%len(lower)])
            b.triangle(f["Alas"],"Caida_"+suffix,m(a),c,
                       middle,tint(wing_color,(15,5,23,9,0)[i%5]),wing,.09)
            if stage>0 and i%3!=2:
                for side_z in (-1,1):
                    z=Z*.067*side_z
                    b.triangle(f["Alas"],"Veta_"+suffix,mix(m(a),middle,.16)+z,
                               mix(m(a),c,.44)+z,mix(middle,c,.20)+z,EDGE,wing,.031)

    for i in range(26):
        angle = 2*math.pi*i/26
        front = math.sin(angle)
        side = math.cos(angle)
        # Broad pleats fall in individual ribs, with two gaps over the stone toes.
        toe_gap = front < -.69 and .14 < abs(side) < .58
        tip_y = (0.045,.38,.09,.81,.045,.18)[i%6]
        if toe_gap:
            tip_y += 1.02
        width = .34 + .065*(i%3)
        skirt = p["Cintura"]
        palette = (BLACK,CLOTH,tint(BLACK,9),tint(CLOTH,8))
        if stage==0:
            palette = ((63,67,86),(72,76,96),(68,72,89),(79,81,101))
        a = V(side*1.28,11.27,front*.89)
        c = V(side*1.43,9.49,front*1.32)
        d = V(side*2.66,6.13+(i%4-1.5)*.36,front*(1.66 if front<0 else 2.87))
        e = V(side*4.59,3.0+(i%5-2)*.38,front*(2.15 if front<0 else 3.69))
        end = V(side*(7.77 if not toe_gap else 4.6),tip_y,front*(2.66 if front<0 else 4.5))
        levels = (a,c,d,e,end)
        for k in range(4):
            a,c = levels[k:k+2]
            next_width = (.69,.88,1.03,.36 if not toe_gap and i%3 else .0)[k]
            spread = V(-front*width,0,side*width*.45)
            wide = V(-front*next_width,0,side*next_width*.50)
            ridge = V(side*.06,0,front*.20)
            color = palette[(i+k//3)%len(palette)]
            b.quad(f["Manto"],"Panel_%02d"%i,a-spread,c-wide,c+ridge,a+ridge,
                   color,skirt,.105)
            b.quad(f["Manto"],"Pliegue_%02d"%i,a+ridge,c+ridge,c+wide,a+spread,
                   tint(color,10),skirt,.10)
            width = next_width
        if i%2==0:
            tail = mix(e,end,.62)-V(-front*.37,0,side*.17)+V(0,.21,0)
            b.triangle(f["Manto"],"JironBajo",e,tail,mix(end,V(end[0],.045,end[2]),.8),
                       palette[i%4],skirt,.10)


def trail(builder, folder, parent, path, color=CRACK, width=.051, normal=Z):
    """Draw branching fractures as flat, tapered strips on a surface."""
    for i, (a,c) in enumerate(zip(path,path[1:])):
        dist = (c-a).length
        if dist < .014:
            continue
        tangent = (c-a).unit()
        ortho = normal.cross(tangent).unit()
        w0 = width*(1-.73*i/(len(path)-1))
        w1 = width*(1-.73*(i+1)/(len(path)-1))
        builder.quad(folder,"Fisura",a-ortho*w0/2,a+ortho*w0/2,
                     c+ortho*w1/2,c-ortho*w1/2,color,parent,.012)


def smooth_path(points, values, steps=2):
    """Interpolate the center of each sculpted ribbon."""
    pairs = []
    for i,(b,c) in enumerate(zip(points,points[1:])):
        a = points[max(i-1,0)]
        d = points[min(i+2,len(points)-1)]
        for j in range(steps):
            t = j/steps
            curve = (b*2+(c-a)*t+(a*2-b*5+c*4-d)*t*t+
                     (b*3-a-c*3+d)*t*t*t)*.5
            pairs.append((curve,values[i]*(1-t)+values[i+1]*t))
    pairs.append((points[-1],values[-1]))
    return pairs


def lock(b, folder, parent, name, points, widths, color, steps=2):
    samples = smooth_path(points,widths,steps)
    sections = []
    for i,(center,width) in enumerate(samples):
        along = samples[min(i+1,len(samples)-1)][0]-samples[max(0,i-1)][0]
        right = V(-along[1],along[0]).unit()
        sections.append((center-right*width*.5,center-right*width*.20-Z*width*.12,
                         center+right*width*.14-Z*width*.31,
                         center+right*width*.5,center+Z*width*.21))
    colors = (tint(color,9),tint(color,17),tint(color,-13),tint(color,-17),tint(color,-5))
    strand = item(folder,"Folder",name)
    for a,c in zip(sections,sections[1:]):
        for j in range(5):
            k = (j+1)%5
            b.quad(strand,"Faceta",a[j],c[j],c[k],a[k],colors[j],parent,.022)


def horn(b, folder, head, side):
    coords = [(.47,15.45,-.06,.58),(.91,15.72,-.10,.61),(1.20,16.09,-.06,.52),
              (1.24,16.46,.04,.40),(1.06,16.81,.12,.26),(.89,17.13,.14,.15),
              (.99,17.50,.08,.021)]
    points = [V(side*x,y,z-.08) for x,y,z,_ in coords]
    path = smooth_path(points,[w for *_,w in coords],2)
    section = item(folder,"Folder","Cuerno_L" if side==1 else "Cuerno_R")
    rings = []
    for i,(p,width) in enumerate(path):
        along=path[min(i+1,len(path)-1)][0]-path[max(i-1,0)][0]
        cross = Z.cross(along).unit()
        deep = along.unit().cross(cross)
        rings.append([p+cross*(math.cos(j*math.tau/7)*width*.54)
                      +deep*(math.sin(j*math.tau/7)*width*.60) for j in range(7)])
    for segment,(a,c) in enumerate(zip(rings,rings[1:])):
        for i in range(7):
            j=(i+1)%7
            shaded = tint((21,20,30), (2,9,13,-10,-6,-3,5)[i]+(segment%3-1)*4)
            left,right = mix(a[i],c[i],.88),mix(a[j],c[j],.88)
            b.quad(section,"Placa",a[i],left,right,a[j],shaded,head,.045)
            b.quad(section,"Estria",left,c[i],c[j],right,tint(shaded,-13),head,.039)


def build_character_details(b, model, parts, f):
    head, chest, neck = (parts[name] for name in ("Head","Torso","Cuello"))
    # The actual front geometry is slightly chamfered around the square jaw.
    face = lambda x,y,z=-.626: b.local(head,V(x,y,z))
    chin = item(f["Rostro"],"Folder","Mandibula")
    a,c,d,e = [face(x,y,z) for x,y,z in [
        (-.625,-.79,-.616),(.625,-.79,-.616),(.58,-.70,-.657),(-.58,-.70,-.657)
    ]]
    b.quad(chin,"Sombra",a,c,d,e,(28,23,39),head,.021)
    for side,suffix in ((1,"L"),(-1,"R")):
        m = lambda point: mirrored(side,point)
        socket = [face(side*x,y,z) for x,y,z in [
            (.055,.075,-.65),(.22,.158,-.653),(.60,.204,-.652),
            (.554,.026,-.663),(.286,-.048,-.67),(.113,-.017,-.668)
        ]]
        for i in range(1,len(socket)-1):
            b.triangle(f["Rostro"],"Cuenca"+suffix,socket[0],socket[i],socket[i+1],
                       (10,7,13),head,.028)
        b.quad(f["Rostro"],"Iris"+suffix,face(side*.14,.033,-.684),
               face(side*.533,.086,-.687),face(side*.444,.036,-.687),
               face(side*.244,-.004,-.687),(56,14,38),head,.012)
        b.triangle(f["Rostro"],"Parpado"+suffix,face(side*.06,.077,-.665),
                   face(side*.61,.202,-.672),face(side*.31,.14,-.72),(25,19,33),head,.025)
        for x,y,length,bend in ((.27,-.034,.56,1),(.44,.018,.29,1),(.144,-.018,.21,-1),
                                 (.56,.26,.30,-1)):
            trail(b,f["Rostro"],head,[face(side*x,y,-.648),
                face(side*(x+bend*.042),y-length*.32,-.646),
                face(side*(x+bend*.019),y-length*.56,-.646),
                face(side*(x+bend*.068),y-length,-.646)],width=.028)
        b.triangle(f["Rostro"],"PlanoNariz"+suffix,face(0,.11,-.641),
                   face(side*.105,-.193,-.658),face(0,-.15,-.747),tint(PALE, 7 if side==1 else -19),
                   head,.018)
        horn(b,f["Cuernos"],head,side)
        for label,hx,hy,hz in (("UpperArm",.84,1.24,.83),("Forearm",1.02,1.23,.95),
                               ("Fist",.97,.325,.90),("Foot",1.21,.47,1.05)):
            part=parts[label+suffix]
            at, axes=b.transforms[part]
            plate_color = tint(PALE, 3 if side==1 else -3)
            plate_h = hy-(.15 if label!="Foot" else .08)
            plate_w = hx-(.12 if label!="Foot" else .045)
            surface_z = hz+.047
            b.part(f["Pecho"],label+"_Piedra",b.local(part,V(0,0,-hz+.014)),
                   V(plate_w*2,plate_h*2,.104),plate_color,basis=axes,support=part)
            for off in (-1,1):
                b.part(f["Pecho"],label+"_Bisagra",b.local(part,V(off*(hx-.035),0,0)),
                       V(.13,hy*1.87,hz*2.00),tint(CRACK,8),basis=axes,support=part)
                b.part(f["Pecho"],label+"_Borde",b.local(part,V(0,off*(hy-.056),-.018)),
                       V(hx*2.032,.12,hz*2.04),tint(CRACK,3),basis=axes,support=part)
            def plane(x,y):
                return b.local(part,V(x,y,-surface_z-.010))
            if label in ("Fist","Foot"):
                path=[plane(-plate_w*.93,-plate_h*.1),plane(-plate_w*.38,plate_h*.17),
                      plane(plate_w*.39,-plate_h*.24),plane(plate_w*.98,-plate_h*.09)]
                trail(b,f["Pecho"],part,path,width=.047)
                if label=="Fist":
                    trail(b,f["Pecho"],part,[v+axes[1]*.12 for v in path],width=.034)
            else:
                for i in range(5):
                    x=(i-2)*plate_w*.38
                    bend=randomizer.uniform(.08,.19)*(-1 if i%2 else 1)
                    path=[plane(x,plate_h*.97),plane(x+bend,plate_h*.43),
                          plane(x+bend*.43,-plate_h*.04),plane(x-bend*.75,-plate_h*.48),
                          plane(x-bend*1.15,-plate_h*.94)]
                    trail(b,f["Pecho"],part,path,width=.044+(.015 if i==2 else 0))
                    trail(b,f["Pecho"],part,[path[2],plane(x-.13,-plate_h*.25),
                                            plane(x-.19,-plate_h*.42)],width=.031)
                    if i%2==0:
                        b.triangle(f["Pecho"],"Veta",path[0]+Z*.014,path[2]+Z*.013,
                                   plane(x-.26,plate_h*.63)+Z*.022,tint(plate_color,-14),
                                   part,.021)
            for sign in (-1,1):
                side_face = lambda y,z: b.local(part,V(sign*(hx+.008),y,z))
                trail(b,f["Pecho"],part,[side_face(hy*.89,-hz*.64),side_face(hy*.27,-hz*.42),
                    side_face(-hy*.19,-hz*.54),side_face(-hy*.84,hz*.13)],
                    width=.04,normal=axes[0])

    trail(b,f["Rostro"],head,[face(-.24,-.355,-.652),face(-.11,-.307,-.652),
        face(.065,-.302,-.652),face(.227,-.339,-.652)],width=.026)

    for i in range(8):
        x=(i-3.5)*.122
        path=[V(x,14.183,-.473),V(x*.84+.026,13.92,-.481),
              V(x*1.04-.032,13.66,-.48),V(x*1.22+.046,13.32,-.48)]
        trail(b,f["Pecho"],neck,path,width=.047)

    core = V(-.19,12.60,-1.035)
    b.disk(f["Pecho"],"Vacio",core,.379,.12,VOID,chest)
    shoulders = [V(-1.67,13.19,-.86),V(-.87,13.51,-.85),V(0,13.58,-.89),
                 V(.88,13.48,-.89),V(1.68,13.16,-.86)]
    for i,(a,c) in enumerate(zip(shoulders,shoulders[1:])):
        d=V(c[0],12.06,-.91)
        e=V(a[0],12.06,-.91)
        crest=mix(a,c,.5)+V(0,-.48,-.145)
        for j,(p,q) in enumerate(((a,c),(c,d),(d,e),(e,a))):
            b.triangle(f["Pecho"],"PlacaClavicular",p,q,crest,tint(PALE,(11,-4,-20,-12)[j]),chest,.103)
        for shift in (-.20,.20):
            trail(b,f["Pecho"],chest,[mix(a,c,.42)+V(shift,-.030,-.07),
                crest+V(shift*.86,.10,-.06),mix(crest,core,.56)+V(shift,.01,-.075)],
                  width=.037)
    for i in range(23):
        a=math.tau*i/23
        c=math.tau*(i+1)/23
        polar = lambda angle,r,z: core+V(r*math.cos(angle),r*math.sin(angle),z)
        outer=lambda angle,z: polar(angle, min(1.98/max(abs(math.cos(angle)),.03),
                ( .98 if math.sin(angle)>=0 else 2.70+randomizer.random()*.48) /
                max(abs(math.sin(angle)),.03)),z)
        inside1=polar(a,.38+randomizer.random()*.11,-.044)
        inside2=polar(c,.38+randomizer.random()*.10,-.044)
        mid1,mid2=polar(a,.69,.010),polar(c,.71,.013)
        tip = outer((a+c)/2,.163 if math.sin(a)>0 else -.20)
        center=polar((a+c)/2,1.08,-.062)
        after = mix(center,tip,.35) + V(-math.sin((a+c)/2),math.cos((a+c)/2),0)*.18
        before = mix(center,tip,.32) - V(-math.sin((a+c)/2),math.cos((a+c)/2),0)*.20
        plate = tint(PALE, (0,-13,4,-19,10,-4)[i%6])
        b.quad(f["Pecho"],"PlacaRadial",inside1,mid1,mid2,inside2,plate,chest,.085)
        b.quad(f["Pecho"],"Costilla",mid1,before,tip,center,tint(plate,6),chest,.092)
        b.quad(f["Pecho"],"Costilla",center,tip,after,mid2,tint(plate,-8),chest,.085)
        end=mix(center,tip,.8)
        trail(b,f["Pecho"],chest,[polar(a,.41,-.125),mix(mid1,mid2,.34)-Z*.079,
              center+V(.026,.026,-.068),end-Z*.070],width=.047)

    for side,suffix in ((1,"L"),(-1,"R")):
        m = lambda point: mirrored(side,point)
        lock(b,f["Melena"],head,"Raya_"+suffix,[m(q) for q in
            [(0,16,-.39),(.34,15.83,-.68),(.57,15.26,-.753),(.69,14.40,-.71),
             (1.14,13.52,-.56),(1.59,13.28,-.52)]],[.16,.45,.42,.38,.31,.016],HAIR)
        lock(b,f["Melena"],head,"Flequillo_"+suffix,[m(q) for q in
            [(.06,15.99,-.18),(.41,15.69,-.40),(.64,15.12,-.57),(.88,14.12,-.51),
             (1.40,13.55,-.48),(1.96,13.32,-.39)]],[.25,.42,.39,.49,.48,.020],
            tint(HAIR,-18))
        for i in range(6):
            paths=(
                [(.45,15.70,.02),(1.46,14.02,.04),(3.08,13.57,-.20),(4.66,12.97,.09),
                 (5.19,12.12,.38),(4.92,11.46,.58),(4.52,11.24,.35)],
                [(.59,15.44,.19),(1.73,13.49,.71),(4.01,12.23,.58),(5.60,11.19,.66),
                 (6.11,10.03,.52),(5.50,9.63,.40)],
                [(.78,15.20,.33),(2.35,13.06,.90),(3.92,11.84,1.08),(5.83,10.31,1.09),
                 (6.89,8.27,.83),(6.68,7.62,.45),(6.16,7.55,.35)],
                [(.71,15.25,.55),(2.39,12.96,1.00),(4.56,11.19,1.08),(5.17,9.20,1.09),
                 (5.85,7.12,.95),(5.56,6.34,.54),(5.14,6.37,.39)],
                [(.63,15.08,.68),(2.41,12.42,1.69),(3.98,10.62,1.51),(4.78,9.16,1.61),
                 (4.44,6.94,1.62),(4.13,5.73,1.41),(4.53,5.12,1.64)],
                [(.62,15.27,.75),(1.79,13.21,1.41),(2.74,11.31,1.58),(3.68,9.40,1.62),
                 (4.18,7.22,1.87),(3.61,5.29,1.91),(3.92,4.45,1.84)]
            )
            path=paths[i]
            widths=[.26]+[ (.40,.61,.69,.57,.86,1.1)[i]*(.76+.24*math.sin(math.pi*j/(len(path)-1)))
                         for j in range(1,len(path)-1)]+[.013]
            shift = (0 if side==1 else .27*(i%3-1))
            color=tint(HAIR,(4,-10,6,-12,-22,-28)[i])
            lock(b,f["Melena"],parts["HairLateral"+suffix],"MechonLateral_%s_%d"%(suffix,i),
                 [m((x+shift*j/(len(path)-1),y,z)) for j,(x,y,z) in enumerate(path)],widths,color)

    for i in range(-6,7):
        n=abs(i)
        side=1 if i>=0 else -1
        m=lambda point: mirrored(side,point)
        end_y = (3.08,3.50,4.02,4.72,5.14,5.92,6.61)[n]
        end_x= n*.70
        wave = (.02,-.13,.16,-.06,.19,-.23,.13)[n]
        path=[(.024*n,15.91-n*.032,.14+.089*n),(.110*n,15.1,1.10),
              (.22*n,13.21,2.78+n*.03),(.39*n+wave,11.13,3.46+n*.054),
              (.51*n-wave,8.8,3.75+n*.025),(.66*n+wave,end_y+2.2,3.85-n*.02),
              (end_x+.28,end_y+.58,3.65-n*.039),(end_x,end_y,3.75-n*.047)]
        color = tint(HAIR,(7,-14,3,-12,9,-24,3)[n])
        lock(b,f["Melena"],parts["HairBack"],"MechonTrasero_%02d"%(i+6),
            [m(q) for q in path],[.18,.37,.72,.94,1.12,.87,.44,.016],color)


def clock_point(center, radius, angle, depth=0):
    return center+V(math.sin(angle)*radius,math.cos(angle)*radius,depth)


def ring(b, folder, parent, center, radius, width, depth, color, segments=36, rims=True):
    tangent_length = 2*radius*math.tan(math.pi/segments)+.008
    for i in range(segments):
        angle=math.tau*i/segments
        basis=turn(-math.degrees(angle))
        b.part(folder,"Aro",clock_point(center,radius,angle),V(tangent_length,width,depth),
               tint(color,(3,-3,6,0)[i%4]),basis=basis,support=parent)
        if rims:
            for delta,paint in ((width*.38,RIM),(-width*.39,tint(color,24))):
                length=2*(radius+delta)*math.tan(math.pi/segments)+.009
                b.part(folder,"Canto",clock_point(center,radius+delta,angle,-depth*.48),
                       V(length,.024,.038),paint,basis=basis,support=parent)


def spike(b, folder, parent, a, c, width, color, material=SMOOTH):
    diff = (c-a).unit()
    right = V(-diff[1],diff[0])
    mid = mix(a,c,.42)
    left,right = mid+right*width/2,mid-right*width/2
    face = mid-Z*width*.29
    back = mid+Z*width*.20
    for p,q in ((left,a),(a,right),(right,c),(c,left)):
        b.triangle(folder,"Filo",p,q,face,color if p in (left,c) else tint(color,-31),
                   parent,.022,material)
        b.triangle(folder,"Dorso",p,q,back,tint(color,-19),parent,.022,material)


def gear(b, folder, parent, center, radius, spokes, teeth, color, sharp=False):
    band = radius*.143
    ring(b,folder,parent,center,radius,band,.14,color,24)
    hub_radius=radius*.19
    b.disk(folder,"Cubo",center,hub_radius,.18,tint(color,-41),parent)
    ring(b,folder,parent,center-Z*.105,hub_radius,band*.33,.075,tint(color,14),12,False)
    b.disk(folder,"Eje",center-Z*.158,hub_radius*.36,.16,IRON,parent)
    for i in range(spokes):
        a=math.tau*i/spokes
        b.segment(folder,"Radio",clock_point(center,hub_radius,a),clock_point(center,radius,a),
                  radius*.086,.12,tint(color,-6),parent)
        b.segment(folder,"AristaDelRadio",clock_point(center,hub_radius*1.35,a,-.072),
                  clock_point(center,radius*.90,a,-.072),.025,.028,tint(color,32),parent)
    for i in range(teeth):
        a=math.tau*i/teeth
        if sharp:
            spike(b,folder,parent,clock_point(center,radius-band*.2,a),
                  clock_point(center,radius*1.28,a+.052),radius*.17,color)
        else:
            b.part(folder,"Diente",clock_point(center,radius+band*.87,a),
                   V(radius*.193,radius*.237,.15),tint(color,10),basis=turn(-math.degrees(a)),
                   support=parent)
            b.part(folder,"FiloDelDiente",clock_point(center,radius+band*1.15,a,-.078),
                   V(radius*.161,.042,.018),tint(color,42),basis=turn(-math.degrees(a)),
                   support=parent)


def build_clocks(b, model, parts, folders):
    clocks, main = folders["Relojeria"], parts["Halo"]
    halo = item(clocks,"Folder","HaloPrincipal")
    center = V(0,14.87,2.20)
    ring(b,halo,main,center,2.88,.20,.19,STEEL,48)
    ring(b,halo,main,center+Z*.025,2.02,.075,.095,tint(STEEL,-13),40,False)
    for i in range(24):
        a = math.tau*i/24
        cardinal = i%6==0
        if i%2==0:
            spike(b,halo,main,clock_point(center,1.74 if cardinal else 1.88,a,-.014),
                  clock_point(center,3.13 if cardinal else 2.42,a,-.014),
                  .15 if cardinal else .11,STEEL)
        b.disk(halo,"Remache",clock_point(center,2.881,a,-.127),.033,.036,RIM,main)
    spike(b,halo,main,V(0,17.62,2.18),V(0,18.40,2.18),.23,STEEL)
    for side,suffix in ((1,"L"),(-1,"R")):
        m=lambda point: mirrored(side,point)
        for name,at,radius,spokes,teeth,color,kind in (
            ("Satelite",(3.58,15.18,2.52),.73,6,8,STEEL,True),
            ("RuedaMayor",(6.16,10.90,2.32),1.04,8,16,IRON,False),
            ("RuedaBaja",(7.92 if side==1 else 5.94,8.50 if side==1 else 7.8,2.60),
             .72 if side==1 else .57,6,12,IRON,False)
        ):
            center=m(at)
            pivot=b.part(model,name+suffix,center,V(.12,.12,.12),IRON,invisible=True)
            connector=main if kind else parts["WingRoot"+suffix]
            b.motor(name+suffix+"Joint",connector,pivot,center)
            set_gear=item(clocks,"Folder",name+suffix)
            gear(b,set_gear,pivot,center,radius,spokes,teeth,color,kind)
            if kind:
                a,c=m((at[0],15.92,2.52)),m((at[0],17.51,2.52))
                b.segment(set_gear,"Varilla",a,c,.07,.09,STEEL,main)
                for y in (15.93,16.54,17.40):
                    p=m((at[0],y,2.49))
                    spike(b,set_gear,main,p-Y*.32,p+Y*.35,.19,STEEL)
                    spike(b,set_gear,main,p-X*.28,p+X*.28,.13,RIM)


def build_weapon(b, scene):
    model=item(scene,"Model","ArmaReloj")
    grip=b.part(model,"Grip",V(10.28,10.80),V(.24,1.18,.24),BLACK,invisible=True,fixed=True)
    ref(model,"PrimaryPart",grip)
    staff=item(model,"Folder","Asta")
    works=item(model,"Folder","Relojeria")
    ice=item(model,"Folder","Cristal")
    def p(x,y,z=0):
        return V(10.28+x,y,z)
    for a,c in ((6.79,13.65),(15.88,16.84)):
        b.segment(staff,"AstaOctogonal",p(0,a),p(0,c),.24,.26,IRON,grip)
        for x in (-.09,.09):
            b.segment(staff,"NervioPlateado",p(x,a,-.148),p(x,c,-.148),.024,.035,RIM,grip)
        b.segment(staff,"CanalDelAsta",p(0,a,-.159),p(0,c,-.159),.075,.028,BLACK,grip)
    for y,rad in ((7.07,.31),(8.48,.21),(9.9,.31),(13.67,.19),(15.88,.18),(16.78,.18)):
        spike(b,staff,grip,p(0,y-.26),p(0,y+.23),rad*1.45,STEEL)
        b.segment(staff,"Abrazadera",p(-rad*.67,y,-.162),p(rad*.67,y,-.162),
                  .070,.082,tint(STEEL,16),grip)
    spike(b,staff,grip,p(0,16.43),p(-.21,16.83),.32,STEEL)
    gear(b,works,grip,p(0,14.76),1.12,8,8,STEEL,True)
    gear(b,works,grip,p(0,6.26),.50,6,8,STEEL)
    center=p(0,4.12)
    b.disk(works,"EsferaNegra",center,1.55,.235,(9,9,18),grip)
    ring(b,works,grip,center-Z*.140,1.57,.152,.16,STEEL,48)
    ring(b,works,grip,center-Z*.215,1.44,.038,.024,IRON,48,False)
    ring(b,works,grip,center+Z*.136,1.59,.151,.135,IRON,44,False)
    for i in range(60):
        a=math.tau*i/60
        hour=i%5==0
        r0=1.19 if i%15==0 else 1.25 if hour else 1.37
        b.segment(works,"DivisionHoraria" if hour else "Minuto",
                  clock_point(center,r0,a,-.179),clock_point(center,1.416,a,-.179),
                  .048 if hour else .018,.022,RIM if hour else STEEL,grip)
        if hour:
            b.segment(works,"InsertoHorario",clock_point(center,r0,a+.032,-.18),
                      clock_point(center,1.399,a+.032,-.18),.023,.025,IRON,grip)
    for index,(angle,length) in enumerate(((0,1.37),(-math.tau/3,.98))):
        spike(b,works,grip,clock_point(center,-.19,angle,-.228-index*.02),
              clock_point(center,length,angle,-.228-index*.02),.105,STEEL)
    b.disk(works,"RemacheDelReloj",center-Z*.305,.082,.082,RIM,grip)
    b.disk(works,"Perno",center-Z*.363,.041,.031,IRON,grip)
    for side in (-1,1):
        contour=[(1.32,6.55),(1.42,6.01),(1.86,5.67),(2.12,4.72),(1.83,5.01),
                 (1.91,4.24),(2.18,3.99),(2.30,4.19),(2.34,3.35),(2.05,2.56),
                 (1.99,3.10),(1.82,2.62),(1.42,2.24),(1.38,1.67),(1.20,1.98),
                 (.77,1.45),(.53,1.20),(0,.10),(0,2.45),(.63,2.57),(1.10,2.94),
                 (1.42,3.37),(1.64,4.00),(1.52,4.69),(1.31,5.05),(.89,5.46)]
        ridge=[p(side*x,y,z) for x,y,z in ((1.39,5.73,-.35),(1.70,5.1,-.31),
                (1.75,4.39,-.40),(1.98,3.68,-.41),(1.76,3.03,-.43),
                (1.18,2.19,-.51),(.64,1.70,-.48),(.34,1.12,-.38))]
        groups=(0,0,1,1,2,2,3,3,3,4,4,4,5,5,5,6,7,7,6,5,5,4,3,2,1,0)
        for i,j in enumerate(groups):
            a,c=[p(side*x,y,-.14) for x,y in (contour[i],contour[(i+1)%len(contour)])]
            shade=(ICE,ICE_DARK,tint(ICE,18),tint(ICE_DARK,22),tint(ICE,7))[i%5]
            b.triangle(ice,"FacetaCristal",a,c,ridge[j],shade,grip,.06)
            b.triangle(ice,"DorsoCristal",a+Z*.02,c+Z*.02,ridge[j]+Z*.75,
                       tint(shade,-22),grip,.06)
            next_j=groups[(i+1)%len(groups)]
            if next_j!=j:
                b.triangle(ice,"AristaCristal",c,ridge[j],ridge[next_j],tint(ICE,12),grip,.057)
                b.triangle(ice,"AristaPosterior",c+Z*.02,ridge[j]+Z*.75,ridge[next_j]+Z*.75,
                           ICE_DARK,grip,.057)
            if i<18:
                b.segment(ice,"CantoHelado",a-Z*.014,c-Z*.014,.024,.029,ICE_EDGE,grip,
                          NEON if i in (0,8,16) else SMOOTH)


def write_xml(path, scene):
    path.parent.mkdir(parents=True,exist_ok=True)
    staging = path.with_suffix(path.suffix+".tmp")
    ET.ElementTree(scene).write(staging,encoding="utf-8",xml_declaration=True)
    staging.replace(path)


def generate(output, stage, view):
    builder = Builder()
    assets = root()
    figure(builder,assets,stage)
    if stage==2:
        build_weapon(builder,assets)
        package = root()
        group = item(package,"Folder","BossReloj")
        for model in assets:
            group.append(copy.deepcopy(model))
        write_xml(output/"BossReloj.rbxmx",package)
    scene = root()
    workspace = item(scene,"Workspace","Workspace")
    target = V(1.0,9.25,0)
    eye = {"frente":V(1,9.7,-63),"perfil":V(62,12,0),"espalda":V(0,9.8,63),
           "retrato":V(.8,15.2,-18),"juego":V(32,51,32)}[view]
    if view=="retrato":
        target = V(0,14.77,.15)
    cam = item(workspace,"Camera","Camera")
    frame(cam,"CFrame",eye,toward(target,eye))
    frame(cam,"Focus",target)
    prop(cam,"float","FieldOfView",20 if view!="retrato" else 19)
    ref(workspace,"CurrentCamera",cam)
    for model in assets:
        workspace.append(copy.deepcopy(model))
    set_pieces = item(workspace,"Folder","Estudio")
    builder.part(set_pieces,"Piso",V(0,-.3),V(245,.6,245),(31,31,42),fixed=True,collide=True)
    for axis in (X,Z):
        for side in (-1,1):
            at = axis*(105*side)+Y*29
            builder.part(set_pieces,"Fondo",at,V(215,60,.5) if axis==Z else V(.5,60,215),
                         (28,28,39),fixed=True)
    light = item(scene,"Lighting","Lighting")
    color3(light,"Ambient",(140,138,156))
    color3(light,"OutdoorAmbient",(159,158,173))
    prop(light,"float","Brightness",1.0)
    prop(light,"float","ClockTime",14.4)
    prop(light,"token","Technology",1)
    boolean(light,"GlobalShadows",False)
    if stage==2:
        storage = item(scene,"ReplicatedStorage","ReplicatedStorage")
        archive = item(item(storage,"Folder","Assets"),"Folder","Bosses")
        # Copy the exact edited geometry with fresh local references for the archive.
        for model in assets:
            duplicate=copy.deepcopy(model)
            new_ids={}
            for obj in duplicate.iter("Item"):
                item.count+=1
                new_ids[obj.attrib["referent"]]=f"RBX{item.count}"
                obj.set("referent",f"RBX{item.count}")
            for obj in duplicate.iter("Ref"):
                obj.text=new_ids[obj.text]
            archive.append(duplicate)
    write_xml(output/("BossReloj_Estudio.rbxlx" if stage==2 else f"Revision_{stage}_{view}.rbxlx"),scene)


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--output", type=Path, default=Path("art/Bosses/BossReloj"))
    cli.add_argument("--stage", type=int, choices=(0,1,2), default=2)
    cli.add_argument("--view", choices=("frente","perfil","espalda","retrato","juego"), default="frente")
    args = cli.parse_args()
    generate(args.output,args.stage,args.view)
