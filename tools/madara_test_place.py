"""Copia aislada y no publicable del build para probar la entrada del catálogo."""
from pathlib import Path
import xml.etree.ElementTree as et
base=Path(__file__).resolve().parents[1]
tree=et.parse(base/'SalvandoDimensiones_Offline.rbxlx')
def named(n):
    result,=[o for o in tree.iter('Item') if o.findtext('Properties/string[@name="Name"]')==n]
    return result
def script(o):return o.find('Properties/ProtectedString[@name="Source"]')
gal=next(o for o in tree.iter('Item') if o.get('class')=='ModuleScript' and o.findtext('Properties/string[@name="Name"]')=='Galeria')
s=script(gal)
assert s.text.count('showNative(1)')==1
s.text=s.text.replace('folder:SetAttribute("Selected", 1)','folder:SetAttribute("Selected", #config.Characters)').replace('showNative(1)','showNative(#config.Characters)')
for obj in tree.iter('Item'):
    if obj.get('class')=='Script' and obj.findtext('Properties/string[@name="Name"]')=='GameServer':
        s=script(obj)
        s.text='''--!strict
assert(game.PlaceId==0)
local gal=require(script.Parent.Maps.Galeria.Galeria)
local spawnPad=Instance.new("SpawnLocation")
spawnPad.Anchored=true
spawnPad.Position=Vector3.new(-109,2,6)
spawnPad.Transparency=1
spawnPad.Parent=workspace
gal.Build(workspace, Vector3.zero, workspace)
local target = workspace:WaitForChild("Galeria"):WaitForChild("Madara",40)
assert(target,"Falta Madara")
print("MADARA GALERIA",target:GetExtentsSize(),#target:GetChildren())
'''
    elif obj.get('class')=='Script':
        prop=obj.find('Properties/bool[@name="Disabled"]')
        if prop!=None:prop.text='true'
    if obj.get('class')=='LocalScript' and obj.findtext('Properties/string[@name="Name"]')=='ClientController':
        s=script(obj)
        s.text='''--!strict
local p=game.Players.LocalPlayer
local f=workspace:WaitForChild("Galeria")
local md=f:WaitForChild("Madara",45)
assert(md)
local c=p.Character or p.CharacterAdded:Wait()
md:WaitForChild('Malla3',30)
c:PivotTo(CFrame.new(-109,6,3))
local ins=require(script.Parent.Controllers.GalleryInspection)
ins.Start()
local cam=workspace.CurrentCamera
game:GetService("RunService").RenderStepped:Connect(function()
    if not ins.Update() then
        cam.CameraType=Enum.CameraType.Scriptable
        cam.FieldOfView=40
        cam.CFrame=CFrame.lookAt(Vector3.new(-120,10.87,17.84),Vector3.new(-120,8.12,-5))
    end
end)
print("Inspección",f:GetAttribute("Selected"),#md:GetChildren(),md:GetExtentsSize())
'''
        print('Control de prueba listo')
    elif obj.get('class')=='LocalScript' and obj.findtext('Properties/string[@name="Name"]')!='MadaraGallery':
        prop=obj.find('Properties/bool[@name="Disabled"]')
        if prop!=None:prop.text='true'
tree.write(base/'art/Personajes/Madara/Fase3/MadaraStudio.rbxlx',encoding='utf-8')
