"""Prepara la galería de Studio usando la estatua nativa ya importada."""
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
room = (root / "src/server/Maps/Galeria/Galeria.luau").read_text(encoding="utf-8")
room = room.replace('local config = require(ReplicatedStorage.Shared.Configs.GaleriaConfig)', 'local config = { Center = Vector3.new(-120, 0, 0), Characters = {{ Id = "Sukuna", Name = "Sukuna" }} }')
room = room.replace('local Mallas = require(script.Parent.GaleriaMallas)', '')
start = room.index('\tlocal inspect = prompt(')
end = room.index('\tlocal labelPart', start)
room = room[:start] + room[end:]
source = """--!strict
local Mallas = {}
function Mallas.Get(id: string): Model?
    local template = game:GetService("ServerStorage"):FindFirstChild("Sukuna_Galeria")
    if id ~= "Sukuna" or not template or not template:IsA("Model") then
        warn("[Galería] Falta Sukuna_Galeria en ServerStorage")
        return nil
    end
    local model = template:Clone()
    local bounds, size = model:GetBoundingBox()
    model:ScaleTo(model:GetScale() * 12 / size.Y)
    bounds, size = model:GetBoundingBox()
    local pivot = model:GetPivot()
    model:PivotTo(CFrame.new(-120, 8.12, -5) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-bounds.Position) * pivot)
    for _, child in model:GetDescendants() do
        if child:IsA("BasePart") then
            child.Anchored = true
            child.CanCollide = false
            child.CanTouch = false
            child.CanQuery = false
        end
    end
    return model
end
local Galeria = (function()
""" + room + """
end)()
Galeria.Build(workspace, Vector3.zero, workspace)
"""
out = ET.Element("roblox", version="4")
script = ET.SubElement(out, "Item", {"class": "Script", "referent": "RBX0"})
props = ET.SubElement(script, "Properties")
ET.SubElement(props, "string", name="Name").text = "GaleriaSukuna"
ET.SubElement(props, "ProtectedString", name="Source").text = source
ET.ElementTree(out).write(root / "art/Bosses/Sukuna/V2/ConstruirGaleria.rbxmx", encoding="utf-8")
