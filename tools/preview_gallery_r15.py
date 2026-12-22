"""Muestra la geometría y las poses R15 generadas en una lámina de revisión."""
import base64
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zlib


ROOT=Path(__file__).resolve().parents[1]
PYTHON=os.getenv("BLENDER_PYTHON","C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe")
NAMES=["Fana","Hidan","Kimimaro"]

def prepare(tmp, source=False):
    from compression import zstd
    for name in NAMES:
        root=ET.parse(ROOT/(f"art/Bosses/{name}/{name}MeshData.rbxmx" if source else f"art/Bosses/{name}/R15/{name}R15MeshData.rbxmx"))
        vals={i.find("./Properties/string[@name='Name']").text:i.find("./Properties/string[@name='Value']").text or ""
              for i in root.findall(".//Item") if i.get("class")=="StringValue"}
        def decode(key):
            return zstd.decompress(base64.b64decode("".join(vals[f"{key}_{i}"] for i in range(sum(k.startswith(key+"_") for k in vals)))))
        (tmp/f"{name}.atlas").write_bytes(decode("Atlas"))
        layout=[["UpperTorso","HumanoidRootPart","Waist",0,0,0]] if source else json.loads(vals["R15"])
        parts=["UpperTorso"]*sum(k.startswith("Mesh") and k.endswith("_0") for k in vals) if source else json.loads(vals["Parts"])
        (tmp/f"{name}.json").write_text(json.dumps([layout,parts]))
        for i in range(len(parts)): (tmp/f"{name}.{i}").write_bytes(decode(f"Mesh{i}"))

def png(path,pixels):
    import numpy as np
    height,width,_=pixels.shape
    def chunk(tag,data):
        return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data)&0xffffffff)
    raw=b"".join(b"\0"+row.tobytes() for row in pixels.astype(np.uint8))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",width,height,8,2,0,0,0))
                     +chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))

def render(tmp,dest):
    import numpy as np
    W,H=330,440
    
    names=json.loads((tmp/"names.json").read_text())
    cols=1 if (tmp/"source").exists() else 2
    sheet=np.full((H*len(names),W*cols,3),[22,26,37],np.uint8)
    for row,name in enumerate(names):
        layout,parts=json.loads((tmp/f"{name}.json").read_text())
        atlas=np.fromfile(tmp/f"{name}.atlas",dtype=np.uint8).reshape(1024,1024,4)
        batches=[]
        for i,part in enumerate(parts):
            raw=(tmp/f"{name}.{i}").read_bytes()
            nv,ni=struct.unpack_from("<II",raw)
            points=np.frombuffer(raw,dtype="<f4",count=nv*5,offset=8).reshape(-1,5).copy()
            idx=np.frombuffer(raw,dtype="<u4",count=ni,offset=8+nv*20).reshape(-1,3)
            batches.append((part,points,idx))
        allp=np.concatenate([p[:,:3] for _,p,_ in batches])
        low,high=allp.min(0),allp.max(0)
        center=(low+high)/2
        scale=min((W-38)/(high[0]-low[0]),(H-34)/(high[1]-low[1]))
        for col in range(cols):
            canvas=np.full((H,W,3),[22,26,37],np.uint8)
            depth=np.full((H,W),np.inf)
            transforms={"HumanoidRootPart":(np.eye(3),np.zeros(3))}
            for part,parent,joint,x,y,z in layout:
                pivot=np.array([x,y,z])
                sign=1 if part.startswith("Left") else -1
                angle=0.
                if col:
                    if joint.endswith("Hip"): angle=sign*.48
                    elif joint.endswith("Knee"): angle=-.38 if sign==1 else .05
                    elif joint.endswith("Shoulder"): angle=-sign*.36
                    elif joint.endswith("Elbow"): angle=.30
                c,s=np.cos(angle),np.sin(angle)
                rot=np.array([[1,0,0],[0,c,-s],[0,s,c]])
                if name in {"Fana","Sukuna","Pain","Licht","DemonioBlanco"} and joint.endswith("Shoulder"):
                    down=-sign*1.4
                    cd,sd=np.cos(down),np.sin(down)
                    rot=rot@np.array([[cd,-sd,0],[sd,cd,0],[0,0,1]])
                pr,pt=transforms[parent]
                transforms[part]=(pr@rot,pr@(pivot-rot@pivot)+pt)
            yaw=.28 if col else 0.
            c,s=np.cos(yaw),np.sin(yaw)
            view=np.array([[c,0,s],[0,1,0],[-s,0,c]])
            for part,points,indices in batches:
                rot,trans=transforms[part]
                xyz=(points[:,:3]@rot.T+trans-center)@view.T
                if name=="Sukuna":
                    xyz[:,0] *= -1
                else:
                    xyz[:,2] *= -1
                xy=np.column_stack((W/2+xyz[:,0]*scale,H/2-xyz[:,1]*scale))
                for ids in indices:
                    p=xy[ids]; v=xyz[ids]; uv=points[ids,3:]
                    x0=max(0,int(np.floor(p[:,0].min()))); x1=min(W-1,int(np.ceil(p[:,0].max())))
                    y0=max(0,int(np.floor(p[:,1].min()))); y1=min(H-1,int(np.ceil(p[:,1].max())))
                    if x0>x1 or y0>y1: continue
                    a,b,c=p
                    den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
                    if abs(den)<1e-7: continue
                    yy,xx=np.mgrid[y0:y1+1,x0:x1+1]
                    u=((b[1]-c[1])*(xx+.5-c[0])+(c[0]-b[0])*(yy+.5-c[1]))/den
                    w=((c[1]-a[1])*(xx+.5-c[0])+(a[0]-c[0])*(yy+.5-c[1]))/den
                    t=1-u-w
                    zz=u*v[0,2]+w*v[1,2]+t*v[2,2]
                    mask=(u>=0)&(w>=0)&(t>=0)&(zz<depth[y0:y1+1,x0:x1+1])
                    if not mask.any(): continue
                    tex=u[mask,None]*uv[0]+w[mask,None]*uv[1]+t[mask,None]*uv[2]
                    tx=np.clip((tex[:,0]*1024).astype(int),0,1023)
                    ty=np.clip(((1-tex[:,1] if name=="Sukuna" else tex[:,1])*1024).astype(int),0,1023)
                    normal=np.cross(v[1]-v[0],v[2]-v[0])
                    shade=.62+.38*abs(float(normal@np.array([.25,.65,-.72])))/(np.linalg.norm(normal)+1e-12)
                    canvas[y0:y1+1,x0:x1+1][mask]=np.clip(atlas[ty,tx,:3]*shade,0,255).astype(np.uint8)
                    depth[y0:y1+1,x0:x1+1][mask]=zz[mask]
            sheet[row*H:(row+1)*H,col*W:(col+1)*W]=canvas
    dest.parent.mkdir(parents=True,exist_ok=True)
    png(dest,sheet)

if __name__=="__main__":
    if len(sys.argv)>1 and sys.argv[1]=="--render":
        render(Path(sys.argv[2]),Path(sys.argv[3]))
    else:
        with tempfile.TemporaryDirectory() as d:
            tmp=Path(d)
            source="--source" in sys.argv
            if "--names" in sys.argv:
                NAMES[:]=sys.argv[sys.argv.index("--names")+1:]
            if source: NAMES[:]=["Sukuna","Pain","Licht","Zenon","Kakuzu","Deidara","Hidan","Kimimaro","Fana"]
            if source: (tmp/"source").touch()
            (tmp/"names.json").write_text(json.dumps(NAMES))
            prepare(tmp,source)
            subprocess.run([PYTHON,__file__,"--render",str(tmp),str(ROOT/("docs/previews/Source_Review.png" if source else "docs/previews/R15_Progress.png"))],check=True)


