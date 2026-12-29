--!strict
-- Orquestador dinámico y NO LINEAL de la Dimensión Kamui (Obito), 100% nativo y SIN Terrain (DECK_Y = 24).
-- Fiel a las referencias: mar compacto de prismas de concreto frío azul-grisáceo bajo un vacío negro absoluto.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local ObitoLayout = require(script.Parent:WaitForChild("ObitoLayout"))
local ObitoProps = require(script.Parent:WaitForChild("ObitoProps"))
local ObitoHazards = require(script.Parent:WaitForChild("ObitoHazards"))

local Palette = ObitoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local ObitoStage = {}
ObitoStage.ROUND_ZONES = ObitoLayout.RoundZones
ObitoStage.TOTAL_ANTECHAMBERS = ObitoLayout.TOTAL_ANTECHAMBERS
ObitoStage.TOTAL_CHAMBERS = ObitoLayout.TOTAL_CHAMBERS

function ObitoStage.Clear(origin: Vector3?)
	-- Restaurar visibilidad del cielo estándar al salir de Kamui
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.CelestialBodiesShown = true
	end
	Core.ClearStageBase(
		"ObitoStage", { "ObitoColorCorrection", "ObitoBloom" }, "ObitoClouds",
		nil, origin or ObitoLayout.DEFAULT_ORIGIN, ObitoLayout.ToWorld, ObitoHazards.StopAll
	)
end

function ObitoStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 0
	Lighting.GeographicLatitude = 0
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(76, 90, 106)
	Lighting.OutdoorAmbient = Color3.fromRGB(138, 158, 176)
	Lighting.ExposureCompensation = 0.21
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.18

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.CelestialBodiesShown = false
	end

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.10
	atmosphere.Color = Color3.fromRGB(8, 12, 18)
	atmosphere.Decay = Color3.fromRGB(2, 3, 5)
	atmosphere.Glare = 0
	atmosphere.Haze = 2.8

	local cc = Lighting:FindFirstChild("ObitoColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "ObitoColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = -0.32; cc.Contrast = 0.035; cc.TintColor = Color3.fromRGB(220, 234, 246)

	local bloom = Lighting:FindFirstChild("ObitoBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "ObitoBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.24; bloom.Size = 18; bloom.Threshold = 1.48

	local clouds = workspace.Terrain:FindFirstChild("ObitoClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "ObitoClouds" end
	clouds.Cover = 0; clouds.Density = 0; clouds.Color = Color3.fromRGB(8, 10, 14); clouds.Parent = workspace.Terrain
end

function ObitoStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = ObitoLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = ObitoLayout.LightingPresets[key] or ObitoLayout.LightingPresets.KamuiVoid
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient:Lerp(Color3.fromRGB(118, 128, 150), 0.18)
	Lighting.OutdoorAmbient = profile.OutdoorAmbient:Lerp(Color3.fromRGB(118, 128, 150), 0.18)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("ObitoClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

-- Obito es una dimensión de prismas sobre el vacío: NO construye Terrain
function ObitoStage.BuildTerrain(_origin: Vector3?)
end

local function addRectFraming(orig: Vector3, z: ObitoLayout.ZoneDef, structuresFolder: Folder)
	local g = ObitoLayout.DECK_Y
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
				ObitoProps.VoidRailing(ObitoLayout.ToCFrame(orig, xPos, g, cursor + gap * 0.5, 0), gap).Parent = structuresFolder
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			ObitoProps.VoidRailing(ObitoLayout.ToCFrame(orig, xPos, g, cursor + tail * 0.5, 0), tail).Parent = structuresFolder
		end
	end
	ObitoProps.VoidRailing(ObitoLayout.ToCFrame(orig, 0, g, z.MinF - 1, 90), z.MaxX - z.MinX - 2).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, leftBays)
	sideAlongF(z.MaxX + 1.2, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then ObitoProps.VoidRailing(ObitoLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 90), gap).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then ObitoProps.VoidRailing(ObitoLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 90), tailX).Parent = structuresFolder end
end

local function populateZoneGeometry(orig: Vector3, z: ObitoLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = ObitoLayout.DECK_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	-- Plataforma monumental de concreto frío + mar compacto de prismas Kamui alrededor
	ObitoProps.KamuiArenaDeck(ObitoLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2, ObitoLayout.SEED + #z.Id * 19).Parent = structuresFolder
	addRectFraming(orig, z, structuresFolder)
	ObitoProps.KamuiPillarSea(orig, z, ObitoLayout.ToCFrame, ObitoLayout.SEED + #z.Id * 37).Parent = propsFolder

	-- Bruma fría pálida elevándose suavemente del abismo (Rate = 4, sin neón morado)
	if z.Category ~= "Event" then
		Core.CreateAmbientEmitter(
			ObitoLayout.ToCFrame(orig, 0, g + 4, midF, 0),
			Vector3.new(width * 0.92, 10, length * 0.92),
			Palette.KamuiMist, Palette.ConcreteTopLight, 4, 0.52, 0.4, 1.1, 3.8, 6.2, 0.12
		).Parent = propsFolder
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "ObitoSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = ObitoLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Concrete; sp.Color = Palette.ConcreteTopLight; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_LosaVacio" or preset == "Combat_BordeKamui" then
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, 0, g, z.MaxF + 26, 0), 0.72).Parent = propsFolder
		ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, -width * 0.34, g, midF + 22, 18), 101).Parent = propsFolder
		ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, width * 0.34, g, midF - 20, -40), 102).Parent = propsFolder
	elseif preset == "Combat_CampoMonolitos" or preset == "Combat_EspiralVacio" then
		for _, s in ipairs({ -1, 1 }) do
			ObitoProps.KamuiPrismBlock(ObitoLayout.ToCFrame(orig, s * (width * 0.34), g, midF, 0), 12, 12, 8.5, 16, 2).Parent = propsFolder
			ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, s * (width * 0.28), g, midF + s * 28, s * 28), 200 + s).Parent = propsFolder
		end
	elseif preset == "Combat_CubosOrbita" or preset == "Combat_PasarelaFracturada" then
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, -width * 0.72, g, midF + 14, 90), 0.56).Parent = propsFolder
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, width * 0.72, g, midF - 14, -90), 0.56).Parent = propsFolder
		ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, 0, g, z.MaxF - 22, 0), 305).Parent = propsFolder
	elseif preset == "Event_Mercader" or preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(ObitoLayout.ToCFrame(orig, z.MaxX - 12, g, 48, -18), Palette.PillarSideMid, Palette.ConcreteTopMid, Palette.PillarSideDark).Parent = propsFolder
		ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, -26, g, 34, 24), 401).Parent = propsFolder
		if z.EventSpot then
			ObitoProps.EventPlaceholderPad(ObitoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), z.EventKind or "CustomEvent", "CÁMARA VACÍA · EVENTO", z.EventDescription or "Espacio reservado").Parent = structuresFolder
		end
	elseif preset == "Event_RefugioAliado" or preset == "Event_SantuarioKamui" then
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, 0, g, z.MaxF + 22, 0), 0.55).Parent = propsFolder
		ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, 24, g, 36, -32), 402).Parent = propsFolder
		if z.EventSpot then
			ObitoProps.EventPlaceholderPad(ObitoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), z.EventKind or "Shrine", "CÁMARA VACÍA · EVENTO", z.EventDescription or "Espacio reservado").Parent = structuresFolder
		end
	elseif preset == "Boss_ObitoNucleo" then
		-- Miradores escalonados icónicos detrás y a los lados de la gran losa cuadrada del jefe
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, -54, g, z.MaxF + 30, 0), 1.0).Parent = propsFolder
		ObitoProps.KamuiSteppedOverlook(ObitoLayout.ToCFrame(orig, 54, g, z.MaxF + 30, 0), 1.0).Parent = propsFolder
		for i, pt in ipairs({ { -78, 72 }, { 78, 72 }, { -84, 186 }, { 84, 186 } }) do
			ObitoProps.KamuiDebrisCluster(ObitoLayout.ToCFrame(orig, pt[1], g, pt[2], i * 47), 500 + i).Parent = propsFolder
		end
		local p = ObitoLayout.EXIT_PORTAL_LOCAL
		ObitoProps.MadaraExitPortal(ObitoLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 36, TargetLabel = "CAMPO DE GUERRA · MADARA", SubLabel = "SELLADO — Derrota a Obito",
		}).Parent = structuresFolder
	end
end

function ObitoStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { ObitoLayout.DoorOffer }
	return Core.PickBranchOffers(ObitoLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = ObitoLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en ObitoLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", ObitoLayout.ToWorld(orig, z.CenterX, ObitoLayout.DECK_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = ObitoLayout.ToCFrame(orig, z.CenterX, ObitoLayout.DECK_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, ObitoLayout.DECK_Y, z, bF, ObitoLayout.ToWorld, ObitoLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, ObitoLayout.DECK_Y, z, mF, ObitoLayout.ToCFrame, "Obito", ObitoLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function ObitoStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, ObitoLayout, "Obito", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	ObitoStage.ApplyZoneLighting(templateId)
	local def = ObitoLayout.Templates[templateId]
	if def then ObitoHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, ObitoStage.GetExitPortal(stage), "Obito")
	end
	return newChamber
end

function ObitoStage.SetupBranchDoors(stage: Model, doorOffers: { ObitoLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then ObitoLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = ObitoLayout.DECK_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: ObitoLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = ObitoLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: ObitoLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossObito" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			ObitoProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = ObitoProps.KamuiBridgePath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Obito")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			ObitoProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function ObitoStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function ObitoStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function ObitoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or ObitoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	ObitoStage.Clear(orig)
	if shouldApplyLighting then ObitoStage.ApplyLighting() end
	local stage = Instance.new("Model"); stage.Name = "ObitoStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	ObitoProps.KamuiVoidBackdrop(orig, ObitoLayout.ToCFrame).Parent = stage
	local initId = (options and options.InitialTemplateId) or ObitoLayout.PickInitialTemplateId()
	if not ObitoLayout.Templates[initId] then initId = ObitoLayout.PickInitialTemplateId() end
	ObitoStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function ObitoStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and ObitoLayout.Templates[id] then id else ObitoLayout.DEFAULT_START_TEMPLATE_ID
end
function ObitoStage.GetActiveZoneDef(stage: Model): ObitoLayout.ZoneDef return ObitoLayout.Templates[ObitoStage.GetActiveTemplateId(stage)] end
function ObitoStage.IsActiveEventChamber(stage: Model): boolean return ObitoStage.GetActiveZoneDef(stage).Category == "Event" end
function ObitoStage.GetActiveEventLabel(stage: Model): string?
	local z = ObitoStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function ObitoStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = ObitoStage.GetActiveZoneDef(stage)
	return ObitoLayout.ToWorld(orig, 0, ObitoLayout.DECK_Y + 3, z.EntryF)
end
function ObitoStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = ObitoStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = ObitoLayout.EXIT_PORTAL_LOCAL; exitPos = ObitoLayout.ToWorld(orig, p.X, ObitoLayout.DECK_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (ObitoLayout.ToCFrame(orig, chosen.X, ObitoLayout.DECK_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = ObitoLayout.ToWorld(orig, z.CenterX, ObitoLayout.DECK_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function ObitoStage.GetZoneIdForRound(roundNum: number): string return ObitoStage.ROUND_ZONES[math.clamp(roundNum, 1, #ObitoStage.ROUND_ZONES)] end
function ObitoStage.GetZoneDef(zoneId: string): ObitoLayout.ZoneDef? return ObitoLayout.Templates[zoneId] or ObitoLayout.Templates[ObitoLayout.DEFAULT_START_TEMPLATE_ID] end
function ObitoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN; local z = ObitoLayout.Templates[zoneId]
	return ObitoLayout.ToWorld(orig, 0, ObitoLayout.DECK_Y + 3, if z then z.EntryF else 16)
end
function ObitoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN; local z = ObitoLayout.Templates[zoneId] or ObitoLayout.Templates[ObitoLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = ObitoLayout.EXIT_PORTAL_LOCAL; exitPos = ObitoLayout.ToWorld(orig, p.X, ObitoLayout.DECK_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = ObitoLayout.ToWorld(orig, z.CenterX, ObitoLayout.DECK_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function ObitoStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, ObitoStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
function ObitoStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN; local b = ObitoLayout.BOSS_SPAWN_LOCAL
	return ObitoLayout.ToWorld(orig, b.X, ObitoLayout.DECK_Y + 1, b.F)
end
function ObitoStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = ObitoStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function ObitoStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) ObitoStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function ObitoStage.IsEventChamber(zoneId: string): boolean local z = ObitoLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function ObitoStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("MadaraExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function ObitoStage.GetExitPortalTrigger(stage: Model): BasePart? local p = ObitoStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("MadaraPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function ObitoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(ObitoStage.GetExitPortal(stage), active, instant)
	end
end

ObitoStage.ResetBossEncounter = Encounter.Reset
ObitoStage.SetBossFightPhase = Encounter.Phase
ObitoStage.BindPortalToBoss = Encounter.Bind

return ObitoStage
