"""Empaqueta la geometría de build_antimagic_alter.py para GalleryMeshes (Python 3.14)."""
from pathlib import Path
from compression import zstd
from PIL import Image
import base64, struct, json
import xml.etree.ElementTree as ET

name='BC_AntiMagic_AlterForm'
base=Path(__file__).resolve().parents[1]/'art'/'Skins'/name
cache=base/'.preview'
data=json.loads((cache/'geometry.json').read_text())
root=ET.Element('roblox',version='4')
folder=ET.SubElement(root,'Item',{'class':'Folder'})
ET.SubElement(ET.SubElement(folder,'Properties'),'string',name='Name').text=name+'MeshData'

def value(name,v):
    integer=isinstance(v,int)
    item=ET.SubElement(folder,'Item',{'class':'IntValue' if integer else 'StringValue'})
    props=ET.SubElement(item,'Properties')
    ET.SubElement(props,'string',name='Name').text=name
    ET.SubElement(props,'int' if integer else 'string',name='Value').text=str(v)

def pack(key,b):
    encoded=base64.b64encode(zstd.compress(b,level=9)).decode()
    assert zstd.decompress(base64.b64decode(encoded))==b
    chunks=[encoded[i:i+90000] for i in range(0,len(encoded),90000)]
    value(key+'Count',len(chunks))
    for i,v in enumerate(chunks):value(key+'_'+str(i),v)

assert len(data)==15
value('MeshCount',len(data))
rig=[]
pack('Atlas',Image.open(base/(name+'Atlas.png')).convert('RGBA').tobytes())
for i,(key,item) in enumerate(data.items()):
    # glTF mira a +Z. En Roblox el frente local de la raíz es -Z.
    vs=[(-x,y,-z,u,v) for x,y,z,u,v in item.pop('vertices')]
    item['pivot'][0]*=-1
    item['pivot'][2]*=-1
    ids=item.pop('indices')
    assert max(ids)<len(vs) and len(ids)%3==0
    assert item['parent'] in data or item['parent']=='HumanoidRootPart'
    rig.append(dict(name=key,**item))
    pack('Mesh'+str(i),struct.pack('<II',len(vs),len(ids))+b''.join(struct.pack('<5f',*p) for p in vs)+struct.pack(f'<{len(ids)}I',*ids))
    print(key,len(ids)//3)
value('Rig',json.dumps(rig))

clips=json.loads((cache/'clips.json').read_text())
sub=ET.SubElement(folder,'Item',{'class':'Folder'})
ET.SubElement(ET.SubElement(sub,'Properties'),'string',name='Name').text='GalleryClips'
for key,frames in clips.items():
    assert all(set(f)=={r['motor'] for r in rig} for f in frames)
    prop=ET.SubElement(ET.SubElement(sub,'Item',{'class':'StringValue'}),'Properties')
    ET.SubElement(prop,'string',name='Name').text=key
    ET.SubElement(prop,'string',name='Value').text=json.dumps(frames,separators=(',',':'))
ET.ElementTree(root).write(base/(name+'MeshData.rbxmx'),encoding='utf-8')
for label in ['Walk_Agile','Run_Ninja']:
    frames=[Image.open(p).convert('RGB') for p in sorted(cache.glob(label+'*.png'))]
    frames[0].save(base/(label+'.gif'),save_all=True,append_images=frames[1:],duration=([70,60,70]*7)[:len(frames)],loop=0)

