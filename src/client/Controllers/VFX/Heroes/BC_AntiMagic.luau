--!strict
-- Efectos visuales en cliente del Anulador de Magia (BC_AntiMagic):
--   Tajo Antimagia (cuerpo a cuerpo), Ráfagas de Antimagia (a distancia), Cambio de Arma,
--   Tornado de Antimagia, Cuerno de Toro, Incapacitación, Unión (alas + aura carmesí/negra) y Anulación.
-- Todo ocurre en el cliente (Regla 4 de GEMINI.md).
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ThirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(ThirdParty:WaitForChild("spr"))
local CameraController = require(script.Parent.Parent.Parent:WaitForChild("CameraController"))

local AntiMagicVFX = {}

type UnionRig = {
	Highlight: Highlight,
	Ring: BasePart,
	LeftWing: BasePart,
	RightWing: BasePart,
}

local burstProjectiles: { [number]: { Outer: BasePart, Core: BasePart } } = {}
local unionAuras: { [Model]: UnionRig } = {}

local BLACK_MATTE = Color3.fromRGB(16, 12, 20)
local CRIMSON_NEON = Color3.fromRGB(220, 32, 52)
local UNION_CRIMSON = Color3.fromRGB(255, 55, 78)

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

local function makePart(
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Parent = getVfxFolder()
	return p
end

--------------------------------------------------------------------
-- ATAQUE BÁSICO CUERPO A CUERPO: Tajo Antimagia con espadón
--------------------------------------------------------------------
function AntiMagicVFX.SpawnMeleeSlash(origin: Vector3, direction: Vector3, range: number, isUnion: boolean)
	local accentColor = if isUnion then UNION_CRIMSON else CRIMSON_NEON
	local bladeWidth = math.max(7, range * 1.05)

	local arcOuter = makePart(
		"AntiMagicSlashOuter",
		Enum.PartType.Block,
		Vector3.new(bladeWidth, 0.45, 2.2),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.15
	)
	local arcEdge = makePart(
		"AntiMagicSlashEdge",
		Enum.PartType.Block,
		Vector3.new(bladeWidth * 1.04, 0.55, 0.85),
		accentColor,
		Enum.Material.Neon,
		0.1
	)

	local startPos = origin + direction * (range * 0.42)
	local endPos = origin + direction * (range * 0.78)
	local baseRot = CFrame.lookAt(Vector3.zero, direction)
	local sweepTilt = CFrame.Angles(0, 0, math.rad(-14))

	arcOuter.CFrame = CFrame.new(startPos) * baseRot * sweepTilt
	arcEdge.CFrame = CFrame.new(startPos + direction * 0.85) * baseRot * sweepTilt

	local info = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local t1 = TweenService:Create(arcOuter, info, {
		CFrame = CFrame.new(endPos) * baseRot * CFrame.Angles(0, 0, math.rad(14)),
		Size = Vector3.new(bladeWidth * 1.25, 0.2, 2.8),
		Transparency = 1,
	})
	local t2 = TweenService:Create(arcEdge, info, {
		CFrame = CFrame.new(endPos + direction * 1.1) * baseRot * CFrame.Angles(0, 0, math.rad(14)),
		Size = Vector3.new(bladeWidth * 1.28, 0.25, 1.1),
		Transparency = 1,
	})
	t1:Play()
	t2:Play()
	t1.Completed:Connect(function()
		arcOuter:Destroy()
	end)
	t2.Completed:Connect(function()
		arcEdge:Destroy()
	end)

	CameraController.ShakeOnce(if isUnion then 0.38 else 0.24, 10, 0.02, 0.14, origin)
end

--------------------------------------------------------------------
-- ATAQUE BÁSICO A DISTANCIA: Pequeñas ráfagas de Antimagia
--------------------------------------------------------------------
function AntiMagicVFX.SpawnRangedBurstBolt(
	castId: number,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	range: number,
	isUnion: boolean
)
	local accentColor = if isUnion then UNION_CRIMSON else CRIMSON_NEON
	local outer = makePart(
		"AntiMagicBurstOuter",
		Enum.PartType.Block,
		Vector3.new(2.2, 0.35, 1.6),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.1
	)
	local core = makePart(
		"AntiMagicBurstCore",
		Enum.PartType.Block,
		Vector3.new(2.5, 0.42, 0.65),
		accentColor,
		Enum.Material.Neon,
		0.05
	)

	outer.CFrame = CFrame.lookAt(origin, origin + direction)
	core.CFrame = CFrame.lookAt(origin + direction * 0.45, origin + direction * 4)
	burstProjectiles[castId] = { Outer = outer, Core = core }

	local duration = range / math.max(1, speed)
	local targetOuter = CFrame.lookAt(origin + direction * range, origin + direction * (range + 4))
	local targetCore = CFrame.lookAt(origin + direction * (range + 0.45), origin + direction * (range + 4))
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)

	local t1 = TweenService:Create(outer, info, { CFrame = targetOuter, Transparency = 0.75 })
	local t2 = TweenService:Create(core, info, { CFrame = targetCore, Transparency = 0.65 })
	t1:Play()
	t2:Play()
	t1.Completed:Connect(function()
		if burstProjectiles[castId] and burstProjectiles[castId].Outer == outer then
			burstProjectiles[castId] = nil
		end
		if outer.Parent then
			outer:Destroy()
		end
		if core.Parent then
			core:Destroy()
		end
	end)
end

function AntiMagicVFX.SpawnRangedImpact(castId: number, position: Vector3)
	local entry = burstProjectiles[castId]
	if entry then
		burstProjectiles[castId] = nil
		if entry.Outer.Parent then
			entry.Outer:Destroy()
		end
		if entry.Core.Parent then
			entry.Core:Destroy()
		end
	end

	local spark = makePart(
		"AntiMagicBurstImpact",
		Enum.PartType.Ball,
		Vector3.new(1.1, 1.1, 1.1),
		CRIMSON_NEON,
		Enum.Material.Neon,
		0.1
	)
	spark.Position = position

	local pop = TweenService:Create(
		spark,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(3.2, 3.2, 3.2), Transparency = 1 }
	)
	pop:Play()
	pop.Completed:Connect(function()
		spark:Destroy()
	end)
end

--------------------------------------------------------------------
-- CAMBIO DE ARMA (F): Destello y etiqueta de postura activa
--------------------------------------------------------------------
function AntiMagicVFX.SpawnWeaponSwap(position: Vector3, stance: string)
	local color = if stance == "Ranged" then UNION_CRIMSON else Color3.fromRGB(165, 28, 45)
	local ring = makePart(
		"WeaponSwapRing",
		Enum.PartType.Cylinder,
		Vector3.new(0.22, 3.2, 3.2),
		color,
		Enum.Material.Neon,
		0.15
	)
	ring.CFrame = CFrame.new(position.X, position.Y - 2.2, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	local anchor = makePart("WeaponSwapLabelAnchor", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), BLACK_MATTE, Enum.Material.SmoothPlastic, 1)
	anchor.Position = position + Vector3.new(0, 2.2, 0)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 145, 0, 32)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = if stance == "Ranged" then "MODO: A DISTANCIA" else "MODO: CUERPO A CUERPO"
	lbl.TextColor3 = Color3.fromRGB(255, 110, 125)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local ringOut = TweenService:Create(
		ring,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.22, 11, 11), Transparency = 1 }
	)
	local rise = TweenService:Create(
		anchor,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 2.4, 0) }
	)
	local fadeLbl = TweenService:Create(
		lbl,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	ringOut:Play()
	rise:Play()
	fadeLbl:Play()
	ringOut.Completed:Connect(function()
		ring:Destroy()
	end)
	rise.Completed:Connect(function()
		anchor:Destroy()
	end)
end

--------------------------------------------------------------------
-- Las cintas nacen en el primer tajo y se ensanchan al subir.
function AntiMagicVFX.SpawnTornado(casterUserId: number, radius: number, duration: number, isUnion: boolean, startedAt: number?)
	local caster = Players:GetPlayerByUserId(casterUserId)
	local character = caster and caster.Character
	if not caster or not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then return end
	local start = startedAt or workspace:GetServerTimeNow()
	local baseRadius = radius / (if isUnion then 1.2 else 1)
	local violet = Color3.fromRGB(175, 90, 255)
	local anchor = Instance.new("Attachment")
	anchor.Name = "AntiMagicVortex"
	anchor.Position = Vector3.new(0, -2.58, 0)
	anchor.Parent = root

	local function particles(texture: string, tint: Color3, lifetime: number, rate: number): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/" .. texture .. "_main.dds"
		emitter.Lifetime = NumberRange.new(lifetime)
		emitter.Color = ColorSequence.new(tint)
		emitter.Rate = rate
		emitter.LightInfluence = 0
		emitter.Transparency = NumberSequence.new(0.16, 1)
		emitter.Speed = NumberRange.new(0.001)
		emitter.Parent = anchor
		return emitter
	end
	local ground = particles("explosion01_shockwave", CRIMSON_NEON, 0.25, 4)
	ground.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ground.LockedToPart = true
	ground.LightEmission = 0.6
	local mist = particles("smoke", BLACK_MATTE, 0.54, 23)
	mist.Speed = NumberRange.new(5, 12)
	mist.SpreadAngle = Vector2.new(65, 65)
	mist.RotSpeed = NumberRange.new(150, 300)
	mist.Size = NumberSequence.new(1.2, 4)
	mist.Transparency = NumberSequence.new(0.5, 1)
	local sparks = particles("sparkles", violet, 0.43, 32)
	sparks.Speed = NumberRange.new(12, 28)
	sparks.SpreadAngle = Vector2.new(76, 76)
	sparks.Color = ColorSequence.new(UNION_CRIMSON, violet)
	sparks.LightEmission = 0.9
	sparks.Size = NumberSequence.new(0.65, 0.05)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel

	local bands = {}
	for i = 1, 5 do
		local points: {Attachment} = {}
		local strips: {Beam} = {}
		for j = 1, 5 do
			local point = Instance.new("Attachment")
			point.Parent = root
			points[j] = point
			if j > 1 then
				for layer = 1, 2 do
					local beam = Instance.new("Beam")
					beam.Attachment0 = points[j - 1]
					beam.Attachment1 = point
					beam.FaceCamera = true
					beam.Segments = 10
					beam.LightInfluence = 0
					beam.LightEmission = if layer == 1 then 0 else 0.85
					beam.Color = ColorSequence.new(if layer == 1 then BLACK_MATTE elseif i % 2 == 0 then violet else UNION_CRIMSON)
					beam.Transparency = NumberSequence.new(if layer == 1 then 0.25 else 0.08, if layer == 1 then 0.48 else 0.32)
					beam.Parent = anchor
					table.insert(strips, beam)
				end
			end
		end
		table.insert(bands, {points = points, strips = strips})
	end

	local lastRadius = 0
	local shaken = false
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local elapsed = math.max(0, workspace:GetServerTimeNow() - start)
		local remaining = duration - elapsed
		if remaining <= 0 or not root.Parent or caster.Character ~= character or humanoid.Health <= 0 then
			connection:Disconnect()
			anchor:Destroy()
			for _, band in bands do
				for _, point in band.points do point:Destroy() end
			end
			return
		end
		local union = character:GetAttribute("ActiveBuffId") == "DevilUnion"
		local reach = baseRadius * (if union then 1.2 else 1)
		if reach ~= lastRadius then
			ground.Size = NumberSequence.new(reach * 1.75, reach * 2)
			ground:Emit(1)
			lastRadius = reach
		end
		if not shaken and elapsed >= 0.24 then
			shaken = true
			CameraController.ShakeOnce(if union then 0.88 else 0.58, 11, 0.03, 0.24, root.Position)
			sparks:Emit(14)
		end
		for i, band in bands do
			local growth = math.clamp(math.min((elapsed - (i - 1) * 0.105) / 0.28, remaining / 0.21), 0, 1)
			local width = growth * (if union then 1.2 else 1)
			local distance = reach * (if i == 1 then 1 else 0.18 + i * 0.105) * growth
			local phase = elapsed * (11 + i * 0.8) + i * 2
			for j, point in band.points do
				local angle = phase + (j - 1) * math.pi / 2
				local height = -2.4 + growth * ((i - 1) * 1.85 + (j - 1) * 0.39)
				point.CFrame = CFrame.Angles(0, angle, 0) * CFrame.new(0, height, distance)
			end
			for j, beam in band.strips do
				local arc = math.ceil(j / 2)
				local thickness = width * (if j % 2 == 1 then 0.58 + i * 0.12 else 0.17)
				beam.Width0 = thickness * (5 - arc) / 4
				beam.Width1 = thickness * (4 - arc) / 4
				beam.CurveSize0 = distance * 0.5523
				beam.CurveSize1 = distance * 0.5523
			end
		end
	end)
end

--------------------------------------------------------------------
-- CUERNO DE TORO (E): Estelas cornudas en V que dejan ver la carga con espada + impacto
--------------------------------------------------------------------
function AntiMagicVFX.SpawnBullCharge(
	casterUserId: number,
	origin: Vector3,
	direction: Vector3,
	duration: number,
	isUnion: boolean
)
	local accentColor = if isUnion then UNION_CRIMSON else CRIMSON_NEON
	local hornLeft = makePart(
		"BullThrustHornLeft",
		Enum.PartType.Block,
		Vector3.new(0.32, 0.42, 4.4),
		accentColor,
		Enum.Material.Neon,
		0.18
	)
	local hornRight = makePart(
		"BullThrustHornRight",
		Enum.PartType.Block,
		Vector3.new(0.32, 0.42, 4.4),
		accentColor,
		Enum.Material.Neon,
		0.18
	)
	local windStreak = makePart(
		"BullThrustWindStreak",
		Enum.PartType.Block,
		Vector3.new(3.2, 0.14, 5.2),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.45
	)

	hornLeft.CFrame = CFrame.lookAt(origin + direction * 2.5, origin + direction * 6)
	hornRight.CFrame = CFrame.lookAt(origin + direction * 2.5, origin + direction * 6)
	windStreak.CFrame = CFrame.lookAt(origin + direction * 2.0, origin + direction * 6)

	spr.target(hornLeft, 0.7, 16, { Size = Vector3.new(0.45, 0.58, 5.2) })
	spr.target(hornRight, 0.7, 16, { Size = Vector3.new(0.45, 0.58, 5.2) })

	local caster = Players:GetPlayerByUserId(casterUserId)
	local endsAt = os.clock() + duration
	task.spawn(function()
		while os.clock() < endsAt and hornLeft.Parent do
			local char = caster and caster.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local baseCF = root.CFrame
				hornLeft.CFrame = baseCF * CFrame.new(-1.45, -0.35, -3.2) * CFrame.Angles(0, math.rad(20), math.rad(-14))
				hornRight.CFrame = baseCF * CFrame.new(1.45, -0.35, -3.2) * CFrame.Angles(0, math.rad(-20), math.rad(14))
				windStreak.CFrame = baseCF * CFrame.new(0, -1.9, -2.4)
			end
			RunService.RenderStepped:Wait()
		end
		spr.stop(hornLeft)
		spr.stop(hornRight)
		if hornLeft.Parent then
			hornLeft:Destroy()
		end
		if hornRight.Parent then
			hornRight:Destroy()
		end
		if windStreak.Parent then
			windStreak:Destroy()
		end
	end)
end

function AntiMagicVFX.SpawnBullImpact(position: Vector3, radius: number, isUnion: boolean)
	local accentColor = if isUnion then UNION_CRIMSON else CRIMSON_NEON
	local ring = makePart(
		"BullThrustImpactRing",
		Enum.PartType.Cylinder,
		Vector3.new(0.32, 2.5, 2.5),
		accentColor,
		Enum.Material.Neon,
		0.15
	)
	ring.CFrame = CFrame.new(position.X, position.Y - 2.3, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	local dome = makePart(
		"BullThrustDome",
		Enum.PartType.Ball,
		Vector3.new(2.0, 2.0, 2.0),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.25
	)
	dome.Position = position

	CameraController.ShakeOnce(if isUnion then 1.35 else 0.95, 14, 0.03, 0.30, position)

	local d = radius * 2
	local tRing = TweenService:Create(
		ring,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.32, d * 1.15, d * 1.15), Transparency = 1 }
	)
	local tDome = TweenService:Create(
		dome,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(d * 0.9, d * 0.9, d * 0.9), Transparency = 1 }
	)
	tRing:Play()
	tDome:Play()
	tRing.Completed:Connect(function()
		ring:Destroy()
	end)
	tDome.Completed:Connect(function()
		dome:Destroy()
	end)
end

function AntiMagicVFX.SpawnStunEffect(enemy: Model?, position: Vector3, duration: number)
	local halo = makePart(
		"AntiMagicStunHalo",
		Enum.PartType.Cylinder,
		Vector3.new(0.18, 3.2, 3.2),
		UNION_CRIMSON,
		Enum.Material.Neon,
		0.25
	)
	halo.CFrame = CFrame.new(position + Vector3.new(0, 3.8, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 120, 0, 28)
	gui.StudsOffset = Vector3.new(0, 1.4, 0)
	gui.AlwaysOnTop = true
	gui.Parent = halo

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "INCAPACITADO"
	lbl.TextColor3 = Color3.fromRGB(255, 95, 115)
	lbl.TextStrokeTransparency = 0.2
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local endsAt = os.clock() + duration
	task.spawn(function()
		while os.clock() < endsAt and halo.Parent do
			if enemy and enemy.Parent then
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				if not eRoot or not eHum or eHum.Health <= 0 then
					break
				end
				halo.CFrame = CFrame.new(eRoot.Position + Vector3.new(0, 3.8, 0))
					* CFrame.Angles(0, os.clock() * 5, math.rad(90))
			end
			RunService.RenderStepped:Wait()
		end
		if halo.Parent then
			halo:Destroy()
		end
	end)
end

--------------------------------------------------------------------
-- UNIÓN (R): Estallido de activación + manto negro/carmesí y alas
--------------------------------------------------------------------
function AntiMagicVFX.SpawnUnionActivation(position: Vector3)
	local pillar = makePart(
		"DevilUnionPillar",
		Enum.PartType.Cylinder,
		Vector3.new(28, 4, 4),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.15
	)
	pillar.CFrame = CFrame.new(position + Vector3.new(0, 9, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local wave = makePart(
		"DevilUnionShockwave",
		Enum.PartType.Cylinder,
		Vector3.new(0.35, 3, 3),
		UNION_CRIMSON,
		Enum.Material.Neon,
		0.12
	)
	wave.CFrame = CFrame.new(position.X, position.Y - 2.4, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	CameraController.ShakeOnce(1.6, 12, 0.04, 0.40, position)

	local pOut = TweenService:Create(
		pillar,
		TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(32, 16, 16), Transparency = 1 }
	)
	local wOut = TweenService:Create(
		wave,
		TweenInfo.new(0.44, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.35, 28, 28), Transparency = 1 }
	)
	pOut:Play()
	wOut:Play()
	pOut.Completed:Connect(function()
		pillar:Destroy()
	end)
	wOut.Completed:Connect(function()
		wave:Destroy()
	end)
end

--------------------------------------------------------------------
-- ANULACIÓN DE ATAQUES MÁGICOS (ESPECIALES) DURANTE UNIÓN
--------------------------------------------------------------------
function AntiMagicVFX.SpawnAntiMagicNegate(position: Vector3)
	local slash1 = makePart(
		"AntiMagicNegateSlash1",
		Enum.PartType.Block,
		Vector3.new(4.2, 0.35, 0.55),
		UNION_CRIMSON,
		Enum.Material.Neon,
		0.1
	)
	local slash2 = makePart(
		"AntiMagicNegateSlash2",
		Enum.PartType.Block,
		Vector3.new(4.2, 0.35, 0.55),
		BLACK_MATTE,
		Enum.Material.SmoothPlastic,
		0.1
	)
	local baseCF = CFrame.new(position + Vector3.new(0, 1.2, 0))
	slash1.CFrame = baseCF * CFrame.Angles(0, 0, math.rad(42))
	slash2.CFrame = baseCF * CFrame.Angles(0, 0, math.rad(-42))

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 115, 0, 30)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.Parent = slash1

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "¡ANULADO!"
	lbl.TextColor3 = Color3.fromRGB(255, 85, 105)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local t1 = TweenService:Create(slash1, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = slash1.Position + Vector3.new(0, 1.4, 0),
		Transparency = 1,
	})
	local t2 = TweenService:Create(slash2, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = slash2.Position + Vector3.new(0, 1.4, 0),
		Transparency = 1,
	})
	local tLbl = TweenService:Create(lbl, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	t1:Play()
	t2:Play()
	tLbl:Play()
	t1.Completed:Connect(function()
		slash1:Destroy()
	end)
	t2.Completed:Connect(function()
		slash2:Destroy()
	end)
end

RunService.RenderStepped:Connect(function()
	local activeChars: { [Model]: boolean } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:GetAttribute("ActiveBuffId") == "DevilUnion" then
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 then
				activeChars[char] = true
				local rig = unionAuras[char]
				if not rig or not rig.Ring.Parent then
					local hl = Instance.new("Highlight")
					hl.Name = "DevilUnionHighlight"
					hl.FillColor = BLACK_MATTE
					hl.FillTransparency = 0.42
					hl.OutlineColor = UNION_CRIMSON
					hl.OutlineTransparency = 0
					hl.Parent = char

					local ring = makePart(
						"DevilUnionRing",
						Enum.PartType.Cylinder,
						Vector3.new(0.18, 9, 9),
						UNION_CRIMSON,
						Enum.Material.Neon,
						0.42
					)
					local leftWing = makePart(
						"DevilUnionLeftWing",
						Enum.PartType.Block,
						Vector3.new(2.6, 3.8, 0.35),
						BLACK_MATTE,
						Enum.Material.SmoothPlastic,
						0.22
					)
					local rightWing = makePart(
						"DevilUnionRightWing",
						Enum.PartType.Block,
						Vector3.new(2.6, 3.8, 0.35),
						UNION_CRIMSON,
						Enum.Material.Neon,
						0.35
					)
					rig = { Highlight = hl, Ring = ring, LeftWing = leftWing, RightWing = rightWing }
					unionAuras[char] = rig
				end

				local pulse = 8.6 + math.sin(os.clock() * 10) * 0.85
				rig.Ring.Size = Vector3.new(0.18, pulse, pulse)
				rig.Ring.CFrame = CFrame.new(root.Position.X, root.Position.Y - 2.7, root.Position.Z)
					* CFrame.Angles(0, 0, math.rad(90))

				local flap = math.sin(os.clock() * 8) * 0.14
				rig.LeftWing.CFrame = root.CFrame
					* CFrame.new(-1.85, 0.9, 1.1)
					* CFrame.Angles(math.rad(14), math.rad(28) + flap, math.rad(18))
				rig.RightWing.CFrame = root.CFrame
					* CFrame.new(1.85, 0.9, 1.1)
					* CFrame.Angles(math.rad(14), math.rad(-28) - flap, math.rad(-18))
			end
		end
	end

	for char, rig in pairs(unionAuras) do
		if not activeChars[char] then
			if rig.Highlight.Parent then
				rig.Highlight:Destroy()
			end
			if rig.Ring.Parent then
				rig.Ring:Destroy()
			end
			if rig.LeftWing.Parent then
				rig.LeftWing:Destroy()
			end
			if rig.RightWing.Parent then
				rig.RightWing:Destroy()
			end
			unionAuras[char] = nil
		end
	end
end)

return AntiMagicVFX
