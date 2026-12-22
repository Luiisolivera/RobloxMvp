"""Empaqueta los datos del GLB para una prueba local en Studio. Python 3.14+."""
import base64
import json
import struct
import sys
import xml.etree.ElementTree as ET
import zlib
from compression import zstd
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art/Sukuna"
NAMES = ["LeftLeg", "RightLeg", "LeftArm", "RightArm", "Head", "Halo", "Torso"]


def png_rows(data, size=1254):
    # Decodificar los texeles RGB sin depender de Pillow.
    assert data[12:16] == b'IHDR' and struct.unpack_from(">IIBBBBB", data, 16) == (size,size,8,2,0,0,0)
    i, blocks = 8, []
    while i < len(data):
        length, kind = struct.unpack_from(">I4s", data, i)
        if kind == b'IDAT':
            blocks.append(data[i+8:i+8+length])
        i += 12 + length
    raw = zlib.decompress(b''.join(blocks))
    stride = size * 3
    assert len(raw) == (stride + 1) * size
    prev = bytes(stride)
    for start in range(0, len(raw), stride+1):
        f = raw[start]
        row = bytearray(raw[start+1:start+stride+1])
        for x in range(stride):
            a, b, c = row[x-3] if x>=3 else 0, prev[x], prev[x-3] if x>=3 else 0
            if f==4:
                p = a+b-c
                pa,pb,pc = abs(p-a),abs(p-b),abs(p-c)
                delta = a if pa<=min(pb,pc) else b if pb<=pc else c
            else:
                delta = (0,a,b,(a+b)//2)[f]
            row[x] = (row[x]+delta)&255
        yield row
        prev = row


def package():
    raw = (ART/'Sukuna.glb').read_bytes()
    length = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+length])
    data = raw[28+length:]

    def view(i):
        v = doc['bufferViews'][i]
        start = v.get('byteOffset',0)
        return data[start:start+v['byteLength']]

    def read(i):
        a = doc['accessors'][i]
        fmt = {5126:'f',5123:'H',5125:'I'}[a['componentType']]
        fmt *= {'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        return list(struct.iter_unpack('<'+fmt,view(a['bufferView'])))

    rows = list(png_rows(view(doc['images'][0]['bufferView'])))
    # Conservar 1:1 solo los rectángulos que usan las UV y reservar una fila de colores.
    atlas = bytearray(1024*1024*4)
    regions = [(100,50,575,640,0,0),(735,50,1170,640,480,0),
               (48,700,218,1130,0,591),(370,700,555,1130,176,591)]
    for x0,y0,x1,y1,ox,oy in regions:
        for y in range(y0,y1):
            start = ((oy+y-y0)*1024+ox)*4
            end = start+(x1-x0)*4
            for c in range(3):
                atlas[start+c:end:4]=rows[y][x0*3+c:x1*3:3]
            atlas[start+3:end:4]=bytes([255])*(x1-x0)

    def uv(u,v):
        x,y = u*1254,v*1254
        for x0,y0,x1,y1,ox,oy in regions:
            if x0<=x<x1 and y0<=y<y1:
                return round((x-x0+ox)*32),round((y-y0+oy)*32)
        raise ValueError((x,y))

    def plain(i):
        color = doc['materials'][i]['name'][:6]
        x,y = 400+(i%20)*30,620+(i//20)*30
        pixel = bytes.fromhex(color)+bytes([255])
        for row in range(y-14,y+14):
            pos = (row*1024+x-14)*4
            atlas[pos:pos+112] = pixel*28
        return x*32,y*32

    root = ET.Element('roblox',version='4')
    folder = ET.SubElement(root,'Item',{'class':'Folder','referent':'RBX0'})
    ET.SubElement(ET.SubElement(folder,'Properties'),'string',name='Name').text='SukunaPreview'
    def store(name,blob):
        text = base64.b64encode(zstd.compress(blob,level=12)).decode()
        for n in range(0,len(text),100000):
            tag = name+str(n//100000)
            it = ET.SubElement(folder,'Item',{'class':'StringValue','referent':'RBX'+tag})
            props = ET.SubElement(it,'Properties')
            ET.SubElement(props,'string',name='Name').text=tag
            ET.SubElement(props,'string',name='Value').text=text[n:n+100000]
        print(name, len(text))
        return (len(text)+99999)//100000

    def visit(n,offset):
        node = doc['nodes'][n]
        assert 'rotation' not in node and 'matrix' not in node
        pos = [a+b for a,b in zip(offset,node.get('translation',[0]*3))]
        for child in node.get('children',[]):
            visit(child,pos)
        if 'mesh' not in node:
            return
        mesh = doc['meshes'][node['mesh']]
        scale = node.get('scale',[1]*3)
        vertices,indices = {},[]
        for prim in mesh['primitives']:
            attr = prim['attributes']
            mi = prim['material']
            painted = 'baseColorTexture' in doc['materials'][mi]['pbrMetallicRoughness']
            coords = read(attr['TEXCOORD_0']) if painted else None
            ids = []
            for k,p in enumerate(read(attr['POSITION'])):
                xyz = [round(1000*(p[j]*scale[j]+pos[j])*(-1 if j!=1 else 1)) for j in range(3)]
                st = uv(*coords[k]) if painted else plain(mi)
                key = struct.pack('<hhhHH',*xyz,*st)
                ids.append(vertices.setdefault(key,len(vertices)))
            for idx, in read(prim['indices']):
                indices.append(ids[idx])
        assert len(indices)%3==0
        block = struct.pack('<HH',len(vertices),len(indices))+b''.join(vertices)+struct.pack('<'+'H'*len(indices),*indices)
        assert store(NAMES[node['mesh']],block)==1

    for n in doc['scenes'][0]['nodes']:
        visit(n,[0,0,0])
    count = store('Atlas',atlas)
    ET.SubElement(ET.SubElement(folder,'Item',{'class':'IntValue','referent':'RBXCount'}),'Properties')
    props = folder[-1].find('Properties')
    ET.SubElement(props,'string',name='Name').text='AtlasCount'
    ET.SubElement(props,'int64',name='Value').text=str(count)
    ET.ElementTree(root).write(ART/'SukunaPreview.rbxmx',encoding='utf-8')


if __name__=='__main__':
    if '--place' in sys.argv:
        place = (ROOT/'SalvandoDimensiones_Offline.rbxlx').read_text(encoding='utf-8')
        key = '<string name="Name">SukunaPreview</string>'
        assert place.count(key)==1
        place = place.replace(key,'<string name="Name">SukunaPreviewAuto</string>')
        (ART/'Sukuna_Prueba.rbxlx').write_text(place,encoding='utf-8')
    else:
        package()
