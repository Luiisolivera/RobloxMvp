--!strict
local storage = game:GetService("ReplicatedStorage")
local config = require(storage.Shared.Configs.HornedFighterConfig)
local builder = require(script.Parent.Parent.Parent.Maps.Gallery.R15Builder)
local HornedFighterBuilder = {}
local template: Model? = nil

function HornedFighterBuilder.GetTemplate(): Model?
	if template then return template end
	local model = builder.Create(config.Model)
	if not model then return nil end
	if template then model:Destroy() return template end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model.PrimaryPart
	if not humanoid or not root then model:Destroy() return nil end
	local bounds, size = model:GetBoundingBox()
	root.Size = Vector3.new(2.9, 2.4, 2.3)
	root.RootPriority = 127
	root.CanCollide = true
	humanoid.HipHeight = root.Position.Y - bounds.Position.Y + (size.Y - root.Size.Y) / 2
	humanoid.EvaluateStateMachine = true
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then part.CanQuery = true end
	end
	model:SetAttribute("GalleryR15", nil)
	model:SetAttribute("GalleryMode", nil)
	template = model
	return template
end

return HornedFighterBuilder
