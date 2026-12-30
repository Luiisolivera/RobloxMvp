--!strict
-- Reconstruye las piezas rígidas de la galería con articulaciones R15
-- y expone Attach() para los atlas MeshData de héroes (JJK_Vessel, NAR_FoxNinja, etc.).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local config = require(ReplicatedStorage.Shared.Configs.GalleryConfig)

type Joint = { name: string, parent: string, motor: string, pivot: { number } }

local Builder = {}
local supported: { [string]: boolean } = {
	Choso = true,
	DemonioBlanco = true,
	Sukuna = true,
	Pain = true,
	Madara = true,
	Fana = true,
	Vanica = true,
	Licht = true,
	Zenon = true,
	Zabuza = true,
	Kimimaro = true,
	Kakuzu = true,
	Hidan = true,
	Deidara = true,
	Kabuto = true,
	Eso = true,
	Kechizu = true,
	HornedFighter = true,
	Uraume = true,
	BC_AntiMagic = true,
	BC_AntiMagic_AlterForm = true,
	JJK_Vessel = true,
	NAR_FoxNinja = true,
	BC_WindSpirit = true,
	OP_StrawHat = true,
	BC_DarkCaptain = true,
}

-- Los pivotes del atlas se expresan en studs desde el suelo del pedestal.
function Builder.Attach(model: Model, parts: { BasePart }, origin: CFrame, metadata: string)
	local joints: { Joint } = HttpService:JSONDecode(metadata)
	assert(#parts == 15 and #parts == #joints, "Se esperaban las 15 piezas R15")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root
	local byName: { [string]: BasePart } = { HumanoidRootPart = root }
	for i, joint in joints do
		local part = parts[i]
		part.Name = joint.name
		byName[joint.name] = part
		if joint.parent == root.Name then
			root.CFrame = origin * CFrame.new(joint.pivot[1], joint.pivot[2], joint.pivot[3])
		end
	end
	for i, joint in joints do
		local parent, child = byName[joint.parent], parts[i]
		local p = joint.pivot
		local pivot = origin * CFrame.new(p[1], p[2], p[3])
		local motor = Instance.new("Motor6D")
		motor.Name = joint.motor
		motor.Part0 = parent
		motor.Part1 = child
		motor.C0 = parent.CFrame:ToObjectSpace(pivot)
		motor.C1 = child.CFrame:ToObjectSpace(pivot)
		child.PivotOffset = motor.C1
		motor.Parent = child
		child.Anchored = false
	end
	local controller = Instance.new("AnimationController")
	controller.Parent = model
	Instance.new("Animator").Parent = controller
end

function Builder.Supports(id: string): boolean
	return supported[id] == true
end

function Builder.Create(id: string): Model?
	-- Carga diferida porque GalleryMeshes también usa Attach.
	local meshes = require(script.Parent.GalleryMeshes)
	if id == "BC_AntiMagic_AlterForm" or id == "BC_WindSpirit" or id == "OP_StrawHat" or id == "BC_DarkCaptain" then
		local template = meshes.Get(id)
		return if template then template:Clone() else nil
	end
	local clientMotion = id == "Eso" or id == "Kechizu" or id == "HornedFighter" or id == "Choso" or id == "Uraume" or id == "Zabuza"
	local key = if id == "Kabuto" or (clientMotion and id ~= "Zabuza") then id else id .. "R15"
	local folder = ReplicatedStorage:WaitForChild("GalleryModels"):FindFirstChild(key)
	if not folder then
		return nil
	end
	local layoutValue = folder:FindFirstChild("R15")
	if not layoutValue or not layoutValue:IsA("StringValue") then
		return nil
	end
	local layout: { { any } } = HttpService:JSONDecode(layoutValue.Value)
	local mapping: { string } = {}
	local partsValue = folder:FindFirstChild("Parts")
	if partsValue and partsValue:IsA("StringValue") then
		mapping = HttpService:JSONDecode(partsValue.Value)
	else
		for _, row in layout do
			table.insert(mapping, row[1])
		end
	end
	local source = meshes.Get(key)
	if not source then
		return nil
	end
	local model = source:Clone()
	model.Name = "ExhibicionNativa"
	local origin = config.Center + Vector3.new(0, 2.12, -5)
	local rotation = CFrame.Angles(0, math.pi, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanTouch, root.CanQuery = false, false, false
	root.CFrame = CFrame.new(origin + Vector3.new(0, layout[1][5], 0)) * rotation
	root.Parent = model
	model.PrimaryPart = root
	local parts: { [string]: BasePart } = { HumanoidRootPart = root }
	for i, name in mapping do
		local part = model:FindFirstChild("Malla" .. tostring(i - 1))
		if not part or not part:IsA("BasePart") then
			model:Destroy()
			return nil
		end
		part.Anchored = false
		part.Massless = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		if parts[name] then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = parts[name], part
			weld.Parent = part
			part.Name = name .. "Detail"
		else
			part.Name = name
			parts[name] = part
		end
	end
	for index, row in layout do
		local child, parent = parts[row[1]], parts[row[2]]
		if not child or not parent then
			model:Destroy()
			return nil
		end
		local frame = CFrame.new(origin + Vector3.new(row[4], row[5], row[6])) * rotation
		local motor = Instance.new("Motor6D")
		motor.Name = row[3]
		motor.Part0, motor.Part1 = parent, child
		motor.C0, motor.C1 = parent.CFrame:ToObjectSpace(frame), child.CFrame:ToObjectSpace(frame)
		if clientMotion then
			motor:SetAttribute("PoseIndex", index)
		end
		motor.Parent = child
		for _, part in { parent, child } do
			local attachment = Instance.new("Attachment")
			attachment.Name = motor.Name .. "RigAttachment"
			attachment.CFrame = part.CFrame:ToObjectSpace(frame)
			attachment.Parent = part
		end
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	Instance.new("Animator").Parent = humanoid
	-- El GLB de Sukuna mira hacia -Z. La galería se observa desde +Z.
	if id == "Sukuna" then
		model:PivotTo(root.CFrame * CFrame.Angles(0, math.pi, 0))
	end
	if clientMotion then
		model:AddTag(id .. "R15")
		model:SetAttribute("GalleryMode", 1)
	end
	model:SetAttribute("GalleryR15", true)
	model:SetAttribute("GalleryTPose", id == "DemonioBlanco" or id == "Sukuna" or id == "Pain" or id == "Fana" or id == "Licht")
	return model
end

return Builder
