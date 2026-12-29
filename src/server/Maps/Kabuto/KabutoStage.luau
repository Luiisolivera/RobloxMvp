--!strict
-- Orquestador dinámico y NO LINEAL de la Cueva Ryuchi (Kabuto), 100% nativo.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local KabutoLayout = require(script.Parent:WaitForChild("KabutoLayout"))
local KabutoProps = require(script.Parent:WaitForChild("KabutoProps"))
local KabutoHazards = require(script.Parent:WaitForChild("KabutoHazards"))

local Palette = KabutoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?, ApplyLighting: boolean?, CreateSpawnLocation: boolean?, InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local KabutoStage = {}
KabutoStage.ROUND_ZONES = KabutoLayout.RoundZones
KabutoStage.TOTAL_ANTECHAMBERS = KabutoLayout.TOTAL_ANTECHAMBERS
KabutoStage.TOTAL_CHAMBERS = KabutoLayout.TOTAL_CHAMBERS

function KabutoStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"KabutoStage", { "KabutoColorCorrection", "KabutoBloom" }, "KabutoClouds",
		KabutoLayout.TerrainBounds, origin or KabutoLayout.DEFAULT_ORIGIN, KabutoLayout.ToWorld, KabutoHazards.StopAll
	)
end

function KabutoStage.ApplyLighting()
	pcall(function() (Lighting :: any).LightingStyle = Enum.LightingStyle.Soft end)
	Lighting.ClockTime = 20.4
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 1.65
	Lighting.Ambient = Color3.fromRGB(58, 86, 78)
	Lighting.OutdoorAmbient = Color3.fromRGB(76, 114, 102)
	Lighting.ExposureCompensation = 0.48
	Lighting.EnvironmentDiffuseScale = 0.50
	Lighting.EnvironmentSpecularScale = 0.30

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then atmosphere = Instance.new("Atmosphere"); atmosphere.Parent = Lighting end
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(72, 108, 96)
	atmosphere.Decay = Color3.fromRGB(48, 82, 72)
	atmosphere.Glare = 0.18
	atmosphere.Haze = 2.2

	local cc = Lighting:FindFirstChild("KabutoColorCorrection") :: ColorCorrectionEffect?
	if not cc then cc = Instance.new("ColorCorrectionEffect"); cc.Name = "KabutoColorCorrection"; cc.Parent = Lighting end
	cc.Saturation = 0.06; cc.Contrast = 0.035; cc.TintColor = Color3.fromRGB(224, 248, 238)

	local bloom = Lighting:FindFirstChild("KabutoBloom") :: BloomEffect?
	if not bloom then bloom = Instance.new("BloomEffect"); bloom.Name = "KabutoBloom"; bloom.Parent = Lighting end
	bloom.Intensity = 0.48; bloom.Size = 24; bloom.Threshold = 1.32

	local clouds = workspace.Terrain:FindFirstChild("KabutoClouds") :: Clouds?
	if not clouds then clouds = Instance.new("Clouds"); clouds.Name = "KabutoClouds" end
	clouds.Cover = 0.80; clouds.Density = 0.55; clouds.Color = Color3.fromRGB(116, 152, 140); clouds.Parent = workspace.Terrain
end

function KabutoStage.ApplyZoneLighting(templateIdOrPreset: string)
	local z = KabutoLayout.Templates[templateIdOrPreset]
	local key = if z then z.LightingPreset else templateIdOrPreset
	local profile = KabutoLayout.LightingPresets[key] or KabutoLayout.LightingPresets.RyuchiGlow
	if not profile then return end
	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient:Lerp(Color3.fromRGB(138, 152, 178), 0.56)
	Lighting.OutdoorAmbient = profile.OutdoorAmbient:Lerp(Color3.fromRGB(138, 152, 178), 0.56)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("KabutoClouds")
	if clouds and clouds:IsA("Clouds") then clouds.Cover = profile.CloudCover end
end

function KabutoStage.BuildTerrain(origin: Vector3?)
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CavernDark)
	terrain:SetMaterialColor(Enum.Material.Slate, Palette.SlateFloor)
	terrain:SetMaterialColor(Enum.Material.Basalt, Palette.CavernMid)

	local chunk = 360
	for fStart = -160, 380, chunk do
		Core.FillTerrainBlock(orig, -320, 320, -22, -1, fStart, math.min(380, fStart + chunk), Enum.Material.Slate, KabutoLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -320, -195, -1, 48, -120, 360, Enum.Material.Basalt, KabutoLayout.ToWorld)
	Core.FillTerrainBlock(orig, 195, 320, -1, 48, -120, 360, Enum.Material.Basalt, KabutoLayout.ToWorld)
	task.wait()
end

local function buildCavernBackdrop(orig: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "CavernBackdrop"
	local g = KabutoLayout.GROUND_Y
	for _, s in ipairs({ -1, 1 }) do
		KabutoProps.RyuchiAqueductMonolith(KabutoLayout.ToCFrame(orig, s * 145, g, 190, s * -65), 42, true).Parent = folder
		KabutoProps.JadeCrystalCluster(KabutoLayout.ToCFrame(orig, s * 115, g, 265, 0), 2.2, s).Parent = folder
	end
	KabutoProps.CavernStalactiteArch(KabutoLayout.ToCFrame(orig, 0, g, 275, 0), 164, 58).Parent = folder
	return folder
end

local function addRectFraming(orig: Vector3, z: KabutoLayout.ZoneDef, structuresFolder: Folder)
	local g = KabutoLayout.GROUND_Y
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
				KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, xPos, g, cursor + gap * 0.5, 90), gap, 9.0).Parent = structuresFolder
			end
			cursor = bay.F + bay.Width * 0.5 + 1.5
		end
		local tail = (z.MaxF - 1) - cursor
		if tail > 5 then
			KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, xPos, g, cursor + tail * 0.5, 90), tail, 9.0).Parent = structuresFolder
		end
	end
	KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, 0, g, z.MinF - 1, 0), z.MaxX - z.MinX - 2, 9.0).Parent = structuresFolder
	sideAlongF(z.MinX - 1.2, leftBays)
	sideAlongF(z.MaxX + 1.2, rightBays)
	local sortedF = table.clone(frontBays); table.sort(sortedF, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2
	for _, bay in ipairs(sortedF) do
		local gap = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
		if gap > 4 then KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, cursorX + gap * 0.5, g, z.MaxF + 1, 0), gap, 9.0).Parent = structuresFolder end
		cursorX = bay.X + bay.Width * 0.5 + 1.5
	end
	local tailX = (z.MaxX - 2) - cursorX
	if tailX > 4 then KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, cursorX + tailX * 0.5, g, z.MaxF + 1, 0), tailX, 9.0).Parent = structuresFolder end
end

local function addCircleFraming(orig: Vector3, z: KabutoLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 1.2
	local g = KabutoLayout.GROUND_Y
	local segs = if z.Category == "Boss" then 22 else 16
	local segLen = (2 * math.pi * r) / segs
	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		local isBossRear = z.Category == "Boss" and lf > z.CenterF and math.abs(lx) < 34
		local isBossEntry = z.Category == "Boss" and lf < z.CenterF and math.abs(lx) < 26
		if not isBossRear and not isBossEntry and not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			KabutoProps.CavernWallSegment(KabutoLayout.ToCFrame(orig, lx, g, lf, math.deg(ang)), math.max(5, segLen - 1.0), 10.0).Parent = structuresFolder
		end
	end
end

local function populateZoneGeometry(orig: Vector3, z: KabutoLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local g = KabutoLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		KabutoProps.CavernFloorSlab(KabutoLayout.ToCFrame(orig, 0, g, midF, 0), width + 2, length + 2).Parent = structuresFolder
		addRectFraming(orig, z, structuresFolder)
	else
		addCircleFraming(orig, z, structuresFolder)
	end

	-- Claraboya esmeralda Beam + motas flotantes ligeras (Rate <= 4)
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(propsFolder, KabutoLayout.ToWorld(orig, -18, g + 60, midF - 10), KabutoLayout.ToWorld(orig, -4, g + 0.6, midF + 10), 10, 24, Palette.SkylightTint, 0.84, 0.35)
		Core.CreateAmbientEmitter(KabutoLayout.ToCFrame(orig, 0, g + 7, midF, 0), Vector3.new(width * 0.72, 10, length * 0.72), Palette.JadeBright, Palette.SonicCyan, 4, 0.44, 0.6, 1.4, 3.4, 5.4, 0.35).Parent = propsFolder
		KabutoProps.CavernHangingVines(KabutoLayout.ToCFrame(orig, -width * 0.34, g + 26, midF - 10, 0), 14, 0.2).Parent = propsFolder
		KabutoProps.CavernHangingVines(KabutoLayout.ToCFrame(orig, width * 0.34, g + 28, midF + 12, 0), 15, 1.3).Parent = propsFolder
	end

	if createSpawnLocation then
		local sp = Instance.new("SpawnLocation")
		sp.Name = "KabutoSpawn"; sp.Anchored = true; sp.Neutral = true; sp.Size = Vector3.new(10, 1, 10)
		sp.CFrame = KabutoLayout.ToCFrame(orig, 0, g + 0.6, z.EntryF, 0)
		sp.Material = Enum.Material.Slate; sp.Color = Palette.SlateFloor; sp.CanQuery = false; sp.CastShadow = false; sp.Parent = structuresFolder
	end

	if preset == "Combat_VestibuloCueva" then
		for _, s in ipairs({ -1, 1 }) do
			KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, s * 32, g, midF, 0), 9, true).Parent = propsFolder
			KabutoProps.JadeCrystalCluster(KabutoLayout.ToCFrame(orig, s * 46, g, midF + 22, 0), 1.15, s).Parent = propsFolder
			KabutoProps.GlowingMushroomPatch(KabutoLayout.ToCFrame(orig, s * 44, g, midF - 18, 0), 1.2, s).Parent = propsFolder
		end
		KabutoProps.CavernStalactiteArch(KabutoLayout.ToCFrame(orig, 0, g, z.MinF + 16, 0), width - 8, 30).Parent = propsFolder
		KabutoProps.JadeSteppingStones(KabutoLayout.ToCFrame(orig, 0, g, z.MinF + 26, 0), 5).Parent = propsFolder
	elseif preset == "Combat_EstanquesEsmeralda" then
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, -32, g, midF - 14, 0), 10, true).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 32, g, midF + 14, 0), 10, true).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, -32, g, midF + 24, 0), 7, false).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 32, g, midF - 24, 0), 7, false).Parent = propsFolder
		KabutoProps.RyuchiStoneBridge(KabutoLayout.ToCFrame(orig, 0, g, midF, 0), 34, 10).Parent = propsFolder
		KabutoProps.GlowingMushroomPatch(KabutoLayout.ToCFrame(orig, -48, g, midF, 0), 1.25, 0.2).Parent = propsFolder
		KabutoProps.GlowingMushroomPatch(KabutoLayout.ToCFrame(orig, 48, g, midF, 0), 1.25, 1.3).Parent = propsFolder
	elseif preset == "Combat_ColumnataRyuchi" or preset == "Combat_AcueductoJade" then
		for _, s in ipairs({ -1, 1 }) do
			KabutoProps.RyuchiAqueductMonolith(KabutoLayout.ToCFrame(orig, s * 42, g, midF, s * -90), 22, preset == "Combat_AcueductoJade").Parent = propsFolder
			KabutoProps.JadeCrystalCluster(KabutoLayout.ToCFrame(orig, s * 34, g, midF - 28, 0), 1.0, s).Parent = propsFolder
		end
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 0, g, midF, 0), 9, true).Parent = propsFolder
	elseif preset == "Combat_AntesalaSabio" or preset == "Combat_CamaraCristales" then
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			KabutoProps.JadeCrystalCluster(KabutoLayout.ToCFrame(orig, math.cos(ang) * 40, g, midF + math.sin(ang) * 40, 0), 1.25, i * 0.8).Parent = propsFolder
		end
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 0, g, midF, 0), 11, true).Parent = propsFolder
	elseif preset == "Event_Mercader" then
		Core.BuildSupplyCluster(KabutoLayout.ToCFrame(orig, z.MaxX - 12, g, 54, -18), Palette.WoodMid, Palette.GoldTrim, Palette.WoodDark).Parent = propsFolder
		KabutoProps.StoneLantern(KabutoLayout.ToCFrame(orig, z.MinX + 10, g, 52, 0), true).Parent = propsFolder
		if z.EventSpot then KabutoProps.EventPlaceholderPad(KabutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder end
	elseif preset == "Event_RefugioAliado" then
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, -22, g, 42, 0), 6, true).Parent = propsFolder
		if z.EventSpot then KabutoProps.EventPlaceholderPad(KabutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder end
	elseif preset == "Event_SantuarioJade" then
		KabutoProps.JadeCrystalCluster(KabutoLayout.ToCFrame(orig, -22, g, 60, 0), 1.0, 0.2).Parent = propsFolder
		KabutoProps.StoneLantern(KabutoLayout.ToCFrame(orig, 22, g, 60, 0), true).Parent = propsFolder
		if z.EventSpot then KabutoProps.EventPlaceholderPad(KabutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder end
	elseif preset == "Event_ClaroReliquias" then
		Core.BuildSupplyCluster(KabutoLayout.ToCFrame(orig, z.MaxX - 13, g, 56, -16), Palette.WoodMid, Palette.GoldTrim, Palette.WoodDark).Parent = propsFolder
		KabutoProps.StoneLantern(KabutoLayout.ToCFrame(orig, z.MaxX - 10, g, 24, 0), true).Parent = propsFolder
		if z.EventSpot then KabutoProps.EventPlaceholderPad(KabutoLayout.ToCFrame(orig, z.EventSpot.X, g, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder end
	elseif preset == "Boss_KabutoSantuario" then
		local r = z.Radius or 124
		Core.MakePart(Vector3.new(0.52, r * 2.02, r * 2.02), KabutoLayout.ToCFrame(orig, 0, g, midF, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "KabutoBossFloor", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Slate, Color = Palette.SlateFloor,
			CanCollide = true, CanTouch = false, CanQuery = true, CastShadow = false,
		}).Parent = structuresFolder
		-- 2 charcos héroe con luz + 2 charcos secundarios sin PointLight
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, -56, g, midF - 26, 0), 14, true).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 56, g, midF - 26, 0), 14, true).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, -56, g, midF + 38, 0), 12, false).Parent = propsFolder
		KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, 56, g, midF + 38, 0), 12, false).Parent = propsFolder
		-- 2 monolitos de acueducto Ryuchi reemplazando estatuas de serpiente
		KabutoProps.RyuchiAqueductMonolith(KabutoLayout.ToCFrame(orig, -r - 6, g, midF + 14, 88), 32, true).Parent = propsFolder
		KabutoProps.RyuchiAqueductMonolith(KabutoLayout.ToCFrame(orig, r + 6, g, midF + 14, -88), 32, true).Parent = propsFolder
		KabutoProps.CavernStalactiteArch(KabutoLayout.ToCFrame(orig, 0, g, midF - r + 24, 0), 72, 42).Parent = propsFolder
		KabutoProps.RyuchiStoneBridge(KabutoLayout.ToCFrame(orig, 0, g, midF - r + 42, 0), 38, 12).Parent = propsFolder
		for i = 0, 3 do
			local ang = math.rad(45 + i * 90)
			KabutoProps.GlowingMushroomPatch(KabutoLayout.ToCFrame(orig, math.cos(ang) * 86, g, midF + math.sin(ang) * 86, 0), 1.35, i * 0.7).Parent = propsFolder
		end
		KabutoProps.SageScrollPedestal(KabutoLayout.ToCFrame(orig, -76, g, midF + 64, 130)).Parent = propsFolder
		KabutoProps.SageScrollPedestal(KabutoLayout.ToCFrame(orig, 76, g, midF + 64, -130)).Parent = propsFolder
		local p = KabutoLayout.EXIT_PORTAL_LOCAL
		KabutoProps.ObitoExitPortal(KabutoLayout.ToCFrame(orig, p.X, g + 0.25, p.F, 0), {
			Active = false, ArchHeight = 36, TargetLabel = "DIMENSIÓN KAMUI · OBITO", SubLabel = "SELLADO — Derrota a Kabuto",
		}).Parent = structuresFolder
	end
end

function KabutoStage.PickBranchOffers(roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { CandidateSlot }?, isBeforeBoss: boolean?, rng: Random?): { KabutoLayout.DoorOffer }
	return Core.PickBranchOffers(KabutoLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
end

local function buildChamberModel(orig: Vector3, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local z = KabutoLayout.Templates[templateId]
	assert(z ~= nil, "Plantilla desconocida en KabutoLayout: " .. tostring(templateId))
	local chamber = Instance.new("Model")
	chamber.Name = "ActiveChamber"
	chamber:SetAttribute("TemplateId", z.Id)
	chamber:SetAttribute("DisplayName", z.DisplayName)
	chamber:SetAttribute("Category", z.Category)
	chamber:SetAttribute("EventKind", z.EventKind or "")
	chamber:SetAttribute("ChamberNumber", roundNum)
	chamber:SetAttribute("BoundsCenter", KabutoLayout.ToWorld(orig, z.CenterX, KabutoLayout.GROUND_Y, z.CenterF))
	chamber:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	chamber.WorldPivot = KabutoLayout.ToCFrame(orig, z.CenterX, KabutoLayout.GROUND_Y, z.CenterF, 0)

	local sF = Instance.new("Folder"); sF.Name = "Structures"
	local pF = Instance.new("Folder"); pF.Name = "Props"
	local bF = Instance.new("Folder"); bF.Name = "Bounds"
	local mF = Instance.new("Folder"); mF.Name = "Markers"
	local dF = Instance.new("Folder"); dF.Name = "Doors"

	populateZoneGeometry(orig, z, sF, pF, createSpawnLocation)
	Core.BuildSafetyBounds(orig, KabutoLayout.GROUND_Y, z, bF, KabutoLayout.ToWorld, KabutoLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, KabutoLayout.GROUND_Y, z, mF, KabutoLayout.ToCFrame, "Kabuto", KabutoLayout.BOSS_SPAWN_LOCAL, 0)

	sF.Parent = chamber; pF.Parent = chamber; bF.Parent = chamber; mF.Parent = chamber; dF.Parent = chamber
	return chamber
end

function KabutoStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber"); if old then old:Destroy() end
	Core.SetStageDoorOffers(stage, {})
	Scenery.Build(stage, newChamber, KabutoLayout, "Kabuto", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	KabutoStage.ApplyZoneLighting(templateId)
	local def = KabutoLayout.Templates[templateId]
	if def then KabutoHazards.StartForChamber(stage, newChamber, def) end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, KabutoStage.GetExitPortal(stage), "Kabuto")
	end
	return newChamber
end

function KabutoStage.SetupBranchDoors(stage: Model, doorOffers: { KabutoLayout.DoorOffer }, locked: boolean, instant: boolean?)
	local chamber = stage:FindFirstChild("ActiveChamber"); if not chamber then return end
	local templateId = chamber:GetAttribute("TemplateId") :: string?
	local z = if templateId then KabutoLayout.Templates[templateId] else nil
	if not z or #z.DoorBays == 0 then return end
	local orig = stage:GetPivot().Position
	local g = KabutoLayout.GROUND_Y
	local doorsFolder = chamber:FindFirstChild("Doors") :: Folder?
	if not doorsFolder then doorsFolder = Instance.new("Folder"); doorsFolder.Name = "Doors"; doorsFolder.Parent = chamber end
	doorsFolder:ClearAllChildren()
	local boundsFolder = chamber:FindFirstChild("Bounds") :: Folder?
	if boundsFolder then
		for _, c in ipairs(boundsFolder:GetChildren()) do
			if string.sub(c.Name, 1, 14) == "ZoneGate_Exit_" then c:Destroy() end
		end
	end
	local offerByBay: { [number]: KabutoLayout.DoorOffer } = {}
	for _, o in ipairs(doorOffers) do offerByBay[o.DoorIndex] = o end
	Core.SetStageDoorOffers(stage, doorOffers); chamber:SetAttribute("DoorCount", #doorOffers)
	for _, bay in ipairs(z.DoorBays) do
		local bayCf = KabutoLayout.ToCFrame(orig, bay.X, g + (bay.ElevatedY or 0), bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			local gateStyle: KabutoLayout.GateStyle = if offer.TargetCategory == "Boss" then "BossKabuto" elseif offer.TargetCategory == "Event" then "Event" else "Combat"
			KabutoProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index, OpeningWidth = bay.Width, Style = gateStyle, UpgradeSlot = offer.Slot,
				Title = offer.Title, SubTitle = offer.SubTitle, DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor, Locked = locked,
			}).Parent = doorsFolder
			local pathSpan = KabutoProps.ConnectingCavernPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index); pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Kabuto")
			if boundsFolder then
				local blk = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index), Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				blk:SetAttribute("DoorIndex", bay.Index); blk.Parent = boundsFolder
			end
		else
			KabutoProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end
	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function KabutoStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?) Core.SetBranchDoorsLocked(stage, locked, instant) end
function KabutoStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle } return Core.GetDoorTriggers(stage) end

function KabutoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or KabutoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	KabutoStage.Clear(orig)
	if shouldApplyLighting then KabutoStage.ApplyLighting() end
	KabutoStage.BuildTerrain(orig)
	local stage = Instance.new("Model"); stage.Name = "KabutoStage"; stage.WorldPivot = CFrame.new(orig); stage.Parent = workspace
	buildCavernBackdrop(orig).Parent = stage
	local initId = (options and options.InitialTemplateId) or KabutoLayout.PickInitialTemplateId()
	if not KabutoLayout.Templates[initId] then initId = KabutoLayout.PickInitialTemplateId() end
	KabutoStage.LoadChamber(stage, initId, 1, createSpawnLocation)
	return stage
end

function KabutoStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	return if typeof(id) == "string" and KabutoLayout.Templates[id] then id else KabutoLayout.DEFAULT_START_TEMPLATE_ID
end
function KabutoStage.GetActiveZoneDef(stage: Model): KabutoLayout.ZoneDef return KabutoLayout.Templates[KabutoStage.GetActiveTemplateId(stage)] end
function KabutoStage.IsActiveEventChamber(stage: Model): boolean return KabutoStage.GetActiveZoneDef(stage).Category == "Event" end
function KabutoStage.GetActiveEventLabel(stage: Model): string?
	local z = KabutoStage.GetActiveZoneDef(stage); return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
end
function KabutoStage.GetActiveEntryPosition(stage: Model): Vector3
	local orig = stage:GetPivot().Position; local z = KabutoStage.GetActiveZoneDef(stage)
	return KabutoLayout.ToWorld(orig, 0, KabutoLayout.GROUND_Y + 3, z.EntryF)
end
function KabutoStage.GetActiveZoneBounds(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = stage:GetPivot().Position; local z = KabutoStage.GetActiveZoneDef(stage); local exitPos: Vector3? = nil
	if includeExit then
		if z.Category == "Boss" then
			local p = KabutoLayout.EXIT_PORTAL_LOCAL; exitPos = KabutoLayout.ToWorld(orig, p.X, KabutoLayout.GROUND_Y + 5, p.F)
		elseif #z.DoorBays > 0 then
			local offers = Core.GetStageDoorOffers(stage); local bay: Core.DoorBayDef? = nil
			if #offers > 0 then for _, b in ipairs(z.DoorBays) do if b.Index == offers[1].DoorIndex then bay = b; break end end end
			local chosen = bay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (KabutoLayout.ToCFrame(orig, chosen.X, KabutoLayout.GROUND_Y + 4, chosen.F, chosen.YawDeg) * CFrame.new(0, 0, 2)).Position
		end
	end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = KabutoLayout.ToWorld(orig, z.CenterX, KabutoLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function KabutoStage.GetZoneIdForRound(roundNum: number): string return KabutoStage.ROUND_ZONES[math.clamp(roundNum, 1, #KabutoStage.ROUND_ZONES)] end
function KabutoStage.GetZoneDef(zoneId: string): KabutoLayout.ZoneDef? return KabutoLayout.Templates[zoneId] or KabutoLayout.Templates[KabutoLayout.DEFAULT_START_TEMPLATE_ID] end
function KabutoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN; local z = KabutoLayout.Templates[zoneId]
	return KabutoLayout.ToWorld(orig, 0, KabutoLayout.GROUND_Y + 3, if z then z.EntryF else 16)
end
function KabutoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN; local z = KabutoLayout.Templates[zoneId] or KabutoLayout.Templates[KabutoLayout.DEFAULT_START_TEMPLATE_ID]
	local exitPos: Vector3? = nil
	if includeExit and z.Category == "Boss" then local p = KabutoLayout.EXIT_PORTAL_LOCAL; exitPos = KabutoLayout.ToWorld(orig, p.X, KabutoLayout.GROUND_Y + 5, p.F) end
	return { Id = z.Id, Name = z.DisplayName, Shape = z.Shape, Center = KabutoLayout.ToWorld(orig, z.CenterX, KabutoLayout.GROUND_Y + 3, z.CenterF), Radius = z.Radius, HalfSizeX = (z.MaxX - z.MinX) * 0.5, HalfSizeZ = (z.MaxF - z.MinF) * 0.5, ExitPos = exitPos }
end
function KabutoStage.GetZoneEnemySpawns(stage: Model, _zoneId: string): { Vector3 }
	local spawns: { Vector3 } = {}; local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	if markers then for _, c in ipairs(markers:GetChildren()) do if c:IsA("BasePart") and string.sub(c.Name, 1, 11) == "EnemySpawn_" then table.insert(spawns, c.Position + Vector3.new(0, 1, 0)) end end end
	if #spawns == 0 then table.insert(spawns, KabutoStage.GetActiveZoneBounds(stage, false).Center) end
	return spawns
end
function KabutoStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local chamber = stage:FindFirstChild("ActiveChamber"); local markers = if chamber then chamber:FindFirstChild("Markers") else nil
	local bm = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bm and bm:IsA("BasePart") then return bm.Position + Vector3.new(0, 1, 0) end
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN; local b = KabutoLayout.BOSS_SPAWN_LOCAL
	return KabutoLayout.ToWorld(orig, b.X, KabutoLayout.GROUND_Y + 1, b.F)
end
function KabutoStage.GetZoneExitTrigger(stage: Model, _zoneId: string): BasePart? local h = KabutoStage.GetDoorTriggers(stage); return if #h > 0 then h[1].Trigger else nil end
function KabutoStage.SetZoneGatesLocked(stage: Model, _zoneId: string, _lockEntry: boolean, lockExit: boolean, instant: boolean?) KabutoStage.SetBranchDoorsLocked(stage, lockExit, instant) end
function KabutoStage.IsEventChamber(zoneId: string): boolean local z = KabutoLayout.Templates[zoneId]; return z ~= nil and z.Category == "Event" end
function KabutoStage.GetExitPortal(stage: Model): Model?
	local ch = stage:FindFirstChild("ActiveChamber"); local st = if ch then ch:FindFirstChild("Structures") else nil
	local p = if st then st:FindFirstChild("ObitoExitPortal") else nil
	return if p and p:IsA("Model") then p else nil
end
function KabutoStage.GetExitPortalTrigger(stage: Model): BasePart? local p = KabutoStage.GetExitPortal(stage); local t = if p then p:FindFirstChild("ObitoPortalTrigger") else nil; return if t and t:IsA("BasePart") then t else nil end
function KabutoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(KabutoStage.GetExitPortal(stage), active, instant)
	end
end

KabutoStage.ResetBossEncounter = Encounter.Reset
KabutoStage.SetBossFightPhase = Encounter.Phase
KabutoStage.BindPortalToBoss = Encounter.Bind

return KabutoStage
