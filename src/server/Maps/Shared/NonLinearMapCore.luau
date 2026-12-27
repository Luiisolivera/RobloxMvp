--!strict
-- Núcleo compartido para escenarios no lineales del arco de Naruto (100% nativo, sin modelos 3D Hunyuan).
-- Centraliza:
--   * Utilidades de construcción micro-voxel seguras (sin colisiones/sombras en props decorativos).
--   * Etiquetado de vida ambiental para MapAmbientController (AmbientSway, AmbientFloat, AmbientPulse, AmbientSpin).
--   * Rayos de luz y cascadas con Beam (cero partículas pesadas) y emisores ambientales acotados (Rate <= 6).
--   * Props estilizados reutilizables (árboles, pinos, bambú, faroles toro, rocas, estandartes, cajas, troncos).
--   * Puertas de bifurcación con carteles de habilidad (máximo 1 PointLight centrado por puerta).
--   * Portal rúnico nativo modular con callback DecorateFrame para la identidad visual de cada mapa.
--   * SafetyFloor sólido invisible y limpieza segura de Terrain/iluminación.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

export type ChamberCategory = "Combat" | "Event" | "Boss"
export type EventKind = "Merchant" | "HelperNPC" | "Shrine" | "CustomEvent"
export type ZoneShape = "Rect" | "Circle"

export type DoorBayDef = {
	Index: number,
	X: number,
	F: number,
	YawDeg: number,
	Width: number,
	Side: ("Left" | "Front" | "Right")?,
	ElevatedY: number?,
}

export type SpawnPointDef = {
	X: number,
	F: number,
}

export type DoorOffer = {
	DoorIndex: number,
	Slot: Types.UpgradableSlot,
	Title: string,
	SubTitle: string,
	TargetTemplateId: string,
	TargetCategory: ChamberCategory,
	TargetDisplayName: string,
	EventKind: EventKind?,
	AccentColor: Color3,
}

export type CandidateSlot = {
	Slot: Types.UpgradableSlot,
	Label: string,
	SubLabel: string?,
	IsMaxed: boolean?,
}

export type DoorTriggerHandle = {
	DoorIndex: number,
	Offer: DoorOffer,
	Trigger: BasePart,
	Prompt: ProximityPrompt?,
}

export type AbilityDoorOptions = {
	DoorIndex: number,
	OpeningWidth: number?,
	Style: string?,
	UpgradeSlot: string?,
	Title: string,
	SubTitle: string?,
	DestinationLabel: string?,
	AccentColor: Color3?,
	Locked: boolean?,
}

export type DoorTheme = {
	PillarColor: Color3,
	BossPillarColor: Color3,
	PlinthColor: Color3,
	LeafColor: Color3,
	BossLeafColor: Color3,
	BarColor: Color3,
	SignBgColor: Color3,
	BoardColor: Color3,
	SealSealed: Color3,
	SealOpen: Color3,
	EventGold: Color3,
	BossAccent: Color3,
	BossBadgeText: string,
	BadgeTextColor: Color3,
	SubTextColor: Color3,
	DestTextColor: Color3,
	PillarMaterial: Enum.Material?,
	PlinthMaterial: Enum.Material?,
	LeafMaterial: Enum.Material?,
}

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type PortalTheme = {
	Name: string,
	TargetStage: string,
	PromptName: string,
	TriggerName: string,
	BaseLowerColor: Color3,
	BaseUpperColor: Color3,
	ArchColor: Color3,
	ArchDarkColor: Color3,
	RuneColor: Color3,
	PortalActiveColor: Color3,
	PortalCoreLight: Color3,
	PortalSecondary: Color3,
	PortalDormant: Color3,
	SealedLabel: string,
	ActiveLabel: string,
	StoneMaterial: Enum.Material?,
	DecorateFrame: ((parts: { Instance }, cf: CFrame, archH: number) -> ())?,
}

export type ForestTreePalette = {
	Trunk: Color3,
	TrunkDark: Color3,
	CanopyDark: Color3,
	CanopyMid: Color3,
	CanopyLight: Color3,
}

export type PineTreePalette = {
	Trunk: Color3,
	NeedlesDark: Color3,
	NeedlesMid: Color3,
	NeedlesLight: Color3,
}

local NonLinearMapCore = {}

local gateAnimTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local stageDoorOffers: { [Model]: { DoorOffer } } = setmetatable({}, { __mode = "k" }) :: any
local defaultRng = Random.new()

NonLinearMapCore.DEFAULT_SLOT_META = {
	Passive = { Label = "Pasiva", KeyHint = "F", Color = Color3.fromRGB(76, 232, 184) },
	Skill1 = { Label = "Habilidad 1", KeyHint = "Q", Color = Color3.fromRGB(88, 200, 255) },
	Skill2 = { Label = "Habilidad 2", KeyHint = "E", Color = Color3.fromRGB(255, 184, 69) },
	Ultimate = { Label = "Definitiva", KeyHint = "R", Color = Color3.fromRGB(210, 110, 255) },
} :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

--------------------------------------------------------------------
-- 1. UTILIDADES GEOMÉTRICAS SEGURAS
--------------------------------------------------------------------
function NonLinearMapCore.MakePart(size: Vector3, cframe: CFrame, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			(part :: any)[k] = v
		end
	end
	return part
end

function NonLinearMapCore.MakeWedge(size: Vector3, cframe: CFrame, props: { [string]: any }?): WedgePart
	local part = Instance.new("WedgePart")
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	if props then
		for k, v in pairs(props) do
			(part :: any)[k] = v
		end
	end
	return part
end

function NonLinearMapCore.MarkDecorative(part: BasePart, castShadow: boolean?)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = (castShadow == true)
end

function NonLinearMapCore.FinalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, item in ipairs(parts) do
		item.Parent = model
	end
	model.WorldPivot = pivotCf
	return model
end

function NonLinearMapCore.FillTerrainBlock(
	origin: Vector3,
	xMin: number,
	xMax: number,
	yMin: number,
	yMax: number,
	fMin: number,
	fMax: number,
	mat: Enum.Material,
	toWorld: (Vector3, number, number, number) -> Vector3
)
	local cx = (xMin + xMax) * 0.5
	local cy = (yMin + yMax) * 0.5
	local cf = (fMin + fMax) * 0.5
	local size = Vector3.new(math.abs(xMax - xMin), math.abs(yMax - yMin), math.abs(fMax - fMin))
	workspace.Terrain:FillBlock(CFrame.new(toWorld(origin, cx, cy, cf)), size, mat)
end

function NonLinearMapCore.MakeBoundWall(centerWorld: Vector3, size: Vector3, yawDeg: number?, name: string): Part
	local cf = CFrame.new(centerWorld)
	if yawDeg and yawDeg ~= 0 then
		cf = cf * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return NonLinearMapCore.MakePart(size, cf, {
		Name = name,
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

function NonLinearMapCore.MakeMarker(
	origin: Vector3,
	name: string,
	x: number,
	y: number,
	f: number,
	zoneId: string,
	tagName: string?,
	toCFrame: (Vector3, number, number, number, number?) -> CFrame
): Part
	local marker = NonLinearMapCore.MakePart(Vector3.new(2, 0.5, 2), toCFrame(origin, x, y + 0.25, f, 0), {
		Name = name,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	marker:SetAttribute("ZoneId", zoneId)
	if tagName then
		CollectionService:AddTag(marker, tagName)
	end
	return marker
end

--------------------------------------------------------------------
-- 2. VIDA AMBIENTAL (ETIQUETAS + BEAMS + EMISORES LIGEROS)
--------------------------------------------------------------------
function NonLinearMapCore.TagSway(inst: Instance, axis: string?, deg: number?, speed: number?, phase: number?, pivotY: number?)
	inst:SetAttribute("SwayAxis", axis or "Z")
	inst:SetAttribute("SwayDeg", deg or 5)
	inst:SetAttribute("SwaySpeed", speed or 1.45)
	inst:SetAttribute("SwayPhase", phase or 0)
	inst:SetAttribute("SwayPivotY", pivotY or 0)
	CollectionService:AddTag(inst, "AmbientSway")
end

function NonLinearMapCore.TagFloat(inst: Instance, amp: number?, floatSpeed: number?, spinSpeed: number?, phase: number?)
	inst:SetAttribute("FloatAmp", amp or 1.6)
	inst:SetAttribute("FloatSpeed", floatSpeed or 0.85)
	inst:SetAttribute("SpinSpeed", spinSpeed or 0.22)
	inst:SetAttribute("Phase", phase or 0)
	CollectionService:AddTag(inst, "AmbientFloat")
end

function NonLinearMapCore.TagPulse(inst: Instance, minTrans: number?, maxTrans: number?, speed: number?, phase: number?)
	inst:SetAttribute("MinTrans", minTrans or 0.16)
	inst:SetAttribute("MaxTrans", maxTrans or 0.56)
	inst:SetAttribute("PulseSpeed", speed or 1.35)
	inst:SetAttribute("Phase", phase or 0)
	CollectionService:AddTag(inst, "AmbientPulse")
end

function NonLinearMapCore.TagSpin(inst: Instance, axis: string?, speed: number?, phase: number?)
	inst:SetAttribute("SpinAxis", axis or "X")
	inst:SetAttribute("SpinSpeed", speed or 0.65)
	inst:SetAttribute("Phase", phase or 0)
	CollectionService:AddTag(inst, "AmbientSpin")
end

-- Crea un haz de luz o cascada vertical con Beam (0 partículas, coste mínimo en GPU/móvil)
function NonLinearMapCore.CreateLightShaftBeam(
	parent: Instance,
	topPos: Vector3,
	bottomPos: Vector3,
	topWidth: number,
	bottomWidth: number,
	color: Color3,
	baseTrans: number?,
	pulsePhase: number?
): Beam
	local t0 = baseTrans or 0.82
	local holder = NonLinearMapCore.MakePart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(topPos), {
		Name = "BeamHost",
		Transparency = 1,
	})
	NonLinearMapCore.MarkDecorative(holder, false)
	holder.Parent = parent

	local a0 = Instance.new("Attachment")
	a0.WorldPosition = topPos
	a0.Parent = holder

	local a1 = Instance.new("Attachment")
	a1.WorldPosition = bottomPos
	a1.Parent = holder

	local beam = Instance.new("Beam")
	beam.Name = "AmbientBeam"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Width0 = topWidth
	beam.Width1 = bottomWidth
	beam.LightEmission = 0.72
	beam.LightInfluence = 0.1
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, t0),
		NumberSequenceKeypoint.new(0.75, math.min(1, t0 + 0.12)),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = holder

	if pulsePhase ~= nil then
		NonLinearMapCore.TagPulse(beam, math.max(0.1, t0 - 0.08), math.min(0.96, t0 + 0.08), 0.75, pulsePhase)
	end

	return beam
end

-- Crea un emisor ambiental continuo respetando el presupuesto estricto (Rate <= 6)
function NonLinearMapCore.CreateAmbientEmitter(
	cf: CFrame,
	areaSize: Vector3,
	colorA: Color3,
	colorB: Color3,
	rate: number?,
	sizeVal: number?,
	speedMin: number?,
	speedMax: number?,
	lifeMin: number?,
	lifeMax: number?,
	lightEmission: number?
): Model
	local holder = NonLinearMapCore.MakePart(areaSize, cf, {
		Name = "AmbientVolumeHost",
		Transparency = 1,
	})
	NonLinearMapCore.MarkDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AmbientMotes"
	emitter.Color = ColorSequence.new(colorA, colorB)
	emitter.LightEmission = lightEmission or 0.45
	local sz = sizeVal or 0.42
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, sz),
		NumberSequenceKeypoint.new(0.7, sz * 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	local sA = speedMin or 0.6
	local sB = speedMax or 1.8
	local lA = lifeMin or 3.5
	local lB = lifeMax or 6.0
	emitter.Lifetime = NumberRange.new(math.min(lA, lB), math.max(lA, lB))
	emitter.Rate = math.clamp(rate or 4, 1, 6)
	emitter.Speed = NumberRange.new(math.min(sA, sB), math.max(sA, sB))
	emitter.SpreadAngle = Vector2.new(90, 40)
	emitter.Parent = holder

	return NonLinearMapCore.FinalizeModel("AmbientMotesVolume", { holder }, cf)
end

--------------------------------------------------------------------
-- 3. PROPS ESTILIZADOS MICRO-VOXEL NATIVOS (CERO HUNYUAN)
--------------------------------------------------------------------
function NonLinearMapCore.BuildForestTree(
	cf: CFrame,
	scale: number?,
	palette: ForestTreePalette,
	rng: Random?,
	castShadow: boolean?
): Model
	local s = scale or 1
	local r = rng or defaultRng
	local shadow = (castShadow == true)
	local parts: { Instance } = {}

	-- Raíz ensanchada + tronco en 2 tramos escalonados (micro-voxel limpio)
	local root = NonLinearMapCore.MakePart(Vector3.new(4.6 * s, 2.6 * s, 4.6 * s), cf * CFrame.new(0, 1.0 * s, 0) * CFrame.Angles(0, math.rad(r:NextNumber(0, 90)), 0), {
		Name = "RootBase",
		Material = Enum.Material.Wood,
		Color = palette.TrunkDark,
	})
	NonLinearMapCore.MarkDecorative(root, false)
	table.insert(parts, root)

	local trunkLower = NonLinearMapCore.MakePart(Vector3.new(3.0 * s, 9.5 * s, 3.0 * s), cf * CFrame.new(0, 5.2 * s, 0), {
		Name = "TrunkLower",
		Material = Enum.Material.Wood,
		Color = palette.Trunk,
		CanCollide = shadow,
		CanTouch = false,
		CanQuery = false,
		CastShadow = shadow,
	})
	table.insert(parts, trunkLower)

	local trunkUpper = NonLinearMapCore.MakePart(Vector3.new(2.2 * s, 7.2 * s, 2.2 * s), cf * CFrame.new(0.25 * s, 12.2 * s, -0.2 * s) * CFrame.Angles(0, math.rad(14), math.rad(-4)), {
		Name = "TrunkUpper",
		Material = Enum.Material.Wood,
		Color = palette.TrunkDark,
	})
	NonLinearMapCore.MarkDecorative(trunkUpper, false)
	table.insert(parts, trunkUpper)

	-- 4 bloques/capas escalonadas de copa en 3 tonos (silueta estilizada)
	local canopySpecs = {
		{ Pos = Vector3.new(-2.8, 15.6, 1.6), Size = Vector3.new(10.5, 5.2, 9.6), Col = palette.CanopyDark, Yaw = 12 },
		{ Pos = Vector3.new(3.1, 16.4, -1.8), Size = Vector3.new(9.8, 5.0, 9.2), Col = palette.CanopyDark, Yaw = -18 },
		{ Pos = Vector3.new(0, 18.8, 0), Size = Vector3.new(13.2, 5.8, 12.4), Col = palette.CanopyMid, Yaw = 24 },
		{ Pos = Vector3.new(0.4, 22.8, -0.3), Size = Vector3.new(8.6, 4.4, 8.2), Col = palette.CanopyLight, Yaw = -12 },
	}
	for i, c in ipairs(canopySpecs) do
		local block = NonLinearMapCore.MakePart(c.Size * s, cf * CFrame.new(c.Pos * s) * CFrame.Angles(0, math.rad(c.Yaw + r:NextNumber(-10, 10)), 0), {
			Name = "CanopyTier_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = c.Col,
		})
		NonLinearMapCore.MarkDecorative(block, shadow and i == 3)
		table.insert(parts, block)
	end

	return NonLinearMapCore.FinalizeModel("ForestTree", parts, cf)
end

function NonLinearMapCore.BuildPineTree(
	cf: CFrame,
	scale: number?,
	palette: PineTreePalette,
	rng: Random?,
	castShadow: boolean?
): Model
	local s = scale or 1
	local r = rng or defaultRng
	local shadow = (castShadow == true)
	local parts: { Instance } = {}

	local trunk = NonLinearMapCore.MakePart(Vector3.new(2.8 * s, 16 * s, 2.8 * s), cf * CFrame.new(0, 8 * s, 0), {
		Name = "PineTrunk",
		Material = Enum.Material.Wood,
		Color = palette.Trunk,
		CanCollide = shadow,
		CanTouch = false,
		CanQuery = false,
		CastShadow = shadow,
	})
	table.insert(parts, trunk)

	local tiers = {
		{ Y = 14.5, W = 13.8, H = 6.2, Col = palette.NeedlesDark, Yaw = 0 },
		{ Y = 20.0, W = 10.6, H = 6.4, Col = palette.NeedlesMid, Yaw = 45 },
		{ Y = 25.4, W = 7.4, H = 6.0, Col = palette.NeedlesDark, Yaw = 18 },
		{ Y = 30.2, W = 4.4, H = 5.4, Col = palette.NeedlesLight, Yaw = 45 },
	}
	for i, tier in ipairs(tiers) do
		local bough = NonLinearMapCore.MakePart(Vector3.new(tier.W * s, tier.H * s, tier.W * s), cf * CFrame.new(0, tier.Y * s, 0) * CFrame.Angles(0, math.rad(tier.Yaw + r:NextNumber(-10, 10)), 0), {
			Name = "PineTier_" .. tostring(i),
			Material = Enum.Material.Grass,
			Color = tier.Col,
		})
		NonLinearMapCore.MarkDecorative(bough, false)
		table.insert(parts, bough)
	end

	return NonLinearMapCore.FinalizeModel("PineTree", parts, cf)
end

function NonLinearMapCore.BuildBambooCluster(
	cf: CFrame,
	height: number,
	stalkColor: Color3,
	nodeColor: Color3,
	rng: Random?
): Model
	local r = rng or defaultRng
	local parts: { Instance } = {}
	local offsets = {
		Vector3.new(-1.8, 0, -1.0),
		Vector3.new(1.5, 0, -1.2),
		Vector3.new(0.2, 0, 1.5),
		Vector3.new(-0.9, 0, 0.3),
	}
	for i, off in ipairs(offsets) do
		local h = height * r:NextNumber(0.76, 1.06)
		local stalkModelParts: { Instance } = {}
		local stalk = NonLinearMapCore.MakePart(Vector3.new(0.85, h, 0.85), cf * CFrame.new(off + Vector3.new(0, h * 0.5, 0)), {
			Name = "BambooStalk_" .. tostring(i),
			Material = Enum.Material.SmoothPlastic,
			Color = stalkColor,
		})
		NonLinearMapCore.MarkDecorative(stalk, false)
		table.insert(stalkModelParts, stalk)

		local node = NonLinearMapCore.MakePart(Vector3.new(1.12, 0.45, 1.12), cf * CFrame.new(off + Vector3.new(0, h * 0.5, 0)), {
			Name = "BambooNode",
			Material = Enum.Material.SmoothPlastic,
			Color = nodeColor,
		})
		NonLinearMapCore.MarkDecorative(node, false)
		table.insert(stalkModelParts, node)

		local crown = NonLinearMapCore.MakePart(Vector3.new(3.6, 1.4, 2.2), cf * CFrame.new(off + Vector3.new(0, h + 0.3, 0)) * CFrame.Angles(0, math.rad(i * 46), 0), {
			Name = "BambooCrown",
			Material = Enum.Material.Grass,
			Color = stalkColor,
		})
		NonLinearMapCore.MarkDecorative(crown, false)
		table.insert(stalkModelParts, crown)

		local sm = NonLinearMapCore.FinalizeModel("Bamboo_" .. tostring(i), stalkModelParts, cf * CFrame.new(off + Vector3.new(0, h * 0.5, 0)))
		NonLinearMapCore.TagSway(sm, if i % 2 == 0 then "X" else "Z", 3.6, 1.35, r:NextNumber(0, 6.28), -h * 0.5)
		table.insert(parts, sm)
	end
	return NonLinearMapCore.FinalizeModel("BambooCluster", parts, cf)
end

function NonLinearMapCore.BuildStoneLanternToro(
	cf: CFrame,
	scale: number?,
	stoneMain: Color3,
	stoneDark: Color3,
	glowColor: Color3,
	allowLight: boolean?
): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local base = NonLinearMapCore.MakePart(Vector3.new(3.4 * s, 1.0 * s, 3.4 * s), cf * CFrame.new(0, 0.5 * s, 0), {
		Name = "ToroBase",
		Material = Enum.Material.Rock,
		Color = stoneDark,
	})
	local shaft = NonLinearMapCore.MakePart(Vector3.new(1.5 * s, 3.6 * s, 1.5 * s), cf * CFrame.new(0, 2.8 * s, 0), {
		Name = "ToroShaft",
		Material = Enum.Material.Cobblestone,
		Color = stoneMain,
	})
	local platform = NonLinearMapCore.MakePart(Vector3.new(2.8 * s, 0.7 * s, 2.8 * s), cf * CFrame.new(0, 4.95 * s, 0), {
		Name = "ToroPlatform",
		Material = Enum.Material.Rock,
		Color = stoneDark,
	})
	local fireBox = NonLinearMapCore.MakePart(Vector3.new(1.8 * s, 1.6 * s, 1.8 * s), cf * CFrame.new(0, 6.1 * s, 0), {
		Name = "ToroGlowCore",
		Material = Enum.Material.Neon,
		Color = glowColor,
		Transparency = 0.16,
	})
	local roof = NonLinearMapCore.MakePart(Vector3.new(3.9 * s, 0.9 * s, 3.9 * s), cf * CFrame.new(0, 7.35 * s, 0), {
		Name = "ToroRoof",
		Material = Enum.Material.Cobblestone,
		Color = stoneDark,
	})
	local finial = NonLinearMapCore.MakePart(Vector3.new(1.2 * s, 0.9 * s, 1.2 * s), cf * CFrame.new(0, 8.2 * s, 0), {
		Name = "ToroFinial",
		Material = Enum.Material.Cobblestone,
		Color = stoneMain,
	})
	for _, p in ipairs({ base, shaft, platform, fireBox, roof, finial }) do
		NonLinearMapCore.MarkDecorative(p, false)
		table.insert(parts, p)
	end
	if allowLight then
		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Brightness = 1.6
		light.Range = 20
		light.Parent = fireBox
	end
	NonLinearMapCore.TagPulse(fireBox, 0.12, 0.36, 1.8, (cf.Position.X + cf.Position.Z) * 0.1)
	return NonLinearMapCore.FinalizeModel("StoneLanternToro", parts, cf)
end

function NonLinearMapCore.BuildMossyBoulder(
	cf: CFrame,
	scale: number?,
	rockMain: Color3,
	rockDark: Color3,
	capColor: Color3?,
	rng: Random?
): Model
	local s = scale or 1
	local r = rng or defaultRng
	local parts: { Instance } = {}

	local main = NonLinearMapCore.MakePart(Vector3.new(5.4 * s, 3.1 * s, 4.6 * s), cf * CFrame.new(0, 1.3 * s, 0) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0), {
		Name = "BoulderMain",
		Material = Enum.Material.Rock,
		Color = rockMain,
	})
	local side = NonLinearMapCore.MakeWedge(Vector3.new(3.2 * s, 2.4 * s, 3.4 * s), cf * CFrame.new(2.2 * s, 1.0 * s, -0.8 * s) * CFrame.Angles(0, math.rad(r:NextNumber(0, 360)), 0), {
		Name = "BoulderSide",
		Material = Enum.Material.Rock,
		Color = rockDark,
	})
	NonLinearMapCore.MarkDecorative(main, false)
	NonLinearMapCore.MarkDecorative(side, false)
	table.insert(parts, main)
	table.insert(parts, side)

	if capColor then
		local moss = NonLinearMapCore.MakePart(Vector3.new(4.2 * s, 0.55 * s, 3.6 * s), cf * CFrame.new(0, 3.05 * s, 0), {
			Name = "BoulderMossCap",
			Material = Enum.Material.Grass,
			Color = capColor,
		})
		NonLinearMapCore.MarkDecorative(moss, false)
		table.insert(parts, moss)
	end

	return NonLinearMapCore.FinalizeModel("MossyBoulder", parts, cf)
end

function NonLinearMapCore.BuildBannerPole(
	cf: CFrame,
	height: number,
	poleColor: Color3,
	clothColor: Color3,
	accentColor: Color3,
	phase: number?
): Model
	local parts: { Instance } = {}
	local pole = NonLinearMapCore.MakePart(Vector3.new(0.75, height, 0.75), cf * CFrame.new(0, height * 0.5, 0), {
		Name = "BannerPole",
		Material = Enum.Material.Wood,
		Color = poleColor,
	})
	local arm = NonLinearMapCore.MakePart(Vector3.new(4.2, 0.55, 0.55), cf * CFrame.new(2.0, height - 0.8, 0), {
		Name = "BannerArm",
		Material = Enum.Material.Wood,
		Color = poleColor,
	})
	local clothH = height * 0.48
	local cloth = NonLinearMapCore.MakePart(Vector3.new(3.2, clothH, 0.24), cf * CFrame.new(2.1, height - 1.2 - clothH * 0.5, 0), {
		Name = "BannerCloth",
		Material = Enum.Material.Fabric,
		Color = clothColor,
	})
	local trim = NonLinearMapCore.MakePart(Vector3.new(3.3, 0.65, 0.30), cf * CFrame.new(2.1, height - 1.2 - clothH + 0.5, 0), {
		Name = "BannerTrim",
		Material = Enum.Material.SmoothPlastic,
		Color = accentColor,
	})
	for _, p in ipairs({ pole, arm, cloth, trim }) do
		NonLinearMapCore.MarkDecorative(p, false)
	end
	local clothGroup = NonLinearMapCore.FinalizeModel("BannerFlag", { cloth, trim }, cf * CFrame.new(2.1, height - 1.2 - clothH * 0.5, 0))
	NonLinearMapCore.TagSway(clothGroup, "X", 7.5, 1.9, phase or 0, clothH * 0.5)
	table.insert(parts, pole)
	table.insert(parts, arm)
	table.insert(parts, clothGroup)
	return NonLinearMapCore.FinalizeModel("BannerPole", parts, cf)
end

function NonLinearMapCore.BuildSupplyCluster(cf: CFrame, woodMid: Color3, woodLight: Color3, woodDark: Color3): Model
	local parts: { Instance } = {}
	local c1 = NonLinearMapCore.MakePart(Vector3.new(3.8, 3.6, 3.8), cf * CFrame.new(-2.0, 1.8, 0) * CFrame.Angles(0, math.rad(14), 0), {
		Name = "Crate_1",
		Material = Enum.Material.Wood,
		Color = woodMid,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local c2 = NonLinearMapCore.MakePart(Vector3.new(3.2, 3.0, 3.2), cf * CFrame.new(1.8, 1.5, -1.0) * CFrame.Angles(0, math.rad(-16), 0), {
		Name = "Crate_2",
		Material = Enum.Material.Wood,
		Color = woodLight,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local b1 = NonLinearMapCore.MakePart(Vector3.new(3.8, 2.5, 2.5), cf * CFrame.new(1.3, 1.9, 2.2) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "Barrel_1",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Wood,
		Color = woodDark,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, c1)
	table.insert(parts, c2)
	table.insert(parts, b1)
	return NonLinearMapCore.FinalizeModel("SupplyCluster", parts, cf)
end

function NonLinearMapCore.BuildTimberBundle(cf: CFrame, woodA: Color3, woodB: Color3): Model
	local parts: { Instance } = {}
	local positions = {
		Vector3.new(-1.05, 0.65, 0),
		Vector3.new(0, 0.65, 0),
		Vector3.new(1.05, 0.65, 0),
		Vector3.new(0, 1.65, 0),
	}
	for i, pos in ipairs(positions) do
		local log = NonLinearMapCore.MakePart(Vector3.new(9.2, 1.05, 1.05), cf * CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "Log_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Wood,
			Color = if i % 2 == 0 then woodA else woodB,
		})
		NonLinearMapCore.MarkDecorative(log, false)
		table.insert(parts, log)
	end
	return NonLinearMapCore.FinalizeModel("TimberBundle", parts, cf)
end

--------------------------------------------------------------------
-- 4. HELPERS DE DISEÑO NO LINEAL (SPAWNS, BAHÍAS Y OFERTAS)
--------------------------------------------------------------------
function NonLinearMapCore.RectEnemySpawns(
	halfX: number,
	entryF: number,
	maxF: number,
	insetX: number,
	insetF: number,
	count: number
): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local minSpawnF = math.min(maxF - insetF, entryF + 34)
	local midF = (minSpawnF + (maxF - insetF)) * 0.5
	local rx = math.max(12, halfX - insetX)
	local rf = math.max(10, ((maxF - insetF) - minSpawnF) * 0.5)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.35
		table.insert(list, {
			X = math.cos(ang) * rx,
			F = midF + math.sin(ang) * rf,
		})
	end
	return list
end

function NonLinearMapCore.CircleEnemySpawns(centerF: number, radius: number, entryF: number, inset: number, count: number): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local r = math.max(14, radius - inset)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.4
		local px = math.cos(ang) * r
		local pf = centerF + math.sin(ang) * r
		if math.sqrt(px * px + (pf - entryF) * (pf - entryF)) < 36 then
			pf = math.min(centerF + r, entryF + 38)
		end
		table.insert(list, { X = px, F = pf })
	end
	return list
end

function NonLinearMapCore.ThreeSideDoorBays(
	halfW: number,
	frontF: number,
	leftF: number,
	rightF: number,
	doorW: number,
	frontElevY: number?
): { DoorBayDef }
	return {
		{ Index = 1, X = -halfW, F = leftF, YawDeg = 90, Width = doorW, Side = "Left" },
		{ Index = 2, X = 0, F = frontF, YawDeg = 0, Width = doorW, Side = "Front", ElevatedY = frontElevY },
		{ Index = 3, X = halfW, F = rightF, YawDeg = -90, Width = doorW, Side = "Right" },
	}
end

function NonLinearMapCore.GetBaySide(bay: DoorBayDef): string
	if bay.Side then
		return bay.Side
	end
	if math.abs(bay.YawDeg - 90) < 10 then
		return "Left"
	elseif math.abs(bay.YawDeg + 90) < 10 then
		return "Right"
	end
	return "Front"
end

function NonLinearMapCore.IsNearDoorBay(doorBays: { DoorBayDef }, lx: number, lf: number): boolean
	for _, bay in ipairs(doorBays) do
		local dx = lx - bay.X
		local df = lf - bay.F
		if math.sqrt(dx * dx + df * df) < (bay.Width * 0.5 + 3.0) then
			return true
		end
	end
	return false
end

function NonLinearMapCore.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	local r = rng or defaultRng
	local pool = { 1, 2, 3 }
	for i = #pool, 2, -1 do
		local j = r:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local count = math.clamp(doorCount, 1, 3)
	local picked: { number } = {}
	for i = 1, count do
		table.insert(picked, pool[i])
	end
	table.sort(picked)
	return picked
end

function NonLinearMapCore.RollDoorCount(stepNumber: number, totalAntechambers: number, rng: Random?): number
	if stepNumber >= totalAntechambers then
		return 1
	end
	local r = rng or defaultRng
	return r:NextInteger(1, 3)
end

function NonLinearMapCore.PickTemplateId(
	category: ChamberCategory,
	combatIds: { string },
	eventIds: { string },
	bossTemplateId: string,
	visited: { [string]: boolean }?,
	rng: Random?,
	excludeId: string?
): string
	if category == "Boss" then
		return bossTemplateId
	end
	local r = rng or defaultRng
	local pool = if category == "Event" then eventIds else combatIds
	local fresh: { string } = {}
	if visited then
		for _, id in ipairs(pool) do
			if not visited[id] and id ~= excludeId then
				table.insert(fresh, id)
			end
		end
	end
	local candidates: { string }
	if #fresh > 0 then
		candidates = fresh
	elseif excludeId then
		local filtered: { string } = {}
		for _, id in ipairs(pool) do
			if id ~= excludeId then
				table.insert(filtered, id)
			end
		end
		candidates = if #filtered > 0 then filtered else pool
	else
		candidates = pool
	end
	return candidates[r:NextInteger(1, #candidates)]
end

function NonLinearMapCore.PickBranchOffers(
	layoutMod: any,
	roundNum: number,
	visitedTemplates: { [string]: boolean }?,
	candidateSlots: { CandidateSlot }?,
	isBeforeBoss: boolean?,
	rng: Random?
): { DoorOffer }
	local slots: { CandidateSlot } = if candidateSlots and #candidateSlots > 0
		then table.clone(candidateSlots)
		else {
			{ Slot = "Skill1", Label = "Habilidad 1 (Q)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Skill2", Label = "Habilidad 2 (E)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Passive", Label = "Pasiva (F)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Ultimate", Label = "Definitiva (R)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
		}

	local unmaxed: { CandidateSlot } = {}
	local maxed: { CandidateSlot } = {}
	for _, s in ipairs(slots) do
		if s.IsMaxed then
			table.insert(maxed, s)
		else
			table.insert(unmaxed, s)
		end
	end
	local r = rng or defaultRng
	local function shuffle<T>(arr: { T })
		for i = #arr, 2, -1 do
			local j = r:NextInteger(1, i)
			arr[i], arr[j] = arr[j], arr[i]
		end
	end
	shuffle(unmaxed)
	shuffle(maxed)

	local ordered: { CandidateSlot } = {}
	for _, s in ipairs(unmaxed) do table.insert(ordered, s) end
	for _, s in ipairs(maxed) do table.insert(ordered, s) end

	local slotMeta = layoutMod.SlotMeta or NonLinearMapCore.DEFAULT_SLOT_META
	local totalAnte = layoutMod.TOTAL_ANTECHAMBERS or 7
	local offers: { DoorOffer } = {}
	local visited = visitedTemplates or {}

	if isBeforeBoss or roundNum >= totalAnte then
		local chosen = ordered[1]
		local meta = slotMeta[chosen.Slot]
		local bossDef = layoutMod.Templates[layoutMod.BOSS_TEMPLATE_ID]
		table.insert(offers, {
			DoorIndex = 2,
			Slot = chosen.Slot,
			Title = chosen.Label,
			SubTitle = chosen.SubLabel or "Al pasar esta puerta: +1 Nivel",
			TargetTemplateId = bossDef.Id,
			TargetCategory = "Boss",
			TargetDisplayName = bossDef.DisplayName,
			EventKind = nil,
			AccentColor = meta.Color,
		})
		return offers
	end

	local doorCount = NonLinearMapCore.RollDoorCount(roundNum, totalAnte, r)
	local bayIndices = NonLinearMapCore.GetActiveDoorBayIndices(doorCount, r)
	local used: { [string]: boolean } = {}
	for k, v in pairs(visited) do
		used[k] = v
	end

	local eventOffered = false
	for idx, bayIndex in ipairs(bayIndices) do
		local chosen = ordered[((idx - 1) % #ordered) + 1]
		local meta = slotMeta[chosen.Slot]
		local roll = r:NextNumber()
		local makeEvent = false
		if not eventOffered then
			if doorCount >= 2 and idx == #bayIndices and (roundNum == 2 or roundNum == 4 or roll < 0.55) then
				makeEvent = true
			elseif doorCount == 1 and roundNum >= 2 and roundNum <= 6 and roll < 0.22 then
				makeEvent = true
			end
		end

		local category: ChamberCategory = if makeEvent then "Event" else "Combat"
		if makeEvent then
			eventOffered = true
		end
		local targetId = NonLinearMapCore.PickTemplateId(
			category,
			layoutMod.CombatTemplateIds,
			layoutMod.EventTemplateIds,
			layoutMod.BOSS_TEMPLATE_ID,
			used,
			r,
			nil
		)
		used[targetId] = true
		local targetDef = layoutMod.Templates[targetId]
		table.insert(offers, {
			DoorIndex = bayIndex,
			Slot = chosen.Slot,
			Title = chosen.Label,
			SubTitle = chosen.SubLabel or "Al pasar esta puerta: +1 Nivel",
			TargetTemplateId = targetDef.Id,
			TargetCategory = targetDef.Category,
			TargetDisplayName = targetDef.DisplayName,
			EventKind = targetDef.EventKind,
			AccentColor = meta.Color,
		})
	end
	return offers
end

--------------------------------------------------------------------
-- 5. SAFETY FLOOR, LÍMITES Y MARCADORES
--------------------------------------------------------------------
function NonLinearMapCore.BuildSafetyBounds(
	orig: Vector3,
	surfaceY: number,
	z: any,
	boundsFolder: Folder,
	toWorld: (Vector3, number, number, number) -> Vector3,
	toCFrame: (Vector3, number, number, number, number?) -> CFrame
)
	local wallH = 60
	local wallY = surfaceY + 28
	local thick = 4

	if z.Shape == "Circle" and z.Radius then
		NonLinearMapCore.MakePart(
			Vector3.new(2, z.Radius * 2 + 18, z.Radius * 2 + 18),
			toCFrame(orig, z.CenterX, surfaceY - 1, z.CenterF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "SafetyFloor",
				Shape = Enum.PartType.Cylinder,
				Transparency = 1,
				CanCollide = true,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			}
		).Parent = boundsFolder

		local r = z.Radius + thick * 0.5
		local segs = 24
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 1.5
		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not NonLinearMapCore.IsNearDoorBay(z.DoorBays, lx, lf) then
				NonLinearMapCore.MakeBoundWall(
					toWorld(orig, lx, wallY, lf),
					Vector3.new(segWidth, wallH, thick),
					math.deg(ang),
					"CircleBound_" .. tostring(i)
				).Parent = boundsFolder
			end
		end
		return
	end

	local fullW = (z.MaxX - z.MinX) + thick * 2
	local fullD = (z.MaxF - z.MinF) + thick * 2
	NonLinearMapCore.MakePart(
		Vector3.new(fullW + 10, 2, fullD + 10),
		toCFrame(orig, z.CenterX, surfaceY - 1, z.CenterF, 0),
		{
			Name = "SafetyFloor",
			Transparency = 1,
			CanCollide = true,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}
	).Parent = boundsFolder

	NonLinearMapCore.MakeBoundWall(toWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder

	local leftBays: { DoorBayDef } = {}
	local frontBays: { DoorBayDef } = {}
	local rightBays: { DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local side = NonLinearMapCore.GetBaySide(bay)
		if side == "Left" then
			table.insert(leftBays, bay)
		elseif side == "Right" then
			table.insert(rightBays, bay)
		else
			table.insert(frontBays, bay)
		end
	end

	local function buildSide(xWorld: number, bays: { DoorBayDef }, prefix: string)
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursorF = z.MinF - thick
		for i, bay in ipairs(sorted) do
			local gapLen = (bay.F - bay.Width * 0.5) - cursorF
			if gapLen > 0.5 then
				NonLinearMapCore.MakeBoundWall(toWorld(orig, xWorld, wallY, cursorF + gapLen * 0.5), Vector3.new(thick, wallH, gapLen), 0, prefix .. "_" .. tostring(i)).Parent = boundsFolder
			end
			cursorF = bay.F + bay.Width * 0.5
		end
		local endLen = (z.MaxF + thick) - cursorF
		if endLen > 0.5 then
			NonLinearMapCore.MakeBoundWall(toWorld(orig, xWorld, wallY, cursorF + endLen * 0.5), Vector3.new(thick, wallH, endLen), 0, prefix .. "_End").Parent = boundsFolder
		end
	end

	buildSide(z.MinX - thick * 0.5, leftBays, "LeftBound")
	buildSide(z.MaxX + thick * 0.5, rightBays, "RightBound")

	if #frontBays == 0 then
		NonLinearMapCore.MakeBoundWall(toWorld(orig, 0, wallY, z.MaxF + thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "FrontBoundFull").Parent = boundsFolder
		return
	end

	local sortedFront = table.clone(frontBays)
	table.sort(sortedFront, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX - thick
	for i, bay in ipairs(sortedFront) do
		local gapW = (bay.X - bay.Width * 0.5) - cursorX
		if gapW > 0.5 then
			NonLinearMapCore.MakeBoundWall(toWorld(orig, cursorX + gapW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(gapW, wallH, thick), 0, "FrontGap_" .. tostring(i)).Parent = boundsFolder
		end
		cursorX = bay.X + bay.Width * 0.5
	end
	local rightGap = (z.MaxX + thick) - cursorX
	if rightGap > 0.5 then
		NonLinearMapCore.MakeBoundWall(toWorld(orig, cursorX + rightGap * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(rightGap, wallH, thick), 0, "FrontGap_End").Parent = boundsFolder
	end
end

function NonLinearMapCore.BuildZoneMarkers(
	orig: Vector3,
	surfaceY: number,
	z: any,
	markersFolder: Folder,
	toCFrame: (Vector3, number, number, number, number?) -> CFrame,
	tagPrefix: string,
	bossSpawnLocal: SpawnPointDef,
	bossYOffset: number,
	extraBossMarker: { Name: string, X: number, Y: number, F: number, Tag: string }?
)
	NonLinearMapCore.MakeMarker(orig, "ZoneCenter", z.CenterX, surfaceY, z.CenterF, z.Id, nil, toCFrame).Parent = markersFolder
	for i, offX in ipairs({ -6, -2, 2, 6 }) do
		NonLinearMapCore.MakeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, surfaceY, z.EntryF, z.Id, tagPrefix .. "PlayerSpawn", toCFrame).Parent = markersFolder
	end
	if z.Category == "Event" then
		return
	end
	for i, pt in ipairs(z.EnemySpawns) do
		NonLinearMapCore.MakeMarker(orig, "EnemySpawn_" .. tostring(i), pt.X, surfaceY, pt.F, z.Id, tagPrefix .. "EnemySpawn", toCFrame).Parent = markersFolder
	end
	if z.Category == "Boss" then
		NonLinearMapCore.MakeMarker(orig, "BossSpawn", bossSpawnLocal.X, surfaceY + bossYOffset, bossSpawnLocal.F, z.Id, tagPrefix .. "BossSpawn", toCFrame).Parent = markersFolder
		if extraBossMarker then
			NonLinearMapCore.MakeMarker(orig, extraBossMarker.Name, extraBossMarker.X, surfaceY + extraBossMarker.Y, extraBossMarker.F, z.Id, extraBossMarker.Tag, toCFrame).Parent = markersFolder
		end
	end
end

--------------------------------------------------------------------
-- 6. ALMOHADILLA DE EVENTO VACÍA (HOLGURAS >= 0.16 STUDS)
--------------------------------------------------------------------
function NonLinearMapCore.BuildEventPlaceholderPad(
	cf: CFrame,
	eventKind: EventKind,
	title: string,
	desc: string,
	ringDark: Color3,
	accentColor: Color3,
	bgColor: Color3
): Model
	local parts: { Instance } = {}
	-- PadRing top = +0.46 | PadAccent top = +0.62 (separación 0.16 studs sobre pisos/senderos)
	local pad = NonLinearMapCore.MakePart(Vector3.new(0.32, 12.6, 12.6), cf * CFrame.new(0, 0.30, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Slate,
		Color = ringDark,
	})
	local padGlow = NonLinearMapCore.MakePart(Vector3.new(0.20, 10.6, 10.6), cf * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "EventPadAccent",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = accentColor,
		Transparency = 0.72,
	})
	NonLinearMapCore.MarkDecorative(pad, false)
	NonLinearMapCore.MarkDecorative(padGlow, false)
	NonLinearMapCore.TagPulse(padGlow, 0.56, 0.80, 1.3, 0)
	table.insert(parts, pad)
	table.insert(parts, padGlow)

	local spawnMarker = NonLinearMapCore.MakePart(Vector3.new(3, 0.5, 3), cf * CFrame.new(0, 0.90, 0), {
		Name = "EventPlaceholderSpawn",
		Transparency = 1,
	})
	NonLinearMapCore.MarkDecorative(spawnMarker, false)
	spawnMarker:SetAttribute("EventKind", eventKind)
	spawnMarker:SetAttribute("EventLabel", title)
	table.insert(parts, spawnMarker)

	local gui = Instance.new("BillboardGui")
	gui.Name = "EventPlaceholderGui"
	gui.Size = UDim2.new(0, 260, 0, 56)
	gui.StudsOffset = Vector3.new(0, 6.5, 0)
	gui.MaxDistance = 110
	gui.AlwaysOnTop = false
	gui.Parent = spawnMarker

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BackgroundTransparency = 0.24
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = accentColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = bg

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -12, 0.52, 0)
	tLbl.Position = UDim2.fromOffset(6, 2)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextScaled = true
	tLbl.TextColor3 = accentColor
	tLbl.Text = title
	tLbl.Parent = bg

	local dLbl = Instance.new("TextLabel")
	dLbl.Size = UDim2.new(1, -12, 0.4, 0)
	dLbl.Position = UDim2.new(0, 6, 0.56, 0)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.Gotham
	dLbl.TextScaled = true
	dLbl.TextColor3 = Color3.fromRGB(236, 240, 238)
	dLbl.Text = desc
	dLbl.Parent = bg

	return NonLinearMapCore.FinalizeModel("EventPlaceholderPad", parts, cf)
end

--------------------------------------------------------------------
-- 7. PUERTA DE BIFURCACIÓN (1 POINTLIGHT CENTRADO POR PUERTA)
--------------------------------------------------------------------
function NonLinearMapCore.BuildAbilityDoorGate(cf: CFrame, opts: AbilityDoorOptions, theme: DoorTheme): Model
	local openingW = opts.OpeningWidth or 18
	local style = opts.Style or "Combat"
	local locked = if opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "Boss")
	local isEvent = (style == "Event")
	local abilityColor = opts.AccentColor or (if isBoss then theme.BossAccent elseif isEvent then theme.EventGold else theme.SealOpen)
	local visualAccent = if locked then theme.SealSealed else abilityColor

	local badgeText = if isBoss
		then theme.BossBadgeText
		elseif isEvent then "✦ CÁMARA DE EVENTO · VACÍA"
		else "⚔ COMBATE"
	local subText = opts.SubTitle or "Al pasar esta puerta: +1 Nivel"
	local destText = opts.DestinationLabel or "Sala aleatoria"
	local statusText = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Cruza esta puerta"

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 2.4
	local doorH = if isBoss then 22 else 17

	for _, sx in ipairs({ -pillarX, pillarX }) do
		local plinth = NonLinearMapCore.MakePart(Vector3.new(5.4, 2.4, 5.4), cf * CFrame.new(sx, 1.2, 0), {
			Name = "GatePlinth",
			Material = theme.PlinthMaterial or Enum.Material.Rock,
			Color = theme.PlinthColor,
			CanCollide = true,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		local col = NonLinearMapCore.MakePart(Vector3.new(3.8, doorH + 4.4, 3.8), cf * CFrame.new(sx, (doorH + 4.4) * 0.5, 0), {
			Name = "GatePillar",
			Material = theme.PillarMaterial or Enum.Material.SmoothPlastic,
			Color = if isBoss then theme.BossPillarColor else theme.PillarColor,
			CanCollide = true,
			CanTouch = false,
			CanQuery = false,
			CastShadow = true,
		})
		local lantern = NonLinearMapCore.MakePart(Vector3.new(2.1, 2.1, 2.1), cf * CFrame.new(sx, doorH + 5.6, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = visualAccent,
		})
		NonLinearMapCore.MarkDecorative(lantern, false)
		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, lantern)
	end

	local lintel = NonLinearMapCore.MakePart(Vector3.new(openingW + 12, 3.0, 5.0), cf * CFrame.new(0, doorH + 2.2, 0), {
		Name = "GateLintel",
		Material = theme.PlinthMaterial or Enum.Material.Rock,
		Color = theme.PlinthColor,
	})
	NonLinearMapCore.MarkDecorative(lintel, false)

	local accentBand = NonLinearMapCore.MakePart(Vector3.new(openingW + 4, 0.72, 5.4), cf * CFrame.new(0, doorH + 0.80, 0), {
		Name = "AbilityColorBand",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 0.35 else 0.05,
	})
	NonLinearMapCore.MarkDecorative(accentBand, false)

	local centerLight = Instance.new("PointLight")
	centerLight.Name = "GateCenterLight"
	centerLight.Color = visualAccent
	centerLight.Brightness = 1.9
	centerLight.Range = 22
	centerLight.Parent = accentBand
	table.insert(parts, lintel)
	table.insert(parts, accentBand)

	local board = NonLinearMapCore.MakePart(
		Vector3.new(math.min(18, openingW + 2), 5.6, 0.75),
		cf * CFrame.new(0, doorH + 6.8, 1.9) * CFrame.Angles(math.rad(-14), 0, 0),
		{
			Name = "AbilitySignBoard",
			Material = Enum.Material.Wood,
			Color = theme.BoardColor,
		}
	)
	NonLinearMapCore.MarkDecorative(board, false)

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "DoorSurfaceSign"
	surfaceGui.Face = Enum.NormalId.Back
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 28
	surfaceGui.LightInfluence = 0.15
	surfaceGui.Parent = board

	local sBg = Instance.new("Frame")
	sBg.Size = UDim2.fromScale(1, 1)
	sBg.BackgroundColor3 = theme.SignBgColor
	sBg.BackgroundTransparency = 0.08
	sBg.BorderSizePixel = 0
	sBg.Parent = surfaceGui

	local sStroke = Instance.new("UIStroke")
	sStroke.Color = abilityColor
	sStroke.Thickness = 4
	sStroke.Parent = sBg

	local sBadge = Instance.new("TextLabel")
	sBadge.Name = "Badge"
	sBadge.Size = UDim2.new(1, -14, 0.24, 0)
	sBadge.Position = UDim2.fromOffset(7, 4)
	sBadge.BackgroundTransparency = 1
	sBadge.Font = Enum.Font.GothamBold
	sBadge.TextScaled = true
	sBadge.TextColor3 = if isBoss then theme.BossAccent elseif isEvent then theme.EventGold else theme.BadgeTextColor
	sBadge.Text = badgeText
	sBadge.Parent = sBg

	local sTitle = Instance.new("TextLabel")
	sTitle.Name = "Title"
	sTitle.Size = UDim2.new(1, -14, 0.36, 0)
	sTitle.Position = UDim2.new(0, 7, 0.26, 0)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.TextScaled = true
	sTitle.TextColor3 = abilityColor
	sTitle.Text = opts.Title
	sTitle.Parent = sBg

	local sSub = Instance.new("TextLabel")
	sSub.Name = "SubTitle"
	sSub.Size = UDim2.new(1, -14, 0.24, 0)
	sSub.Position = UDim2.new(0, 7, 0.64, 0)
	sSub.BackgroundTransparency = 1
	sSub.Font = Enum.Font.GothamMedium
	sSub.TextScaled = true
	sSub.TextColor3 = theme.SubTextColor
	sSub.Text = subText
	sSub.Parent = sBg
	table.insert(parts, board)

	local signAnchor = NonLinearMapCore.MakePart(Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 12.6, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = visualAccent,
	})
	NonLinearMapCore.MarkDecorative(signAnchor, false)

	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 290, 0, 96)
	gui.MaxDistance = 240
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local card = Instance.new("Frame")
	card.Name = "SignCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = theme.SignBgColor
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Name = "BorderStroke"
	stroke.Color = abilityColor
	stroke.Thickness = 2
	stroke.Transparency = 0.1
	stroke.Parent = card

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Name = "Badge"
	badgeLbl.Size = UDim2.new(1, -12, 0.2, 0)
	badgeLbl.Position = UDim2.fromOffset(6, 4)
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.GothamBold
	badgeLbl.TextScaled = true
	badgeLbl.TextColor3 = if isBoss then theme.BossAccent elseif isEvent then theme.EventGold else theme.BadgeTextColor
	badgeLbl.Text = badgeText
	badgeLbl.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, -12, 0.28, 0)
	titleLbl.Position = UDim2.new(0, 6, 0.22, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = abilityColor
	titleLbl.TextStrokeTransparency = 0.35
	titleLbl.Text = "⬆ " .. opts.Title
	titleLbl.Parent = card

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubTitle"
	subLbl.Size = UDim2.new(1, -12, 0.18, 0)
	subLbl.Position = UDim2.new(0, 6, 0.5, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamMedium
	subLbl.TextScaled = true
	subLbl.TextColor3 = theme.SubTextColor
	subLbl.Text = subText
	subLbl.Parent = card

	local destLbl = Instance.new("TextLabel")
	destLbl.Name = "Destination"
	destLbl.Size = UDim2.new(1, -12, 0.14, 0)
	destLbl.Position = UDim2.new(0, 6, 0.67, 0)
	destLbl.BackgroundTransparency = 1
	destLbl.Font = Enum.Font.Gotham
	destLbl.TextScaled = true
	destLbl.TextColor3 = theme.DestTextColor
	destLbl.Text = "→ " .. destText
	destLbl.Parent = card

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Size = UDim2.new(1, -12, 0.16, 0)
	statusLbl.Position = UDim2.new(0, 6, 0.82, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else abilityColor
	statusLbl.Text = statusText
	statusLbl.Parent = card
	table.insert(parts, signAnchor)

	local leafW = halfOpen - 0.1
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (leafW * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen + leafW * 0.55), doorH * 0.5, 0)
		local panel = NonLinearMapCore.MakePart(Vector3.new(leafW, doorH, 1.8), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = theme.LeafMaterial or Enum.Material.SmoothPlastic,
			Color = if isBoss then theme.BossLeafColor else theme.LeafColor,
			CanCollide = locked,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		})
		local bar = NonLinearMapCore.MakePart(Vector3.new(leafW - 0.8, 1.15, 2.25), if locked then closedCf else openCf, {
			Name = "LeafBar",
			Material = theme.PlinthMaterial or Enum.Material.Rock,
			Color = theme.BarColor,
		})
		NonLinearMapCore.MarkDecorative(bar, false)
		local leafModel = NonLinearMapCore.FinalizeModel(
			if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf",
			{ panel, bar },
			if locked then closedCf else openCf
		)
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	table.insert(parts, NonLinearMapCore.MakePart(Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = theme.SealSealed,
		Transparency = if locked then 0.48 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}))

	-- ThresholdGlow top = +0.52 (holgura >= 0.16 sobre suelos en +0.30..+0.36)
	local thresholdGlow = NonLinearMapCore.MakePart(Vector3.new(openingW - 1, 0.22, 4.4), cf * CFrame.new(0, 0.41, 2.5), {
		Name = "ThresholdGlow",
		Material = Enum.Material.Neon,
		Color = abilityColor,
		Transparency = if locked then 1 else 0.52,
	})
	NonLinearMapCore.MarkDecorative(thresholdGlow, false)
	table.insert(parts, thresholdGlow)

	local trigger = NonLinearMapCore.MakePart(Vector3.new(openingW - 1.5, doorH * 0.8, 6.5), cf * CFrame.new(0, doorH * 0.4, 2.2), {
		Name = "GateExitTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = not locked,
		CastShadow = false,
	})
	trigger:SetAttribute("DoorIndex", opts.DoorIndex)
	trigger:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorChoicePrompt"
	prompt.ActionText = "Cruzar puerta (+1 Nivel)"
	prompt.ObjectText = opts.Title .. " → " .. destText
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 16
	prompt.Enabled = not locked
	prompt.Parent = trigger
	table.insert(parts, trigger)

	local model = NonLinearMapCore.FinalizeModel("BranchDoor_" .. tostring(opts.DoorIndex), parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	model:SetAttribute("DoorIndex", opts.DoorIndex)
	model:SetAttribute("UpgradeSlot", opts.UpgradeSlot or "")
	model:SetAttribute("AccentColor", abilityColor)
	model:SetAttribute("SealSealedColor", theme.SealSealed)
	return model
end

local function applyBranchDoorState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local abilityColor = (gateModel:GetAttribute("AccentColor") :: Color3?) or Color3.fromRGB(106, 232, 146)
	local sealedColor = (gateModel:GetAttribute("SealSealedColor") :: Color3?) or Color3.fromRGB(224, 92, 68)
	local activeColor = if locked then sealedColor else abilityColor

	local barrier = gateModel:FindFirstChild("SealBarrier")
	if barrier and barrier:IsA("BasePart") then
		barrier.CanCollide = locked
		barrier.Transparency = if locked then 0.48 else 1
	end

	local threshold = gateModel:FindFirstChild("ThresholdGlow")
	if threshold and threshold:IsA("BasePart") then
		threshold.Transparency = if locked then 1 else 0.50
	end

	local band = gateModel:FindFirstChild("AbilityColorBand")
	if band and band:IsA("BasePart") then
		band.Transparency = if locked then 0.35 else 0.04
		local light = band:FindFirstChild("GateCenterLight")
		if light and light:IsA("PointLight") then
			light.Color = activeColor
		end
	end

	local trigger = gateModel:FindFirstChild("GateExitTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = not locked
		local prompt = trigger:FindFirstChild("DoorChoicePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = not locked
		end
	end

	for _, child in ipairs(gateModel:GetChildren()) do
		if child:IsA("BasePart") and child.Name == "SealLantern" then
			child.Color = activeColor
		elseif child:IsA("BasePart") and child.Name == "GateCrestOrb" then
			local gui = child:FindFirstChild("GateSignGui")
			local card = if gui then gui:FindFirstChild("SignCard") else nil
			local statusLbl = if card then card:FindFirstChild("Status") else nil
			if statusLbl and statusLbl:IsA("TextLabel") then
				statusLbl.Text = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Cruza esta puerta"
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else abilityColor
			end
		end
	end

	local token = (gateAnimTokens[gateModel] or 0) + 1
	gateAnimTokens[gateModel] = token

	for _, leafName in ipairs({ "LeftDoorLeaf", "RightDoorLeaf" }) do
		local leafModel = gateModel:FindFirstChild(leafName)
		if leafModel and leafModel:IsA("Model") then
			local closedCf = leafModel:GetAttribute("ClosedCFrame") :: CFrame?
			local openCf = leafModel:GetAttribute("OpenCFrame") :: CFrame?
			local panel = leafModel:FindFirstChild("LeafPanel")
			if panel and panel:IsA("BasePart") then
				panel.CanCollide = locked
			end
			if closedCf and openCf then
				local targetCf = if locked then closedCf else openCf
				if instant or alreadyLocked == locked then
					leafModel:PivotTo(targetCf)
				else
					local startCf = leafModel:GetPivot()
					local alphaVal = Instance.new("NumberValue")
					alphaVal.Value = 0
					local conn = alphaVal:GetPropertyChangedSignal("Value"):Connect(function()
						if gateAnimTokens[gateModel] ~= token or not leafModel.Parent then
							return
						end
						leafModel:PivotTo(startCf:Lerp(targetCf, alphaVal.Value))
					end)
					local tween = TweenService:Create(alphaVal, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 1 })
					tween.Completed:Once(function()
						conn:Disconnect()
						alphaVal:Destroy()
						if gateAnimTokens[gateModel] == token and leafModel.Parent then
							leafModel:PivotTo(targetCf)
						end
					end)
					tween:Play()
				end
			end
		end
	end
end

function NonLinearMapCore.SetStageDoorOffers(stage: Model, offers: { DoorOffer })
	stageDoorOffers[stage] = table.clone(offers)
end

function NonLinearMapCore.GetStageDoorOffers(stage: Model): { DoorOffer }
	return stageDoorOffers[stage] or {}
end

function NonLinearMapCore.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber")
	if not chamber then
		return
	end
	local bounds = chamber:FindFirstChild("Bounds")
	if bounds then
		for _, child in ipairs(bounds:GetChildren()) do
			if child:IsA("BasePart") and string.sub(child.Name, 1, 14) == "ZoneGate_Exit_" then
				child.CanCollide = locked
			end
		end
	end
	local doorsFolder = chamber:FindFirstChild("Doors")
	if doorsFolder then
		for _, child in ipairs(doorsFolder:GetChildren()) do
			if child:IsA("Model") and string.sub(child.Name, 1, 11) == "BranchDoor_" then
				applyBranchDoorState(child, locked, instant)
			end
		end
	end
end

function NonLinearMapCore.GetDoorTriggers(stage: Model): { DoorTriggerHandle }
	local handles: { DoorTriggerHandle } = {}
	local chamber = stage:FindFirstChild("ActiveChamber")
	local doorsFolder = if chamber then chamber:FindFirstChild("Doors") else nil
	local offers = stageDoorOffers[stage] or {}
	local offerByBay: { [number]: DoorOffer } = {}
	for _, o in ipairs(offers) do
		offerByBay[o.DoorIndex] = o
	end
	if not doorsFolder then
		return handles
	end
	for _, child in ipairs(doorsFolder:GetChildren()) do
		if child:IsA("Model") and string.sub(child.Name, 1, 11) == "BranchDoor_" then
			local bayIndex = (child:GetAttribute("DoorIndex") :: number?) or 0
			local trigger = child:FindFirstChild("GateExitTrigger")
			local offer = offerByBay[bayIndex]
			if trigger and trigger:IsA("BasePart") and offer then
				local prompt = trigger:FindFirstChild("DoorChoicePrompt")
				table.insert(handles, {
					DoorIndex = bayIndex,
					Offer = offer,
					Trigger = trigger,
					Prompt = if prompt and prompt:IsA("ProximityPrompt") then prompt else nil,
				})
			end
		end
	end
	return handles
end

--------------------------------------------------------------------
-- 8. PORTAL RÚNICO NATIVO MICRO-VOXEL (100% SIN HUNYUAN)
--------------------------------------------------------------------
function NonLinearMapCore.BuildNativeRunicPortal(cf: CFrame, opts: PortalOptions?, theme: PortalTheme): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 34
	local targetLabel = (opts and opts.TargetLabel) or theme.TargetStage
	local subLabel = (opts and opts.SubLabel) or (if active then theme.ActiveLabel else theme.SealedLabel)
	local stoneMat = theme.StoneMaterial or Enum.Material.Rock
	local parts: { Instance } = {}

	-- Basamento escalonado en 2 niveles con holgura limpia
	local baseLower = NonLinearMapCore.MakePart(Vector3.new(38, 1.4, 15), cf * CFrame.new(0, 0.7, 0), {
		Name = "PortalStepBaseLower",
		Material = stoneMat,
		Color = theme.BaseLowerColor,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	local baseUpper = NonLinearMapCore.MakePart(Vector3.new(31, 1.3, 11.4), cf * CFrame.new(0, 2.05, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Cobblestone,
		Color = theme.BaseUpperColor,
		CanCollide = true,
		CanTouch = false,
		CanQuery = false,
		CastShadow = false,
	})
	table.insert(parts, baseLower)
	table.insert(parts, baseUpper)

	-- Anillo monumental de 10 dovelas talladas con runas brillantes
	local ringR = archH * 0.42
	local coreCenter = cf * CFrame.new(0, ringR + 2.6, 0)
	local voussoirCount = 10
	for i = 1, voussoirCount do
		local ang = ((i - 1) / voussoirCount) * math.pi * 2
		local vx = math.cos(ang) * ringR
		local vy = math.sin(ang) * ringR
		if vy > -ringR * 0.86 then
			local segCf = coreCenter * CFrame.new(vx, vy, 0) * CFrame.Angles(0, 0, ang)
			local block = NonLinearMapCore.MakePart(Vector3.new(4.4, 7.6, 4.6), segCf, {
				Name = "PortalVoussoir_" .. tostring(i),
				Material = stoneMat,
				Color = if i % 2 == 0 then theme.ArchDarkColor else theme.ArchColor,
			})
			NonLinearMapCore.MarkDecorative(block, i % 3 == 0)
			table.insert(parts, block)

			local rune = NonLinearMapCore.MakePart(Vector3.new(1.4, 2.4, 5.0), segCf, {
				Name = "PortalRune_" .. tostring(i),
				Material = Enum.Material.Neon,
				Color = theme.RuneColor,
				Transparency = if active then 0.14 else 0.72,
			})
			NonLinearMapCore.MarkDecorative(rune, false)
			NonLinearMapCore.TagPulse(rune, if active then 0.08 else 0.60, if active then 0.42 else 0.86, 1.8, i * 0.55)
			table.insert(parts, rune)
		end
	end

	-- Decoración arquitectónica exclusiva de cada jefe (costillas, alas de arcilla, dintel torii, etc.)
	if theme.DecorateFrame then
		theme.DecorateFrame(parts, cf, archH)
	end

	local coreDia = ringR * 1.62
	local portalCore = NonLinearMapCore.MakePart(Vector3.new(1.4, coreDia, coreDia), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then theme.PortalActiveColor else theme.PortalDormant,
		Transparency = if active then 0.22 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = theme.PortalActiveColor
	coreLight.Brightness = if active then 3.2 else 0
	coreLight.Range = 40
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(theme.PortalCoreLight, theme.PortalSecondary)
	vortexParticles.LightEmission = 0.75
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.3),
		NumberSequenceKeypoint.new(0.5, 0.85),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.4)
	vortexParticles.Rate = if active then 16 else 0
	vortexParticles.Speed = NumberRange.new(2.5, 6.5)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = theme.PromptName
	prompt.ActionText = "Entrar al Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 18
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	-- Aro energético giratorio exterior (AmbientSpin en cliente)
	local ringParts: { Instance } = {}
	local haloR = ringR * 0.90
	for k = 1, 6 do
		local a = ((k - 1) / 6) * math.pi * 2
		local arc = NonLinearMapCore.MakePart(Vector3.new(0.55, 2.2, 5.4), coreCenter * CFrame.new(math.cos(a) * haloR, math.sin(a) * haloR, 0) * CFrame.Angles(0, 0, a) * CFrame.Angles(0, math.rad(90), 0), {
			Name = "HaloSeg_" .. tostring(k),
			Material = Enum.Material.Neon,
			Color = theme.PortalCoreLight,
			Transparency = if active then 0.35 else 1,
		})
		NonLinearMapCore.MarkDecorative(arc, false)
		table.insert(ringParts, arc)
	end
	local energyRing = NonLinearMapCore.FinalizeModel("PortalEnergyRing", ringParts, coreCenter)
	NonLinearMapCore.TagSpin(energyRing, "Z", 0.75, 0)
	table.insert(parts, energyRing)

	local trigger = NonLinearMapCore.MakePart(Vector3.new(coreDia * 0.95, coreDia * 0.95, 6), coreCenter, {
		Name = theme.TriggerName,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	})
	table.insert(parts, trigger)

	local signAnchor = NonLinearMapCore.MakePart(Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 14.5, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	NonLinearMapCore.MarkDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 310, 0, 62)
	gui.MaxDistance = 170
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then theme.PortalCoreLight else Color3.fromRGB(204, 206, 200)
	titleLbl.TextStrokeTransparency = 0.2
	titleLbl.Text = targetLabel
	titleLbl.Parent = gui

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Position = UDim2.fromScale(0, 0.56)
	statusLbl.Size = UDim2.new(1, 0, 0.44, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if active then theme.PortalActiveColor else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = NonLinearMapCore.FinalizeModel(theme.Name, parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", theme.TargetStage)
	portalModel:SetAttribute("PortalPromptName", theme.PromptName)
	portalModel:SetAttribute("PortalTriggerName", theme.TriggerName)
	portalModel:SetAttribute("ActiveColor", theme.PortalActiveColor)
	portalModel:SetAttribute("ActiveLightColor", theme.PortalCoreLight)
	portalModel:SetAttribute("DormantColor", theme.PortalDormant)
	portalModel:SetAttribute("SealedText", theme.SealedLabel)
	portalModel:SetAttribute("ActiveText", theme.ActiveLabel)
	return portalModel
end

function NonLinearMapCore.SetExitPortalActive(portal: Model?, active: boolean, instant: boolean?)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local activeColor = (portal:GetAttribute("ActiveColor") :: Color3?) or Color3.fromRGB(255, 198, 84)
	local lightColor = (portal:GetAttribute("ActiveLightColor") :: Color3?) or Color3.fromRGB(255, 240, 190)
	local dormantColor = (portal:GetAttribute("DormantColor") :: Color3?) or Color3.fromRGB(58, 56, 54)
	local promptName = (portal:GetAttribute("PortalPromptName") :: string?) or "ExitPortalPrompt"
	local triggerName = (portal:GetAttribute("PortalTriggerName") :: string?) or "ExitPortalTrigger"
	local sealedText = (portal:GetAttribute("SealedText") :: string?) or "SELLADO"
	local activeText = (portal:GetAttribute("ActiveText") :: string?) or "PORTAL ACTIVO — Entra para avanzar"

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then activeColor else dormantColor
		local targetTransparency = if active then 0.22 else 0.86
		if instant then
			core.Color = targetColor
			core.Transparency = targetTransparency
		else
			TweenService:Create(core, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = targetColor,
				Transparency = targetTransparency,
			}):Play()
		end
		local light = core:FindFirstChild("PortalLight")
		if light and light:IsA("PointLight") then
			light.Enabled = active
			light.Brightness = if active then 3.2 else 0
		end
		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 16 else 0
			if active then
				particles:Emit(14)
			end
		end
		local prompt = core:FindFirstChild(promptName)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring then
		for _, seg in ipairs(ring:GetChildren()) do
			if seg:IsA("BasePart") then
				local targetT = if active then 0.35 else 1
				if instant then
					seg.Transparency = targetT
				else
					TweenService:Create(seg, TweenInfo.new(0.85), { Transparency = targetT }):Play()
				end
			end
		end
	end

	local trigger = portal:FindFirstChild(triggerName)
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then lightColor else Color3.fromRGB(204, 206, 200)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then activeText else sealedText
			statusLbl.TextColor3 = if active then activeColor else Color3.fromRGB(255, 146, 118)
		end
	end
end

function NonLinearMapCore.BindPortalToBoss(
	portal: Model?,
	bossModel: Model,
	setActiveFn: (active: boolean, instant: boolean?) -> (),
	onEnterPortal: ((player: Player) -> ())?
)
	setActiveFn(false, true)
	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			setActiveFn(true, false)
		end)
	end
	if onEnterPortal and portal then
		local promptName = (portal:GetAttribute("PortalPromptName") :: string?) or ""
		local core = portal:FindFirstChild("PortalCore")
		local prompt = if core and promptName ~= "" then core:FindFirstChild(promptName) else portal:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

function NonLinearMapCore.ClearStageBase(
	stageName: string,
	effectNames: { string },
	cloudsName: string?,
	terrainBounds: { MinX: number, MaxX: number, MinY: number, MaxY: number, MinF: number, MaxF: number }?,
	origin: Vector3?,
	toWorld: ((Vector3, number, number, number) -> Vector3)?,
	stopHazardsFn: ((Model) -> ())?
)
	local existing = workspace:FindFirstChild(stageName)
	if existing then
		if existing:IsA("Model") and stopHazardsFn then
			stopHazardsFn(existing)
		end
		existing:Destroy()
	end
	for _, effectName in ipairs(effectNames) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end
	if cloudsName then
		local clouds = workspace.Terrain:FindFirstChild(cloudsName)
		if clouds then
			clouds:Destroy()
		end
	end
	if terrainBounds and origin and toWorld then
		local chunkSize = 360
		for fStart = terrainBounds.MinF, terrainBounds.MaxF, chunkSize do
			local fEnd = math.min(terrainBounds.MaxF, fStart + chunkSize)
			NonLinearMapCore.FillTerrainBlock(
				origin,
				terrainBounds.MinX,
				terrainBounds.MaxX,
				terrainBounds.MinY,
				terrainBounds.MaxY,
				fStart,
				fEnd,
				Enum.Material.Air,
				toWorld
			)
			task.wait()
		end
	end
end

return NonLinearMapCore
