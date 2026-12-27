--!strict
-- Efectos visuales en cliente del Elegido del Viento (BC_WindSpirit / Yuno):
--   * Diseñados con ParticleEmitters, Beams curvos y Trails texturizados por capas (regla LESSONS.md #1:
--     nunca bolas/bloques 3D opacos como humo o explosiones).
--   * Paleta cohesiva de 5 tonos: blanco viento, esmeralda Sylph, jade profundo, dorado espiritual y respaldo oscuro.
--   * Incluye a Bell (Sylph) orbitando el hombro de Yuno con resorte spr, ráfaga de 3.º impacto,
--     Media luna Kamaitachi, Halcón Blanco con alas de Beam, aura de Inmersión Espiritual,
--     tensado + Gran Flecha perforante y ruptura de obstáculos frágiles (FragileBreak).
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ThirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(ThirdParty:WaitForChild("spr"))
local CameraController = require(script.Parent.Parent.Parent:WaitForChild("CameraController"))

local WindSpiritVFX = {}

-- Paleta estricta de 5 colores de viento espiritual
local WIND_WHITE = Color3.fromRGB(236, 255, 246)
local SYLPH_EMERALD = Color3.fromRGB(68, 242, 158)
local DEEP_JADE = Color3.fromRGB(21, 158, 104)
local SPIRIT_GOLD = Color3.fromRGB(255, 226, 122)
local DARK_WIND_BACKING = Color3.fromRGB(5, 28, 19)

local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SHOCKWAVE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

type ArrowEntry = {
	Carrier: Part,
	Emitters: { ParticleEmitter },
	Trails: { Trail },
	Tween: Tween,
}

type DiveAuraEntry = {
	Character: Model,
	Highlight: Highlight,
	Attachment: Attachment,
	Motes: ParticleEmitter,
	RibbonLeft: Attachment,
	RibbonRight: Attachment,
	TailTrail: Trail,
	Light: PointLight,
}

type SylphEntry = {
	Player: Player,
	Character: Model,
	Carrier: Part,
	CoreEmitter: ParticleEmitter,
	WingEmitter: ParticleEmitter,
	RingEmitter: ParticleEmitter,
	Trail: Trail,
	Light: PointLight,
	Phase: number,
}

local activeArrows: { [number]: ArrowEntry } = {}
local diveAuras: { [Model]: DiveAuraEntry } = {}
local sylphCompanions: { [Player]: SylphEntry } = {}
local trackerStarted = false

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

-- Crea un portador invisible sin colisión (solo aloja Attachments, Beams, Trails y ParticleEmitters)
local function makeCarrier(name: string, cframe: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = cframe
	p.Parent = getVfxFolder()
	return p
end

local function makeAttachment(parent: Instance, pos: Vector3, name: string?): Attachment
	local att = Instance.new("Attachment")
	att.Name = name or "VFXAtt"
	att.Position = pos
	att.Parent = parent
	return att
end

local function colorSeq3(a: Color3, b: Color3, c: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.5, b),
		ColorSequenceKeypoint.new(1, c),
	})
end

local function makeBeam(
	parent: Instance,
	att0: Attachment,
	att1: Attachment,
	colorSeq: ColorSequence,
	width0: number,
	width1: number,
	curve0: number,
	curve1: number,
	lightEmission: number,
	transparencySeq: NumberSequence,
	segments: number?
): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = att0
	b.Attachment1 = att1
	b.Color = colorSeq
	b.Width0 = width0
	b.Width1 = width1
	b.CurveSize0 = curve0
	b.CurveSize1 = curve1
	b.LightEmission = lightEmission
	b.LightInfluence = if lightEmission <= 0 then 0 else 0.1
	b.FaceCamera = false
	b.Segments = segments or 22
	b.Transparency = transparencySeq
	b.Texture = TEX_SPARK
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureSpeed = 3.2
	b.Parent = parent
	return b
end

local function makeTrail(
	parent: Instance,
	att0: Attachment,
	att1: Attachment,
	colorSeq: ColorSequence,
	lifetime: number,
	lightEmission: number,
	startTrans: number
): Trail
	local tr = Instance.new("Trail")
	tr.Attachment0 = att0
	tr.Attachment1 = att1
	tr.Color = colorSeq
	tr.Lifetime = lifetime
	tr.MinLength = 0.05
	tr.LightEmission = lightEmission
	tr.LightInfluence = if lightEmission <= 0 then 0 else 0.08
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, startTrans),
		NumberSequenceKeypoint.new(0.65, math.clamp(startTrans + 0.35, 0, 1)),
		NumberSequenceKeypoint.new(1, 1),
	})
	tr.WidthScale = NumberSequence.new(1, 0)
	tr.Texture = TEX_SPARK
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.Parent = parent
	return tr
end

local function makeEmitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = texture
	pe.Rate = 0
	pe.LightEmission = 0.65
	pe.LightInfluence = 0
	for k, v in pairs(props) do
		(pe :: any)[k] = v
	end
	pe.Parent = parent
	return pe
end

local function destroyCarrierDelayed(carrier: Instance, delaySec: number)
	task.delay(delaySec, function()
		if carrier.Parent then
			carrier:Destroy()
		end
	end)
end

local function stopArrowEntry(castId: number)
	local entry = activeArrows[castId]
	if not entry then
		return
	end
	activeArrows[castId] = nil
	entry.Tween:Cancel()
	for _, em in ipairs(entry.Emitters) do
		em.Enabled = false
		em.Rate = 0
	end
	for _, tr in ipairs(entry.Trails) do
		tr.Enabled = false
	end
	destroyCarrierDelayed(entry.Carrier, 0.35)
end

--------------------------------------------------------------------
-- Acompañante visual Bell (Sylph) + seguimiento de Inmersión Espiritual
--------------------------------------------------------------------
local function removeSylph(player: Player)
	local entry = sylphCompanions[player]
	if not entry then
		return
	end
	sylphCompanions[player] = nil
	spr.stop(entry.Carrier)
	if entry.Carrier.Parent then
		entry.Carrier:Destroy()
	end
end

local function ensureSylph(player: Player, char: Model): SylphEntry
	local existing = sylphCompanions[player]
	if existing and existing.Character == char and existing.Carrier.Parent then
		return existing
	end
	removeSylph(player)

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local startPos = if root then root.Position + Vector3.new(2.2, 2.6, 1.0) else Vector3.zero
	local carrier = makeCarrier("SylphCompanion_" .. player.Name, CFrame.new(startPos))
	local topAtt = makeAttachment(carrier, Vector3.new(0, 0.45, 0), "SylphTop")
	local botAtt = makeAttachment(carrier, Vector3.new(0, -0.45, 0), "SylphBot")

	local coreEmitter = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, SYLPH_EMERALD),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.5, 1.35),
			NumberSequenceKeypoint.new(1, 0.7),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(0.45, 0.65),
		Speed = NumberRange.new(0.01, 0.2),
		Rate = 8,
		LockedToPart = true,
		LightEmission = 0.85,
		RotSpeed = NumberRange.new(-90, 90),
	})

	local wingEmitter = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = ColorSequence.new(SYLPH_EMERALD, DEEP_JADE),
		Size = NumberSequence.new(0.8, 1.85),
		Transparency = NumberSequence.new(0.35, 1),
		Lifetime = NumberRange.new(0.35, 0.5),
		Speed = NumberRange.new(0.5, 1.6),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 5,
		LockedToPart = true,
		LightEmission = 0.65,
	})

	local ringEmitter = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(SPIRIT_GOLD, SYLPH_EMERALD),
		Size = NumberSequence.new(0.28, 0.05),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(1.5, 4.0),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 4,
		LightEmission = 0.9,
	})

	local trail = makeTrail(
		carrier,
		topAtt,
		botAtt,
		ColorSequence.new(SYLPH_EMERALD, DEEP_JADE),
		0.32,
		0.7,
		0.28
	)

	local light = Instance.new("PointLight")
	light.Color = SYLPH_EMERALD
	light.Brightness = 1.6
	light.Range = 10
	light.Shadows = false
	light.Parent = carrier

	local entry: SylphEntry = {
		Player = player,
		Character = char,
		Carrier = carrier,
		CoreEmitter = coreEmitter,
		WingEmitter = wingEmitter,
		RingEmitter = ringEmitter,
		Trail = trail,
		Light = light,
		Phase = math.random() * math.pi * 2,
	}
	sylphCompanions[player] = entry
	return entry
end

local function removeDiveAura(char: Model)
	local aura = diveAuras[char]
	if not aura then
		return
	end
	diveAuras[char] = nil
	aura.Motes.Enabled = false
	aura.TailTrail.Enabled = false
	if aura.Highlight.Parent then
		aura.Highlight:Destroy()
	end
	if aura.Light.Parent then
		aura.Light:Destroy()
	end
	destroyCarrierDelayed(aura.Attachment, 0.5)
	destroyCarrierDelayed(aura.RibbonLeft, 0.5)
	destroyCarrierDelayed(aura.RibbonRight, 0.5)
end

local function ensureDiveAura(char: Model)
	if diveAuras[char] and diveAuras[char].Highlight.Parent then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local hl = Instance.new("Highlight")
	hl.Name = "SpiritDiveHighlight"
	hl.Adornee = char
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = SYLPH_EMERALD
	hl.FillTransparency = 0.88
	hl.OutlineColor = SPIRIT_GOLD
	hl.OutlineTransparency = 0.25
	hl.Parent = char

	local att = makeAttachment(root, Vector3.new(0, -1.2, 0), "SpiritDiveMotes")
	local motes = makeEmitter(att, TEX_SPARK, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WIND_WHITE),
			ColorSequenceKeypoint.new(0.45, SYLPH_EMERALD),
			ColorSequenceKeypoint.new(0.85, SPIRIT_GOLD),
			ColorSequenceKeypoint.new(1, DEEP_JADE),
		}),
		Size = NumberSequence.new(0.55, 0.08),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(0.45, 0.85),
		Speed = NumberRange.new(3, 8),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, 7, 0),
		Rate = 24,
		LightEmission = 0.85,
	})

	local ribL = makeAttachment(root, Vector3.new(-1.3, -1.6, 0.6), "SpiritDiveRibbonL")
	local ribR = makeAttachment(root, Vector3.new(1.3, -1.6, 0.6), "SpiritDiveRibbonR")
	local tailTrail = makeTrail(
		root,
		ribL,
		ribR,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, SYLPH_EMERALD),
			ColorSequenceKeypoint.new(0.5, SPIRIT_GOLD),
			ColorSequenceKeypoint.new(1, DEEP_JADE),
		}),
		0.42,
		0.78,
		0.32
	)

	local light = Instance.new("PointLight")
	light.Color = SYLPH_EMERALD
	light.Brightness = 2.0
	light.Range = 16
	light.Shadows = false
	light.Parent = root

	diveAuras[char] = {
		Character = char,
		Highlight = hl,
		Attachment = att,
		Motes = motes,
		RibbonLeft = ribL,
		RibbonRight = ribR,
		TailTrail = tailTrail,
		Light = light,
	}
end

local function ensureTrackerStarted()
	if trackerStarted then
		return
	end
	trackerStarted = true

	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		local seenPlayers: { [Player]: boolean } = {}
		local seenDiveChars: { [Model]: boolean } = {}

		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			if not char or not char.Parent then
				continue
			end
			local heroId = char:GetAttribute("HeroId")
			if heroId ~= "BC_WindSpirit" then
				local customKey = char:GetAttribute("CustomCharacterId")
				if typeof(customKey) == "string" and string.split(customKey, ":")[1] == "BC_WindSpirit" then
					heroId = "BC_WindSpirit"
				end
			end
			if heroId ~= "BC_WindSpirit" then
				continue
			end

			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hum or hum.Health <= 0 or not root then
				continue
			end

			seenPlayers[plr] = true
			local isDive = char:GetAttribute("ActiveBuffId") == "SpiritDive"
			local stacks = (plr:GetAttribute("SylphStacks") :: number?) or 0

			-- Bell se oculta dentro de Yuno al fusionarse en Inmersión Espiritual
			local sylph = ensureSylph(plr, char)
			if isDive then
				sylph.CoreEmitter.Enabled = false
				sylph.WingEmitter.Enabled = false
				sylph.RingEmitter.Enabled = false
				sylph.Trail.Enabled = false
				sylph.Light.Brightness = 0
			else
				sylph.CoreEmitter.Enabled = true
				sylph.WingEmitter.Enabled = true
				sylph.RingEmitter.Enabled = stacks > 0
				sylph.RingEmitter.Rate = if stacks == 2 then 18 elseif stacks == 1 then 8 else 0
				sylph.Trail.Enabled = true
				sylph.Light.Brightness = 1.4 + stacks * 0.75
				sylph.Light.Color = if stacks >= 2 then SPIRIT_GOLD else SYLPH_EMERALD
				sylph.Phase += dt * (2.6 + stacks * 0.8)
				local localOffset = Vector3.new(
					2.1 + math.cos(sylph.Phase * 0.7) * 0.35,
					2.35 + math.sin(sylph.Phase) * 0.48,
					0.9 + math.sin(sylph.Phase * 0.5) * 0.35
				)
				local targetPos = root.CFrame:PointToWorldSpace(localOffset)
				spr.target(sylph.Carrier, 0.78, 12, { CFrame = CFrame.new(targetPos) })
			end

			if isDive then
				seenDiveChars[char] = true
				ensureDiveAura(char)
			end
		end

		for plr in pairs(sylphCompanions) do
			if not seenPlayers[plr] then
				removeSylph(plr)
			end
		end
		for char in pairs(diveAuras) do
			if not seenDiveChars[char] then
				removeDiveAura(char)
			end
		end
	end)
end

ensureTrackerStarted()

--------------------------------------------------------------------
-- 1. ATAQUE BÁSICO: Saeta de Viento (ParticleEmitters + Trails)
--------------------------------------------------------------------
function WindSpiritVFX.SpawnWindArrow(
	castId: number,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	range: number,
	isDive: boolean
)
	local carrier = makeCarrier("WindArrowCarrier", CFrame.lookAt(origin, origin + direction))
	local topAtt = makeAttachment(carrier, Vector3.new(0, 0.55, 0), "Top")
	local botAtt = makeAttachment(carrier, Vector3.new(0, -0.55, 0), "Bot")
	local leftAtt = makeAttachment(carrier, Vector3.new(-0.45, 0, 0), "Left")
	local rightAtt = makeAttachment(carrier, Vector3.new(0.45, 0, 0), "Right")

	local primaryColor = if isDive then SPIRIT_GOLD else WIND_WHITE
	local secondaryColor = SYLPH_EMERALD

	local coreTrail = makeTrail(carrier, topAtt, botAtt, ColorSequence.new(primaryColor, secondaryColor), 0.22, 0.9, 0.08)
	local backTrail = makeTrail(carrier, leftAtt, rightAtt, ColorSequence.new(DEEP_JADE, DARK_WIND_BACKING), 0.28, 0, 0.45)

	local headEmitter = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(primaryColor, secondaryColor),
		Size = NumberSequence.new(1.5, 0.4),
		Transparency = NumberSequence.new(0.05, 0.8),
		Lifetime = NumberRange.new(0.10, 0.16),
		Speed = NumberRange.new(1, 3),
		Rate = 48,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.4, 2.2),
		LockedToPart = true,
		LightEmission = 0.9,
	})

	local streakEmitter = makeEmitter(carrier, TEX_SMOKE, {
		Color = ColorSequence.new(secondaryColor, DEEP_JADE),
		Size = NumberSequence.new(0.7, 1.5),
		Transparency = NumberSequence.new(0.55, 1),
		Lifetime = NumberRange.new(0.18, 0.28),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(22, 22),
		Rate = 24,
		LightEmission = 0.25,
	})

	local duration = range / math.max(1, speed)
	local targetCF = CFrame.lookAt(origin + direction * range, origin + direction * (range + 4))
	local tween = TweenService:Create(carrier, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCF })

	activeArrows[castId] = {
		Carrier = carrier,
		Emitters = { headEmitter, streakEmitter },
		Trails = { coreTrail, backTrail },
		Tween = tween,
	}

	tween:Play()
	tween.Completed:Connect(function()
		if activeArrows[castId] and activeArrows[castId].Carrier == carrier then
			stopArrowEntry(castId)
		end
	end)
end

function WindSpiritVFX.SpawnWindArrowImpact(castId: number, position: Vector3, isDive: boolean)
	stopArrowEntry(castId)
	local carrier = makeCarrier("WindArrowImpact", CFrame.new(position))
	local ring = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = ColorSequence.new(if isDive then SPIRIT_GOLD else WIND_WHITE, SYLPH_EMERALD),
		Size = NumberSequence.new(0.9, 4.4),
		Transparency = NumberSequence.new(0.2, 1),
		Lifetime = NumberRange.new(0.18, 0.24),
		Speed = NumberRange.new(0.01),
		LightEmission = 0.8,
	})
	local sparks = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, SYLPH_EMERALD),
		Size = NumberSequence.new(0.65, 0.06),
		Transparency = NumberSequence.new(0.05, 1),
		Lifetime = NumberRange.new(0.16, 0.28),
		Speed = NumberRange.new(10, 22),
		SpreadAngle = Vector2.new(180, 180),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(0.8, 1.5),
		LightEmission = 0.9,
	})
	ring:Emit(1)
	sparks:Emit(8)
	destroyCarrierDelayed(carrier, 0.45)
end

--------------------------------------------------------------------
-- 2. PASIVA (3.º impacto): Bendición de Sylph (ráfaga de Bell con empuje)
--------------------------------------------------------------------
function WindSpiritVFX.SpawnSylphGust(
	casterUserId: number,
	origin: Vector3,
	position: Vector3,
	radius: number,
	isDive: boolean
)
	local plr = Players:GetPlayerByUserId(casterUserId)
	local sylph = plr and sylphCompanions[plr]
	local startPos = if sylph and sylph.Carrier.Parent then sylph.Carrier.Position else origin + Vector3.new(1.8, 2.4, 0)

	local carrier = makeCarrier("SylphGustCarrier", CFrame.new(position))
	local startAtt = makeAttachment(carrier, startPos - position, "SylphStart")
	local endAtt = makeAttachment(carrier, Vector3.zero, "SylphEnd")

	local accent = if isDive then SPIRIT_GOLD else SYLPH_EMERALD
	local beamMain = makeBeam(
		carrier,
		startAtt,
		endAtt,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, WIND_WHITE),
			ColorSequenceKeypoint.new(0.55, accent),
			ColorSequenceKeypoint.new(1, DEEP_JADE),
		}),
		1.4,
		2.6,
		5.5,
		-3.2,
		0.85,
		NumberSequence.new(0.15, 0.1),
		26
	)
	beamMain.FaceCamera = true

	local shock = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = colorSeq3(WIND_WHITE, accent, DARK_WIND_BACKING),
		Size = NumberSequence.new(1.8, radius * 2.1),
		Transparency = NumberSequence.new(0.15, 1),
		Lifetime = NumberRange.new(0.24, 0.34),
		Speed = NumberRange.new(0.01),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.72,
	})
	local shards = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, accent),
		Size = NumberSequence.new(0.95, 0.1),
		Transparency = NumberSequence.new(0.05, 1),
		Lifetime = NumberRange.new(0.22, 0.36),
		Speed = NumberRange.new(14, 28),
		SpreadAngle = Vector2.new(180, 65),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.2, 2.0),
		LightEmission = 0.9,
	})

	shock:Emit(2)
	shards:Emit(14)

	TweenService:Create(beamMain, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Width0 = 0,
		Width1 = 0,
	}):Play()

	CameraController.ShakeOnce(0.32, 10, 0.02, 0.16, position)
	destroyCarrierDelayed(carrier, 0.55)
end

--------------------------------------------------------------------
-- 3. SKILL 1 (Q): Media luna Kamaitachi (Beams curvos + Trails + respaldo oscuro)
--------------------------------------------------------------------
function WindSpiritVFX.SpawnKamaitachi(
	origin: Vector3,
	direction: Vector3,
	range: number,
	radius: number,
	speed: number,
	isDive: boolean
)
	local carrier = makeCarrier("KamaitachiCarrier", CFrame.lookAt(origin, origin + direction))
	local span = math.max(8, radius * 2.05)
	local half = span * 0.5
	local sweepCurve = span * 0.56

	local leftTip = makeAttachment(carrier, Vector3.new(-half, 0, sweepCurve * 0.45), "KLeft")
	local rightTip = makeAttachment(carrier, Vector3.new(half, 0, sweepCurve * 0.45), "KRight")
	local leftBack = makeAttachment(carrier, Vector3.new(-half * 0.92, -0.18, sweepCurve * 0.58), "KLeftB")
	local rightBack = makeAttachment(carrier, Vector3.new(half * 0.92, -0.18, sweepCurve * 0.58), "KRightB")
	local leftCore = makeAttachment(carrier, Vector3.new(-half * 0.85, 0.14, sweepCurve * 0.34), "KLeftC")
	local rightCore = makeAttachment(carrier, Vector3.new(half * 0.85, 0.14, sweepCurve * 0.34), "KRightC")

	-- Dejar la cinta plana en XZ para máxima lectura desde la cámara isométrica 2.5D
	for _, att in ipairs({ leftTip, rightTip, leftBack, rightBack, leftCore, rightCore }) do
		att.Axis = Vector3.new(0, 0, -1)
		att.SecondaryAxis = Vector3.new(1, 0, 0)
	end

	local accent = if isDive then SPIRIT_GOLD else SYLPH_EMERALD

	local backingBeam = makeBeam(
		carrier,
		leftBack,
		rightBack,
		ColorSequence.new(DARK_WIND_BACKING, DEEP_JADE),
		3.6,
		3.6,
		-sweepCurve,
		-sweepCurve,
		0,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.38),
			NumberSequenceKeypoint.new(0.75, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		}),
		30
	)
	local bodyBeam = makeBeam(
		carrier,
		leftTip,
		rightTip,
		colorSeq3(DEEP_JADE, accent, DEEP_JADE),
		2.8,
		2.8,
		-sweepCurve,
		-sweepCurve,
		0.75,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.12),
			NumberSequenceKeypoint.new(0.8, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		}),
		30
	)
	local coreBeam = makeBeam(
		carrier,
		leftCore,
		rightCore,
		colorSeq3(accent, WIND_WHITE, accent),
		1.15,
		1.15,
		-sweepCurve * 0.88,
		-sweepCurve * 0.88,
		1.0,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.02),
			NumberSequenceKeypoint.new(0.75, 0.02),
			NumberSequenceKeypoint.new(1, 1),
		}),
		28
	)

	local trail = makeTrail(
		carrier,
		leftCore,
		rightCore,
		ColorSequence.new(accent, DEEP_JADE),
		0.22,
		0.55,
		0.52
	)

	local blades = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, accent),
		Size = NumberSequence.new(0.75, 0.08),
		Transparency = NumberSequence.new(0.08, 1),
		Lifetime = NumberRange.new(0.18, 0.30),
		Speed = NumberRange.new(6, 16),
		SpreadAngle = Vector2.new(85, 20),
		Rate = 45,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.5, 2.5),
		LightEmission = 0.85,
	})

	local dust = makeEmitter(carrier, TEX_SMOKE, {
		Color = ColorSequence.new(accent, DARK_WIND_BACKING),
		Size = NumberSequence.new(1.4, 2.8),
		Transparency = NumberSequence.new(0.62, 1),
		Lifetime = NumberRange.new(0.28, 0.42),
		Speed = NumberRange.new(3, 8),
		SpreadAngle = Vector2.new(70, 25),
		Rate = 24,
		LightInfluence = 0.35,
	})

	local duration = range / math.max(1, speed)
	local targetCF = CFrame.lookAt(origin + direction * range, origin + direction * (range + 4))
	local moveTween = TweenService:Create(carrier, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCF })
	moveTween:Play()
	CameraController.ShakeOnce(0.36, 11, 0.02, 0.18, origin)

	moveTween.Completed:Connect(function()
		blades.Enabled = false
		dust.Enabled = false
		trail.Enabled = false
		local fadeInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(backingBeam, fadeInfo, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(bodyBeam, fadeInfo, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(coreBeam, fadeInfo, { Width0 = 0, Width1 = 0 }):Play()
		destroyCarrierDelayed(carrier, 0.4)
	end)
end

function WindSpiritVFX.SpawnKamaitachiHit(position: Vector3, isDive: boolean)
	local carrier = makeCarrier("KamaitachiHit", CFrame.new(position))
	local sparks = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(if isDive then SPIRIT_GOLD else WIND_WHITE, SYLPH_EMERALD),
		Size = NumberSequence.new(0.85, 0.08),
		Transparency = NumberSequence.new(0.05, 1),
		Lifetime = NumberRange.new(0.16, 0.28),
		Speed = NumberRange.new(12, 24),
		SpreadAngle = Vector2.new(180, 90),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.5, 2.2),
		LightEmission = 0.9,
	})
	sparks:Emit(10)
	destroyCarrierDelayed(carrier, 0.4)
end

--------------------------------------------------------------------
-- 4. SKILL 2 (E): Halcón Blanco (alas de Beam + Trails + anillos de viento)
--------------------------------------------------------------------
function WindSpiritVFX.SpawnWhiteHawk(
	casterUserId: number,
	origin: Vector3,
	direction: Vector3,
	duration: number,
	isDive: boolean
)
	local caster = Players:GetPlayerByUserId(casterUserId)
	local localCast = caster == Players.LocalPlayer
	if localCast then
		CameraController.SetAttackZoom(1.06)
	end

	local carrier = makeCarrier("WhiteHawkCarrier", CFrame.lookAt(origin, origin + direction))
	local accent = if isDive then SPIRIT_GOLD else SYLPH_EMERALD
	local nose = makeAttachment(carrier, Vector3.new(0, -0.6, -5.2), "Nose")
	local leftWingTip = makeAttachment(carrier, Vector3.new(-7.4, 0.2, 2.6), "WingL")
	local rightWingTip = makeAttachment(carrier, Vector3.new(7.4, 0.2, 2.6), "WingR")
	local leftPinion = makeAttachment(carrier, Vector3.new(-4.8, -0.2, 4.0), "PinionL")
	local rightPinion = makeAttachment(carrier, Vector3.new(4.8, -0.2, 4.0), "PinionR")
	local tailCenter = makeAttachment(carrier, Vector3.new(0, -0.8, 5.2), "Tail")

	local wingSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WIND_WHITE),
		ColorSequenceKeypoint.new(0.45, WIND_WHITE),
		ColorSequenceKeypoint.new(1, accent),
	})
	local wingTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 0.85),
	})

	local wingL = makeBeam(carrier, nose, leftWingTip, wingSeq, 1.8, 3.6, 2.4, -1.6, 0.9, wingTrans, 24)
	local wingR = makeBeam(carrier, nose, rightWingTip, wingSeq, 1.8, 3.6, -2.4, 1.6, 0.9, wingTrans, 24)
	local backL = makeBeam(carrier, leftWingTip, tailCenter, ColorSequence.new(accent, DEEP_JADE), 1.6, 1.0, 1.2, -1.4, 0.55, wingTrans, 18)
	local backR = makeBeam(carrier, rightWingTip, tailCenter, ColorSequence.new(accent, DEEP_JADE), 1.6, 1.0, -1.2, 1.4, 0.55, wingTrans, 18)
	wingL.FaceCamera = true
	wingR.FaceCamera = true
	backL.FaceCamera = true
	backR.FaceCamera = true

	local trL = makeTrail(carrier, leftWingTip, leftPinion, ColorSequence.new(WIND_WHITE, accent), 0.34, 0.85, 0.14)
	local trR = makeTrail(carrier, rightWingTip, rightPinion, ColorSequence.new(WIND_WHITE, accent), 0.34, 0.85, 0.14)
	local trTail = makeTrail(carrier, nose, tailCenter, ColorSequence.new(accent, DEEP_JADE), 0.28, 0.45, 0.35)

	local rings = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = ColorSequence.new(WIND_WHITE, accent),
		Size = NumberSequence.new(2.2, 8.6),
		Transparency = NumberSequence.new(0.32, 1),
		Lifetime = NumberRange.new(0.28, 0.38),
		Speed = NumberRange.new(2, 5),
		EmissionDirection = Enum.NormalId.Back,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Rate = 10,
		LightEmission = 0.72,
	})
	local feathers = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, accent),
		Size = NumberSequence.new(0.85, 0.08),
		Transparency = NumberSequence.new(0.08, 1),
		Lifetime = NumberRange.new(0.28, 0.48),
		Speed = NumberRange.new(6, 18),
		SpreadAngle = Vector2.new(60, 45),
		EmissionDirection = Enum.NormalId.Back,
		Rate = 48,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.5, 2.4),
		LightEmission = 0.85,
	})

	local light = Instance.new("PointLight")
	light.Color = WIND_WHITE
	light.Brightness = 2.2
	light.Range = 18
	light.Shadows = false
	light.Parent = carrier

	local endsAt = os.clock() + duration
	task.spawn(function()
		while os.clock() < endsAt and carrier.Parent do
			local char = caster and caster.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
				local forward = if look.Magnitude > 0.05 then look.Unit else direction
				carrier.CFrame = CFrame.lookAt(root.Position, root.Position + forward)
			end
			RunService.RenderStepped:Wait()
		end
		if localCast then
			CameraController.SetAttackZoom(1)
		end
		rings.Enabled = false
		feathers.Enabled = false
		trL.Enabled = false
		trR.Enabled = false
		trTail.Enabled = false
		local fade = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(wingL, fade, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(wingR, fade, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(backL, fade, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(backR, fade, { Width0 = 0, Width1 = 0 }):Play()
		destroyCarrierDelayed(carrier, 0.45)
	end)
end

function WindSpiritVFX.SpawnWhiteHawkImpact(position: Vector3, isDive: boolean)
	local carrier = makeCarrier("WhiteHawkImpact", CFrame.new(position))
	local accent = if isDive then SPIRIT_GOLD else SYLPH_EMERALD
	local shock = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = colorSeq3(WIND_WHITE, accent, DARK_WIND_BACKING),
		Size = NumberSequence.new(2.0, 12.5),
		Transparency = NumberSequence.new(0.2, 1),
		Lifetime = NumberRange.new(0.26, 0.36),
		Speed = NumberRange.new(0.01),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.7,
	})
	local feathers = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, accent),
		Size = NumberSequence.new(0.95, 0.1),
		Transparency = NumberSequence.new(0.05, 1),
		Lifetime = NumberRange.new(0.26, 0.44),
		Speed = NumberRange.new(12, 26),
		SpreadAngle = Vector2.new(180, 45),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.4, 2.2),
		LightEmission = 0.85,
	})
	shock:Emit(2)
	feathers:Emit(16)
	CameraController.ShakeOnce(0.45, 12, 0.02, 0.22, position)
	destroyCarrierDelayed(carrier, 0.55)
end

--------------------------------------------------------------------
-- 5. ULTIMATE (R): Inmersión Espiritual — activación y cierre
--------------------------------------------------------------------
function WindSpiritVFX.SpawnSpiritDiveActivation(casterUserId: number, position: Vector3)
	local caster = Players:GetPlayerByUserId(casterUserId)
	local char = caster and caster.Character
	if char then
		ensureDiveAura(char)
	end

	local carrier = makeCarrier("SpiritDiveActivation", CFrame.new(position))
	local bottom = makeAttachment(carrier, Vector3.new(0, -3.5, 0), "Bot")
	local top = makeAttachment(carrier, Vector3.new(0, 16, 0), "Top")

	local vortexBeam1 = makeBeam(
		carrier,
		bottom,
		top,
		colorSeq3(WIND_WHITE, SYLPH_EMERALD, SPIRIT_GOLD),
		5.5,
		1.8,
		6.5,
		-6.5,
		0.95,
		NumberSequence.new(0.15, 0.85),
		28
	)
	local vortexBeam2 = makeBeam(
		carrier,
		bottom,
		top,
		colorSeq3(SPIRIT_GOLD, SYLPH_EMERALD, DARK_WIND_BACKING),
		6.2,
		2.0,
		-6.5,
		6.5,
		0.65,
		NumberSequence.new(0.2, 0.9),
		28
	)
	vortexBeam1.FaceCamera = true
	vortexBeam2.FaceCamera = true

	local groundRing = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = colorSeq3(WIND_WHITE, SYLPH_EMERALD, SPIRIT_GOLD),
		Size = NumberSequence.new(2.5, 22),
		Transparency = NumberSequence.new(0.12, 1),
		Lifetime = NumberRange.new(0.38, 0.52),
		Speed = NumberRange.new(0.01),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		LightEmission = 0.82,
	})
	local burst = makeEmitter(carrier, TEX_SPARK, {
		Color = colorSeq3(WIND_WHITE, SPIRIT_GOLD, SYLPH_EMERALD),
		Size = NumberSequence.new(1.2, 0.1),
		Transparency = NumberSequence.new(0.04, 1),
		Lifetime = NumberRange.new(0.45, 0.78),
		Speed = NumberRange.new(16, 36),
		SpreadAngle = Vector2.new(180, 120),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.4, 2.4),
		LightEmission = 0.95,
	})
	local mist = makeEmitter(carrier, TEX_SMOKE, {
		Color = ColorSequence.new(SYLPH_EMERALD, DARK_WIND_BACKING),
		Size = NumberSequence.new(2.2, 5.5),
		Transparency = NumberSequence.new(0.55, 1),
		Lifetime = NumberRange.new(0.55, 0.85),
		Speed = NumberRange.new(6, 14),
		SpreadAngle = Vector2.new(120, 40),
		LightInfluence = 0.25,
	})

	groundRing:Emit(2)
	burst:Emit(28)
	mist:Emit(14)

	local fade = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(vortexBeam1, fade, { Width0 = 0, Width1 = 0 }):Play()
	TweenService:Create(vortexBeam2, fade, { Width0 = 0, Width1 = 0 }):Play()

	CameraController.ShakeOnce(0.85, 13, 0.03, 0.32, position)
	destroyCarrierDelayed(carrier, 1.0)
end

function WindSpiritVFX.EndSpiritDive(casterUserId: number)
	local caster = Players:GetPlayerByUserId(casterUserId)
	local char = caster and caster.Character
	if char then
		removeDiveAura(char)
	end
end

--------------------------------------------------------------------
-- 6. GRAN FLECHA FINAL: tensado del arco espiritual + flecha perforante
--------------------------------------------------------------------
function WindSpiritVFX.SpawnSpiritArrowCharge(position: Vector3, direction: Vector3, duration: number)
	local carrier = makeCarrier("SpiritArrowCharge", CFrame.lookAt(position, position + direction))
	local topBow = makeAttachment(carrier, Vector3.new(0, 4.6, -2.6), "BowTop")
	local botBow = makeAttachment(carrier, Vector3.new(0, -4.6, -2.6), "BowBot")

	local bowArc = makeBeam(
		carrier,
		topBow,
		botBow,
		colorSeq3(SPIRIT_GOLD, WIND_WHITE, SPIRIT_GOLD),
		0.7,
		0.7,
		4.2,
		4.2,
		1.0,
		NumberSequence.new(0.08, 0.08),
		24
	)
	bowArc.FaceCamera = true

	local drawSparks = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(SPIRIT_GOLD, SYLPH_EMERALD),
		Size = NumberSequence.new(0.95, 0.15),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(0.18, 0.28),
		Speed = NumberRange.new(12, 24),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 65,
		LockedToPart = true,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.5, 2.2),
		LightEmission = 0.95,
	})
	drawSparks:Emit(16)

	task.delay(duration, function()
		drawSparks.Enabled = false
		TweenService:Create(bowArc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Width0 = 0,
			Width1 = 0,
		}):Play()
		destroyCarrierDelayed(carrier, 0.3)
	end)
end

function WindSpiritVFX.SpawnSpiritStormArrow(
	origin: Vector3,
	direction: Vector3,
	range: number,
	radius: number,
	speed: number
)
	local carrier = makeCarrier("SpiritStormArrow", CFrame.lookAt(origin, origin + direction))
	local nose = makeAttachment(carrier, Vector3.new(0, 0, -5.0), "Nose")
	local tail = makeAttachment(carrier, Vector3.new(0, 0, 14.0), "Tail")
	local leftWing = makeAttachment(carrier, Vector3.new(-radius * 0.72, 0, 2.5), "LeftW")
	local rightWing = makeAttachment(carrier, Vector3.new(radius * 0.72, 0, 2.5), "RightW")

	local coreBeam = makeBeam(
		carrier,
		nose,
		tail,
		colorSeq3(WIND_WHITE, SYLPH_EMERALD, SPIRIT_GOLD),
		3.2,
		5.4,
		0,
		0,
		1.0,
		NumberSequence.new(0.02, 0.85),
		24
	)
	local helixA = makeBeam(
		carrier,
		nose,
		tail,
		ColorSequence.new(SPIRIT_GOLD, SYLPH_EMERALD),
		2.1,
		3.2,
		5.6,
		-5.6,
		0.9,
		NumberSequence.new(0.08, 0.95),
		30
	)
	local helixB = makeBeam(
		carrier,
		nose,
		tail,
		ColorSequence.new(DARK_WIND_BACKING, DEEP_JADE),
		3.6,
		5.0,
		-5.6,
		5.6,
		0,
		NumberSequence.new(0.28, 1),
		30
	)
	coreBeam.FaceCamera = true
	helixA.FaceCamera = true
	helixB.FaceCamera = true

	local wingTrail = makeTrail(
		carrier,
		leftWing,
		rightWing,
		ColorSequence.new(SYLPH_EMERALD, SPIRIT_GOLD),
		0.45,
		0.8,
		0.2
	)

	local rings = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = colorSeq3(WIND_WHITE, SPIRIT_GOLD, SYLPH_EMERALD),
		Size = NumberSequence.new(2.8, radius * 2.2),
		Transparency = NumberSequence.new(0.18, 1),
		Lifetime = NumberRange.new(0.28, 0.42),
		Speed = NumberRange.new(4, 9),
		EmissionDirection = Enum.NormalId.Back,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Rate = 18,
		LightEmission = 0.88,
	})
	local streaks = makeEmitter(carrier, TEX_SPARK, {
		Color = ColorSequence.new(WIND_WHITE, SPIRIT_GOLD),
		Size = NumberSequence.new(1.3, 0.12),
		Transparency = NumberSequence.new(0.04, 1),
		Lifetime = NumberRange.new(0.22, 0.36),
		Speed = NumberRange.new(14, 34),
		SpreadAngle = Vector2.new(42, 42),
		EmissionDirection = Enum.NormalId.Back,
		Rate = 65,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(1.6, 2.8),
		LightEmission = 0.95,
	})

	local light = Instance.new("PointLight")
	light.Color = SPIRIT_GOLD
	light.Brightness = 3.2
	light.Range = 24
	light.Shadows = false
	light.Parent = carrier

	local duration = range / math.max(1, speed)
	local targetCF = CFrame.lookAt(origin + direction * range, origin + direction * (range + 4))
	local tween = TweenService:Create(carrier, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCF })
	tween:Play()
	CameraController.ShakeOnce(1.15, 14, 0.03, 0.35, origin)

	tween.Completed:Connect(function()
		rings.Enabled = false
		streaks.Enabled = false
		wingTrail.Enabled = false
		local fade = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(coreBeam, fade, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(helixA, fade, { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(helixB, fade, { Width0 = 0, Width1 = 0 }):Play()
		destroyCarrierDelayed(carrier, 0.55)
	end)
end

--------------------------------------------------------------------
-- 7. Ruptura de obstáculos frágiles (FragileBreak)
--------------------------------------------------------------------
function WindSpiritVFX.SpawnFragileBreak(position: Vector3, color: Color3?)
	local shardColor = color or SYLPH_EMERALD
	local carrier = makeCarrier("FragileBreakVFX", CFrame.new(position))

	local shards = makeEmitter(carrier, TEX_SPARK, {
		Color = colorSeq3(WIND_WHITE, shardColor, DARK_WIND_BACKING),
		Size = NumberSequence.new(1.1, 0.15),
		Transparency = NumberSequence.new(0.05, 1),
		Lifetime = NumberRange.new(0.35, 0.62),
		Speed = NumberRange.new(12, 26),
		SpreadAngle = Vector2.new(180, 120),
		Acceleration = Vector3.new(0, -32, 0),
		LightEmission = 0.72,
	})
	local dust = makeEmitter(carrier, TEX_SMOKE, {
		Color = ColorSequence.new(shardColor, Color3.fromRGB(165, 175, 185)),
		Size = NumberSequence.new(1.6, 4.6),
		Transparency = NumberSequence.new(0.38, 1),
		Lifetime = NumberRange.new(0.45, 0.75),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(180, 75),
		LightInfluence = 1,
		LightEmission = 0,
	})
	local ring = makeEmitter(carrier, TEX_SHOCKWAVE, {
		Color = ColorSequence.new(WIND_WHITE, shardColor),
		Size = NumberSequence.new(1.5, 8.2),
		Transparency = NumberSequence.new(0.22, 1),
		Lifetime = NumberRange.new(0.22, 0.30),
		Speed = NumberRange.new(0.01),
		LightEmission = 0.65,
	})

	shards:Emit(18)
	dust:Emit(10)
	ring:Emit(1)
	CameraController.ShakeOnce(0.28, 11, 0.02, 0.14, position)
	destroyCarrierDelayed(carrier, 0.9)
end

return WindSpiritVFX
