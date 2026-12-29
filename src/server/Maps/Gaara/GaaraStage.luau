--!strict
-- Orquestador dinámico y NO LINEAL del escenario de Gaara (100% nativo, sin Hunyuan ni estatuas humanoides).
-- Preserva GetShukakuAnchor() y usa LoadChamber + SafetyFloor + 3 trampas únicas de arena (GaaraHazards).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local GaaraLayout = require(script.Parent:WaitForChild("GaaraLayout"))
local GaaraProps = require(script.Parent:WaitForChild("GaaraProps"))
local GaaraHazards = require(script.Parent:WaitForChild("GaaraHazards"))

local Palette = GaaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local GaaraStage = {}
GaaraStage.ROUND_ZONES = GaaraLayout.RoundZones
GaaraStage.TOTAL_ANTECHAMBERS = GaaraLayout.TOTAL_ANTECHAMBERS
GaaraStage.TOTAL_CHAMBERS = GaaraLayout.TOTAL_CHAMBERS

function GaaraStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"GaaraStage",
		{ "GaaraColorCorrection", "GaaraBloom", "GaaraSunRays" },
		"GaaraClouds",
		GaaraLayout.TerrainBounds,
		origin or GaaraLayout.DEFAULT_ORIGIN,
		GaaraLayout.ToWorld,
		GaaraHazards.StopAll
	)
end

function GaaraStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)
	Lighting.ClockTime = 16.8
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
	atmosphere.Offset = 0.16
	atmosphere.Color = Color3.fromRGB(242, 204, 144)
	atmosphere.Decay = Color3.fromRGB(206, 152, 94)
	atmosphere.Glare = 0.34
	atmosphere.Haze = 1.9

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
	bloom.Intensity = 0.45
	bloom.Size = 22
	bloom.Threshold = 1.38

	local clouds = workspace.Terrain:FindFirstChild("GaaraClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "GaaraClouds"
	end
	clouds.Cover = 0.36
	clouds.Density = 0.28
	clouds.Color = Color3.fromRGB(255, 228, 180)
	clouds.Parent = workspace.Terrain
end

function GaaraStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = GaaraLayout.Templates[templateIdOrPreset]
	local presetKey = if z then z.LightingPreset else templateIdOrPreset
	local profile = GaaraLayout.LightingPresets[presetKey] or GaaraLayout.LightingPresets.DesertAfternoon
	if not profile then
		return
	end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient
	Lighting.OutdoorAmbient = profile.OutdoorAmbient
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("GaaraClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

function GaaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Sand, Palette.SandGolden)
	terrain:SetMaterialColor(Enum.Material.Sandstone, Palette.SandstoneMid)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.SandstoneDark)

	local chunk = 360
	for fStart = -160, 420, chunk do
		local fEnd = math.min(420, fStart + chunk)
		Core.FillTerrainBlock(orig, -340, 340, -20, 0, fStart, fEnd, Enum.Material.Sand, GaaraLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -340, -210, 0, 36, -120, 400, Enum.Material.Sandstone, GaaraLayout.ToWorld)
	Core.FillTerrainBlock(orig, 210, 340, 0, 36, -120, 400, Enum.Material.Sandstone, GaaraLayout.ToWorld)
	task.wait()
end

local function buildDesertBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "DesertBackdrop"
	local groundY = GaaraLayout.GROUND_Y
	GaaraProps.GiantSandWave(GaaraLayout.ToCFrame(orig, 0, groundY + 12, 372, 0), 1.65).Parent = folder
	for _, side in ipairs({ -1, 1 }) do
		GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 195, groundY, 210, 0), 58, side == 1).Parent = folder
		GaaraProps.DesertSandstoneArchway(GaaraLayout.ToCFrame(orig, side * 165, groundY, 285, side * -28), 32, 38).Parent = folder
	end
	return folder
end

local function addRectFraming(orig: Vector3, z: GaaraLayout.ZoneDef, structuresFolder: Folder)
	local groundY = GaaraLayout.GROUND_Y
	local leftBays: { Core.DoorBayDef } = {}
	local frontBays: { Core.DoorBayDef } = {}
	local rightBays: { Core.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local s = Core.GetBaySide(bay)
		if s == "Left" then table.insert(leftBays, bay)
		elseif s == "Right" then table.insert(rightBays, bay)
		else table.insert(frontBays, bay) end
	end

	local function sideAlongF(xPos: number, bays: { Core.DoorBayDef }, bleacherYaw: number)
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursor = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local gap = (bay.F - bay.Width * 0.5 - 1.5) - cursor
			if gap > 6 then
				local mid = cursor + gap * 0.5
				if z.Category == "Combat" then
					GaaraProps.ColiseumBleacherSegment(GaaraLayout.ToCFrame(orig, xPos, groundY, mid, bleacherYaw), gap, gap >= 32).Parent = structuresFolder
				else
					GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, xPos, groundY, mid, 0), gap).Parent = structuresFolder
				end
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 6 then
			local mid = cursor + tail * 0.5
			if z.Category == "Combat" then
				GaaraProps.ColiseumBleacherSegment(GaaraLayout.ToCFrame(orig, xPos, groundY, mid, bleacherYaw), tail, tail >= 32).Parent = structuresFolder
			else
				GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, xPos, groundY, mid, 0), tail).Parent = structuresFolder
			end
		end
	end

	GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, 0, groundY, z.MinF - 1, 90), z.MaxX - z.MinX - 2).Parent = structuresFolder
	sideAlongF(z.MinX - 2.0, leftBays, -90)
	sideAlongF(z.MaxX + 2.0, rightBays, 90)

	local sortedF = table.clone(frontBays)
	table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then
			GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, cursorX + gap * 0.5, groundY, z.MaxF + 1, 90), gap).Parent = structuresFolder
		end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then
		GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, cursorX + tailX * 0.5, groundY, z.MaxF + 1, 90), tailX).Parent = structuresFolder
	end
end

local function addCircleFraming(orig: Vector3, z: GaaraLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 66) + 1.5
	local groundY = GaaraLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 20 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 38
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 28
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			if z.Category == "Boss" then
				GaaraProps.ColiseumBleacherSegment(GaaraLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang)), segLen + 1.6, i % 2 == 0).Parent = structuresFolder
			else
				GaaraProps.DesertWallRailing(GaaraLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang) + 90), math.max(4, segLen - 1.2)).Parent = structuresFolder
			end
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: GaaraLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local rng = Random.new(GaaraLayout.SEED + #z.Id * 37)
	local groundY = GaaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		GaaraProps.SandstoneFloorGrid(GaaraLayout.ToCFrame(orig, 0, groundY, midF, 0), width + 2, length + 2).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	-- Vida ambiental ligera: 2 haces solares cálidos + 1 emisor de polvo dorado (Rate = 5)
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, GaaraLayout.ToWorld(orig, -24, groundY + 56, midF - 14), GaaraLayout.ToWorld(orig, -8, groundY + 0.6, midF + 12), 12, 26, Palette.SunbeamColor, 0.85, 0)
		Core.CreateLightShaftBeam(propsFolder, GaaraLayout.ToWorld(orig, 26, groundY + 56, midF + 18), GaaraLayout.ToWorld(orig, 36, groundY + 0.6, midF + 30), 10, 22, Palette.SunbeamColor, 0.87, 1.7)
		Core.CreateAmbientEmitter(GaaraLayout.ToCFrame(orig, 0, groundY + 10, midF, 0), Vector3.new(width * 0.72, 12, length * 0.72), Palette.DustColor, Palette.SandWaveCrest, 5, 0.52, 0.8, 2.2, 3.8, 6.2, 0.35).Parent = propsFolder
	end

	if createSpawnLocation then
		local spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "GaaraSpawn"
		spawnLoc.Anchored = true
		spawnLoc.Neutral = true
		spawnLoc.Size = Vector3.new(10, 1, 10)
		spawnLoc.CFrame = GaaraLayout.ToCFrame(orig, 0, groundY + 0.6, z.EntryF, 0)
		spawnLoc.Material = Enum.Material.Sandstone
		spawnLoc.Color = Palette.SandstoneLight
		spawnLoc.CanQuery = false
		spawnLoc.CastShadow = false
		spawnLoc.Parent = structuresFolder
	end

	if preset == "Combat_PatioArenisca" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 46, groundY, 26, 0), 34, false).Parent = propsFolder
			GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * 48, groundY, 82, 0), 18, 24, 3.6).Parent = propsFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 24, groundY, 24, 0), false).Parent = propsFolder
			GaaraProps.SunaClayUrnCluster(GaaraLayout.ToCFrame(orig, side * 40, groundY, 44, side * 22), 1.1).Parent = propsFolder
			GaaraProps.SunaWindPole(GaaraLayout.ToCFrame(orig, side * 52, groundY, 84, 0), 16, side).Parent = propsFolder
			Core.BuildBannerPole(GaaraLayout.ToCFrame(orig, side * 52, groundY, 56, if side == -1 then 0 else 180), 15, Palette.BronzeDark, Palette.BannerCrimson, Palette.BannerGold, side).Parent = propsFolder
		end
		GaaraProps.WindblownSandRibbon(propsFolder, GaaraLayout.ToWorld(orig, -46, groundY + 2.4, 24), GaaraLayout.ToWorld(orig, 46, groundY + 3.2, 72), 0.4)
	elseif preset == "Combat_GradasColiseo" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 44, groundY, midF - 30, 0), 38, side == -1).Parent = propsFolder
			GaaraProps.BrokenStoneArch(GaaraLayout.ToCFrame(orig, side * 42, groundY, midF + 32, side * 22), 14).Parent = propsFolder
			GaaraProps.SandbagBarricade(GaaraLayout.ToCFrame(orig, side * 32, groundY, midF, side * -16), 9).Parent = propsFolder
		end
	elseif preset == "Combat_PlazaDunas" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * 48, groundY, midF - 20, 0), 28, 34, 5.2).Parent = propsFolder
			GaaraProps.SunagakureObelisk(GaaraLayout.ToCFrame(orig, side * 54, groundY, midF + 32, side * 18), 0.72, side).Parent = propsFolder
		end
	elseif preset == "Combat_ColumnataSol" then
		for _, lf in ipairs({ 34, 70, 106 }) do
			for _, side in ipairs({ -1, 1 }) do
				GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 38, groundY, lf, 0), 32, lf == 70 and side == 1).Parent = propsFolder
			end
		end
		Core.BuildBannerPole(GaaraLayout.ToCFrame(orig, -34, groundY, 108, 0), 16, Palette.BronzeDark, Palette.BannerCrimson, Palette.BannerGold, 0.5).Parent = propsFolder
	elseif preset == "Combat_FosoArena" then
		local r = (z.Radius or 66) - 10
		for i = 1, 6 do
			local ang = math.rad(42 + (i - 1) * 56)
			local px = math.cos(ang) * r
			local pf = midF + math.sin(ang) * r
			if not Core.IsNearDoorBay(z.DoorBays, px, pf) then
				GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, px, groundY, pf, math.deg(ang)), 30, i % 2 == 0).Parent = propsFolder
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * 38, groundY, midF + 26, 0), 20, 24, 3.8).Parent = propsFolder
		end
	elseif preset == "Combat_UmbralTormenta" then
		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.SunagakureObelisk(GaaraLayout.ToCFrame(orig, side * 44, groundY, midF - 24, 0), 0.80, side * 1.1).Parent = propsFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 26, groundY, z.MaxF - 22, 0), false).Parent = propsFolder
			GaaraProps.SandbagBarricade(GaaraLayout.ToCFrame(orig, side * 34, groundY, midF + 26, side * 18), 10).Parent = propsFolder
		end
	elseif preset == "Event_Mercader" then
		Core.BuildSupplyCluster(GaaraLayout.ToCFrame(orig, z.MaxX - 12, groundY, 54, -18), Palette.WoodMid, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		Core.BuildTimberBundle(GaaraLayout.ToCFrame(orig, z.MinX + 12, groundY, 24, 86), Palette.WoodMid, Palette.WoodDark).Parent = propsFolder
		GaaraProps.DesertCanopyAwning(GaaraLayout.ToCFrame(orig, z.MaxX - 16, groundY, 52, -90), 16, 10).Parent = propsFolder
		GaaraProps.SunaClayUrnCluster(GaaraLayout.ToCFrame(orig, z.MinX + 12, groundY, 58, 12), 1.15).Parent = propsFolder
		GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, z.MinX + 10, groundY, 52, 0), true).Parent = propsFolder
		if z.EventSpot then
			GaaraProps.EventPlaceholderPad(GaaraLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder
		end
	elseif preset == "Event_RefugioAliado" then
		GaaraProps.SandbagBarricade(GaaraLayout.ToCFrame(orig, -22, groundY, 44, 24), 9).Parent = propsFolder
		GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, -16, groundY, 36, 0), true).Parent = propsFolder
		GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, 24, groundY, 54, 0), 16, 18, 3.2).Parent = propsFolder
		if z.EventSpot then
			GaaraProps.EventPlaceholderPad(GaaraLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder
		end
	elseif preset == "Event_SantuarioArena" then
		GaaraProps.SunagakureObelisk(GaaraLayout.ToCFrame(orig, -24, groundY, 62, 18), 0.72, 0).Parent = propsFolder
		GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, 24, groundY, 62, 0), true).Parent = propsFolder
		if z.EventSpot then
			GaaraProps.EventPlaceholderPad(GaaraLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder
		end
	elseif preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(GaaraLayout.ToCFrame(orig, z.MaxX - 13, groundY, 56, -16), Palette.WoodMid, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		Core.BuildTimberBundle(GaaraLayout.ToCFrame(orig, z.MinX + 13, groundY, 24, 88), Palette.WoodMid, Palette.WoodDark).Parent = propsFolder
		GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, z.MaxX - 10, groundY, 24, 0), true).Parent = propsFolder
		if z.EventSpot then
			GaaraProps.EventPlaceholderPad(GaaraLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder
		end
	elseif preset == "Boss_GaaraEstadio" then
		local r = z.Radius or 150
		-- Disco de arenisca amplia (300 Ø despejado para Gaara y Shukaku Fase 2)
		Core.MakePart(Vector3.new(0.8, r * 2.02, r * 2.02), GaaraLayout.ToCFrame(orig, 0, groundY - 0.14, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "ShukakuArenaFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = Palette.SandstoneLight,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder

		local b = GaaraLayout.BOSS_SPAWN_LOCAL
		GaaraProps.BossSandDais(GaaraLayout.ToCFrame(orig, b.X, groundY, b.F, 0), 26, GaaraLayout.BOSS_DAIS_HEIGHT).Parent = structuresFolder

		-- Dos obeliscos monumentales de Sunagakure reemplazando GuardianStatue
		GaaraProps.SunagakureObelisk(GaaraLayout.ToCFrame(orig, -68, groundY, midF + r - 28, -18), 1.45, 0).Parent = structuresFolder
		GaaraProps.SunagakureObelisk(GaaraLayout.ToCFrame(orig, 68, groundY, midF + r - 28, 18), 1.45, 1.5).Parent = structuresFolder

		for _, side in ipairs({ -1, 1 }) do
			GaaraProps.TallArenaPillar(GaaraLayout.ToCFrame(orig, side * 62, groundY, midF - r + 34, 0), 48, false).Parent = structuresFolder
			GaaraProps.SandBrazier(GaaraLayout.ToCFrame(orig, side * 28, groundY, midF - r + 26, 0), true).Parent = propsFolder
			GaaraProps.SandDrift(GaaraLayout.ToCFrame(orig, side * 108, groundY, midF - 20, 0), 42, 46, 5.8).Parent = propsFolder
			GaaraProps.SunaWindPole(GaaraLayout.ToCFrame(orig, side * 88, groundY, midF + 56, 0), 20, side * 0.9).Parent = propsFolder
			GaaraProps.SunaClayUrnCluster(GaaraLayout.ToCFrame(orig, side * 74, groundY, midF - 76, side * 18), 1.25).Parent = propsFolder
		end
		GaaraProps.DesertSandstoneArchway(GaaraLayout.ToCFrame(orig, 0, groundY, midF - r + 14, 0), 34, 28).Parent = propsFolder
		GaaraProps.WindblownSandRibbon(propsFolder, GaaraLayout.ToWorld(orig, -110, groundY + 3.2, midF - 30), GaaraLayout.ToWorld(orig, 110, groundY + 4.0, midF + 28), 0.2)

		local p = GaaraLayout.EXIT_PORTAL_LOCAL
		GaaraProps.DeidaraExitPortal(GaaraLayout.ToCFrame(orig, p.X, groundY, p.F, 0), {
			Active = false, ArchHeight = 38, TargetLabel = "CAÑÓN DE ARCILLA · DEIDARA", SubLabel = "SELLADO — Derrota a Gaara y Shukaku",
		}).Parent = structuresFolder
	end
end

function GaaraStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { GaaraLayout.DoorOffer }
	return Core.PickBranchOffers(GaaraLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = GaaraLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en GaaraLayout: " .. tostring(templateId))

	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", GaaraLayout.ToWorld(orig, z.CenterX, GaaraLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = GaaraLayout.ToCFrame(orig, z.CenterX, GaaraLayout.GROUND_Y, z.CenterF, 0)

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
	Core.BuildSafetyBounds(orig, GaaraLayout.GROUND_Y, z, boundsFolder, GaaraLayout.ToWorld, GaaraLayout.ToCFrame)
	local shukakuAnchor = GaaraLayout.SHUKAKU_ANCHOR_LOCAL
	Core.BuildZoneMarkers(orig, GaaraLayout.GROUND_Y, z, markersFolder, GaaraLayout.ToCFrame, "Gaara", GaaraLayout.BOSS_SPAWN_LOCAL, GaaraLayout.BOSS_DAIS_HEIGHT, {
		Name = "ShukakuPhase2Anchor", X = shukakuAnchor.X, Y = 0, F = shukakuAnchor.F, Tag = "ShukakuSpawnAnchor",
	})

	structuresFolder.Parent = chamber
	propsFolder.Parent = chamber
	boundsFolder.Parent = chamber
	markersFolder.Parent = chamber
	doorsFolder.Parent = chamber
	return chamber
end

function GaaraStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber")
	if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})

	Scenery.Build(stage, newChamber, GaaraLayout, "Gaara", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	GaaraStage.ApplyZoneLighting(templateId)

	local zoneDef = GaaraLayout.Templates[templateId]
	if zoneDef then
		GaaraHazards.StartForChamber(stage, newChamber, zoneDef)
	end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, GaaraStage.GetExitPortal(stage), "Gaara")
	end
	return newChamber
end

function GaaraStage.SetupBranchDoors(stage: Model, doorOffers: { GaaraLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber")
	if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then GaaraLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end

	local orig = stage:GetPivot().Position
	local groundY = GaaraLayout.GROUND_Y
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
			if string.sub(child.Name, 1, 14) == "ZoneGate_Exit_" then child:Destroy() end
		end
	end

	local offerByBay: { [number]: GaaraLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers)
	chamber:SetAttribute("DoorCount", #doorOffers)

	for _, bay in ipairs(z.DoorBays) do
		local bayCf = GaaraLayout.ToCFrame(orig, bay.X, groundY + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: GaaraLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossGaara" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			GaaraProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = GaaraProps.ConnectingSandPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index)
			pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Gaara")
			if boundsFolder then
				local blocker = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blocker:SetAttribute("DoorIndex", bay.Index)
				blocker.Parent = boundsFolder
			end
		else
			GaaraProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function GaaraStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?)
	Core.SetBranchDoorsLocked(stage, locked, instant)
end

function GaaraStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle }
	return Core.GetDoorTriggers(stage)
end

function GaaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or GaaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)

	GaaraStage.Clear(orig)
	if shouldApplyLighting then GaaraStage.ApplyLighting() end
	GaaraStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "GaaraStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	buildDesertBackdrop(orig).Parent = stage

	local initialId = (options and options.InitialTemplateId) or GaaraLayout.PickInitialTemplateId()
	if not GaaraLayout.Templates[initialId] then initialId = GaaraLayout.PickInitialTemplateId() end
	GaaraStage.LoadChamber(stage, initialId, 1, createSpawnLocation)
	return stage
end

function GaaraStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and GaaraLayout.Templates[id] then id else GaaraLayout.DEFAULT_START_TEMPLATE_ID
end

function GaaraStage.GetActiveZoneDef(stage: Model): GaaraLayout.ZoneDef
	return GaaraLayout.Templates[GaaraStage.GetActiveTemplateId(stage)]
end

function GaaraStage.IsActiveEventChamber(stage: Model): boolean
	return GaaraStage.GetActiveZoneDef(stage).Category == "Event"
end

function GaaraStage.GetActiveEventLabel(stage: Model): string?
	local z = GaaraStage.GetActiveZoneDef(stage)
	return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end

function GaaraStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position
	local z = GaaraStage.GetActiveZoneDef(stage)
	return GaaraLayout.ToWorld(orig, 0, GaaraLayout.GROUND_Y + 3, z.EntryF)
end

function GaaraStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position
	local z = GaaraStage.GetActiveZoneDef(stage)
	local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = GaaraLayout.EXIT_PORTAL_LOCAL
			exitPos = GaaraLayout.ToWorld(orig, p.X, GaaraLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage)
			local bay: Core.DoorBayDef? = nil
			if #offers > 0 then
				for _, b in ipairs(z.DoorBays) do
					if b.Index == offers[1].DoorIndex then bay = b; break end
				end
			end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (GaaraLayout.ToCFrame(orig, chosen.X, GaaraLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return {
		Id = z.Id, Name = z.DisplayName, Shape = z.Shape,
		Center = GaaraLayout.ToWorld(orig, z.CenterX, GaaraLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

function GaaraStage.GetZoneIdForRound(roundNum: number): string
	return GaaraStage.ROUND_ZONES[math.clamp(roundNum, 1, #GaaraStage.ROUND_ZONES)]
end

function GaaraStage.GetZoneDef(zoneId: string): GaaraLayout.ZoneDef?
	return GaaraLayout.Templates[zoneId] or GaaraLayout.Templates[GaaraLayout.DEFAULT_START_TEMPLATE_ID]
end

function GaaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Templates[zoneId]
	return GaaraLayout.ToWorld(orig, 0, GaaraLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end

function GaaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local z = GaaraLayout.Templates[zoneId] or GaaraLayout.Templates[GaaraLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then
		local p = GaaraLayout.EXIT_PORTAL_LOCAL
		exitPos = GaaraLayout.ToWorld(orig, p.X, GaaraLayout.GROUND_Y + 5, p.F)
	end
	return {
		Id = z.Id, Name = z.DisplayName, Shape = z.Shape,
		Center = GaaraLayout.ToWorld(orig, z.CenterX, GaaraLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = exitPos,
	}
end

function GaaraStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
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
	if #spawns == 0 then table.insert(spawns, GaaraStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end

function GaaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber")
	local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then return bossMarker.Position + Vector3.new(0, 1, 0) end
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local b = GaaraLayout.BOSS_SPAWN_LOCAL
	return GaaraLayout.ToWorld(orig, b.X, GaaraLayout.GROUND_Y + GaaraLayout.BOSS_DAIS_HEIGHT + 1, b.F)
end

-- Ancla reservada para Shukaku Fase 2 dentro de la arena circular amplia
function GaaraStage.GetShukakuAnchor(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber")
	local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local m = if markers then markers:FindFirstChild("ShukakuPhase2Anchor") else nil
	if m and m:IsA("BasePart") then return m.Position + Vector3.new(0, 1, 0) end
	local orig = origin or GaaraLayout.DEFAULT_ORIGIN
	local a = GaaraLayout.SHUKAKU_ANCHOR_LOCAL
	return GaaraLayout.ToWorld(orig, a.X, GaaraLayout.GROUND_Y + 1, a.F)
end

function GaaraStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart?
	local handles = GaaraStage.GetDoorTriggers(stage)
	return if #handles > 0 then handles[1].Trigger else nil
end

function GaaraStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?)
	GaaraStage.SetBranchDoorsLocked(stage, lockExit, instant)
end

function GaaraStage.IsEventChamber(zoneId: string): boolean
	local z = GaaraLayout.Templates[zoneId]
	return z ~= nil and z.Category == "Event"
end

function GaaraStage.GetExitPortal(stage: Model): Model?
	local chamber = stage:FindFirstChild("ActiveChamber")
	local structs = if chamber then chamber:FindFirstChild("Structures") else nil
	local portal = if structs then structs:FindFirstChild("NextArcExitPortal") else nil
	return if portal and portal:IsA("Model") then portal else nil
end

function GaaraStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = GaaraStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("NextArcPortalTrigger") else nil
	return if trig and trig:IsA("BasePart") then trig else nil
end

function GaaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(GaaraStage.GetExitPortal(stage), active, instant)
	end
end

GaaraStage.ResetBossEncounter = Encounter.Reset
GaaraStage.SetBossFightPhase = Encounter.Phase
GaaraStage.BindPortalToBoss = Encounter.Bind

return GaaraStage
