--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local config = require(ReplicatedStorage.Shared.Configs.KabutoConfig)
local meshes = require(script.Parent.Parent.Parent.Maps.Gallery.GalleryMeshes)
local KabutoBuilder = {}
local template: Model? = nil

-- Los pivotes se guardan con respecto al centro de la base de la estatua.
function KabutoBuilder.GetTemplate(): Model?
	if template then return template end
	local source = meshes.Get(config.Model)
	if not source then
		warn("Kabuto R15 no disponible", meshes.GetLastError(config.Model))
		return nil
	end
	local model = source:Clone()
	local bounds, size = model:GetBoundingBox()
	local floor = bounds.Position - Vector3.yAxis * (size.Y / 2)
	local data = ReplicatedStorage.GalleryModels.Kabuto
	local layout = HttpService:JSONDecode((data.R15 :: StringValue).Value)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2.25, 2.2, 1.4)
	root.Transparency = 1
	root.Anchored = true
	root.RootPriority = 127
	root.CFrame = CFrame.new(floor + Vector3.yAxis * 3.1) * CFrame.Angles(0, math.pi, 0)
	root.Parent = model
	model.PrimaryPart = root
	local parts: {[string]: BasePart} = { HumanoidRootPart = root }
	for index, row in ipairs(layout) do
		local part = model:FindFirstChild("Malla" .. tostring(index - 1)) :: MeshPart
		part.Name = row[1]
		part.Massless = true
		part.CanQuery = true
		parts[part.Name] = part
	end
	for index, row in ipairs(layout) do
		local child, parent = parts[row[1]], parts[row[2]]
		local frame = CFrame.new(floor + Vector3.new(row[4], row[5], row[6])) * root.CFrame.Rotation
		local motor = Instance.new("Motor6D")
		motor.Name = row[3]
		motor.Part0, motor.Part1 = parent, child
		motor.C0 = parent.CFrame:ToObjectSpace(frame)
		motor.C1 = child.CFrame:ToObjectSpace(frame)
		motor:SetAttribute("PoseIndex", index)
		motor.Parent = child
		for _, part in {parent, child} do
			local attachment = Instance.new("Attachment")
			attachment.Name = motor.Name .. "RigAttachment"
			attachment.CFrame = part.CFrame:ToObjectSpace(frame)
			attachment.Parent = part
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = 3.1 - root.Size.Y / 2
	humanoid.Parent = model
	Instance.new("Animator").Parent = humanoid
	model:AddTag("KabutoR15")
	template = model
	return model
end

return KabutoBuilder
