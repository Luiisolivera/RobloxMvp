--!strict
-- Orquestador principal para construir el escenario de Zabuza (Gran Puente de la Tierra de las Olas).
-- 4 cámaras previas de combate + 5.ª cámara (Altar de la Niebla — Zabuza).
-- Detrás de Zabuza reposa el portal 3D hecho con Hunyuan (01_rift_portal_arch),
-- que permanece sellado mientras el jefe vive y se activa automáticamente al derrotarlo.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local ZabuzaLayout = require(script.Parent:WaitForChild("ZabuzaLayout"))
local ZabuzaProps = require(script.Parent:WaitForChild("ZabuzaProps"))

local Palette = ZabuzaLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local ZabuzaStage = {}

ZabuzaStage.ROUND_ZONES = ZabuzaLayout.ChamberOrder

local gateAnimTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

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

local function makeZoneGate(origin: Vector3, x: number, f: number, width: number, zoneId: string, role: string): Part
	local cf = ZabuzaLayout.ToCFrame(origin, x, ZabuzaLayout.DECK_Y + 10, f, 0)
	local gate = makePart(Vector3.new(width, 20, 2.2), cf, {
		Name = "ZoneGate_" .. role,
		Material = Enum.Material.ForceField,
		Color = Palette.SealSealed,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	gate:SetAttribute("ZoneId", zoneId)
	gate:SetAttribute("GateRole", role)
	CollectionService:AddTag(gate, "ZabuzaZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: ZabuzaLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 24) - 1, 14, 7),
		ZabuzaLayout.ToCFrame(origin, 0, ZabuzaLayout.DECK_Y + 7, z.MaxF + 4.5, 0),
		{
			Name = "GateExitTrigger",
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = true,
			CastShadow = false,
		}
	)
	trigger:SetAttribute("ZoneId", z.Id)
	trigger:SetAttribute("NextChamberNumber", nextChamber)
	CollectionService:AddTag(trigger, "ZabuzaGateTrigger")
	return trigger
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

-- Limpia el modelo ZabuzaStage previo, sus efectos de iluminación y el Terrain por bloques
function ZabuzaStage.Clear(origin: Vector3?)
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("ZabuzaStage")
	if existing then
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

-- Aplica iluminación nublada y neblina azul-plata de la Tierra de las Olas (ZABUZA1–3.jpg)
function ZabuzaStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 14.2
	Lighting.GeographicLatitude = 36
	Lighting.Brightness = 1.9
	Lighting.Ambient = Color3.fromRGB(112, 128, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(142, 162, 174)
	Lighting.ExposureCompensation = 0.05
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.35

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.42
	atmosphere.Offset = 0.15
	atmosphere.Color = Palette.MistColor
	atmosphere.Decay = Color3.fromRGB(130, 152, 166)
	atmosphere.Glare = 0.12
	atmosphere.Haze = 2.4

	local cc = Lighting:FindFirstChild("ZabuzaColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ZabuzaColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = -0.08
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(228, 240, 248)

	local bloom = Lighting:FindFirstChild("ZabuzaBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "ZabuzaBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.48
	bloom.Size = 22
	bloom.Threshold = 1.25

	local clouds = workspace.Terrain:FindFirstChild("ZabuzaClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "ZabuzaClouds"
	end
	clouds.Cover = 0.78
	clouds.Density = 0.48
	clouds.Color = Color3.fromRGB(210, 224, 232)
	clouds.Parent = workspace.Terrain
end

-- Ajusta la densidad de niebla según la cámara activa (se vuelve más espesa cerca de Zabuza)
function ZabuzaStage.ApplyZoneLighting(zoneId: string)
	local profile = ZabuzaLayout.ZoneLightingProfiles[zoneId]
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

-- Construye el mar gris-azulado bajo el puente y la costa lejana envuelta en niebla (ZABUZA1.jpg)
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

	-- Extensión marina por franjas bajo todo el recorrido del Gran Puente
	local chunk = 320
	for fStart = -200, 1000, chunk do
		local fEnd = math.min(1000, fStart + chunk)
		fillTerrainBlock(orig, -440, 440, waterY - 12, waterY, fStart, fEnd, Enum.Material.Water)
		task.wait()
	end

	-- Acantilados costeros lejanos a la izquierda (-X) como en ZABUZA1.jpg
	fillTerrainBlock(orig, -420, -210, waterY - 6, waterY + 26, 20, 420, Enum.Material.Rock)
	fillTerrainBlock(orig, -420, -225, waterY + 26, waterY + 34, 40, 390, Enum.Material.Grass)
	task.wait()
end

-- Construye los muros invisibles de perímetro, compuertas y trigger de salida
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
		local entryHalf = (z.EntryWidth or 26) * 0.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = ZabuzaLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				ZabuzaLayout.ToWorld(orig, side * 20, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(14, wallH, thick),
				0,
				if side == -1 then "EntryFlankLeft" else "EntryFlankRight"
			).Parent = boundsFolder
		end

		makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 26, z.Id, "Entry").Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(ZabuzaLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(ZabuzaLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(ZabuzaLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(ZabuzaLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(ZabuzaLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(ZabuzaLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(ZabuzaLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(ZabuzaLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(ZabuzaLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

-- Marcadores de spawn de jugadores, enemigos y Zabuza
local function buildZoneMarkers(orig: Vector3, z: ZabuzaLayout.ZoneDef, markersFolder: Folder)
	local deckY = ZabuzaLayout.DECK_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, deckY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, deckY, 16, z.Id, "ZabuzaPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or 72) - 18
		for i = 1, 4 do
			local ang = (i - 1) * (math.pi * 2 / 4) + 0.78
			local sx = z.CenterX + math.cos(ang) * (r * 0.75)
			local sf = z.CenterF + math.sin(ang) * (r * 0.75)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, deckY, sf, z.Id, "ZabuzaEnemySpawn").Parent = markersFolder
		end
		local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, deckY + ZabuzaLayout.BOSS_DAIS_HEIGHT, b.F, z.Id, "ZabuzaBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 14
	local rf = (z.MaxF - z.MinF) * 0.5 - 16
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, deckY, sf, z.Id, "ZabuzaEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: ZabuzaLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= ZabuzaLayout.TOTAL_CHAMBERS then
		return "ALTAR DE LA NIEBLA · ZABUZA"
	end
	return string.format("CÁMARA %d · PUENTE", nextNum)
end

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

	-- 1. Cubierta del puente + barandillas de piedra + arcos bajo la plataforma
	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius
		-- Base circular ancha de la arena de Zabuza
		local disc = makePart(Vector3.new(3.6, r * 2.1, r * 2.1), ZabuzaLayout.ToCFrame(orig, 0, deckY - 1.8, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BossBridgeDisc",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Concrete,
			Color = Palette.StoneDeck,
		})
		disc.Parent = structuresFolder

		-- Pilastra circular central sumergida en el mar
		local subPier = makePart(Vector3.new(dropToWater + 12, r * 1.65, r * 1.65), ZabuzaLayout.ToCFrame(orig, 0, deckY - 3.6 - (dropToWater + 12) * 0.5, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BossBridgeSubPier",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Rock,
			Color = Palette.StoneWet,
		})
		subPier.CanCollide = false
		subPier.Parent = structuresFolder

		-- Barandillas perimetrales dejando libre el acceso desde C4
		local segs = 14
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r + 1.2)
			local lf = midF - math.cos(ang) * (r + 1.2)
			if not (lf < midF and math.abs(lx) < 16) then
				local segLen = (2 * math.pi * (r + 1.2)) / segs
				ZabuzaProps.StoneBalusterRailing(
					ZabuzaLayout.ToCFrame(orig, lx, deckY, lf, math.deg(ang) + 90),
					segLen,
					false
				).Parent = structuresFolder
			end
		end
	else
		ZabuzaProps.BridgeDeckSection(ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0), width + 4, length + 2, true).Parent = structuresFolder
		ZabuzaProps.BridgeArchPier(ZabuzaLayout.ToCFrame(orig, 0, deckY, midF, 0), width + 4, dropToWater).Parent = structuresFolder

		-- Barandillas laterales a lo largo del tramo
		local damagedSides = (preset == "Z1_Apron" or preset == "Z2_Scaffolding")
		ZabuzaProps.StoneBalusterRailing(ZabuzaLayout.ToCFrame(orig, z.MinX - 0.6, deckY, midF, 0), length - 2, damagedSides).Parent = structuresFolder
		ZabuzaProps.StoneBalusterRailing(ZabuzaLayout.ToCFrame(orig, z.MaxX + 0.6, deckY, midF, 0), length - 2, false).Parent = structuresFolder
	end

	-- 2. Si es un pasillo de puente (Zabuza_C1..C4)
	if z.ZoneType == "Corridor" then
		if z.Id == "Zabuza_C4" then
			-- Avenida recta hacia el altar circular de Zabuza (fiel a ZABUSA2.jpg)
			ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MinF + 14, 0), z.MaxX + 1.5).Parent = structuresFolder
			ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MaxF - 14, 0), z.MaxX + 1.5).Parent = structuresFolder
			ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 9, deckY - 1, midF, 0), 28, 3).Parent = propsFolder
			ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MaxX + 9, deckY - 1, midF, 0), 28, 3).Parent = propsFolder
			ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -22, deckY + 6, midF, 0), Vector3.new(18, 12, length + 8), 10).Parent = propsFolder
			ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 22, deckY + 6, midF, 0), Vector3.new(18, 12, length + 8), 10).Parent = propsFolder
		else
			ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 7, deckY - 2, midF, 0), 18, 2).Parent = propsFolder
			local lantern = ZabuzaProps.PropMesh("43_stone_lantern_toro", ZabuzaLayout.ToCFrame(orig, z.MaxX - 3.5, deckY, midF, 0), 8.2)
			if lantern then lantern.Parent = propsFolder end
			ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 4, midF, 0), Vector3.new(width + 26, 8, length), 6).Parent = propsFolder
		end
		return
	end

	-- 3. Puerta de salida sellable en las cámaras 1–4
	if z.ExitWidth then
		local style: ZabuzaLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = ZabuzaProps.ChamberSealGate(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MaxF, 0), {
			OpeningWidth = z.ExitWidth,
			WallLength = width + 6,
			Style = style,
			Label = getExitGateLabel(z),
			SubLabel = "SELLADA — Derrota a los enemigos",
			Locked = true,
		})
		exitGate.Name = "ExitSealGate"
		exitGate.Parent = structuresFolder
	end

	-- 4. Decoración específica de cada cámara basada en las 3 referencias
	if preset == "Z1_Apron" then
		-- Spawn en el extremo frontal mirando hacia las grúas, barricadas y el puente lejano (ZABUZA1.jpg)
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "ZabuzaSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = ZabuzaLayout.ToCFrame(orig, 0, deckY + 0.5, 16, 0)
			spawnLoc.Material = Enum.Material.Slate
			spawnLoc.Color = Palette.StoneSlabDark
			spawnLoc.Parent = structuresFolder
		end

		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 6.5, deckY - 3, midF - 12, 0), 17, 2).Parent = propsFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MaxX + 6.5, deckY - 3, midF - 10, 0), 17, 2).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, midF + 18, -145), 1.05).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 10, deckY, midF + 26, -35), 0.92).Parent = propsFolder

		ZabuzaProps.TimberPlankBarrier(ZabuzaLayout.ToCFrame(orig, z.MinX + 11, deckY, midF - 24, 18), 11).Parent = propsFolder
		ZabuzaProps.TimberPlankBarrier(ZabuzaLayout.ToCFrame(orig, z.MaxX - 11, deckY, midF - 18, -16), 10).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MinX + 14, deckY, midF + 6, 12), true).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, z.MaxX - 15, deckY, midF - 28, -22), true).Parent = propsFolder
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, z.MaxX - 14, deckY, midF - 4, 8), 1.15).Parent = propsFolder
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, z.MinX + 16, deckY, midF + 30, 86)).Parent = propsFolder
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, z.MaxX - 16, deckY, midF + 30, 94)).Parent = propsFolder

		-- Tramo lejano del puente roto en el horizonte costero (ZABUZA1.jpg)
		ZabuzaProps.DistantBridgeSpan(ZabuzaLayout.ToCFrame(orig, -135, deckY + 2, midF + 165, 22), 140).Parent = propsFolder
		ZabuzaProps.DistantBridgeSpan(ZabuzaLayout.ToCFrame(orig, 165, deckY - 1, midF + 210, -14), 120).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -90, deckY + 6, midF + 110, 0), Vector3.new(120, 14, 110), 8).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 90, deckY + 5, midF + 110, 0), Vector3.new(120, 14, 110), 8).Parent = propsFolder

	elseif preset == "Z2_Scaffolding" then
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MinX - 6, deckY - 2, midF - 22, 0), 22, 3).Parent = propsFolder
		ZabuzaProps.ScaffoldingTower(ZabuzaLayout.ToCFrame(orig, z.MaxX + 6, deckY - 2, midF + 20, 0), 22, 3).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MinX + 9, deckY, midF + 24, 30), 1.0).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, -26, deckY, midF - 18, 22), true).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, 26, deckY, midF + 18, -14), true).Parent = propsFolder
		local barrierL = ZabuzaProps.PropMesh("38_concrete_jersey_barrier", ZabuzaLayout.ToCFrame(orig, -22, deckY, midF + 16, 15), 4.0, nil, true)
		if barrierL then barrierL.Parent = propsFolder end
		local stakeR = ZabuzaProps.PropMesh("37_wooden_stake_barricade", ZabuzaLayout.ToCFrame(orig, 24, deckY, midF - 20, -25), 5.0, nil, true)
		if stakeR then stakeR.Parent = propsFolder end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 5, midF, 0), Vector3.new(width + 40, 10, length), 7).Parent = propsFolder

	elseif preset == "Z3_Cargo" then
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, -32, deckY, midF - 14, -10), 1.25).Parent = propsFolder
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, 32, deckY, midF + 18, 18), 1.15).Parent = propsFolder
		ZabuzaProps.TimberBundle(ZabuzaLayout.ToCFrame(orig, -24, deckY, midF + 24, 80)).Parent = propsFolder
		ZabuzaProps.WoodenCrane(ZabuzaLayout.ToCFrame(orig, z.MaxX - 10, deckY, midF - 18, -130), 1.12).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, 26, deckY, midF + 30, 8), true).Parent = propsFolder
		local sandbags = ZabuzaProps.PropMesh("36_sandbag_barricade", ZabuzaLayout.ToCFrame(orig, -18, deckY, midF - 28, -12), 3.6, nil, true)
		if sandbags then sandbags.Parent = propsFolder end
		local rubble = ZabuzaProps.PropMesh("27_rubble_pile", ZabuzaLayout.ToCFrame(orig, 34, deckY, midF - 24, 30), 4.2, nil, true)
		if rubble then rubble.Parent = propsFolder end
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -36, deckY + 5, midF, 0), Vector3.new(28, 10, length + 10), 8).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 36, deckY + 5, midF, 0), Vector3.new(28, 10, length + 10), 8).Parent = propsFolder

	elseif preset == "Z4_Approach" then
		-- Preparación dramática hacia el corredor y la cámara de Zabuza (ZABUSA2.jpg)
		ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MinF + 26, 0), z.MaxX - 4).Parent = structuresFolder
		ZabuzaProps.GantryArch(ZabuzaLayout.ToCFrame(orig, 0, deckY, z.MaxF - 26, 0), z.MaxX - 4).Parent = structuresFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, -18, deckY, z.MaxF - 14, 0)).Parent = propsFolder
		ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, 18, deckY, z.MaxF - 14, 0)).Parent = propsFolder
		ZabuzaProps.StackedStoneBlocks(ZabuzaLayout.ToCFrame(orig, -30, deckY, midF, 14), 1.1).Parent = propsFolder
		ZabuzaProps.SupplyCluster(ZabuzaLayout.ToCFrame(orig, 30, deckY, midF - 12, -20), true).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 6, midF, 0), Vector3.new(width + 48, 12, length + 12), 11).Parent = propsFolder

	elseif preset == "Z5_ZabuzaBoss" then
		-- Plataforma circular elevada de Zabuza (ZABUSA2.jpg)
		local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
		ZabuzaProps.BossDais(
			ZabuzaLayout.ToCFrame(orig, b.X, deckY, b.F, 0),
			16,
			ZabuzaLayout.BOSS_DAIS_HEIGHT
		).Parent = structuresFolder

		-- Torres braceras simétricas flanqueando el camino hacia el portal (ZABUSA3.jpg)
		for _, off in ipairs({
			{ -18, b.F - 26 }, { 18, b.F - 26 },
			{ -22, b.F + 26 }, { 22, b.F + 26 },
		}) do
			ZabuzaProps.PortalFlankBrazier(ZabuzaLayout.ToCFrame(orig, off[1], deckY, off[2], 0)).Parent = propsFolder
		end

		-- Columnas de piedra rotas en el borde lateral para dar silueta sin tapar el portal
		for _, side in ipairs({ -1, 1 }) do
			local col = ZabuzaProps.PropMesh("20_broken_column", ZabuzaLayout.ToCFrame(orig, side * 44, deckY, midF + 4, side * 18), 11.5)
			if col then col.Parent = propsFolder end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) DETRÁS de Zabuza (ZABUSA3.jpg)
		-- Inicia SELLADO/APAGADO hasta que Zabuza sea derrotado.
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

		-- Niebla densa rodeando la arena de Zabuza
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, -56, deckY + 6, midF, 0), Vector3.new(44, 16, 130), 12).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 56, deckY + 6, midF, 0), Vector3.new(44, 16, 130), 12).Parent = propsFolder
		ZabuzaProps.MistVolume(ZabuzaLayout.ToCFrame(orig, 0, deckY + 8, p.F + 24, 0), Vector3.new(96, 18, 42), 14).Parent = propsFolder
	end
end

-- Construye una zona individual en subcarpetas limpias sin congelar Studio
function ZabuzaStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en ZabuzaLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", ZabuzaLayout.ToWorld(orig, z.CenterX, ZabuzaLayout.DECK_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 60, z.MaxF - z.MinF))
	zoneModel.WorldPivot = ZabuzaLayout.ToCFrame(orig, z.CenterX, ZabuzaLayout.DECK_Y, z.CenterF, 0)
	zoneModel.Parent = stage

	local structuresFolder = Instance.new("Folder")
	structuresFolder.Name = "Structures"

	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"

	local boundsFolder = Instance.new("Folder")
	boundsFolder.Name = "Bounds"

	local markersFolder = Instance.new("Folder")
	markersFolder.Name = "Markers"

	populateZoneGeometry(orig, z, structuresFolder, propsFolder, createSpawnLocation)
	buildZoneBounds(orig, z, boundsFolder)
	buildZoneMarkers(orig, z, markersFolder)

	structuresFolder.Parent = zoneModel
	task.wait()
	propsFolder.Parent = zoneModel
	task.wait()
	boundsFolder.Parent = zoneModel
	markersFolder.Parent = zoneModel
	task.wait()

	return zoneModel
end

-- Construye el escenario completo de Zabuza (4 cámaras previas + Cámara 5 Zabuza + Portal 3D)
function ZabuzaStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or ZabuzaLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		ZabuzaLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		ZabuzaLayout.USE_HUNYUAN_MESHES = true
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

	for _, zoneId in ipairs(ZabuzaLayout.ZoneOrder) do
		ZabuzaStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function ZabuzaStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #ZabuzaStage.ROUND_ZONES)
	return ZabuzaStage.ROUND_ZONES[idx]
end

function ZabuzaStage.GetZoneDef(zoneId: string): ZabuzaLayout.ZoneDef?
	return ZabuzaLayout.Zones[zoneId]
end

function ZabuzaStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 16 else 16
	return ZabuzaLayout.ToWorld(orig, 0, ZabuzaLayout.DECK_Y + 3, entryF)
end

function ZabuzaStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = ZabuzaLayout.EXIT_PORTAL_LOCAL
		return ZabuzaLayout.ToWorld(orig, p.X, ZabuzaLayout.DECK_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return ZabuzaLayout.ToWorld(orig, 0, ZabuzaLayout.DECK_Y + 4, z.MaxF - 2)
end

function ZabuzaStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local z = ZabuzaLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en ZabuzaLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = ZabuzaLayout.ToWorld(orig, z.CenterX, ZabuzaLayout.DECK_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then ZabuzaStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function ZabuzaStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}
	local zoneModel = stage:FindFirstChild(zoneId)
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	if markers then
		for _, child in ipairs(markers:GetChildren()) do
			if child:IsA("BasePart") and string.sub(child.Name, 1, 11) == "EnemySpawn_" then
				table.insert(spawns, child.Position + Vector3.new(0, 1, 0))
			end
		end
	end
	if #spawns == 0 then
		table.insert(spawns, ZabuzaStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function ZabuzaStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Zabuza_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or ZabuzaLayout.DEFAULT_ORIGIN
	local b = ZabuzaLayout.BOSS_SPAWN_LOCAL
	return ZabuzaLayout.ToWorld(orig, b.X, ZabuzaLayout.DECK_Y + ZabuzaLayout.BOSS_DAIS_HEIGHT + 1, b.F)
end

function ZabuzaStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function ZabuzaStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Zabuza_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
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

-- Anima la apertura/cierre de las hojas corredizas de una puerta de piedra
local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossZabuza" then Palette.PortalCyan else Palette.SealOpen)

	local barrier = gateModel:FindFirstChild("SealBarrier")
	if barrier and barrier:IsA("BasePart") then
		barrier.CanCollide = locked
		barrier.Transparency = if locked then 0.45 else 1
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
			local statusLbl = if gui then gui:FindFirstChild("Status") else nil
			if statusLbl and statusLbl:IsA("TextLabel") then
				statusLbl.Text = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza"
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Color3.fromRGB(130, 245, 224)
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
						TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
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

function ZabuzaStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
	local zoneModel = stage:FindFirstChild(zoneId)
	if not zoneModel then
		return
	end

	local bounds = zoneModel:FindFirstChild("Bounds")
	if bounds then
		local entryGate = bounds:FindFirstChild("ZoneGate_Entry")
		if entryGate and entryGate:IsA("BasePart") then
			entryGate.CanCollide = lockEntry
			entryGate.Transparency = if lockEntry then 0.55 else 1
		end
		local exitGate = bounds:FindFirstChild("ZoneGate_Exit")
		if exitGate and exitGate:IsA("BasePart") then
			exitGate.CanCollide = lockExit
			exitGate.Transparency = 1
		end
	end

	local structures = zoneModel:FindFirstChild("Structures")
	local sealGate = if structures then structures:FindFirstChild("ExitSealGate") else nil
	if sealGate and sealGate:IsA("Model") then
		applySealGateState(sealGate, lockExit, instant)
	end
end

-- Activa o desactiva el portal 3D de Hunyuan (01_rift_portal_arch) detrás de Zabuza.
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

-- Enlaza automáticamente la derrota del modelo de Zabuza con la activación del portal 3D detrás de él.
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
