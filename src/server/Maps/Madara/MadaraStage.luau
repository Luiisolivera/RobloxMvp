--!strict
-- Orquestador dinámico y NO LINEAL del Campo de Guerra / Cráter de Madara, 100% nativo.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local MadaraLayout = require(script.Parent:WaitForChild("MadaraLayout"))
local MadaraProps = require(script.Parent:WaitForChild("MadaraProps"))
local MadaraHazards = require(script.Parent:WaitForChild("MadaraHazards"))

local Palette = MadaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local MadaraStage = {}
MadaraStage.ROUND_ZONES = MadaraLayout.RoundZones
MadaraStage.TOTAL_ANTECHAMBERS = MadaraLayout.TOTAL_ANTECHAMBERS
MadaraStage.TOTAL_CHAMBERS = MadaraLayout.TOTAL_CHAMBERS

function MadaraStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"MadaraStage", { "MadaraColorCorrection", "MadaraBloom" }, "MadaraClouds",
		MadaraLayout.TerrainBounds, origin or MadaraLayout.DEFAULT_ORIGIN, MadaraLayout.ToWorld, MadaraHazards.StopAll
	)
end

function MadaraStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 18.2
	Lighting.GeographicLatitude = 26
	Lighting.Brightness = 1.95
	Lighting.Ambient = Color3.fromRGB(112, 72, 64)
	Lighting.OutdoorAmbient = Color3.fromRGB(148, 88, 76)
	Lighting.ExposureCompensation = 0.47
	Lighting.EnvironmentDiffuseScale = 0.56
	Lighting.EnvironmentSpecularScale = 0.28

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.20
	atmosphere.Color = Color3.fromRGB(154, 78, 66)
	atmosphere.Decay = Color3.fromRGB(111, 83, 104)
	atmosphere.Glare = 0.25
	atmosphere.Haze = 2.2

	local cc = Lighting:FindFirstChild("MadaraColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "MadaraColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = -0.04; cc.Contrast = 0.035; cc.TintColor = Color3.fromRGB(255, 241, 237)

	local bloom = Lighting:FindFirstChild("MadaraBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "MadaraBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.48; bloom.Size = 22; bloom.Threshold = 1.32

	local clouds = workspace.Terrain:FindFirstChild("MadaraClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "MadaraClouds" end
	clouds.Cover = 0.62; clouds.Density = 0.46; clouds.Color = Color3.fromRGB(186, 112, 98); clouds.Parent = workspace.Terrain
end

function MadaraStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = MadaraLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = MadaraLayout.LightingPresets[key] or MadaraLayout.LightingPresets.WarCrimson
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient:Lerp(Color3.fromRGB(165, 147, 158), 0.57)
	Lighting.OutdoorAmbient = profile.OutdoorAmbient:Lerp(Color3.fromRGB(165, 147, 158), 0.57)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor:Lerp(Color3.fromRGB(177, 159, 170), 0.43)
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("MadaraClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

function MadaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Slate, Palette.ScorchedGround)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.RockDark)
	terrain:SetMaterialColor(Enum.Material.Basalt, Palette.CraterRock)

	local chunk = 360
	for fStart = -160, 420, chunk do
		Core.FillTerrainBlock(orig, -340, 340, -22, -1, fStart, math.min(420, fStart + chunk), Enum.Material.Slate, MadaraLayout.ToWorld)
		task.wait()
	end
	task.wait()
end

local function buildWarBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "MadaraBackdrop"
	local g = MadaraLayout.GROUND_Y
	-- Luna de sangre con halo giratorio y meteoros suspendidos SIN PointLight
	for i, m in ipairs({ { -135, 130, 145, 22 }, { 140, 140, 175, 26 }, { -72, 128, 290, 20 }, { 80, 136, 300, 24 } }) do
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, m[1], g + m[2], m[3], 0), m[4], i * 1.1).Parent = folder
	end
	for _, s in ipairs({ -1, 1 }) do
		MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, s * 172, g, 240, s * -45), 2.1).Parent = folder
		MadaraProps.ShatteredRockSpire(MadaraLayout.ToCFrame(orig, s * 188, g, 140, s * 18), 58, 22).Parent = folder
		MadaraProps.ShatteredRockSpire(MadaraLayout.ToCFrame(orig, s * 150, g, 318, s * -22), 72, 26).Parent = folder
	end
	MadaraProps.GodTreeRootArch(MadaraLayout.ToCFrame(orig, 0, g, 304, 0), 128, 48).Parent = folder
	return folder
end

local function addRectFraming(orig: Vector3, z: MadaraLayout.ZoneDef, structuresFolder: Folder)
	local g = MadaraLayout.GROUND_Y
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
				MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, xPos, g, cursor + gap * 0.5, 0), gap).Parent = structuresFolder
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, xPos, g, cursor + tail * 0.5, 0), tail).Parent = structuresFolder
		end
	end
	MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, 0, g, z.MinF - 1, 90), z.MaxX - z.MinX - 2).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, leftBays)
	sideAlongF(z.MaxX + 1.2, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 90), gap).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 90), tailX).Parent = structuresFolder end
end

local function addCircleFraming(orig: Vector3, z: MadaraLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 1.2
	local g = MadaraLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 24 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 36
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 28
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			MadaraProps.WarWallSegment(MadaraLayout.ToCFrame(orig, lx, g, lf, math.deg(ang) + 90), math.max(5, segLen - 1.0)).Parent = structuresFolder
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: MadaraLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = MadaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		MadaraProps.WarFloorSlab(MadaraLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	-- Ascuas flotantes ligeras (Rate <= 5) + haz carmesí
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, MadaraLayout.ToWorld(orig, -22, g + 60, midF - 12), MadaraLayout.ToWorld(orig, -4, g + 0.6, midF + 14), 10, 24, Palette.EmberTint, 0.86, 0.25)
		Core.CreateAmbientEmitter(MadaraLayout.ToCFrame(orig, 0, g + 8, midF, 0), Vector3.new(width * 0.72, 12, length * 0.72), Palette.MagmaOrange, Palette.MagmaCrimson, 5, 0.42, 0.8, 2.2, 3.6, 5.8, 0.32).Parent = propsFolder
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "MadaraSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = MadaraLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Slate; sp.Color = Palette.ScorchedGround; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_LlanuraCalcinada" or preset == "Combat_TrincheraMagma" then
		MadaraProps.ChakraFissure(MadaraLayout.ToCFrame(orig, -28, g, midF, 24), 44, 2.2, 0.1).Parent = propsFolder
		MadaraProps.ChakraFissure(MadaraLayout.ToCFrame(orig, 28, g, midF, -22), 44, 2.2, 1.0).Parent = propsFolder
		for _, s in ipairs({ -1, 1 }) do
			MadaraProps.WarBanner(MadaraLayout.ToCFrame(orig, s * 42, g, midF - 18, 0), 14, s).Parent = propsFolder
			MadaraProps.BrokenWarBarricade(MadaraLayout.ToCFrame(orig, s * 38, g, midF + 28, s * -22), 14).Parent = propsFolder
		end
		MadaraProps.ShinobiAllianceBannerCluster(MadaraLayout.ToCFrame(orig, -46, g, midF + 4, 20), 0.4).Parent = propsFolder
	elseif preset == "Combat_CampoEspadas" then
		for i = 1, 8 do
			local ang = math.rad(i * 45)
			MadaraProps.PlantedBlade(MadaraLayout.ToCFrame(orig, math.cos(ang) * 34, g, midF + math.sin(ang) * 34, i * 32), 1.15).Parent = propsFolder
		end
		MadaraProps.WarBanner(MadaraLayout.ToCFrame(orig, -38, g, midF, 0), 15, 0.4).Parent = propsFolder
		MadaraProps.WarBanner(MadaraLayout.ToCFrame(orig, 38, g, midF, 0), 15, 1.3).Parent = propsFolder
	elseif preset == "Combat_CrestaMeteoros" or preset == "Combat_BordeTsukuyomi" then
		for _, s in ipairs({ -1, 1 }) do
			MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, s * 46, g + 26, midF, 0), 9.0, s).Parent = propsFolder
			MadaraProps.ChakraFissure(MadaraLayout.ToCFrame(orig, s * 22, g, midF, s * 30), 34, 2.0, s).Parent = propsFolder
		end
	elseif preset == "Combat_RaicesDivinas" then
		for _, s in ipairs({ -1, 1 }) do
			MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, s * 44, g, midF + 16, s * -35), 1.25).Parent = propsFolder
			MadaraProps.PlantedBlade(MadaraLayout.ToCFrame(orig, s * 28, g, midF - 16, 0), 1.1).Parent = propsFolder
		end
	elseif preset == "Event_Mercader" or preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(MadaraLayout.ToCFrame(orig, z.MaxX - 12, g, 52, -18), Palette.RootWood, Palette.PortalGold, Palette.RootDark).Parent = propsFolder
		MadaraProps.StoneLantern(MadaraLayout.ToCFrame(orig, z.MinX + 10, g, 48, 0), true).Parent = propsFolder
		if z.EventSpot then MadaraProps.EventPlaceholderPad(MadaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), z.EventKind or "CustomEvent", "CÁMARA VACÍA · EVENTO", z.EventDescription or "Espacio reservado").Parent = structuresFolder end
	elseif preset == "Event_RefugioAliado" or preset == "Event_SantuarioGuerra" then
		MadaraProps.WarBanner(MadaraLayout.ToCFrame(orig, -22, g, 52, 0), 14, 0.3).Parent = propsFolder
		MadaraProps.StoneLantern(MadaraLayout.ToCFrame(orig, 22, g, 52, 0), true).Parent = propsFolder
		if z.EventSpot then MadaraProps.EventPlaceholderPad(MadaraLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), z.EventKind or "Shrine", "CÁMARA VACÍA · EVENTO", z.EventDescription or "Espacio reservado").Parent = structuresFolder end
	elseif preset == "Boss_MadaraCrater" then
		local r = z.Radius or 148
		-- MadaraCraterFloor top = +0.20 (altura 0.40 centrada en g)
		Core.MakePart(Vector3.new(0.40, r * 2.02, r * 2.02), MadaraLayout.ToCFrame(orig, 0, g, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "MadaraCraterFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.ScorchedGround,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder
		-- Fisuras radiales claramente encima (top = +0.38, >= 0.18 studs sobre el suelo)
		for i = 0, 5 do
			local ang = math.rad(i * 60 + 15)
			MadaraProps.ChakraFissure(MadaraLayout.ToCFrame(orig, math.cos(ang) * 64, g, midF + math.sin(ang) * 64, -math.deg(ang)), 68, 2.6, i * 0.7).Parent = propsFolder
		end
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, math.cos(ang) * (r - 12), g, midF + math.sin(ang) * (r - 12), -math.deg(ang)), 1.5).Parent = propsFolder
			MadaraProps.WarBanner(MadaraLayout.ToCFrame(orig, math.cos(ang) * 96, g, midF + math.sin(ang) * 96, 0), 16, i * 0.9).Parent = propsFolder
			MadaraProps.ShinobiAllianceBannerCluster(MadaraLayout.ToCFrame(orig, math.cos(ang) * 112, g, midF + math.sin(ang) * 112, -math.deg(ang)), i * 0.8).Parent = propsFolder
		end
		MadaraProps.TsukuyomiSkyBeam(propsFolder, MadaraLayout.ToWorld(orig, 0, g + 148, 360), MadaraLayout.ToWorld(orig, 0, g + 1.0, midF), 0.2)
		MadaraProps.BrokenWarBarricade(MadaraLayout.ToCFrame(orig, -46, g, midF - 94, 18), 18).Parent = propsFolder
		MadaraProps.BrokenWarBarricade(MadaraLayout.ToCFrame(orig, 46, g, midF - 94, -18), 18).Parent = propsFolder
		local p = MadaraLayout.EXIT_PORTAL_LOCAL
		MadaraProps.FinalArcExitPortal(MadaraLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 38, TargetLabel = "VICTORIA · FIN DEL ARCO", SubLabel = "SELLADO — Derrota a Madara",
		}).Parent = structuresFolder
	end
end

function MadaraStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { MadaraLayout.DoorOffer }
	return Core.PickBranchOffers(MadaraLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = MadaraLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en MadaraLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", MadaraLayout.ToWorld(orig, z.CenterX, MadaraLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = MadaraLayout.ToCFrame(orig, z.CenterX, MadaraLayout.GROUND_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, MadaraLayout.GROUND_Y, z, bF, MadaraLayout.ToWorld, MadaraLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, MadaraLayout.GROUND_Y, z, mF, MadaraLayout.ToCFrame, "Madara", MadaraLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function MadaraStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, MadaraLayout, "Madara", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	MadaraStage.ApplyZoneLighting(templateId)
	local def = MadaraLayout.Templates[templateId]
	if def then MadaraHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, MadaraStage.GetExitPortal(stage), "Madara")
	end
	return newChamber
end

function MadaraStage.SetupBranchDoors(stage: Model, doorOffers: { MadaraLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then MadaraLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = MadaraLayout.GROUND_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: MadaraLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = MadaraLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: MadaraLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossMadara" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			MadaraProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = MadaraProps.ConnectingWarPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Madara")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			MadaraProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function MadaraStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function MadaraStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function MadaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or MadaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	MadaraStage.Clear(orig)
	if shouldApplyLighting then MadaraStage.ApplyLighting() end
	MadaraStage.BuildTerrain(orig)
	local stage = Instance.new("Model"); stage.Name = "MadaraStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	buildWarBackdrop(orig).Parent = stage
	local initId = (options and options.InitialTemplateId) or MadaraLayout.PickInitialTemplateId()
	if not MadaraLayout.Templates[initId] then initId = MadaraLayout.PickInitialTemplateId() end
	MadaraStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function MadaraStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and MadaraLayout.Templates[id] then id else MadaraLayout.DEFAULT_START_TEMPLATE_ID
end
function MadaraStage.GetActiveZoneDef(stage: Model): MadaraLayout.ZoneDef return MadaraLayout.Templates[MadaraStage.GetActiveTemplateId(stage)] end
function MadaraStage.IsActiveEventChamber(stage: Model): boolean return MadaraStage.GetActiveZoneDef(stage).Category == "Event" end
function MadaraStage.GetActiveEventLabel(stage: Model): string?
	local z = MadaraStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function MadaraStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = MadaraStage.GetActiveZoneDef(stage)
	return MadaraLayout.ToWorld(orig, 0, MadaraLayout.GROUND_Y + 3, z.EntryF)
end
function MadaraStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = MadaraStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = MadaraLayout.EXIT_PORTAL_LOCAL; exitPos = MadaraLayout.ToWorld(orig, p.X, MadaraLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (MadaraLayout.ToCFrame(orig, chosen.X, MadaraLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = MadaraLayout.ToWorld(orig, z.CenterX, MadaraLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function MadaraStage.GetZoneIdForRound(roundNum: number): string return MadaraStage.ROUND_ZONES[math.clamp(roundNum, 1, #MadaraStage.ROUND_ZONES)] end
function MadaraStage.GetZoneDef(zoneId: string): MadaraLayout.ZoneDef? return MadaraLayout.Templates[zoneId] or MadaraLayout.Templates[MadaraLayout.DEFAULT_START_TEMPLATE_ID] end
function MadaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN; local z = MadaraLayout.Templates[zoneId]
	return MadaraLayout.ToWorld(orig, 0, MadaraLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end
function MadaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN; local z = MadaraLayout.Templates[zoneId] or MadaraLayout.Templates[MadaraLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = MadaraLayout.EXIT_PORTAL_LOCAL; exitPos = MadaraLayout.ToWorld(orig, p.X, MadaraLayout.GROUND_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = MadaraLayout.ToWorld(orig, z.CenterX, MadaraLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function MadaraStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, MadaraStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
function MadaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN; local b = MadaraLayout.BOSS_SPAWN_LOCAL
	return MadaraLayout.ToWorld(orig, b.X, MadaraLayout.GROUND_Y + 1, b.F)
end
function MadaraStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = MadaraStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function MadaraStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) MadaraStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function MadaraStage.IsEventChamber(zoneId: string): boolean local z = MadaraLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function MadaraStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("FinalArcExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function MadaraStage.GetExitPortalTrigger(stage: Model): BasePart? local p = MadaraStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("FinalArcPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function MadaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(MadaraStage.GetExitPortal(stage), active, instant)
	end
end

MadaraStage.ResetBossEncounter = Encounter.Reset
MadaraStage.SetBossFightPhase = Encounter.Phase
MadaraStage.BindPortalToBoss = Encounter.Bind

return MadaraStage
