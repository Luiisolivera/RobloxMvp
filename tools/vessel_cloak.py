# Variante de la segunda lámina. Se ejecuta con build_vessel.py --cloak.
joints={'LowerTorso':('HumanoidRootPart','Root',0,610),'UpperTorso':('LowerTorso','Waist',0,527),'Head':('UpperTorso','Neck',0,344)}
part='Head'
def face(x,h):return (360+x,clamp(h,232,341))
block('Face',0,[(182,62,63,12),(230,79,74,17),(303,79,75,17),(341,77,73,17),(356,61,62,14)],4,face,edge=4)
box('Neck',0,325,380,52,52,4,8,edge=5)
angles=np.linspace(0,tau,36,endpoint=False)
rings('Crown',[[radial(a,r,h-k*cos(a)) for a in angles] for r,h,k in [(25,127,0),(80,161,0),(96,226,24),(87,263,50),(76,267,50)]],10)
for j in range(11):
    a=tau*j/11
    tuft(a,57,181,90+11*sin(4*a),130+15*cos(5*a),38,-.18)
for j in range(12):
    a=tau*(j+.2)/12
    tuft(a,69,210,125+6*cos(a*3),165+16*sin(a*4),31,.02)
    if cos(a)<.64:
        tuft(a,71,247-25*cos(a),122,243-17*cos(a),29,.11)
        tuft(a,73,269-21*cos(a),110,291-25*cos(a),29,-.13)
for j in range(8):
    tuft(j*tau/8,21,151,63,123+9*sin(j*5),23,.34)
block('Nape',0,[(228,72,21,10,53),(253,81,32,13,55),(301,76,33,15,54),(323,59,24,16,55)],11,edge=9)
for j in range(-2,3):
    tuft(j*.34,69,188,94,282-21*abs(j),26,.05)
for j in range(-2,3):
    tuft(j*.30,47,152,111,195-10*abs(j),21,0)
rings('Cowlick',[[(x+r*cos(a),y+r*sin(a),h) for a in np.linspace(0,tau,6,endpoint=False)] for x,y,h,r in [(0,-15,145,6),(2,-18,97,9),(11,-20,81,8),(39,-19,52,.6)]],lambda i,*_:10 if i%6<3 else 11)
def band(i,x,y,h):
    if i<36 or i>=72:return 15
    if abs((i%36+18)%36-18)<5:return (360+x,clamp(h,186+abs(x)*.10,215+abs(x)*.13))
    return 14
rings('Headband',[[radial(a,r,h-21*cos(a)) for a in angles] for r,h in [(94,195),(104,200),(104,240),(93,244)]],band)
box('Knot',0,237,278,18,15,14,6,101,edge=15)
for s in (-1,1):
    tie=box('Ribbon',0,248,327,13,5,14,3,109,edge=15)
    for v in tie.data.vertices:v.co.x+=s*.4*((904-248)*scale-v.co.z)
part='UpperTorso'
box('Shirt',0,348,541,131,72,0,8,front=lambda x,h:(360+x,clamp(h,370,536)))
# Capa segmentada en el pecho y los hombros.
block('Mantle',0,[(348,124,73,8),(362,135,80,8),(480,141,88,6),(494,139,86,5)],14,lambda x,h:(360+x,clamp(h,359,493)),lambda x,h:(800-x,clamp(h,360,493)),edge=14)
rings('Hood',[[radial(a,r,h+k*abs(cos(a))**4) for a in angles] for r,h,k in [(78,322,16),(107,320,21),(114,327,26),(116,334,26),(111,343,34),(89,357,48),(69,357,42)]],lambda i,*_:[1,2,16,3,14,15,15][min(i//36,6)])
part='LowerTorso'
box('Tunic',0,515,642,132,71,20,7,edge=20)
box('Belt',0,551,584,136,76,19,4,front=lambda x,h:(360+x,clamp(h,554,581)),edge=7)
box('Buckle',-8,545,590,23,6,16,3,-78,front=lambda x,h:(360+x,h),edge=17)
box('Grimoire',156,561,688,24,36,19,4,-59,front=lambda x,h:(clamp(360+x,504,535),clamp(h,584,679)),edge=7)
for s,side in [(1,'Left'),(-1,'Right')]:
    x=199*s
    for limb,parent,joint,h in [('UpperArm','UpperTorso','Shoulder',406),('LowerArm',side+'UpperArm','Elbow',480),('Hand',side+'LowerArm','Wrist',546),('UpperLeg','LowerTorso','Hip',646),('LowerLeg',side+'UpperLeg','Knee',748),('Foot',side+'LowerLeg','Ankle',837)]:
        joints[side+limb]=(parent,side+joint,x if joint in ('Shoulder','Elbow','Wrist') else s*67,h)
    part=side+'UpperArm'
    box('Shoulder',x,351,488,65,69,0,9)
    box('Gusset',s*146,380,462,37,52,14,12,edge=14)
    def flap(i,a,b,h):
        if i>=24:return 14
        if i//8==2:return 16
        return 14
    rows=[]
    for h,w,d in [(349,59,68),(360,66,75),(470,77,83),(480,77,83)]:
        rows.append([(x+a,b,h-(a*s+65)*.21 if h>400 else h) for a,b in [(-w+8,-d),(w-8,-d),(w,-d+8),(w,d-8),(w-8,d),(-w+8,d),(-w,d-8),(-w,-d+8)]])
    rings('CapeWing',rows,flap)
    part=side+'LowerArm'
    box('Sleeve',x,454,541,64,67,0,7)
    box('Cuff',x,506,543,68,70,20,4,edge=20)
    part=side+'Hand'
    box('Fist',x,531,616,64,65,4,8,edge=5)
    x=67*s
    part=side+'UpperLeg'
    box('Shorts',x,629,760,66,68,0,8)
    part=side+'LowerLeg'
    box('Knee',x,732,844,60,60,4,6,edge=5)
    block('Hem',x,[(728,57,60,6),(754,65,67,5),(775,64,68,6),(797,69,70,5)],0,edge=1)
    part=side+'Foot'
    box('Boot',x,822,899,66,69,18,6,edge=2)
    box('Toe',x,858,899,63,39,21,8,-58,front=lambda a,h:(360+a,clamp(h,863,890)),edge=22)
    box('Sole',x,892,904,66,83,23,4,-14,edge=2)
    for limb,h,r,c in [('LowerLeg',748,59,0),('LowerArm',480,58,0),('Foot',837,50,18),('Hand',546,47,4)]:
        part=side+limb
        a=joints[part][2]
        rings('Joint', [[(a+u,r*cos(t*pi/9),h+r*sin(t*pi/9)) for t in range(18)] for u in (-r,r)],c)
# Espada desmontable sobre la espalda, inclinada para liberar el cuello.
part='UpperTorso'
start=len(groups[part])
box('Grip',0,194,323,12,13,7,4,108,edge=6)
box('Guard',0,306,331,85,14,7,5,108,edge=17)
box('Pommel',0,183,211,17,17,7,6,108,edge=17)
box('Harness',0,370,456,38,14,7,6,91,edge=6)
rings('Blade',[[(x,108+y,h) for x,y in [(-w,0),(-w*.75,-9),(0,-12),(w*.75,-9),(w,0),(0,10)]] for w,h in [(51,324),(56,642),(37,681),(.3,735)]],lambda i,*_: [21,22,18,21,22,18][i%6])
for obj in groups[part][start:]:
    for v in obj.data.vertices:
        x,z=v.co.x,v.co.z-494*scale
        v.co.x=x*.8-z*.6
        v.co.z=x*.6+z*.8+494*scale
