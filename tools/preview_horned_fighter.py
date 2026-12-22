"""Crea un lugar local aislado para inspeccionar a HornedFighter desde el build validado."""
from pathlib import Path
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
tree = ET.parse(root/"SalvandoDimensiones_Offline.rbxlx")

def name(obj):
    return obj.findtext("Properties/string[@name='Name']")

def child(obj,key):
    return next(o for o in obj.findall("Item") if name(o)==key)

def keep(obj, keys):
    for o in obj.findall("Item"):
        if name(o) not in keys: obj.remove(o)

def script(parent,kind,code):
    props = ET.SubElement(ET.SubElement(parent,"Item",{"class":kind}),"Properties")
    ET.SubElement(props,"string",name="Name").text = "HornedFighterPreview"
    ET.SubElement(props,"ProtectedString",name="Source").text = code

place = tree.getroot()
keep(place,["Workspace","Lighting","ReplicatedStorage","ServerScriptService","StarterPlayer"])
storage = child(place,"ReplicatedStorage")
keep(storage,["GalleryModels","ThirdParty","Shared"])
keep(child(storage,"GalleryModels"),["HornedFighter"])
server = child(child(place,"ServerScriptService"),"Server")
client = child(child(child(place,"StarterPlayer"),"StarterPlayerScripts"),"Client")
for parent in list(place.iter()):
    for item in parent.findall("Item"):
        if item.get("class") in ("Script","LocalScript") and name(item)!="HornedFighterMotion":
            parent.remove(item)
script(server,"Script", """
local s = game.ReplicatedStorage
local config = require(s.Shared.Configs.GalleryConfig)
for _,entry in config.Characters do
    if entry.Id=="HornedFighter" then config.Characters={entry} break end
end
local remote=Instance.new("UnreliableRemoteEvent", Instance.new("Folder",s))
remote.Parent.Name="Remotes"
remote.Name="EnemyAttackVFX"
local spawn=Instance.new("SpawnLocation",workspace)
spawn.Anchored=true
spawn.Position=config.Center+Vector3.new(10,3,4)
spawn.Size=Vector3.new(2,1,2)
spawn.Transparency=1
require(script.Parent.Maps.Gallery.Gallery).Build(workspace,Vector3.zero,workspace)
local display=workspace.Gallery:WaitForChild("ExhibicionNativa",20)
assert(display and display:HasTag("HornedFighterR15"),"No se pudo cargar a HornedFighter")
local template=require(script.Parent.Enemies.HornedFighter.HornedFighterBuilder).GetTemplate()
assert(template and template.Humanoid.EvaluateStateMachine)
print("HornedFighter R15 listo", template.Humanoid.HipHeight)
""")
script(client,"LocalScript", """
local s=game.ReplicatedStorage
local controller=script.Parent.Controllers
local inspect=require(controller.GalleryInspection)
inspect.Start()
local focus=Vector3.new(-120,6.62,-5)
game:GetService("RunService"):BindToRenderStep("Test",205,function()
    if inspect.Update() then return end
    local cam=workspace.CurrentCamera
    cam.CameraType=Enum.CameraType.Scriptable
    cam.FieldOfView=40
    cam.CFrame=CFrame.lookAt(focus+Vector3.new(-7,3,19),focus)
end)
local fx = require(controller.VFX.Enemies.EnemyAttackVFX)
s:WaitForChild("Remotes"):WaitForChild("EnemyAttackVFX").OnClientEvent:Connect(fx.Play)
local model=workspace:WaitForChild("Gallery"):WaitForChild("ExhibicionNativa",25)
if not model then return end
model:WaitForChild("HumanoidRootPart")
local claw = false
while task.wait(2.2) do
    claw = not claw
    fx.Play("HornedFighter", model:GetPivot(),focus+Vector3.new(0,-.34,6.3),true,true,claw,model)
end
""")
tree.write(root/"art/Bosses/HornedFighter/R15/HornedFighterPreview.rbxlx",encoding="utf-8")
