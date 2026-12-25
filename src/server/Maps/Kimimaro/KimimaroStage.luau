--!strict
-- Orquestador dinámico y NO LINEAL del escenario de Kimimaro (Claro de Flores y Bosque de Huesos).
--
-- Arquitectura (homóloga a Zabuza + docs/OPTIMIZACION_MAPAS.md):
--   * 7 antesalas (pasos 1..7) + Cámara 8 (Altar del Helecho — Minijefe Kimimaro).
--   * Construye la pradera base Terrain y el horizonte lejano UNA sola vez; cada sala se
--     intercambia atómicamente sobre Origin mediante LoadChamber() sin reconstruir Terrain.
--   * Piso sólido invisible (SafetyFloor) debajo de toda cámara para evitar caídas durante streaming.
--   * 6 escenarios de combate + 4 cámaras de evento VACÍAS + 1 arena final con portal 3D a Gaara.
--   * Escena limpia: sin animales, sin polen/hojas flotantes y sin niebla artificial que sobrecargue.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local KimimaroProps = require(script.Parent:WaitForChild("KimimaroProps"))
local KimimaroHazards = require(script.Parent:WaitForChild("KimimaroHazards"))

local Palette = KimimaroLayout.Palette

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
	Offer: KimimaroLayout.DoorOffer,
	Trigger: BasePart,
	Prompt: ProximityPrompt?,
}

local KimimaroStage = {}

KimimaroStage.ROUND_ZONES = KimimaroLayout.RoundZones
KimimaroStage.TOTAL_ANTECHAMBERS = KimimaroLayout.TOTAL_ANTECHAMBERS
KimimaroStage.TOTAL_CHAMBERS = KimimaroLayout.TOTAL_CHAMBERS

local gateAnimTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local stageDoorOffers: { [Model]: { KimimaroLayout.DoorOffer } } = setmetatable({}, { __mode = "k" }) :: any
local offerRng = Random.new()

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
	local marker = makePart(Vector3.new(2, 0.5, 2), KimimaroLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(KimimaroLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

-- Limpia el modelo KimimaroStage previo, loops de trampas, efectos de iluminación y Terrain por bloques
function KimimaroStage.Clear(origin: Vector3?)
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("KimimaroStage")
	if existing then
		if existing:IsA("Model") then
			KimimaroHazards.StopAll(existing)
		end
		existing:Destroy()
	end

	for _, effectName in ipairs({ "KimimaroColorCorrection", "KimimaroBloom", "KimimaroSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("KimimaroClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = KimimaroLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

-- Aplica iluminación soleada, limpia y nítida de bosque (KIMIMARO1–3.jpg)
function KimimaroStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 11.8
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(116, 134, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(154, 174, 144)
	Lighting.ExposureCompensation = 0.08
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.28
	Lighting.ShadowSoftness = 0.20

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.22
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(200, 224, 240)
	atmosphere.Decay = Color3.fromRGB(158, 188, 174)
	atmosphere.Glare = 0.18
	atmosphere.Haze = 1.0

	local cc = Lighting:FindFirstChild("KimimaroColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "KimimaroColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.08
	cc.Contrast = 0.07
	cc.TintColor = Color3.fromRGB(248, 255, 246)

	local bloom = Lighting:FindFirstChild("KimimaroBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "KimimaroBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.30
	bloom.Size = 18
	bloom.Threshold = 1.35

	local sunRays = Lighting:FindFirstChild("KimimaroSunRays") :: SunRaysEffect?
	if not sunRays then
		sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "KimimaroSunRays"
		sunRays.Parent = Lighting
	end
	sunRays.Intensity = 0.08
	sunRays.Spread = 0.55

	local clouds = workspace.Terrain:FindFirstChild("KimimaroClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "KimimaroClouds"
	end
	clouds.Cover = 0.34
	clouds.Density = 0.26
	clouds.Color = Color3.fromRGB(252, 252, 248)
	clouds.Parent = workspace.Terrain
end

-- Aplica el perfil de iluminación según la plantilla cargada (o nombre de preset directo)
function KimimaroStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = KimimaroLayout.Templates[templateIdOrPreset]
	local presetKey = if z then z.LightingPreset else templateIdOrPreset
	local profile = KimimaroLayout.LightingPresets[presetKey] or KimimaroLayout.LightingPresets.SunlitMeadow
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

	local clouds = workspace.Terrain:FindFirstChild("KimimaroClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye la pradera plana base y colinas lejanas UNA sola vez alrededor de Origin
-- (sin invadir ninguna plantilla ni bloquear puertas laterales).
function KimimaroStage.BuildTerrain(origin: Vector3?)
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Grass, Palette.MeadowGreen)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.DirtPath)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CliffEarth)

	local chunk = 360
	for fStart = -160, 360, chunk do
		local fEnd = math.min(360, fStart + chunk)
		fillTerrainBlock(orig, -320, 320, -20, 0, fStart, fEnd, Enum.Material.Grass)
		task.wait()
	end

	-- Colinas de enmarcado muy lejos del área jugable (dejan paso libre a caminos de puertas laterales)
	fillTerrainBlock(orig, -320, -185, 0, 22, -120, 320, Enum.Material.Rock)
	fillTerrainBlock(orig, -320, -188, 20, 26, -120, 320, Enum.Material.Grass)
	fillTerrainBlock(orig, 185, 320, 0, 22, -120, 320, Enum.Material.Rock)
	fillTerrainBlock(orig, 188, 320, 20, 26, -120, 320, Enum.Material.Grass)
	fillTerrainBlock(orig, -220, 220, 0, 20, 250, 350, Enum.Material.Rock)
	fillTerrainBlock(orig, -220, 220, 18, 24, 250, 350, Enum.Material.Grass)
	task.wait()
end

-- Horizonte lejano persistente (fémures gigantes sobre el bosque y árboles lejanos sin sombra)
local function buildForestBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "ForestBackdrop"
	local groundY = KimimaroLayout.GROUND_Y
	local rng = Random.new(KimimaroLayout.SEED + 501)

	for _, fPt in ipairs({
		{ -145, 195, 76 }, { 145, 200, 74 },
		{ -162, 62, 66 }, { 165, 74, 68 },
		{ -55, 228, 72 }, { 62, 224, 70 },
	}) do
		KimimaroProps.GiantFemurPillar(
			KimimaroLayout.ToCFrame(orig, fPt[1], groundY, fPt[2], rng:NextNumber(-18, 18)),
			fPt[3],
			false
		).Parent = folder
	end

	for _, tPt in ipairs({
		{ -165, 10, 1.5 }, { -168, 120, 1.6 }, { -142, 220, 1.55 },
		{ 165, 14, 1.55 }, { 168, 128, 1.6 }, { 142, 218, 1.5 },
		{ -96, 232, 1.45 }, { 96, 232, 1.45 },
	}) do
		KimimaroProps.ForestTree(
			KimimaroLayout.ToCFrame(orig, tPt[1], groundY, tPt[2], rng:NextNumber(0, 360)),
			tPt[3],
			rng,
			false
		).Parent = folder
	end

	return folder
end

local function isNearDoorBay(z: KimimaroLayout.ZoneDef, lx: number, lf: number): boolean
	for _, bay in ipairs(z.DoorBays) do
		local dx = lx - bay.X
		local df = lf - bay.F
		if math.sqrt(dx * dx + df * df) < (bay.Width * 0.5 + 2.8) then
			return true
		end
	end
	return false
end

local function getBaySide(bay: KimimaroLayout.DoorBayDef): string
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

-- Piso sólido invisible (SafetyFloor) + muros invisibles de perímetro dejando huecos para DoorBays
local function buildZoneBounds(orig: Vector3, z: KimimaroLayout.ZoneDef, boundsFolder: Folder)
	local groundY = KimimaroLayout.GROUND_Y
	local wallH = 56
	local wallY = groundY + 26
	local thick = 4

	if z.Shape == "Circle" and z.Radius then
		makePart(
			Vector3.new(2, z.Radius * 2 + 16, z.Radius * 2 + 16),
			KimimaroLayout.ToCFrame(orig, z.CenterX, groundY - 1, z.CenterF, 0) * CFrame.Angles(0, 0, math.rad(90)),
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
			if not isNearDoorBay(z, lx, lf) then
				local worldPos = KimimaroLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end
		return
	end

	-- Piso sólido invisible rectangular de respaldo para streaming
	local fullW = (z.MaxX - z.MinX) + thick * 2
	local fullD = (z.MaxF - z.MinF) + thick * 2
	makePart(
		Vector3.new(fullW + 8, 2, fullD + 8),
		KimimaroLayout.ToCFrame(orig, z.CenterX, groundY - 1, z.CenterF, 0),
		{
			Name = "SafetyFloor",
			Transparency = 1,
			CanCollide = true,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}
	).Parent = boundsFolder

	makeBoundWall(KimimaroLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder

	local leftBays: { KimimaroLayout.DoorBayDef } = {}
	local frontBays: { KimimaroLayout.DoorBayDef } = {}
	local rightBays: { KimimaroLayout.DoorBayDef } = {}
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

	local function buildSideWallAlongF(xWorld: number, bays: { KimimaroLayout.DoorBayDef }, prefix: string)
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
				makeBoundWall(KimimaroLayout.ToWorld(orig, xWorld, wallY, midF), Vector3.new(thick, wallH, gapLen), 0, prefix .. "_" .. tostring(i)).Parent = boundsFolder
			end
			cursorF = bay.F + bay.Width * 0.5
		end
		local endLen = (z.MaxF + thick) - cursorF
		if endLen > 0.5 then
			local midF = cursorF + endLen * 0.5
			makeBoundWall(KimimaroLayout.ToWorld(orig, xWorld, wallY, midF), Vector3.new(thick, wallH, endLen), 0, prefix .. "_End").Parent = boundsFolder
		end
	end

	buildSideWallAlongF(z.MinX - thick * 0.5, leftBays, "LeftBound")
	buildSideWallAlongF(z.MaxX + thick * 0.5, rightBays, "RightBound")

	if #frontBays == 0 then
		makeBoundWall(KimimaroLayout.ToWorld(orig, 0, wallY, z.MaxF + thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "FrontBoundFull").Parent = boundsFolder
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
			makeBoundWall(KimimaroLayout.ToWorld(orig, gapCenter, wallY, z.MaxF + thick * 0.5), Vector3.new(gapW, wallH, thick), 0, "FrontGap_" .. tostring(i)).Parent = boundsFolder
		end
		cursorX = bay.X + bay.Width * 0.5
	end
	local rightGap = (z.MaxX + thick) - cursorX
	if rightGap > 0.5 then
		local gapCenter = cursorX + rightGap * 0.5
		makeBoundWall(KimimaroLayout.ToWorld(orig, gapCenter, wallY, z.MaxF + thick * 0.5), Vector3.new(rightGap, wallH, thick), 0, "FrontGap_End").Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: KimimaroLayout.ZoneDef, markersFolder: Folder)
	local groundY = KimimaroLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	for i, offX in ipairs({ -6, -2, 2, 6 }) do
		makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, z.EntryF, z.Id, "KimimaroPlayerSpawn").Parent = markersFolder
	end

	if z.Category == "Event" then
		return
	end

	for i, pt in ipairs(z.EnemySpawns) do
		makeMarker(orig, "EnemySpawn_" .. tostring(i), pt.X, groundY, pt.F, z.Id, "KimimaroEnemySpawn").Parent = markersFolder
	end

	if z.Category == "Boss" then
		local b = KimimaroLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY + KimimaroLayout.BOSS_MOUND_HEIGHT, b.F, z.Id, "KimimaroBossSpawn").Parent = markersFolder
	end
end

-- Taludes laterales y vallas de hueso respetando huecos para puertas Izquierda (-X), Frente (+F) y Derecha (+X)
local function addRectPerimeterFraming(
	orig: Vector3,
	z: KimimaroLayout.ZoneDef,
	structuresFolder: Folder,
	addBerms: boolean,
	addVines: boolean,
	damagedFences: boolean
)
	local groundY = KimimaroLayout.GROUND_Y
	local leftBays: { KimimaroLayout.DoorBayDef } = {}
	local frontBays: { KimimaroLayout.DoorBayDef } = {}
	local rightBays: { KimimaroLayout.DoorBayDef } = {}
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

	local function buildSideAlongF(xFence: number, xBerm: number, yawBerm: number, bays: { KimimaroLayout.DoorBayDef })
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b)
			return a.F < b.F
		end)
		local cursorF = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local bayStart = bay.F - bay.Width * 0.5 - 1.5
			local gapLen = bayStart - cursorF
			if gapLen > 4 then
				local midF = cursorF + gapLen * 0.5
				KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, xFence, groundY, midF, 0), gapLen, damagedFences, false).Parent = structuresFolder
				if addBerms then
					KimimaroProps.CliffBermWall(KimimaroLayout.ToCFrame(orig, xBerm, groundY, midF, yawBerm), gapLen, 9.5, addVines).Parent = structuresFolder
				end
			end
			cursorF = bay.F + bay.Width * 0.5 + 1.5
		end
		local endLen = (z.MaxF - 1) - cursorF
		if endLen > 4 then
			local midF = cursorF + endLen * 0.5
			KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, xFence, groundY, midF, 0), endLen, damagedFences, false).Parent = structuresFolder
			if addBerms then
				KimimaroProps.CliffBermWall(KimimaroLayout.ToCFrame(orig, xBerm, groundY, midF, yawBerm), endLen, 9.5, addVines).Parent = structuresFolder
			end
		end
	end

	-- Pared trasera completa (recortada en los extremos para no cruzar las vallas laterales)
	local width = z.MaxX - z.MinX
	KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, 0, groundY, z.MinF - 0.8, 90), math.max(4, width - 4.4), false, true).Parent = structuresFolder

	buildSideAlongF(z.MinX - 0.8, z.MinX - 8.2, 0, leftBays)
	buildSideAlongF(z.MaxX + 0.8, z.MaxX + 8.2, 180, rightBays)

	local sortedFront = table.clone(frontBays)
	table.sort(sortedFront, function(a, b)
		return a.X < b.X
	end)
	local cursorX = z.MinX + 2.2
	for _, bay in ipairs(sortedFront) do
		local bayLeft = bay.X - bay.Width * 0.5 - 1.5
		local gapW = bayLeft - cursorX
		if gapW > 4 then
			KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, cursorX + gapW * 0.5, groundY, z.MaxF + 0.8, 90), gapW, false, true).Parent = structuresFolder
		end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local rightGap = (z.MaxX - 2.2) - cursorX
	if rightGap > 4 then
		KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, cursorX + rightGap * 0.5, groundY, z.MaxF + 0.8, 90), rightGap, false, true).Parent = structuresFolder
	end
end

-- Valla circular perimetral alineada 1:1 con CircleBound_ (sin solapes en las 16 uniones)
local function addCirclePerimeterFraming(orig: Vector3, z: KimimaroLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 0.8
	local groundY = KimimaroLayout.GROUND_Y
	local segs = 16
	local segLen = (2 * math.pi * r) / segs

	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		if not isNearDoorBay(z, lx, lf) then
			KimimaroProps.BoneFenceRailing(
				KimimaroLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang) + 90),
				math.max(4, segLen - 2.2),
				false,
				true
			).Parent = structuresFolder
		end

		-- Poste angular compartido ligeramente más alto/ancho para unir segmentos sin z-fighting
		local cornerAng = (i / segs) * math.pi * 2
		local cx = math.sin(cornerAng) * r
		local cf = z.CenterF - math.cos(cornerAng) * r
		if not isNearDoorBay(z, cx, cf) then
			makePart(Vector3.new(2.6, 4.7, 2.6), KimimaroLayout.ToCFrame(orig, cx, groundY + 2.35, cf, math.deg(cornerAng)), {
				Name = "CircleFencePost_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = Palette.BoneIvory,
				CanCollide = true,
				CanTouch = false,
				CanQuery = false,
				CastShadow = false,
			}).Parent = structuresFolder
		end
	end
end

-- Construye la geometría limpia y optimizada de cada una de las 11 plantillas (sin animales ni polen)
local function populateZoneGeometry(
	orig: Vector3,
	z: KimimaroLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(KimimaroLayout.SEED + #z.Id * 29)
	local groundY = KimimaroLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	-- Sendero central orgánico en salas rectangulares (holguras >= 0.18 studs; evita EventSpot)
	if z.Shape == "Rect" then
		KimimaroProps.DirtTrailStrip(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), 14, length - 6).Parent = propsFolder
		local avoidZ: number? = if z.EventSpot then -(z.EventSpot.F - midF) else nil
		KimimaroProps.SteppingStones(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), length - 14, 6, rng, avoidZ, 11).Parent = propsFolder
		local isCombat = (z.Category == "Combat")
		local useBerms = isCombat and preset ~= "Combat_ArboledaBambu"
		addRectPerimeterFraming(orig, z, structuresFolder, useBerms, preset == "Combat_ClaroFlores" or preset == "Combat_BarrancoQuebrado", preset == "Combat_BarrancoQuebrado")

		-- Una hilera limpia de árboles flanqueando las esquinas (deja libres las puertas laterales)
		for _, side in ipairs({ -1, 1 }) do
			for _, tf in ipairs({ z.MinF + 14, z.MaxF - 14 }) do
				KimimaroProps.ForestTree(
					KimimaroLayout.ToCFrame(orig, side * (width * 0.5 + 16), groundY + (if useBerms then 8 else 0), tf, rng:NextNumber(0, 360)),
					rng:NextNumber(1.15, 1.38),
					rng,
					false
				).Parent = propsFolder
			end
		end
	else
		addCirclePerimeterFraming(orig, z, structuresFolder)
	end

	-- SpawnLocation opcional solo para previews aislados en Studio
	if createSpawnLocation then
		local spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "KimimaroSpawn"
		spawnLoc.Anchored = true
		spawnLoc.Neutral = true
		spawnLoc.Size = Vector3.new(10, 1, 10)
		spawnLoc.CFrame = KimimaroLayout.ToCFrame(orig, 0, groundY + 0.5, z.EntryF, 0)
		spawnLoc.Material = Enum.Material.Ground
		spawnLoc.Color = Palette.DirtPath
		spawnLoc.CanQuery = false
		spawnLoc.CastShadow = false
		spawnLoc.Parent = structuresFolder
	end

	-- Identidad visual distintiva de cada una de las 11 plantillas (KIMIMARO1–3.jpg)
	if preset == "Combat_ClaroFlores" then
		for _, pt in ipairs({
			{ -44, 24, 1.12 }, { 44, 24, 1.08 },
			{ -44, 80, 1.18 }, { 44, 80, 1.15 },
		}) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, pt[1], groundY, pt[2], rng:NextNumber(-20, 20)), pt[3], rng).Parent = propsFolder
		end
		for _, fp in ipairs({ { -22, 26 }, { 22, 30 }, { -20, 74 }, { 24, 78 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 7.0, 7, rng).Parent = propsFolder
		end
		for _, gp in ipairs({ { -36, 40 }, { 36, 42 }, { -34, 68 }, { 34, 66 }, { -18, 90 }, { 18, 90 } }) do
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gp[1], groundY, gp[2], rng:NextNumber(0, 360)), 1.15, rng).Parent = propsFolder
		end
		local log = KimimaroProps.PropMesh("24_fallen_log", KimimaroLayout.ToCFrame(orig, -32, groundY, 72, 26), 4.0, nil, false, false)
		if log then log.Parent = propsFolder end
		local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, 38, groundY, 36, -16), 15, nil, false, false)
		if bamboo then bamboo.Parent = propsFolder end

	elseif preset == "Combat_AvenidaCostillas" then
		-- Avenida estrecha flanqueada por 3 pares de costillas óseas curvas (KIMIMARO2.jpg)
		for _, pf in ipairs({ 30, 69, 108 }) do
			KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, pf, 0), z.MaxX - 1.0, 34).Parent = structuresFolder
		end
		for _, fp in ipairs({ { -18, 42 }, { 18, 96 }, { -18, 118 }, { 18, 36 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 6.0, 6, rng).Parent = propsFolder
		end
		for _, bp in ipairs({ { -28, 48 }, { 28, 86 } }) do
			KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], 0), 3, rng).Parent = propsFolder
		end
		for _, lf in ipairs({ 32, 106 }) do
			local toroL = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, z.MinX + 6, groundY, lf, 0), 7.6, nil, false, false)
			if toroL then toroL.Parent = propsFolder end
			local toroR = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, z.MaxX - 6, groundY, lf, 0), 7.6, nil, false, false)
			if toroR then toroR.Parent = propsFolder end
		end

	elseif preset == "Combat_SantuarioHuesos" then
		-- Gran claro amplio con santuario musgoso y fémures gigantes sobre los bordes
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, -z.MaxX - 12, groundY + 8, midF + 18, 12), 54, true).Parent = structuresFolder
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, z.MaxX + 12, groundY + 8, midF - 14, -12), 50, true).Parent = structuresFolder
		local shrine = KimimaroProps.PropMesh("40_stone_shrine_statue", KimimaroLayout.ToCFrame(orig, -46, groundY, midF + 26, 90), 11.0, nil, false, false)
		if shrine then shrine.Parent = propsFolder end
		local uprooted = KimimaroProps.PropMesh("23_fallen_uprooted_tree", KimimaroLayout.ToCFrame(orig, 42, groundY, 34, -30), 7.2, nil, false, false)
		if uprooted then uprooted.Parent = propsFolder end
		local stump = KimimaroProps.PropMesh("50_tree_stump", KimimaroLayout.ToCFrame(orig, -32, groundY, 36, 0), 3.6, nil, false, false)
		if stump then stump.Parent = propsFolder end
		KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, 44, groundY, 92, -18), 1.2, rng).Parent = propsFolder
		KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, -44, groundY, 30, 18), 1.15, rng).Parent = propsFolder
		for _, fp in ipairs({ { -20, 48 }, { 24, 68 }, { 0, 92 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 7.5, 7, rng).Parent = propsFolder
		end
		KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, -36, groundY, 42, 15), 1.0, rng).Parent = propsFolder

	elseif preset == "Combat_RotondaColmillos" then
		-- Rotonda circular monumental con 6 colmillos curvados alrededor (sin bloquear entrada ni puertas)
		local r = (z.Radius or 64) - 9
		for i = 1, 6 do
			local ang = math.rad(42 + (i - 1) * 56)
			local px = math.cos(ang) * r
			local pf = midF + math.sin(ang) * r
			if pf < 104 and not isNearDoorBay(z, px, pf) then
				KimimaroProps.BoneSpire(
					KimimaroLayout.ToCFrame(orig, px, groundY, pf, math.deg(ang) + 90),
					26 + (i % 2) * 5,
					-18,
					3.8,
					true
				).Parent = structuresFolder
			end
		end
		for _, pos in ipairs({ { -40, 36, 15 }, { 40, 36, -25 }, { -36, 94, 40 }, { 36, 94, -40 } }) do
			KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, pos[1], groundY, pos[2], pos[3]), 1.0, rng).Parent = propsFolder
		end
		for _, fp in ipairs({ { -24, 52 }, { 24, 76 }, { 0, 64 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 7.0, 6, rng).Parent = propsFolder
		end

	elseif preset == "Combat_BarrancoQuebrado" then
		-- Claro fracturado con lajas inclinadas, troncos caídos y espinas agresivas
		local slabL = KimimaroProps.PropMesh("26_rock_slab_tilted", KimimaroLayout.ToCFrame(orig, -32, groundY, 56, -22), 5.2, nil, false, false)
		if slabL then slabL.Parent = propsFolder end
		local rockR = KimimaroProps.PropMesh("25_stylized_rock", KimimaroLayout.ToCFrame(orig, 34, groundY, 64, 18), 5.6, nil, false, false)
		if rockR then rockR.Parent = propsFolder end
		local log = KimimaroProps.PropMesh("24_fallen_log", KimimaroLayout.ToCFrame(orig, 26, groundY, 24, -28), 4.2, nil, false, false)
		if log then log.Parent = propsFolder end
		for _, bp in ipairs({ { -38, 30, 1.15 }, { 38, 92, 1.25 }, { -34, 96, 1.1 } }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], rng:NextNumber(-24, 24)), bp[3], rng).Parent = propsFolder
		end
		for _, gp in ipairs({ { -24, 42 }, { 22, 82 }, { -20, 74 } }) do
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gp[1], groundY, gp[2], rng:NextNumber(0, 360)), 1.2, rng).Parent = propsFolder
		end
		KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, -16, groundY, 44, 0), 4, rng).Parent = propsFolder
		KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, 18, groundY, 84, 0), 4, rng).Parent = propsFolder
		KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, 32, groundY, 74, 20), 1.0, rng).Parent = propsFolder

	elseif preset == "Combat_ArboledaBambu" then
		-- Arboleda de bambú con terrazas laterales elevadas dejando huecos para puertas laterales (F = 65)
		for _, segF in ipairs({ 26, 104 }) do
			KimimaroProps.RaisedMossTerrace(KimimaroLayout.ToCFrame(orig, z.MinX - 4.8, groundY, segF, 0), 38, -1).Parent = structuresFolder
			KimimaroProps.RaisedMossTerrace(KimimaroLayout.ToCFrame(orig, z.MaxX + 4.8, groundY, segF, 0), 38, 1).Parent = structuresFolder
		end
		for _, bp in ipairs({ { -36, 36 }, { 36, 38 }, { -36, 94 }, { 36, 92 } }) do
			local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], rng:NextNumber(0, 360)), 17, nil, false, false)
			if bamboo then bamboo.Parent = propsFolder end
		end
		for _, lf in ipairs({ 42, 88 }) do
			local toroL = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, -26, groundY, lf, 0), 7.4, nil, false, false)
			if toroL then toroL.Parent = propsFolder end
			local toroR = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, 26, groundY, lf, 0), 7.4, nil, false, false)
			if toroR then toroR.Parent = propsFolder end
		end
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 0, groundY, 65, 0), 8.0, 7, rng).Parent = propsFolder

	elseif preset == "Event_Mercader" then
		-- Cámara VACÍA para el Mercader: puesto nativo al borde, centro 100% libre
		KimimaroProps.MerchantStallCluster(KimimaroLayout.ToCFrame(orig, z.MinX + 12, groundY, 34, 90)).Parent = propsFolder
		KimimaroProps.SupplyCluster(KimimaroLayout.ToCFrame(orig, z.MaxX - 12, groundY, 54, -18)).Parent = propsFolder
		KimimaroProps.TimberBundle(KimimaroLayout.ToCFrame(orig, z.MaxX - 12, groundY, 24, 86)).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 18, groundY, 28, 0), 5.5, 5, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(
				KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0),
				"Merchant",
				"CÁMARA VACÍA · MERCADER",
				"Espacio reservado para tienda / Mercader"
			).Parent = structuresFolder
		end

	elseif preset == "Event_RefugioAliado" then
		-- Refugio circular íntimo y VACÍO con hoguera en el borde (1 PointLight, 0 partículas continuas)
		KimimaroProps.CampfireCoveCluster(KimimaroLayout.ToCFrame(orig, -16, groundY, 44, 0)).Parent = propsFolder
		local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, -26, groundY, 24, 0), 12, nil, false, false)
		if bamboo then bamboo.Parent = propsFolder end
		KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, 22, groundY, 36, -24), 1.0, rng).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 18, groundY, 58, 0), 6.0, 6, rng).Parent = propsFolder
		KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, -28, groundY, 64, 30), 1.15, rng, false).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(
				KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0),
				"HelperNPC",
				"CÁMARA VACÍA · ALIADO",
				"Espacio reservado para personaje que ayude"
			).Parent = structuresFolder
		end

	elseif preset == "Event_SantuarioHelecho" then
		-- Santuario sereno VACÍO con estatua musgosa y costilla decorativa enmarcando el fondo
		KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, 62, 0), 20, 28).Parent = structuresFolder
		local shrine = KimimaroProps.PropMesh("40_stone_shrine_statue", KimimaroLayout.ToCFrame(orig, -24, groundY, 62, 90), 9.5, nil, false, false)
		if shrine then shrine.Parent = propsFolder end
		local toro = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, 24, groundY, 62, -90), 7.6, nil, false, false)
		if toro then toro.Parent = propsFolder end
		KimimaroProps.ForestLanternPost(KimimaroLayout.ToCFrame(orig, -20, groundY, 26, 40), Palette.SealOpen, true).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 20, groundY, 30, 0), 5.5, 5, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(
				KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0),
				"Shrine",
				"CÁMARA VACÍA · SANTUARIO",
				"Espacio reservado para bendición o evento"
			).Parent = structuresFolder
		end

	elseif preset == "Event_ClaroReliquias" then
		-- Campamento despejado VACÍO para cofre o evento especial (lejos de las puertas laterales en F=38)
		KimimaroProps.SupplyCluster(KimimaroLayout.ToCFrame(orig, z.MaxX - 13, groundY, 58, -18)).Parent = propsFolder
		KimimaroProps.TimberBundle(KimimaroLayout.ToCFrame(orig, z.MinX + 14, groundY, 22, 88)).Parent = propsFolder
		local stump = KimimaroProps.PropMesh("50_tree_stump", KimimaroLayout.ToCFrame(orig, z.MinX + 13, groundY, 58, 0), 3.6, nil, false, false)
		if stump then stump.Parent = propsFolder end
		KimimaroProps.ForestLanternPost(KimimaroLayout.ToCFrame(orig, z.MaxX - 8, groundY, 24, -120), Palette.LanternWarm, true).Parent = propsFolder
		KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, -24, groundY, 36, 10), 1.1, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(
				KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0),
				"CustomEvent",
				"CÁMARA VACÍA · EVENTO",
				"Espacio reservado para futuro evento / NPC"
			).Parent = structuresFolder
		end

	elseif preset == "Boss_KimimaroAltar" then
		local r = z.Radius or 76
		-- Avenida corta de entrada con costillas óseas curvas (KIMIMARO2.jpg)
		KimimaroProps.DirtTrailStrip(KimimaroLayout.ToCFrame(orig, 0, groundY, -4, 0), 16, 48).Parent = propsFolder
		for _, pf in ipairs({ -16, 4, 24 }) do
			KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, pf, 0), 18, 32).Parent = structuresFolder
		end

		-- Montículo elevado musgoso donde aparece Kimimaro (KIMIMARO2.jpg)
		local b = KimimaroLayout.BOSS_SPAWN_LOCAL
		KimimaroProps.MossyEarthMound(
			KimimaroLayout.ToCFrame(orig, b.X, groundY, b.F, 0),
			15.5,
			KimimaroLayout.BOSS_MOUND_HEIGHT
		).Parent = structuresFolder

		-- Fémures monumentales visibles sobre la copa de los árboles (KIMIMARO2.jpg)
		for _, fPt in ipairs({
			{ -54, midF + 44, 62 }, { 54, midF + 44, 62 },
			{ -68, midF - 8, 54 }, { 68, midF - 8, 54 },
		}) do
			KimimaroProps.GiantFemurPillar(
				KimimaroLayout.ToCFrame(orig, fPt[1], groundY, fPt[2], rng:NextNumber(-16, 16)),
				fPt[3],
				true
			).Parent = propsFolder
		end

		-- Anillo espaciado y limpio de árboles (10 en lugar de 16 + sin arbustos redundantes)
		local treeCount = 10
		for i = 1, treeCount do
			local ang = ((i - 0.5) / treeCount) * math.pi * 2
			local tx = math.sin(ang) * (r + 14)
			local tf = midF - math.cos(ang) * (r + 14)
			if not (tf < midF and math.abs(tx) < 22) then
				KimimaroProps.ForestTree(
					KimimaroLayout.ToCFrame(orig, tx, groundY, tf, math.deg(ang)),
					rng:NextNumber(1.22, 1.48),
					rng,
					false
				).Parent = propsFolder
			end
		end

		-- Flancos limpios de huesos y flores (cero polen ni animales)
		for _, side in ipairs({ -1, 1 }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, side * 46, groundY, midF - 14, side * 24), 1.22, rng).Parent = propsFolder
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, side * 28, groundY, midF - 24, 0), 8.0, 7, rng).Parent = propsFolder
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, side * 32, groundY, midF + 18, rng:NextNumber(0, 360)), 1.25, rng).Parent = propsFolder
			local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, side * 56, groundY, midF + 26, side * -20), 19, nil, false, false)
			if bamboo then bamboo.Parent = propsFolder end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) envuelto en costillas óseas DETRÁS de Kimimaro (KIMIMARO3.jpg)
		local p = KimimaroLayout.EXIT_PORTAL_LOCAL
		local exitPortal = KimimaroProps.GaaraExitPortal(
			KimimaroLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{
				Active = false,
				ArchHeight = 32,
				TargetLabel = "ARENA DE GAARA",
				SubLabel = "SELLADO — Derrota a Kimimaro",
			}
		)
		exitPortal.Parent = structuresFolder
	end
end

-- Genera las ofertas aleatorias de 1, 2 o 3 puertas (o 1 puerta de jefe antes de cámara 8)
function KimimaroStage.PickBranchOffers(
	roundNum: number,
	visitedTemplates: { [string]: boolean }?,
	candidateSlots: { CandidateSlot }?,
	isBeforeBoss: boolean?,
	rng: Random?
): { KimimaroLayout.DoorOffer }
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
	local r = rng or offerRng
	local function shuffle<T>(arr: { T })
		for i = #arr, 2, -1 do
			local j = r:NextInteger(1, i)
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

	local offers: { KimimaroLayout.DoorOffer } = {}
	local visited = visitedTemplates or {}

	if isBeforeBoss or roundNum >= KimimaroLayout.TOTAL_ANTECHAMBERS then
		local chosenSlot = orderedSlots[1]
		local meta = KimimaroLayout.SlotMeta[chosenSlot.Slot]
		local bossDef = KimimaroLayout.Templates[KimimaroLayout.BOSS_TEMPLATE_ID]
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

	local doorCount = KimimaroLayout.RollDoorCount(roundNum, r)
	local bayIndices = KimimaroLayout.GetActiveDoorBayIndices(doorCount, r)
	local usedTemplates: { [string]: boolean } = {}
	for k, v in pairs(visited) do
		usedTemplates[k] = v
	end

	local eventOffered = false
	for idx, bayIndex in ipairs(bayIndices) do
		local chosenSlot = orderedSlots[((idx - 1) % #orderedSlots) + 1]
		local meta = KimimaroLayout.SlotMeta[chosenSlot.Slot]

		local roll = r:NextNumber()
		local makeEvent = false
		if not eventOffered then
			if doorCount >= 2 and idx == #bayIndices and (roundNum == 2 or roundNum == 4 or roll < 0.55) then
				makeEvent = true
			elseif doorCount == 1 and roundNum >= 2 and roundNum <= 6 and roll < 0.22 then
				makeEvent = true
			end
		end

		local category: KimimaroLayout.ChamberCategory = if makeEvent then "Event" else "Combat"
		if makeEvent then
			eventOffered = true
		end

		local targetId = KimimaroLayout.PickTemplateId(category, usedTemplates, r, nil)
		usedTemplates[targetId] = true
		local targetDef = KimimaroLayout.Templates[targetId]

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

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = KimimaroLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en KimimaroLayout: " .. tostring(templateId))

	local chamberModel = Instance.new("Model")
	chamberModel.Name = "ActiveChamber"
	chamberModel:SetAttribute("TemplateId", z.Id)
	chamberModel:SetAttribute("DisplayName", z.DisplayName)
	chamberModel:SetAttribute("Category", z.Category)
	chamberModel:SetAttribute("EventKind", z.EventKind or "")
	chamberModel:SetAttribute("ChamberNumber", roundNum)
	chamberModel:SetAttribute("BoundsCenter", KimimaroLayout.ToWorld(orig, z.CenterX, KimimaroLayout.GROUND_Y, z.CenterF))
	chamberModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 60, z.MaxF - z.MinF))
	chamberModel.WorldPivot = KimimaroLayout.ToCFrame(orig, z.CenterX, KimimaroLayout.GROUND_Y, z.CenterF, 0)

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

-- Intercambia atómicamente la cámara activa sobre Origin sin reconstruir Terrain
function KimimaroStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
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
	KimimaroStage.ApplyZoneLighting(templateId)

	local zoneDef = KimimaroLayout.Templates[templateId]
	if zoneDef then
		KimimaroHazards.StartForChamber(stage, newChamber, zoneDef)
	end

	return newChamber
end

-- Coloca las 1, 2 o 3 puertas (y sella las bahías sobrantes) dentro de la cámara activa
function KimimaroStage.SetupBranchDoors(stage: Model, doorOffers: { KimimaroLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber")
	if not chamber then
		return
	end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then KimimaroLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then
		return
	end

	local orig = stage:GetPivot().Position
	local groundY = KimimaroLayout.GROUND_Y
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

	local offerByBay: { [number]: KimimaroLayout.DoorOffer } = {}
	for _, offer in ipairs(doorOffers) do
		offerByBay[offer.DoorIndex] = offer
	end
	stageDoorOffers[stage] = table.clone(doorOffers)
	chamber:SetAttribute("DoorCount", #doorOffers)

	for _, bay in ipairs(z.DoorBays) do
		local bayY = groundY + (bay.ElevatedY or 0)
		local bayCf = KimimaroLayout.ToCFrame(orig, bay.X, bayY, bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]

		if offer then
			if bay.ElevatedY and bay.ElevatedY > 0 then
				local step = makePart(
					Vector3.new(bay.Width + 6, bay.ElevatedY, 7),
					KimimaroLayout.ToCFrame(orig, bay.X, groundY + bay.ElevatedY * 0.5, bay.F + 1.2, bay.YawDeg),
					{
						Name = "DoorStepPlinth_" .. tostring(bay.Index),
						Material = Enum.Material.Cobblestone,
						Color = Palette.MossStoneDark,
						CanCollide = true,
						CanTouch = false,
						CanQuery = false,
						CastShadow = false,
					}
				)
				step.Parent = doorsFolder
			end

			local gateStyle: KimimaroLayout.GateStyle = if offer.TargetCategory == "Boss"
				then "BossKimimaro"
				elseif offer.TargetCategory == "Event" then "Event"
				else "Combat"

			local gate = KimimaroProps.AbilityDoorGate(bayCf, {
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

			local pathSpan = KimimaroProps.ConnectingForestPath(bayCf, bay.Width + 4, 62, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index)
			pathSpan.Parent = doorsFolder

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
				CollectionService:AddTag(gateBlocker, "KimimaroZoneGate")
				gateBlocker.Parent = boundsFolder
			end
		else
			KimimaroProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end

	KimimaroStage.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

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
		threshold.Transparency = if locked then 1 else 0.52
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

function KimimaroStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?)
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

function KimimaroStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle }
	local handles: { DoorTriggerHandle } = {}
	local chamber = stage:FindFirstChild("ActiveChamber")
	local doorsFolder = if chamber then chamber:FindFirstChild("Doors") else nil
	local offers = stageDoorOffers[stage] or {}
	local offerByBay: { [number]: KimimaroLayout.DoorOffer } = {}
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

-- Construye el escenario base de Kimimaro (pradera + horizonte lejano + cámara inicial)
function KimimaroStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or KimimaroLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		KimimaroLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		KimimaroLayout.USE_HUNYUAN_MESHES = true
	end

	KimimaroStage.Clear(orig)
	if shouldApplyLighting then
		KimimaroStage.ApplyLighting()
	end
	KimimaroStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "KimimaroStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	buildForestBackdrop(orig).Parent = stage

	local initialTemplateId = (options and options.InitialTemplateId) or KimimaroLayout.PickInitialTemplateId()
	if not KimimaroLayout.Templates[initialTemplateId] then
		initialTemplateId = KimimaroLayout.PickInitialTemplateId()
	end
	KimimaroStage.LoadChamber(stage, initialTemplateId, 1, createSpawnLocation)

	return stage
end

-- Helpers de consulta del estado activo
function KimimaroStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	if typeof(id) == "string" and KimimaroLayout.Templates[id] then
		return id
	end
	return KimimaroLayout.DEFAULT_START_TEMPLATE_ID
end

function KimimaroStage.GetActiveZoneDef(stage: Model): KimimaroLayout.ZoneDef
	local id = KimimaroStage.GetActiveTemplateId(stage)
	return KimimaroLayout.Templates[id]
end

function KimimaroStage.IsActiveEventChamber(stage: Model): boolean
	return KimimaroStage.GetActiveZoneDef(stage).Category == "Event"
end

function KimimaroStage.GetActiveEventLabel(stage: Model): string?
	local z = KimimaroStage.GetActiveZoneDef(stage)
	if z.Category ~= "Event" then
		return nil
	end
	return z.EventDescription or z.DisplayName
end

function KimimaroStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position
	local z = KimimaroStage.GetActiveZoneDef(stage)
	return KimimaroLayout.ToWorld(orig, 0, KimimaroLayout.GROUND_Y + 3, z.EntryF)
end

function KimimaroStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position
	local z = KimimaroStage.GetActiveZoneDef(stage)
	local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = KimimaroLayout.EXIT_PORTAL_LOCAL
			exitPos = KimimaroLayout.ToWorld(orig, p.X, KimimaroLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = stageDoorOffers[stage]
			local targetBay: KimimaroLayout.DoorBayDef? = nil
			if offers and #offers > 0 then
				for _, b in ipairs(z.DoorBays) do
					if b.Index == offers[1].DoorIndex then
						targetBay = b
						break
					end
				end
			end
			local bay = targetBay or z.DoorBays[2] or z.DoorBays[1]
			local bayCf = KimimaroLayout.ToCFrame(orig, bay.X, KimimaroLayout.GROUND_Y + 4, bay.F, bay.YawDeg)
			exitPos = (bayCf * CFrame.new(0, 0, 2)).Position
		end
	end
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = KimimaroLayout.ToWorld(orig, z.CenterX, KimimaroLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

-- API compatible con NarutoArcRegistry / llamadas estándar
function KimimaroStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #KimimaroStage.ROUND_ZONES)
	return KimimaroStage.ROUND_ZONES[idx]
end

function KimimaroStage.GetZoneDef(zoneId: string): KimimaroLayout.ZoneDef?
	return KimimaroLayout.Templates[zoneId] or KimimaroLayout.Templates[KimimaroLayout.DEFAULT_START_TEMPLATE_ID]
end

function KimimaroStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Templates[zoneId]
	local entryF = if z then z.EntryF else 16
	return KimimaroLayout.ToWorld(orig, 0, KimimaroLayout.GROUND_Y + 3, entryF)
end

function KimimaroStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Templates[zoneId] or KimimaroLayout.Templates[KimimaroLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then
		local p = KimimaroLayout.EXIT_PORTAL_LOCAL
		exitPos = KimimaroLayout.ToWorld(orig, p.X, KimimaroLayout.GROUND_Y + 5, p.F)
	end
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = KimimaroLayout.ToWorld(orig, z.CenterX, KimimaroLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

function KimimaroStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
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
		table.insert(spawns, KimimaroStage.GetActiveZoneBounds(stage, false).Center)
	end
	return spawns
end

function KimimaroStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber")
	local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local b = KimimaroLayout.BOSS_SPAWN_LOCAL
	return KimimaroLayout.ToWorld(orig, b.X, KimimaroLayout.GROUND_Y + KimimaroLayout.BOSS_MOUND_HEIGHT + 1, b.F)
end

function KimimaroStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart?
	local handles = KimimaroStage.GetDoorTriggers(stage)
	if #handles > 0 then
		return handles[1].Trigger
	end
	return nil
end

function KimimaroStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?)
	KimimaroStage.SetBranchDoorsLocked(stage, lockExit, instant)
end

function KimimaroStage.IsEventChamber(zoneId: string): boolean
	local z = KimimaroLayout.Templates[zoneId]
	return z ~= nil and z.Category == "Event"
end

function KimimaroStage.GetExitPortal(stage: Model): Model?
	local chamber = stage:FindFirstChild("ActiveChamber")
	local structures = if chamber then chamber:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("GaaraExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function KimimaroStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = KimimaroStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("GaaraPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

-- Activa o desactiva el portal 3D hacia la Arena de Gaara detrás de Kimimaro
function KimimaroStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = KimimaroStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalGold else Palette.PortalDormant
		local targetTransparency = if active then 0.20 else 0.86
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
			light.Brightness = if active then 3.6 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 24 else 0
			if active then
				particles:Emit(18)
			end
		end

		local prompt = core:FindFirstChild("GaaraPortalPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.54 else 1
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

	local trigger = portal:FindFirstChild("GaaraPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalCoreLight else Color3.fromRGB(204, 206, 198)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Kimimaro"
			statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
		end
	end
end

-- Enlaza automáticamente la derrota del modelo de Kimimaro con la activación del portal 3D hacia Gaara
function KimimaroStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	KimimaroStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			KimimaroStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = KimimaroStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("GaaraPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return KimimaroStage
