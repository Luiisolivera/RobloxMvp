--!strict
-- Fábricas modulares del Estadio Chunin invadido por arena (Gaara Fase 1 / Shukaku Fase 2),
-- inspiradas en GAARA1.jpg, GAARA2.jpg y GAARA3.jpg.
-- Reutiliza mallas 3D existentes de Hunyuan en ReplicatedStorage.Assets.NarutoPropMeshes
-- con compensación de escala medida en Studio (y sin usar 03_next_round_portal_pedestal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GaaraLayout = require(script.Parent:WaitForChild("GaaraLayout"))
local Palette = GaaraLayout.Palette

export type PortalOptions = {
	TargetLabel: string?,
	SubLabel: string?,
	Active: boolean?,
	ArchHeight: number?,
}

export type SealGateOptions = {
	OpeningWidth: number?,
	WallLength: number?,
	Style: GaaraLayout.GateStyle?,
	Label: string?,
	SubLabel: string?,
	Locked: boolean?,
}

local GaaraProps = {}

-- Compensación de escala visual medida en Studio para NarutoPropMeshes.rbxmx
local MESH_VISUAL_FIX: { [string]: { ScaleMult: number, SinkRatio: number } } = {
	["01_rift_portal_arch"] = { ScaleMult = 8.5, SinkRatio = 0.44 },
	["12_ruined_stone_wall_straight"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["13_ruined_stone_wall_corner"] = { ScaleMult = 3.2, SinkRatio = 0.35 },
	["19_stone_arch_broken"] = { ScaleMult = 3.6, SinkRatio = 0.37 },
	["20_broken_column"] = { ScaleMult = 3.4, SinkRatio = 0.36 },
	["25_stylized_rock"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["26_rock_slab_tilted"] = { ScaleMult = 3.0, SinkRatio = 0.35 },
	["27_rubble_pile"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["28_wooden_crate"] = { ScaleMult = 2.8, SinkRatio = 0.33 },
	["29_wooden_barrel"] = { ScaleMult = 2.8, SinkRatio = 0.33 },
	["36_sandbag_barricade"] = { ScaleMult = 3.0, SinkRatio = 0.34 },
	["40_stone_shrine_statue"] = { ScaleMult = 4.2, SinkRatio = 0.38 },
	["44_broken_runic_monolith"] = { ScaleMult = 3.8, SinkRatio = 0.37 },
	["47_stone_brazier"] = { ScaleMult = 3.6, SinkRatio = 0.36 },
	["48_ceramic_jar"] = { ScaleMult = 2.8, SinkRatio = 0.32 },
}

local function makePart(className: "Part" | "WedgePart", size: Vector3, cframe: CFrame, props: { [string]: any }?): BasePart
	local part: BasePart = if className == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	if part:IsA("Part") then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	if props then
		for key, value in pairs(props) do
			(part :: any)[key] = value
		end
	end
	return part
end

local function markDecorative(part: BasePart, castShadow: boolean?)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if castShadow ~= nil then
		part.CastShadow = castShadow
	end
end

local function finalizeModel(name: string, parts: { Instance }, pivotCf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	for _, item in ipairs(parts) do
		item.Parent = model
	end
	model.WorldPivot = pivotCf
	return model
end

function GaaraProps.PropMesh(
	templateName: string,
	targetCf: CFrame,
	targetHeight: number,
	targetMaxWidth: number?,
	collidable: boolean?
): Model?
	if not GaaraLayout.USE_HUNYUAN_MESHES then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local propFolder = if assets then assets:FindFirstChild("NarutoPropMeshes") else nil
	local template = if propFolder then propFolder:FindFirstChild(templateName) else nil
	if not template or not template:IsA("Model") then
		return nil
	end

	local fix = MESH_VISUAL_FIX[templateName]
	local visualMult = if fix then fix.ScaleMult else 1
	local sinkRatio = if fix then fix.SinkRatio else 0

	local clone = template:Clone()
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = (collidable == true)
			desc.CanTouch = false
			desc.CanQuery = false
		end
	end

	local _, bbSize = clone:GetBoundingBox()
	local scale = (targetHeight / math.max(1, bbSize.Y)) * visualMult
	if targetMaxWidth then
		local maxHoriz = math.max(bbSize.X, bbSize.Z)
		if (maxHoriz * scale) / visualMult > targetMaxWidth then
			scale = (targetMaxWidth / math.max(1, maxHoriz)) * visualMult
		end
	end
	clone:ScaleTo(scale)

	local newBbCf, newBbSize = clone:GetBoundingBox()
	clone.WorldPivot = CFrame.new(newBbCf.Position - Vector3.new(0, newBbSize.Y * (0.5 - sinkRatio), 0))
	clone:PivotTo(targetCf)
	return clone
end

-- Suelo de losas de arenisca agrietada con juntas sutiles (GAARA2.jpg)
function GaaraProps.SandstoneFloorGrid(cf: CFrame, width: number, length: number): Model
	local parts: { Instance } = {}
	local base = makePart("Part", Vector3.new(width, 0.25, length), cf * CFrame.new(0, 0.04, 0), {
		Name = "SandstoneDeck",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	markDecorative(base, false)
	table.insert(parts, base)

	local step = 20
	local cols = math.max(1, math.floor(length / step))
	for i = 0, cols do
		local lz = -length * 0.5 + i * (length / cols)
		local joint = makePart("Part", Vector3.new(width - 2, 0.14, 0.65), cf * CFrame.new(0, 0.12, lz), {
			Name = "FloorJointZ_" .. tostring(i),
			Material = Enum.Material.Slate,
			Color = Palette.TileJoint,
		})
		markDecorative(joint, false)
		table.insert(parts, joint)
	end

	return finalizeModel("SandstoneFloorGrid", parts, cf)
end

-- Duna baja de arena dorada que invade los bordes del suelo sin tapar el combate (GAARA1 y GAARA2)
function GaaraProps.SandDrift(cf: CFrame, width: number, depth: number, height: number): Model
	local parts: { Instance } = {}
	local main = makePart("Part", Vector3.new(width, height * 2, depth), cf * CFrame.new(0, -height * 0.45, 0), {
		Name = "SandDriftMain",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Sand,
		Color = Palette.SandGolden,
	})
	markDecorative(main, false)
	table.insert(parts, main)

	local crest = makePart("Part", Vector3.new(width * 0.72, height * 1.4, depth * 0.68), cf * CFrame.new(width * 0.16, -height * 0.28, -depth * 0.1), {
		Name = "SandDriftCrest",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Sand,
		Color = Palette.SandWarm,
	})
	markDecorative(crest, false)
	table.insert(parts, crest)

	return finalizeModel("SandDrift", parts, cf)
end

-- Pilar monumental de arenisca con segmentos tallados (intacto o roto — GAARA1.jpg)
function GaaraProps.TallArenaPillar(cf: CFrame, height: number?, broken: boolean?): Model
	local h = height or 36
	local parts: { Instance } = {}
	local actualH = if broken then h * 0.56 else h

	-- Zócalo cuadrado escalonado
	table.insert(parts, makePart("Part", Vector3.new(9.2, 3.0, 9.2), cf * CFrame.new(0, 1.5, 0), {
		Name = "PillarBaseLower",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(7.8, 2.4, 7.8), cf * CFrame.new(0, 4.0, 0), {
		Name = "PillarBaseUpper",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneMid,
	}))

	-- Segmentos del fuste con bandas de unión sutiles (GAARA1.jpg)
	local segCount = if broken then 3 else 5
	local shaftStartY = 5.2
	local segH = (actualH - shaftStartY) / segCount
	for i = 1, segCount do
		local sy = shaftStartY + (i - 0.5) * segH
		local segW = 6.2 - (i - 1) * 0.14
		local seg = makePart("Part", Vector3.new(segW, segH * 0.94, segW), cf * CFrame.new(0, sy, 0), {
			Name = "PillarSeg_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = if i % 2 == 0 then Palette.SandstoneLight else Palette.SandstoneMid,
		})
		table.insert(parts, seg)

		local ring = makePart("Part", Vector3.new(segW + 0.7, 0.55, segW + 0.7), cf * CFrame.new(0, sy + segH * 0.48, 0), {
			Name = "PillarBand_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneShade,
		})
		markDecorative(ring, false)
		table.insert(parts, ring)
	end

	if broken then
		local topBreak = makePart("WedgePart", Vector3.new(5.6, 3.8, 5.4), cf * CFrame.new(0, actualH + 1.4, 0) * CFrame.Angles(0, math.rad(35), 0), {
			Name = "BrokenTop",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneLight,
		})
		markDecorative(topBreak, true)
		table.insert(parts, topBreak)
	else
		local cap = makePart("Part", Vector3.new(8.6, 2.6, 8.6), cf * CFrame.new(0, actualH + 1.3, 0), {
			Name = "PillarCapital",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneDark,
		})
		markDecorative(cap, true)
		table.insert(parts, cap)
	end

	return finalizeModel("TallArenaPillar", parts, cf)
end

-- Segmento de gradas escalonadas del coliseo Chunin con muro inferior y arcada superior opcional (GAARA1 y GAARA2)
function GaaraProps.ColiseumBleacherSegment(cf: CFrame, width: number, addArches: boolean?): Model
	local parts: { Instance } = {}

	-- Muro de contención frontal de la arena
	local innerWall = makePart("Part", Vector3.new(width, 9.0, 4.5), cf * CFrame.new(0, 4.5, 0), {
		Name = "ArenaInnerWall",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneMid,
	})
	table.insert(parts, innerWall)

	-- Cornisa del muro inferior
	local coping = makePart("Part", Vector3.new(width + 0.6, 1.4, 5.4), cf * CFrame.new(0, 9.4, 0), {
		Name = "InnerWallCoping",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	markDecorative(coping, true)
	table.insert(parts, coping)

	-- 5 niveles de gradas escalonadas ascendiendo hacia atrás (+Z local)
	for tier = 1, 5 do
		local th = 3.4
		local ty = 9.0 + (tier - 0.5) * th
		local tz = 4.2 + (tier - 1) * 5.2
		local step = makePart("Part", Vector3.new(width + 2.4, th, 6.2), cf * CFrame.new(0, ty, tz), {
			Name = "BleacherTier_" .. tostring(tier),
			Material = Enum.Material.Sandstone,
			Color = if tier % 2 == 0 then Palette.SandstoneLight else Palette.SandstoneMid,
		})
		markDecorative(step, true)
		table.insert(parts, step)
	end

	-- Muro superior con arcadas clásicas del coliseo (GAARA1.jpg)
	if addArches then
		local archBaseY = 26.0
		local archZ = 27.5
		local archPillarCount = 3
		for i = 0, archPillarCount - 1 do
			local lx = -width * 0.36 + i * (width * 0.36)
			local col = makePart("Part", Vector3.new(4.4, 15, 4.6), cf * CFrame.new(lx, archBaseY + 7.5, archZ), {
				Name = "ArcadePillar_" .. tostring(i + 1),
				Material = Enum.Material.Sandstone,
				Color = Palette.SandstoneLight,
			})
			markDecorative(col, true)
			table.insert(parts, col)
		end
		local lintel = makePart("Part", Vector3.new(width + 1.5, 4.0, 5.2), cf * CFrame.new(0, archBaseY + 16.5, archZ), {
			Name = "ArcadeTopBeam",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneDark,
		})
		markDecorative(lintel, true)
		table.insert(parts, lintel)
	end

	return finalizeModel("ColiseumBleacherSegment", parts, cf)
end

-- Estatua guardián monumental de arenisca con espada apoyada al frente (GAARA2.jpg)
function GaaraProps.GuardianStatue(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	-- Pedestal de roca y arenisca
	table.insert(parts, makePart("Part", Vector3.new(20 * s, 6 * s, 16 * s), cf * CFrame.new(0, 3 * s, 0), {
		Name = "StatuePedestal",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	}))
	-- Manto y piernas esculpidas
	table.insert(parts, makePart("Part", Vector3.new(13 * s, 26 * s, 10 * s), cf * CFrame.new(0, 19 * s, 0), {
		Name = "StatueBody",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneMid,
	}))
	-- Hombreras anchas
	for _, side in ipairs({ -1, 1 }) do
		local pauldron = makePart("Part", Vector3.new(7 * s, 10 * s, 9.5 * s), cf * CFrame.new(side * 8.5 * s, 28 * s, 0.5 * s), {
			Name = "StatueShoulder",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneLight,
		})
		markDecorative(pauldron, true)
		table.insert(parts, pauldron)
	end
	-- Cabeza estilizada y yelmo
	local head = makePart("Part", Vector3.new(7.4 * s, 9.2 * s, 7.6 * s), cf * CFrame.new(0, 36.8 * s, 0.4 * s), {
		Name = "StatueHead",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	markDecorative(head, true)
	table.insert(parts, head)

	local crest = makePart("Part", Vector3.new(9.2 * s, 4.2 * s, 8.8 * s), cf * CFrame.new(0, 41.2 * s, -0.4 * s), {
		Name = "StatueHairBack",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	})
	markDecorative(crest, true)
	table.insert(parts, crest)

	-- Gran espada ceremonial de piedra sostenida verticalmente al frente
	local blade = makePart("Part", Vector3.new(2.8 * s, 24 * s, 1.4 * s), cf * CFrame.new(0, 16 * s, -6.2 * s), {
		Name = "StatueSwordBlade",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	local guard = makePart("Part", Vector3.new(8.2 * s, 1.8 * s, 2.2 * s), cf * CFrame.new(0, 27.5 * s, -6.2 * s), {
		Name = "StatueSwordGuard",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	})
	local hilt = makePart("Part", Vector3.new(1.8 * s, 5.2 * s, 1.8 * s), cf * CFrame.new(0, 30.8 * s, -6.2 * s), {
		Name = "StatueSwordHilt",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneShade,
	})
	markDecorative(blade, true)
	markDecorative(guard, true)
	markDecorative(hilt, false)
	table.insert(parts, blade)
	table.insert(parts, guard)
	table.insert(parts, hilt)

	return finalizeModel("GuardianStatue", parts, cf)
end

-- Ola colosal de arena dorada curvándose tras el borde del estadio (GAARA1.jpg)
function GaaraProps.GiantSandWave(cf: CFrame, scale: number?): Model
	local s = scale or 1
	local parts: { Instance } = {}

	local curCf = cf * CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-14), 0, 0)
	local segs = 7
	for i = 1, segs do
		local t = (i - 1) / (segs - 1)
		local segW = (112 - t * 38) * s
		local segH = (22 - t * 4) * s
		local segD = (24 - t * 6) * s
		local seg = makePart("Part", Vector3.new(segW, segH, segD), curCf * CFrame.new(0, segH * 0.45, 0), {
			Name = "WaveSeg_" .. tostring(i),
			Material = Enum.Material.Sand,
			Color = if i >= 6 then Palette.SandWaveCrest elseif i % 2 == 0 then Palette.SandGolden else Palette.SandWarm,
		})
		markDecorative(seg, true)
		table.insert(parts, seg)
		curCf = curCf * CFrame.new(0, segH * 0.72, 0) * CFrame.Angles(math.rad(-18.5), 0, math.rad(2.2))
	end

	-- Espuma/cresta de arena pulverizada en el pico de la ola
	local spray = makePart("Part", Vector3.new(72 * s, 10 * s, 14 * s), curCf * CFrame.new(0, 4 * s, -4 * s), {
		Name = "WaveSprayEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(spray, false)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Palette.SandWaveCrest, Palette.SandGolden)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10 * s), NumberSequenceKeypoint.new(1, 22 * s) })
	emitter.Lifetime = NumberRange.new(3, 5)
	emitter.Rate = 12
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(40, 22)
	emitter.Parent = spray
	table.insert(parts, spray)

	return finalizeModel("GiantSandWave", parts, cf)
end

-- Plataforma elevada escalonada del jefe dentro de la gran arena de Shukaku (GAARA1.jpg)
function GaaraProps.BossSandDais(cf: CFrame, radius: number, height: number): Model
	local parts: { Instance } = {}

	local stepLower = makePart("Part", Vector3.new(height * 0.55, radius * 2.15, radius * 2.15), cf * CFrame.new(0, height * 0.275, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisLower",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	})
	local stepUpper = makePart("Part", Vector3.new(height * 0.45, radius * 1.9, radius * 1.9), cf * CFrame.new(0, height * 0.775, 0) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "DaisUpper",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Sand,
		Color = Palette.SandGolden,
	})
	table.insert(parts, stepLower)
	table.insert(parts, stepUpper)

	-- Escalera frontal ancha orientada hacia la entrada de los jugadores (+Z local)
	for i = 1, 3 do
		local st = makePart("Part", Vector3.new(20, 0.9, 2.8), cf * CFrame.new(0, 0.45 + (i - 1) * 0.85, radius * 1.05 - (i - 1) * 2.4), {
			Name = "DaisStair_" .. tostring(i),
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneLight,
		})
		table.insert(parts, st)
	end

	return finalizeModel("BossSandDais", parts, cf)
end

-- Brasero de arenisca con llama cálida ámbar
function GaaraProps.SandBrazier(cf: CFrame): Model
	local parts: { Instance } = {}
	local mesh = GaaraProps.PropMesh("47_stone_brazier", cf, 7.2)
	if mesh then
		table.insert(parts, mesh)
	else
		table.insert(parts, makePart("Part", Vector3.new(4.2, 5.2, 4.2), cf * CFrame.new(0, 2.6, 0), {
			Name = "BrazierStand",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneDark,
		}))
	end

	local flame = makePart("Part", Vector3.new(2.0, 1.4, 2.0), cf * CFrame.new(0, 7.6, 0), {
		Name = "BrazierGlow",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = Palette.BrazierFlame,
		Transparency = 0.18,
	})
	markDecorative(flame, false)
	local light = Instance.new("PointLight")
	light.Color = Palette.BrazierFlame
	light.Brightness = 2.0
	light.Range = 28
	light.Parent = flame
	table.insert(parts, flame)

	return finalizeModel("SandBrazier", parts, cf)
end

-- Partículas suaves de arena dorada y polvo flotando con la brisa del desierto
function GaaraProps.DesertDustVolume(cf: CFrame, areaSize: Vector3, rate: number?): Model
	local holder = makePart("Part", areaSize, cf, {
		Name = "DustVolumeEmitter",
		Transparency = 1,
		CastShadow = false,
	})
	markDecorative(holder, false)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SandDustMotes"
	emitter.Color = ColorSequence.new(Palette.SandWaveCrest, Palette.DustColor)
	emitter.LightEmission = 0.25
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.58),
		NumberSequenceKeypoint.new(0.75, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 1.4),
		NumberSequenceKeypoint.new(1, 2.2),
	})
	emitter.Lifetime = NumberRange.new(4, 7)
	emitter.Rate = rate or 16
	emitter.Speed = NumberRange.new(2.0, 5.2)
	emitter.SpreadAngle = Vector2.new(35, 14)
	emitter.Acceleration = Vector3.new(1.2, 0.15, 0)
	emitter.Parent = holder

	return finalizeModel("DesertDustVolume", { holder }, cf)
end

-- Puerta corrediza de arenisca y bronce entre las cámaras 1–4 y la entrada al Estadio Chunin
function GaaraProps.ChamberSealGate(cf: CFrame, opts: SealGateOptions?): Model
	local openingW = (opts and opts.OpeningWidth) or 26
	local wallLen = (opts and opts.WallLength) or 106
	local style: GaaraLayout.GateStyle = (opts and opts.Style) or "Combat"
	local locked = if opts and opts.Locked ~= nil then opts.Locked else true
	local isBoss = (style == "BossGaara")
	local accent = if locked then Palette.SealSealed else (if isBoss then Palette.PortalGold else Palette.SealOpen)
	local labelText = (opts and opts.Label) or (if isBoss then "ESTADIO CHUNIN · GAARA / SHUKAKU" else "SIGUIENTE PATIO")
	local subLabelText = (opts and opts.SubLabel) or (if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza")

	local parts: { Instance } = {}
	local halfOpen = openingW * 0.5
	local pillarX = halfOpen + 3.2
	local doorH = if isBoss then 26 else 20

	for _, sx in ipairs({ -pillarX, pillarX }) do
		local plinth = makePart("Part", Vector3.new(6.8, 3.0, 6.8), cf * CFrame.new(sx, 1.5, 0), {
			Name = "GatePlinth",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneDark,
		})
		local col = makePart("Part", Vector3.new(5.0, doorH + 5.5, 5.0), cf * CFrame.new(sx, (doorH + 5.5) * 0.5, 0), {
			Name = "GatePillar",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneMid,
		})
		local lantern = makePart("Part", Vector3.new(2.2, 2.2, 2.2), cf * CFrame.new(sx, doorH + 6.8, 0), {
			Name = "SealLantern",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = accent,
		})
		markDecorative(lantern, false)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Brightness = 2.2
		light.Range = 26
		light.Parent = lantern

		table.insert(parts, plinth)
		table.insert(parts, col)
		table.insert(parts, lantern)
	end

	local lintel = makePart("Part", Vector3.new(openingW + 17, 3.6, 5.8), cf * CFrame.new(0, doorH + 2.8, 0), {
		Name = "GateLintel",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	})
	table.insert(parts, lintel)

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, doorH + 6.5, 0), {
		Name = "GateCrestOrb",
		Transparency = 1,
		Color = accent,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "GateSignGui"
	gui.Size = UDim2.new(0, 300, 0, 58)
	gui.MaxDistance = 140
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Palette.PortalWhiteGold
	titleLbl.TextStrokeTransparency = 0.25
	titleLbl.Text = labelText
	titleLbl.Parent = gui

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "Status"
	statusLbl.Position = UDim2.fromScale(0, 0.56)
	statusLbl.Size = UDim2.new(1, 0, 0.44, 0)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextScaled = true
	statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalGold
	statusLbl.TextStrokeTransparency = 0.25
	statusLbl.Text = subLabelText
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local leafW = halfOpen - 0.1
	for _, side in ipairs({ -1, 1 }) do
		local closedCf = cf * CFrame.new(side * (leafW * 0.5), doorH * 0.5, 0)
		local openCf = cf * CFrame.new(side * (halfOpen + leafW * 0.55), doorH * 0.5, 0)
		local panel = makePart("Part", Vector3.new(leafW, doorH, 2.0), if locked then closedCf else openCf, {
			Name = "LeafPanel",
			Material = Enum.Material.Sandstone,
			Color = if isBoss then Palette.BronzeDark else Palette.SandstoneDark,
			CanCollide = locked,
		})
		local bar = makePart("Part", Vector3.new(leafW - 1.2, 1.3, 2.4), if locked then closedCf else openCf, {
			Name = "LeafBronzeBar",
			Material = Enum.Material.Metal,
			Color = Palette.BronzeDark,
		})
		markDecorative(bar, false)
		local leafModel = finalizeModel(if side == -1 then "LeftDoorLeaf" else "RightDoorLeaf", { panel, bar }, if locked then closedCf else openCf)
		leafModel:SetAttribute("ClosedCFrame", closedCf)
		leafModel:SetAttribute("OpenCFrame", openCf)
		table.insert(parts, leafModel)
	end

	local barrier = makePart("Part", Vector3.new(openingW, doorH, 0.8), cf * CFrame.new(0, doorH * 0.5, 0), {
		Name = "SealBarrier",
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = if locked then 0.45 else 1,
		CanCollide = locked,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, barrier)

	local sideSpan = math.max(8, (wallLen - (openingW + 6)) * 0.5)
	for _, side in ipairs({ -1, 1 }) do
		local wx = side * (halfOpen + 5.6 + sideSpan * 0.5)
		local wing = makePart("Part", Vector3.new(sideSpan, 5.2, 3.6), cf * CFrame.new(wx, 2.6, 0), {
			Name = if side == -1 then "GateWingLeft" else "GateWingRight",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneMid,
		})
		table.insert(parts, wing)
	end

	local model = finalizeModel("ExitSealGate", parts, cf)
	model:SetAttribute("Locked", locked)
	model:SetAttribute("GateStyle", style)
	return model
end

-- Portal 3D de Hunyuan (01_rift_portal_arch) sobre escalones de arenisca DETRÁS de Gaara/Shukaku (GAARA3.jpg).
-- Permanece sellado/apagado mientras Gaara/Shukaku vive y se activa con vórtice ámbar-índigo al derrotarlo.
function GaaraProps.NextArcExitPortal(cf: CFrame, opts: PortalOptions?): Model
	local active = (opts ~= nil and opts.Active == true)
	local archH = (opts and opts.ArchHeight) or 36
	local targetLabel = (opts and opts.TargetLabel) or "SIGUIENTE ARCO"
	local subLabel = (opts and opts.SubLabel) or (if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Gaara y Shukaku")

	local parts: { Instance } = {}

	-- Escalones limpios de arenisca (sin 03_next_round_portal_pedestal para evitar duplicar un arco pequeño)
	table.insert(parts, makePart("Part", Vector3.new(44, 1.6, 17), cf * CFrame.new(0, 0.8, 0), {
		Name = "PortalStepBaseLower",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneDark,
	}))
	table.insert(parts, makePart("Part", Vector3.new(36, 1.4, 13), cf * CFrame.new(0, 2.1, 0), {
		Name = "PortalStepBaseUpper",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	}))

	-- Arco principal 3D hecho con Hunyuan (01_rift_portal_arch) con compensación de escala medida
	local archMesh = GaaraProps.PropMesh("01_rift_portal_arch", cf * CFrame.new(0, 1.6, 0), archH, 42, false)
	if archMesh then
		archMesh.Name = "HunyuanPortalArch"
		table.insert(parts, archMesh)
	end

	-- Contrafuertes laterales escalonados de arenisca tallada (GAARA3.jpg)
	for _, side in ipairs({ -1, 1 }) do
		table.insert(parts, makePart("Part", Vector3.new(8.4, archH * 0.86, 8.8), cf * CFrame.new(side * 20, archH * 0.43 + 1.4, 0), {
			Name = if side == -1 then "DesertButtressL" else "DesertButtressR",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneMid,
		}))
		table.insert(parts, makePart("Part", Vector3.new(6.8, archH * 0.42, 7.6), cf * CFrame.new(side * 26.2, archH * 0.21 + 1.2, 0), {
			Name = if side == -1 then "DesertStepButtressL" else "DesertStepButtressR",
			Material = Enum.Material.Sandstone,
			Color = Palette.SandstoneDark,
		}))
	end

	-- Cornisa monumental superior coronando el arco (GAARA3.jpg)
	local cornice = makePart("Part", Vector3.new(50, 4.6, 10.6), cf * CFrame.new(0, archH + 1.8, 0), {
		Name = "PortalDesertCornice",
		Material = Enum.Material.Sandstone,
		Color = Palette.SandstoneLight,
	})
	markDecorative(cornice, true)
	table.insert(parts, cornice)

	-- Núcleo de energía índigo profundo con anillo dorado brillante (GAARA3.jpg)
	local coreCenter = cf * CFrame.new(0, archH * 0.43 + 1.4, 0)
	local portalCore = makePart("Part", Vector3.new(1.6, 20.5, 20.5), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalCore",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = if active then Palette.PortalIndigo else Palette.PortalDormant,
		Transparency = if active then 0.20 else 0.86,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "PortalLight"
	coreLight.Color = Palette.PortalGold
	coreLight.Brightness = if active then 5.2 else 0
	coreLight.Range = 58
	coreLight.Enabled = active
	coreLight.Parent = portalCore

	local vortexParticles = Instance.new("ParticleEmitter")
	vortexParticles.Name = "PortalVortexParticles"
	vortexParticles.Color = ColorSequence.new(Palette.PortalWhiteGold, Palette.PortalAmber)
	vortexParticles.LightEmission = 0.9
	vortexParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 1.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	vortexParticles.Lifetime = NumberRange.new(0.8, 1.6)
	vortexParticles.Rate = if active then 52 else 0
	vortexParticles.Speed = NumberRange.new(4, 10)
	vortexParticles.SpreadAngle = Vector2.new(180, 180)
	vortexParticles.Parent = portalCore

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GaaraExitPrompt"
	prompt.ActionText = "Cruzar Portal"
	prompt.ObjectText = targetLabel
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 20
	prompt.Enabled = active
	prompt.Parent = portalCore
	table.insert(parts, portalCore)

	local energyRing = makePart("Part", Vector3.new(2.2, 23.4, 23.4), coreCenter * CFrame.Angles(0, math.rad(90), 0), {
		Name = "PortalEnergyRing",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Palette.PortalGold,
		Transparency = if active then 0.45 else 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	table.insert(parts, energyRing)

	local trigger = makePart("Part", Vector3.new(22, 22, 6), coreCenter, {
		Name = "GaaraExitTrigger",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = active,
		CastShadow = false,
	})
	table.insert(parts, trigger)

	local signAnchor = makePart("Part", Vector3.new(1, 1, 1), cf * CFrame.new(0, archH + 9.2, 0), {
		Name = "PortalSignAnchor",
		Transparency = 1,
	})
	markDecorative(signAnchor, false)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PortalSignGui"
	gui.Size = UDim2.new(0, 320, 0, 64)
	gui.MaxDistance = 220
	gui.AlwaysOnTop = false
	gui.Parent = signAnchor

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Size = UDim2.new(1, 0, 0.56, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = if active then Palette.PortalWhiteGold else Color3.fromRGB(218, 206, 186)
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
	statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
	statusLbl.TextStrokeTransparency = 0.2
	statusLbl.Text = subLabel
	statusLbl.Parent = gui
	table.insert(parts, signAnchor)

	local portalModel = finalizeModel("NextArcExitPortal", parts, cf)
	portalModel:SetAttribute("Active", active)
	portalModel:SetAttribute("TargetStage", "NextArc")
	portalModel:SetAttribute("PortalMeshName", "01_rift_portal_arch")
	return portalModel
end

return GaaraProps
