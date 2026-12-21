"""Genera el modelo editable y el lugar local de revisión del Chico de la Profecía."""

from copy import deepcopy
from math import cos, pi, radians, sin
from pathlib import Path

from build_boss_reloj import (
    Builder, IDENTITY, NEON, O, V, X, Y, Z, boolean, color3, frame, item,
    prop, ref, root, tint, toward, turn, write_xml,
)

REPO = Path(__file__).resolve().parents[1]
OUTPUT = REPO / "art" / "Characters" / "ChicoDeLaProfecia"
CLOTH = (30, 23, 40)
FOLD = (20, 14, 29)
SEAM = (138, 24, 52)
LINING = (88, 18, 39)
CRIMSON = (126, 18, 50)
THREAD = (216, 174, 191)
INK = (12, 8, 19)
SKIN = (184, 149, 146)
ORANGE = (235, 78, 10)
GOLD = (255, 133, 36)
VIOLET = (168, 83, 235)
BOOT = (32, 25, 45)
BANDAGE = (180, 166, 183)


def poly(b, group, name, vertices, color, support, depth=.041):
    for index in range(1, len(vertices) - 1):
        b.triangle(group, name, vertices[0], vertices[index], vertices[index+1],
                   color, support, depth)


def edge(b, group, name, vertices, color, support, width=.08):
    for a, c in zip(vertices, vertices[1:]):
        b.segment(group, name, a, c, width, width, color, support)


def block(b, group, name, xyz, size, color, support, roll=0):
    return b.part(group, name, V(*xyz), V(*size), color, support=support, basis=turn(roll))


def crest(b, group, center, width, height, support, angle=0):
    """Bordado original con tres puntas y un hueco central en forma de cometa."""
    rot = turn(angle)
    def point(x, y, depth=0):
        return center + rot[0]*(x*width) + rot[1]*(y*height) + Z*depth
    outline = [(-.52,-.40),(-.35,.12),(-.20,.02),(0,.55),(.20,.02),
               (.35,.12),(.52,-.40),(.29,-.30),(0,-.52),(-.29,-.30)]
    for index, (x,y) in enumerate(outline):
        nx,ny = outline[(index+1)%len(outline)]
        b.triangle(group, "Bordado carmesí", point(0,-.13), point(x,y), point(nx,ny),
                   tint(CRIMSON,(8,-3,2)[index%3]), support,.028)
    edge(b,group,"Hilo plateado",[point(x,y) for x,y in outline+[outline[0]]],
         THREAD,support,.055)
    poly(b,group,"Cometa interior",[point(0,.24),point(.09,-.12),
                                    point(0,-.31),point(-.09,-.12)],INK,support,.059)


def tailoring(b, model, torso, pelvis, skirts):
    fabric = item(model, "Folder", "Túnica y bordado")
    block(b,fabric,"Pecho",(0,9.76,0),(4.52,3.10,2.68),CLOTH,torso)
    block(b,fabric,"Cintura",(0,7.73,0),(4.62,1.45,2.65),CLOTH,torso)
    # Collar abierto. Las aristas superiores conservan la forma al girar la cámara.
    bottom = [V(-1.86,11.15,-1.20),V(1.86,11.15,-1.20),
              V(1.85,11.15,1.19),V(-1.85,11.15,1.19)]
    top = [V(-2.18,12.00,-1.57),V(2.18,12.00,-1.57),
           V(2.08,12.51,1.56),V(-2.08,12.51,1.56)]
    for face in range(4):
        nxt = (face+1)%4
        b.quad(fabric,"Cuello",bottom[face],bottom[nxt],top[nxt],top[face],
               CLOTH if face==0 else FOLD,torso,.13)
        edge(b,fabric,"Ribete del cuello",[top[face],top[nxt]],SEAM,torso,.106)
    poly(b,fabric,"Pliegue del cuello",[V(-1.96,11.9,-1.555),V(-.8,11.18,-1.245),
                                        V(-1.68,11.21,-1.25)],FOLD,torso)
    for side in (-1,1):
        s = side
        poly(b,fabric,"Pliegue del pecho",[V(s*.22,7.10,-1.369),V(s*2.23,7.18,-1.363),
                                          V(s*2.22,10.99,-1.362)],FOLD,torso,.028)
        poly(b,fabric,"Pliegue posterior",[V(s*.36,7.6,1.374),V(s*2.15,8.18,1.374),
                                           V(s*2.2,10.8,1.374)],FOLD,torso,.028)
        crest(b,fabric,V(s*.87,9.32+s*.27,-1.397),1.60,2.04,torso,s*14)
        skirt = skirts[side]
        a = V(s*.09,7.19,-1.39)
        c = V(s*2.30,7.12,-1.27)
        outer = V(s*5.95,2.29,.18)
        middle = V(s*4.62,2.70,-.53)
        tip = V(s*3.27,2.29,-1.39)
        ridge = V(s*2.72,4.68,-1.54)
        b.quad(fabric,"Paño delantero",a,c,ridge,tip,CLOTH,skirt,.073)
        b.quad(fabric,"Caída facetada",c,outer,middle,ridge,tint(CLOTH,5),skirt,.073)
        b.triangle(fabric,"Pliegue de la falda",ridge,middle,tip,FOLD,skirt,.061)
        b.triangle(fabric,"Forro granate",outer+Z*.11,middle+Z*.13,tip+Z*.095,
                   LINING,skirt,.053)
        edge(b,fabric,"Bifurcación carmesí",[a-Z*.041,tip-Z*.041],SEAM,skirt,.126)
        edge(b,fabric,"Borde del bajo",[tip,middle,outer],tint(SEAM,-18),skirt,.093)
        crest(b,fabric,V(s*2.92,4.73,-1.61),1.15,1.45,skirt,-s*20)
        shoulder_back = V(s*2.25,7.13,1.30)
        tail_low = V(s*4.82,2.46,1.78)
        inner = V(s*.02,3.32,1.90)
        waist = V(s*.02,7.14,1.41)
        b.quad(fabric,"Panel lateral",c,shoulder_back,tail_low,outer,FOLD,skirt,.073)
        b.quad(fabric,"Panel trasero",waist,shoulder_back,tail_low,inner,CLOTH,skirt,.073)
        b.triangle(fabric,"Pliegue trasero",waist+Z*.037,tail_low+Z*.037,
                   inner+Z*.037,FOLD,skirt,.035)
        edge(b,fabric,"Bajo posterior",[inner,tail_low,outer],LINING,skirt,.09)
    edge(b,fabric,"Cierre carmesí",[V(0,7.13,-1.438),V(0,11.3,-1.438),
                                   V(0,12.00,-1.626)],SEAM,torso,.168)
    crest(b,fabric,V(0,9.15,1.415),2.22,2.30,torso)
    block(b,fabric,"Forro interior",(0,6.58,.30),(4.56,1.42,2.26),LINING,pelvis)


def face_and_hair(b, model, head):
    face = item(model, "Folder", "Rostro y cabello")
    # El volumen visible sigue al Head de R15. Los radios se forman por planos cortos.
    rings = []
    for y,width,depth,corner in ((12.06,1.93,1.68,.25),(12.29,2.52,2.17,.28),
                                 (13.78,2.62,2.18,.30),(14.25,2.30,1.83,.30)):
        x,z=width/2,depth/2
        rings.append([V(a,y,d-.10) for a,d in (
            (-x+corner,-z),(x-corner,-z),(x,-z+corner),(x,z-corner),
            (x-corner,z),(-x+corner,z),(-x,z-corner),(-x,-z+corner),
        )])
    for a,c in zip(rings,rings[1:]):
        for i,shade in enumerate((0,-7,-12,-16,-10,-12,-12,-5)):
            j=(i+1)%8
            b.quad(face,"Plano del rostro",a[i],a[j],c[j],c[i],
                   tint(SKIN,shade),head,.059)
    poly(b,face,"Mandíbula",rings[0],tint(SKIN,-16),head,.064)
    block(b,face,"Volumen de la cabeza",(0,13.12,-.10),(2.12,1.95,1.61),SKIN,head)
    for side in (-1,1):
        s=side
        block(b,face,"Oreja",(s*1.31,13.06,-.12),(.27,.68,.77),tint(SKIN,-18),head)
        poly(b,face,"Párpado",[V(s*.20,13.18,-1.186),V(s*.99,13.39,-1.186),
                              V(s*1.04,13.20,-1.186),V(s*.74,12.98,-1.186),
                              V(s*.31,13.02,-1.186)],INK,head,.051)
        poly(b,face,"Ojo violeta",[V(s*.26,13.15,-1.223),V(s*.94,13.34,-1.223),
                                  V(s*.84,13.13,-1.223),V(s*.68,13.034,-1.223),
                                  V(s*.35,13.07,-1.223)],VIOLET,head,.035)
        poly(b,face,"Pupila vertical",[V(s*.61,13.26,-1.25),V(s*.68,13.16,-1.25),
                                      V(s*.61,13.055,-1.25),V(s*.55,13.16,-1.25)],
             (64,19,95),head,.026)
        block(b,face,"Reflejo",(s*.73,13.20,-1.272),(.08,.065,.027),(246,199,253),head)
        edge(b,face,"Ceja",[V(s*.18,13.32,-1.211),V(s*.93,13.56,-1.210)],
             (109,34,18),head,.089)
        edge(b,face,"Marca de la mejilla",[V(s*.91,12.94,-1.218),V(s*.80,12.79,-1.223),
                                           V(s*.73,12.60,-1.219)],(83,43,73),head,.061)
    poly(b,face,"Marca de la frente",[V(0,13.78,-1.224),V(.14,13.54,-1.232),
                                     V(0,13.31,-1.228),V(-.14,13.54,-1.232)],
         (91,43,81),head,.031)
    nose=[V(0,13.02,-1.20),V(-.20,12.62,-1.202),V(.20,12.62,-1.202)]
    bridge=V(.018,12.70,-1.392)
    for i,shade in enumerate((-8,-29,5)):
        b.triangle(face,"Puente de la nariz",nose[i],nose[(i+1)%3],bridge,
                   tint(SKIN,shade),head,.038)
    edge(b,face,"Boca",[V(-.36,12.49,-1.23),V(-.11,12.54,-1.238),
                        V(.17,12.54,-1.238),V(.35,12.49,-1.23)],(72,45,54),head,.036)
    band=[V(-1.13,13.77,-1.206),V(-.94,14.10,-1.112),V(.96,14.10,-1.112),
          V(1.13,13.77,-1.206),V(.61,13.74,-1.227),V(0,13.72,-1.233),V(-.61,13.74,-1.227)]
    poly(b,face,"Banda de tela",band,(38,30,48),head,.079)
    edge(b,face,"Costura de la banda",band[3:],(124,55,77),head,.038)
    emblem=[V(0,14.044,-1.258),V(.152,13.904,-1.270),V(0,13.786,-1.279),V(-.152,13.904,-1.270)]
    poly(b,face,"Insignia de la Profecía",emblem,(168,100,120),head,.045)
    block(b,face,"Base de la coronilla",(0,14.62,.08),(2.83,.88,2.44),tint(ORANGE,-8),head)
    # Pirámides de 3 caras sobre una base triangular para conservar un perfil volumétrico.
    def tuft(a,c,tip,peak,color):
        b.triangle(face,"Mechón",a,tip,peak,color,head,.047)
        b.triangle(face,"Mechón",peak,tip,c,tint(color,-32),head,.047)
        b.triangle(face,"Dorso del mechón",c,tip,a,tint(color,-46),head,.047)
    for s in (-1,1):
        for i,(x,y,z) in enumerate(((.87,16.17,-.05),(1.86,15.84,.20),
                                    (2.31,15.08,.39),(2.56,14.44,.41),
                                    (2.13,13.90,.17),(1.32,13.31,-.72))):
            tip=V(s*x,y,z)
            base=V(s*(.36+i*.16),14.27-i*.08,-.28)
            tuft(base-X*.44+Z*.40,base+X*.43+Z*.50,tip,base-Z*.8+Y*.22,
                 tint(ORANGE,12-i*4))
        for j in range(5):
            x = s*(.29+.34*j)
            base=V(x,14.85-j*.14,.49)
            tuft(base-X*.31,base+X*.31,V(x+s*.32,13.59-j*.06,1.49),
                 base+Z*.85+Y*.14,tint(ORANGE,-j*7))
        fringe = [(0,14.25),(.28,14.22),(.62,14.14),(.82,13.97),
                  (1.04,13.75),(1.22,13.42),(1.39,13.90),(1.66,13.79)]
        crown = V(s*.57,15.10,-1.16)
        for index, ((ax,ay),(cx,cy)) in enumerate(zip(fringe,fringe[1:])):
            a,c=V(s*ax,ay,-1.34),V(s*cx,cy,-1.34)
            b.triangle(face,"Flequillo",crown,a,c,tint(ORANGE,(24,3,15,-8,12,-14,4)[index]),
                       head,.078)
        b.triangle(face,"Costado del flequillo",crown,V(s*1.63,13.60,-1.34),
                   V(s*1.48,14.74,-.61),tint(ORANGE,-12),head,.067)
    tuft(V(-.56,14.45,.40),V(.54,14.41,.43),V(-.25,15.86,.13),
         V(-.27,14.87,-1.27),GOLD)


def limbs(b, model, arms, legs):
    fabric=item(model,"Folder","Mangas, manos y sandalias")
    for s, (top, lower, hand) in arms.items():
        block(b,fabric,"Manga superior",(s*3.38,10.03,0),(2.42,2.92,2.61),CLOTH,top)
        block(b,fabric,"Manga inferior",(s*5.63,10.03,0),(2.29,2.81,2.54),CLOTH,lower)
        for segment,x in ((top,3.38),(lower,5.63)):
            for sign in (-1,1):
                z = sign*(1.342 if segment==top else 1.303)
                poly(b,fabric,"Pliegue de manga",[V(s*(x-1.02),11.30,z),V(s*(x+.88),8.75,z),
                                                V(s*(x+.13),10.40,z)],FOLD,segment,.031)
        crest(b,fabric,V(s*3.59,11.09,-1.365),1.18,.81,top,s*30)
        block(b,fabric,"Puño granate",(s*6.67,10.03,0),(.20,2.84,2.60),LINING,lower)
        block(b,fabric,"Mano",(s*7.38,10.03,0),(1.35,2.57,2.25),SKIN,hand)
        block(b,fabric,"Placa exterior",(s*8.10,10.03,0),(.24,2.66,2.29),INK,hand)
        for y,z in ((10.85,-.65),(10.85,.65),(9.61,0)):
            b.part(fabric,"Remache",V(s*8.25,y,z),V(.12,.21,.21),
                   (57,40,63),shape=2,support=hand)
    for s, (thigh,shin,foot) in legs.items():
        block(b,fabric,"Muslo",(s*1.32,5.60,.14),(2.31,3.01,2.22),FOLD,thigh)
        block(b,fabric,"Pantalón",(s*1.47,3.41,.10),(2.44,1.63,2.36),BOOT,shin)
        for i in range(3):
            block(b,fabric,"Venda",(s*1.53,1.87+i*.29,0),(2.40,.31,2.23),
                  tint(BANDAGE,(0,-21,-9)[i]),shin,(-1)**i*1.8)
            edge(b,fabric,"Pliegue de venda",[V(s*1.52-.92,1.78+i*.29,-1.13),
                                             V(s*1.52+.91,1.93+i*.29,-1.128)],
                 tint(BANDAGE,-38),shin,.037)
        block(b,fabric,"Suela",(s*1.62,.14,-.28),(2.73,.28,3.14),INK,foot)
        block(b,fabric,"Sandalia",(s*1.62,.87,.17),(2.61,1.20,2.19),BOOT,foot)
        block(b,fabric,"Empeine",(s*1.62,.79,-1.12),(2.61,.69,1.21),BOOT,foot,s*1.8)
        for index in range(4):
            block(b,fabric,"Dedo",(s*1.62-.89+index*.59,.43,-1.60-.11*(index in (1,2))),
                  (.53,.38,.47),tint(SKIN,index*4-7),foot)


def halo(b, model, anchor):
    ornament=item(model,"Folder","Halo y cinco orbes")
    center=V(.13,12.91,2.06)
    for radius, width, offset in ((3.81,.185,.18),(3.40,.105,.10)):
        arc=[center+V(radius*cos(i*pi/30),radius*sin(i*pi/30),offset)
             for i in range(-1,32)]
        edge(b,ornament,"Arco de obsidiana",arc,(39,16,49),anchor,width)
        edge(b,ornament,"Incrustación granate",[p-Z*.093 for p in arc],(128,29,83),anchor,.051)
    for s in (-1,1):
        edge(b,ornament,"Varilla", [V(s*1.32,13.71,2.16),V(s*3.06,17.36,2.32)],
             (23,11,31),anchor,.22)
    for i, (x,y,z,radius) in enumerate(((.14,16.69,1.90,.72),(3.86,14.49,1.65,.75),
               (-3.37,14.49,1.65,.75),(3.17,12.34,1.48,.72),(-2.80,12.31,1.48,.72))):
        orb=b.part(ornament,f"Orb{i+1}",V(x,y,z),V(radius*2,radius*2,radius*2),
                   (12,6,21),shape=0,support=anchor)
        prop(orb,"float","Reflectance",.035)
        b.disk(ornament,"Engaste del orbe",V(x,y,z+.12),radius*1.035,.155,
               (151,65,207),anchor,NEON)


def reference_model(b):
    asset=root()
    model=item(asset,"Model","ProphecyBoy")
    root_part=b.part(model,"HumanoidRootPart",V(0,7.5),V(2,2,1),(0,0,0),
                     fixed=True,invisible=True)
    ref(model,"PrimaryPart",root_part)
    humanoid=item(model,"Humanoid","Humanoid")
    prop(humanoid,"token","RigType",1)
    prop(humanoid,"float","HipHeight",6.5)
    prop(humanoid,"token","DisplayDistanceType",2)
    boolean(humanoid,"AutomaticScalingEnabled",False)
    item(humanoid,"Animator","Animator")

    def joint(name,parent,part,pivot,attach):
        b.motor(name,parent,part,V(*pivot))
        if attach:
            for support in (parent,part):
                b.local_frame(item(support,"Attachment",name+"RigAttachment"),
                              "CFrame",support,V(*pivot))

    def body(name, motor, parent, pivot, center, size):
        part=b.part(model,name,V(*center),V(*size),(112,112,116),invisible=True,selectable=True)
        joint(motor,parent,part,pivot,True)
        return part

    def accessory(name,parent,xyz):
        part=b.part(model,name,V(*xyz),V(.4,.4,.4),INK,invisible=True)
        joint(name+"Joint",parent,part,xyz,False)
        return part

    pelvis=body("LowerTorso","Root",root_part,(0,7.5,0),(0,7.53,0),(4.07,1.27,2.14))
    torso=body("UpperTorso","Waist",pelvis,(0,8.14,0),(0,9.73,0),(4.40,3.10,2.21))
    head=body("Head","Neck",torso,(0,11.86,-.05),(0,13.16,-.1),(2.53,2.31,2.15))
    b.part(model,"NeckBridge",V(0,11.64,-.05),V(1.07,.91,1.05),(112,112,116),
           invisible=True,support=torso)
    anchor=accessory("HaloRoot",torso,(0,12.95,2.10))
    arms,legs,skirts={},{},{}
    for s, label in ((1,"Right"),(-1,"Left")):
        top=body(label+"UpperArm",label+"Shoulder",torso,
                 (s*2.25,10.03,0),(s*3.35,10.03,0),(2.22,2.17,2.07))
        lower=body(label+"LowerArm",label+"Elbow",top,
                   (s*4.55,10.03,0),(s*5.64,10.03,0),(2.15,2.02,2))
        hand=body(label+"Hand",label+"Wrist",lower,
                  (s*6.77,10.03,0),(s*7.27,10.03,0),(1.06,1.92,1.90))
        thigh=body(label+"UpperLeg",label+"Hip",pelvis,
                   (s*1.29,7.00,0),(s*1.24,5.55,.08),(2.13,2.87,2.07))
        shin=body(label+"LowerLeg",label+"Knee",thigh,
                  (s*1.45,4.08,0),(s*1.46,2.86,0),(1.97,2.39,1.97))
        foot=body(label+"Foot",label+"Ankle",shin,
                  (s*1.60,1.62,-.12),(s*1.59,.80,-.30),(1.99,1.60,2.75))
        arms[s]=top,lower,hand
        legs[s]=thigh,shin,foot
        skirts[s]=accessory("Coat"+label,pelvis,(s*.89,7.19,0))
    tailoring(b,model,torso,pelvis,skirts)
    limbs(b,model,arms,legs)
    face_and_hair(b,model,head)
    halo(b,model,anchor)
    return asset,model


def rotation_axes(side):
    roll=radians(-side*79)
    pitch=radians(22)
    yaw=radians(side*10)
    def rotate(v):
        x,y,z=v
        x,y=x*cos(roll)-y*sin(roll),x*sin(roll)+y*cos(roll)
        x,z=x*cos(yaw)+z*sin(yaw),-x*sin(yaw)+z*cos(yaw)
        return V(x,y*cos(pitch)-z*sin(pitch),y*sin(pitch)+z*cos(pitch))
    return tuple(map(rotate,IDENTITY))


def pose_for_display(b, original, copy):
    """Hornea la pose de hombros, incluyendo el CFrame de cada pieza dependiente."""
    originals={part.get("referent"):part for part in original.iter("Item")}
    copies={part.get("referent"):part for part in copy.iter("Item")}
    by_parent={}
    for node in originals.values():
        cls=node.get("class")
        if cls not in ("Weld","Motor6D"):
            continue
        parent=node.findtext("Properties/Ref[@name='Part0']")
        child=node.findtext("Properties/Ref[@name='Part1']")
        by_parent.setdefault(parent,[]).append((child,node))

    for side,label in ((1,"Right"),(-1,"Left")):
        shoulder=next(part for part in originals.values()
                      if part.findtext("Properties/string[@name='Name']")==label+"UpperArm")
        shoulder_id=shoulder.get("referent")
        joint=next(entry for links in by_parent.values() for child,entry in links if child==shoulder_id)
        joint_copy=copies[joint.get("referent")]
        torso=originals[joint.findtext("Properties/Ref[@name='Part0']")]
        pivot=V(side*2.25,10.03,0)
        axes=rotation_axes(side)
        prior=joint_copy.find("Properties/CoordinateFrame[@name='C0']")
        joint_copy[0].remove(prior)
        b.local_frame(joint_copy,"C0",torso,pivot,axes)
        reference=item(joint_copy,"CFrameValue","ReferenceT")
        b.local_frame(reference,"Value",torso,pivot)
        socket=copies[torso.get("referent")]
        attachment=next(node for node in socket.findall("Item[@class='Attachment']")
                        if node.findtext("Properties/string[@name='Name']")==label+"ShoulderRigAttachment")
        attachment[0].remove(attachment.find("Properties/CoordinateFrame[@name='CFrame']"))
        b.local_frame(attachment,"CFrame",torso,pivot,axes)

        def rotate(v):
            return axes[0]*v[0]+axes[1]*v[1]+axes[2]*v[2]

        todo=[shoulder_id]
        while todo:
            part_id=todo.pop()
            at,basis=b.transforms[originals[part_id]]
            part=copies[part_id]
            prev=part.find("Properties/CoordinateFrame[@name='CFrame']")
            part[0].remove(prev)
            frame(part,"CFrame",pivot+rotate(at-pivot),tuple(map(rotate,basis)))
            todo.extend(child for child,_ in by_parent.get(part_id,[]))


def preview_place(b, model):
    tree=root()
    space=item(tree,"Workspace","Workspace")
    preview=deepcopy(model)
    space.append(preview)
    pose_for_display(b,model,preview)
    camera=item(space,"Camera","Camera")
    target,eye=V(0,8.55),V(-6.7,10.66,-36.5)
    frame(camera,"CFrame",eye,toward(target,eye))
    frame(camera,"Focus",target)
    prop(camera,"float","FieldOfView",31)
    ref(space,"CurrentCamera",camera)
    studio=item(space,"Folder","Estudio")
    b.part(studio,"Piso",V(0,-.55),V(173,.8,173),(30,23,41),fixed=True,collide=True)
    b.part(studio,"Base",V(0,-.16),V(.32,18,18),(56,37,65),fixed=True,
           collide=True,shape=2,basis=(Y,X,Z*-1))
    for axis in (X,Z):
        for side in (-1,1):
            b.part(studio,"Fondo",axis*(side*53)+Y*21,
                   V(.5,63,108) if axis==X else V(108,63,.5),
                   (34,23,46),fixed=True)
    for name,point,color,brightness,radius in (
        ("Principal",V(-8,16,-13),(255,223,202),1.27,35),
        ("Relleno",V(9,10,-13),(205,182,255),.84,34),
        ("Contraluz",V(0,16,9),(191,87,255),1.65,32),
        ("Piso violeta",V(0,3,8),(197,55,181),.85,27),
    ):
        lamp=b.part(studio,name,point,V(.2,.2,.2),INK,fixed=True,invisible=True)
        light=item(lamp,"PointLight",name)
        color3(light,"Color",color)
        prop(light,"float","Brightness",brightness)
        prop(light,"float","Range",radius)
    lighting=item(tree,"Lighting","Lighting")
    color3(lighting,"Ambient",(132,123,148))
    color3(lighting,"OutdoorAmbient",(136,127,148))
    prop(lighting,"float","Brightness",1.25)
    prop(lighting,"token","Technology",3)
    prop(lighting,"string","TimeOfDay","15:00:00")
    bloom=item(lighting,"BloomEffect","Brillo contenido")
    prop(bloom,"float","Intensity",.35)
    prop(bloom,"float","Size",24)
    prop(bloom,"float","Threshold",1.70)
    players=item(tree,"Players","Players")
    boolean(players,"CharacterAutoLoads",False)
    scripts=item(item(tree,"StarterPlayer","StarterPlayer"),"StarterPlayerScripts","StarterPlayerScripts")
    loader=item(scripts,"LocalScript","VisorProfecia")
    prop(loader,"ProtectedString","Source",(REPO/"tools"/"VisorProfecia.client.luau").read_text(encoding="utf-8"))
    libraries=item(item(tree,"ReplicatedStorage","ReplicatedStorage"),"Folder","ThirdParty")
    spring=item(libraries,"ModuleScript","spr")
    prop(spring,"ProtectedString","Source",(REPO/"vendor"/"roblox"/"spr.lua").read_text(encoding="utf-8"))
    return tree


if __name__=="__main__":
    builder=Builder()
    package,character=reference_model(builder)
    write_xml(OUTPUT/"ProphecyBoy_R15.rbxmx",package)
    write_xml(OUTPUT/"ChicoDeLaProfecia_R15_Reposo.rbxlx",preview_place(builder,character))
