--!strict
-- Orquestador principal para construir el escenario de Gaara (Estadio de los Exámenes Chunin).
-- 4 cámaras previas de combate + Cámara 5 GIGANTE (264 studs de diámetro) diseñada para
-- Fase 1 (Gaara) y Fase 2 gigante (Shukaku).
-- Detrás del jefe reposa el portal 3D Hunyuan (01_rift_portal_arch) que se activa al vencerlo.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local GaaraLayout = require(script.Parent:WaitForChild("GaaraLayout"))
local GaaraProps = require(script.Parent:WaitForChild("GaaraProps"))

local Palette = GaaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local GaaraStage = {}

GaaraStage.ROUND_ZONES = GaaraLayout.ChamberOrder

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
	local cf = GaaraLayout.ToCFrame(origin, x, GaaraLayout.GROUND_Y + 12, f, 0)
	local gate = makePart(Vector3.new(width, 24, 2.2), cf, {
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
	CollectionService:AddTag(gate, "GaaraZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: GaaraLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 26) - 1, 16, 7),
		GaaraLayout.ToCFrame(origin, 0, GaaraLayout.GROUND_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "GaaraGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), GaaraLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(GaaraLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

function GaaraStage.Clear(origin: Vector3?)
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("GaaraStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "GaaraColorCorrection", "GaaraBloom", "GaaraSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("GaaraClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = GaaraLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

-- Atardecer dorado cálido del desierto (GAARA1–3.jpg)
function GaaraStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 16.9
	Lighting.GeographicLatitude = 24
	Lighting.Brightness = 2.65
	Lighting.Ambient = Color3.fromRGB(138, 112, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(182, 148, 106)
	Lighting.ExposureCompensation = 0.08
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.30

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.16
	atmosphere.Color = Color3.fromRGB(242, 204, 144)
	atmosphere.Decay = Color3.fromRGB(206, 152, 94)
	atmosphere.Glare = 0.38
	atmosphere.Haze = 2.0

	local cc = Lighting:FindFirstChild("GaaraColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "GaaraColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.12
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(255, 240, 214)

	local bloom = Lighting:FindFirstChild("GaaraBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "GaaraBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.35

	local clouds = workspace.Terrain:FindFirstChild("GaaraClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "GaaraClouds"
	end
	clouds.Cover = 0.36
	clouds.Density = 0.30
	clouds.Color = Color3.fromRGB(255, 228, 180)
	clouds.Parent = workspace.Terrain
end

function GaaraStage.ApplyZoneLighting(zoneId: string)
	local profile = GaaraLayout.ZoneLightingProfiles[zoneId]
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

	local clouds = workspace.Terrain:FindFirstChild("GaaraClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Desierto dorado continuo y dunas/acantilados exteriores rodeando el estadio gigante de Shukaku
function GaaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Sand, Palette.SandGolden)
	terrain:SetMaterialColor(Enum.Material.Sandstone, Palette.SandstoneMid)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.SandstoneDark)

	local chunk = 360
	for fStart = -200, 1560, chunk do
		local fEnd = math.min(1560, fStart + chunk)
		fillTerrainBlock(orig, -460, 460, -20, 0, fStart, fEnd, Enum.Material.Sand)
		task.wait()
	end

	-- Acantilados/mesetas de arenisca lejanas flanqueando el estadio ampliado
	fillTerrainBlock(orig, -460, -295, 0, 46, 860, 1440, Enum.Material.Sandstone)
	fillTerrainBlock(orig, 295, 460, 0, 46, 860, 1440, Enum.Material.Sandstone)
	fillTerrainBlock(orig, -340, 340, 0, 34, 1380, 1540, Enum.Material.Sand)
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: GaaraLayout.ZoneDef, boundsFolder: Folder)
	local groundY = GaaraLayout.GROUND_Y
	local wallH = 72
	local wallY = groundY + 34
	local thick = 5

	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius + thick * 0.5
		local segs = 32
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 2.0
		local entryHalf = (z.EntryWidth or 30) * 0.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = GaaraLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				GaaraLayout.ToWorld(orig, side * 24, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(18, wallH, thick),
				0,
				if side == -1 then "EntryFlankLeft" else "EntryFlankRight"
			).Parent = boundsFolder
		end

		makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 30, z.Id, "Entry").Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(GaaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(GaaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(GaaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(GaaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(GaaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(GaaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(GaaraLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(GaaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(GaaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: GaaraLayout.ZoneDef, markersFolder: Folder)
	local groundY = GaaraLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 16, z.Id, "GaaraPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or GaaraLayout.BOSS_ARENA_RADIUS) - 26
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "GaaraEnemySpawn").Parent = markersFolder
		end
		local b = GaaraLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY + GaaraLayout.BOSS_DAIS_HEIGHT, b.F, z.Id, "GaaraBossSpawn").Parent = markersFolder
		-- Marcador central amplio reservado para la aparición/transformación de Shukaku (Fase 2)
		makeMarker(orig, "ShukakuPhase2Anchor", 0, groundY, z.CenterF - 14, z.Id, "ShukakuSpawnAnchor").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 14
	local rf = (z.MaxF - z.MinF) * 0.5 - 16
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "GaaraEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: GaaraLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= GaaraLayout.TOTAL_CHAMBERS then
		return "ESTADIO CHUNIN · GAARA / SHUKAKU"
	end
	return string.format("CÁMARA %d · ARENA", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: GaaraLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(GaaraLayout.SEED + (z.ChamberNumber or 0) * 41 + #z.Id * 19)
	local groundY = GaaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		GaaraProps.SandstoneFloorGrid(GaaraLayout.ToCFrame(orig, 0, groundY, midF, 0), width + 2, length + 2).Parent = structuresFolder
	end

	-- Pasillos C1–C4
	if z.ZoneType == "Corridor" then
		if z.Id == "Gaara_C4" then
			-- Avenida monumental abriendo hacia el gigantesco Estadio Chunin (GAARA1.jpg)
			for _, lf in ipairs({ z.MinF + 14, z.MaxF - 14 }) do
				GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, -z.MaxX - 2, groundY, lf, 0), 42, false).Parent = structuresFolder
				GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, z.MaxX + 2, groundY, lf, 0), 42, false).Parent = structuresFolder
				GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, -z.MaxX + 4, groundY, lf, 0)).Parent = propsFolder
				GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, z.MaxX - 4, groundY, lf, 0)).Parent = propsFolder
			end
			GaaraProps.DesertDustVolume(GaaraLayout.ToCFrame(orig, 0, groundY + 10, midF, 0), Vector3.new(44, 14, length + 10), 18).Parent = propsFolder
		else
			for _, side in ipairs({ -1, 1 }) do
				GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * (z.MaxX + 2), groundY, midF, 0), 28, side == 1 and z.Id == "Gaara_C2").Parent = structuresFolder
				GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * (z.MaxX - 2), groundY, midF, 0), 14, 24, 3.2).Parent = propsFolder
				local jar = GaaraProps.PropMesh("48_ceramic_jar", GaaraLayout.ToCFrame(orig, side * (z.MaxX - 3.5), groundY, midF - 10, 0), 3.6, nil, true)
				if jar then jar.Parent = propsFolder end
			end
			GaaraProps.DesertDustVolume(GaaraLayout.ToCFrame(orig, 0, groundY + 8, midF, 0), Vector3.new(34, 10, length), 10).Parent = propsFolder
		end
		return
	end

	-- Puerta corrediza en cámaras 1–4
	if z.ExitWidth then
		local style: GaaraLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = GaaraProps.ChamberSealGate(GaaraLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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

	-- Gradas y dunas de arena compartidas en los flancos de las cámaras rectangulares
	if z.Shape == "Rect" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.ColiseumBleacherSegment(
				GaaraLayout.ToCFrame(orig, side * (width * 0.5 + 3), groundY, midF, if side == -1 then -90 else 90),
				length - 6,
				preset == "G2_Bleachers" or preset == "G4_ColiseumGate"
			).Parent = structuresFolder
			GaaraProps.SandDrift(
				GaaraLayout.ToCFrame(orig, side * (width * 0.5 - 8), groundY, midF + rng:NextNumber(-14, 14), 0),
				26,
				36,
				4.2
			).Parent = propsFolder
		end
		GaaraProps.DesertDustVolume(GaaraLayout.ToCFrame(orig, 0, groundY + 12, midF, 0), Vector3.new(width - 6, 16, length - 10), 18).Parent = propsFolder
	end

	if preset == "G1_Courtyard" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "GaaraSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = GaaraLayout.ToCFrame(orig, 0, groundY + 0.5, 16, 0)
			spawnLoc.Material = Enum.Material.Sandstone
			spawnLoc.Color = Palette.SandstoneLight
			spawnLoc.Parent = structuresFolder
		end

		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 62, groundY, 34, 0), 38, false).Parent = propsFolder
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 62, groundY, 122, 0), 36, side == 1).Parent = propsFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 26, groundY, 26, 0)).Parent = propsFolder
			local rubble = GaaraProps.PropMesh("27_rubble_pile", GaaraLayout.ToCFrame(orig, side * 48, groundY, 80, rng:NextNumber(0, 360)), 5.4, nil, true)
			if rubble then rubble.Parent = propsFolder end
		end
		local crateL = GaaraProps.PropMesh("28_wooden_crate", GaaraLayout.ToCFrame(orig, -38, groundY, 106, 16), 4.6, nil, true)
		if crateL then crateL.Parent = propsFolder end
		local jarR = GaaraProps.PropMesh("48_ceramic_jar", GaaraLayout.ToCFrame(orig, 40, groundY, 98, -12), 4.8, nil, true)
		if jarR then jarR.Parent = propsFolder end

	elseif preset == "G2_Bleachers" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 64, groundY, midF - 38, 0), 40, side == -1).Parent = propsFolder
			local arch = GaaraProps.PropMesh("19_stone_arch_broken", GaaraLayout.ToCFrame(orig, side * 62, groundY, midF + 38, side * 20), 17, nil, true)
			if arch then arch.Parent = propsFolder end
			local sandbags = GaaraProps.PropMesh("36_sandbag_barricade", GaaraLayout.ToCFrame(orig, side * 38, groundY, midF, side * -18), 4.2, nil, true)
			if sandbags then sandbags.Parent = propsFolder end
		end

	elseif preset == "G3_Dunes" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * 52, groundY, midF - 26, 0), 54, 62, 7.6).Parent = propsFolder
			local rock = GaaraProps.PropMesh("25_stylized_rock", GaaraLayout.ToCFrame(orig, side * 62, groundY, midF + 36, rng:NextNumber(0, 360)), 7.8, nil, true)
			if rock then rock.Parent = propsFolder end
			local slab = GaaraProps.PropMesh("26_rock_slab_tilted", GaaraLayout.ToCFrame(orig, side * 42, groundY, midF - 40, side * 25), 6.2, nil, true)
			if slab then slab.Parent = propsFolder end
		end
		local monolith = GaaraProps.PropMesh("44_broken_runic_monolith", GaaraLayout.ToCFrame(orig, -68, groundY, midF, 18), 20, nil, true)
		if monolith then monolith.Parent = propsFolder end

	elseif preset == "G4_ColiseumGate" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 60, groundY, z.MinF + 34, 0), 44, false).Parent = structuresFolder
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 60, groundY, z.MaxF - 34, 0), 46, false).Parent = structuresFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 28, groundY, z.MaxF - 18, 0)).Parent = propsFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 28, groundY, z.MinF + 22, 0)).Parent = propsFolder
		end

	elseif preset == "G5_GaaraShukakuBoss" then
		-- Arena CIRCULAR GIGANTE (Radio 210 = 420 studs de diámetro) para Gaara y su 2.ª fase Shukaku
		local r = z.Radius or GaaraLayout.BOSS_ARENA_RADIUS

		-- Gran disco de arenisca agrietada en el suelo (totalmente despejado al centro para Shukaku!)
		local arenaFloor = makePart(
			Vector3.new(0.8, r * 2.02, r * 2.02),
			GaaraLayout.ToCFrame(orig, 0, groundY - 0.1, midF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "ShukakuArenaFloor",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Sandstone,
				Color = Palette.SandstoneLight,
			}
		)
		arenaFloor.Parent = structuresFolder

		-- Anillo exterior dorado de arena y gradas monumentales (24 segmentos para curvatura amplia y limpia)
		local segs = 24
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r + 2)
			local lf = midF - math.cos(ang) * (r + 2)
			local isEntry = (lf < midF and math.abs(lx) < 30)
			local isPortalRear = (lf > midF and math.abs(lx) < 42)
			if not isEntry and not isPortalRear then
				local segLen = (2 * math.pi * (r + 2)) / segs + 3.5
				GaaraProps.ColiseumBleacherSegment(
					GaaraLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang) + 180),
					segLen,
					i % 2 == 0
				).Parent = structuresFolder
				-- Dunas anchas y suaves abrazando el muro perimetral (GAARA2.jpg)
				local dx = math.sin(ang) * (r - 20)
				local df = midF - math.cos(ang) * (r - 20)
				GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, dx, groundY, df, math.deg(ang)), 74, 50, 7.2).Parent = propsFolder
			end
		end

		-- Pilares monumentales en el borde exterior (enmarcan la vista sin obstruir el combate central de Shukaku)
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 80, groundY, midF - r + 38, 0), 58, false).Parent = structuresFolder
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 142, groundY, midF - 30, 0), 54, side == 1).Parent = structuresFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 34, groundY, midF - r + 28, 0)).Parent = propsFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 46, groundY, midF + r - 56, 0)).Parent = propsFolder
		end

		-- Dos estatuas guardianas colosales flanqueando el portal trasero (GAARA2.jpg)
		GaaraProps.GuardianStatue(GaaraLayout.ToCFrame(orig, -82, groundY, midF + r - 24, -18), 2.3).Parent = structuresFolder
		GaaraProps.GuardianStatue(GaaraLayout.ToCFrame(orig, 82, groundY, midF + r - 24, 18), 2.3).Parent = structuresFolder

		-- Plataforma elevada de Gaara (con enorme espacio plano al frente para Shukaku gigante en Fase 2)
		local b = GaaraLayout.BOSS_SPAWN_LOCAL
		GaaraProps.BossSandDais(
			GaaraLayout.ToCFrame(orig, b.X, groundY, b.F, 0),
			32,
			GaaraLayout.BOSS_DAIS_HEIGHT
		).Parent = structuresFolder

		-- Ola colosal de arena dorada curvándose tras el borde del estadio (GAARA1.jpg)
		GaaraProps.GiantSandWave(GaaraLayout.ToCFrame(orig, 0, groundY + 14, midF + r + 82, 0), 2.0).Parent = structuresFolder

		-- Portal 3D de Hunyuan (01_rift_portal_arch) DETRÁS de Gaara/Shukaku (GAARA3.jpg)
		-- Inicia SELLADO/APAGADO hasta vencer a Gaara y Shukaku.
		local p = GaaraLayout.EXIT_PORTAL_LOCAL
		local exitPortal = GaaraProps.NextArcExitPortal(
			GaaraLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{
				Active = false,
				ArchHeight = 46,
				TargetLabel = "CAÑÓN DE ARCILLA · DEIDARA",
				SubLabel = "SELLADO — Derrota a Gaara y Shukaku",
			}
		)
		exitPortal.Parent = structuresFolder

		-- Niebla/polvo dorado ambiental recorriendo toda la gran arena
		GaaraProps.DesertDustVolume(GaaraLayout.ToCFrame(orig, 0, groundY + 18, midF, 0), Vector3.new(r * 1.75, 30, r * 1.75), 42).Parent = propsFolder
	end
end

function GaaraStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en GaaraLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", GaaraLayout.ToWorld(orig, z.CenterX, GaaraLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 72, z.MaxF - z.MinF))
	zoneModel.WorldPivot = GaaraLayout.ToCFrame(orig, z.CenterX, GaaraLayout.GROUND_Y, z.CenterF, 0)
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

function GaaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or GaaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		GaaraLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		GaaraLayout.USE_HUNYUAN_MESHES = true
	end

	GaaraStage.Clear(orig)
	if shouldApplyLighting then
		GaaraStage.ApplyLighting()
	end
	GaaraStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "GaaraStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(GaaraLayout.ZoneOrder) do
		GaaraStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function GaaraStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #GaaraStage.ROUND_ZONES)
	return GaaraStage.ROUND_ZONES[idx]
end

function GaaraStage.GetZoneDef(zoneId: string): GaaraLayout.ZoneDef?
	return GaaraLayout.Zones[zoneId]
end

function GaaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 16
	return GaaraLayout.ToWorld(orig, 0, GaaraLayout.GROUND_Y + 3, entryF)
end

function GaaraStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = GaaraLayout.EXIT_PORTAL_LOCAL
		return GaaraLayout.ToWorld(orig, p.X, GaaraLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return GaaraLayout.ToWorld(orig, 0, GaaraLayout.GROUND_Y + 4, z.MaxF - 2)
end

function GaaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en GaaraLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = GaaraLayout.ToWorld(orig, z.CenterX, GaaraLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then GaaraStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function GaaraStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, GaaraStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function GaaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Gaara_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local b = GaaraLayout.BOSS_SPAWN_LOCAL
	return GaaraLayout.ToWorld(orig, b.X, GaaraLayout.GROUND_Y + GaaraLayout.BOSS_DAIS_HEIGHT + 1, b.F)
end

function GaaraStage.GetShukakuAnchor(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Gaara_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local anchor = if markers then markers:FindFirstChild("ShukakuPhase2Anchor") else nil
	if anchor and anchor:IsA("BasePart") then
		return anchor.Position
	end
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	return GaaraLayout.ToWorld(orig, 0, GaaraLayout.GROUND_Y, GaaraLayout.Zones.Gaara_Z5.CenterF - 14)
end

function GaaraStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function GaaraStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Gaara_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("NextArcExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function GaaraStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = GaaraStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("GaaraExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossGaara" then Palette.PortalGold else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalGold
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

function GaaraStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

-- Activa o desactiva el portal 3D ámbar-índigo detrás de Gaara / Shukaku (GAARA3.jpg).
function GaaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = GaaraStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalIndigo else Palette.PortalDormant
		local targetTransparency = if active then 0.18 else 0.86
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
			light.Brightness = if active then 5.2 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 52 else 0
			if active then
				particles:Emit(34)
			end
		end

		local prompt = core:FindFirstChild("GaaraExitPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.45 else 1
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

	local trigger = portal:FindFirstChild("GaaraExitTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalWhiteGold else Color3.fromRGB(218, 206, 186)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Gaara y Shukaku"
			statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
		end
	end
end

-- Enlaza automáticamente la derrota del jefe (Gaara / Shukaku Fase 2) con la activación del portal 3D.
function GaaraStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	GaaraStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			GaaraStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = GaaraStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("GaaraExitPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return GaaraStage
