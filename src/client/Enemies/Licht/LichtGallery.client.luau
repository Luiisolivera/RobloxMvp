--!strict
-- Solo durante la exhibición de Licht en la Galería. Admite entradas tardías y streaming.
local rs = game:GetService("ReplicatedStorage")
local client = script.Parent.Parent.Parent
local fx = require(client:WaitForChild("Controllers"):WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("LichtVFX"))
local config = require(rs:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("GalleryConfig"))
local source = rs:WaitForChild("GalleryModels"):WaitForChild("Licht")
local active: { [Instance]: () -> () } = {}

local function added(obj: Instance)
	if obj.Name ~= "Malla0" or not obj:IsA("BasePart") or active[obj] then
		return
	end
	local model = obj.Parent
	if not model or model.Name ~= "Licht" or not model.Parent or model.Parent.Name ~= "Gallery" then
		return
	end
	active[obj] = fx.Attach(obj, config.Center + Vector3.new(0, 2.12, -5), source)
end

workspace.DescendantAdded:Connect(added)
workspace.DescendantRemoving:Connect(function(obj)
	local stop = active[obj]
	if stop then
		active[obj] = nil
		stop()
	end
end)

for _, obj in workspace:GetDescendants() do
	added(obj)
end
