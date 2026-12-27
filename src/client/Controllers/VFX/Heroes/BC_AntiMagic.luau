--!strict
-- Efectos visuales en cliente del Anulador de Magia (BC_AntiMagic):
--   Tajo Antimagia (cuerpo a cuerpo), Ráfagas de Antimagia (a distancia), Cambio de Arma,
--   Tornado de Antimagia, Cuerno de Toro (carga, arrastre e incapacitación), Unión (aura carmesí/negra) y Anulación.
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
local vortices: {[number]: {id: number, stop: () -> ()}} = {}

function AntiMagicVFX.CancelTornado(userId: number, castId: number)
	local active = vortices[userId]
	if active and active.id == castId then active.stop() end
end

-- Torbellino horizontal concéntrico estilo Blade Fury en negro total (sigue al personaje en movimiento)
local PURE_BLACK = Color3.fromRGB(3, 3, 5)
local DEEP_INK = Color3.fromRGB(10, 10, 14)

type BladeRingSpec = {
	RadiusScale: number,
	HeightOffset: number,
	WidthBase: number,
	WidthScaleByRadius: boolean,
	Color: Color3,
	StartTrans: number,
	EndTrans: number,
	Speed: number,
	PhaseOffset: number,
	RadialWave: number,
	HeightWave: number,
}

local BLADE_FURY_RINGS: { BladeRingSpec } = {
	-- 1) Banda interna ancha de barrido (smear)
	{
		RadiusScale = 0.56,
		HeightOffset = -0.15,
		WidthBase = 0.40,
		WidthScaleByRadius = true,
		Color = PURE_BLACK,
		StartTrans = 0.22,
		EndTrans = 0.96,
		Speed = 16.0,
		PhaseOffset = 0.0,
		RadialWave = 0.05,
		HeightWave = 0.0,
	},
	-- 2) Banda media de barrido
	{
		RadiusScale = 0.78,
		HeightOffset = 0.05,
		WidthBase = 0.22,
		WidthScaleByRadius = true,
		Color = PURE_BLACK,
		StartTrans = 0.12,
		EndTrans = 0.98,
		Speed = 18.5,
		PhaseOffset = 0.85,
		RadialWave = 0.03,
		HeightWave = 0.0,
	},
	-- 3) Aro principal nítido exterior
	{
		RadiusScale = 0.94,
		HeightOffset = 0.22,
		WidthBase = 1.20,
		WidthScaleByRadius = false,
		Color = Color3.fromRGB(2, 2, 4),
		StartTrans = 0.02,
		EndTrans = 0.78,
		Speed = 21.0,
		PhaseOffset = 1.7,
		RadialWave = 0.0,
		HeightWave = 0.0,
	},
	-- 4) Aro secundario concéntrico interior
	{
		RadiusScale = 0.87,
		HeightOffset = 0.38,
		WidthBase = 0.42,
		WidthScaleByRadius = false,
		Color = DEEP_INK,
		StartTrans = 0.08,
		EndTrans = 0.86,
		Speed = 19.5,
		PhaseOffset = 2.4,
		RadialWave = 0.0,
		HeightWave = 0.0,
	},
	-- 5) Filamento cortante exterior 1
	{
		RadiusScale = 1.03,
		HeightOffset = 0.50,
		WidthBase = 0.18,
		WidthScaleByRadius = false,
		Color = PURE_BLACK,
		StartTrans = 0.08,
		EndTrans = 0.90,
		Speed = 23.0,
		PhaseOffset = 0.4,
		RadialWave = 0.0,
		HeightWave = 0.20,
	},
	-- 6) Filamento cortante exterior 2 (opuesto)
	{
		RadiusScale = 1.08,
		HeightOffset = -0.35,
		WidthBase = 0.14,
		WidthScaleByRadius = false,
		Color = PURE_BLACK,
		StartTrans = 0.14,
		EndTrans = 0.92,
		Speed = 22.0,
		PhaseOffset = math.pi,
		RadialWave = 0.0,
		HeightWave = 0.0,
	},
}

function AntiMagicVFX.SpawnTornado(
	casterUserId: number,
	radius: number,
	duration: number,
	isUnion: boolean,
	startedAt: number?,
	castId: number,
	spinDuration: number?
)
	local caster = Players:GetPlayerByUserId(casterUserId)
	local character = caster and caster.Character
	if not caster or not character then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then return end
	local start = startedAt or workspace:GetServerTimeNow()
	if duration <= 0 or workspace:GetServerTimeNow() >= start + duration then return end
	local spinDur = math.max(0.05, spinDuration or 0.10)
	local previous = vortices[casterUserId]
	if previous then previous.stop() end
	local localCast = caster == Players.LocalPlayer
	local baseRadius = radius / (if isUnion then 1.2 else 1)

	local anchor = Instance.new("Attachment")
	anchor.Name = "AntiMagicVortex"
	local floorY = -humanoid.HipHeight - root.Size.Y / 2 + 0.12
	anchor.Position = Vector3.new(0, floorY, 0)
	anchor.Parent = root

	local function makeBlackEmitter(texture: string, lifetime: number, rate: number, startTrans: number): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/" .. texture .. "_main.dds"
		emitter.Lifetime = NumberRange.new(lifetime)
		emitter.Color = ColorSequence.new(PURE_BLACK)
		emitter.Rate = rate
		emitter.LightEmission = 0
		emitter.LightInfluence = 0
		emitter.Transparency = NumberSequence.new(startTrans, 1)
		emitter.Speed = NumberRange.new(0.001)
		emitter.Parent = anchor
		return emitter
	end

	local ground = makeBlackEmitter("explosion01_shockwave", 0.28, 3, 0.48)
	ground.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ground.LockedToPart = true

	local mist = makeBlackEmitter("smoke", 0.50, 16, 0.55)
	mist.Speed = NumberRange.new(4, 9)
	mist.SpreadAngle = Vector2.new(80, 80)
	mist.RotSpeed = NumberRange.new(120, 260)
	mist.Size = NumberSequence.new(1.1, 3.2)

	type RingRuntime = {
		Spec: BladeRingSpec,
		Points: { Attachment },
		Strips: { Beam },
	}
	local rings: { RingRuntime } = {}

	for _, spec in ipairs(BLADE_FURY_RINGS) do
		local points: { Attachment } = {}
		local strips: { Beam } = {}
		for j = 1, 5 do
			local point = Instance.new("Attachment")
			point.Parent = root
			points[j] = point
			if j > 1 then
				local beam = Instance.new("Beam")
				beam.Attachment0 = points[j - 1]
				beam.Attachment1 = point
				beam.FaceCamera = false
				beam.Segments = 10
				beam.LightEmission = 0
				beam.LightInfluence = 0
				beam.Color = ColorSequence.new(spec.Color)
				local segT0 = (j - 2) / 4
				local segT1 = (j - 1) / 4
				local tr0 = spec.StartTrans + (spec.EndTrans - spec.StartTrans) * segT0
				local tr1 = spec.StartTrans + (spec.EndTrans - spec.StartTrans) * segT1
				beam.Transparency = NumberSequence.new(tr0, tr1)
				beam.Enabled = false
				beam.Parent = anchor
				table.insert(strips, beam)
			end
		end
		table.insert(rings, { Spec = spec, Points = points, Strips = strips })
	end

	local lastRadius = 0
	local shaken = false
	local connection: RBXScriptConnection
	local function stop()
		vortices[casterUserId] = nil
		connection:Disconnect()
		if localCast then CameraController.SetAttackZoom(1) end
		anchor:Destroy()
		for _, ring in ipairs(rings) do
			for _, point in ipairs(ring.Points) do
				point:Destroy()
			end
		end
	end
	vortices[casterUserId] = { id = castId, stop = stop }

	connection = RunService.RenderStepped:Connect(function()
		local elapsed = math.max(0, workspace:GetServerTimeNow() - start)
		local remaining = duration - elapsed
		if remaining <= 0 or not root.Parent or caster.Character ~= character or humanoid.Health <= 0 then
			stop()
			return
		end
		if localCast then
			local zoom = 0.08 * math.clamp((elapsed - spinDur * 0.5) / 0.20, 0, 1) * math.min(1, remaining / 0.25)
			CameraController.SetAttackZoom(1 + zoom)
		end

		local union = character:GetAttribute("ActiveBuffId") == "DevilUnion"
		local reach = baseRadius * (if union then 1.2 else 1)
		if reach ~= lastRadius then
			ground.Size = NumberSequence.new(reach * 1.75, reach * 2.0)
			ground:Emit(1)
			lastRadius = reach
		end

		local open = math.clamp(elapsed / spinDur, 0, 1)
		local fadeOut = math.clamp(remaining / 0.25, 0, 1)
		local scale = open * fadeOut

		if elapsed >= spinDur and not shaken then
			shaken = true
			CameraController.ShakeOnce(if union then 0.72 else 0.48, 11, 0.02, 0.20, root.Position)
		end

		if remaining <= 0.25 then
			mist.Enabled = false
			ground.Enabled = false
		end

		for _, ring in ipairs(rings) do
			local spec = ring.Spec
			local radialMod = if spec.RadialWave > 0 then math.sin(elapsed * 9 + spec.PhaseOffset) * spec.RadialWave * reach else 0
			local distance = math.max(0.2, (reach * spec.RadiusScale + radialMod) * math.max(0.25, scale))
			local heightWave = if spec.HeightWave > 0 then math.sin(elapsed * 7.5 + spec.PhaseOffset) * spec.HeightWave else 0
			local height = spec.HeightOffset + heightWave
			local rotation = elapsed * spec.Speed + spec.PhaseOffset

			for j, point in ipairs(ring.Points) do
				local angle = rotation + (j - 1) * (math.pi * 0.5)
				local cosA = math.cos(angle)
				local sinA = math.sin(angle)
				local pos = Vector3.new(cosA * distance, height, sinA * distance)
				-- Axis (X) tangente al giro y SecondaryAxis (Y) radial para dejar la cinta plana en XZ
				local tangent = Vector3.new(-sinA, 0, cosA)
				local radial = Vector3.new(cosA, 0, sinA)
				point.CFrame = CFrame.fromMatrix(pos, tangent, radial)
			end

			local baseWidth = if spec.WidthScaleByRadius then spec.WidthBase * reach else spec.WidthBase
			local minRatio = if spec.WidthScaleByRadius then 0.22 else 0.23
			for j, beam in ipairs(ring.Strips) do
				beam.Enabled = scale > 0.01
				local t0 = (j - 1) / 4
				local t1 = j / 4
				beam.Width0 = baseWidth * scale * (1 - (1 - minRatio) * t0)
				beam.Width1 = baseWidth * scale * (1 - (1 - minRatio) * t1)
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

-- Polvo y chispas de fricción sobre los enemigos arrastrados por Cuerno de Toro
function AntiMagicVFX.SpawnBullDrag(enemy: Model?, duration: number, isUnion: boolean)
	if not enemy or not enemy.Parent then
		return
	end
	local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
	if not eRoot then
		return
	end
	local accentColor = if isUnion then UNION_CRIMSON else CRIMSON_NEON

	local att = Instance.new("Attachment")
	att.Name = "BullDragVFX"
	att.Position = Vector3.new(0, -1.8, 0)
	att.Parent = eRoot

	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(165, 145, 155), BLACK_MATTE)
	dust.Size = NumberSequence.new(0.9, 2.4)
	dust.Transparency = NumberSequence.new(0.35, 1)
	dust.Lifetime = NumberRange.new(0.22, 0.42)
	dust.Speed = NumberRange.new(4, 10)
	dust.SpreadAngle = Vector2.new(60, 60)
	dust.Rate = 34
	dust.LightInfluence = 0.8
	dust.Parent = att

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(accentColor, Color3.fromRGB(255, 210, 120))
	sparks.Size = NumberSequence.new(0.45, 0.05)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.Lifetime = NumberRange.new(0.18, 0.34)
	sparks.Speed = NumberRange.new(6, 14)
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Rate = 28
	sparks.LightEmission = 0.9
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Parent = att

	dust:Emit(8)
	sparks:Emit(10)

	task.delay(duration, function()
		if dust.Parent then
			dust.Enabled = false
		end
		if sparks.Parent then
			sparks.Enabled = false
		end
		task.delay(0.45, function()
			if att.Parent then
				att:Destroy()
			end
		end)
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

	local stunAtt = Instance.new("Attachment")
	stunAtt.Name = "StunSparkAttachment"
	stunAtt.Parent = halo

	local stunSparks = Instance.new("ParticleEmitter")
	stunSparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stunSparks.Color = ColorSequence.new(UNION_CRIMSON, Color3.fromRGB(255, 220, 110))
	stunSparks.Size = NumberSequence.new(0.55, 0.05)
	stunSparks.Transparency = NumberSequence.new(0.05, 1)
	stunSparks.Lifetime = NumberRange.new(0.28, 0.45)
	stunSparks.Speed = NumberRange.new(2, 6)
	stunSparks.SpreadAngle = Vector2.new(180, 35)
	stunSparks.Rate = 18
	stunSparks.LightEmission = 0.9
	stunSparks.LockedToPart = true
	stunSparks.Parent = stunAtt
	stunSparks:Emit(10)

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
-- UNIÓN (R): Estallido de activación + manto negro/carmesí y anillo (el modelo 3D cambia a AlterForm)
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
					rig = { Highlight = hl, Ring = ring }
					unionAuras[char] = rig
				end

				local pulse = 8.6 + math.sin(os.clock() * 10) * 0.85
				rig.Ring.Size = Vector3.new(0.18, pulse, pulse)
				rig.Ring.CFrame = CFrame.new(root.Position.X, root.Position.Y - 2.7, root.Position.Z)
					* CFrame.Angles(0, 0, math.rad(90))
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
			unionAuras[char] = nil
		end
	end
end)

return AntiMagicVFX
