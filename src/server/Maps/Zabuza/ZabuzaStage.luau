--!strict
-- Orquestador dinámico y NO LINEAL del escenario de Zabuza (Gran Puente de la Tierra de las Olas).
--
-- Flujo:
--   * 7 antesalas (pasos 1..7) + Cámara 8 (Altar de la Niebla — Minijefe Zabuza).
--   * En lugar de construir un único corredor lineal, genera el mar/costa una sola vez
--     y carga dinámicamente el escenario elegido (6 de combate + 4 cámaras de evento vacías
--     + 1 arena final de jefe) sobre el Origin usando LoadChamber().
--   * En cada antesala despliega aleatoriamente 1, 2 o 3 puertas con carteles que indican
--     qué habilidad específica sube +1 nivel al cruzarla y el escenario destino.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local NonLinearMapCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaProps = require(script.Parent:WaitForChild("ZabuzaProps"))
local ZabuzaHazards = require(script.Parent:WaitForChild("ZabuzaHazards"))
local ZabuzaSharedEnv = require(script.Parent:WaitForChild("ZabuzaSharedEnv"))
local ZabuzaObjects = require(script.Parent:WaitForChild("ZabuzaObjects"))
local ZabuzaBiomeProps = require(script.Parent:WaitForChild("ZabuzaBiomeProps"))

local Palette = ZabuzaLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
	InitialTemplateId: string?,
}

export type CandidateSlot = {
	Slot: Types.UpgradableSlot,
	Label: string,
	SubLabel: string?,
	IsMaxed: boolean?,
}

export type DoorTriggerHandle = {
	DoorIndex: number,
	Offer: ZabuzaLayout.DoorOffer,
	Trigger: BasePart,
	Prompt: ProximityPrompt?,
}

local ZabuzaStage = {}

ZabuzaStage.ROUND_ZONES = ZabuzaLayout.RoundZones
ZabuzaStage.TOTAL_ANTECHAMBERS = ZabuzaLayout.TOTAL_ANTECHAMBERS
ZabuzaStage.TOTAL_CHAMBERS = ZabuzaLayout.TOTAL_CHAMBERS

local gateAnimTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local stageDoorOffers: { [Model]: { ZabuzaLayout.DoorOffer } } = setmetatable({}, { __mode = "k" }) :: any
local bossSequenceTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local bossWatchConns: { [Model]: { RBXScriptConnection } } = setmetatable({}, { __mode = "k" }) :: any
local bossWatchedModels: { [Model]: { [Model]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

local function clearBossWatchers(stage: Model)
	bossSequenceTokens[stage] = (bossSequenceTokens[stage] or 0) + 1
	local conns = bossWatchConns[stage]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		bossWatchConns[stage] = nil
	end
	bossWatchedModels[stage] = nil
end

local SWAMP_TREE_PALETTE: NonLinearMapCore.ForestTreePalette = {
	Trunk = Color3.fromRGB(72, 62, 48),
	TrunkDark = Color3.fromRGB(52, 46, 36),
	CanopyDark = Color3.fromRGB(48, 66, 46),
	CanopyMid = Color3.fromRGB(62, 84, 56),
	CanopyLight = Color3.fromRGB(78, 102, 68),
}

local function makePart(size: Vector3, cframe: CFrame, props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for key, value in pairs(props) do
			(part :: any)[key] = value
		end
	end
	return part
end

local function makeBoundWall(centerWorld: Vector3, size: Vector3, yawDeg: number?, name: string): Part
	local cf = CFrame.new(centerWorld)
	if yawDeg and yawDeg ~= 0 then
		cf = cf * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return makePart(size, cf, {
		Name = name,
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), ZabuzaLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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

local function fillTerrainBlock(origin: Vector3, xMin: number, xMax: number, yMin: number, yMax: number, fMin: number, fMax: number, mat: Enum.Material)
	local cx = (xMin + xMax) * 0.5
	local cy = (yMin + yMax) * 0.5
	local cf = (fMin + fMax) * 0.5
	local size = Vector3.new(math.abs(xMax - xMin), math.abs(yMax - yMin), math.abs(fMax - fMin))
	workspace.Terrain:FillBlock(CFrame.new(ZabuzaLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

-- Delega la limpieza de Terrain por cámara al módulo compartido ZabuzaSharedEnv
local function clearChamberTerrain(stage: Model, orig: Vector3)
	ZabuzaSharedEnv.ClearChamberTerrain(stage, orig)
end

-- Genera bancos suaves de barro, roca y musgo solo para las salas que usan Terrain.
-- Sala 1 (Combat_MuelleBastion) ahora usa paredes grandes de bloques y agua solo bajo el muelle.
local function buildChamberSwampTerrain(stage: Model, orig: Vector3, z: ZabuzaLayout.ZoneDef)
	-- Extensiones de agua con límites múltiplos de 4 studs y limpieza exacta a Air al salir.
	local preset = z.VisualPreset
	if preset == "Combat_AndamiosAlameda" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -72, 72, 136, 180, 12, true)
	elseif preset == "Combat_PatioCarga" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -108, -88, -28, 136, 12, true)
		ZabuzaSharedEnv.FillChamberWater(stage, orig, 88, 108, -28, 136, 12, true)
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -108, 108, 136, 156, 12, true)
	elseif preset == "Combat_RotondaPilares" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -88, 88, 136, 168, 12, true)
	elseif preset == "Combat_RuinaQuebrada" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -88, 88, 136, 160, 12, true)
	elseif preset == "Combat_EsclusaTorii" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -88, 88, 136, 172, 12, true)
	elseif preset == "Boss_ZabuzaAltar" then
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -124, -88, -28, 136, 12, true)
		ZabuzaSharedEnv.FillChamberWater(stage, orig, 88, 124, -28, 136, 12, true)
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -124, 124, 136, 204, 12, true)
		ZabuzaSharedEnv.FillChamberWater(stage, orig, -88, 88, -56, -28, 12, true)
	end
end

-- Limpia el modelo ZabuzaStage previo, efectos de iluminación y Terrain por bloques
function ZabuzaStage.Clear(origin: Vector3?)
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("ZabuzaStage")
	if existing then
		if existing:IsA("Model") then
			ZabuzaHazards.StopAll(existing)
			clearChamberTerrain(existing, orig)
		end
		existing:Destroy()
	end

	for _, effectName in ipairs({ "ZabuzaColorCorrection", "ZabuzaBloom", "ZabuzaSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("ZabuzaClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = ZabuzaLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

-- Aplica iluminación de atardecer nublado (ClockTime 17.6) con niebla gris azulada
function ZabuzaStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 17.6
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 1.65
	Lighting.Ambient = Color3.fromRGB(78, 88, 102)
	Lighting.OutdoorAmbient = Color3.fromRGB(116, 122, 134)
	Lighting.ExposureCompensation = 0.04
	Lighting.EnvironmentDiffuseScale = 0.78
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.ShadowSoftness = 0.28

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	-- IMPORTANTE: Atmosphere.Density la controla exclusivamente el cliente (ZabuzaAtmosphereController).
	atmosphere.Offset = 0.08
	atmosphere.Color = Color3.fromRGB(134, 152, 170)
	atmosphere.Decay = Color3.fromRGB(108, 102, 114)
	atmosphere.Glare = 0.22
	atmosphere.Haze = 2.1

	local cc = Lighting:FindFirstChild("ZabuzaColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ZabuzaColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = -0.06
	cc.Contrast = 0.14
	cc.TintColor = Color3.fromRGB(238, 240, 248)

	local bloom = Lighting:FindFirstChild("ZabuzaBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "ZabuzaBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.24
	bloom.Size = 22
	bloom.Threshold = 1.25

	local sunRays = Lighting:FindFirstChild("ZabuzaSunRays") :: SunRaysEffect?
	if not sunRays then
		sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "ZabuzaSunRays"
		sunRays.Parent = Lighting
	end
	sunRays.Intensity = 0.08
	sunRays.Spread = 0.7

	local clouds = workspace.Terrain:FindFirstChild("ZabuzaClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "ZabuzaClouds"
	end
	clouds.Cover = 0.78
	clouds.Density = 0.52
	clouds.Color = Color3.fromRGB(178, 184, 198)
	clouds.Parent = workspace.Terrain
end

-- Aplica el perfil de iluminación según la plantilla cargada (o un nombre de preset directo)
function ZabuzaStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = ZabuzaLayout.Templates[templateIdOrPreset]
	local presetKey = if z then z.LightingPreset else templateIdOrPreset
	local profile = ZabuzaLayout.LightingPresets[presetKey] or ZabuzaLayout.LightingPresets.BridgeOvercast
	if not profile then
		return
	end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient
	Lighting.OutdoorAmbient = profile.OutdoorAmbient

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		-- Atmosphere.Density NO se escribe en el servidor para no sobrescribir el cliente.
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end

	local clouds = workspace.Terrain:FindFirstChild("ZabuzaClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye el agua oscura SOLO bajo el muelle y su canal estrecho hasta las paredes
function ZabuzaStage.BuildTerrain(origin: Vector3?)
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	local waterY = ZabuzaLayout.WATER_Y

	terrain.WaterColor = Palette.SwampWater
	terrain.WaterReflectance = 0.30
	terrain.WaterTransparency = 0.34
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 5

	terrain:SetMaterialColor(Enum.Material.Mud, Palette.SwampMud)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.SwampRock)
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Palette.SwampMoss)
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.SwampMoss)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.SwampWoodDark)

	fillTerrainBlock(orig, -88, 88, waterY - 12, waterY, -28, 136, Enum.Material.Water)
	task.wait()
end

-- Determina si un ángulo perimetral de una sala circular cae dentro de una bahía de puerta
local function isNearDoorBay(z: ZabuzaLayout.ZoneDef, lx: number, lf: number): boolean
	for _, bay in ipairs(z.DoorBays) do
		local dx = lx - bay.X
		local df = lf - bay.F
		if math.sqrt(dx * dx + df * df) < (bay.Width * 0.5 + 2.8) then
			return true
		end
	end
	return false
end

-- Muros invisibles de perímetro (las bahías de puerta las cierra/abre SetupBranchDoors)
local function buildZoneBounds(orig: Vector3, z: ZabuzaLayout.ZoneDef, boundsFolder: Folder)
	local deckY = ZabuzaLayout.DECK_Y
	local wallH = 56
	local wallY = deckY + 26
	local thick = 4

	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius + thick * 0.5
		local segs = 24
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 1.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not isNearDoorBay(z, lx, lf) then
				local worldPos = ZabuzaLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end
		return
	end

	-- Perímetro rectangular: divide muros de Izquierda (-X), Frente (+F) y Derecha (+X) alrededor de cada DoorBay
	local fullW = (z.MaxX - z.MinX) + thick * 2
	makeBoundWall(ZabuzaLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder

	local function getBaySide(bay: ZabuzaLayout.DoorBayDef): string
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

	local leftBays: { ZabuzaLayout.DoorBayDef } = {}
	local frontBays: { ZabuzaLayout.DoorBayDef } = {}
	local rightBays: { ZabuzaLayout.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local side = getBaySide(bay)
		if side == "Left" then
			table.insert(leftBays, bay)
		elseif side == "Right" then
			table.insert(rightBays, bay)
		else
			table.insert(frontBays, bay)
		end
	end

	local function buildSideWallAlongF(xWorld: number, bays: { ZabuzaLayout.DoorBayDef }, prefix: string)
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b)
			return a.F < b.F
		end)
		local cursorF = z.MinF - thick
		for i, bay in ipairs(sorted) do
			local bayStart = bay.F - bay.Width * 0.5
			local gapLen = bayStart - cursorF
			if gapLen > 0.5 then
				local midF = cursorF + gapLen * 0.5
				makeBoundWall(ZabuzaLayout.ToWorld(orig, xWorld, wallY, midF), Vector3.new(thick, wallH, gapLen), 0, prefix .. "_" .. tostring(i)).Parent = boundsFolder
			end
			cursorF = bay.F + bay.Width * 0.5
		end
		local endLen = (z.MaxF + thick) - cursorF
		if endLen > 0.5 then
			local midF = cursorF + endLen * 0.5
			makeBoundWall(ZabuzaLayout.ToWorld(orig, xWorld, wallY, midF), Vector3.new(thick, wallH, endLen), 0, prefix .. "_End").Parent = boundsFolder
		end
	end

	buildSideWallAlongF(z.MinX - thick * 0.5, leftBays, "LeftBound")
	buildSideWallAlongF(z.MaxX + thick * 0.5, rightBays, "RightBound")

	if #frontBays == 0 then
		makeBoundWall(ZabuzaLayout.ToWorld(orig, 0, wallY, z.MaxF + thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "FrontBoundFull").Parent = boundsFolder
		return
	end

	local sortedFront = table.clone(frontBays)
	table.sort(sortedFront, function(a, b)
		return a.X < b.X
	end)

	local cursorX = z.MinX - thick
	for i, bay in ipairs(sortedFront) do
		local bayLeft = bay.X - bay.Width * 0.5
		local gapW = bayLeft - cursorX
		if gapW > 0.5 then
			local gapCenter = cursorX + gapW * 0.5
			makeBoundWall(ZabuzaLayout.ToWorld(orig, gapCenter, wallY, z.MaxF + thick * 0.5), Vector3.new(gapW, wallH, thick), 0, "FrontGap_" .. tostring(i)).Parent = boundsFolder
		end
		cursorX = bay.X + bay.Width * 0.5
	end
	local rightGap = (z.MaxX + thick) - cursorX
	if rightGap > 0.5 then
		local gapCenter = cursorX + rightGap * 0.5
		makeBoundWall(ZabuzaLayout.ToWorld(orig, gapCenter, wallY, z.MaxF + thick * 0.5), Vector3.new(rightGap, wallH, thick), 0, "FrontGap_End").Parent = boundsFolder
	end
end

-- Marcadores de spawn de jugadores, enemigos, evento vacío o minijefe Zabuza
local function buildZoneMarkers(orig: Vector3, z: ZabuzaLayout.ZoneDef, markersFolder: Folder)
	local deckY = ZabuzaLayout.DECK_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, deckY, z.CenterF, z.Id, nil).Parent = markersFolder

	for i, offX in ipairs({ -6, -2, 2, 6 }) do
		makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, deckY, z.EntryF, z.Id, "ZabuzaPlayerSpawn").Parent = markersFolder
	end

	if z.Category == "Event" then
		return
	end

	for i, pt in ipairs(z.EnemySpawns) do
		makeMarker(orig, "EnemySpawn_" .. tostring(i), pt.X, deckY, pt.F, z.Id, "ZabuzaEnemySpawn").Parent = markersFolder
	end

	if z.Category == "Boss" then
		local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, deckY + ZabuzaLayout.BOSS_DAIS_HEIGHT, b.F, z.Id, "ZabuzaBossSpawn").Parent = markersFolder
	end
end

-- Relleno decorativo de barandillas en Izquierda (-X), Frente (+F) y Derecha (+X) dejando huecos para las puertas
local function addRectWallRailings(
	orig: Vector3,
	z: ZabuzaLayout.ZoneDef,
	structuresFolder: Folder,
	damageLeft: boolean,
	damageRight: boolean,
	useWoodenRope: boolean?
)
	local deckY = ZabuzaLayout.DECK_Y
	local leftBays: { ZabuzaLayout.DoorBayDef } = {}
	local frontBays: { ZabuzaLayout.DoorBayDef } = {}
	local rightBays: { ZabuzaLayout.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local side = bay.Side or (if math.abs(bay.YawDeg - 90) < 10 then "Left" elseif math.abs(bay.YawDeg + 90) < 10 then "Right" else "Front")
		if side == "Left" then
			table.insert(leftBays, bay)
		elseif side == "Right" then
			table.insert(rightBays, bay)
		else
			table.insert(frontBays, bay)
		end
	end

	local function makeRail(cf: CFrame, len: number, damaged: boolean): Model
		if useWoodenRope then
			return ZabuzaProps.WoodenRopeRailing(cf, len, damaged)
		end
		return ZabuzaProps.StoneBalusterRailing(cf, len, damaged)
	end

	local function buildSideRailings(xPos: number, bays: { ZabuzaLayout.DoorBayDef }, damaged: boolean)
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b)
			return a.F < b.F
		end)
		local cursorF = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local bayStart = bay.F - bay.Width * 0.5 - 1.2
			local gapLen = bayStart - cursorF
			if gapLen > 3 then
				makeRail(ZabuzaLayout.ToCFrame(orig, xPos, deckY, cursorF + gapLen * 0.5, 0), gapLen, damaged).Parent = structuresFolder
			end
			cursorF = bay.F + bay.Width * 0.5 + 1.2
		end
		local endLen = (z.MaxF - 1) - cursorF
		if endLen > 3 then
			makeRail(ZabuzaLayout.ToCFrame(orig, xPos, deckY, cursorF + endLen * 0.5, 0), endLen, damaged).Parent = structuresFolder
		end
	end

	buildSideRailings(z.MinX - 0.6, leftBays, damageLeft)
	buildSideRailings(z.MaxX + 0.6, rightBays, damageRight)

	local sortedFront = table.clone(frontBays)
	table.sort(sortedFront, function(a, b)
		return a.X < b.X
	end)
	local cursorX = z.MinX
	for _, bay in ipairs(sortedFront) do
		local bayLeft = bay.X - bay.Width * 0.5 - 1.2
		local gapW = bayLeft - cursorX
		if gapW > 3 then
			makeRail(ZabuzaLayout.ToCFrame(orig, cursorX + gapW * 0.5, deckY, z.MaxF + 0.6, 90), gapW, false).Parent = structuresFolder
		end
		cursorX = bay.X + bay.Width * 0.5 + 1.2
	end
	local rightGap = z.MaxX - cursorX
	if rightGap > 3 then
		makeRail(ZabuzaLayout.ToCFrame(orig, cursorX + rightGap * 0.5, deckY, z.MaxF + 0.6, 90), rightGap, false).Parent = structuresFolder
	end
end

-- Construye la arquitectura base y los elementos distintivos de cada una de las 11 plantillas
local function populateZoneGeometry(
	orig: Vector3,
	z: ZabuzaLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local deckY = ZabuzaLayout.DECK_Y
	local dropToWater = deckY - ZabuzaLayout.WATER_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	-- 1. Cubierta principal (circular o rectangular) + cimientos sumergidos + barandillas
	if z.Shape == "Circle" and z.Radius then
		local skipArcs: { { X: number, F: number, RadiusMargin: number } } = {}
		for _, bay in ipairs(z.DoorBays) do
			table.insert(skipArcs, {
				X = bay.X,
				F = bay.F - z.CenterF,
				RadiusMargin = bay.Width * 0.5 + 4,
			})
		end
		local circleTheme: ZabuzaProps.CircularDeckTheme? = nil
		if preset == "Combat_RotondaPilares" then
			circleTheme = {
				DeckMaterial = Enum.Material.Slate,
				DeckColor = Palette.DeadwoodDeck,
				OuterRingColor = Palette.DeadwoodRing,
				InnerRingColor = Color3.fromRGB(94, 108, 120),
				UseWoodenRope = true,
			}
		elseif preset == "Event_RefugioAliado" then
			circleTheme = {
				DeckMaterial = Enum.Material.WoodPlanks,
				DeckColor = Palette.CabinWoodDeck,
				OuterRingColor = Palette.VillagePlankDark,
				InnerRingColor = Palette.VillagePlankMid,
				UseWoodenRope = true,
			}
		elseif preset == "Boss_ZabuzaAltar" then
			circleTheme = {
				DeckMaterial = Enum.Material.Slate,
				DeckColor = Palette.BossWetStone,
				OuterRingColor = Palette.BossWetStoneDark,
				InnerRingColor = Palette.BossWetStoneInner,
				SkipRailings = true,
			}
		end
		ZabuzaProps.CircularBridgeDeck(
			ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0),
			z.Radius,
			dropToWater,
			(z.EntryWidth or 22) * 0.5,
			skipArcs,
			true,
			circleTheme
		).Parent = structuresFolder
	else
		local isSwampDock = (preset ~= "Boss_ZabuzaAltar")
		local plankOverride: { Color3 }? = nil
		local matOverride: Enum.Material? = nil
		if preset == "Combat_AndamiosAlameda" then
			plankOverride = { Palette.BambooPlankLight, Palette.BambooPlankMid, Palette.BambooPlankDark }
		elseif preset == "Combat_PatioCarga" then
			plankOverride = { Palette.VillagePlankLight, Palette.VillagePlankMid, Palette.VillagePlankDark }
		elseif preset == "Combat_RuinaQuebrada" then
			plankOverride = { Palette.RuinSlabLight, Palette.RuinSlabMid, Palette.RuinSlabDark }
			matOverride = Enum.Material.Cobblestone
		elseif preset == "Combat_EsclusaTorii" then
			plankOverride = { Palette.SluiceSlabLight, Palette.SluiceSlabMid, Palette.SluiceSlabDark }
			matOverride = Enum.Material.Slate
		elseif preset == "Event_SantuarioNiebla" then
			plankOverride = { Palette.ShrineStoneLight, Palette.ShrineStoneMid, Palette.ShrineStoneDark }
			matOverride = Enum.Material.Cobblestone
		elseif preset == "Event_Mercader" then
			plankOverride = { Palette.MerchantWoodLight, Palette.MerchantWoodMid, Palette.MerchantWoodDark }
		elseif preset == "Event_AlmacenReliquias" then
			plankOverride = { Palette.VaultStoneLight, Palette.VaultStoneMid, Palette.VaultStoneDark }
			matOverride = Enum.Material.Slate
		end
		ZabuzaProps.BridgeDeckWithHoles(
			ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0),
			width + 4,
			length + 2,
			ZabuzaHazards.GetLocalDeckHoles(z),
			true,
			isSwampDock,
			if isSwampDock then z.DoorBays else nil,
			plankOverride,
			matOverride
		).Parent = structuresFolder
		ZabuzaProps.BridgeArchPier(ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0), width + 4, dropToWater).Parent = structuresFolder

		local damagedSides = (preset == "Combat_MuelleBastion" or preset == "Combat_RuinaQuebrada")
		if isSwampDock then
			ZabuzaProps.WoodenRopeRailing(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MinF - 0.6, 90), width - 2, false).Parent = structuresFolder
		else
			ZabuzaProps.StoneBalusterRailing(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MinF - 0.6, 90), width - 2, false).Parent = structuresFolder
		end
		addRectWallRailings(orig, z, structuresFolder, damagedSides, preset == "Combat_RuinaQuebrada", isSwampDock)
	end

	-- SpawnLocation opcional solo para previews aislados en Studio
	if createSpawnLocation then
		local spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "ZabuzaSpawn"
		spawnLoc.Anchored = true
		spawnLoc.Neutral = true
		spawnLoc.Size = Vector3.new(10, 1, 10)
		spawnLoc.CFrame = ZabuzaLayout.ToCFrame(orig, 0, deckY + 0.5, z.EntryF, 0)
		spawnLoc.Material = Enum.Material.Slate
		spawnLoc.Color = Palette.StoneSlabDark
		spawnLoc.Parent = structuresFolder
	end

	-- 2. Identidad arquitectónica, escala y props de cada escenario
	if preset == "Combat_MuelleBastion" then
		-- Sala 1 (Fase 1): PAREDES de bloques grandes (almacenes viejos y roca musgosa),
		-- PISO de tablones WoodPlanks en 3 tonos grisáceos con charcos, musgo, sogas y bordes irregulares.
		-- Centro despejado para combate y avisos de grúa.
		local waterY = ZabuzaLayout.WATER_Y

		-- ── PAREDES GRANDES vía módulo compartido ZabuzaSharedEnv (altas 32–35 al fondo, bajas 8–10 en entrada) ──
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			Segments = {
				-- Fondo / Norte (innerFace F=120 -> centerF=129, hueco limpio puerta 2 en X ∈ [-20, 20], brecha barco en [-46, -20])
				-- 2 ventanas encendidas en el almacén de fondo-derecha + 1 en izquierda-norte = 3 en total
				{ X = 47, F = 129, YawDeg = 0, Width = 54, Height = 35, Depth = 18, Kind = "Warehouse", IsRuined = false, LitWindows = 2 },
				{ X = -60, F = 129, YawDeg = 0, Width = 32, Height = 32, Depth = 18, Kind = "Warehouse", IsRuined = true, LitWindows = 0 },
				-- Izquierda / Oeste (innerFace X=-75 -> centerX=-84, hueco limpio puerta 1 en F ∈ [44, 72])
				{ X = -84, F = 96, YawDeg = 90, Width = 48, Height = 33, Depth = 18, Kind = "Warehouse", IsRuined = true, LitWindows = 1 },
				{ X = -84, F = 29, YawDeg = 90, Width = 30, Height = 22, Depth = 18, Kind = "Cliff", Seed = 2 },
				{ X = -84, F = 1, YawDeg = 90, Width = 30, Height = 12, Depth = 18, Kind = "Warehouse", IsRuined = true },
				-- Derecha / Este (lado cámara, innerFace X=+75 -> centerX=+84, hueco limpio puerta 3 en F ∈ [42, 70])
				{ X = 84, F = 108, YawDeg = -90, Width = 24, Height = 31, Depth = 18, Kind = "Warehouse", IsRuined = false },
				{ X = 84, F = 85, YawDeg = -90, Width = 26, Height = 20, Depth = 18, Kind = "Cliff", Seed = 3 },
				{ X = 84, F = 28, YawDeg = -90, Width = 28, Height = 12, Depth = 18, Kind = "Cliff", Seed = 4 },
				{ X = 84, F = 0, YawDeg = -90, Width = 28, Height = 10, Depth = 18, Kind = "Warehouse", IsRuined = true },
				-- Entrada / Sur (frente a cámara, innerFace F=-16 -> centerF=-25; bajas 8.5–10 studs)
				{ X = -46, F = -25, YawDeg = 180, Width = 46, Height = 10, Depth = 18, Kind = "Cliff", Seed = 5 },
				{ X = 0, F = -25, YawDeg = 180, Width = 44, Height = 8.5, Depth = 18, Kind = "Warehouse", IsRuined = true },
				{ X = 46, F = -25, YawDeg = 180, Width = 46, Height = 9.5, Depth = 18, Kind = "Cliff", Seed = 6 },
				-- Esquinas
				{ X = -84, F = 129, YawDeg = 0, Width = 20, Height = 35, Depth = 20, Kind = "Cliff", Seed = 7 },
				{ X = 84, F = 129, YawDeg = 0, Width = 20, Height = 35, Depth = 20, Kind = "Cliff", Seed = 8 },
				{ X = -84, F = -25, YawDeg = 0, Width = 20, Height = 10, Depth = 20, Kind = "Cliff", Seed = 9 },
				{ X = 84, F = -25, YawDeg = 0, Width = 20, Height = 9, Depth = 20, Kind = "Cliff", Seed = 10 },
			},
		})

		-- ── PISO: charcos oscuros cerca de bordes, tablas astilladas, manchas, musgo y sogas (sin relieve que atore) ──
		for _, pd in ipairs({
			{ -46, 28, 11, 7.5, 18 },
			{ 47, 26, 10, 6.8, -24 },
			{ -48, 84, 12, 8.2, 32 },
			{ 46, 84, 10.5, 7.0, -14 },
			{ -30, 97, 9.5, 6.2, 12 },
			{ 28, 12, 9.0, 6.0, -28 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end

		for _, sp in ipairs({
			{ -38, 16, 0.95, 22 },
			{ 36, 18, 0.85, -35 },
			{ -34, 82, 1.0, 14 },
			{ 38, 78, 0.9, -18 },
			{ -14, 92, 0.8, 48 },
			{ 18, 94, 0.85, -52 },
		}) do
			ZabuzaProps.SwampSplinteredPlanks(ZabuzaLayout.ToCFrame(orig, sp[1], deckY, sp[2], sp[4]), sp[3]).Parent = propsFolder
		end

		for _, st in ipairs({
			{ -50, 18, 8, 6, "Damp" },
			{ 50, 22, 7, 6, "Tar" },
			{ -42, 76, 9, 7, "Algae" },
			{ 42, 92, 8, 6, "Damp" },
			{ -22, 88, 7, 5, "Algae" },
			{ 24, 28, 6, 5, "Tar" },
		}) do
			ZabuzaProps.SwampDeckStain(ZabuzaLayout.ToCFrame(orig, st[1], deckY, st[2], 0), st[3], st[4], st[5] :: any).Parent = propsFolder
		end

		for _, mp in ipairs({
			{ -52, 12, 8.5, 6.5 },
			{ 52, 12, 7.5, 6.5 },
			{ -53, 88, 7.5, 8.0 },
			{ 52, 86, 8.0, 6.5 },
			{ -50, 34, 5.2, 4.4 },
			{ 50, 40, 4.8, 4.6 },
			{ -18, 98, 6.5, 4.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end

		for _, rp in ipairs({
			{ -44, 10, 1.0, 4.8, 25 },
			{ 40, 14, 0.9, 4.2, -35 },
			{ -46, 82, 1.05, 5.0, 110 },
			{ 42, 82, 0.95, 4.6, -120 },
			{ -22, 96, 0.85, 3.8, 65 },
		}) do
			ZabuzaProps.SwampRopeCoil(ZabuzaLayout.ToCFrame(orig, rp[1], deckY, rp[2], rp[5]), rp[3], rp[4]).Parent = propsFolder
		end

		-- ── PUNTO FOCAL: Barco enorme encallado rompiendo la pared del fondo (sin invadir puerta 2 ni centro) ──
		ZabuzaProps.StrandedWreckedShip(ZabuzaLayout.ToCFrame(orig, -42, deckY + 1.5, 124, -28), 1.05).Parent = propsFolder

		-- ── DETALLES AGRUPADOS (esquinas asimétricas; centro despejado para combate y avisos de grúa) ──
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, -46, deckY, 16, 18), 1).Parent = propsFolder
		ZabuzaProps.BrokenSwampBoat(ZabuzaLayout.ToCFrame(orig, -50, deckY, 24, 34), 0.78, false, true).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 46, deckY, 16, -24), 2).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 47, deckY, 94, -140), 3).Parent = propsFolder

		-- Botes semihundidos y escombros flotando en el canal de agua oscura (AmbientFloat en cliente)
		local floatBoatL = ZabuzaProps.BrokenSwampBoat(ZabuzaLayout.ToCFrame(orig, -67, waterY, 36, 14), 0.92, true, false)
		NonLinearMapCore.TagFloat(floatBoatL, 0.30, 0.95, 0.04, 0.4)
		floatBoatL.Parent = propsFolder

		local floatBoatR = ZabuzaProps.BrokenSwampBoat(ZabuzaLayout.ToCFrame(orig, 67, waterY, 78, -154), 0.90, true, false)
		NonLinearMapCore.TagFloat(floatBoatR, 0.32, 1.05, 0.04, 2.1)
		floatBoatR.Parent = propsFolder

		ZabuzaProps.SwampFloatingDebris(ZabuzaLayout.ToCFrame(orig, -66, waterY + 0.2, 86, 0), 1).Parent = propsFolder
		ZabuzaProps.SwampFloatingDebris(ZabuzaLayout.ToCFrame(orig, 66, waterY + 0.2, 26, 0), 2).Parent = propsFolder
		ZabuzaProps.SwampFloatingDebris(ZabuzaLayout.ToCFrame(orig, 34, waterY + 0.2, 112, 0), 3).Parent = propsFolder

		-- ── GRÚAS VISIBLES, POSTES DE PAPELES BOMBA Y PILOTES ──
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 9, deckY, 88, -145), 1.08).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 9, deckY, 86, -35), 0.98).Parent = propsFolder

		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -49.5, deckY, 34, 15), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 49.5, deckY, 40, -18), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -45.8, deckY, 72, 10), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 45.8, deckY, 76, -12), "Post").Parent = propsFolder

		for _, pil in ipairs({
			{ -67, 16, 3, 14 },
			{ -67, 94, 3, 15 },
			{ 67, 16, 2, 13 },
			{ 67, 96, 3, 16 },
			{ -36, 112, 2, 13 },
			{ 36, 112, 2, 13 },
		}) do
			ZabuzaProps.SwampDockPilingCluster(ZabuzaLayout.ToCFrame(orig, pil[1], waterY + 2, pil[2], 0), pil[3], pil[4]).Parent = propsFolder
		end

		-- ── FAROLES NARANJAS vía módulo compartido ZabuzaSharedEnv (tope 3 con luz + 3 puertas = 6 <= 8) ──
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -24, F = 9, YawDeg = 180, WantLight = true, Style = "Framed" },
			{ X = 24, F = 9, YawDeg = 180, WantLight = true, Style = "Framed" },
			{ X = -26, F = 98, YawDeg = -25, WantLight = true, Style = "Framed" },
			{ X = 49, F = 26, YawDeg = -90, WantLight = false, Style = "Framed" },
			{ X = -49, F = 80, YawDeg = 90, WantLight = false, Style = "Framed" },
		}, 3)

		-- ── AMBIENTE: 1 niebla baja/transparente en barco + 2 luciérnagas en bordes (total con 3 pasillos = 6 <= 6) ──
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -40, deckY - 1.5, 112, 0), Vector3.new(34, 5, 22), 4, 0.86, 0.65).Parent = propsFolder
		ZabuzaProps.SwampFireflyEmitter(ZabuzaLayout.ToCFrame(orig, -48, deckY + 4, midF, 0), Vector3.new(18, 6, 76), 5).Parent = propsFolder
		ZabuzaProps.SwampFireflyEmitter(ZabuzaLayout.ToCFrame(orig, 48, deckY + 4, midF, 0), Vector3.new(18, 6, 76), 5).Parent = propsFolder

	elseif preset == "Combat_AndamiosAlameda" then
		-- Sala 2: Cañaveral de bambú con pasarelas verdosas, torre de andamios torcida y luz verde fría.
		-- Centro despejado para combate, avisos de grúa y los 2 huecos (-14, 58) / (14, 96).
		local waterY = ZabuzaLayout.WATER_Y

		-- ── PAREDES COMPARTIDAS (tema jade/bambú; altas 30–35 al fondo, bajas 8.5–12 en entrada/cámara) ──
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			Theme = {
				CliffRock = Palette.BambooCliffRock,
				CliffDark = Palette.BambooCliffDark,
				Moss = Palette.SwampMoss,
				MossLight = Palette.SwampMossLight,
				WarehouseWall = Color3.fromRGB(70, 80, 68),
				WarehouseTrim = Color3.fromRGB(52, 58, 48),
				WarehouseRoof = Color3.fromRGB(54, 68, 64),
			},
			Segments = {
				-- Fondo / Norte (innerFace F=155 -> centerF=164, hueco limpio puerta 2 en X ∈ [-16, 16])
				{ X = 40, F = 164, YawDeg = 0, Width = 44, Height = 34, Depth = 18, Kind = "Cliff", Seed = 11 },
				{ X = -40, F = 164, YawDeg = 0, Width = 44, Height = 35, Depth = 18, Kind = "Warehouse", IsRuined = true, LitWindows = 1 },
				-- Izquierda / Oeste (innerFace X=-56 -> centerX=-65, hueco limpio puerta 1 en F ∈ [78, 106])
				{ X = -65, F = 132, YawDeg = 90, Width = 50, Height = 33, Depth = 18, Kind = "Cliff", Seed = 12 },
				{ X = -65, F = 50, YawDeg = 90, Width = 52, Height = 22, Depth = 18, Kind = "Cliff", Seed = 13 },
				{ X = -65, F = 6, YawDeg = 90, Width = 36, Height = 12, Depth = 18, Kind = "Warehouse", IsRuined = true },
				-- Derecha / Este (lado cámara, innerFace X=+56 -> centerX=+65, hueco limpio puerta 3 en F ∈ [34, 62])
				{ X = 65, F = 132, YawDeg = -90, Width = 48, Height = 30, Depth = 18, Kind = "Cliff", Seed = 14 },
				{ X = 65, F = 86, YawDeg = -90, Width = 46, Height = 18, Depth = 18, Kind = "Cliff", Seed = 15 },
				{ X = 65, F = 11, YawDeg = -90, Width = 44, Height = 10, Depth = 18, Kind = "Cliff", Seed = 16 },
				-- Entrada / Sur (lado cámara, innerFace F=-15 -> centerF=-24; bajas 8.5–10 studs)
				{ X = -34, F = -24, YawDeg = 180, Width = 44, Height = 10, Depth = 18, Kind = "Cliff", Seed = 17 },
				{ X = 34, F = -24, YawDeg = 180, Width = 44, Height = 9.0, Depth = 18, Kind = "Cliff", Seed = 18 },
				{ X = 0, F = -24, YawDeg = 180, Width = 28, Height = 8.5, Depth = 18, Kind = "Warehouse", IsRuined = true },
				-- Esquinas
				{ X = -65, F = 164, YawDeg = 0, Width = 18, Height = 34, Depth = 18, Kind = "Cliff", Seed = 19 },
				{ X = 65, F = 164, YawDeg = 0, Width = 18, Height = 32, Depth = 18, Kind = "Cliff", Seed = 20 },
				{ X = -65, F = -24, YawDeg = 0, Width = 18, Height = 10, Depth = 18, Kind = "Cliff", Seed = 21 },
				{ X = 65, F = -24, YawDeg = 0, Width = 18, Height = 9.5, Depth = 18, Kind = "Cliff", Seed = 22 },
			},
		})

		-- ── PUNTO FOCAL: Torre de andamios torcida en fondo-izquierda (no tapa puerta 2 ni centro) ──
		ZabuzaProps.CrookedScaffoldingTower(ZabuzaLayout.ToCFrame(orig, -32, deckY, 134, -22), 1.05).Parent = propsFolder

		-- ── GRÚA VISIBLE (triggerCraneDrop activo en esta sala) en esquina fondo-derecha ──
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, 32, deckY, 126, -145), 0.98).Parent = propsFolder

		-- ── CAÑAVERAL DE BAMBÚ DENSO EN BORDES Y CANALES (altos atrás/izquierda, bajos en lado cámara) ──
		for _, bg in ipairs({
			{ -48, 22, 6, 1.15 }, { -50, 44, 7, 1.32 }, { -49, 68, 6, 1.40 },
			{ -50, 114, 7, 1.55 }, { -48, 146, 6, 1.62 },
			{ -22, 150, 6, 1.48 }, { 22, 150, 6, 1.44 }, { 48, 146, 6, 1.40 },
			{ 49, 112, 6, 1.18 }, { 49, 78, 5, 0.96 },
			{ 49, 24, 5, 0.78 }, { 48, 8, 5, 0.72 },
		}) do
			ZabuzaProps.BambooGroveCluster(ZabuzaLayout.ToCFrame(orig, bg[1], waterY + 2.0, bg[2], bg[1] * 2), bg[3], bg[4]).Parent = propsFolder
		end

		-- ── DETALLES DE PISO (sin relieve que atore; lejos de los huecos (-14,58) y (14,96)) ──
		for _, pd in ipairs({
			{ -30, 24, 9.5, 6.2, 14 },
			{ 29, 22, 8.8, 6.0, -22 },
			{ -30, 112, 10.0, 6.8, 28 },
			{ 28, 110, 9.0, 6.2, -16 },
			{ -24, 74, 8.5, 5.5, 10 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end
		for _, st in ipairs({
			{ -32, 34, 7, 5, "Algae" }, { 32, 38, 6, 5, "Damp" },
			{ -28, 104, 7.5, 5.5, "Algae" }, { 26, 76, 6.5, 5, "Damp" },
			{ 0, 124, 8, 5, "Algae" },
		}) do
			ZabuzaProps.SwampDeckStain(ZabuzaLayout.ToCFrame(orig, st[1], deckY, st[2], 0), st[3], st[4], st[5] :: any).Parent = propsFolder
		end
		for _, sp in ipairs({
			{ -26, 16, 0.85, 20 }, { 26, 18, 0.8, -32 },
			{ -28, 82, 0.9, 12 }, { 28, 84, 0.85, -18 }, { 16, 128, 0.8, 42 },
		}) do
			ZabuzaProps.SwampSplinteredPlanks(ZabuzaLayout.ToCFrame(orig, sp[1], deckY, sp[2], sp[4]), sp[3]).Parent = propsFolder
		end
		for _, mp in ipairs({
			{ -36, 14, 6.5, 5.5 }, { 36, 14, 6.0, 5.5 },
			{ -36, 122, 6.8, 6.0 }, { 36, 122, 6.5, 5.5 },
			{ -34, 64, 5.0, 4.2 }, { 34, 66, 5.2, 4.4 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end
		for _, rp in ipairs({
			{ -26, 12, 0.85, 4.0, 32 }, { 28, 12, 0.9, 4.2, -28 },
			{ -32, 118, 0.95, 4.4, 96 }, { 26, 120, 0.85, 3.8, -108 },
		}) do
			ZabuzaProps.SwampRopeCoil(ZabuzaLayout.ToCFrame(orig, rp[1], deckY, rp[2], rp[5]), rp[3], rp[4]).Parent = propsFolder
		end

		-- ── POSTES PARA LOS 4 PAPELES BOMBA (-29,52), (29,58), (-25,90), (25,94) en el lado exterior ──
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -32.2, deckY, 52, 12), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 32.2, deckY, 58, -14), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -28.2, deckY, 90, 8), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 28.2, deckY, 94, -10), "Post").Parent = propsFolder

		-- ── FAROLES VERDE-FRÍO vía módulo compartido (3 con luz + 3 puertas = 6 <= 8) ──
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -20, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(196, 242, 186), LightColor = Color3.fromRGB(192, 232, 206), Brightness = 0.85, Range = 18 },
			{ X = 20, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(196, 242, 186), LightColor = Color3.fromRGB(192, 232, 206), Brightness = 0.85, Range = 18 },
			{ X = -22, F = 124, YawDeg = -30, WantLight = true, CoreColor = Color3.fromRGB(196, 242, 186), LightColor = Color3.fromRGB(192, 232, 206), Brightness = 0.85, Range = 18 },
			{ X = 33, F = 72, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(196, 242, 186) },
			{ X = -33, F = 32, YawDeg = 90, WantLight = false, CoreColor = Color3.fromRGB(196, 242, 186) },
		}, 3)

		-- ── HOJAS CAYENDO + 1 NIEBLA BAJA (total con 3 pasillos = 6 <= 6) ──
		ZabuzaProps.BambooLeafFallEmitter(ZabuzaLayout.ToCFrame(orig, -34, deckY + 18, 70, 0), Vector3.new(20, 6, 110), 5).Parent = propsFolder
		ZabuzaProps.BambooLeafFallEmitter(ZabuzaLayout.ToCFrame(orig, 34, deckY + 18, 70, 0), Vector3.new(20, 6, 110), 5).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -32, deckY - 1.5, 130, 0), Vector3.new(28, 5, 20), 4, 0.86, 0.65).Parent = propsFolder

	elseif preset == "Combat_PatioCarga" then
		-- Sala 3: Aldea inundada sobre pilotes, campanario inclinado, ropa tendida y luz ámbar.
		local waterY = ZabuzaLayout.WATER_Y
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Warehouse",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 32,
			LeftHeight = 24,
			RightHeight = 11,
			EntryHeight = 9.5,
			Theme = {
				WarehouseWall = Palette.VillagePlankMid,
				WarehouseTrim = Palette.SwampWoodDark,
				WarehouseRoof = Palette.VillageRoof,
				CliffRock = Color3.fromRGB(82, 76, 66),
				CliffDark = Color3.fromRGB(58, 52, 46),
				Moss = Palette.SwampMoss,
			},
			FocalGaps = {
				{ Side = "Back", Min = -54, Max = -22 },
			},
		})

		-- Punto focal: Campanario inclinado al fondo-izquierda (no tapa puerta 2 ni centro)
		ZabuzaBiomeProps.TiltedBellTower(ZabuzaLayout.ToCFrame(orig, -46, deckY, 108, -18), 1.02).Parent = propsFolder
		-- Casas de pescadores sobre pilotes en los bordes
		ZabuzaBiomeProps.StiltVillageHouse(ZabuzaLayout.ToCFrame(orig, 46, waterY + 5, 128, -145), 1.05, true).Parent = propsFolder
		ZabuzaBiomeProps.StiltVillageHouse(ZabuzaLayout.ToCFrame(orig, -82, waterY + 5, 28, 78), 0.96, true).Parent = propsFolder
		ZabuzaBiomeProps.StiltVillageHouse(ZabuzaLayout.ToCFrame(orig, -82, waterY + 5, 96, 108), 1.0, false).Parent = propsFolder
		ZabuzaBiomeProps.StiltVillageHouse(ZabuzaLayout.ToCFrame(orig, 82, waterY + 5, 24, -75), 0.85, false).Parent = propsFolder

		-- Ropa tendida entre postes en los bordes (sin bloquear centro ni cámara)
		ZabuzaBiomeProps.HangingClothesline(ZabuzaLayout.ToCFrame(orig, -52, deckY, 14, 18), 18).Parent = propsFolder
		ZabuzaBiomeProps.HangingClothesline(ZabuzaLayout.ToCFrame(orig, 48, deckY, 98, -22), 20).Parent = propsFolder

		-- Grúa visible (triggerCraneDrop activo en esta sala)
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, 96, -145), 1.05).Parent = propsFolder

		-- Cargas agrupadas y detalles de piso (lejos de huecos (-34,42), (34,42), (0,84))
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, -56, deckY, 22, 16), 1).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 56, deckY, 20, -24), 2).Parent = propsFolder
		for _, pd in ipairs({
			{ -50, 88, 10, 6.8, 20 }, { 52, 92, 10.5, 6.5, -18 },
			{ -22, 18, 9.5, 6.2, 12 }, { 24, 18, 9.0, 5.8, -24 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end
		for _, mp in ipairs({
			{ -62, 12, 6.5, 5.5 }, { 62, 12, 6.0, 5.5 },
			{ -60, 102, 6.5, 5.5 }, { 60, 104, 6.0, 5.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end
		for _, sp in ipairs({
			{ -48, 100, 0.9, 18 }, { 46, 16, 0.85, -30 }, { -18, 102, 0.85, 42 },
		}) do
			ZabuzaProps.SwampSplinteredPlanks(ZabuzaLayout.ToCFrame(orig, sp[1], deckY, sp[2], sp[4]), sp[3]).Parent = propsFolder
		end

		-- Postes para los 4 papeles bomba (-59,40), (59,46), (-55,78), (55,82) en lado exterior
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -62.2, deckY, 40, 10), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 62.2, deckY, 46, -12), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -58.2, deckY, 78, 8), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 58.2, deckY, 82, -14), "Post").Parent = propsFolder

		-- Faroles ámbar (3 con luz + 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -28, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(255, 206, 122), LightColor = Color3.fromRGB(255, 198, 128), Brightness = 0.85, Range = 18 },
			{ X = 28, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(255, 206, 122), LightColor = Color3.fromRGB(255, 198, 128), Brightness = 0.85, Range = 18 },
			{ X = -32, F = 104, YawDeg = -25, WantLight = true, CoreColor = Color3.fromRGB(255, 206, 122), LightColor = Color3.fromRGB(255, 198, 128), Brightness = 0.85, Range = 18 },
			{ X = 60, F = 32, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(255, 206, 122) },
			{ X = -60, F = 94, YawDeg = 90, WantLight = false, CoreColor = Color3.fromRGB(255, 206, 122) },
		}, 3)

		-- 2 emisores ligeros (total con 3 pasillos = 5 <= 6)
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -46, deckY - 1.5, 108, 0), Vector3.new(34, 5, 24), 4, 0.86, 0.65).Parent = propsFolder
		ZabuzaProps.SwampFireflyEmitter(ZabuzaLayout.ToCFrame(orig, 54, deckY + 4, midF, 0), Vector3.new(18, 6, 72), 4).Parent = propsFolder

	elseif preset == "Combat_RotondaPilares" then
		-- Sala 4: Bosque de árboles muertos con raíces enormes, esporas y luz azulada.
		local r = z.Radius or 64
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Cliff",
			OffsetFromDeck = 12,
			Depth = 16,
			BackHeight = 32,
			LeftHeight = 22,
			RightHeight = 10.5,
			EntryHeight = 9.0,
			Theme = {
				CliffRock = Color3.fromRGB(64, 74, 88),
				CliffDark = Color3.fromRGB(46, 54, 68),
				Moss = Color3.fromRGB(58, 86, 84),
				MossLight = Color3.fromRGB(72, 104, 98),
			},
			FocalGaps = {
				{ Side = "Back", Min = -46, Max = -16 },
			},
		})

		-- Punto focal: Árbol gigante muerto al fondo-izquierda (sin tapar puerta 2 ni centro)
		ZabuzaBiomeProps.GiantDeadSwampTree(ZabuzaLayout.ToCFrame(orig, -34, deckY - 1, 118, -18), 1.04).Parent = propsFolder

		-- Árboles muertos y arcos de raíces en los bordes del claro circular
		for _, dt in ipairs({
			{ -58, 92, 1.15, 22 }, { -56, 32, 0.95, -14 },
			{ 56, 98, 1.08, -28 }, { 42, 114, 1.12, 12 },
			{ 58, 28, 0.78, 36 },
		}) do
			ZabuzaBiomeProps.DeadTreeSilhouette(ZabuzaLayout.ToCFrame(orig, dt[1], deckY - 1, dt[2], dt[4]), dt[3]).Parent = propsFolder
		end
		for _, ra in ipairs({
			{ -48, 42, 0.95, 62 }, { 48, 44, 0.9, -58 },
			{ -46, 86, 1.05, 118 }, { 46, 88, 1.0, -118 },
		}) do
			ZabuzaBiomeProps.GiantRootArch(ZabuzaLayout.ToCFrame(orig, ra[1], deckY, ra[2], ra[4]), ra[3]).Parent = propsFolder
		end

		-- Charcos oscuros y musgo azulado en bordes (centro 100% despejado)
		for _, pd in ipairs({
			{ -36, 30, 9.0, 6.0, 14 }, { 36, 30, 8.8, 5.8, -20 },
			{ -32, 98, 9.5, 6.2, 24 }, { 32, 98, 9.0, 6.0, -16 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end
		for _, mp in ipairs({
			{ -44, 62, 6.0, 5.0 }, { 44, 62, 6.0, 5.0 },
			{ 0, 112, 7.0, 4.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end

		-- Postes para los 4 papeles bomba circulares (-34,48), (34,48), (-28,86), (28,86)
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -37.2, deckY, 48, 12), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 37.2, deckY, 48, -12), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -31.2, deckY, 86, 18), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 31.2, deckY, 86, -18), "Log").Parent = propsFolder

		-- Faroles azulados (3 con luz + 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -20, F = 18, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(168, 218, 250), LightColor = Color3.fromRGB(152, 202, 240), Brightness = 0.82, Range = 18 },
			{ X = 20, F = 18, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(168, 218, 250), LightColor = Color3.fromRGB(152, 202, 240), Brightness = 0.82, Range = 18 },
			{ X = -24, F = 104, YawDeg = -30, WantLight = true, CoreColor = Color3.fromRGB(168, 218, 250), LightColor = Color3.fromRGB(152, 202, 240), Brightness = 0.82, Range = 18 },
			{ X = r - 18, F = 42, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(168, 218, 250) },
			{ X = -(r - 18), F = 82, YawDeg = 90, WantLight = false, CoreColor = Color3.fromRGB(168, 218, 250) },
		}, 3)

		-- 2 esporas + 1 niebla baja (total con 3 pasillos = 6 <= 6)
		ZabuzaBiomeProps.SporeDriftEmitter(ZabuzaLayout.ToCFrame(orig, -32, deckY + 8, midF, 0), Vector3.new(24, 10, 68), 4).Parent = propsFolder
		ZabuzaBiomeProps.SporeDriftEmitter(ZabuzaLayout.ToCFrame(orig, 32, deckY + 8, midF, 0), Vector3.new(24, 10, 68), 4).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -34, deckY - 1.5, 114, 0), Vector3.new(34, 5, 22), 4, 0.86, 0.65).Parent = propsFolder

	elseif preset == "Combat_RuinaQuebrada" then
		-- Sala 5: Ruinas de piedra con losas rotas, puentes caídos, estatua partida y estandartes rasgados.
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Cliff",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 33,
			LeftHeight = 24,
			RightHeight = 11,
			EntryHeight = 9.5,
			Theme = {
				CliffRock = Palette.RuinSlabMid,
				CliffDark = Palette.RuinSlabDark,
				Moss = Palette.SwampMoss,
				MossLight = Palette.SwampMossLight,
			},
			FocalGaps = {
				{ Side = "Back", Min = -50, Max = -20 },
			},
		})

		-- Punto focal: Estatua guardiana partida adelantada y orientada hacia el centro y la cámara
		ZabuzaBiomeProps.SplitGuardianStatue(ZabuzaLayout.ToCFrame(orig, -36, deckY, 112, 34), 1.08).Parent = propsFolder

		-- Puentes de piedra colapsados saliendo hacia el agua
		ZabuzaBiomeProps.CollapsedStoneBridge(ZabuzaLayout.ToCFrame(orig, -68, deckY, 34, 90), 16, 26).Parent = propsFolder
		ZabuzaBiomeProps.CollapsedStoneBridge(ZabuzaLayout.ToCFrame(orig, 68, deckY, 88, -90), 18, 28).Parent = propsFolder

		-- Grúa visible (triggerCraneDrop activo en esta sala)
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, 104, -145), 1.02).Parent = propsFolder

		-- Estandartes rasgados ondeando en esquinas
		for _, bn in ipairs({
			{ -44, 14, 18 }, { 44, 14, -18 },
			{ -44, 106, 24 }, { 44, 106, -24 },
		}) do
			ZabuzaBiomeProps.TatteredRuinBanner(ZabuzaLayout.ToCFrame(orig, bn[1], deckY, bn[2], bn[3]), 18).Parent = propsFolder
		end

		-- Escombros y charcos lejos de los 3 huecos (-22,48), (22,74), (-16,92)
		for _, pd in ipairs({
			{ -40, 22, 9.5, 6.2, 16 }, { 40, 24, 9.0, 6.0, -22 },
			{ -38, 104, 10.0, 6.4, 24 }, { 36, 98, 9.2, 6.0, -14 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end
		for _, mp in ipairs({
			{ -48, 14, 6.5, 5.5 }, { 48, 14, 6.5, 5.5 },
			{ -44, 112, 6.5, 5.5 }, { 44, 112, 6.5, 5.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end
		for _, st in ipairs({
			{ -30, 26, 7.5, 5.5, "Damp" }, { 32, 60, 7.0, 5.0, "Algae" }, { 14, 106, 7.5, 5.5, "Damp" },
		}) do
			ZabuzaProps.SwampDeckStain(ZabuzaLayout.ToCFrame(orig, st[1], deckY, st[2], 0), st[3], st[4], st[5] :: any).Parent = propsFolder
		end

		-- Postes para los 4 papeles bomba (-42,42), (42,48), (-38,80), (38,84)
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -45.2, deckY, 42, 10), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 45.2, deckY, 48, -10), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -41.2, deckY, 80, 12), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 41.2, deckY, 84, -12), "Post").Parent = propsFolder

		-- Faroles gris-pálido (3 con luz + 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -22, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(218, 224, 232), LightColor = Color3.fromRGB(204, 214, 226), Brightness = 0.85, Range = 18 },
			{ X = 22, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(218, 224, 232), LightColor = Color3.fromRGB(204, 214, 226), Brightness = 0.85, Range = 18 },
			{ X = -24, F = 108, YawDeg = -28, WantLight = true, CoreColor = Color3.fromRGB(218, 224, 232), LightColor = Color3.fromRGB(204, 214, 226), Brightness = 0.85, Range = 18 },
			{ X = 44, F = 60, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(218, 224, 232) },
			{ X = -44, F = 58, YawDeg = 90, WantLight = false, CoreColor = Color3.fromRGB(218, 224, 232) },
		}, 3)

		-- 2 nieblas bajas (total con 3 pasillos = 5 <= 6)
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -34, deckY - 1.5, 114, 0), Vector3.new(34, 5, 22), 4, 0.86, 0.65).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 36, deckY - 1.5, 62, 0), Vector3.new(24, 5, 42), 4, 0.86, 0.65).Parent = propsFolder

	elseif preset == "Combat_EsclusaTorii" then
		-- Sala 6: Esclusa con represa de piedra, cascada, rueda girando (AmbientSpin) y luz cian.
		local waterY = ZabuzaLayout.WATER_Y
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Cliff",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 33,
			LeftHeight = 25,
			RightHeight = 11,
			EntryHeight = 9.5,
			Theme = {
				CliffRock = Palette.SluiceSlabMid,
				CliffDark = Palette.SluiceSlabDark,
				Moss = Palette.SwampMoss,
				MossLight = Palette.SwampMossLight,
			},
			FocalGaps = {
				{ Side = "Back", Min = -52, Max = -14 },
			},
		})

		-- Punto focal: Represa de piedra con cascada + rueda de agua girando (AmbientSpin)
		ZabuzaBiomeProps.SluiceDamWaterfall(ZabuzaLayout.ToCFrame(orig, -32, deckY, 146, 0), 36, 34).Parent = propsFolder
		ZabuzaBiomeProps.SpinningWaterwheel(ZabuzaLayout.ToCFrame(orig, -60, waterY + 12, 108, 0), 11).Parent = propsFolder

		-- Torii ceremonial en la entrada del canal
		ZabuzaProps.StoneToriiArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, 24, 0), 28).Parent = structuresFolder

		-- Charcos, manchas y musgo lejos de los 2 huecos (-18,48) y (18,88)
		for _, pd in ipairs({
			{ -36, 22, 9.5, 6.2, 12 }, { 36, 22, 9.0, 6.0, -18 },
			{ -34, 114, 10.0, 6.8, 22 }, { 34, 114, 9.5, 6.4, -14 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end
		for _, mp in ipairs({
			{ -44, 14, 6.5, 5.5 }, { 44, 14, 6.5, 5.5 },
			{ -44, 120, 6.5, 5.5 }, { 44, 120, 6.5, 5.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end
		for _, rp in ipairs({
			{ -36, 12, 0.9, 4.2, 20 }, { 36, 12, 0.9, 4.2, -25 },
		}) do
			ZabuzaProps.SwampRopeCoil(ZabuzaLayout.ToCFrame(orig, rp[1], deckY, rp[2], rp[5]), rp[3], rp[4]).Parent = propsFolder
		end

		-- Postes para los 4 papeles bomba (-39,48), (39,54), (-35,86), (35,90)
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -42.2, deckY, 48, 10), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 42.2, deckY, 54, -12), "Post").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, -38.2, deckY, 86, 12), "Log").Parent = propsFolder
		ZabuzaProps.PaperBombAnchorPost(ZabuzaLayout.ToCFrame(orig, 38.2, deckY, 90, -12), "Post").Parent = propsFolder

		-- Faroles cian (3 con luz + 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -22, F = 12, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(168, 236, 246), LightColor = Color3.fromRGB(142, 224, 240), Brightness = 0.85, Range = 18 },
			{ X = 22, F = 12, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(168, 236, 246), LightColor = Color3.fromRGB(142, 224, 240), Brightness = 0.85, Range = 18 },
			{ X = -22, F = 118, YawDeg = -25, WantLight = true, CoreColor = Color3.fromRGB(168, 236, 246), LightColor = Color3.fromRGB(142, 224, 240), Brightness = 0.85, Range = 18 },
			{ X = 42, F = 40, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(168, 236, 246) },
			{ X = -42, F = 96, YawDeg = 90, WantLight = false, CoreColor = Color3.fromRGB(168, 236, 246) },
		}, 3)

		-- 1 niebla baja + 1 rocío integrado en SluiceDamWaterfall (total con 3 pasillos = 5 <= 6)
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 26, deckY - 1.5, 118, 0), Vector3.new(28, 5, 22), 4, 0.86, 0.65).Parent = propsFolder

	elseif preset == "Event_Mercader" then
		-- Sala 7 (Evento): Barca-tienda del mercader con toldo rojizo y mercancía colgando.
		local waterY = ZabuzaLayout.WATER_Y
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Warehouse",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 28,
			LeftHeight = 22,
			RightHeight = 10.5,
			EntryHeight = 9.0,
			Theme = {
				WarehouseWall = Palette.MerchantWoodMid,
				WarehouseTrim = Palette.SwampWoodDark,
				WarehouseRoof = Color3.fromRGB(88, 52, 48),
				Moss = Palette.SwampMoss,
			},
			FocalGaps = {
				{ Side = "Left", Min = 2, Max = 40 },
			},
		})

		-- Punto focal: Barca-tienda en el canal izquierdo abierto (sin tapar puerta 1 ni 2)
		ZabuzaBiomeProps.MerchantShopBoat(ZabuzaLayout.ToCFrame(orig, -50, waterY + 2.8, 22, 8), 1.04).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, -28, deckY, 16, 22), 1).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 28, deckY, 16, -24), 2).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 26, deckY, 62, -140), 3).Parent = propsFolder
		ZabuzaBiomeProps.HangingClothesline(ZabuzaLayout.ToCFrame(orig, -28, deckY, 64, 15), 14).Parent = propsFolder

		for _, mp in ipairs({
			{ -32, 10, 5.5, 4.5 }, { 32, 10, 5.5, 4.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end

		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -18, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(255, 164, 118), LightColor = Color3.fromRGB(255, 158, 118), Brightness = 0.85, Range = 18 },
			{ X = 18, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(255, 164, 118), LightColor = Color3.fromRGB(255, 158, 118), Brightness = 0.85, Range = 18 },
			{ X = -18, F = 66, YawDeg = -35, WantLight = true, CoreColor = Color3.fromRGB(255, 164, 118), LightColor = Color3.fromRGB(255, 158, 118), Brightness = 0.85, Range = 18 },
			{ X = 30, F = 56, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(255, 164, 118) },
		}, 3)

		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -24, deckY - 1.5, 82, 0), Vector3.new(28, 5, 18), 4, 0.86, 0.6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"Merchant",
				"BARCA DEL MERCADER",
				"Espacio reservado para tienda / Mercader"
			).Parent = structuresFolder
		end

	elseif preset == "Event_RefugioAliado" then
		-- Sala 8 (Evento): Cabaña circular con fogata, mantas y olla humeante.
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Cliff",
			OffsetFromDeck = 14,
			Depth = 16,
			BackHeight = 28,
			LeftHeight = 20,
			RightHeight = 10.0,
			EntryHeight = 8.5,
			Theme = {
				CliffRock = Color3.fromRGB(84, 76, 68),
				CliffDark = Color3.fromRGB(60, 52, 46),
				Moss = Palette.SwampMoss,
			},
			FocalGaps = {
				{ Side = "Back", Min = -36, Max = -12 },
			},
		})

		-- Punto focal: Cabaña en el borde fondo-izquierda mirando hacia la fogata y cámara + fogata humeante
		ZabuzaBiomeProps.SwampRefugeCabin(ZabuzaLayout.ToCFrame(orig, -24, deckY, 72, 38), 0.96).Parent = propsFolder
		ZabuzaBiomeProps.CampfireCauldronRig(ZabuzaLayout.ToCFrame(orig, -16, deckY, 46, 0), true).Parent = propsFolder
		ZabuzaBiomeProps.CampBlanketRoll(ZabuzaLayout.ToCFrame(orig, -22, deckY, 42, 40)).Parent = propsFolder
		ZabuzaBiomeProps.CampBlanketRoll(ZabuzaLayout.ToCFrame(orig, -11, deckY, 52, -32)).Parent = propsFolder
		ZabuzaBiomeProps.CampBlanketRoll(ZabuzaLayout.ToCFrame(orig, 22, deckY, 26, -110)).Parent = propsFolder
		ZabuzaProps.SwampCargoCluster(ZabuzaLayout.ToCFrame(orig, 24, deckY, 62, -150), 2).Parent = propsFolder

		-- 2 faroles cálidos + 1 luz de fogata = 3 (+ 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = 18, F = 18, YawDeg = 160, WantLight = true, CoreColor = Color3.fromRGB(255, 204, 132), LightColor = Color3.fromRGB(255, 198, 128), Brightness = 0.82, Range = 18 },
			{ X = -18, F = 18, YawDeg = -160, WantLight = true, CoreColor = Color3.fromRGB(255, 204, 132), LightColor = Color3.fromRGB(255, 198, 128), Brightness = 0.82, Range = 18 },
			{ X = 26, F = 52, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(255, 204, 132) },
		}, 2)

		-- 1 niebla baja + 1 vapor de olla (total con 3 pasillos = 5 <= 6)
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY - 1.5, 76, 0), Vector3.new(36, 5, 18), 4, 0.88, 0.6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"HelperNPC",
				"CABAÑA DE LA FOGATA",
				"Espacio reservado para personaje que ayude"
			).Parent = structuresFolder
		end

	elseif preset == "Event_SantuarioNiebla" then
		-- Sala 9 (Evento): Santuario sereno con velas, faroles de piedra (StoneToro) y campanillas.
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Cliff",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 29,
			LeftHeight = 22,
			RightHeight = 10.5,
			EntryHeight = 9.0,
			Theme = {
				CliffRock = Palette.ShrineStoneMid,
				CliffDark = Palette.ShrineStoneDark,
				Moss = Palette.SwampMoss,
			},
		})

		-- Punto focal: Arco sagrado con campanillas desplazado a fondo-izquierda para no tapar la puerta frontal
		ZabuzaBiomeProps.ShrineWindChimeArch(ZabuzaLayout.ToCFrame(orig, -20, deckY, 64, 38), 20).Parent = structuresFolder

		-- Velas agrupadas en bordes y esquinas (sin PointLight)
		for _, cc in ipairs({
			{ -22, 16, 5 }, { 22, 16, 5 },
			{ -24, 34, 4 }, { 24, 34, 4 },
			{ -26, 54, 6 }, { 22, 66, 6 },
		}) do
			ZabuzaBiomeProps.CandleCluster(ZabuzaLayout.ToCFrame(orig, cc[1], deckY, cc[2], 0), cc[3]).Parent = propsFolder
		end

		for _, mp in ipairs({
			{ -28, 12, 5.5, 4.5 }, { 28, 12, 5.5, 4.5 },
			{ -26, 76, 5.5, 4.5 }, { 26, 76, 5.5, 4.5 },
		}) do
			ZabuzaProps.SwampMossPatch(ZabuzaLayout.ToCFrame(orig, mp[1], deckY, mp[2], 0), mp[3], mp[4]).Parent = propsFolder
		end

		-- Faroles de piedra StoneToro dorados suaves (3 con luz <= 0.85 + 3 puertas = 6 <= 8)
		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -18, F = 12, YawDeg = 180, WantLight = true, Style = "StoneToro", CoreColor = Color3.fromRGB(255, 226, 156), LightColor = Color3.fromRGB(255, 218, 146), Brightness = 0.82, Range = 18 },
			{ X = 18, F = 12, YawDeg = 180, WantLight = true, Style = "StoneToro", CoreColor = Color3.fromRGB(255, 226, 156), LightColor = Color3.fromRGB(255, 218, 146), Brightness = 0.82, Range = 18 },
			{ X = -16, F = 72, YawDeg = -30, WantLight = true, Style = "StoneToro", CoreColor = Color3.fromRGB(255, 226, 156), LightColor = Color3.fromRGB(255, 218, 146), Brightness = 0.82, Range = 18 },
			{ X = 16, F = 72, YawDeg = 30, WantLight = false, Style = "StoneToro", CoreColor = Color3.fromRGB(255, 226, 156) },
		}, 3)

		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY - 1.5, 76, 0), Vector3.new(34, 5, 18), 4, 0.88, 0.6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"Shrine",
				"SANTUARIO DE VELAS",
				"Espacio reservado para bendición o evento"
			).Parent = structuresFolder
		end

	elseif preset == "Event_AlmacenReliquias" then
		-- Sala 10 (Evento): Almacén medio hundido, cofres antiguos y reliquia dorada flotando al fondo.
		ZabuzaSharedEnv.BuildPerimeterWalls(orig, z, structuresFolder, {
			DefaultKind = "Warehouse",
			OffsetFromDeck = 16,
			Depth = 18,
			BackHeight = 30,
			LeftHeight = 23,
			RightHeight = 10.5,
			EntryHeight = 9.0,
			Theme = {
				WarehouseWall = Palette.VaultStoneMid,
				WarehouseTrim = Palette.VaultStoneDark,
				WarehouseRoof = Color3.fromRGB(52, 62, 74),
				Moss = Palette.SwampMoss,
			},
			FocalGaps = {
				{ Side = "Back", Min = -44, Max = -16 },
			},
		})

		-- Punto focal: Almacén hundido + reliquia dorada flotando y girando al fondo-izquierda
		ZabuzaBiomeProps.SunkenVaultStructure(ZabuzaLayout.ToCFrame(orig, -32, deckY, 92, -16), 0.96).Parent = propsFolder
		ZabuzaBiomeProps.FloatingVaultRelic(ZabuzaLayout.ToCFrame(orig, -24, deckY, 62, 0)).Parent = propsFolder

		-- Cofres de reliquias agrupados en esquinas
		ZabuzaBiomeProps.RelicChestCluster(ZabuzaLayout.ToCFrame(orig, -32, deckY, 16, 18), 1).Parent = propsFolder
		ZabuzaBiomeProps.RelicChestCluster(ZabuzaLayout.ToCFrame(orig, 32, deckY, 16, -22), 2).Parent = propsFolder
		ZabuzaBiomeProps.RelicChestCluster(ZabuzaLayout.ToCFrame(orig, 32, deckY, 60, -140), 3).Parent = propsFolder

		for _, pd in ipairs({
			{ -22, 24, 8.5, 5.5, 14 }, { 24, 52, 8.0, 5.2, -18 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end

		ZabuzaSharedEnv.PlaceRoomLanterns(orig, deckY, propsFolder, {
			{ X = -20, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(246, 208, 128), LightColor = Color3.fromRGB(218, 206, 174), Brightness = 0.85, Range = 18 },
			{ X = 20, F = 10, YawDeg = 180, WantLight = true, CoreColor = Color3.fromRGB(246, 208, 128), LightColor = Color3.fromRGB(218, 206, 174), Brightness = 0.85, Range = 18 },
			{ X = -14, F = 62, YawDeg = -30, WantLight = true, CoreColor = Palette.RelicGold, LightColor = Color3.fromRGB(246, 212, 138), Brightness = 0.88, Range = 18 },
			{ X = 36, F = 54, YawDeg = -90, WantLight = false, CoreColor = Color3.fromRGB(246, 208, 128) },
		}, 3)

		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -26, deckY - 1.5, 76, 0), Vector3.new(30, 5, 20), 4, 0.86, 0.6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"CustomEvent",
				"ALMACÉN DE RELIQUIAS",
				"Espacio reservado para futuro evento / reliquias"
			).Parent = structuresFolder
		end

	elseif preset == "Boss_ZabuzaAltar" then
		-- Pasarela corta de entrada en piedra mojada (sin pórticos ni andamios que ensucien la vista)
		local entryDeck = ZabuzaProps.BridgeDeckSection(ZabuzaLayout.ToCFrame(orig, 0, deckY, -16, 0), 28, 36, true)
		for _, desc in ipairs(entryDeck:GetDescendants()) do
			if desc:IsA("BasePart") then
				if desc.Name == "DeckSlab" then
					desc.Material = Enum.Material.Slate
					desc.Color = Palette.BossWetStone
				elseif desc.Name == "DeckSkirt" or desc.Name == "CurbLeft" or desc.Name == "CurbRight" then
					desc.Material = Enum.Material.Cobblestone
					desc.Color = Palette.BossWetStoneDark
				elseif desc.Name == "CenterStoneRunner" then
					desc.Color = Palette.BossWetStoneInner
				end
			end
		end
		entryDeck.Parent = structuresFolder
		ZabuzaProps.BridgeArchPier(ZabuzaLayout.ToCFrame(orig, 0, deckY, -16, 0), 28, dropToWater).Parent = structuresFolder

		-- Plataforma circular elevada de piedra mojada donde aparece Zabuza (centro despejado)
		local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
		ZabuzaProps.BossDais(ZabuzaLayout.ToCFrame(orig, b.X, deckY, b.F, 0), 17, ZabuzaLayout.BOSS_DAIS_HEIGHT, true).Parent = structuresFolder

		-- Charcos oscuros solo en el anillo exterior (R = 56..64) lejos del centro de pelea
		for _, pd in ipairs({
			{ -48, 42, 10.0, 6.4, 22 },
			{ 46, 44, 9.2, 6.0, -18 },
			{ -52, 104, 10.5, 6.8, -14 },
			{ 50, 106, 9.5, 6.2, 26 },
		}) do
			ZabuzaProps.SwampPuddle(ZabuzaLayout.ToCFrame(orig, pd[1], deckY, pd[2], 0), pd[3], pd[4], pd[5]).Parent = propsFolder
		end

		-- 8 pilares rotos en el borde (bajos en entrada/cámara, altos atrás/izquierda)
		local pillarSpecs = {
			{ X = -52, F = 24, H = 14, S = 1.0, Yaw = 12 },
			{ X = 52, F = 24, H = 12, S = 0.96, Yaw = -16 },
			{ X = -72, F = 58, H = 22, S = 1.08, Yaw = 28 },
			{ X = 72, F = 58, H = 14, S = 0.98, Yaw = -24 },
			{ X = -70, F = 98, H = 28, S = 1.12, Yaw = 14 },
			{ X = 70, F = 98, H = 22, S = 1.04, Yaw = -18 },
			{ X = -46, F = 134, H = 30, S = 1.16, Yaw = 8 },
			{ X = 46, F = 134, H = 26, S = 1.10, Yaw = -12 },
		}
		for _, ps in ipairs(pillarSpecs) do
			ZabuzaBiomeProps.BossBrokenPillar(ZabuzaLayout.ToCFrame(orig, ps.X, deckY, ps.F, ps.Yaw), ps.H, ps.S).Parent = structuresFolder
		end

		-- 5 cadenas enormes entre pilares del borde y ancladas hacia el agua oscura
		local function pAnchor(idx: number, yOff: number): Vector3
			local ps = pillarSpecs[idx]
			return ZabuzaLayout.ToWorld(orig, ps.X, deckY + yOff, ps.F)
		end
		ZabuzaBiomeProps.BossGiantChain(pAnchor(3, 14), pAnchor(5, 19), 7.5, 1.05).Parent = propsFolder
		ZabuzaBiomeProps.BossGiantChain(pAnchor(5, 20), pAnchor(7, 22), 7.0, 1.08).Parent = propsFolder
		ZabuzaBiomeProps.BossGiantChain(pAnchor(6, 15), pAnchor(8, 19), 6.5, 1.02).Parent = propsFolder
		ZabuzaBiomeProps.BossGiantChain(pAnchor(7, 15), ZabuzaLayout.ToWorld(orig, -92, ZabuzaLayout.WATER_Y - 1, 158), 6.0, 1.0).Parent = propsFolder
		ZabuzaBiomeProps.BossGiantChain(pAnchor(8, 14), ZabuzaLayout.ToWorld(orig, 92, ZabuzaLayout.WATER_Y - 1, 158), 6.0, 1.0).Parent = propsFolder

		-- 6 faroles ceremoniales ordenados de la entrada hacia el Torii (inician apagados)
		local lanternsFolder = Instance.new("Folder")
		lanternsFolder.Name = "BossLanterns"
		lanternsFolder.Parent = propsFolder
		for i, lp in ipairs({
			{ -34, 22 }, { 34, 22 },
			{ -62, 74 }, { 62, 74 },
			{ -36, 126 }, { 36, 126 },
		}) do
			ZabuzaBiomeProps.BossAltarLantern(ZabuzaLayout.ToCFrame(orig, lp[1], deckY, lp[2], 0), i).Parent = lanternsFolder
		end

		-- Portal de salida sellado delante del Torii partido
		local p = ZabuzaLayout.EXIT_PORTAL_LOCAL
		local exitPortal = ZabuzaProps.KimimaroExitPortal(
			ZabuzaLayout.ToCFrame(orig, p.X, deckY, p.F, 0),
			{
				Active = false,
				ArchHeight = 32,
				TargetLabel = "BOSQUE DE KIMIMARO",
				SubLabel = "SELLADO — Derrota a Zabuza",
			}
		)
		exitPortal.Parent = structuresFolder

		-- Punto focal: Gran Torii de piedra partido + Luna llena detrás
		ZabuzaBiomeProps.BossSplitTorii(ZabuzaLayout.ToCFrame(orig, 0, deckY, 152, 0), 1.0).Parent = structuresFolder
		ZabuzaBiomeProps.BossMoonBackdrop(ZabuzaLayout.ToCFrame(orig, -16, 36, 196, 0), 26).Parent = structuresFolder

		-- Niebla exterior baja y volumen de lluvia (inicia apagado; se activa al 50% de vida)
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -68, deckY - 1.5, midF, 0), Vector3.new(26, 5, 86), 4, 0.88, 0.65).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 68, deckY - 1.5, midF, 0), Vector3.new(26, 5, 86), 4, 0.88, 0.65).Parent = propsFolder
		ZabuzaBiomeProps.BossRainVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 42, midF, 0), Vector3.new(132, 6, 132)).Parent = propsFolder
	end
end

-- Genera las ofertas aleatorias de 1, 2 o 3 puertas (o 1 puerta de jefe antes de cámara 8)
function ZabuzaStage.PickBranchOffers(
	roundNum: number,
	visitedTemplates: { [string]: boolean }?,
	candidateSlots: { CandidateSlot }?,
	isBeforeBoss: boolean?,
	rng: Random?
): { ZabuzaLayout.DoorOffer }
	local slots: { CandidateSlot } = if candidateSlots and #candidateSlots > 0
		then table.clone(candidateSlots)
		else {
			{ Slot = "Skill1", Label = "Habilidad 1 (Q)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Skill2", Label = "Habilidad 2 (E)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Passive", Label = "Pasiva (F)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
			{ Slot = "Ultimate", Label = "Definitiva (R)", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
		}

	-- Prioriza habilidades no maximizadas, barajando cada grupo
	local unmaxed: { CandidateSlot } = {}
	local maxed: { CandidateSlot } = {}
	for _, s in ipairs(slots) do
		if s.IsMaxed then
			table.insert(maxed, s)
		else
			table.insert(unmaxed, s)
		end
	end
	local function shuffle<T>(arr: { T })
		for i = #arr, 2, -1 do
			local j = if rng then rng:NextInteger(1, i) else math.random(1, i)
			arr[i], arr[j] = arr[j], arr[i]
		end
	end
	shuffle(unmaxed)
	shuffle(maxed)

	local orderedSlots: { CandidateSlot } = {}
	for _, s in ipairs(unmaxed) do
		table.insert(orderedSlots, s)
	end
	for _, s in ipairs(maxed) do
		table.insert(orderedSlots, s)
	end

	local offers: { ZabuzaLayout.DoorOffer } = {}
	local visited = visitedTemplates or {}

	-- Si estamos en la antesala 7 (o marcada como previa al jefe), siempre hay 1 puerta hacia Zabuza
	if isBeforeBoss or roundNum >= ZabuzaLayout.TOTAL_ANTECHAMBERS then
		local chosenSlot = orderedSlots[1]
		local meta = ZabuzaLayout.SlotMeta[chosenSlot.Slot]
		local bossDef = ZabuzaLayout.Templates[ZabuzaLayout.BOSS_TEMPLATE_ID]
		table.insert(offers, {
			DoorIndex = 2,
			Slot = chosenSlot.Slot,
			Title = chosenSlot.Label,
			SubTitle = chosenSlot.SubLabel or "Al pasar esta puerta: +1 Nivel",
			TargetTemplateId = bossDef.Id,
			TargetCategory = "Boss",
			TargetDisplayName = bossDef.DisplayName,
			EventKind = nil,
			AccentColor = meta.Color,
		})
		return offers
	end

	local doorCount = ZabuzaLayout.RollDoorCount(roundNum, rng)
	local bayIndices = ZabuzaLayout.GetActiveDoorBayIndices(doorCount, rng)
	local usedTemplates: { [string]: boolean } = {}
	for k, v in pairs(visited) do
		usedTemplates[k] = v
	end

	-- Probabilidad orgánica de ofrecer una cámara de evento vacía entre las opciones
	local eventOffered = false
	for idx, bayIndex in ipairs(bayIndices) do
		local chosenSlot = orderedSlots[((idx - 1) % #orderedSlots) + 1]
		local meta = ZabuzaLayout.SlotMeta[chosenSlot.Slot]

		local roll = if rng then rng:NextNumber() else math.random()
		local makeEvent = false
		if not eventOffered then
			if doorCount >= 2 and idx == #bayIndices and (roundNum == 2 or roundNum == 4 or roll < 0.55) then
				makeEvent = true
			elseif doorCount == 1 and roundNum >= 2 and roundNum <= 6 and roll < 0.22 then
				makeEvent = true
			end
		end

		local category: ZabuzaLayout.ChamberCategory = if makeEvent then "Event" else "Combat"
		if makeEvent then
			eventOffered = true
		end

		local targetId = ZabuzaLayout.PickTemplateId(category, usedTemplates, rng)
		usedTemplates[targetId] = true
		local targetDef = ZabuzaLayout.Templates[targetId]

		table.insert(offers, {
			DoorIndex = bayIndex,
			Slot = chosenSlot.Slot,
			Title = chosenSlot.Label,
			SubTitle = chosenSlot.SubLabel or "Al pasar esta puerta: +1 Nivel",
			TargetTemplateId = targetDef.Id,
			TargetCategory = targetDef.Category,
			TargetDisplayName = targetDef.DisplayName,
			EventKind = targetDef.EventKind,
			AccentColor = meta.Color,
		})
	end

	return offers
end

-- Construye el modelo completo de una cámara fuera del DataModel
local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = ZabuzaLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en ZabuzaLayout: " .. tostring(templateId))

	local chamberModel = Instance.new("Model")
	chamberModel.Name = "ActiveChamber"
	chamberModel:SetAttribute("TemplateId", z.Id)
	chamberModel:SetAttribute("DisplayName", z.DisplayName)
	chamberModel:SetAttribute("Category", z.Category)
	chamberModel:SetAttribute("EventKind", z.EventKind or "")
	chamberModel:SetAttribute("ChamberNumber", roundNum)
	chamberModel:SetAttribute("BoundsCenter", ZabuzaLayout.ToWorld(orig, z.CenterX, ZabuzaLayout.DECK_Y, z.CenterF))
	chamberModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 60, z.MaxF - z.MinF))
	chamberModel.WorldPivot = ZabuzaLayout.ToCFrame(orig, z.CenterX, ZabuzaLayout.DECK_Y, z.CenterF, 0)

	local structuresFolder = Instance.new("Folder")
	structuresFolder.Name = "Structures"

	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"

	local boundsFolder = Instance.new("Folder")
	boundsFolder.Name = "Bounds"

	local markersFolder = Instance.new("Folder")
	markersFolder.Name = "Markers"

	local doorsFolder = Instance.new("Folder")
	doorsFolder.Name = "Doors"

	populateZoneGeometry(orig, z, structuresFolder, propsFolder, createSpawnLocation)
	buildZoneBounds(orig, z, boundsFolder)
	buildZoneMarkers(orig, z, markersFolder)

	structuresFolder.Parent = chamberModel
	propsFolder.Parent = chamberModel
	boundsFolder.Parent = chamberModel
	markersFolder.Parent = chamberModel
	doorsFolder.Parent = chamberModel

	return chamberModel
end

-- Carga (intercambia atómicamente) una cámara en el escenario ya construido sin reconstruir el mar base
function ZabuzaStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	-- Limpiar watchers de jefe y Terrain de la sala anterior antes de construir la nueva
	clearBossWatchers(stage)
	clearChamberTerrain(stage, orig)

	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)

	local old = stage:FindFirstChild("ActiveChamber")
	if old then
		old:Destroy()
	end
	stageDoorOffers[stage] = {}

	local zoneDef = ZabuzaLayout.Templates[templateId]
	if zoneDef then
		buildChamberSwampTerrain(stage, orig, zoneDef)
	end

	local bossRound = ZabuzaLayout.BOSS_ROUND
	local isBossRoom = (roundNum >= bossRound)
	local isBeforeBoss = (not isBossRoom) and (roundNum >= bossRound - 1)

	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	stage:SetAttribute("BossRound", bossRound)
	stage:SetAttribute("IsBossRoom", isBossRoom)
	stage:SetAttribute("IsBeforeBoss", isBeforeBoss)
	stage:SetAttribute("BossAtmosphereDensity", ZabuzaLayout.LightingPresets.ZabuzaBossMist.AtmosphereDensity)
	ZabuzaStage.ApplyZoneLighting(templateId)

	if zoneDef then
		ZabuzaHazards.StartForChamber(stage, newChamber, zoneDef)
		ZabuzaObjects.SpawnForChamber(stage, newChamber, zoneDef)
	end

	if templateId == ZabuzaLayout.BOSS_TEMPLATE_ID then
		ZabuzaStage.SetBossFightPhase(stage, "Intro", false)
		-- Observador pasivo en ActiveEnemies (solo lectura) para enlazar automáticamente si Zabuza aparece allí
		local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
		if enemiesFolder then
			local conns = bossWatchConns[stage] or {}
			bossWatchConns[stage] = conns
			local function tryAttach(child: Instance)
				if child:IsA("Model") then
					local lower = string.lower(child.Name)
					local isBossAttr = child:GetAttribute("IsBoss") == true or child:GetAttribute("BossId") == "Zabuza"
					if isBossAttr or string.find(lower, "zabuza", 1, true) ~= nil then
						ZabuzaStage.AttachBossHealthWatcher(stage, child)
					end
				end
			end
			for _, existing in ipairs(enemiesFolder:GetChildren()) do
				tryAttach(existing)
			end
			table.insert(conns, enemiesFolder.ChildAdded:Connect(tryAttach))
		end
	else
		stage:SetAttribute("BossFightState", "")
	end

	return newChamber
end

-- Coloca las 1, 2 o 3 puertas (y sella las bahías sobrantes) dentro de la cámara activa
function ZabuzaStage.SetupBranchDoors(stage: Model, doorOffers: { ZabuzaLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber")
	if not chamber then
		return
	end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then ZabuzaLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then
		return
	end

	local orig = stage:GetPivot().Position
	local deckY = ZabuzaLayout.DECK_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then
		doorsFolder = Instance.new("Folder")
		doorsFolder.Name = "Doors"
		doorsFolder.Parent = chamber
	end
	doorsFolder:ClearAllChildren()

	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, child in ipairs(boundsFolder:GetChildren()) do
			if string.sub(child.Name, 1, 14) == "ZoneGate_Exit_" then
				child:Destroy()
			end
		end
	end

	-- Mapea cada oferta a su bahía física (1..3)
	local offerByBay: { [number]: ZabuzaLayout.DoorOffer } = {}
	for _, offer in ipairs(doorOffers) do
		offerByBay[offer.DoorIndex] = offer
	end
	stageDoorOffers[stage] = table.clone(doorOffers)
	chamber:SetAttribute("DoorCount", #doorOffers)

	for _, bay in ipairs(z.DoorBays) do
		local bayY = deckY + (bay.ElevatedY or 0)
		local bayCf = ZabuzaLayout.ToCFrame(orig, bay.X, bayY, bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]

		if offer then
			-- Si la bahía está elevada (ej. escalón central de Combat_AndamiosAlameda), añade plinto sólido
			if bay.ElevatedY and bay.ElevatedY > 0 then
				local step = makePart(Vector3.new(bay.Width + 6, bay.ElevatedY, 7), ZabuzaLayout.ToCFrame(orig, bay.X, deckY + bay.ElevatedY * 0.5, bay.F + 1.2, bay.YawDeg), {
					Name = "DoorStepPlinth_" .. tostring(bay.Index),
					Material = Enum.Material.Cobblestone,
					Color = Palette.StoneSlabDark,
				})
				step.Parent = doorsFolder
			end

			local gateStyle: ZabuzaLayout.GateStyle = if offer.TargetCategory == "Boss"
				then "BossZabuza"
				elseif offer.TargetCategory == "Event" then "Event"
				else "Combat"

			local gate = ZabuzaProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index,
				OpeningWidth = bay.Width,
				Style = gateStyle,
				UpgradeSlot = offer.Slot,
				Title = offer.Title,
				SubTitle = offer.SubTitle,
				DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor,
				Locked = locked,
			})
			gate.Parent = doorsFolder

			-- Puente conector / pasillo corto vía módulo compartido ZabuzaSharedEnv
			local dropToWater = bayY - ZabuzaLayout.WATER_Y
			local bridgeSpan = ZabuzaSharedEnv.BuildExitCorridor(bayCf, bay.Width + 6, dropToWater, offer.AccentColor, z.VisualPreset)
			bridgeSpan.Name = "DoorBridge_" .. tostring(bay.Index)
			bridgeSpan.Parent = doorsFolder

			-- Colisionador de puerta bloqueada dentro de Bounds
			if boundsFolder then
				local gateBlocker = makePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index),
					Transparency = 1,
					CanCollide = locked,
					CanQuery = false,
					CanTouch = false,
					CastShadow = false,
				})
				gateBlocker:SetAttribute("DoorIndex", bay.Index)
				CollectionService:AddTag(gateBlocker, "ZabuzaZoneGate")
				gateBlocker.Parent = boundsFolder
			end
		else
			-- Bahía no usada: cierre arquitectónico limpio (madera y cuerdas en salas pre-jefe)
			local useRope = (z.VisualPreset ~= "Boss_ZabuzaAltar")
			ZabuzaProps.ClosedBayWall(bayCf, bay.Width, useRope).Parent = doorsFolder
		end
	end

	-- Si se construyó abierta/instantánea, asegura coherencia de estados
	ZabuzaStage.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

-- Anima apertura/cierre de las hojas corredizas de una puerta
local function applyBranchDoorState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local abilityColor = (gateModel:GetAttribute("AccentColor") :: Color3?) or Palette.SealOpen
	local activeColor = if locked then Palette.SealSealed else abilityColor

	local barrier = gateModel:FindFirstChild("SealBarrier")
	if barrier and barrier:IsA("BasePart") then
		barrier.CanCollide = locked
		barrier.Transparency = if locked then 0.48 else 1
	end

	local threshold = gateModel:FindFirstChild("ThresholdGlow")
	if threshold and threshold:IsA("BasePart") then
		threshold.Transparency = if locked then 1 else 0.5
	end

	local band = gateModel:FindFirstChild("AbilityColorBand")
	if band and band:IsA("BasePart") then
		band.Transparency = if locked then 0.35 else 0.04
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
		-- Los faroles nuevos (DoorWarmLantern / BossPortalBlueLantern) conservan su color cálido o azul fijo.
		if child:IsA("BasePart") and child.Name == "SealLantern" then
			child.Color = activeColor
			local light = child:FindFirstChildOfClass("PointLight")
			if light then
				light.Color = activeColor
			end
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
					local tween = TweenService:Create(
						alphaVal,
						TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Value = 1 }
					)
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

-- Bloquea o desbloquea todas las puertas activas de la cámara actual
function ZabuzaStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?)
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

-- Devuelve los triggers y prompts de las puertas activas para conectarlos en GameServer / Preview
function ZabuzaStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle }
	local handles: { DoorTriggerHandle } = {}
	local chamber = stage:FindFirstChild("ActiveChamber")
	local doorsFolder = if chamber then chamber:FindFirstChild("Doors") else nil
	local offers = stageDoorOffers[stage] or {}
	local offerByBay: { [number]: ZabuzaLayout.DoorOffer } = {}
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

-- Construye el escenario base de Zabuza (mar + fondo lejano + cámara inicial)
function ZabuzaStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or ZabuzaLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		ZabuzaLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		ZabuzaLayout.USE_HUNYUAN_MESHES = false
	end

	ZabuzaStage.Clear(orig)
	if shouldApplyLighting then
		ZabuzaStage.ApplyLighting()
	end
	ZabuzaStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "ZabuzaStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Destroying:Once(function()
		clearChamberTerrain(stage, orig)
	end)
	stage.Parent = workspace

	local initialTemplateId = (options and options.InitialTemplateId) or ZabuzaLayout.DEFAULT_START_TEMPLATE_ID
	if not ZabuzaLayout.Templates[initialTemplateId] then
		initialTemplateId = ZabuzaLayout.DEFAULT_START_TEMPLATE_ID
	end
	ZabuzaStage.LoadChamber(stage, initialTemplateId, 1, createSpawnLocation)

	return stage
end

-- Helpers de consulta del estado activo
function ZabuzaStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	if typeof(id) == "string" and ZabuzaLayout.Templates[id] then
		return id
	end
	return ZabuzaLayout.DEFAULT_START_TEMPLATE_ID
end

function ZabuzaStage.GetActiveZoneDef(stage: Model): ZabuzaLayout.ZoneDef
	local id = ZabuzaStage.GetActiveTemplateId(stage)
	return ZabuzaLayout.Templates[id]
end

function ZabuzaStage.IsActiveEventChamber(stage: Model): boolean
	return ZabuzaStage.GetActiveZoneDef(stage).Category == "Event"
end

function ZabuzaStage.GetActiveEventLabel(stage: Model): string?
	local z = ZabuzaStage.GetActiveZoneDef(stage)
	if z.Category ~= "Event" then
		return nil
	end
	return z.EventDescription or z.DisplayName
end

function ZabuzaStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position
	local z = ZabuzaStage.GetActiveZoneDef(stage)
	return ZabuzaLayout.ToWorld(orig, 0, ZabuzaLayout.DECK_Y + 3, z.EntryF)
end

function ZabuzaStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position
	local z = ZabuzaStage.GetActiveZoneDef(stage)
	local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = ZabuzaLayout.EXIT_PORTAL_LOCAL
			exitPos = ZabuzaLayout.ToWorld(orig, p.X, ZabuzaLayout.DECK_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = stageDoorOffers[stage]
			local targetBay: ZabuzaLayout.DoorBayDef? = nil
			if offers and #offers > 0 then
				for _, b in ipairs(z.DoorBays) do
					if b.Index == offers[1].DoorIndex then
						targetBay = b
						break
					end
				end
			end
			local bay = targetBay or z.DoorBays[2] or z.DoorBays[1]
			local bayCf = ZabuzaLayout.ToCFrame(orig, bay.X, ZabuzaLayout.DECK_Y + 4, bay.F, bay.YawDeg)
			exitPos = (bayCf * CFrame.new(0, 0, 2)).Position
		end
	end
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = ZabuzaLayout.ToWorld(orig, z.CenterX, ZabuzaLayout.DECK_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

-- API compatible con NarutoArcRegistry / llamadas estándar
function ZabuzaStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #ZabuzaStage.ROUND_ZONES)
	return ZabuzaStage.ROUND_ZONES[idx]
end

function ZabuzaStage.GetZoneDef(zoneId: string): ZabuzaLayout.ZoneDef?
	return ZabuzaLayout.Templates[zoneId] or ZabuzaLayout.Templates[ZabuzaLayout.DEFAULT_START_TEMPLATE_ID]
end

function ZabuzaStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Templates[zoneId]
	local entryF = if z then z.EntryF else 16
	return ZabuzaLayout.ToWorld(orig, 0, ZabuzaLayout.DECK_Y + 3, entryF)
end

function ZabuzaStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Templates[zoneId] or ZabuzaLayout.Templates[ZabuzaLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then
		local p = ZabuzaLayout.EXIT_PORTAL_LOCAL
		exitPos = ZabuzaLayout.ToWorld(orig, p.X, ZabuzaLayout.DECK_Y + 5, p.F)
	end
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = ZabuzaLayout.ToWorld(orig, z.CenterX, ZabuzaLayout.DECK_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

function ZabuzaStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}
	local chamber = stage:FindFirstChild("ActiveChamber")
	local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then
		for _, child in ipairs(markers:GetChildren()) do
			if child:IsA("BasePart") and string.sub(child.Name, 1, 11) == "EnemySpawn_" then
				table.insert(spawns, child.Position + Vector3.new(0, 1, 0))
			end
		end
	end
	if #spawns == 0 then
		table.insert(spawns, ZabuzaStage.GetActiveZoneBounds(stage, false).Center)
	end
	return spawns
end

function ZabuzaStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber")
	local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
	return ZabuzaLayout.ToWorld(orig, b.X, ZabuzaLayout.DECK_Y + ZabuzaLayout.BOSS_DAIS_HEIGHT + 1, b.F)
end

function ZabuzaStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart?
	local handles = ZabuzaStage.GetDoorTriggers(stage)
	if #handles > 0 then
		return handles[1].Trigger
	end
	return nil
end

function ZabuzaStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?)
	ZabuzaStage.SetBranchDoorsLocked(stage, lockExit, instant)
end

function ZabuzaStage.IsEventChamber(zoneId: string): boolean
	local z = ZabuzaLayout.Templates[zoneId]
	return z ~= nil and z.Category == "Event"
end

function ZabuzaStage.GetExitPortal(stage: Model): Model?
	local chamber = stage:FindFirstChild("ActiveChamber")
	local structures = if chamber then chamber:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("KimimaroExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function ZabuzaStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = ZabuzaStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("KimimaroPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function getBossLanterns(stage: Model): { Model }
	local chamber = stage:FindFirstChild("ActiveChamber")
	local props = if chamber then chamber:FindFirstChild("Props") else nil
	local folder = if props then props:FindFirstChild("BossLanterns") else nil
	local list: { Model } = {}
	if not folder then
		return list
	end
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and string.sub(child.Name, 1, 17) == "BossAltarLantern_" then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		local oa = (a:GetAttribute("LanternOrder") :: number?) or 0
		local ob = (b:GetAttribute("LanternOrder") :: number?) or 0
		return oa < ob
	end)
	return list
end

local function setBossLanternVisual(lantern: Model, color: Color3, trans: number, lightEnabled: boolean, brightness: number, range: number, instant: boolean?)
	local core = lantern:FindFirstChild("LanternCore")
	if not core or not core:IsA("BasePart") then
		return
	end
	local light = core:FindFirstChild("BossLanternLight")
	if instant then
		core.Color = color
		core.Transparency = trans
		if light and light:IsA("PointLight") then
			light.Color = color
			light.Brightness = brightness
			light.Range = range
			light.Enabled = lightEnabled
		end
	else
		TweenService:Create(core, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Color = color,
			Transparency = trans,
		}):Play()
		if light and light:IsA("PointLight") then
			light.Color = color
			light.Range = range
			if lightEnabled then
				light.Enabled = true
				TweenService:Create(light, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = brightness,
				}):Play()
			else
				local tw = TweenService:Create(light, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
				})
				tw:Play()
				tw.Completed:Once(function()
					if light.Parent and light.Brightness <= 0.02 then
						light.Enabled = false
					end
				end)
			end
		end
	end
end

local function setBossRainEnabled(stage: Model, enabled: boolean)
	local chamber = stage:FindFirstChild("ActiveChamber")
	local props = if chamber then chamber:FindFirstChild("Props") else nil
	local rainVol = if props then props:FindFirstChild("BossRainVolume") else nil
	local emitter = if rainVol then rainVol:FindFirstChild("BossRainEmitter", true) else nil
	if emitter and emitter:IsA("ParticleEmitter") then
		emitter.Enabled = enabled
	end
end

local bossSyncingPortal = false

function ZabuzaStage.SetBossFightPhase(stage: Model, phase: "Reset" | "Intro" | "Phase1" | "Phase2" | "Victory", instant: boolean?)
	bossSequenceTokens[stage] = (bossSequenceTokens[stage] or 0) + 1
	local token = bossSequenceTokens[stage]
	stage:SetAttribute("BossFightState", phase)

	local lanterns = getBossLanterns(stage)
	if phase == "Reset" then
		for _, l in ipairs(lanterns) do
			setBossLanternVisual(l, Palette.BossLanternDormant, 0.72, false, 0, 28, true)
		end
		setBossRainEnabled(stage, false)
		stage:SetAttribute("BossAtmosphereDensity", ZabuzaLayout.LightingPresets.ZabuzaBossMist.AtmosphereDensity)
		if not bossSyncingPortal then
			bossSyncingPortal = true
			ZabuzaStage.SetExitPortalActive(stage, false, true)
			bossSyncingPortal = false
		end
	elseif phase == "Intro" then
		setBossRainEnabled(stage, false)
		stage:SetAttribute("BossAtmosphereDensity", ZabuzaLayout.LightingPresets.ZabuzaBossMist.AtmosphereDensity)
		if instant then
			for _, l in ipairs(lanterns) do
				setBossLanternVisual(l, Palette.BossLanternWarm, 0.14, true, 1.15, 28, true)
			end
			stage:SetAttribute("BossFightState", "Phase1")
		else
			for _, l in ipairs(lanterns) do
				setBossLanternVisual(l, Palette.BossLanternDormant, 0.72, false, 0, 28, true)
			end
			task.spawn(function()
				for _, l in ipairs(lanterns) do
					if bossSequenceTokens[stage] ~= token or not stage.Parent then
						return
					end
					setBossLanternVisual(l, Palette.BossLanternWarm, 0.14, true, 1.15, 28, false)
					task.wait(0.38)
				end
				if bossSequenceTokens[stage] == token and stage.Parent then
					stage:SetAttribute("BossFightState", "Phase1")
				end
			end)
		end
	elseif phase == "Phase1" then
		setBossRainEnabled(stage, false)
		stage:SetAttribute("BossAtmosphereDensity", ZabuzaLayout.LightingPresets.ZabuzaBossMist.AtmosphereDensity)
		for _, l in ipairs(lanterns) do
			setBossLanternVisual(l, Palette.BossLanternWarm, 0.14, true, 1.15, 28, instant)
		end
	elseif phase == "Phase2" then
		setBossRainEnabled(stage, true)
		stage:SetAttribute("BossAtmosphereDensity", 0.59)
		for _, l in ipairs(lanterns) do
			setBossLanternVisual(l, Palette.BossLanternBlue, 0.12, true, 1.35, 30, instant)
		end
	elseif phase == "Victory" then
		setBossRainEnabled(stage, false)
		stage:SetAttribute("BossAtmosphereDensity", 0.22)
		for _, l in ipairs(lanterns) do
			setBossLanternVisual(l, Palette.BossLanternVictory, 0.18, true, 1.15, 28, instant)
		end
		if not bossSyncingPortal then
			bossSyncingPortal = true
			ZabuzaStage.SetExitPortalActive(stage, true, instant)
			bossSyncingPortal = false
		end
	end
end

function ZabuzaStage.ResetBossEncounter(stage: Model, _instant: boolean?)
	clearBossWatchers(stage)
	ZabuzaHazards.StopAll(stage)
	ZabuzaStage.SetBossFightPhase(stage, "Reset", true)
end

-- Observa en modo SOLO LECTURA la vida del jefe para activar Fase 2 (50% HP) y Victoria (Died)
function ZabuzaStage.AttachBossHealthWatcher(stage: Model, bossModel: Model)
	local watched = bossWatchedModels[stage]
	if not watched then
		watched = {}
		bossWatchedModels[stage] = watched
	end
	if watched[bossModel] then
		return
	end
	watched[bossModel] = true

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local conns = bossWatchConns[stage]
	if not conns then
		conns = {}
		bossWatchConns[stage] = conns
	end

	local phase2Triggered = false
	local function checkHealth()
		if phase2Triggered or not stage.Parent then
			return
		end
		if hum.Health > 0 and hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth) <= 0.5 then
			phase2Triggered = true
			ZabuzaStage.SetBossFightPhase(stage, "Phase2", false)
		end
	end
	table.insert(conns, hum.HealthChanged:Connect(checkHealth))
	table.insert(conns, hum.Died:Once(function()
		if stage.Parent then
			ZabuzaStage.SetBossFightPhase(stage, "Victory", false)
		end
	end))
	checkHealth()
end

-- Activa o desactiva el portal 3D detrás de Zabuza
function ZabuzaStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = ZabuzaStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	if active and not bossSyncingPortal and stage:GetAttribute("ActiveTemplateId") == ZabuzaLayout.BOSS_TEMPLATE_ID and stage:GetAttribute("BossFightState") ~= "Victory" then
		bossSyncingPortal = true
		ZabuzaStage.SetBossFightPhase(stage, "Victory", instant)
		bossSyncingPortal = false
	end

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalCyan else Palette.PortalDormant
		local targetTransparency = if active then 0.2 else 0.86
		if instant then
			core.Color = targetColor
			core.Transparency = targetTransparency
		else
			TweenService:Create(
				core,
				TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Color = targetColor, Transparency = targetTransparency }
			):Play()
		end

		local light = core:FindFirstChild("PortalLight")
		if light and light:IsA("PointLight") then
			light.Enabled = active
			light.Brightness = if active then 4.5 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 42 else 0
			if active then
				particles:Emit(28)
			end
		end

		local prompt = core:FindFirstChild("KimimaroPortalPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.56 else 1
		if instant then
			ring.Transparency = targetT
		else
			TweenService:Create(
				ring,
				TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Transparency = targetT }
			):Play()
		end
	end

	local trigger = portal:FindFirstChild("KimimaroPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalWhite else Color3.fromRGB(185, 200, 210)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Zabuza"
			statusLbl.TextColor3 = if active then Palette.PortalCyan else Color3.fromRGB(255, 146, 118)
		end
	end
end

-- Enlaza automáticamente la vida y derrota de Zabuza con las fases del altar y el portal
function ZabuzaStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	ZabuzaStage.SetExitPortalActive(stage, false, true)
	ZabuzaStage.AttachBossHealthWatcher(stage, bossModel)

	if onEnterPortal then
		local portal = ZabuzaStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("KimimaroPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return ZabuzaStage
