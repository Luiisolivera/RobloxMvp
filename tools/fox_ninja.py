# Geometría en las coordenadas de la lámina. El origen vertical es la suela.
joints={'LowerTorso':('HumanoidRootPart','Root',0,593),'UpperTorso':('LowerTorso','Waist',0,528),'Head':('UpperTorso','Neck',0,342)}
part='Head'
block('Face',0,[(172,67,68,14),(231,80,76,13),(301,79,75,13),(329,75,73,13),(341,65,65,13),(345,48,54,12)],4,lambda x,h:(375+x,clamp(241+(h-231)*.89,241,328)),edge=4)
box('Neck',0,312,369,48,52,5,8,edge=5)
angles=np.linspace(0,tau,36,endpoint=False)
def rounded(a,r,h):
    return radial(a,r/(cos(a)**6+sin(a)**6)**(1/6),h)
rings('Headband',[[rounded(a,r,h+3*sin(a)**2) for a in angles] for h,r in [(179,79),(184,88),(230,88),(235,84)]],lambda i,*_:6 if 36<=i<72 else 8)
box('ForeheadPlate',0,185,228,51,5,21,4,-90,front=lambda x,h:(375+x,clamp(h+4,192,229)),edge=26)
for s in (-1,1):
    for h in (195,207,219):
        box('Rivet',s*45,h-2,h+2,2,1.5,26,.7,-95,edge=21)
    block('Temple',s*77,[(227,9,45,3),(251,10,44,4),(287,5,35,3),(311,2,20,1)],9,edge=11)
block('Nape',0,[(211,72,20,6,59),(237,82,24,8,59),(284,79,21,8,60),(305,68,17,7,58)],9,edge=11)
for j in range(-4,5):
    tuft(pi+j*.28,78,253,102,327-abs(j)*6-9*(j%2),22,.05)
box('Knot',0,215,246,16,12,6,6,93,edge=8)
for s in (-1,1):
    ribbon=rings('Ribbon',[[((s*x)+u,y+v,h) for u,v in [(-w,-4),(w,-4),(w,4),(-w,4)]] for x,y,h,w in [(3,94,231,9),(21,104,271,14),(43,112,355 if s>0 else 321,14)]],lambda i,*_:7 if i%4==2 else 6)
# Mechones grandes y planos con dos coronas de puntas.
rings('HairBase',[[radial(a,r,h) for a in angles] for r,h in [(18,110),(68,136),(93,176),(82,202)]],lambda i,*_:9 if i<72 else 11)
for j in range(12):
    a=j*tau/12
    tuft(a,59,173,115,147+10*sin(4*a),37,0)
    if cos(a)<.65:tuft(a,68,174,113,211+9*cos(3*a),28,.06)
for j in range(8):
    a=j*tau/8
    tuft(a,38,151,83,100+9*cos(4*a),38,.02)
tuft(0,1,142,7,80,40,0)
tuft(0,48,134,99,181,32,0)
for s in (-1,1):
    tuft(.60*s,92,161,123,231,23,.025*s)
    tuft(.92*s,85,157,131,224,23,.015*s)
part='UpperTorso'
def jacket(x,h):return (375+x,clamp(h,345,599))
def back(x,h):return (855-x,clamp(h,345,599))
block('Jacket',0,[(338,116,57,7),(347,124,66,7),(421,124,66,7),(432,124,66,7),(500,123,65,7),(538,120,65,7)],0,jacket,back)
# Los laterales naranjas respetan la costura horizontal.
def orangeSides(obj,first):
    data=obj.data
    for f in data.polygons:
        if f.index//8>=first and f.index%8 in (1,2,3,5,6,7) and len(f.vertices)==4:
            for j in f.loop_indices:
                p=data.vertices[data.loops[j].vertex_index].co
                data.uv_layers.active.data[j].uv=((35+p.y*20)/1024,1-(917+p.z*2)/1024)
orangeSides(groups[part][0],3)
rings('Collar',[[radial(a,r,h+drop*abs(cos(a))**2) for a in angles] for h,r,drop in [(334,54,4),(338,66,5),(352,69,21),(355,58,19)]],lambda i,*_:1 if i%2 else 0)
part='LowerTorso'
block('JacketHem',0,[(518,117,60,7),(531,128,67,7),(555,132,69,8),(574,123,64,6)],14,jacket,back,edge=15)
box('Waistband',0,569,607,125,65,0,6,front=jacket,back=back)
for s,side in [(1,'Left'),(-1,'Right')]:
    x=187*s
    for limb,parent,joint,h in [('UpperArm','UpperTorso','Shoulder',401),('LowerArm',side+'UpperArm','Elbow',476),('Hand',side+'LowerArm','Wrist',578),('UpperLeg','LowerTorso','Hip',623),('LowerLeg',side+'UpperLeg','Knee',742),('Foot',side+'LowerLeg','Ankle',822)]:
        joints[side+limb]=(parent,side+joint,x if joint in ('Shoulder','Elbow','Wrist') else 63*s,h)
    def sleeve(a,h):return (clamp(500+h-338,510,666),clamp(401+a-x,346,456))
    part=side+'UpperArm'
    box('Sleeve',x,339,487,62,62,0,8,front=sleeve,back=sleeve)
    box('Shoulder',s*149,369,453,27,46,0,10)
    if s>0:
        patch=box('Scroll',253,373,425,6,26,20,5,edge=1)
        for f in patch.data.polygons:
            if f.index%8==2 and f.index<24:
                for j in f.loop_indices:
                    p=patch.data.vertices[patch.data.loops[j].vertex_index].co
                    patch.data.uv_layers.active.data[j].uv=((53+p.y/scale)/1024,1-(898-p.z/scale-350)/1024)
        for y in [-32,32]:box('Keeper',253,376,421,6,7,19,3,y,edge=6)
    part=side+'LowerArm'
    box('Forearm',x,456,580,61,61,0,6,front=sleeve,back=sleeve)
    box('Cuff',x,559,577,63,63,1,3,edge=2)
    part=side+'Hand'
    box('Hand',x,566,607,60,61,4,7,edge=5)
    x=63*s
    part=side+'UpperLeg'
    def pants(a,h):return (375+a,clamp(h,615,789))
    def pockets(a,h):return (855-a,clamp(h,615,789))
    box('Trousers',x,598,751,62,63,14,7,front=pants,back=pockets,edge=15)
    if s<0:
        for h,t,c in [(670,725,20),(689,706,22)]:
            box('Wrap',x,h,t,63 if c==20 else 64,64 if c==20 else 65,c,2,front=pants,back=pockets,edge=23 if c==22 else 20)
        box('Pouch',-137,653,749,14,21,22,4,edge=23)
        box('Flap',-149,653,688,5,22,23,3,edge=2)
        box('Snap',-154,668,677,2,5,26,1,edge=2)
    part=side+'LowerLeg'
    box('Shin',x,730,797,63,64,14,5,front=pants,back=pockets,edge=15)
    box('Ankle',x,781,837,60,61,4,5,edge=5)
    part=side+'Foot'
    block('Sandal',x,[(811,60,64,4),(844,62,66,5),(855,62,74,5,-9),(881,62,79,6,-15)],18,edge=25)
    for h in [811,831]:box('Strap',x,h,h+15,63,66,18,3,edge=8)
    box('Toes',x,859,886,51,20,4,6,-80,front=lambda a,h:(375+a,clamp(h,863,879)),edge=5)
    box('Sole',x,879,898,63,83,18,4,-18,edge=8)
    for j in range(-2,3):box('Tread',x+j*23,891,898,2,4,8,1,-98,edge=8)
    for limb,h,w,r,c in [('LowerLeg',742,56,57,14),('LowerArm',476,57,59,0),('Hand',578,53,27,4),('Foot',822,55,47,18)]:
        part=side+limb
        a=joints[part][2]
        rings('Joint',[[(a+u,r*cos(t*pi/10),h+r*sin(t*pi/10)) for t in range(20)] for u in (-w,w)],c)
