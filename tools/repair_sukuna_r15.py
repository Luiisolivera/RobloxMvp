"""Repara Sukuna desde los nodos originales del GLB."""
from collections import defaultdict
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
import pack_sukuna_v2 as source
from build_gallery_r15 import ROOT,read,split
from repair_gallery_r15 import write_asset
source.out=ROOT/"art/Bosses/Sukuna/V2"
nodes,_=source.read_model()
allp=sum(nodes.values(),[])
lo=[min(p[i] for p in allp) for i in range(3)]
hi=[max(p[i] for p in allp) for i in range(3)]
scale=12/(hi[1]-lo[1])
def convert(p):
    x,y,z=p[:3]
    return ((x-(lo[0]+hi[0])/2)*scale,(y-lo[1])*scale,(z-(lo[2]+hi[2])/2)*scale,*p[3:])
def point(x,y,z): return list(convert((x,y,z))[:3])
parts=defaultdict(list)
def emit(name,poly):
    if len(poly)<3: return
    for i in range(1,len(poly)-1):
        tri=[convert(p) for p in (poly[0],poly[i],poly[i+1])]
        if len(set(p[:3] for p in tri))==3: parts[name].append(tri)
for node,points in nodes.items():
    for i in range(0,len(points),3):
        tri=points[i:i+3]
        if node=="Head": emit("Head",tri)
        elif node=="Torso":
            low,high=split(tri,1,3.13)
            emit("LowerTorso",low); emit("UpperTorso",high)
        elif node.endswith("Leg"):
            side=node[:-3]
            low,rest=split(tri,1,.48)
            middle,high=split(rest,1,1.30) if rest else ([],[])
            emit(side+"Foot",low); emit(side+"LowerLeg",middle); emit(side+"UpperLeg",high)
        elif node.endswith("Arm"):
            side=node[:-3]; sign=1 if side=="Left" else -1
            # Los planos se miden desde el hombro hasta el extremo de la mano.
            near,far=split(tri,0,sign*2.65)
            inside,hand=(near,far) if sign>0 else (far,near)
            near,far=split(inside,0,sign*1.95) if inside else ([],[])
            upper,lower=(near,far) if sign>0 else (far,near)
            emit(side+"UpperArm",upper); emit(side+"LowerArm",lower); emit(side+"Hand",hand)
layout=[["LowerTorso","HumanoidRootPart","Root",*point(0,2.64,0)],
        ["UpperTorso","LowerTorso","Waist",*point(0,3.13,0)],
        ["Head","UpperTorso","Neck",*point(0,4.65,0)]]
for side,sign in (("Left",1),("Right",-1)):
    for part,parent,joint,x,y in [
        ("UpperArm","UpperTorso","Shoulder",.94,4.18),
        ("LowerArm",side+"UpperArm","Elbow",1.95,4.13),
        ("Hand",side+"LowerArm","Wrist",2.65,4.1),
        ("UpperLeg","LowerTorso","Hip",.75,2.64),
        ("LowerLeg",side+"UpperLeg","Knee",.77,1.30),
        ("Foot",side+"LowerLeg","Ankle",.77,.48)]:
        layout.append([side+part,parent,side+joint,*point(sign*x,y,0)])
write_asset("Sukuna",parts,layout,read(ROOT/"art/Bosses/Sukuna/SukunaMeshData.rbxmx"))
print("Sukuna", {k:len(v) for k,v in parts.items()})
