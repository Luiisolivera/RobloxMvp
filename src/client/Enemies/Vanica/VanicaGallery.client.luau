--!strict
local rs = game:GetService("ReplicatedStorage")
local client = script.Parent.Parent.Parent
local fx = require(client:WaitForChild("Controllers"):WaitForChild("VFX"):WaitForChild("Enemies"):WaitForChild("VanicaVFX"))
local config = require(rs:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("GalleryConfig"))
local source = rs:WaitForChild("GalleryModels"):WaitForChild("Vanica")
local active: {[Instance]: () -> ()} = {}

local function added(obj: Instance)
	if obj.Name ~= "Malla0" or not obj:IsA("BasePart") or active[obj] then return end
	local model = obj.Parent
	if not model or model.Name ~= "Vanica" or not model.Parent or model.Parent.Name ~= "Gallery" then return end
	active[obj] = fx.Attach(obj, config.Center + Vector3.new(0, 2.12, -5), source)
end

workspace.DescendantRemoving:Connect(function(obj)
	local stop = active[obj]
	if stop then
		active[obj] = nil
		stop()
	end
end)
workspace.DescendantAdded:Connect(added)
for _, obj in workspace:GetDescendants() do added(obj) end
