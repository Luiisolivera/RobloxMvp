--!strict
-- Construye la plantilla jugable de Kimimaro R15 (15 piezas) para combate en servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local builder = require(script.Parent.Parent.Parent.Maps.Gallery.R15Builder)

local KimimaroBuilder = {}
local template: Model? = nil

function KimimaroBuilder.GetTemplate(): Model?
	if template then
		return template
	end
	local model = builder.Create(config.Model)
	if not model then
		return nil
	end
	if template then
		model:Destroy()
		return template
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model.PrimaryPart
	if not humanoid or not root then
		model:Destroy()
		return nil
	end
	local bounds, size = model:GetBoundingBox()
	root.Size = Vector3.new(2.7, 2.3, 2.1)
	root.RootPriority = 127
	root.CanCollide = true
	humanoid.HipHeight = root.Position.Y - bounds.Position.Y + (size.Y - root.Size.Y) / 2
	humanoid.EvaluateStateMachine = true
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanQuery = true
		end
	end
	model:SetAttribute("GalleryR15", nil)
	model:SetAttribute("GalleryMode", nil)
	template = model
	return template
end

return KimimaroBuilder
