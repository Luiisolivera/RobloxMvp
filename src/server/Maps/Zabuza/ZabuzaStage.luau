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
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaProps = require(script.Parent:WaitForChild("ZabuzaProps"))
local ZabuzaHazards = require(script.Parent:WaitForChild("ZabuzaHazards"))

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

-- Limpia el modelo ZabuzaStage previo, efectos de iluminación y Terrain por bloques
function ZabuzaStage.Clear(origin: Vector3?)
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("ZabuzaStage")
	if existing then
		if existing:IsA("Model") then
			ZabuzaHazards.StopAll(existing)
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

-- Aplica iluminación costera cinematográfica y clara para la Tierra de las Olas
function ZabuzaStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 16.3
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 2.35
	Lighting.Ambient = Color3.fromRGB(108, 118, 134)
	Lighting.OutdoorAmbient = Color3.fromRGB(154, 168, 184)
	Lighting.ExposureCompensation = 0.12
	Lighting.EnvironmentDiffuseScale = 0.78
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.ShadowSoftness = 0.22

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.08
	atmosphere.Color = Color3.fromRGB(196, 218, 232)
	atmosphere.Decay = Color3.fromRGB(142, 164, 184)
	atmosphere.Glare = 0.30
	atmosphere.Haze = 1.25

	local cc = Lighting:FindFirstChild("ZabuzaColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ZabuzaColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.06
	cc.Contrast = 0.11
	cc.TintColor = Color3.fromRGB(246, 248, 255)

	local bloom = Lighting:FindFirstChild("ZabuzaBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "ZabuzaBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.38
	bloom.Size = 20
	bloom.Threshold = 1.15

	local sunRays = Lighting:FindFirstChild("ZabuzaSunRays") :: SunRaysEffect?
	if not sunRays then
		sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "ZabuzaSunRays"
		sunRays.Parent = Lighting
	end
	sunRays.Intensity = 0.12
	sunRays.Spread = 0.65

	local clouds = workspace.Terrain:FindFirstChild("ZabuzaClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "ZabuzaClouds"
	end
	clouds.Cover = 0.56
	clouds.Density = 0.38
	clouds.Color = Color3.fromRGB(236, 242, 248)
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
		atmosphere.Density = profile.AtmosphereDensity
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end

	local clouds = workspace.Terrain:FindFirstChild("ZabuzaClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye el mar continuo y acantilados lejanos UNA sola vez alrededor de Origin
function ZabuzaStage.BuildTerrain(origin: Vector3?)
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	local waterY = ZabuzaLayout.WATER_Y

	terrain.WaterColor = Palette.SeaWater
	terrain.WaterReflectance = 0.65
	terrain.WaterTransparency = 0.42
	terrain.WaterWaveSize = 0.14
	terrain.WaterWaveSpeed = 8

	terrain:SetMaterialColor(Enum.Material.Grass, Palette.CoastGrass)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CoastCliff)

	local chunk = 360
	for fStart = -220, 420, chunk do
		local fEnd = math.min(420, fStart + chunk)
		fillTerrainBlock(orig, -440, 440, waterY - 12, waterY, fStart, fEnd, Enum.Material.Water)
		task.wait()
	end

	-- Acantilados costeros lejanos a la izquierda (-X) fieles a ZABUZA1.jpg
	fillTerrainBlock(orig, -420, -210, waterY - 6, waterY + 26, -60, 320, Enum.Material.Rock)
	fillTerrainBlock(orig, -420, -225, waterY + 26, waterY + 34, -40, 290, Enum.Material.Grass)
	task.wait()
end

-- Fondo lejano persistente sobre el horizonte (puentes rotos y niebla lejana)
local function buildSeaBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "SeaBackdrop"
	local deckY = ZabuzaLayout.DECK_Y

	ZabuzaProps.DistantBridgeSpan(ZabuzaLayout.ToCFrame(orig, -165, deckY + 2, 235, 22), 145).Parent = folder
	ZabuzaProps.DistantBridgeSpan(ZabuzaLayout.ToCFrame(orig, 185, deckY - 1, 250, -18), 130).Parent = folder
	ZabuzaProps.DistantBridgeSpan(ZabuzaLayout.ToCFrame(orig, -175, deckY - 2, -95, -15), 110).Parent = folder
	ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -125, deckY + 6, 175, 0), Vector3.new(120, 14, 150), 8).Parent = folder
	ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 125, deckY + 6, 175, 0), Vector3.new(120, 14, 150), 8).Parent = folder
	return folder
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
	damageRight: boolean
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
				ZabuzaProps.StoneBalusterRailing(
					ZabuzaLayout.ToCFrame(orig, xPos, deckY, cursorF + gapLen * 0.5, 0),
					gapLen,
					damaged
				).Parent = structuresFolder
			end
			cursorF = bay.F + bay.Width * 0.5 + 1.2
		end
		local endLen = (z.MaxF - 1) - cursorF
		if endLen > 3 then
			ZabuzaProps.StoneBalusterRailing(
				ZabuzaLayout.ToCFrame(orig, xPos, deckY, cursorF + endLen * 0.5, 0),
				endLen,
				damaged
			).Parent = structuresFolder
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
			ZabuzaProps.StoneBalusterRailing(
				ZabuzaLayout.ToCFrame(orig, cursorX + gapW * 0.5, deckY, z.MaxF + 0.6, 90),
				gapW,
				false
			).Parent = structuresFolder
		end
		cursorX = bay.X + bay.Width * 0.5 + 1.2
	end
	local rightGap = z.MaxX - cursorX
	if rightGap > 3 then
		ZabuzaProps.StoneBalusterRailing(
			ZabuzaLayout.ToCFrame(orig, cursorX + rightGap * 0.5, deckY, z.MaxF + 0.6, 90),
			rightGap,
			false
		).Parent = structuresFolder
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
		ZabuzaProps.CircularBridgeDeck(
			ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0),
			z.Radius,
			dropToWater,
			(z.EntryWidth or 22) * 0.5,
			skipArcs,
			true
		).Parent = structuresFolder
	else
		ZabuzaProps.BridgeDeckWithHoles(
			ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0),
			width + 4,
			length + 2,
			ZabuzaHazards.GetLocalDeckHoles(z),
			true
		).Parent = structuresFolder
		ZabuzaProps.BridgeArchPier(ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0), width + 4, dropToWater).Parent = structuresFolder

		local damagedSides = (preset == "Combat_MuelleBastion" or preset == "Combat_RuinaQuebrada")
		ZabuzaProps.StoneBalusterRailing(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MinF - 0.6, 90), width - 2, false).Parent = structuresFolder
		addRectWallRailings(orig, z, structuresFolder, damagedSides, preset == "Combat_RuinaQuebrada")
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
		-- Bastión amplio de obra (ZABUZA1.jpg)
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 6.5, deckY - 3, midF - 14, 0), 19, 2).Parent = propsFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MaxX + 6.5, deckY - 3, midF - 12, 0), 19, 2).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, midF + 16, -145), 1.05).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 10, deckY, midF + 22, -35), 0.94).Parent = propsFolder
		ZabuzaProps.TimberPlankBarrier(ZabuzaLayout.ToCFrame(orig, z.MinX + 11, deckY, midF - 24, 18), 11).Parent = propsFolder
		ZabuzaProps.TimberPlankBarrier(ZabuzaLayout.ToCFrame(orig, z.MaxX - 11, deckY, midF - 18, -16), 10).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MinX + 16, deckY, midF + 24, 12), true).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MaxX - 15, deckY, midF - 26, -22), true).Parent = propsFolder
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, z.MaxX - 14, deckY, midF - 4, 8), 1.15).Parent = propsFolder
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, z.MinX + 16, deckY, midF + 28, 86)).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -70, deckY + 5, midF, 0), Vector3.new(36, 12, length + 20), 7).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 70, deckY + 5, midF, 0), Vector3.new(36, 12, length + 20), 7).Parent = propsFolder

	elseif preset == "Combat_AndamiosAlameda" then
		-- Pasarela estrecha y larga con 3 pórticos monumentales (ZABUSA2.jpg)
		for _, pf in ipairs({ 28, 70, 112 }) do
			ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, pf, 0), z.MaxX - 1.5, 34).Parent = structuresFolder
		end
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 8, deckY - 2, 48, 0), 26, 3).Parent = propsFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MaxX + 8, deckY - 2, 92, 0), 26, 3).Parent = propsFolder
		local stake = ZabuzaProps.PropMesh("37_wooden_stake_barricade", ZabuzaLayout.ToCFrame(orig, 18, deckY, 54, -22), 5.0, nil, true)
		if stake then stake.Parent = propsFolder end
		for _, lf in ipairs({ 24, 70, 116 }) do
			local toroL = ZabuzaProps.PropMesh("43_stone_lantern_toro", ZabuzaLayout.ToCFrame(orig, z.MinX + 4.5, deckY, lf, 0), 7.8)
			if toroL then toroL.Parent = propsFolder end
			local toroR = ZabuzaProps.PropMesh("43_stone_lantern_toro", ZabuzaLayout.ToCFrame(orig, z.MaxX - 4.5, deckY, lf, 0), 7.8)
			if toroR then toroR.Parent = propsFolder end
		end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 6, midF, 0), Vector3.new(width + 36, 12, length), 10).Parent = propsFolder

	elseif preset == "Combat_PatioCarga" then
		-- Gran patio de carga costero (142 x 116, el combate más amplio)
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 12, deckY, 26, 40), 1.15).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 12, deckY, 48, -135), 1.22).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 16, deckY, 88, 120), 1.0).Parent = propsFolder
		local watch = ZabuzaProps.PropMesh("11_watchtower_base", ZabuzaLayout.ToCFrame(orig, z.MaxX - 14, deckY, 92, -30), 22, 18, true)
		if watch then watch.Parent = structuresFolder end
		-- Islas tácticas asimétricas de carga
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, -32, deckY, 48, -12), 1.3).Parent = propsFolder
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, 32, deckY, 68, 18), 1.2).Parent = propsFolder
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, -26, deckY, 84, 82)).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, 28, deckY, 32, -8), true).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, -44, deckY, 66, 22), true).Parent = propsFolder
		local cart = ZabuzaProps.PropMesh("30_wooden_cart_empty", ZabuzaLayout.ToCFrame(orig, 46, deckY, 52, -45), 6.2, nil, true)
		if cart then cart.Parent = propsFolder end
		local sand = ZabuzaProps.PropMesh("36_sandbag_barricade", ZabuzaLayout.ToCFrame(orig, 0, deckY, 60, 0), 3.6, 12, true)
		if sand then sand.Parent = propsFolder end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -82, deckY + 5, midF, 0), Vector3.new(32, 12, length + 20), 8).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 82, deckY + 5, midF, 0), Vector3.new(32, 12, length + 20), 8).Parent = propsFolder

	elseif preset == "Combat_RotondaPilares" then
		-- Rotonda circular monumental con 6 columnas altas (enteras y quebradas) y braseros cian
		local r = (z.Radius or 64) - 8
		for i = 1, 6 do
			local ang = math.rad(55 + (i - 1) * 50) -- evita tapar entrada sur y abanico norte
			local px = math.cos(ang) * r
			local pf = midF + math.sin(ang) * r
			if pf < 104 then
				ZabuzaProps.TallColonnadePillar(ZabuzaLayout.ToCFrame(orig, px, deckY, pf, math.deg(ang)), 26, i % 2 == 0).Parent = structuresFolder
			end
		end
		for _, off in ipairs({ { -24, 34 }, { 24, 34 }, { -28, 92 }, { 28, 92 } }) do
			ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, off[1], deckY, off[2], 0)).Parent = propsFolder
		end
		for _, pos in ipairs({ { -42, 64, 15 }, { 42, 58, -28 } }) do
			local moss = ZabuzaProps.PropMesh("52_mossy_rock", ZabuzaLayout.ToCFrame(orig, pos[1], deckY, pos[2], pos[3]), 4.4)
			if moss then moss.Parent = propsFolder end
		end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -54, deckY + 6, midF, 0), Vector3.new(38, 12, 110), 9).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 54, deckY + 6, midF, 0), Vector3.new(38, 12, 110), 9).Parent = propsFolder

	elseif preset == "Combat_RuinaQuebrada" then
		-- Tramo fracturado con espolones colapsados hacia el mar y arcos rotos
		ZabuzaProps.BrokenBridgeSpur(ZabuzaLayout.ToCFrame(orig, z.MaxX + 20, deckY, 62, 90), 22, 38).Parent = structuresFolder
		ZabuzaProps.BrokenBridgeSpur(ZabuzaLayout.ToCFrame(orig, z.MinX - 18, deckY, 44, -90), 18, 32).Parent = structuresFolder
		local arch = ZabuzaProps.PropMesh("19_stone_arch_broken", ZabuzaLayout.ToCFrame(orig, -30, deckY, 54, 18), 18, 22, true)
		if arch then arch.Parent = structuresFolder end
		local wallL = ZabuzaProps.PropMesh("12_ruined_stone_wall_straight", ZabuzaLayout.ToCFrame(orig, 34, deckY, 44, -14), 7.5, 16, true)
		if wallL then wallL.Parent = propsFolder end
		local cornerR = ZabuzaProps.PropMesh("13_ruined_stone_wall_corner", ZabuzaLayout.ToCFrame(orig, -34, deckY, 86, 25), 7.5, 14, true)
		if cornerR then cornerR.Parent = propsFolder end
		local rubble1 = ZabuzaProps.PropMesh("27_rubble_pile", ZabuzaLayout.ToCFrame(orig, 28, deckY, 80, 12), 4.6, nil, true)
		if rubble1 then rubble1.Parent = propsFolder end
		local slab = ZabuzaProps.PropMesh("26_rock_slab_tilted", ZabuzaLayout.ToCFrame(orig, -16, deckY, 40, -25), 5.0, nil, true)
		if slab then slab.Parent = propsFolder end
		ZabuzaProps.TimberPlankBarrier(ZabuzaLayout.ToCFrame(orig, z.MaxX - 6, deckY, 62, 90), 16).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, -24, deckY, 102, 0)).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, 24, deckY, 102, 0)).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 6, midF, 0), Vector3.new(width + 64, 14, length + 20), 12).Parent = propsFolder

	elseif preset == "Combat_EsclusaTorii" then
		-- Esclusa elevada con Torii de piedra en la entrada y galerías altas laterales
		ZabuzaProps.StoneToriiArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, 26, 0), 30).Parent = structuresFolder
		-- Galerías divididas dejando hueco limpio para las puertas laterales (F = 66)
		for _, segF in ipairs({ 28, 104 }) do
			ZabuzaProps.RaisedSideGallery(ZabuzaLayout.ToCFrame(orig, z.MinX - 5.2, deckY, segF, 0), 40, -1).Parent = structuresFolder
			ZabuzaProps.RaisedSideGallery(ZabuzaLayout.ToCFrame(orig, z.MaxX + 5.2, deckY, segF, 0), 40, 1).Parent = structuresFolder
		end
		for _, pos in ipairs({ { -28, 52, 0 }, { 28, 52, 0 } }) do
			local st = ZabuzaProps.PropMesh("40_stone_shrine_statue", ZabuzaLayout.ToCFrame(orig, pos[1], deckY, pos[2], if pos[1] < 0 then 90 else -90), 9.5, nil, true)
			if st then st.Parent = propsFolder end
		end
		local mono = ZabuzaProps.PropMesh("44_broken_runic_monolith", ZabuzaLayout.ToCFrame(orig, 32, deckY, 92, -20), 11.5, nil, true)
		if mono then mono.Parent = propsFolder end
		for _, lf in ipairs({ 42, 74, 106 }) do
			ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, -22, deckY, lf, 0)).Parent = propsFolder
			ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, 22, deckY, lf, 0)).Parent = propsFolder
		end
		for _, bp in ipairs({ { -38, 102 }, { 38, 36 } }) do
			local bam = ZabuzaProps.PropMesh("51_bamboo_cluster", ZabuzaLayout.ToCFrame(orig, bp[1], deckY, bp[2], 15), 11.0)
			if bam then bam.Parent = propsFolder end
		end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 7, midF, 0), Vector3.new(width + 44, 14, length + 12), 11).Parent = propsFolder

	elseif preset == "Event_Mercader" then
		-- Cámara VACÍA para el Mercader: luz cálida, puesto en el borde y centro 100% libre
		ZabuzaProps.MerchantStallCluster(ZabuzaLayout.ToCFrame(orig, z.MinX + 12, deckY, 38, 90)).Parent = propsFolder
		ZabuzaProps.HarborLanternPost(ZabuzaLayout.ToCFrame(orig, z.MaxX - 6, deckY, 24, -90), true).Parent = propsFolder
		ZabuzaProps.HarborLanternPost(ZabuzaLayout.ToCFrame(orig, z.MaxX - 6, deckY, 52, -90), true).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MaxX - 12, deckY, 56, -16), true).Parent = propsFolder
		local cart = ZabuzaProps.PropMesh("30_wooden_cart_empty", ZabuzaLayout.ToCFrame(orig, z.MinX + 11, deckY, 56, 30), 5.6, nil, true)
		if cart then cart.Parent = propsFolder end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 5, midF, 0), Vector3.new(width + 40, 10, length + 16), 5).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"Merchant",
				"CÁMARA VACÍA · MERCADER",
				"Espacio reservado para tienda / Mercader"
			).Parent = structuresFolder
		end

	elseif preset == "Event_RefugioAliado" then
		-- Refugio circular íntimo y VACÍO con hoguera en el borde para un futuro personaje de ayuda
		ZabuzaProps.CampfireCoveCluster(ZabuzaLayout.ToCFrame(orig, -16, deckY, 44, 0)).Parent = propsFolder
		local well = ZabuzaProps.PropMesh("42_village_stone_well", ZabuzaLayout.ToCFrame(orig, 18, deckY, 40, 20), 6.2, nil, true)
		if well then well.Parent = propsFolder end
		local bam = ZabuzaProps.PropMesh("51_bamboo_cluster", ZabuzaLayout.ToCFrame(orig, -26, deckY, 26, 0), 10.5)
		if bam then bam.Parent = propsFolder end
		local wall = ZabuzaProps.PropMesh("12_ruined_stone_wall_straight", ZabuzaLayout.ToCFrame(orig, 26, deckY, 56, -50), 6.8, 12, true)
		if wall then wall.Parent = propsFolder end
		ZabuzaProps.HarborLanternPost(ZabuzaLayout.ToCFrame(orig, 10, deckY, 22, -140), true).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 5, midF, 0), Vector3.new(100, 10, 96), 6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"HelperNPC",
				"CÁMARA VACÍA · ALIADO",
				"Espacio reservado para personaje que ayude"
			).Parent = structuresFolder
		end

	elseif preset == "Event_SantuarioNiebla" then
		-- Santuario estrecho y sereno VACÍO para futuras bendiciones o eventos
		ZabuzaProps.StoneToriiArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, 64, 0), 25).Parent = structuresFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, -18, deckY, 30, 0)).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, 18, deckY, 30, 0)).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, -18, deckY, 60, 0)).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, 18, deckY, 60, 0)).Parent = propsFolder
		local stL = ZabuzaProps.PropMesh("40_stone_shrine_statue", ZabuzaLayout.ToCFrame(orig, -24, deckY, 64, 90), 8.5, nil, true)
		if stL then stL.Parent = propsFolder end
		local stR = ZabuzaProps.PropMesh("40_stone_shrine_statue", ZabuzaLayout.ToCFrame(orig, 24, deckY, 64, -90), 8.5, nil, true)
		if stR then stR.Parent = propsFolder end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 6, midF, 0), Vector3.new(width + 44, 12, length + 20), 8).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"Shrine",
				"CÁMARA VACÍA · SANTUARIO",
				"Espacio reservado para bendición o evento"
			).Parent = structuresFolder
		end

	elseif preset == "Event_AlmacenReliquias" then
		-- Bodega utilitaria VACÍA con centro abierto para cofre o evento especial
		local tower = ZabuzaProps.PropMesh("15_concrete_skeleton_base", ZabuzaLayout.ToCFrame(orig, z.MinX + 12, deckY, 56, 12), 18, 16, true)
		if tower then tower.Parent = structuresFolder end
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, 56, -135), 0.9).Parent = propsFolder
		local chest = ZabuzaProps.PropMesh("45_supply_relic_chest", ZabuzaLayout.ToCFrame(orig, z.MaxX - 14, deckY, 26, -35), 3.6, nil, true)
		if chest then chest.Parent = propsFolder end
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, z.MinX + 14, deckY, 24, 88)).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MaxX - 12, deckY, 42, -14), true).Parent = propsFolder
		ZabuzaProps.HarborLanternPost(ZabuzaLayout.ToCFrame(orig, z.MinX + 7, deckY, 36, 90), true).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 5, midF, 0), Vector3.new(width + 38, 10, length + 14), 6).Parent = propsFolder
		if z.EventSpot then
			ZabuzaProps.EventPlaceholderPad(
				ZabuzaLayout.ToCFrame(orig, z.EventSpot.X, deckY, z.EventSpot.F, 0),
				"CustomEvent",
				"CÁMARA VACÍA · EVENTO",
				"Espacio reservado para futuro evento / NPC"
			).Parent = structuresFolder
		end

	elseif preset == "Boss_ZabuzaAltar" then
		-- Pasarela corta de entrada en perspectiva con pórticos (ZABUSA2.jpg)
		ZabuzaProps.BridgeDeckSection(ZabuzaLayout.ToCFrame(orig, 0, deckY, -16, 0), 30, 36, true).Parent = structuresFolder
		ZabuzaProps.BridgeArchPier(ZabuzaLayout.ToCFrame(orig, 0, deckY, -16, 0), 30, dropToWater).Parent = structuresFolder
		ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, -2, 0), 14, 34).Parent = structuresFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, -22, deckY - 1, -14, 0), 26, 3).Parent = propsFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, 22, deckY - 1, -14, 0), 26, 3).Parent = propsFolder

		-- Plataforma circular elevada donde aparece Zabuza (ZABUSA2.jpg)
		local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
		ZabuzaProps.BossDais(ZabuzaLayout.ToCFrame(orig, b.X, deckY, b.F, 0), 17, ZabuzaLayout.BOSS_DAIS_HEIGHT).Parent = structuresFolder

		-- Braseros simétricos flanqueando el camino hacia el portal (ZABUSA3.jpg)
		for _, off in ipairs({
			{ -18, b.F - 28 }, { 18, b.F - 28 },
			{ -22, b.F + 28 }, { 22, b.F + 28 },
		}) do
			ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, off[1], deckY, off[2], 0)).Parent = propsFolder
		end

		for _, side in ipairs({ -1, 1 }) do
			local col = ZabuzaProps.PropMesh("20_broken_column", ZabuzaLayout.ToCFrame(orig, side * 46, deckY, midF + 4, side * 18), 12.5)
			if col then col.Parent = propsFolder end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) detrás de Zabuza (ZABUSA3.jpg)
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

		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -58, deckY + 6, midF, 0), Vector3.new(44, 16, 136), 12).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 58, deckY + 6, midF, 0), Vector3.new(44, 16, 136), 12).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 8, p.F + 26, 0), Vector3.new(96, 18, 42), 14).Parent = propsFolder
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

-- Carga (intercambia atómicamente) una cámara en el escenario ya construido sin reconstruir Terrain
function ZabuzaStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)

	local old = stage:FindFirstChild("ActiveChamber")
	if old then
		old:Destroy()
	end
	stageDoorOffers[stage] = {}

	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	ZabuzaStage.ApplyZoneLighting(templateId)

	local zoneDef = ZabuzaLayout.Templates[templateId]
	if zoneDef then
		ZabuzaHazards.StartForChamber(stage, newChamber, zoneDef)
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

			-- Puente conector visible detrás de la puerta activa que se extiende hacia la siguiente sala
			local dropToWater = bayY - ZabuzaLayout.WATER_Y
			local bridgeSpan = ZabuzaProps.ConnectingBridgeSpan(bayCf, bay.Width + 6, 78, dropToWater, offer.AccentColor)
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
			-- Bahía no usada: cierre arquitectónico limpio
			ZabuzaProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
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
	stage.Parent = workspace

	buildSeaBackdrop(orig).Parent = stage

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

-- Activa o desactiva el portal 3D de Hunyuan (01_rift_portal_arch) detrás de Zabuza
function ZabuzaStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = ZabuzaStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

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

-- Enlaza automáticamente la derrota del modelo de Zabuza con la activación del portal 3D detrás de él
function ZabuzaStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	ZabuzaStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			ZabuzaStage.SetExitPortalActive(stage, true, false)
		end)
	end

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
