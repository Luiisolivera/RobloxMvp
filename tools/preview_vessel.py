"""Escena local de prueba de las dos referencias, sin conexión al lugar publicado."""
from pathlib import Path
import sys
fox="--fox" in sys.argv
import json
import xml.etree.ElementTree as ET

root=ET.Element('roblox',version='4')
def add(parent,cls,name,source=None):
    item=ET.SubElement(parent,'Item',{'class':cls})
    p=ET.SubElement(item,'Properties')
    ET.SubElement(p,'string',name='Name').text=name
    if source:ET.SubElement(p,'ProtectedString',name='Source').text=source
    return item
rs=add(root,'ReplicatedStorage','ReplicatedStorage')
assets=add(rs,'Folder','Assets')
ss=add(root,'ServerScriptService','ServerScriptService')
for category,name in ([('Characters','NAR_FoxyNinja')] if fox else [('Characters','BC_AntiMagic'),('Skins','BC_AntiMagic')]):
    folder='NAR_FoxNinja' if fox else ('BC_AntiMagic' if category=='Characters' else 'BC_AntiMagic')
    base=Path('art')/category/folder
    target=add(add(assets,'Folder',category),'Folder',folder)
    meshFolder='NAR_FoxyNinja' if fox else ('BC_AntiMagic' if category=='Characters' else 'BC_AntiMagicCloak')
    target.append(ET.parse(base/(meshFolder+'MeshData.rbxmx')).getroot()[0])
    clips=json.loads((base/'.preview/clips.json').read_text())
    for key,n in [('AgileStride',24),('NinjaSprint',16)]:
        clips[key]=clips[key][:n]
    clipFolder=add(add(add(assets,'Folder',category),'Folder',folder),'Folder','GalleryClips')
    for key in ['AgileStride','NinjaSprint']:
        ET.SubElement(add(clipFolder,'StringValue',key)[0],'string',name='Value').text=json.dumps(clips[key])
add(add(add(rs,'Folder','Shared'),'Folder','Configs'),'ModuleScript','GalleryConfig',Path('src/shared/Configs/GalleryConfig.luau').read_text(encoding='utf8'))
for module in ['R15Builder','GalleryMeshes']:
    add(ss,'ModuleScript',module,Path('src/server/Maps/Gallery/'+module+'.luau').read_text(encoding='utf8'))
add(ss,'Script','RigPreview','''local loader=require(script.Parent.GalleryMeshes)
for i,id in {"BC_AntiMagic","BC_AntiMagic_Cloak"} do
 local m=assert(loader.Get(id),loader.GetLastError(id))
 m.Parent=workspace
 m:PivotTo(CFrame.new((i-1.5)*6,5,0)*CFrame.Angles(0,math.pi,0))
 local motors={}
 for _,j in m:GetDescendants() do
  if j:IsA("Motor6D") then
   assert(((j.Part0.CFrame*j.C0).Position-(j.Part1.CFrame*j.C1).Position).Magnitude<0.001)
   table.insert(motors,{joint=j,base=j.C0})
  end
 end
 assert(#motors==15)
 print("Vessel R15 OK",id,#motors,m:GetExtentsSize())
 local clips=game.HttpService:JSONDecode(script.Parent[id].Value)
 local start=time()
 game:GetService("RunService").Heartbeat:Connect(function()
  local t=(time()-start)%10
  local clip=if t<4 then clips.AgileStride else clips.NinjaSprint
  local frame=clip[1+math.floor(t*24)%#clip]
  for _,pair in motors do
   local j=pair.joint
   local delta=CFrame.new(table.unpack(frame[j.Part1.Name]))
   if j.Name=="Root" then delta=CFrame.new(table.unpack(frame.HumanoidRootPart))*delta end
   j.C0=if t>=8 then pair.base else pair.base*delta
  end
 end)
end''')
add(add(add(root,'StarterPlayer','StarterPlayer'),'StarterPlayerScripts','StarterPlayerScripts'),'LocalScript','PreviewCamera','''game:GetService("RunService").RenderStepped:Connect(function()
 local c=workspace.CurrentCamera
 c.CameraType=Enum.CameraType.Scriptable
 c.FieldOfView=32
 local target=Vector3.new(0,5.7,0)
 local offset=if time()%12<8 then Vector3.new(3,3,14) else Vector3.new(42,58,42).Unit*18
 c.CFrame=CFrame.lookAt(target+offset,target)
end)''')
out=Path('art/Characters/JJK_Vessel/R15Preview.rbxlx')
if fox:
    out=base/'FoxPreview.rbxlx'
    for prop in root.iter('ProtectedString'):
        prop.text=prop.text.replace('{"BC_AntiMagic","BC_AntiMagic_Cloak"}','{"NAR_FoxNinja"}').replace('(i-1.5)*6','0').replace('Vessel R15 OK','Fox R15 OK').replace('Vector3.new(3,3,14)','Vector3.new(4,3,13)').replace('Unit*18','Unit*14')
ET.ElementTree(root).write(out,encoding='utf-8')

