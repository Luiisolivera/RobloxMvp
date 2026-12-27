"""Prueba local de Elegido del Viento con los módulos de galería."""
from pathlib import Path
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
name="BC_WindSpirit"
base=Path("art/Characters")/name
add(add(assets,"Folder","Characters"),"Folder",name).append(ET.parse(base/(name+"MeshData.rbxmx")).getroot()[0])
add(add(add(rs,'Folder','Shared'),'Folder','Configs'),'ModuleScript','GalleryConfig',Path('src/shared/Configs/GalleryConfig.luau').read_text(encoding='utf8'))
for module in ['R15Builder','GalleryMeshes','R15Playback']:
    add(ss,'ModuleScript',module,Path('src/server/Maps/Gallery/'+module+'.luau').read_text(encoding='utf8'))
add(ss,"Script","RigPreview",'''--!strict
local m=assert(require(script.Parent.R15Builder).Create("BC_WindSpirit"))
m.Parent=workspace
m:PivotTo(CFrame.new(0,5,0)*CFrame.Angles(0,math.pi,0))
local count=0
for _,j in m:GetDescendants() do
 if j:IsA("Motor6D") then
  assert(((j.Part0.CFrame*j.C0).Position-(j.Part1.CFrame*j.C1).Position).Magnitude<0.001)
  count+=1
 end
end
assert(count==15)
print("WindSpirit R15 OK",count,m:GetExtentsSize())
local playback=require(script.Parent.R15Playback).Start(m,print)
while task.wait(4) do playback.Next() end
''')
add(add(add(root,'StarterPlayer','StarterPlayer'),'StarterPlayerScripts','StarterPlayerScripts'),'LocalScript','PreviewCamera','''--!strict
game:GetService("RunService").RenderStepped:Connect(function()
 local c=workspace.CurrentCamera
 c.CameraType=Enum.CameraType.Scriptable
 c.FieldOfView=32
 local target=Vector3.new(0,5.7,0)
 local offset=if time()%12<8 then Vector3.new(-4,3,15) else Vector3.new(42,58,42).Unit*18
 c.CFrame=CFrame.lookAt(target+offset,target)
end)''')
ET.ElementTree(root).write(base/'WindSpiritPreview.rbxlx',encoding='utf-8')
