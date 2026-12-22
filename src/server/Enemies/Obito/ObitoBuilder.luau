--!strict
local storage = game:GetService("ReplicatedStorage")
local http = game:GetService("HttpService")
local meshes = require(script.Parent.Parent.Parent.Maps.Gallery.GalleryMeshes)
local config = require(storage.Shared.Configs.ObitoConfig)

local ObitoBuilder = {}
local template: Model? = nil

-- La galería mira hacia +Z. Los pivotes del archivo se miden desde la base.
function ObitoBuilder.GetTemplate(): Model?
	if template then return template end
	local source = meshes.Get(config.Model)
	if not source then return nil end
	if template then return template end
	local model = source:Clone()
	local bounds, size = model:GetBoundingBox()
	local floor = bounds.Position - Vector3.yAxis * (size.Y / 2)
	local layout = http:JSONDecode((storage.GalleryModels.Obito.R15 :: StringValue).Value)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2.25, 2.2, 1.4)
	root.Transparency = 1
	root.Anchored = true
	root.RootPriority = 127
	root.Parent = model
	local rotation = CFrame.Angles(0, math.pi, 0)
	local parts: {[string]: BasePart} = { HumanoidRootPart = root }
	local height = 0
	for i, row in ipairs(layout) do
		if row[3] == "Root" then
			height = row[5]
			root.CFrame = CFrame.new(floor + Vector3.yAxis * height) * rotation
		end
		local part = model:FindFirstChild("Malla" .. tostring(i - 1)) :: MeshPart
		part.Name = row[1]
		part.Anchored = false
		part.Massless, part.CanQuery = true, true
		parts[part.Name] = part
	end
	model.PrimaryPart = root
	for i, row in ipairs(layout) do
		local child, parent = parts[row[1]], parts[row[2]]
		local frame = CFrame.new(floor + Vector3.new(row[4], row[5], row[6])) * rotation
		local motor = Instance.new("Motor6D")
		motor.Name = row[3]
		motor.Part0, motor.Part1 = parent, child
		motor.C0, motor.C1 = parent.CFrame:ToObjectSpace(frame), child.CFrame:ToObjectSpace(frame)
		motor:SetAttribute("PoseIndex", i)
		motor.Parent = child
		for _, part in {parent, child} do
			local attachment = Instance.new("Attachment")
			attachment.Name = motor.Name .. "RigAttachment"
			attachment.CFrame = part.CFrame:ToObjectSpace(frame)
			attachment.Parent = part
		end
	end
	local eye = Instance.new("Attachment")
	eye.Name = "FX_Eye"
	eye.Position = parts.Head.CFrame:PointToObjectSpace(root.CFrame:PointToWorldSpace(config.EyeOffset))
	eye.Parent = parts.Head
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = height - root.Size.Y / 2
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	Instance.new("Animator").Parent = humanoid
	model:AddTag("ObitoR15")
	template = model
	return model
end

function ObitoBuilder.Display(): Model?
	local source = ObitoBuilder.GetTemplate()
	if not source then return nil end
	local model = source:Clone()
	model.Name = "ExhibicionNativa"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid:Destroy() end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	return model
end

return ObitoBuilder
