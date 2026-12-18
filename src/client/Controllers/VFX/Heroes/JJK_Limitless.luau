--!strict
-- Efectos visuales en cliente del Hechicero del Infinito (JJK_Limitless):
--   Azul (LapseBlue), Rojo (ReversalRed), Púrpura (HollowPurple) y el anillo del Infinito.
-- Todo ocurre en el cliente (Regla 4 de GEMINI.md) para no replicar piezas desde el servidor.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraController = require(script.Parent.Parent.Parent:WaitForChild("CameraController"))

local LimitlessVFX = {}

local activeProjectiles: { [number]: BasePart } = {}
local auraRings: { [Model]: BasePart } = {}

local function getVfxFolder(): Folder
	local existing = workspace:FindFirstChild("ClientVFX")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientVFX"
	folder.Parent = workspace
	return folder
end

local function makeNeonPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.Parent = getVfxFolder()
	return part
end

--------------------------------------------------------------------
-- AZUL: Singularidad gravitatoria con anillos de succión hacia el centro
--------------------------------------------------------------------
function LimitlessVFX.SpawnBlue(center: Vector3, radius: number, duration: number, colorOverride: Color3?)
	local coreColor = colorOverride or Color3.fromRGB(55, 175, 255)
	local ringColor = if colorOverride then colorOverride:Lerp(Color3.new(1, 1, 1), 0.35) else Color3.fromRGB(145, 225, 255)
	local core = makeNeonPart(
		"LapseBlueCore",
		Enum.PartType.Ball,
		Vector3.new(1.5, 1.5, 1.5),
		coreColor,
		0.12
	)
	core.Position = center + Vector3.new(0, 1.2, 0)

	local light = Instance.new("PointLight")
	light.Color = coreColor
	light.Brightness = 3.5
	light.Range = radius * 1.4
	light.Parent = core

	-- Zona en el suelo indicando el radio real de atracción
	local groundDisk = makeNeonPart(
		"LapseBlueZone",
		Enum.PartType.Cylinder,
		Vector3.new(0.18, radius * 2, radius * 2),
		coreColor,
		0.72
	)
	groundDisk.CFrame = CFrame.new(center.X, center.Y - 2.6, center.Z) * CFrame.Angles(0, 0, math.rad(90))

	TweenService:Create(
		core,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = Vector3.new(5.2, 5.2, 5.2) }
	):Play()

	-- Pulsos concéntricos que se contraen hacia la singularidad
	task.spawn(function()
		local endsAt = os.clock() + duration
		while os.clock() < endsAt and core.Parent do
			local ring = makeNeonPart(
				"BlueVortexRing",
				Enum.PartType.Cylinder,
				Vector3.new(0.22, radius * 2, radius * 2),
				ringColor,
				0.42
			)
			ring.CFrame = CFrame.new(center.X, center.Y - 2.45, center.Z) * CFrame.Angles(0, 0, math.rad(90))

			local shrink = TweenService:Create(
				ring,
				TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Size = Vector3.new(0.22, 2.0, 2.0), Transparency = 0.95 }
			)
			shrink:Play()
			shrink.Completed:Connect(function()
				ring:Destroy()
			end)
			task.wait(0.32)
		end
	end)

	task.delay(math.max(0.1, duration - 0.22), function()
		if core.Parent then
			local out = TweenService:Create(
				core,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Size = Vector3.new(0.4, 0.4, 0.4), Transparency = 1 }
			)
			out:Play()
			out.Completed:Connect(function()
				core:Destroy()
			end)
		end
		if groundDisk.Parent then
			local diskOut = TweenService:Create(
				groundDisk,
				TweenInfo.new(0.22),
				{ Transparency = 1 }
			)
			diskOut:Play()
			diskOut.Completed:Connect(function()
				groundDisk:Destroy()
			end)
		end
	end)
end

--------------------------------------------------------------------
-- ROJO: Proyectil carmesí + onda explosiva de repulsión
--------------------------------------------------------------------
function LimitlessVFX.SpawnRedProjectile(castId: number, origin: Vector3, direction: Vector3, speed: number, range: number)
	local orb = makeNeonPart(
		"ReversalRedOrb",
		Enum.PartType.Ball,
		Vector3.new(2.8, 2.8, 2.8),
		Color3.fromRGB(255, 45, 75),
		0.05
	)
	orb.Position = origin
	activeProjectiles[castId] = orb

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 65, 85)
	light.Brightness = 4
	light.Range = 14
	light.Parent = orb

	local travelTime = range / math.max(1, speed)
	local flight = TweenService:Create(
		orb,
		TweenInfo.new(travelTime, Enum.EasingStyle.Linear),
		{ Position = origin + direction * range }
	)
	flight:Play()
	flight.Completed:Connect(function()
		if activeProjectiles[castId] == orb then
			activeProjectiles[castId] = nil
		end
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

function LimitlessVFX.SpawnRedImpact(castId: number, position: Vector3, radius: number, converged: boolean)
	local existing = activeProjectiles[castId]
	if existing then
		activeProjectiles[castId] = nil
		if existing.Parent then
			existing:Destroy()
		end
	end

	local blastColor = if converged
		then Color3.fromRGB(210, 65, 255)
		else Color3.fromRGB(255, 55, 80)

	local blast = makeNeonPart("ReversalRedBlast", Enum.PartType.Ball, Vector3.new(2, 2, 2), blastColor, 0.15)
	blast.Position = position

	local shockRing = makeNeonPart(
		"ReversalRedShock",
		Enum.PartType.Cylinder,
		Vector3.new(0.3, 2, 2),
		Color3.fromRGB(255, 175, 190),
		0.2
	)
	shockRing.CFrame = CFrame.new(position.X, position.Y - 2.4, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	if converged then
		CameraController.TriggerScreenShake(1.1, 0.25)
	else
		CameraController.TriggerScreenShake(0.55, 0.16)
	end

	local d = radius * 2
	local expand = TweenService:Create(
		blast,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(d, d, d), Transparency = 1 }
	)
	local ringExpand = TweenService:Create(
		shockRing,
		TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.3, d * 1.15, d * 1.15), Transparency = 1 }
	)
	expand:Play()
	ringExpand:Play()
	expand.Completed:Connect(function()
		blast:Destroy()
	end)
	ringExpand.Completed:Connect(function()
		shockRing:Destroy()
	end)
end

--------------------------------------------------------------------
-- PÚRPURA: Fusión de Azul + Rojo y esfera colosal en línea recta
--------------------------------------------------------------------
function LimitlessVFX.SpawnPurpleCharge(position: Vector3, direction: Vector3, duration: number)
	local right = direction:Cross(Vector3.new(0, 1, 0))
	if right.Magnitude < 0.05 then
		right = Vector3.new(1, 0, 0)
	else
		right = right.Unit
	end
	local mergePos = position + direction * 4

	local blueOrb = makeNeonPart(
		"PurpleChargeBlue",
		Enum.PartType.Ball,
		Vector3.new(2.6, 2.6, 2.6),
		Color3.fromRGB(55, 175, 255),
		0.1
	)
	blueOrb.Position = mergePos - right * 4.5

	local redOrb = makeNeonPart(
		"PurpleChargeRed",
		Enum.PartType.Ball,
		Vector3.new(2.6, 2.6, 2.6),
		Color3.fromRGB(255, 45, 75),
		0.1
	)
	redOrb.Position = mergePos + right * 4.5

	local core = makeNeonPart(
		"PurpleChargeCore",
		Enum.PartType.Ball,
		Vector3.new(0.6, 0.6, 0.6),
		Color3.fromRGB(185, 70, 255),
		0.25
	)
	core.Position = mergePos

	local convergeInfo = TweenInfo.new(duration, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	TweenService:Create(blueOrb, convergeInfo, { Position = mergePos, Size = Vector3.new(1.2, 1.2, 1.2) }):Play()
	TweenService:Create(redOrb, convergeInfo, { Position = mergePos, Size = Vector3.new(1.2, 1.2, 1.2) }):Play()
	local grow = TweenService:Create(
		core,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Size = Vector3.new(6.5, 6.5, 6.5), Transparency = 0.05 }
	)
	grow:Play()
	grow.Completed:Connect(function()
		blueOrb:Destroy()
		redOrb:Destroy()
		core:Destroy()
	end)
end

function LimitlessVFX.SpawnPurpleCast(origin: Vector3, direction: Vector3, speed: number, range: number, radius: number)
	local diameter = radius * 2
	local sphere = makeNeonPart(
		"HollowPurpleSphere",
		Enum.PartType.Ball,
		Vector3.new(diameter, diameter, diameter),
		Color3.fromRGB(175, 55, 255),
		0.08
	)
	sphere.Position = origin

	local innerCore = makeNeonPart(
		"HollowPurpleInner",
		Enum.PartType.Ball,
		Vector3.new(diameter * 0.55, diameter * 0.55, diameter * 0.55),
		Color3.fromRGB(245, 210, 255),
		0.15
	)
	innerCore.Position = origin

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(190, 80, 255)
	light.Brightness = 5
	light.Range = diameter * 2
	light.Parent = sphere

	CameraController.TriggerScreenShake(1.6, 0.45)

	local travelTime = range / math.max(1, speed)
	local targetPos = origin + direction * range

	local t1 = TweenService:Create(sphere, TweenInfo.new(travelTime, Enum.EasingStyle.Linear), { Position = targetPos })
	local t2 = TweenService:Create(innerCore, TweenInfo.new(travelTime, Enum.EasingStyle.Linear), { Position = targetPos })
	t1:Play()
	t2:Play()

	-- Estela de anillos violetas a lo largo del vector
	task.spawn(function()
		while sphere.Parent do
			local wake = makeNeonPart(
				"PurpleWake",
				Enum.PartType.Ball,
				Vector3.new(diameter * 0.85, diameter * 0.85, diameter * 0.85),
				Color3.fromRGB(150, 45, 240),
				0.55
			)
			wake.Position = sphere.Position
			local fade = TweenService:Create(
				wake,
				TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(diameter * 1.25, diameter * 1.25, diameter * 1.25), Transparency = 1 }
			)
			fade:Play()
			fade.Completed:Connect(function()
				wake:Destroy()
			end)
			task.wait(0.06)
		end
	end)

	t1.Completed:Connect(function()
		local fade1 = TweenService:Create(sphere, TweenInfo.new(0.22), { Transparency = 1 })
		local fade2 = TweenService:Create(innerCore, TweenInfo.new(0.22), { Transparency = 1 })
		fade1:Play()
		fade2:Play()
		fade1.Completed:Connect(function()
			sphere:Destroy()
			innerCore:Destroy()
		end)
	end)
end

--------------------------------------------------------------------
-- INFINITO: Anillo traslúcido en los pies de cualquier Gojo con la pasiva activa
--------------------------------------------------------------------
RunService.RenderStepped:Connect(function()
	local activeChars: { [Model]: boolean } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:GetAttribute("PassiveAuraId") == "Infinity" then
			local radius = (char:GetAttribute("PassiveAuraRadius") :: number?) or 0
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char:FindFirstChildOfClass("Humanoid")
			if radius > 0 and root and hum and hum.Health > 0 then
				activeChars[char] = true
				local ring = auraRings[char]
				if not ring or not ring.Parent then
					ring = makeNeonPart(
						"InfinityAuraRing",
						Enum.PartType.Cylinder,
						Vector3.new(0.12, radius * 2, radius * 2),
						Color3.fromRGB(155, 220, 255),
						0.82
					)
					auraRings[char] = ring
				end
				ring.Size = Vector3.new(0.12, radius * 2, radius * 2)
				ring.CFrame = CFrame.new(root.Position.X, root.Position.Y - 2.75, root.Position.Z)
					* CFrame.Angles(0, 0, math.rad(90))
			end
		end
	end

	for char, ring in pairs(auraRings) do
		if not activeChars[char] then
			if ring.Parent then
				ring:Destroy()
			end
			auraRings[char] = nil
		end
	end
end)

return LimitlessVFX
