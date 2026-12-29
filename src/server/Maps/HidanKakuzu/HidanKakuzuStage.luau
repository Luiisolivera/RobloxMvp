--!strict
-- Orquestador dinámico y NO LINEAL del Bosque del Ritual de Jashin (Hidan y Kakuzu), 100% nativo.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local HidanKakuzuLayout = require(script.Parent:WaitForChild("HidanKakuzuLayout"))
local HidanKakuzuProps = require(script.Parent:WaitForChild("HidanKakuzuProps"))
local HidanKakuzuHazards = require(script.Parent:WaitForChild("HidanKakuzuHazards"))

local Palette = HidanKakuzuLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local HidanKakuzuStage = {}
HidanKakuzuStage.ROUND_ZONES = HidanKakuzuLayout.RoundZones
HidanKakuzuStage.TOTAL_ANTECHAMBERS = HidanKakuzuLayout.TOTAL_ANTECHAMBERS
HidanKakuzuStage.TOTAL_CHAMBERS = HidanKakuzuLayout.TOTAL_CHAMBERS

function HidanKakuzuStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"HidanKakuzuStage", { "HidanKakuzuColorCorrection", "HidanKakuzuBloom" }, "HidanKakuzuClouds",
		HidanKakuzuLayout.TerrainBounds, origin or HidanKakuzuLayout.DEFAULT_ORIGIN, HidanKakuzuLayout.ToWorld, HidanKakuzuHazards.StopAll
	)
end

function HidanKakuzuStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 17.5
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 1.75
	Lighting.Ambient = Color3.fromRGB(78, 92, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(108, 124, 122)
	Lighting.ExposureCompensation = 0.36
	Lighting.EnvironmentDiffuseScale = 0.56
	Lighting.EnvironmentSpecularScale = 0.24

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.18
	atmosphere.Color = Color3.fromRGB(132, 152, 154)
	atmosphere.Decay = Color3.fromRGB(118, 108, 114)
	atmosphere.Glare = 0.18
	atmosphere.Haze = 2.0

	local cc = Lighting:FindFirstChild("HidanKakuzuColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "HidanKakuzuColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = -0.06; cc.Contrast = 0.035; cc.TintColor = Color3.fromRGB(234, 240, 242)

	local bloom = Lighting:FindFirstChild("HidanKakuzuBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "HidanKakuzuBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.40; bloom.Size = 22; bloom.Threshold = 1.38

	local clouds = workspace.Terrain:FindFirstChild("HidanKakuzuClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "HidanKakuzuClouds" end
	clouds.Cover = 0.64; clouds.Density = 0.46; clouds.Color = Color3.fromRGB(184, 196, 202); clouds.Parent = workspace.Terrain
end

function HidanKakuzuStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = HidanKakuzuLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = HidanKakuzuLayout.LightingPresets[key] or HidanKakuzuLayout.LightingPresets.ForestDusk
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient:Lerp(Color3.fromRGB(155, 144, 142), 0.52)
	Lighting.OutdoorAmbient = profile.OutdoorAmbient:Lerp(Color3.fromRGB(155, 144, 142), 0.52)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("HidanKakuzuClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

function HidanKakuzuStage.BuildTerrain(origin: Vector3?)
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.GrassDark)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.DirtMain)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.StoneDark)

	local chunk = 360
	for fStart = -160, 380, chunk do
		Core.FillTerrainBlock(orig, -320, 320, -22, -1, fStart, math.min(380, fStart + chunk), Enum.Material.Grass, HidanKakuzuLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -240, 240, -2, 0, -20, 320, Enum.Material.Ground, HidanKakuzuLayout.ToWorld)
	task.wait()
end

local function buildForestBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "ForestBackdrop"
	local g = HidanKakuzuLayout.GROUND_Y
	local coords = {
		{ -145, 45, 36 }, { 145, 48, 38 }, { -160, 145, 42 }, { 160, 148, 40 },
		{ -140, 245, 44 }, { 142, 248, 42 }, { -65, 290, 40 }, { 70, 292, 42 },
	}
	for i, c in ipairs(coords) do
		HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, c[1], g - 0.5, c[2], i * 27), c[3], i).Parent = folder
	end
	return folder
end

local function addRectFraming(orig: Vector3, z: HidanKakuzuLayout.ZoneDef, structuresFolder: Folder)
	local g = HidanKakuzuLayout.GROUND_Y
	local leftBays: { Core.DoorBayDef } = {}
	local frontBays: { Core.DoorBayDef } = {}
	local rightBays: { Core.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local s = Core.GetBaySide(bay)
		if s == "Left" then table.insert(leftBays, bay)
		elseif s == "Right" then table.insert(rightBays, bay)
		else table.insert(frontBays, bay) end
	end
	local function sideAlongF(xPos: number, xTree: number, bays: { Core.DoorBayDef })
		local sorted = table.clone(bays); table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursor = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local gap = (bay.F - bay.Width * 0.5 - 1.5) - cursor
			if gap > 5 then
				local mid = cursor + gap * 0.5
				HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, xPos, g, mid, 90), gap).Parent = structuresFolder
				if gap >= 20 then
					HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, xTree, g - 0.3, mid, mid), 30, math.floor(mid)).Parent = structuresFolder
				end
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			local mid = cursor + tail * 0.5
			HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, xPos, g, mid, 90), tail).Parent = structuresFolder
			if tail >= 20 then
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, xTree, g - 0.3, mid, -mid), 32, math.floor(mid) + 7).Parent = structuresFolder
			end
		end
	end
	HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, 0, g, z.MinF - 1, 0), z.MaxX - z.MinX - 2).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, z.MinX - 14, leftBays)
	sideAlongF(z.MaxX + 1.2, z.MaxX + 14, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 0), gap).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 0), tailX).Parent = structuresFolder end
end

local function addCircleFraming(orig: Vector3, z: HidanKakuzuLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 1.2
	local g = HidanKakuzuLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 22 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 34
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 26
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			HidanKakuzuProps.MossyRuinWall(HidanKakuzuLayout.ToCFrame(orig, lx, g, lf, math.deg(ang)), math.max(5, segLen - 1.0), 8.5).Parent = structuresFolder
			if i % 3 == 0 then
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, math.sin(ang) * (r + 12), g - 0.3, z.CenterF - math.cos(ang) * (r + 12), i * 19), 34, i).Parent = structuresFolder
			end
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: HidanKakuzuLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = HidanKakuzuLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		HidanKakuzuProps.ForestFloorSlab(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	-- Vida ambiental ligera: haces espectrales + niebla flotante (Rate <= 5)
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, HidanKakuzuLayout.ToWorld(orig, -26, g + 56, midF - 14), HidanKakuzuLayout.ToWorld(orig, -6, g + 0.6, midF + 14), 10, 22, Palette.ShaftTint, 0.88, 0.25)
		Core.CreateAmbientEmitter(HidanKakuzuLayout.ToCFrame(orig, 0, g + 8, midF, 0), Vector3.new(width * 0.72, 10, length * 0.72), Palette.MistColor, Palette.PortalMist, 4, 0.55, 0.9, 1.8, 3.2, 6.2, 0.32).Parent = propsFolder
		if z.Category == "Boss" then
			Core.CreateLightShaftBeam(propsFolder, HidanKakuzuLayout.ToWorld(orig, 28, g + 58, midF - 20), HidanKakuzuLayout.ToWorld(orig, 8, g + 0.6, midF + 18), 11, 24, Palette.PortalMist, 0.90, 0.3)
			Core.CreateAmbientEmitter(HidanKakuzuLayout.ToCFrame(orig, 0, g + 5, midF, 0), Vector3.new(120, 6, 120), Palette.RuneCoral, Palette.MistColor, 4, 0.50, 0.6, 1.4, 3.2, 5.2, 0.25).Parent = propsFolder
		end
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "HidanKakuzuSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = HidanKakuzuLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Ground; sp.Color = Palette.DirtMain; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_SenderoSombrio" then
		HidanKakuzuProps.RedToriiGate(HidanKakuzuLayout.ToCFrame(orig, 0, g, z.MinF + 10, 0), 26, 20).Parent = propsFolder
		for _, s in ipairs({ -1, 1 }) do
			HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, s * 22, g, midF, 0), true).Parent = propsFolder
			HidanKakuzuProps.MossyRuinWall(HidanKakuzuLayout.ToCFrame(orig, s * 44, g, midF + 16, s * 14), 18, 7).Parent = propsFolder
			HidanKakuzuProps.ForestFernPatch(HidanKakuzuLayout.ToCFrame(orig, s * 30, g, midF - 24, 0), 1.3).Parent = propsFolder
		end
		HidanKakuzuProps.BountyBoardPost(HidanKakuzuLayout.ToCFrame(orig, -32, g, 24, 24)).Parent = propsFolder
		HidanKakuzuProps.MossyFallenPillar(HidanKakuzuLayout.ToCFrame(orig, 36, g, midF + 30, 32), 14).Parent = propsFolder
	elseif preset == "Combat_SantuarioJashin" then
		HidanKakuzuProps.JashinRitualCircle(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF, 0), 26).Parent = propsFolder
		HidanKakuzuProps.RitualRuneArc(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF + 28, 0), 34).Parent = propsFolder
		for _, s in ipairs({ -1, 1 }) do
			HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, s * 42, g, midF - 24, 0), true).Parent = propsFolder
			HidanKakuzuProps.ForestFernPatch(HidanKakuzuLayout.ToCFrame(orig, s * 48, g, midF + 24, 0), 1.25).Parent = propsFolder
		end
		HidanKakuzuProps.JashinOfferingShrine(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF + 48, 0)).Parent = propsFolder
		HidanKakuzuProps.CursedHangingLanternArch(HidanKakuzuLayout.ToCFrame(orig, 0, g, z.MinF + 18, 0), 28, 18).Parent = propsFolder
	elseif preset == "Combat_RuinasClaro" then
		for _, s in ipairs({ -1, 1 }) do
			HidanKakuzuProps.MossyRuinWall(HidanKakuzuLayout.ToCFrame(orig, s * 36, g, midF - 14, s * 28), 22, 8).Parent = propsFolder
			HidanKakuzuProps.MossyRuinWall(HidanKakuzuLayout.ToCFrame(orig, s * 38, g, midF + 26, -s * 22), 18, 6.5).Parent = propsFolder
			HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, s * 28, g, midF + 6, 0), true).Parent = propsFolder
		end
	elseif preset == "Combat_UmbralTorii" then
		HidanKakuzuProps.RedToriiGate(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF - 22, 0), 28, 22).Parent = propsFolder
		HidanKakuzuProps.RedToriiGate(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF + 26, 0), 28, 22).Parent = propsFolder
		for _, s in ipairs({ -1, 1 }) do
			HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, s * 20, g, midF, 0), true).Parent = propsFolder
		end
	elseif preset == "Combat_BosqueHilos" then
		for _, pt in ipairs({ { -44, -22 }, { 44, -22 }, { -46, 26 }, { 46, 26 } }) do
			HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, pt[1], g, midF + pt[2], pt[1]), 26, math.abs(pt[1]) + 3).Parent = propsFolder
		end
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, -24, g, midF, 0), true).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, 24, g, midF, 0), true).Parent = propsFolder
	elseif preset == "Combat_RiscoInmortales" then
		HidanKakuzuProps.JashinRitualCircle(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF, 0), 22).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, -32, g, midF, 0), true).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, 32, g, midF, 0), true).Parent = propsFolder
	elseif preset == "Event_Mercader" then
		Core.BuildSupplyCluster(HidanKakuzuLayout.ToCFrame(orig, z.MaxX - 12, g, 54, -18), Palette.WoodMid, Palette.WoodLight, Palette.BarkDark).Parent = propsFolder
		Core.BuildTimberBundle(HidanKakuzuLayout.ToCFrame(orig, z.MinX + 12, g, 24, 86), Palette.WoodMid, Palette.BarkDark).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, z.MinX + 10, g, 52, 0), true).Parent = propsFolder
		if z.EventSpot then HidanKakuzuProps.EventPlaceholderPad(HidanKakuzuLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder end
	elseif preset == "Event_RefugioAliado" then
		HidanKakuzuProps.MossyRuinWall(HidanKakuzuLayout.ToCFrame(orig, -22, g, 54, 15), 18, 6.5).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, -16, g, 34, 0), true).Parent = propsFolder
		if z.EventSpot then HidanKakuzuProps.EventPlaceholderPad(HidanKakuzuLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder end
	elseif preset == "Event_SantuarioMaldito" then
		HidanKakuzuProps.RitualRuneArc(HidanKakuzuLayout.ToCFrame(orig, 0, g, 68, 0), 22).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, 20, g, 48, 0), true).Parent = propsFolder
		if z.EventSpot then HidanKakuzuProps.EventPlaceholderPad(HidanKakuzuLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder end
	elseif preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(HidanKakuzuLayout.ToCFrame(orig, z.MaxX - 13, g, 56, -16), Palette.WoodMid, Palette.WoodLight, Palette.BarkDark).Parent = propsFolder
		HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, z.MaxX - 10, g, 24, 0), true).Parent = propsFolder
		if z.EventSpot then HidanKakuzuProps.EventPlaceholderPad(HidanKakuzuLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder end
	elseif preset == "Boss_HidanKakuzuClaro" then
		local r = z.Radius or 126
		Core.MakePart(Vector3.new(0.52, r * 2.02, r * 2.02), HidanKakuzuLayout.ToCFrame(orig, 0, g, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "HidanKakuzuBossFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Ground, Color = Palette.DirtMain,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder
		-- Círculo ritual central de Jashin con separación Y estricta (>= 0.14 studs)
		HidanKakuzuProps.JashinRitualCircle(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF, 0), 46).Parent = propsFolder
		HidanKakuzuProps.RitualRuneArc(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF + 64, 0), 52).Parent = propsFolder
		-- Solo 4 faroles con PointLight alrededor del círculo boss
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			HidanKakuzuProps.StoneLantern(HidanKakuzuLayout.ToCFrame(orig, math.cos(ang) * 76, g, midF + math.sin(ang) * 76, 0), true).Parent = propsFolder
			HidanKakuzuProps.ForestFernPatch(HidanKakuzuLayout.ToCFrame(orig, math.cos(ang) * 92, g, midF + math.sin(ang) * 92, 0), 1.4).Parent = propsFolder
		end
		HidanKakuzuProps.JashinOfferingShrine(HidanKakuzuLayout.ToCFrame(orig, -68, g, midF + 38, 118)).Parent = propsFolder
		HidanKakuzuProps.JashinOfferingShrine(HidanKakuzuLayout.ToCFrame(orig, 68, g, midF + 38, -118)).Parent = propsFolder
		HidanKakuzuProps.CursedHangingLanternArch(HidanKakuzuLayout.ToCFrame(orig, 0, g, midF - r + 20, 0), 32, 22).Parent = propsFolder
		HidanKakuzuProps.BountyBoardPost(HidanKakuzuLayout.ToCFrame(orig, -46, g, midF - 74, 24)).Parent = propsFolder
		local p = HidanKakuzuLayout.EXIT_PORTAL_LOCAL
		HidanKakuzuProps.PainExitPortal(HidanKakuzuLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 36, TargetLabel = "ALDEA DE LA LLUVIA · PAIN", SubLabel = "SELLADO — Derrota a Hidan y Kakuzu",
		}).Parent = structuresFolder
	end
end

function HidanKakuzuStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { HidanKakuzuLayout.DoorOffer }
	return Core.PickBranchOffers(HidanKakuzuLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = HidanKakuzuLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en HidanKakuzuLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", HidanKakuzuLayout.ToWorld(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = HidanKakuzuLayout.ToCFrame(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, HidanKakuzuLayout.GROUND_Y, z, bF, HidanKakuzuLayout.ToWorld, HidanKakuzuLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, HidanKakuzuLayout.GROUND_Y, z, mF, HidanKakuzuLayout.ToCFrame, "HidanKakuzu", HidanKakuzuLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function HidanKakuzuStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, HidanKakuzuLayout, "HidanKakuzu", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	HidanKakuzuStage.ApplyZoneLighting(templateId)
	local def = HidanKakuzuLayout.Templates[templateId]
	if def then HidanKakuzuHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, HidanKakuzuStage.GetExitPortal(stage), "HidanKakuzu")
	end
	return newChamber
end

function HidanKakuzuStage.SetupBranchDoors(stage: Model, doorOffers: { HidanKakuzuLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then HidanKakuzuLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = HidanKakuzuLayout.GROUND_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: HidanKakuzuLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = HidanKakuzuLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: HidanKakuzuLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossHidanKakuzu" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			HidanKakuzuProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = HidanKakuzuProps.ConnectingForestPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "HidanKakuzu")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			HidanKakuzuProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function HidanKakuzuStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function HidanKakuzuStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function HidanKakuzuStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or HidanKakuzuLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	HidanKakuzuStage.Clear(orig)
	if shouldApplyLighting then HidanKakuzuStage.ApplyLighting() end
	HidanKakuzuStage.BuildTerrain(orig)
	local stage = Instance.new("Model"); stage.Name = "HidanKakuzuStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	buildForestBackdrop(orig).Parent = stage
	local initId = (options and options.InitialTemplateId) or HidanKakuzuLayout.PickInitialTemplateId()
	if not HidanKakuzuLayout.Templates[initId] then initId = HidanKakuzuLayout.PickInitialTemplateId() end
	HidanKakuzuStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function HidanKakuzuStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and HidanKakuzuLayout.Templates[id] then id else HidanKakuzuLayout.DEFAULT_START_TEMPLATE_ID
end
function HidanKakuzuStage.GetActiveZoneDef(stage: Model): HidanKakuzuLayout.ZoneDef return HidanKakuzuLayout.Templates[HidanKakuzuStage.GetActiveTemplateId(stage)] end
function HidanKakuzuStage.IsActiveEventChamber(stage: Model): boolean return HidanKakuzuStage.GetActiveZoneDef(stage).Category == "Event" end
function HidanKakuzuStage.GetActiveEventLabel(stage: Model): string?
	local z = HidanKakuzuStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function HidanKakuzuStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = HidanKakuzuStage.GetActiveZoneDef(stage)
	return HidanKakuzuLayout.ToWorld(orig, 0, HidanKakuzuLayout.GROUND_Y + 3, z.EntryF)
end
function HidanKakuzuStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = HidanKakuzuStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = HidanKakuzuLayout.EXIT_PORTAL_LOCAL; exitPos = HidanKakuzuLayout.ToWorld(orig, p.X, HidanKakuzuLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (HidanKakuzuLayout.ToCFrame(orig, chosen.X, HidanKakuzuLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = HidanKakuzuLayout.ToWorld(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function HidanKakuzuStage.GetZoneIdForRound(roundNum: number): string return HidanKakuzuStage.ROUND_ZONES[math.clamp(roundNum, 1, #HidanKakuzuStage.ROUND_ZONES)] end
function HidanKakuzuStage.GetZoneDef(zoneId: string): HidanKakuzuLayout.ZoneDef? return HidanKakuzuLayout.Templates[zoneId] or HidanKakuzuLayout.Templates[HidanKakuzuLayout.DEFAULT_START_TEMPLATE_ID] end
function HidanKakuzuStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN; local z = HidanKakuzuLayout.Templates[zoneId]
	return HidanKakuzuLayout.ToWorld(orig, 0, HidanKakuzuLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end
function HidanKakuzuStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN; local z = HidanKakuzuLayout.Templates[zoneId] or HidanKakuzuLayout.Templates[HidanKakuzuLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = HidanKakuzuLayout.EXIT_PORTAL_LOCAL; exitPos = HidanKakuzuLayout.ToWorld(orig, p.X, HidanKakuzuLayout.GROUND_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = HidanKakuzuLayout.ToWorld(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function HidanKakuzuStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, HidanKakuzuStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
function HidanKakuzuStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN; local b = HidanKakuzuLayout.BOSS_SPAWN_LOCAL
	return HidanKakuzuLayout.ToWorld(orig, b.X, HidanKakuzuLayout.GROUND_Y + 1, b.F)
end
function HidanKakuzuStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = HidanKakuzuStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function HidanKakuzuStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) HidanKakuzuStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function HidanKakuzuStage.IsEventChamber(zoneId: string): boolean local z = HidanKakuzuLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function HidanKakuzuStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("PainExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function HidanKakuzuStage.GetExitPortalTrigger(stage: Model): BasePart? local p = HidanKakuzuStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("PainPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function HidanKakuzuStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(HidanKakuzuStage.GetExitPortal(stage), active, instant)
	end
end

HidanKakuzuStage.ResetBossEncounter = Encounter.Reset
HidanKakuzuStage.SetBossFightPhase = Encounter.Phase
HidanKakuzuStage.BindPortalToBoss = Encounter.Bind

return HidanKakuzuStage
