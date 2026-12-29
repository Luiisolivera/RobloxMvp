--!strict
-- Orquestador dinámico y NO LINEAL del Cañón de Arcilla (Deidara), 100% nativo (sin Hunyuan ni dragón/ave).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local DeidaraLayout = require(script.Parent:WaitForChild("DeidaraLayout"))
local DeidaraProps = require(script.Parent:WaitForChild("DeidaraProps"))
local DeidaraHazards = require(script.Parent:WaitForChild("DeidaraHazards"))

local Palette = DeidaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local DeidaraStage = {}
DeidaraStage.ROUND_ZONES = DeidaraLayout.RoundZones
DeidaraStage.TOTAL_ANTECHAMBERS = DeidaraLayout.TOTAL_ANTECHAMBERS
DeidaraStage.TOTAL_CHAMBERS = DeidaraLayout.TOTAL_CHAMBERS

function DeidaraStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"DeidaraStage", { "DeidaraColorCorrection", "DeidaraBloom" }, "DeidaraClouds",
		DeidaraLayout.TerrainBounds, origin or DeidaraLayout.DEFAULT_ORIGIN, DeidaraLayout.ToWorld, DeidaraHazards.StopAll
	)
end

function DeidaraStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 13.8
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.8
	Lighting.Ambient = Color3.fromRGB(132, 114, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(178, 152, 124)
	Lighting.ExposureCompensation = 0.08
	Lighting.EnvironmentDiffuseScale = 0.62
	Lighting.EnvironmentSpecularScale = 0.28

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.20
	atmosphere.Color = Color3.fromRGB(194, 218, 240)
	atmosphere.Decay = Color3.fromRGB(224, 186, 146)
	atmosphere.Glare = 0.25
	atmosphere.Haze = 1.4

	local cc = Lighting:FindFirstChild("DeidaraColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "DeidaraColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = 0.10; cc.Contrast = 0.06; cc.TintColor = Color3.fromRGB(255, 246, 232)

	local bloom = Lighting:FindFirstChild("DeidaraBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "DeidaraBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.42; bloom.Size = 20; bloom.Threshold = 1.48

	local clouds = workspace.Terrain:FindFirstChild("DeidaraClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "DeidaraClouds" end
	clouds.Cover = 0.42; clouds.Density = 0.34; clouds.Color = Color3.fromRGB(255, 252, 244); clouds.Parent = workspace.Terrain
end

function DeidaraStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = DeidaraLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = DeidaraLayout.LightingPresets[key] or DeidaraLayout.LightingPresets.CanyonDay
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient
	Lighting.OutdoorAmbient = profile.OutdoorAmbient
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("DeidaraClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

function DeidaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Sand, Palette.SandLight)
	terrain:SetMaterialColor(Enum.Material.Sandstone, Palette.MesaMid)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.MesaDark)

	local chunk = 360
	for fStart = -160, 380, chunk do
		Core.FillTerrainBlock(orig, -320, 320, -22, -1, fStart, math.min(380, fStart + chunk), Enum.Material.Sand, DeidaraLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -320, -195, -1, 42, -120, 360, Enum.Material.Sandstone, DeidaraLayout.ToWorld)
	Core.FillTerrainBlock(orig, 195, 320, -1, 42, -120, 360, Enum.Material.Sandstone, DeidaraLayout.ToWorld)
	task.wait()
end

local function buildCanyonBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "CanyonBackdrop"
	local g = DeidaraLayout.GROUND_Y
	for _, m in ipairs({ { -155, 220, 54, 42 }, { 155, 225, 58, 44 }, { -70, 295, 48, 38 }, { 76, 292, 52, 40 } }) do
		DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, m[1], g - 1, m[2], 12), m[3], m[4]).Parent = folder
	end
	DeidaraProps.CanyonRockBridgeArch(DeidaraLayout.ToCFrame(orig, 0, g - 1, 290, 0), 118, 46).Parent = folder
	return folder
end

local function addRectFraming(orig: Vector3, z: DeidaraLayout.ZoneDef, structuresFolder: Folder)
	local g = DeidaraLayout.GROUND_Y
	local leftBays: { Core.DoorBayDef } = {}
	local frontBays: { Core.DoorBayDef } = {}
	local rightBays: { Core.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local s = Core.GetBaySide(bay)
		if s == "Left" then table.insert(leftBays, bay)
		elseif s == "Right" then table.insert(rightBays, bay)
		else table.insert(frontBays, bay) end
	end
	local function sideAlongF(xPos: number, xMesa: number, bays: { Core.DoorBayDef })
		local sorted = table.clone(bays); table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursor = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local gap = (bay.F - bay.Width * 0.5 - 1.5) - cursor
			if gap > 5 then
				local mid = cursor + gap * 0.5
				DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, xPos, g, mid, 0), gap).Parent = structuresFolder
				if z.Category == "Combat" and gap >= 22 then
					DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, xMesa, g - 1, mid, 10), 32, 22).Parent = structuresFolder
				end
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			local mid = cursor + tail * 0.5
			DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, xPos, g, mid, 0), tail).Parent = structuresFolder
			if z.Category == "Combat" and tail >= 22 then
				DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, xMesa, g - 1, mid, -10), 34, 22).Parent = structuresFolder
			end
		end
	end
	DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, 0, g, z.MinF - 1, 90), z.MaxX - z.MinX - 2).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, z.MinX - 15, leftBays)
	sideAlongF(z.MaxX + 1.2, z.MaxX + 15, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 90), gap).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 90), tailX).Parent = structuresFolder end
end

local function addCircleFraming(orig: Vector3, z: DeidaraLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 1.2
	local g = DeidaraLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 20 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 34
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 26
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			DeidaraProps.CanyonWallRailing(DeidaraLayout.ToCFrame(orig, lx, g, lf, math.deg(ang) + 90), math.max(4, segLen - 1.2)).Parent = structuresFolder
			if z.Category == "Boss" and i % 3 == 0 then
				DeidaraProps.ClayMonolith(DeidaraLayout.ToCFrame(orig, math.sin(ang) * (r + 5), g, z.CenterF - math.cos(ang) * (r + 5), math.deg(ang)), 26).Parent = structuresFolder
			end
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: DeidaraLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = DeidaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		DeidaraProps.CanyonFloor(DeidaraLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, DeidaraLayout.ToWorld(orig, -22, g + 54, midF - 12), DeidaraLayout.ToWorld(orig, -8, g + 0.6, midF + 12), 11, 24, Palette.SunbeamColor, 0.85, 0.3)
		Core.CreateAmbientEmitter(DeidaraLayout.ToCFrame(orig, 0, g + 10, midF, 0), Vector3.new(width * 0.72, 12, length * 0.72), Palette.ClayMound, Palette.SandLight, 4, 0.48, 0.8, 2.0, 3.6, 5.8, 0.3).Parent = propsFolder
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "DeidaraSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = DeidaraLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Sandstone; sp.Color = Palette.SandMid; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_BocaCanon" then
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, -32, g, midF + 14, 0), 11).Parent = propsFolder
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 32, g, midF - 10, 0), 10).Parent = propsFolder
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.ScrubBush(DeidaraLayout.ToCFrame(orig, side * 46, g, 28, 0), 1.2).Parent = propsFolder
			DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, side * 44, g, midF + 26, 0), 1.0).Parent = propsFolder
			DeidaraProps.DesertAgaveCluster(DeidaraLayout.ToCFrame(orig, side * 38, g, 42, 0), 1.15).Parent = propsFolder
			DeidaraProps.ScorchedWarningPost(DeidaraLayout.ToCFrame(orig, side * 24, g, 20, side * -12), side).Parent = propsFolder
		end
		DeidaraProps.SmolderingDebrisPile(DeidaraLayout.ToCFrame(orig, -26, g, midF + 30, 0), 0.3).Parent = propsFolder
	elseif preset == "Combat_FosasC1" then
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, -36, g, midF - 18, 0), 13).Parent = propsFolder
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 36, g, midF + 18, 0), 13).Parent = propsFolder
		DeidaraProps.OrigamiClayPylon(DeidaraLayout.ToCFrame(orig, -52, g, midF + 28, 25), 0.72, 0).Parent = propsFolder
	elseif preset == "Combat_RiscoEsculturas" then
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.OrigamiClayPylon(DeidaraLayout.ToCFrame(orig, side * 44, g, midF - 24, side * -30), 0.85, side).Parent = propsFolder
			DeidaraProps.ClayMonolith(DeidaraLayout.ToCFrame(orig, side * 42, g, midF + 34, side * 12), 24).Parent = propsFolder
		end
	elseif preset == "Combat_BordeMesa" or preset == "Combat_GargantaOcre" then
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, side * (width * 0.5 - 12), g, z.MaxF - 24, 0), 1.05).Parent = propsFolder
			DeidaraProps.ScrubBush(DeidaraLayout.ToCFrame(orig, side * (width * 0.5 - 10), g, z.MinF + 26, 0), 1.15).Parent = propsFolder
		end
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 0, g, midF, 0), 11).Parent = propsFolder
	elseif preset == "Combat_AnfiteatroArcilla" then
		for i = 1, 4 do
			local ang = math.rad(45 + (i - 1) * 90)
			local px = math.cos(ang) * 46
			local pf = midF + math.sin(ang) * 46
			DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, px, g, pf, 0), 9.5).Parent = propsFolder
		end
	elseif preset == "Event_Mercader" then
		DeidaraProps.SculptorClayTable(DeidaraLayout.ToCFrame(orig, z.MinX + 14, g, 48, 90)).Parent = propsFolder
		Core.BuildSupplyCluster(DeidaraLayout.ToCFrame(orig, z.MaxX - 12, g, 54, -18), Palette.WoodMid, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		Core.BuildTimberBundle(DeidaraLayout.ToCFrame(orig, z.MinX + 12, g, 24, 86), Palette.WoodMid, Palette.WoodDark).Parent = propsFolder
		Core.BuildStoneLanternToro(DeidaraLayout.ToCFrame(orig, z.MinX + 10, g, 52, 0), 0.9, Palette.StoneWall, Palette.StoneDark, Palette.BlastYellow, true).Parent = propsFolder
		if z.EventSpot then DeidaraProps.EventPlaceholderPad(DeidaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder end
	elseif preset == "Event_RefugioAliado" then
		DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, -22, g, 42, 0), 0.9).Parent = propsFolder
		Core.BuildStoneLanternToro(DeidaraLayout.ToCFrame(orig, -16, g, 34, 0), 0.9, Palette.StoneWall, Palette.StoneDark, Palette.BlastYellow, true).Parent = propsFolder
		if z.EventSpot then DeidaraProps.EventPlaceholderPad(DeidaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder end
	elseif preset == "Event_SantuarioArcilla" then
		DeidaraProps.OrigamiClayPylon(DeidaraLayout.ToCFrame(orig, -22, g, 60, 20), 0.65, 0).Parent = propsFolder
		Core.BuildStoneLanternToro(DeidaraLayout.ToCFrame(orig, 22, g, 60, 0), 0.9, Palette.StoneWall, Palette.StoneDark, Palette.PortalTeal, true).Parent = propsFolder
		if z.EventSpot then DeidaraProps.EventPlaceholderPad(DeidaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder end
	elseif preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(DeidaraLayout.ToCFrame(orig, z.MaxX - 13, g, 56, -16), Palette.WoodMid, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		Core.BuildStoneLanternToro(DeidaraLayout.ToCFrame(orig, z.MaxX - 10, g, 24, 0), 0.9, Palette.StoneWall, Palette.StoneDark, Palette.BlastYellow, true).Parent = propsFolder
		if z.EventSpot then DeidaraProps.EventPlaceholderPad(DeidaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder end
	elseif preset == "Boss_DeidaraCrater" then
		local r = z.Radius or 128
		Core.MakePart(Vector3.new(0.8, r * 2.02, r * 2.02), DeidaraLayout.ToCFrame(orig, 0, g - 0.14, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "DeidaraBossFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sandstone, Color = Palette.SandLight,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder
		for _, cDef in ipairs({ { -64, -44, 15 }, { 64, -40, 14 }, { -56, 52, 16 }, { 58, 50, 14 } }) do
			DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, cDef[1], g + 0.12, midF + cDef[2], 0), cDef[3]).Parent = propsFolder
		end
		-- Dos tótems geométricos OrigamiClayPylon reemplazando dragón y ave detallados
		DeidaraProps.OrigamiClayPylon(DeidaraLayout.ToCFrame(orig, -r - 12, g + 8, midF + 14, 86), 1.45, 0).Parent = structuresFolder
		DeidaraProps.OrigamiClayPylon(DeidaraLayout.ToCFrame(orig, r + 12, g + 8, midF + 20, -86), 1.45, 1.8).Parent = structuresFolder
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.ScorchedWarningPost(DeidaraLayout.ToCFrame(orig, side * 44, g, midF - 96, side * 12), side * 0.7).Parent = propsFolder
			DeidaraProps.SmolderingDebrisPile(DeidaraLayout.ToCFrame(orig, side * 86, g, midF + 10, 0), side).Parent = propsFolder
			DeidaraProps.DesertAgaveCluster(DeidaraLayout.ToCFrame(orig, side * 94, g, midF - 38, 0), 1.35).Parent = propsFolder
		end
		DeidaraProps.SculptorClayTable(DeidaraLayout.ToCFrame(orig, -76, g, midF + 78, 32)).Parent = propsFolder
		local p = DeidaraLayout.EXIT_PORTAL_LOCAL
		DeidaraProps.HidanKakuzuExitPortal(DeidaraLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 36, TargetLabel = "BOSQUE DE JASHIN · HIDAN Y KAKUZU", SubLabel = "SELLADO — Derrota a Deidara",
		}).Parent = structuresFolder
	end
end

function DeidaraStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { DeidaraLayout.DoorOffer }
	return Core.PickBranchOffers(DeidaraLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = DeidaraLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en DeidaraLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", DeidaraLayout.ToWorld(orig, z.CenterX, DeidaraLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = DeidaraLayout.ToCFrame(orig, z.CenterX, DeidaraLayout.GROUND_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, DeidaraLayout.GROUND_Y, z, bF, DeidaraLayout.ToWorld, DeidaraLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, DeidaraLayout.GROUND_Y, z, mF, DeidaraLayout.ToCFrame, "Deidara", DeidaraLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function DeidaraStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, DeidaraLayout, "Deidara", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	DeidaraStage.ApplyZoneLighting(templateId)
	local def = DeidaraLayout.Templates[templateId]
	if def then DeidaraHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, DeidaraStage.GetExitPortal(stage), "Deidara")
	end
	return newChamber
end

function DeidaraStage.SetupBranchDoors(stage: Model, doorOffers: { DeidaraLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then DeidaraLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = DeidaraLayout.GROUND_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: DeidaraLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = DeidaraLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: DeidaraLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossDeidara" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			DeidaraProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = DeidaraProps.ConnectingCanyonPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Deidara")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			DeidaraProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function DeidaraStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function DeidaraStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function DeidaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or DeidaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	DeidaraStage.Clear(orig)
	if shouldApplyLighting then DeidaraStage.ApplyLighting() end
	DeidaraStage.BuildTerrain(orig)
	local stage = Instance.new("Model"); stage.Name = "DeidaraStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	buildCanyonBackdrop(orig).Parent = stage
	local initId = (options and options.InitialTemplateId) or DeidaraLayout.PickInitialTemplateId()
	if not DeidaraLayout.Templates[initId] then initId = DeidaraLayout.PickInitialTemplateId() end
	DeidaraStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function DeidaraStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and DeidaraLayout.Templates[id] then id else DeidaraLayout.DEFAULT_START_TEMPLATE_ID
end
function DeidaraStage.GetActiveZoneDef(stage: Model): DeidaraLayout.ZoneDef return DeidaraLayout.Templates[DeidaraStage.GetActiveTemplateId(stage)] end
function DeidaraStage.IsActiveEventChamber(stage: Model): boolean return DeidaraStage.GetActiveZoneDef(stage).Category == "Event" end
function DeidaraStage.GetActiveEventLabel(stage: Model): string?
	local z = DeidaraStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function DeidaraStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = DeidaraStage.GetActiveZoneDef(stage)
	return DeidaraLayout.ToWorld(orig, 0, DeidaraLayout.GROUND_Y + 3, z.EntryF)
end
function DeidaraStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = DeidaraStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = DeidaraLayout.EXIT_PORTAL_LOCAL; exitPos = DeidaraLayout.ToWorld(orig, p.X, DeidaraLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (DeidaraLayout.ToCFrame(orig, chosen.X, DeidaraLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = DeidaraLayout.ToWorld(orig, z.CenterX, DeidaraLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function DeidaraStage.GetZoneIdForRound(roundNum: number): string return DeidaraStage.ROUND_ZONES[math.clamp(roundNum, 1, #DeidaraStage.ROUND_ZONES)] end
function DeidaraStage.GetZoneDef(zoneId: string): DeidaraLayout.ZoneDef? return DeidaraLayout.Templates[zoneId] or DeidaraLayout.Templates[DeidaraLayout.DEFAULT_START_TEMPLATE_ID] end
function DeidaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN; local z = DeidaraLayout.Templates[zoneId]
	return DeidaraLayout.ToWorld(orig, 0, DeidaraLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end
function DeidaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN; local z = DeidaraLayout.Templates[zoneId] or DeidaraLayout.Templates[DeidaraLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = DeidaraLayout.EXIT_PORTAL_LOCAL; exitPos = DeidaraLayout.ToWorld(orig, p.X, DeidaraLayout.GROUND_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = DeidaraLayout.ToWorld(orig, z.CenterX, DeidaraLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function DeidaraStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, DeidaraStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
function DeidaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN; local b = DeidaraLayout.BOSS_SPAWN_LOCAL
	return DeidaraLayout.ToWorld(orig, b.X, DeidaraLayout.GROUND_Y + 1, b.F)
end
function DeidaraStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = DeidaraStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function DeidaraStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) DeidaraStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function DeidaraStage.IsEventChamber(zoneId: string): boolean local z = DeidaraLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function DeidaraStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("HidanKakuzuExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function DeidaraStage.GetExitPortalTrigger(stage: Model): BasePart? local p = DeidaraStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("HidanKakuzuPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function DeidaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(DeidaraStage.GetExitPortal(stage), active, instant)
	end
end

DeidaraStage.ResetBossEncounter = Encounter.Reset
DeidaraStage.SetBossFightPhase = Encounter.Phase
DeidaraStage.BindPortalToBoss = Encounter.Bind

return DeidaraStage
