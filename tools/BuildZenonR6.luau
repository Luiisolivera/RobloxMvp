--!strict
-- Ejecutar en la barra de comandos de Studio, en modo edición, con el proyecto local cargado.
-- Construye un modelo nuevo junto a la cámara sin tocar la estatua ni los recursos originales.
local selection = game:GetService("Selection")
local storage = game:GetService("ReplicatedStorage")
local server = game:GetService("ServerScriptService")
local json = game:GetService("HttpService")
local map = json:JSONDecode(storage.GalleryModels.Zenon.RigMap.Value)
local config = require(storage.Shared.Configs.GalleryConfig)
local module = server.Server.Maps.Gallery.GalleryMeshes:Clone()
local meshes = require(module)
local model = meshes.Get("Zenon")
assert(model, meshes.GetLastError("Zenon") or "No se pudieron crear las mallas")
module:Destroy()
model.Name = "Zenon_R6"

-- El pedestal mira hacia +Z. El frente de un NPC en reposo mira hacia -Z.
local base = CFrame.new(config.Center + Vector3.new(0, 2.12, -5))
local turn = CFrame.Angles(0, math.pi, 0)
local parts: {[string]: BasePart} = {}
for index, entry in ipairs(map.parts) do
    local part = model:FindFirstChild("Malla" .. tostring(index - 1))
    assert(part and part:IsA("MeshPart"), "Falta la pieza " .. entry[1])
    part.CFrame = turn * base:ToObjectSpace(part.CFrame)
    part.Name = entry[1]
    part.Anchored = false
    part.CanQuery = true
    part.Massless = true
    parts[entry[1]] = part
end
local function jointSpace(name: string): CFrame
    local p = map.pivots[name]
    return CFrame.new(p[1], p[2], p[3])
end
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.CFrame = jointSpace(root.Name)
root.Transparency = 1
root.CanCollide = false
root.Anchored = true
root.RootPriority = 127
root.Parent = model
model.PrimaryPart = root
parts[root.Name] = root

local function connect(name: string, parent: string, child: string, axes: CFrame)
    local a, b = parts[parent], parts[child]
    local origin = jointSpace(child) * axes
    local joint = Instance.new("Motor6D")
    joint.Name = name
    joint.Part0, joint.Part1 = a, b
    joint.C0, joint.C1 = a.CFrame:ToObjectSpace(origin), b.CFrame:ToObjectSpace(origin)
    joint.Parent = a
end
local center = CFrame.Angles(-math.pi / 2, 0, math.pi)
connect("RootJoint", root.Name, "Torso", center)
connect("Neck", "Torso", "Head", center)
for _, side in ipairs({"Left", "Right"}) do
    local axes = CFrame.Angles(0, if side == "Left" then -math.pi / 2 else math.pi / 2, 0)
    connect(side .. " Shoulder", "Torso", side .. " Arm", axes)
    connect(side .. " Hip", "Torso", side .. " Leg", axes)
end
for _, entry in ipairs(map.parts) do
    if entry[1] ~= entry[2] then
        local weld = Instance.new("WeldConstraint")
        weld.Name = entry[1] .. "Weld"
        weld.Part0, weld.Part1 = parts[entry[2]], parts[entry[1]]
        weld.Parent = parts[entry[1]]
    end
end
local humanoid = Instance.new("Humanoid")
humanoid.RigType = Enum.HumanoidRigType.R6
humanoid.DisplayName = "Zenon Zogratis"
humanoid.AutomaticScalingEnabled = false
humanoid.BreakJointsOnDeath = false
humanoid.Parent = model
Instance.new("Animator", humanoid)
local camera = assert(workspace.CurrentCamera)
local target = camera.CFrame * Vector3.new(0, 0, -12)
model:PivotTo(CFrame.new(target))
model.Parent = workspace
selection:Set({model})
print("Zenon R6 preparado para el editor de animaciones. La raíz está anclada para la previsualización.")
