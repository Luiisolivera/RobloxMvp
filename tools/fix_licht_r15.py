from collections import defaultdict
from build_gallery_r15 import split
from repair_gallery_r15 import write_asset
from repair_unlabeled_r15 import components

groups,decode=components("Licht")
parts=defaultdict(list)
def emit(name,poly):
    if len(poly)<3: return
    for i in range(1,len(poly)-1):
        tri=(poly[0],poly[i],poly[i+1])
        if len(set(p[:3] for p in tri))==3: parts[name].append(tri)
def cuts_arm(tri,side,sign):
    near,far=split(tri,0,sign*5.23)
    inner,hand=(near,far) if sign>0 else (far,near)
    near,far=split(inner,0,sign*3.72) if inner else ([],[])
    upper,lower=(near,far) if sign>0 else (far,near)
    emit(side+"UpperArm",upper); emit(side+"LowerArm",lower); emit(side+"Hand",hand)
def cuts_leg(tri):
    right,left=split(tri,0,0)
    for side,poly in (("Right",right),("Left",left)):
        foot,rest=split(poly,1,.65) if poly else ([],[])
        shin,thigh=split(rest,1,2.4) if rest else ([],[])
        emit(side+"Foot",foot); emit(side+"LowerLeg",shin); emit(side+"UpperLeg",thigh)
for tris in groups:
    ps=[p for tri in tris for p in tri]
    lo=[min(p[i] for p in ps) for i in range(3)]
    hi=[max(p[i] for p in ps) for i in range(3)]
    cx=(lo[0]+hi[0])/2
    if hi[1]>9.35 and abs(cx)<3.0:
        target="Head"
    elif lo[1]>8.65 and abs(cx)<2.7:
        target="Head"
    elif abs(cx)>2.6 and lo[1]>5.7 and hi[1]<9.2:
        for tri in tris: cuts_arm(tri,"Left" if cx>0 else "Right",1 if cx>0 else -1)
        continue
    elif hi[1]<5.5 and max(abs(lo[0]),abs(hi[0]))<2.5:
        for tri in tris: cuts_leg(tri)
        continue
    elif hi[1]>7.0:
        target="UpperTorso"
    else:
        target="LowerTorso"
    for tri in tris: emit(target,tri)
layout=[["LowerTorso","HumanoidRootPart","Root",0,4.65,0],
        ["UpperTorso","LowerTorso","Waist",0,5.6,0],
        ["Head","UpperTorso","Neck",0,8.8,0]]
for side,sign in (("Left",1),("Right",-1)):
    for part,parent,joint,x,y in [
        ("UpperArm","UpperTorso","Shoulder",2.0,7.45),
        ("LowerArm",side+"UpperArm","Elbow",3.72,7.45),
        ("Hand",side+"LowerArm","Wrist",5.23,7.45),
        ("UpperLeg","LowerTorso","Hip",1.0,4.65),
        ("LowerLeg",side+"UpperLeg","Knee",1.05,2.4),
        ("Foot",side+"LowerLeg","Ankle",1.05,.65)]:
        layout.append([side+part,parent,side+joint,sign*x,y,0])
write_asset("Licht",parts,layout,decode)
