--!strict
-- En Studio, pega el archivo completo en la Command Bar. Rojo también lo carga como fábrica.
local function build(frame)
	local NAME = "Monstruo_Base"
	local MAX_HEALTH = 150
	local skin = Color3.fromRGB(62, 53, 52)
	local skinLight = Color3.fromRGB(82, 69, 66)
	local skinDark = Color3.fromRGB(39, 32, 34)
	local groove = Color3.fromRGB(47, 39, 39)
	local bone = Color3.fromRGB(150, 127, 104)
	local boneShade = Color3.fromRGB(96, 78, 65)
	local hornColor = Color3.fromRGB(86, 71, 61)
	local mouthColor = Color3.fromRGB(28, 21, 23)
	local eyeColor = Color3.fromRGB(15, 13, 16)

	local model = Instance.new("Model")
	model.Name = NAME
	local details = Instance.new("Folder")
	details.Name = "Detalles"
	details.Parent = model

	local function body(name, size, offset, color, collides)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = frame * CFrame.new(offset)
		part.Color = color
		part.Material = Enum.Material.Slate
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = collides
		part.Parent = model
		return part
	end

	local function detail(host, className, name, size, localFrame, color, shape)
		local part = Instance.new(className)
		part.Name = name
		part.Size = size
		part.CFrame = host.CFrame * localFrame
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			part.Shape = shape
		end
		part.Parent = details

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	local function oval(host, name, size, pos, color, tilt)
		return detail(host, "Part", name, size, CFrame.new(pos) * CFrame.Angles(0, 0, tilt or 0), color, Enum.PartType.Ball)
	end

	local function rod(host, name, from, to, diameter, color)
		local length = (to - from).Magnitude
		local axis = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
		return detail(host, "Part", name, Vector3.new(length + diameter * 0.28, diameter, diameter), axis, color, Enum.PartType.Cylinder)
	end

	local function curved(host, name, points, widths, color)
		for index = 1, #points - 1 do
			local width = widths[index]
			if index > 1 then
				oval(host, name, Vector3.new(width, width, width), points[index], color)
			end
			rod(host, name, points[index], points[index + 1], width, color)
		end
	end

	local function motor(name, parent, child, c0, c1)
		local joint = Instance.new("Motor6D")
		joint.Name = name
		joint.Part0 = parent
		joint.Part1 = child
		joint.C0 = c0
		joint.C1 = c1
		-- Coloca las piezas en pose neutra antes de activar la física.
		child.CFrame = parent.CFrame * c0 * c1:Inverse()
		joint.Parent = parent
		return joint
	end

	local root = body("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, skin, false)
	root.Anchored = true
	root.Transparency = 1
	root.RootPriority = 127
	root.CanTouch = false
	local torso = body("Torso", Vector3.new(2, 2, 1), Vector3.zero, skin, true)
	local head = body("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), skin, false)
	head.Transparency = 1
	local rightArm = body("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), skin, false)
	local leftArm = body("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), skin, false)
	local rightLeg = body("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), skin, false)
	local leftLeg = body("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), skin, false)

	local rootBasis = CFrame.Angles(-math.pi / 2, 0, math.pi)
	motor("RootJoint", root, torso, rootBasis, rootBasis)
	motor("Neck", torso, head, CFrame.new(0, 1, 0) * rootBasis, CFrame.new(0, -0.5, 0) * rootBasis)
	for _, limb in ipairs({
		{ side = 1, name = "Right", arm = rightArm, leg = rightLeg },
		{ side = -1, name = "Left", arm = leftArm, leg = leftLeg },
	}) do
		local side = limb.side
		local basis = CFrame.Angles(0, side * math.pi / 2, 0)
		motor(limb.name .. " Shoulder", torso, limb.arm,
			CFrame.new(side, 0.5, 0) * basis, CFrame.new(-side * 0.5, 0.5, 0) * basis)
		motor(limb.name .. " Hip", torso, limb.leg,
			CFrame.new(side, -1, 0) * basis, CFrame.new(side * 0.5, 1, 0) * basis)
	end

	-- Cabeza, tres ojos oscuros con reflejos y la mandíbula dentada.
	oval(head, "Cráneo", Vector3.new(1.56, 1.39, 1.13), Vector3.new(0, 0.12, -0.03), skinLight)
	oval(head, "Mandíbula", Vector3.new(1.23, 0.61, 0.91), Vector3.new(0, -0.34, -0.14), skin)
	for _, eye in ipairs({
		{ x = -0.36, y = 0.20, z = -0.51, width = 0.34 },
		{ x = 0.36, y = 0.20, z = -0.51, width = 0.34 },
		{ x = 0, y = 0.51, z = -0.49, width = 0.29 },
	}) do
		local center = Vector3.new(eye.x, eye.y, eye.z)
		oval(head, "Borde del ojo", Vector3.new(eye.width + 0.14, 0.33, 0.20), center, groove)
		oval(head, "Ojo", Vector3.new(eye.width, 0.245, 0.20), center - Vector3.zAxis * 0.082, eyeColor)
		oval(head, "Reflejo", Vector3.new(0.074, 0.070, 0.025),
			center + Vector3.new(-0.039, 0.046, -0.17), Color3.fromRGB(203, 183, 168))
	end
	oval(head, "Sonrisa", Vector3.new(1.02, 0.32, 0.16), Vector3.new(0, -0.255, -0.565), mouthColor)
	for index = -4, 4 do
		local x = index * 0.104
		local rise = 0.085 * (index / 4) ^ 2
		local z = -0.64 + math.abs(index) * 0.009
		detail(head, "WedgePart", "Colmillo superior", Vector3.new(0.075, 0.115, 0.07),
			CFrame.new(x, -0.24 + rise, z) * CFrame.Angles(0, 0, math.pi + index * 0.06), bone)
		if math.abs(index) < 4 then
			detail(head, "WedgePart", "Colmillo inferior", Vector3.new(0.064, 0.084, 0.07),
				CFrame.new(x + 0.040, -0.345 + rise, z + 0.008) * CFrame.Angles(0, 0, index * -0.07), boneShade)
		end
	end

	for _, side in ipairs({ -1, 1 }) do
		local horn = {
			Vector3.new(side * 0.61, 0.53, -0.02),
			Vector3.new(side * 0.78, 0.73, -0.03),
			Vector3.new(side * 0.83, 0.94, -0.05),
			Vector3.new(side * 0.79, 1.14, -0.075),
			Vector3.new(side * 0.72, 1.31, -0.095),
			Vector3.new(side * 0.74, 1.44, -0.11),
		}
		curved(head, "Cuerno curvo", horn, { 0.31, 0.28, 0.21, 0.14, 0.075 }, hornColor)
		for index = 1, 4 do
			local from, to = horn[index], horn[index + 1]
			local width = ({ 0.30, 0.27, 0.21, 0.15 })[index]
			rod(head, "Estría del cuerno", from:Lerp(to, 0.34), from:Lerp(to, 0.48), width, boneShade)
		end
	end

	-- Relieve del tórax y del abdomen. El frente del rig mira hacia -Z.
	oval(torso, "Esternón", Vector3.new(0.22, 0.96, 0.20), Vector3.new(0, 0.43, -0.56), bone)
	for _, side in ipairs({ -1, 1 }) do
		for row = 0, 4 do
			local y = 0.76 - row * 0.201
			local outer = 0.85 - row * 0.042
			local ribPoints = {
				Vector3.new(side * 0.11, y - 0.06, -0.63),
				Vector3.new(side * 0.38, y - 0.15, -0.647),
				Vector3.new(side * 0.66, y - 0.09, -0.605),
				Vector3.new(side * outer, y + 0.025, -0.536),
			}
			curved(torso, "Costilla", ribPoints, { 0.116, 0.107, 0.086 }, if row % 2 == 0 then bone else boneShade:Lerp(bone, 0.6))
		end
		for row = 0, 2 do
			oval(torso, "Relieve abdominal", Vector3.new(0.46, 0.235, 0.16),
				Vector3.new(side * 0.284, -0.34 - row * 0.2, -0.526), skinLight, side * 0.16)
		end
	end

	local function vein(host, x, y, sign)
		local points = {
			Vector3.new(x, y, -0.509),
			Vector3.new(x - sign * 0.14, y - 0.25, -0.515),
			Vector3.new(x - sign * 0.09, y - 0.51, -0.516),
			Vector3.new(x - sign * 0.22, y - 0.73, -0.493),
		}
		curved(host, "Veta", points, { 0.058, 0.049, 0.037 }, groove)
	end

	for _, limb in ipairs({
		{ arm = rightArm, leg = rightLeg, side = 1 },
		{ arm = leftArm, leg = leftLeg, side = -1 },
	}) do
		local side = limb.side
		oval(limb.arm, "Hombro nudoso", Vector3.new(0.86, 0.48, 0.22), Vector3.new(0, 0.73, -0.47), skinLight, side * 0.08)
		oval(limb.leg, "Rodilla nudosa", Vector3.new(0.55, 0.61, 0.20), Vector3.new(0, -0.12, -0.49), skinLight, side * -0.12)
		vein(limb.arm, side * 0.31, 0.51, side)
		vein(limb.arm, side * 0.21, -0.20, side)
		vein(limb.leg, side * 0.26, 0.79, side)
		vein(limb.leg, -side * 0.15, -0.20, -side)

		oval(limb.arm, "Palma", Vector3.new(0.64, 0.43, 0.57), Vector3.new(0, -1.055, -0.04), skinDark)
		for finger = 0, 2 do
			local x = side * (0.04 + finger * 0.143)
			curved(limb.arm, "Garra", {
				Vector3.new(x, -1.13, -0.175),
				Vector3.new(x + side * 0.06, -1.33, -0.249),
				Vector3.new(x + side * 0.025, -1.49 - finger * 0.035, -0.321),
				Vector3.new(x - side * 0.085, -1.61 - finger * 0.034, -0.405),
			}, { 0.16, 0.12, 0.059 }, skinDark)
		end
		curved(limb.arm, "Garra del pulgar", {
			Vector3.new(-side * 0.24, -1.05, -0.12),
			Vector3.new(-side * 0.40, -1.21, -0.20),
			Vector3.new(-side * 0.34, -1.37, -0.31),
			Vector3.new(-side * 0.20, -1.45, -0.40),
		}, { 0.18, 0.12, 0.060 }, skinDark)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = MAX_HEALTH
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	Instance.new("Animator").Parent = humanoid

	model.PrimaryPart = root
	root.Anchored = false
	return model
end

if script and script:IsA("ModuleScript") then
	return build
end

assert(not workspace:FindFirstChild("Monstruo_Base"), "Renombra primero el Monstruo_Base existente.")
local origin = Vector3.new(0, 0, 0)
local params = RaycastParams.new()
params.RespectCanCollide = true
local floor = workspace:Raycast(origin + Vector3.yAxis * 200, -Vector3.yAxis * 500, params)
local model = build(CFrame.new((if floor then floor.Position else origin) + Vector3.yAxis * 3.05))
model.Parent = workspace
game:GetService("Selection"):Set({ model })
return model
