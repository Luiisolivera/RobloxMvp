"""Genera los bloques del jefe y sustituye solo su estatua. Python 3.14+."""
import base64
import json
import struct
import xml.etree.ElementTree as ET
from compression import zstd
from pack_sukuna import ART, ROOT, png_rows

out = ART / 'V2'
gallery = ROOT / 'art/Galeria/GaleriaModelos.rbxmx'

def item(parent, kind, name, value=None):
    obj = ET.SubElement(parent,'Item',{'class':kind})
    props = ET.SubElement(obj,'Properties')
    ET.SubElement(props,'string',name='Name').text = name
    if value is not None:
        ET.SubElement(props,'int64' if kind=='IntValue' else 'string',name='Value').text = str(value)
    return obj

def store(folder,name,data):
    text = base64.b64encode(zstd.compress(data,level=12)).decode()
    pieces = [text[i:i+90000] for i in range(0,len(text),90000)]
    item(folder,'IntValue',name+'Count',len(pieces))
    for i,piece in enumerate(pieces):
        item(folder,'StringValue',f'{name}_{i}',piece)
    print(name,len(data),len(text))

def export(tree,path):
    for i,node in enumerate(tree.iter('Item')):
        node.set('referent','RBX'+str(i))
    tree.write(path,encoding='utf-8')

def read_model():
    raw = (out/'Sukuna.glb').read_bytes()
    length, = struct.unpack_from('<I',raw,12)
    doc = json.loads(raw[20:20+length])
    def view(i):
        v = doc['bufferViews'][i]
        assert 'byteStride' not in v
        start = 28+length+v.get('byteOffset',0)
        return raw[start:start+v['byteLength']]
    def read(i):
        a = doc['accessors'][i]
        assert not a.get('byteOffset')
        fmt = {5126:'f',5123:'H',5125:'I'}[a['componentType']]
        fmt *= {'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        return list(struct.iter_unpack('<'+fmt,view(a['bufferView'])))
    png = view(doc['images'][0]['bufferView'])
    rgb = b''.join(png_rows(png,1024))
    assert len(rgb)==1024*1024*3 and len(set(rgb))>128
    atlas = bytearray(b'\xff'*(1024*1024*4))
    for i in range(3):
        atlas[i::4] = rgb[i::3]
    parts = {}
    for node in doc['nodes']:
        assert not {'matrix','rotation','scale','children'}.intersection(node)
        prim, = doc['meshes'][node['mesh']]['primitives']
        attr = prim['attributes']
        vertices = []
        for xyz,uv in zip(read(attr['POSITION']),read(attr['TEXCOORD_0']),strict=True):
            p = tuple(a+b for a,b in zip(xyz,node['translation']))
            assert all(0<=v<=1 for v in uv)
            vertices.append((*p,*uv))
        indices = [i for i, in read(prim['indices'])]
        assert len(indices)%3==0 and max(indices)<len(vertices)
        parts[node['name']] = [vertices[i] for i in indices]
    assert set(parts)=={'Torso','Head','LeftArm','RightArm','LeftLeg','RightLeg'}
    return parts,atlas

def mesh_blob(points,vertex,fmt):
    lookup,indices = {},[]
    for p in points:
        key = vertex(*p)
        indices.append(lookup.setdefault(key,len(lookup)))
    for i in range(0,len(indices),3):
        assert len(set(indices[i:i+3]))==3
    return (struct.pack('<'+fmt*2,len(lookup),len(indices))+b''.join(lookup)
            +struct.pack('<'+str(len(indices))+fmt,*indices))

def package():
    parts,atlas = read_model()
    # El jefe mira hacia -Z. La cámara de la galería está en +Z.
    def combat(x,y,z,u,v):
        return struct.pack('<hhhHH',round(-x*1000),round(y*1000),round(-z*1000),
                           round(u*32768),round(v*32768))
    preview = ET.ElementTree(ET.Element('roblox',version='4'))
    folder = item(preview.getroot(),'Folder','SukunaPreview')
    for name,points in parts.items():
        store(folder,name,mesh_blob(points,combat,'H'))
    tree = ET.parse(gallery)
    parent = tree.getroot().find('Item')
    assert parent.find('Properties/string').text=='GaleriaModelos'
    for old in parent.findall('Item'):
        if old.find('Properties/string').text=='Sukuna':
            parent.remove(old)
    statue = item(parent,'Folder','Sukuna')
    store(statue,'Atlas',atlas)
    points = sum(parts.values(),[])
    low,high = [[fn(p[i] for p in points) for i in range(3)] for fn in (min,max)]
    scale = 12/(high[1]-low[1])
    def display(x,y,z,u,v):
        return struct.pack('<5f',(x-(low[0]+high[0])/2)*scale,(y-low[1])*scale,
                           (z-(low[2]+high[2])/2)*scale,u,v)
    batches = [points[i:i+18000] for i in range(0,len(points),18000)]
    item(statue,'IntValue','MeshCount',len(batches))
    for i,batch in enumerate(batches):
        store(statue,'Mesh'+str(i),mesh_blob(batch,display,'I'))
    print('Triángulos:',len(points)//3,'Altura:',high[1]-low[1])
    export(preview,out/'SukunaPreview.rbxmx')
    export(tree,gallery)

if __name__=='__main__':
    package()
