--!strict
-- Orquestador dinámico y NO LINEAL de Konoha bajo Asedio (Pain), 100% nativo (sin Blender/Hunyuan).
-- Preserva la firma GetBossSpawn(stage, _zoneId?, origin?) para UsesZoneIdForBossSpawn.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local NarutoProps = require(script.Parent:WaitForChild("NarutoProps"))
local NarutoHazards = require(script.Parent:WaitForChild("NarutoHazards"))

local Palette = NarutoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local NarutoStage = {}
NarutoStage.ROUND_ZONES = NarutoLayout.RoundZones
NarutoStage.TOTAL_ANTECHAMBERS = NarutoLayout.TOTAL_ANTECHAMBERS
NarutoStage.TOTAL_CHAMBERS = NarutoLayout.TOTAL_CHAMBERS

function NarutoStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"NarutoStage", { "NarutoColorCorrection", "NarutoBloom", "NarutoSunRays" }, "NarutoClouds",
		NarutoLayout.TerrainBounds, origin or NarutoLayout.DEFAULT_ORIGIN, NarutoLayout.ToWorld, NarutoHazards.StopAll
	)
end

function NarutoStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 16.8
	Lighting.GeographicLatitude = 32
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(118, 108, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(154, 138, 122)
	Lighting.ExposureCompensation = 0.23
	Lighting.EnvironmentDiffuseScale = 0.60
	Lighting.EnvironmentSpecularScale = 0.25

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.18
	atmosphere.Color = Color3.fromRGB(204, 184, 162)
	atmosphere.Decay = Color3.fromRGB(184, 138, 118)
	atmosphere.Glare = 0.22
	atmosphere.Haze = 1.6

	local cc = Lighting:FindFirstChild("NarutoColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "NarutoColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = 0.02; cc.Contrast = 0.035; cc.TintColor = Color3.fromRGB(252, 240, 228)

	local bloom = Lighting:FindFirstChild("NarutoBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "NarutoBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.42; bloom.Size = 20; bloom.Threshold = 1.42

	local clouds = workspace.Terrain:FindFirstChild("NarutoClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "NarutoClouds" end
	clouds.Cover = 0.52; clouds.Density = 0.40; clouds.Color = Color3.fromRGB(242, 228, 214); clouds.Parent = workspace.Terrain
end

function NarutoStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = NarutoLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = NarutoLayout.LightingPresets[key] or NarutoLayout.LightingPresets.KonohaDusk
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient:Lerp(Color3.fromRGB(154, 145, 138), 0.26)
	Lighting.OutdoorAmbient = profile.OutdoorAmbient:Lerp(Color3.fromRGB(154, 145, 138), 0.26)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("NarutoClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

function NarutoStage.BuildTerrain(origin: Vector3?)
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.Grass)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.Dirt)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CliffRed)

	local chunk = 360
	for fStart = -160, 390, chunk do
		Core.FillTerrainBlock(orig, -320, 320, -22, -1, fStart, math.min(390, fStart + chunk), Enum.Material.Grass, NarutoLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -240, 240, -2, 0, -20, 340, Enum.Material.Ground, NarutoLayout.ToWorld)
	task.wait()
end

local function buildKonohaBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "KonohaBackdrop"
	local g = NarutoLayout.GROUND_Y
	NarutoProps.KonohaCliffBackdrop(NarutoLayout.ToCFrame(orig, 0, g - 1, 315, 0), 260, 96).Parent = folder
	for _, s in ipairs({ -1, 1 }) do
		NarutoProps.KonohaHouse(NarutoLayout.ToCFrame(orig, s * 170, g, 120, s * -90), 42, 22, Palette.RoofRed).Parent = folder
		NarutoProps.KonohaHouse(NarutoLayout.ToCFrame(orig, s * 175, g, 200, s * -90), 38, 20, Palette.GreenTile).Parent = folder
	end
	return folder
end

local function addRectFraming(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder)
	local g = NarutoLayout.GROUND_Y
	local leftBays: { Core.DoorBayDef } = {}
	local frontBays: { Core.DoorBayDef } = {}
	local rightBays: { Core.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local s = Core.GetBaySide(bay)
		if s == "Left" then table.insert(leftBays, bay)
		elseif s == "Right" then table.insert(rightBays, bay)
		else table.insert(frontBays, bay) end
	end
	local function sideAlongF(xPos: number, bays: { Core.DoorBayDef })
		local sorted = table.clone(bays); table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursor = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local gap = (bay.F - bay.Width * 0.5 - 1.5) - cursor
			if gap > 5 then
				NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, xPos, g, cursor + gap * 0.5, 90), gap, 7.2).Parent = structuresFolder
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, xPos, g, cursor + tail * 0.5, 90), tail, 7.2).Parent = structuresFolder
		end
	end
	NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 0, g, z.MinF - 1, 0), z.MaxX - z.MinX - 2, 7.2).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, leftBays)
	sideAlongF(z.MaxX + 1.2, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 0), gap, 7.2).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 0), tailX, 7.2).Parent = structuresFolder end
end

local function addCircleFraming(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 66) + 1.2
	local g = NarutoLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 22 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 36
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 28
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, lx, g, lf, math.deg(ang)), math.max(5, segLen - 1.0), 8.2).Parent = structuresFolder
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = NarutoLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset
	local isCrater = preset == "Combat_CampoDevastado" or preset == "Combat_TrincheraRinnegan" or preset == "Boss_PainCrater"

	if z.Shape == "Rect" then
		NarutoProps.KonohaFloorSlab(NarutoLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2, isCrater).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	-- Ceniza suspendida ligera (Rate <= 5) + haz solar
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, NarutoLayout.ToWorld(orig, -24, g + 56, midF - 14), NarutoLayout.ToWorld(orig, -4, g + 0.6, midF + 14), 10, 24, Palette.AshTint, 0.88, 0.25)
		Core.CreateAmbientEmitter(NarutoLayout.ToCFrame(orig, 0, g + 9, midF, 0), Vector3.new(width * 0.72, 12, length * 0.72), Palette.AshTint, Palette.StoneLight, 5, 0.52, 0.6, 1.6, 3.6, 5.8, 0.35).Parent = propsFolder
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "NarutoSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = NarutoLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Cobblestone; sp.Color = Palette.Dirt; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_PuertaKonoha" then
		NarutoProps.KonohaMainGate(NarutoLayout.ToCFrame(orig, 0, g, z.MinF + 8, 0), 34, 22).Parent = propsFolder
		NarutoProps.KonohaShopStall(NarutoLayout.ToCFrame(orig, -46, g, midF + 18, 90)).Parent = propsFolder
		NarutoProps.KonohaMemorialStone(NarutoLayout.ToCFrame(orig, 44, g, midF + 22, -90)).Parent = propsFolder
		for _, s in ipairs({ -1, 1 }) do
			NarutoProps.KonohaBanner(NarutoLayout.ToCFrame(orig, s * 28, g, midF, 0), 14, s).Parent = propsFolder
			NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, s * 24, g, midF - 20, 0), true).Parent = propsFolder
		end
	elseif preset == "Combat_AldeaAsediada" then
		for _, s in ipairs({ -1, 1 }) do
			NarutoProps.Watchtower(NarutoLayout.ToCFrame(orig, s * 54, g, midF - 18, 0), 22).Parent = propsFolder
			NarutoProps.RustedTank(NarutoLayout.ToCFrame(orig, s * 36, g, midF + 24, s * 20)).Parent = propsFolder
			NarutoProps.BrokenUtilityPole(NarutoLayout.ToCFrame(orig, s * 46, g, midF + 4, 0)).Parent = propsFolder
			NarutoProps.ShatteredRoofTilePile(NarutoLayout.ToCFrame(orig, s * 28, g, midF - 30, 0)).Parent = propsFolder
			NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, s * 28, g, midF, 0), true).Parent = propsFolder
		end
		NarutoProps.KonohaShopStall(NarutoLayout.ToCFrame(orig, -48, g, midF + 38, 90)).Parent = propsFolder
	elseif preset == "Combat_PlazaHokage" then
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, g, midF, 0), 36).Parent = propsFolder
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			NarutoProps.KonohaBanner(NarutoLayout.ToCFrame(orig, math.cos(ang) * 44, g, midF + math.sin(ang) * 44, 0), 14, i * 0.8).Parent = propsFolder
		end
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, -26, g, midF, 0), true).Parent = propsFolder
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, 26, g, midF, 0), true).Parent = propsFolder
	elseif preset == "Combat_CampoDevastado" or preset == "Combat_TrincheraRinnegan" then
		for _, pt in ipairs({ { -36, -20 }, { 36, -20 }, { -34, 24 }, { 34, 24 } }) do
			NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, pt[1], g, midF + pt[2], pt[1]), 1.0).Parent = propsFolder
		end
		NarutoProps.FloatingCraterDebris(NarutoLayout.ToCFrame(orig, -28, g + 14, midF, 0), 4.6, 0.2).Parent = propsFolder
		NarutoProps.FloatingCraterDebris(NarutoLayout.ToCFrame(orig, 30, g + 16, midF + 8, 0), 5.2, 1.4).Parent = propsFolder
	elseif preset == "Combat_CalleRuinas" then
		for _, s in ipairs({ -1, 1 }) do
			NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, s * 38, g, midF - 14, s * 15), 18, 14).Parent = propsFolder
			NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, s * 38, g, midF + 26, -s * 12), 16, 12).Parent = propsFolder
			NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, s * 24, g, midF, 0), true).Parent = propsFolder
		end
	elseif preset == "Event_Mercader" then
		Core.BuildSupplyCluster(NarutoLayout.ToCFrame(orig, z.MaxX - 12, g, 54, -18), Palette.Wood, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		Core.BuildTimberBundle(NarutoLayout.ToCFrame(orig, z.MinX + 12, g, 24, 86), Palette.Wood, Palette.WoodDark).Parent = propsFolder
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, z.MinX + 10, g, 52, 0), true).Parent = propsFolder
		if z.EventSpot then NarutoProps.EventPlaceholderPad(NarutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder end
	elseif preset == "Event_RefugioAliado" then
		NarutoProps.KonohaBanner(NarutoLayout.ToCFrame(orig, -20, g, 52, 0), 14, 0.5).Parent = propsFolder
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, -16, g, 34, 0), true).Parent = propsFolder
		if z.EventSpot then NarutoProps.EventPlaceholderPad(NarutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder end
	elseif preset == "Event_SantuarioHoja" then
		NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, -22, g, 60, 0), 0.75).Parent = propsFolder
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, 22, g, 60, 0), true).Parent = propsFolder
		if z.EventSpot then NarutoProps.EventPlaceholderPad(NarutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder end
	elseif preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(NarutoLayout.ToCFrame(orig, z.MaxX - 13, g, 56, -16), Palette.Wood, Palette.WoodLight, Palette.WoodDark).Parent = propsFolder
		NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, z.MaxX - 10, g, 24, 0), true).Parent = propsFolder
		if z.EventSpot then NarutoProps.EventPlaceholderPad(NarutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder end
	elseif preset == "Boss_PainCrater" then
		local r = z.Radius or 132
		Core.MakePart(Vector3.new(0.52, r * 2.02, r * 2.02), NarutoLayout.ToCFrame(orig, 0, g, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "PainCraterFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.ConcreteCrater,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, g, midF, 0), 38).Parent = propsFolder
		for i = 0, 5 do
			local ang = math.rad(i * 60 + 30)
			NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, math.cos(ang) * 86, g, midF + math.sin(ang) * 86, math.deg(ang)), 1.35).Parent = propsFolder
			NarutoProps.FloatingCraterDebris(NarutoLayout.ToCFrame(orig, math.cos(ang) * 98, g + 18 + (i % 2) * 8, midF + math.sin(ang) * 98, 0), 6.2, i * 1.1).Parent = propsFolder
		end
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			NarutoProps.StoneLantern(NarutoLayout.ToCFrame(orig, math.cos(ang) * 68, g, midF + math.sin(ang) * 68, 0), true).Parent = propsFolder
			NarutoProps.ShatteredRoofTilePile(NarutoLayout.ToCFrame(orig, math.cos(ang) * 102, g, midF + math.sin(ang) * 102, 0)).Parent = propsFolder
		end
		NarutoProps.BrokenUtilityPole(NarutoLayout.ToCFrame(orig, -92, g, midF - 18, 12)).Parent = propsFolder
		NarutoProps.BrokenUtilityPole(NarutoLayout.ToCFrame(orig, 92, g, midF + 18, -12)).Parent = propsFolder
		NarutoProps.RinneganSkyHalo(NarutoLayout.ToCFrame(orig, -34, g + 48, z.MaxF + 35, 0), 28).Parent = propsFolder
		local p = NarutoLayout.EXIT_PORTAL_LOCAL
		NarutoProps.KabutoExitPortal(NarutoLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 36, TargetLabel = "CUEVA RYUCHI · KABUTO", SubLabel = "SELLADO — Derrota a Pain",
		}).Parent = structuresFolder
	end
end

function NarutoStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { NarutoLayout.DoorOffer }
	return Core.PickBranchOffers(NarutoLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = NarutoLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en NarutoLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", NarutoLayout.ToWorld(orig, z.CenterX, NarutoLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = NarutoLayout.ToCFrame(orig, z.CenterX, NarutoLayout.GROUND_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, NarutoLayout.GROUND_Y, z, bF, NarutoLayout.ToWorld, NarutoLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, NarutoLayout.GROUND_Y, z, mF, NarutoLayout.ToCFrame, "Naruto", NarutoLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function NarutoStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, NarutoLayout, "Naruto", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	NarutoStage.ApplyZoneLighting(templateId)
	local def = NarutoLayout.Templates[templateId]
	if def then NarutoHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, NarutoStage.GetExitPortal(stage), "Naruto")
	end
	return newChamber
end

function NarutoStage.SetupBranchDoors(stage: Model, doorOffers: { NarutoLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then NarutoLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = NarutoLayout.GROUND_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: NarutoLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = NarutoLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: NarutoLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossPain" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			NarutoProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = NarutoProps.ConnectingStreetPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Naruto")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			NarutoProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function NarutoStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function NarutoStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function NarutoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or NarutoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	NarutoStage.Clear(orig)
	if shouldApplyLighting then NarutoStage.ApplyLighting() end
	NarutoStage.BuildTerrain(orig)
	local stage = Instance.new("Model"); stage.Name = "NarutoStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	buildKonohaBackdrop(orig).Parent = stage
	local initId = (options and options.InitialTemplateId) or NarutoLayout.PickInitialTemplateId()
	if not NarutoLayout.Templates[initId] then initId = NarutoLayout.PickInitialTemplateId() end
	NarutoStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function NarutoStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and NarutoLayout.Templates[id] then id else NarutoLayout.DEFAULT_START_TEMPLATE_ID
end
function NarutoStage.GetActiveZoneDef(stage: Model): NarutoLayout.ZoneDef return NarutoLayout.Templates[NarutoStage.GetActiveTemplateId(stage)] end
function NarutoStage.IsActiveEventChamber(stage: Model): boolean return NarutoStage.GetActiveZoneDef(stage).Category == "Event" end
function NarutoStage.GetActiveEventLabel(stage: Model): string?
	local z = NarutoStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function NarutoStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = NarutoStage.GetActiveZoneDef(stage)
	return NarutoLayout.ToWorld(orig, 0, NarutoLayout.GROUND_Y + 3, z.EntryF)
end
function NarutoStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = NarutoStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = NarutoLayout.EXIT_PORTAL_LOCAL; exitPos = NarutoLayout.ToWorld(orig, p.X, NarutoLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (NarutoLayout.ToCFrame(orig, chosen.X, NarutoLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = NarutoLayout.ToWorld(orig, z.CenterX, NarutoLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function NarutoStage.GetZoneIdForRound(roundNum: number): string return NarutoStage.ROUND_ZONES[math.clamp(roundNum, 1, #NarutoStage.ROUND_ZONES)] end
function NarutoStage.GetZoneDef(zoneId: string): NarutoLayout.ZoneDef? return NarutoLayout.Templates[zoneId] or NarutoLayout.Templates[NarutoLayout.DEFAULT_START_TEMPLATE_ID] end
function NarutoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN; local z = NarutoLayout.Templates[zoneId]
	return NarutoLayout.ToWorld(orig, 0, NarutoLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end
function NarutoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN; local z = NarutoLayout.Templates[zoneId] or NarutoLayout.Templates[NarutoLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = NarutoLayout.EXIT_PORTAL_LOCAL; exitPos = NarutoLayout.ToWorld(orig, p.X, NarutoLayout.GROUND_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = NarutoLayout.ToWorld(orig, z.CenterX, NarutoLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function NarutoStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, NarutoStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
-- Mantiene compatibilidad con UsesZoneIdForBossSpawn = true en NarutoArcRegistry
function NarutoStage.GetBossSpawn(stage: Model, _zoneId: any?, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or (if typeof(_zoneId) == "Vector3" then _zoneId else NarutoLayout.DEFAULT_ORIGIN)
	local b = NarutoLayout.BOSS_SPAWN_LOCAL
	return NarutoLayout.ToWorld(orig, b.X, NarutoLayout.GROUND_Y + 1, b.F)
end
function NarutoStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = NarutoStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function NarutoStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) NarutoStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function NarutoStage.IsEventChamber(zoneId: string): boolean local z = NarutoLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function NarutoStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("KabutoExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function NarutoStage.GetExitPortalTrigger(stage: Model): BasePart? local p = NarutoStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("KabutoPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function NarutoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(NarutoStage.GetExitPortal(stage), active, instant)
	end
end

NarutoStage.ResetBossEncounter = Encounter.Reset
NarutoStage.SetBossFightPhase = Encounter.Phase
NarutoStage.BindPortalToBoss = Encounter.Bind

return NarutoStage
