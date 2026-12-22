--!strict
-- Vista previa de poses mediante las articulaciones del modelo.
local RunService = game:GetService("RunService")
local Playback = {}
local modes = {"Reposo R15", "Caminata R15", "Carrera R15"}

function Playback.Start(model: Model, label: (string) -> ())
    local motors: {[string]: Motor6D} = {}
    local bases: {[string]: CFrame} = {}
    for _, obj in model:GetDescendants() do
        if obj:IsA("Motor6D") then
            motors[obj.Name] = obj
            bases[obj.Name] = obj.C0
        end
    end
    local mode = 1
    local clientMotion = model:GetAttribute("GalleryMode") ~= nil
    local elapsed, accumulator = 0, 0
    local function selectMode(index: number)
        mode = (index - 1) % #modes + 1
        elapsed = 0
        if clientMotion then model:SetAttribute("GalleryMode", mode) end
        label(modes[mode])
    end
    selectMode(1)
    -- Estos modelos reproducen en cliente los ciclos y ataques de Blender.
    if clientMotion then
        return {
            Next = function() selectMode(mode + 1) end,
            Previous = function() selectMode(mode - 1) end,
            Destroy = function() end,
        }
    end
    local connection = RunService.Heartbeat:Connect(function(dt)
        accumulator += dt
        if accumulator < 1 / 20 then return end
        elapsed += accumulator
        accumulator = 0
        local speed = if mode == 3 then 10 else 6
        local phase = elapsed * speed
        local stride = if mode == 1 then 0 else math.sin(phase) * (if mode == 3 then 0.85 else 0.48)
        local function pose(name: string, x: number, y: number, z: number)
            local motor = motors[name]
            if motor then motor.C0 = bases[name] * CFrame.Angles(x, y, z) end
        end
        pose("Waist", if mode == 1 then 0 else -0.06, stride * 0.10, 0)
        pose("Neck", 0, -stride * 0.06, 0)
        for _, side in {"Left", "Right"} do
            local sign = if side == "Left" then 1 else -1
            local swing = stride * sign
            pose(side .. "Hip", swing, 0, 0)
            pose(side .. "Knee", if mode == 1 then 0 else math.max(0, -swing) * 0.85, 0, 0)
            pose(side .. "Ankle", -swing * 0.25, 0, 0)
            local shoulder = motors[side .. "Shoulder"]
            if shoulder then
                local down = if model:GetAttribute("GalleryTPose") then sign * 1.4 else 0
                shoulder.C0 = bases[side .. "Shoulder"] * CFrame.Angles(-swing * 0.75, 0, 0) * CFrame.Angles(0, 0, down)
            end
            pose(side .. "Elbow", if mode == 3 then -0.55 else -0.12, 0, 0)
            pose(side .. "Wrist", 0, 0, 0)
        end
    end)
    return {
        Next = function() selectMode(mode + 1) end,
        Previous = function() selectMode(mode - 1) end,
        Destroy = function() connection:Disconnect() end,
    }
end
return Playback
