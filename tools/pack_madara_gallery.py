"""Solo añade o actualiza la carpeta Madara. Python 3.14."""
from pathlib import Path
import json, struct, base64, xml.etree.ElementTree as ET
from compression import zstd
root=Path(__file__).resolve().parents[1]
out=root/'art/Personajes/Madara/Fase3'
path=root/'art/Galeria/GaleriaModelos.rbxmx'
tree=ET.parse(path)
def name(n):return n.find("./Properties/string[@name='Name']").text
parent=tree.getroot().find('Item')
assert name(parent)=='GaleriaModelos'
def item(p,c,n,v=None):
    node=ET.SubElement(p,'Item',{'class':c})
    props=ET.SubElement(node,'Properties')
    ET.SubElement(props,'string',name='Name').text=n
    if v!=None:ET.SubElement(props,'int64' if c=='IntValue' else 'string',name='Value').text=str(v)
    return node
def encode(n,data):
    payload=base64.b64encode(zstd.compress(data,level=14)).decode()
    assert zstd.decompress(base64.b64decode(payload))==data
    chunks=[payload[i:i+88000] for i in range(0,len(payload),88000)]
    for j,c in enumerate(chunks):item(folder,'StringValue',n+'_'+str(j),c)
    item(folder,'IntValue',n+'Count',len(chunks))
old={name(n):ET.tostring(n) for n in parent.findall('Item') if name(n)!='Madara'}
for n in parent.findall('Item'):
    if name(n)=='Madara':parent.remove(n)
folder=item(parent,'Folder','Madara')
tri=json.loads((out/'Vista.json').read_text())
assert len(tri)==19610
colors=list(dict.fromkeys(c for c,t in tri))
assert len(colors)<=64
atlas=bytearray(1024*1024*4)
for i,c in enumerate(colors):
    row=(bytes.fromhex(c)+b'\xff')*128
    for y in range(128):
        j=((i//8*128+y)*1024+i%8*128)*4
        atlas[j:j+512]=row
encode('Atlas',atlas)
for fx in ('Cristales','Particulas','Aura','Aparicion'):
    data=(out/'VFX'/(fx+'.rgba')).read_bytes()
    assert len(data)==192**2*4
    encode(fx,data)
points=[p for c,t in tri for p in t]
lo=list(map(min,zip(*points)));hi=list(map(max,zip(*points)))
scale=12/(hi[1]-lo[1]);ox,oz=(hi[0]+lo[0])/2,(hi[2]+lo[2])/2
for k,i in enumerate(range(0,len(tri),5400)):
    vs={};idx=[]
    for col,face in tri[i:i+5400]:
        c=colors.index(col)
        for x,y,z in face:
            v=struct.pack('<5f',(x-ox)*scale,(y-lo[1])*scale,(z-oz)*scale,(c%8+.5)/8,(c//8+.5)/8)
            idx.append(vs.setdefault(v,len(vs)))
    assert max(idx)<len(vs) and all(len(set(idx[j:j+3]))==3 for j in range(0,len(idx),3))
    encode('Mesh'+str(k),struct.pack('<II',len(vs),len(idx))+b''.join(vs)+struct.pack('<%dI'%len(idx),*idx))
item(folder,'IntValue','MeshCount',k+1)
for i,n in enumerate(folder.iter('Item')):n.set('referent','RBXMADARA'+str(i))
assert old=={name(n):ET.tostring(n) for n in parent.findall('Item') if name(n)!='Madara'}
assert len(set(n.get('referent') for n in tree.iter('Item')))==len(list(tree.iter('Item')))
tree.write(path,encoding='utf-8')
rbx=ET.Element('roblox',version='4')
rbx.append(folder)
ET.ElementTree(rbx).write(out/'MadaraGaleria.rbxmx',encoding='utf-8')
print(list(old),len(tri),k+1,'mallas, 12 studs;',len(ET.tostring(folder)),'bytes')
