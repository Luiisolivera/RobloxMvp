"""Genera el aura animada de Vanica. Ejecutar con Blender y Python 3.14."""
import sys
from pathlib import Path
import base64
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "art/Bosses/Vanica/VanicaMeshData.rbxmx"

def generate(out):
    import numpy as np
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(float)
    x = (x/(n-1)*2-1)*220
    z = (1-y/(n-1))*555-25
    atlas = np.zeros((n*4,n*4,4),dtype=np.uint8)
    # Trayectorias en las mismas unidades que el modelo de Blender.
    curves = [
        ([(24,8),(87,8),(145,28),(178,70),(169,114),(152,161),(151,207),(143,265),(126,320),(100,365),(86,409),(103,454),(141,493)], 18),
        ([(109,12),(162,25),(191,66),(187,99),(169,129),(158,165)], 14),
        ([(135,127),(153,164),(158,209),(146,245),(151,279),(137,317),(115,346),(105,375)], 13),
        ([(101,348),(128,372),(145,395),(140,423),(153,448),(170,456)], 15),
        ([(70,376),(83,410),(78,439),(86,464),(108,492),(129,507)], 12),
        ([(155,210),(171,236),(176,263),(168,290),(177,311)], 9),
        ([(151,85),(140,106),(130,131),(139,155)], 8),
    ]
    def spline(points):
        p=np.array([points[0],*points,points[-1]],float)
        result=[]
        for j in range(1,len(p)-2):
            a,b,c,d=p[j-1:j+3]
            for t in np.linspace(0,1,9,endpoint=False):
                result.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
        return np.array([*result,p[-2]])
    paths=[(spline(p),w) for p,w in curves]
    for frame in range(16):
        t=frame*2*np.pi/16
        rgba=np.zeros((n,n,4),float)
        for sign in (-1,1):
            X=sign*x
            phase=t+(0 if sign<0 else 1.8)
            # La deformación se desplaza hacia arriba durante el bucle.
            xx=X+3.8*np.sin(z*.067-phase*2)+2.1*np.sin(z*.143-phase*3+X*.05)+1.2*np.sin(z*.31-phase*5)
            zz=z+2.1*np.sin(X*.14+z*.08-phase*3)
            dist=np.full(x.shape,1e4)
            for path,width in paths:
                for j in range(len(path)-1):
                    a,b=path[j],path[j+1]
                    dx,dz=b-a
                    u=np.clip(((xx-a[0])*dx+(zz-a[1])*dz)/(dx*dx+dz*dz+1e-8),0,1)
                    f=(j+u)/(len(path)-1)
                    w=width*np.maximum(.025,np.sin(np.pi*f)**.65)
                    w*=1+.21*np.sin(zz*.13-phase*2)+.13*np.sin(xx*.31+zz*.21-phase*3)
                    d=np.sqrt((xx-a[0]-u*dx)**2+(zz-a[1]-u*dz)**2)/w
                    dist=np.minimum(dist,d)
            # Bordes luminosos, centro oscuro y halo de caída suave.
            ripple=.09*np.sin(xx*.61+zz*.22-phase*5)+.055*np.sin(xx*.93-zz*.46+phase*4)
            d=dist+ripple
            core=np.clip((.88-d)*5,0,1)*.92
            rim=np.exp(-abs(d-.94)*15)
            inner=np.exp(-abs(d-.57+.15*np.sin(zz*.19-phase*3))*24)*.42
            halo=np.exp(-abs(d-.95)*2.8)*.30
            light=np.clip(rim*.91+inner+halo,0,1)
            alpha=np.clip(core+light*(1-core),0,1)
            e=np.divide(light,alpha,out=np.zeros_like(light),where=alpha>1e-5)
            rgb=np.stack([12+157*e,2+39*e,24+231*e],axis=-1)
            take=alpha>rgba[:,:,3]
            rgba[take,:3]=rgb[take]
            rgba[take,3]=alpha[take]
        rgba[:,:,:3]*=255 if False else 1
        rgba[:,:,3]*=255
        tile=np.round(rgba.clip(0,255)).astype(np.uint8)
        tile[[0,-1],:,3]=0
        tile[:,[0,-1],3]=0
        atlas[(frame//4)*n:(frame//4+1)*n,(frame%4)*n:(frame%4+1)*n]=tile
    atlas.tofile(out)

def pack(raw):
    from compression import zstd
    root=ET.parse(DATA)
    folder=root.getroot().find("Item")
    def name(item):return item.find("./Properties/string[@name='Name']").text
    for item in list(folder.findall("Item")):
        if name(item).startswith("AuraSheet"):folder.remove(item)
    refs={i.get("referent") for i in root.iter("Item")}
    def add(kind,n,value):
        ref="RBXAU"+str(len(refs))
        while ref in refs:ref+="X"
        refs.add(ref)
        item=ET.SubElement(folder,"Item",{"class":kind,"referent":ref})
        props=ET.SubElement(item,"Properties")
        ET.SubElement(props,"string",name="Name").text=n
        ET.SubElement(props,"string" if kind=="StringValue" else "int64",name="Value").text=str(value)
    payload=base64.b64encode(zstd.compress(raw,level=14)).decode()
    chunks=[payload[i:i+88000] for i in range(0,len(payload),88000)]
    for i,c in enumerate(chunks):add("StringValue",f"AuraSheet_{i}",c)
    add("IntValue","AuraSheetCount",len(chunks))
    assert zstd.decompress(base64.b64decode(payload))==raw
    root.write(DATA,encoding="utf-8")

if __name__=="__main__":
    import subprocess,tempfile
    if "--generate" in sys.argv:
        generate(sys.argv[-1])
    else:
        with tempfile.TemporaryDirectory() as tmp:
            raw=Path(tmp)/"aura.raw"
            subprocess.run(["C:/Program Files/Blender Foundation/Blender 5.3/blender.exe","-b","-t","4","--python-exit-code","1","-P",__file__,"--","--generate",str(raw)],check=True)
            pack(raw.read_bytes())
