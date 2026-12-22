"""Comparar la escena, el FBX y los datos que consume la galería."""
import bpy, json, base64, zstandard, struct
import xml.etree.ElementTree as ET
import numpy as np
from pathlib import Path
D=Path(__file__).resolve().parents[1]/'art/Bosses/Zenon'
assert bpy.app.background
def check():
    scene=bpy.context.scene
    scene.frame_set(1)
    rig,=[o for o in scene.objects if o.type=='ARMATURE']
    meshes=[o for o in scene.objects if o.type=='MESH']
    expected={'Head','Torso','Left Leg','Right Leg','Left Arm','Right Arm'}
    print('BONES',list(rig.data.bones.keys()))
    assert set(rig.data.bones.keys())==expected|{'HumanoidRootPart'}
    assert len(meshes)==20 and expected<=set(o.name for o in meshes)
    result={}
    for o in meshes:
        assert o.find_armature()==rig and o.data.uv_layers.active
        for v in o.data.vertices:
            weights=[g for g in v.groups if g.weight>0]
            assert len(weights)==1 and weights[0].weight==1
        obj=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
        a=np.array([obj.matrix_world@v.co for v in obj.data.vertices])
        result[o.name]=np.array([a.min(0),a.max(0)])
    total=np.array(list(result.values()))
    print('BOUNDS',total.min((0,1)),total.max((0,1)))
    m=meshes[0].data.materials[0]
    texture=next(n.image for n in m.node_tree.nodes if n.type=='TEX_IMAGE')
    print('TEXTURE',texture.filepath,texture.size[:],bool(texture.packed_file))
    assert tuple(texture.size)==(1024,1024)
    return result
bpy.ops.wm.open_mainfile(filepath=str(D/'Zenon_R6.blend'))
ref=check()
assert len(bpy.context.scene.timeline_markers)==8
folder=ET.parse(D/'ZenonMeshData.rbxmx').getroot().find('Item')
def property_value(x,name):return x.find(f"./Properties/*[@name='{name}']").text
values={property_value(i,'Name'):property_value(i,'Value') for i in folder.findall('Item')}
def decode(key):
    data=''.join(values[key+'_'+str(n)] for n in range(int(values[key+'Count'])))
    return zstandard.ZstdDecompressor().decompress(base64.b64decode(data))
assert len(decode('Atlas'))==4194304
rigmap=json.loads(values['RigMap'])
assert len(rigmap['parts'])==int(values['MeshCount'])==20
for i,(name,bone) in enumerate(rigmap['parts']):
    data=decode('Mesh'+str(i))
    nv,ni=struct.unpack_from('<II',data)
    a=np.frombuffer(data,'<f4',count=nv*5,offset=8).reshape(-1,5)
    assert np.all(np.isfinite(a)) and a[:,3:].min()>=0 and a[:,3:].max()<=1
    ids=np.frombuffer(data,'<u4',offset=8+nv*20)
    assert len(ids)==ni and ids.max()<nv and ni%3==0
    xyz=a[:,[0,2,1]]*[1,-1,1]
    assert np.allclose(ref[name],[xyz.min(0),xyz.max(0)])
    assert bpy.data.objects[name].vertex_groups[0].name==bone
print('Gallery OK')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(D/'Zenon_R6.fbx'),use_anim=False)
actual=check()
err=max(abs(ref[k]-actual[k]).max() for k in ref)
print('MAX ERROR',err)
assert err<.0001
