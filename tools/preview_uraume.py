"""Crea un lugar local aislado para inspeccionar a Uraume R15 desde el build validado."""
from pathlib import Path
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
tree = ET.parse(root / "SalvandoDimensiones_Offline.rbxlx")


def name(obj):
    return obj.findtext("Properties/string[@name='Name']")


def child(obj, key):
    return next(o for o in obj.findall("Item") if name(o) == key)


def keep(obj, keys):
    for o in obj.findall("Item"):
        if name(o) not in keys:
            obj.remove(o)


def script(parent, kind, code):
    props = ET.SubElement(ET.SubElement(parent, "Item", {"class": kind}), "Properties")
    ET.SubElement(props, "string", name="Name").text = "UraumePreview"
    ET.SubElement(props, "ProtectedString", name="Source").text = code


place = tree.getroot()
keep(place, ["Workspace", "Lighting", "ReplicatedStorage", "ServerScriptService", "StarterPlayer"])
storage = child(place, "ReplicatedStorage")
keep(storage, ["GalleryModels", "ThirdParty", "Shared"])
keep(child(storage, "GalleryModels"), ["Uraume"])
server = child(child(place, "ServerScriptService"), "Server")
client = child(child(child(place, "StarterPlayer"), "StarterPlayerScripts"), "Client")
for parent in list(place.iter()):
    for item in parent.findall("Item"):
        if item.get("class") in ("Script", "LocalScript") and name(item) != "UraumeMotion":
            parent.remove(item)

script(server, "Script", """
local s = game.ReplicatedStorage
local config = require(s.Shared.Configs.GalleryConfig)
for _, entry in config.Characters do
    if entry.Id == "Uraume" then config.Characters = {entry} break end
end
local spawn = Instance.new("SpawnLocation", workspace)
spawn.Anchored = true
spawn.Position = config.Center + Vector3.new(10, 3, 4)
spawn.Size = Vector3.new(2, 1, 2)
spawn.Transparency = 1
require(script.Parent.Maps.Gallery.Gallery).Build(workspace, Vector3.zero, workspace)
local display = workspace.Gallery:WaitForChild("ExhibicionNativa", 20)
assert(display and display:HasTag("UraumeR15"), "No se pudo cargar a Uraume")
local motors = 0
for _, d in display:GetDescendants() do
    if d:IsA("Motor6D") then motors += 1 end
end
print("Uraume R15 listo:", display:GetBoundingBox(), "Motor6D:", motors)
""")

script(client, "LocalScript", """
local controller = script.Parent.Controllers
local inspect = require(controller.GalleryInspection)
inspect.Start()
local focus = Vector3.new(-120, 6.62, -5)
game:GetService("RunService"):BindToRenderStep("UraumeTestCam", 205, function()
    if inspect.Update() then return end
    local cam = workspace.CurrentCamera
    cam.CameraType = Enum.CameraType.Scriptable
    cam.FieldOfView = 36
    cam.CFrame = CFrame.lookAt(focus + Vector3.new(-6, 2.5, 16), focus)
end)
""")

out_path = root / "art/Bosses/Uraume/R15/UraumePreview.rbxlx"
tree.write(out_path, encoding="utf-8")
print("OK:", out_path, out_path.stat().st_size, "bytes")
