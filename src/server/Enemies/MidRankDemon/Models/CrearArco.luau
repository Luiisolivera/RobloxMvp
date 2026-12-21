--!strict
-- En Studio, pega el archivo completo en la Command Bar. Rojo también lo carga como fábrica.
local function build(base, frame)
	local BOW_HEIGHT = 5.55

	local archer = base:Clone()
	archer.Name = "Monstruo_Arco"
	local root = archer:FindFirstChild("HumanoidRootPart")
	local torso = archer:FindFirstChild("Torso")
	local bowArm = archer:FindFirstChild("Left Arm")
	local drawArm = archer:FindFirstChild("Right Arm")
	local humanoid = archer:FindFirstChildOfClass("Humanoid")
	assert(root and root:IsA("BasePart") and torso and torso:IsA("BasePart"), "La base debe tener HumanoidRootPart y Torso.")
	assert(bowArm and bowArm:IsA("BasePart") and drawArm and drawArm:IsA("BasePart"), "Faltan los brazos R6 de la base.")
	assert(humanoid and humanoid.RigType == Enum.HumanoidRigType.R6, "La base debe tener un Humanoid R6.")
	local leftShoulder = torso:FindFirstChild("Left Shoulder")
	local rightShoulder = torso:FindFirstChild("Right Shoulder")
	assert(leftShoulder and leftShoulder:IsA("Motor6D") and rightShoulder and rightShoulder:IsA("Motor6D"),
		"Faltan los Motor6D Left Shoulder y Right Shoulder en Torso.")

	root.Anchored = true
	archer.PrimaryPart = root
	archer:PivotTo(frame)

	local equipment = Instance.new("Folder")
	equipment.Name = "EquipoDeArqueria"
	equipment.Parent = archer
	local bow = Instance.new("Model")
	bow.Name = "ArcoDeHueso"
	bow.Parent = equipment
	local loadedArrow = Instance.new("Model")
	loadedArrow.Name = "FlechaPreparada"
	loadedArrow.Parent = equipment
	local quiver = Instance.new("Model")
	quiver.Name = "Carcaj"
	quiver.Parent = equipment

	local bone = Color3.fromRGB(178, 154, 117)
	local paleBone = Color3.fromRGB(212, 188, 149)
	local boneGroove = Color3.fromRGB(104, 83, 61)
	local leather = Color3.fromRGB(68, 45, 34)
	local leatherEdge = Color3.fromRGB(106, 76, 49)
	local arrowWood = Color3.fromRGB(133, 109, 78)
	local steel = Color3.fromRGB(62, 64, 69)
	local feather = Color3.fromRGB(164, 149, 118)
	local stringColor = Color3.fromRGB(206, 194, 168)

	local function piece(parent, host, className, name, size, worldFrame, color, material, shape)
		local part = Instance.new(className)
		part.Name = name
		part.Size = size
		part.CFrame = worldFrame
		part.Color = color
		part.Material = material
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			part.Shape = shape
		end
		part.Parent = parent
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	local function cylinder(parent, host, name, from, to, thickness, color, material, overlap)
		local length = (to - from).Magnitude
		local axis = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
		return piece(parent, host, "Part", name, Vector3.new(length + (overlap or 0), thickness, thickness),
			axis, color, material, Enum.PartType.Cylinder)
	end

	local function poseArm(shoulder, arm, pivot, reach)
		-- Un brazo R6 es un bloque rígido. Su eje -Y apunta hacia la mano.
		local down = reach.Unit
		local up = -down
		local right = up:Cross(Vector3.zAxis).Unit
		local back = right:Cross(up)
		local armFrame = CFrame.fromMatrix(pivot + down * 0.53, right, up, back)
		-- C0 guarda la pose en el modelo. C1 y los nombres R6 siguen disponibles.
		shoulder:SetAttribute("RestC0", shoulder.C0)
		shoulder.Transform = CFrame.identity
		shoulder.C0 = armFrame * shoulder.C1
		arm.CFrame = torso.CFrame * armFrame
	end

	poseArm(leftShoulder, bowArm, Vector3.new(-1.17, 0.52, -0.25), Vector3.new(-1, 0.05, -0.39))
	poseArm(rightShoulder, drawArm, Vector3.new(1.37, 0.56, -0.43), Vector3.new(-1, 0.08, -0.61))

	local up = torso.CFrame.UpVector
	local grip = bowArm.CFrame:PointToWorldSpace(Vector3.new(0, -1.18, -0.04))
	local rest = grip + up * 0.18
	local nock = drawArm.CFrame:PointToWorldSpace(Vector3.new(0, -1.16, -0.06)) + up * 0.10
	local aim = (rest - nock).Unit
	local bowDepth = (aim - up * aim:Dot(up)).Unit
		archer:SetAttribute("BowLocalDirection", torso.CFrame:VectorToObjectSpace(bowDepth))
		local restAttachment = Instance.new("Attachment")
		restAttachment.Name = "BowReleaseAttachment"
		restAttachment.Position = bowArm.CFrame:PointToObjectSpace(rest)
		restAttachment.Parent = bowArm

	local gripAnchor = Instance.new("Attachment")
	gripAnchor.Name = "BowGripAttachment"
	gripAnchor.Position = bowArm.CFrame:PointToObjectSpace(grip)
	gripAnchor.Parent = bowArm
	local drawAnchor = Instance.new("Attachment")
	drawAnchor.Name = "BowDrawAttachment"
	drawAnchor.Position = drawArm.CFrame:PointToObjectSpace(nock)
	drawAnchor.Parent = drawArm

	-- Hueso arqueado. Los extremos retroceden hacia el arquero y rematan en ganchos.
	local half = BOW_HEIGHT / 2
	for _, side in ipairs({ -1, 1 }) do
		local function point(height, depth)
			return grip + up * (side * height * half) + bowDepth * depth
		end
		local profile = {
			point(0, 0), point(0.24, 0.06), point(0.47, -0.06), point(0.67, -0.29),
			point(0.82, -0.57), point(0.92, -0.79), point(0.97, -0.83), point(1, -0.70),
		}
		local thicknesses = { 0.32, 0.27, 0.24, 0.20, 0.165, 0.13, 0.085 }
		for index = 1, #profile - 1 do
			local startPos, endPos = profile[index], profile[index + 1]
			local thickness = thicknesses[index]
			cylinder(bow, bowArm, "Sección de hueso", startPos, endPos, thickness,
				if index % 2 == 0 then bone else paleBone, Enum.Material.SmoothPlastic, thickness * 0.22)
			if index > 1 and index < 6 then
				piece(bow, bowArm, "Part", "Nudo tallado", Vector3.one * (thickness * 1.1), CFrame.new(startPos),
					bone, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			end
			if index >= 4 then
				cylinder(bow, bowArm, "Estría", startPos:Lerp(endPos, 0.22), startPos:Lerp(endPos, 0.34),
					thickness * 1.04, boneGroove, Enum.Material.SmoothPlastic)
			end
		end
		local tip = Instance.new("Attachment")
		tip.Name = if side < 0 then "BowLowerTip" else "BowUpperTip"
		tip.Position = bowArm.CFrame:PointToObjectSpace(profile[#profile - 1])
		tip.Parent = bowArm
		local string = Instance.new("Beam")
		string.Name = "CuerdaTensa"
		string.Attachment0 = tip
		string.Attachment1 = drawAnchor
		string.Color = ColorSequence.new(stringColor)
		string.Width0 = 0.028
		string.Width1 = 0.028
		string.FaceCamera = true
		string.Parent = bow
	end

	local relaxed = Instance.new("Beam")
	relaxed.Name = "CuerdaRelajada"
	relaxed.Attachment0 = bowArm:FindFirstChild("BowLowerTip")
	relaxed.Attachment1 = bowArm:FindFirstChild("BowUpperTip")
	relaxed.Color = ColorSequence.new(stringColor)
	relaxed.Width0 = 0.028
	relaxed.Width1 = 0.028
	relaxed.FaceCamera = true
	relaxed.Enabled = false
	relaxed.Parent = bow
	-- La empuñadura y la flecha quedan unidas al brazo del arco.

	local handle = cylinder(bow, bowArm, "Empuñadura", grip - up * 0.38, grip + up * 0.38, 0.355, leather, Enum.Material.Leather)
	bow.PrimaryPart = handle
	for index = -3, 3 do
		local center = grip + up * (index * 0.103)
		cylinder(bow, bowArm, "Vuelta de cuero", center - up * 0.018, center + up * 0.018,
			0.37, leatherEdge, Enum.Material.Leather)
	end

	local function makeArrow(parent, host, tail, tip, hasPoint)
		local axis = (tip - tail).Unit
		local metalBase = tip - axis * (if hasPoint then 0.37 else 0)
		local shaft = cylinder(parent, host, "Asta", tail, metalBase + axis * 0.02, 0.075, arrowWood, Enum.Material.Wood)
		local finFrame = CFrame.lookAt(tail + axis * 0.26, tail + axis)
		for index = 0, 2 do
			local vane = finFrame * CFrame.Angles(0, 0, index * 2 * math.pi / 3)
			piece(parent, host, "WedgePart", "Pluma", Vector3.new(0.04, 0.17, 0.41),
				vane * CFrame.new(0, 0.09, 0), feather, Enum.Material.SmoothPlastic)
		end
		if hasPoint then
			local center = (tip + metalBase) * 0.5
			local blade = CFrame.lookAt(center, tip)
			for _, roll in ipairs({ 0, math.pi }) do
				piece(parent, host, "WedgePart", "Punta de acero", Vector3.new(0.10, 0.148, 0.37),
					blade * CFrame.Angles(0, 0, roll) * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, math.pi, 0),
					steel, Enum.Material.Metal)
			end
		end
		return shaft
	end

	-- Flecha alineada entre los dedos de la mano de tiro y el reposaflechas.
	loadedArrow.PrimaryPart = makeArrow(loadedArrow, bowArm, nock, rest + aim * 0.80, true)

	-- El carcaj se inclina por detrás del torso y sus plumas asoman sobre el hombro.
	local quiverBottom = torso.CFrame:PointToWorldSpace(Vector3.new(-0.39, -0.90, 0.73))
	local quiverMouth = torso.CFrame:PointToWorldSpace(Vector3.new(0.83, 0.68, 0.79))
	local quiverAxis = (quiverMouth - quiverBottom).Unit
	local quiverWidth = up:Cross(quiverAxis).Unit
	local mouthEdge = quiverAxis:Cross(quiverWidth).Unit
	quiver.PrimaryPart = cylinder(quiver, torso, "Cuerpo de cuero", quiverBottom, quiverMouth, 0.57, leather, Enum.Material.Leather)
	cylinder(quiver, torso, "Borde de la boca", quiverMouth - quiverAxis * 0.07, quiverMouth + quiverAxis * 0.035,
		0.65, leatherEdge, Enum.Material.Leather)
	cylinder(quiver, torso, "Interior oscuro", quiverMouth + quiverAxis * 0.035, quiverMouth + quiverAxis * 0.048,
		0.48, Color3.fromRGB(33, 24, 20), Enum.Material.SmoothPlastic)
	cylinder(quiver, torso, "Remate inferior", quiverBottom, quiverBottom + quiverAxis * 0.13,
		0.60, leatherEdge, Enum.Material.Leather)
	for index = 0, 4 do
		local angle = index * 2 * math.pi / 5
		local radial = quiverWidth * math.cos(angle) + mouthEdge * math.sin(angle)
		local tail = quiverMouth + radial * 0.25 + quiverAxis * (0.59 + (index % 3) * 0.13)
		local tipInside = quiverMouth + radial * 0.14 - quiverAxis * 1.13
		makeArrow(quiver, torso, tail, tipInside, false)
	end

	-- Correa visible en el pecho, de hombro a cadera.
	local strapTop = torso.CFrame:PointToWorldSpace(Vector3.new(0.79, 0.91, -0.57))
	local strapBottom = torso.CFrame:PointToWorldSpace(Vector3.new(-0.74, -0.82, -0.64))
	local strapDelta = strapTop - strapBottom
	local strapUp = strapDelta.Unit
	local strapRight = strapUp:Cross(-torso.CFrame.LookVector).Unit
	piece(quiver, torso, "Part", "Correa cruzada", Vector3.new(0.12, strapDelta.Magnitude, 0.05),
		CFrame.fromMatrix((strapTop + strapBottom) * 0.5, strapRight, strapUp), leatherEdge, Enum.Material.Leather)

	root.Anchored = false
	return archer
end

if script and script:IsA("ModuleScript") then
	return build
end

local base = workspace:FindFirstChild("Monstruo_Base")
assert(base and base:IsA("Model"), "Primero crea Monstruo_Base en Workspace.")
assert(not workspace:FindFirstChild("Monstruo_Arco"), "Renombra primero el Monstruo_Arco existente.")
local frame = base:GetPivot() * CFrame.new(-8, 0, 0)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { base }
params.RespectCanCollide = true
local floor = workspace:Raycast(frame.Position + Vector3.yAxis * 12, -Vector3.yAxis * 35, params)
if floor then
	frame = CFrame.new(floor.Position + Vector3.yAxis * 3.05) * frame.Rotation
end
local model = build(base, frame)
model.Parent = workspace
game:GetService("Selection"):Set({ model })
return model
