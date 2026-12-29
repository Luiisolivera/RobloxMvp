--!strict
-- Orquestador dinámico y NO LINEAL del escenario de Kimimaro (100% nativo, sin Hunyuan).
-- Integra:
--   * SafetyFloor sólido en todas las cámaras.
--   * Rayos de sol dorados con Beam + motas flotantes ligeras (Rate = 4) + vegetación con AmbientSway.
--   * 3 trampas únicas de hueso (KimimaroHazards).

local Lighting = game:GetService("Lighting")

local Encounter = require(script.Parent.Parent.Shared.ArcEncounter)
local Scenery = require(script.Parent.Parent.Shared.ArcScenery)
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local Types = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Types"))
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local KimimaroProps = require(script.Parent:WaitForChild("KimimaroProps"))
local KimimaroHazards = require(script.Parent:WaitForChild("KimimaroHazards"))

local Palette = KimimaroLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	InitialTemplateId: string?,
}
export type CandidateSlot = Core.CandidateSlot
export type DoorTriggerHandle = Core.DoorTriggerHandle

local KimimaroStage = {}
KimimaroStage.ROUND_ZONES = KimimaroLayout.RoundZones
KimimaroStage.TOTAL_ANTECHAMBERS = KimimaroLayout.TOTAL_ANTECHAMBERS
KimimaroStage.TOTAL_CHAMBERS = KimimaroLayout.TOTAL_CHAMBERS

function KimimaroStage.Clear(origin: Vector3?)
	Core.ClearStageBase(
		"KimimaroStage",
		{ "KimimaroColorCorrection", "KimimaroBloom", "KimimaroSunRays" },
		"KimimaroClouds",
		KimimaroLayout.TerrainBounds,
		origin or KimimaroLayout.DEFAULT_ORIGIN,
		KimimaroLayout.ToWorld,
		KimimaroHazards.StopAll
	)
end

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
		atmosphere.Color = profile.FogColor
		atmosphere.Haze = profile.AtmosphereHaze
	end
	local clouds = workspace.Terrain:FindFirstChild("KimimaroClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

function KimimaroStage.BuildTerrain(origin: Vector3?)
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.MeadowGreen)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.DirtPath)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CliffEarth)

	local chunk = 360
	for fStart = -160, 360, chunk do
		local fEnd = math.min(360, fStart + chunk)
		Core.FillTerrainBlock(orig, -320, 320, -20, 0, fStart, fEnd, Enum.Material.Grass, KimimaroLayout.ToWorld)
		task.wait()
	end
	Core.FillTerrainBlock(orig, -320, -185, 0, 22, -120, 320, Enum.Material.Rock, KimimaroLayout.ToWorld)
	Core.FillTerrainBlock(orig, -320, -188, 20, 26, -120, 320, Enum.Material.Grass, KimimaroLayout.ToWorld)
	Core.FillTerrainBlock(orig, 185, 320, 0, 22, -120, 320, Enum.Material.Rock, KimimaroLayout.ToWorld)
	Core.FillTerrainBlock(orig, 188, 320, 20, 26, -120, 320, Enum.Material.Grass, KimimaroLayout.ToWorld)
	Core.FillTerrainBlock(orig, -220, 220, 0, 20, 250, 350, Enum.Material.Rock, KimimaroLayout.ToWorld)
	Core.FillTerrainBlock(orig, -220, 220, 18, 24, 250, 350, Enum.Material.Grass, KimimaroLayout.ToWorld)
	task.wait()
end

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

	for i, tPt in ipairs({
		{ -165, 10, 1.5 }, { -168, 120, 1.6 }, { -142, 220, 1.55 },
		{ 165, 14, 1.55 }, { 168, 128, 1.6 }, { 142, 218, 1.5 },
		{ -96, 232, 1.45 }, { 96, 232, 1.45 },
	}) do
		local tree = if i % 3 == 0
			then KimimaroProps.PineTree(KimimaroLayout.ToCFrame(orig, tPt[1], groundY, tPt[2], rng:NextNumber(0, 360)), tPt[3], rng, false)
			else KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, tPt[1], groundY, tPt[2], rng:NextNumber(0, 360)), tPt[3], rng, false)
		tree.Parent = folder
	end

	return folder
end

local function addRectPerimeterFraming(
	orig: Vector3,
	z: KimimaroLayout.ZoneDef,
	structuresFolder: Folder,
	addBerms: boolean,
	addVines: boolean,
	damagedFences: boolean
)
	local groundY = KimimaroLayout.GROUND_Y
	local leftBays: { Core.DoorBayDef } = {}
	local frontBays: { Core.DoorBayDef } = {}
	local rightBays: { Core.DoorBayDef } = {}
	for _, bay in ipairs(z.DoorBays) do
		local side = Core.GetBaySide(bay)
		if side == "Left" then
			table.insert(leftBays, bay)
		elseif side == "Right" then
			table.insert(rightBays, bay)
		else
			table.insert(frontBays, bay)
		end
	end

	local function buildSideAlongF(xFence: number, xBerm: number, yawBerm: number, bays: { Core.DoorBayDef })
		local sorted = table.clone(bays)
		table.sort(sorted, function(a, b) return a.F < b.F end)
		local cursorF = z.MinF + 1
		for _, bay in ipairs(sorted) do
			local gapLen = (bay.F - bay.Width * 0.5 - 1.5) - cursorF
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

	local width = z.MaxX - z.MinX
	KimimaroProps.BoneFenceRailing(KimimaroLayout.ToCFrame(orig, 0, groundY, z.MinF - 0.8, 90), math.max(4, width - 4.4), false, true).Parent = structuresFolder
	buildSideAlongF(z.MinX - 0.8, z.MinX - 8.2, 0, leftBays)
	buildSideAlongF(z.MaxX + 0.8, z.MaxX + 8.2, 180, rightBays)

	local sortedFront = table.clone(frontBays)
	table.sort(sortedFront, function(a, b) return a.X < b.X end)
	local cursorX = z.MinX + 2.2
	for _, bay in ipairs(sortedFront) do
		local gapW = (bay.X - bay.Width * 0.5 - 1.5) - cursorX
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

local function addCirclePerimeterFraming(orig: Vector3, z: KimimaroLayout.ZoneDef, structuresFolder: Folder)
	local r = (z.Radius or 64) + 0.8
	local groundY = KimimaroLayout.GROUND_Y
	local segs = 16
	local segLen = (2 * math.pi * r) / segs

	for i = 1, segs do
		local ang = ((i - 0.5) / segs) * math.pi * 2
		local lx = math.sin(ang) * r
		local lf = z.CenterF - math.cos(ang) * r
		if not Core.IsNearDoorBay(z.DoorBays, lx, lf) then
			KimimaroProps.BoneFenceRailing(
				KimimaroLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang) + 90),
				math.max(4, segLen - 2.4),
				false,
				true
			).Parent = structuresFolder
		end
		local cornerAng = (i / segs) * math.pi * 2
		local cx = math.sin(cornerAng) * r
		local cf = z.CenterF - math.cos(cornerAng) * r
		if not Core.IsNearDoorBay(z.DoorBays, cx, cf) then
			Core.MakePart(Vector3.new(2.6, 4.7, 2.6), KimimaroLayout.ToCFrame(orig, cx, groundY + 2.35, cf, math.deg(cornerAng)), {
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

	if z.Shape == "Rect" then
		KimimaroProps.DirtTrailStrip(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), 14, length - 6).Parent = propsFolder
		local avoidZ: number? = if z.EventSpot then -(z.EventSpot.F - midF) else nil
		KimimaroProps.SteppingStones(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), length - 14, 6, rng, avoidZ, 11).Parent = propsFolder
		local isCombat = (z.Category == "Combat")
		local useBerms = isCombat and preset ~= "Combat_ArboledaBambu"
		addRectPerimeterFraming(orig, z, structuresFolder, useBerms, preset == "Combat_ClaroFlores" or preset == "Combat_BarrancoQuebrado", preset == "Combat_BarrancoQuebrado")

		for _, side in ipairs({ -1, 1 }) do
			for idx, tf in ipairs({ z.MinF + 14, z.MaxF - 14 }) do
				local treeCf = KimimaroLayout.ToCFrame(orig, side * (width * 0.5 + 16), groundY + (if useBerms then 8 else 0), tf, rng:NextNumber(0, 360))
				local tree = if idx == 2 and side == 1
					then KimimaroProps.PineTree(treeCf, rng:NextNumber(1.15, 1.35), rng, false)
					else KimimaroProps.ForestTree(treeCf, rng:NextNumber(1.15, 1.38), rng, false)
				tree.Parent = propsFolder
			end
		end
	else
		addCirclePerimeterFraming(orig, z, structuresFolder)
	end

	-- Vida ambiental ligera: rayos de sol dorados con Beam + 1 emisor de motas (Rate = 4)
	if z.Category ~= "Event" then
		Core.CreateLightShaftBeam(
			propsFolder,
			KimimaroLayout.ToWorld(orig, -26, groundY + 52, midF - 12),
			KimimaroLayout.ToWorld(orig, -12, groundY + 0.6, midF + 10),
			10, 22, Palette.SunbeamColor, 0.84, 0
		)
		Core.CreateLightShaftBeam(
			propsFolder,
			KimimaroLayout.ToWorld(orig, 18, groundY + 54, midF + 8),
			KimimaroLayout.ToWorld(orig, 28, groundY + 0.6, midF + 24),
			8, 18, Palette.SunbeamColor, 0.86, 1.8
		)
		Core.CreateAmbientEmitter(
			KimimaroLayout.ToCFrame(orig, 0, groundY + 10, midF, 0),
			Vector3.new(width * 0.72, 12, length * 0.72),
			Palette.SunbeamColor,
			Palette.FlowerWhite,
			4, 0.42, 0.5, 1.6, 4.0, 6.5, 0.65
		).Parent = propsFolder
	end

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

	if preset == "Combat_ClaroFlores" then
		for _, pt in ipairs({ { -44, 24, 1.12 }, { 44, 24, 1.08 }, { -44, 80, 1.18 }, { 44, 80, 1.15 } }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, pt[1], groundY, pt[2], rng:NextNumber(-20, 20)), pt[3], rng).Parent = propsFolder
		end
		-- Flores siempre fuera de |X| <= 14 para no atravesar DirtTrailStrip
		for _, fp in ipairs({ { -24, 26 }, { 24, 30 }, { -26, 74 }, { 26, 78 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 6.2, 6, rng).Parent = propsFolder
		end
		for _, gp in ipairs({ { -36, 40 }, { 36, 42 }, { -34, 68 }, { 34, 66 }, { -20, 90 }, { 20, 90 } }) do
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gp[1], groundY, gp[2], rng:NextNumber(0, 360)), 1.15, rng).Parent = propsFolder
		end
		KimimaroProps.FallenMossLog(KimimaroLayout.ToCFrame(orig, -34, groundY, 72, 26), 13, rng).Parent = propsFolder
		KimimaroProps.BambooCluster(KimimaroLayout.ToCFrame(orig, 38, groundY, 36, -16), 16, rng).Parent = propsFolder
		KimimaroProps.FernFrondCluster(KimimaroLayout.ToCFrame(orig, -30, groundY, 34, 20), 1.25, rng).Parent = propsFolder
		KimimaroProps.FernFrondCluster(KimimaroLayout.ToCFrame(orig, 32, groundY, 82, -30), 1.3, rng).Parent = propsFolder
		KimimaroProps.ShinobiSignpost(KimimaroLayout.ToCFrame(orig, -18, groundY, 20, 14)).Parent = propsFolder
		KimimaroProps.FireflyCluster(KimimaroLayout.ToCFrame(orig, 26, groundY, 54, 0), 4, 101).Parent = propsFolder

	elseif preset == "Combat_AvenidaCostillas" then
		for _, pf in ipairs({ 30, 69, 108 }) do
			KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, pf, 0), z.MaxX - 1.0, 34).Parent = structuresFolder
		end
		for _, fp in ipairs({ { -22, 42 }, { 22, 96 }, { -22, 118 }, { 22, 36 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 5.2, 5, rng).Parent = propsFolder
		end
		for _, bp in ipairs({ { -28, 48 }, { 28, 86 } }) do
			KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], 0), 3, rng).Parent = propsFolder
		end
		for _, lf in ipairs({ 32, 106 }) do
			KimimaroProps.StoneLanternToro(KimimaroLayout.ToCFrame(orig, z.MinX + 6, groundY, lf, 0), false).Parent = propsFolder
			KimimaroProps.StoneLanternToro(KimimaroLayout.ToCFrame(orig, z.MaxX - 6, groundY, lf, 0), false).Parent = propsFolder
		end

	elseif preset == "Combat_SantuarioHuesos" then
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, -z.MaxX - 12, groundY + 8, midF + 18, 12), 54, true).Parent = structuresFolder
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, z.MaxX + 12, groundY + 8, midF - 14, -12), 50, true).Parent = structuresFolder
		KimimaroProps.MossyShrineStele(KimimaroLayout.ToCFrame(orig, -46, groundY, midF + 26, 90), 1.05).Parent = propsFolder
		KimimaroProps.FallenMossLog(KimimaroLayout.ToCFrame(orig, 42, groundY, 34, -30), 14, rng).Parent = propsFolder
		KimimaroProps.TreeStump(KimimaroLayout.ToCFrame(orig, -32, groundY, 36, 0), 1.1).Parent = propsFolder
		KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, 44, groundY, 92, -18), 1.2, rng).Parent = propsFolder
		KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, -44, groundY, 30, 18), 1.15, rng).Parent = propsFolder
		for _, fp in ipairs({ { -24, 48 }, { 26, 68 }, { -22, 92 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 6.2, 6, rng).Parent = propsFolder
		end
		KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, -36, groundY, 42, 15), 1.0, rng).Parent = propsFolder
		KimimaroProps.AncientStoneToriiSmall(KimimaroLayout.ToCFrame(orig, 46, groundY, midF + 10, -90), 0.92).Parent = propsFolder
		KimimaroProps.FernFrondCluster(KimimaroLayout.ToCFrame(orig, -40, groundY, 84, 10), 1.2, rng).Parent = propsFolder
		KimimaroProps.FireflyCluster(KimimaroLayout.ToCFrame(orig, -34, groundY, 56, 0), 4, 102).Parent = propsFolder

	elseif preset == "Combat_RotondaColmillos" then
		local r = (z.Radius or 64) - 9
		for i = 1, 6 do
			local ang = math.rad(42 + (i - 1) * 56)
			local px = math.cos(ang) * r
			local pf = midF + math.sin(ang) * r
			if pf < 104 and not Core.IsNearDoorBay(z.DoorBays, px, pf) then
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
			KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, pos[1], groundY, pos[2], pos[3]), 1.05, rng).Parent = propsFolder
		end
		for _, fp in ipairs({ { -24, 52 }, { 24, 76 }, { 0, 64 } }) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 6.5, 6, rng).Parent = propsFolder
		end

	elseif preset == "Combat_BarrancoQuebrado" then
		KimimaroProps.TiltedRockSlab(KimimaroLayout.ToCFrame(orig, -32, groundY, 56, -22), 1.1).Parent = propsFolder
		KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, 34, groundY, 64, 18), 1.25, rng).Parent = propsFolder
		KimimaroProps.FallenMossLog(KimimaroLayout.ToCFrame(orig, 26, groundY, 24, -28), 12, rng).Parent = propsFolder
		for _, bp in ipairs({ { -38, 30, 1.15 }, { 38, 92, 1.25 }, { -34, 96, 1.1 } }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], rng:NextNumber(-24, 24)), bp[3], rng).Parent = propsFolder
		end
		for _, gp in ipairs({ { -24, 42 }, { 22, 82 }, { -22, 74 } }) do
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gp[1], groundY, gp[2], rng:NextNumber(0, 360)), 1.2, rng).Parent = propsFolder
		end
		KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, -20, groundY, 44, 0), 4, rng).Parent = propsFolder
		KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, 20, groundY, 84, 0), 4, rng).Parent = propsFolder
		KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, 32, groundY, 74, 20), 1.0, rng).Parent = propsFolder

	elseif preset == "Combat_ArboledaBambu" then
		for _, segF in ipairs({ 26, 104 }) do
			KimimaroProps.RaisedMossTerrace(KimimaroLayout.ToCFrame(orig, z.MinX - 4.8, groundY, segF, 0), 38, -1).Parent = structuresFolder
			KimimaroProps.RaisedMossTerrace(KimimaroLayout.ToCFrame(orig, z.MaxX + 4.8, groundY, segF, 0), 38, 1).Parent = structuresFolder
		end
		for _, bp in ipairs({ { -36, 36 }, { 36, 38 }, { -36, 94 }, { 36, 92 } }) do
			KimimaroProps.BambooCluster(KimimaroLayout.ToCFrame(orig, bp[1], groundY, bp[2], rng:NextNumber(0, 360)), 18, rng).Parent = propsFolder
		end
		for _, lf in ipairs({ 42, 88 }) do
			KimimaroProps.StoneLanternToro(KimimaroLayout.ToCFrame(orig, -26, groundY, lf, 0), false).Parent = propsFolder
			KimimaroProps.StoneLanternToro(KimimaroLayout.ToCFrame(orig, 26, groundY, lf, 0), false).Parent = propsFolder
		end
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, -20, groundY, 65, 0), 5.5, 5, rng).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 20, groundY, 65, 0), 5.5, 5, rng).Parent = propsFolder
		KimimaroProps.AncientStoneToriiSmall(KimimaroLayout.ToCFrame(orig, -44, groundY, 65, 90), 0.88).Parent = propsFolder
		KimimaroProps.ShinobiSignpost(KimimaroLayout.ToCFrame(orig, 18, groundY, 22, -16)).Parent = propsFolder
		KimimaroProps.FireflyCluster(KimimaroLayout.ToCFrame(orig, -28, groundY, 48, 0), 4, 103).Parent = propsFolder
		KimimaroProps.FireflyCluster(KimimaroLayout.ToCFrame(orig, 28, groundY, 78, 0), 4, 104).Parent = propsFolder

	elseif preset == "Event_Mercader" then
		KimimaroProps.MerchantStallCluster(KimimaroLayout.ToCFrame(orig, z.MinX + 12, groundY, 34, 90)).Parent = propsFolder
		KimimaroProps.SupplyCluster(KimimaroLayout.ToCFrame(orig, z.MaxX - 12, groundY, 54, -18)).Parent = propsFolder
		KimimaroProps.TimberBundle(KimimaroLayout.ToCFrame(orig, z.MaxX - 12, groundY, 24, 86)).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 20, groundY, 28, 0), 5.0, 5, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "Merchant", "CÁMARA VACÍA · MERCADER", "Espacio reservado para tienda / Mercader").Parent = structuresFolder
		end

	elseif preset == "Event_RefugioAliado" then
		KimimaroProps.CampfireCoveCluster(KimimaroLayout.ToCFrame(orig, -16, groundY, 44, 0)).Parent = propsFolder
		KimimaroProps.BambooCluster(KimimaroLayout.ToCFrame(orig, -26, groundY, 24, 0), 14, rng).Parent = propsFolder
		KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, 22, groundY, 36, -24), 1.0, rng).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 20, groundY, 58, 0), 5.5, 5, rng).Parent = propsFolder
		KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, -28, groundY, 64, 30), 1.15, rng, false).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "HelperNPC", "CÁMARA VACÍA · ALIADO", "Espacio reservado para personaje que ayude").Parent = structuresFolder
		end

	elseif preset == "Event_SantuarioHelecho" then
		KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, 62, 0), 20, 28).Parent = structuresFolder
		KimimaroProps.MossyShrineStele(KimimaroLayout.ToCFrame(orig, -24, groundY, 62, 90), 0.95).Parent = propsFolder
		KimimaroProps.StoneLanternToro(KimimaroLayout.ToCFrame(orig, 24, groundY, 62, -90), false).Parent = propsFolder
		KimimaroProps.ForestLanternPost(KimimaroLayout.ToCFrame(orig, -20, groundY, 26, 40), Palette.SealOpen, true).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 20, groundY, 30, 0), 5.0, 5, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "Shrine", "CÁMARA VACÍA · SANTUARIO", "Espacio reservado para bendición o evento").Parent = structuresFolder
		end

	elseif preset == "Event_ClaroReliquias" then
		KimimaroProps.SupplyCluster(KimimaroLayout.ToCFrame(orig, z.MaxX - 13, groundY, 58, -18)).Parent = propsFolder
		KimimaroProps.TimberBundle(KimimaroLayout.ToCFrame(orig, z.MinX + 14, groundY, 22, 88)).Parent = propsFolder
		KimimaroProps.TreeStump(KimimaroLayout.ToCFrame(orig, z.MinX + 13, groundY, 58, 0), 1.1).Parent = propsFolder
		KimimaroProps.ForestLanternPost(KimimaroLayout.ToCFrame(orig, z.MaxX - 8, groundY, 24, -120), Palette.LanternWarm, true).Parent = propsFolder
		KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, -24, groundY, 36, 10), 1.1, rng).Parent = propsFolder
		if z.EventSpot then
			KimimaroProps.EventPlaceholderPad(KimimaroLayout.ToCFrame(orig, z.EventSpot.X, groundY, z.EventSpot.F, 0), "CustomEvent", "CÁMARA VACÍA · EVENTO", "Espacio reservado para futuro evento / NPC").Parent = structuresFolder
		end

	elseif preset == "Boss_KimimaroAltar" then
		local r = z.Radius or 76
		KimimaroProps.DirtTrailStrip(KimimaroLayout.ToCFrame(orig, 0, groundY, -4, 0), 16, 48).Parent = propsFolder
		for _, pf in ipairs({ -16, 4, 24 }) do
			KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, pf, 0), 18, 32).Parent = structuresFolder
		end

		local b = KimimaroLayout.BOSS_SPAWN_LOCAL
		KimimaroProps.MossyEarthMound(KimimaroLayout.ToCFrame(orig, b.X, groundY, b.F, 0), 15.5, KimimaroLayout.BOSS_MOUND_HEIGHT).Parent = structuresFolder

		for _, fPt in ipairs({
			{ -54, midF + 44, 62 }, { 54, midF + 44, 62 },
			{ -68, midF - 8, 54 }, { 68, midF - 8, 54 },
		}) do
			KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, fPt[1], groundY, fPt[2], rng:NextNumber(-16, 16)), fPt[3], true).Parent = propsFolder
		end

		local treeCount = 10
		for i = 1, treeCount do
			local ang = ((i - 0.5) / treeCount) * math.pi * 2
			local tx = math.sin(ang) * (r + 14)
			local tf = midF - math.cos(ang) * (r + 14)
			if not (tf < midF and math.abs(tx) < 22) then
				local tree = if i % 3 == 0
					then KimimaroProps.PineTree(KimimaroLayout.ToCFrame(orig, tx, groundY, tf, math.deg(ang)), rng:NextNumber(1.22, 1.48), rng, false)
					else KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, tx, groundY, tf, math.deg(ang)), rng:NextNumber(1.22, 1.48), rng, false)
				tree.Parent = propsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, side * 46, groundY, midF - 14, side * 24), 1.22, rng).Parent = propsFolder
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, side * 28, groundY, midF - 24, 0), 7.5, 6, rng).Parent = propsFolder
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, side * 32, groundY, midF + 18, rng:NextNumber(0, 360)), 1.25, rng).Parent = propsFolder
			KimimaroProps.BambooCluster(KimimaroLayout.ToCFrame(orig, side * 56, groundY, midF + 26, side * -20), 19, rng).Parent = propsFolder
			KimimaroProps.FernFrondCluster(KimimaroLayout.ToCFrame(orig, side * 42, groundY, midF + 38, side * 15), 1.35, rng).Parent = propsFolder
			KimimaroProps.FireflyCluster(KimimaroLayout.ToCFrame(orig, side * 36, groundY, midF + 4, 0), 4, 200 + side).Parent = propsFolder
		end
		KimimaroProps.MossyArchBridgeTrim(KimimaroLayout.ToCFrame(orig, 0, groundY, 12, 0), 18).Parent = propsFolder

		local p = KimimaroLayout.EXIT_PORTAL_LOCAL
		KimimaroProps.GaaraExitPortal(
			KimimaroLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{ Active = false, ArchHeight = 32, TargetLabel = "ARENA DE GAARA", SubLabel = "SELLADO — Derrota a Kimimaro" }
		).Parent = structuresFolder
	end
end

function KimimaroStage.PickBranchOffers(
	roundNum: number,
	visitedTemplates: { [string]: boolean }?,
	candidateSlots: { CandidateSlot }?,
	isBeforeBoss: boolean?,
	rng: Random?
): { KimimaroLayout.DoorOffer }
	return Core.PickBranchOffers(KimimaroLayout, roundNum, visitedTemplates, candidateSlots, isBeforeBoss, rng)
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
	Core.BuildSafetyBounds(orig, KimimaroLayout.GROUND_Y, z, boundsFolder, KimimaroLayout.ToWorld, KimimaroLayout.ToCFrame)
	Core.BuildZoneMarkers(orig, KimimaroLayout.GROUND_Y, z, markersFolder, KimimaroLayout.ToCFrame, "Kimimaro", KimimaroLayout.BOSS_SPAWN_LOCAL, KimimaroLayout.BOSS_MOUND_HEIGHT)

	structuresFolder.Parent = chamberModel
	propsFolder.Parent = chamberModel
	boundsFolder.Parent = chamberModel
	markersFolder.Parent = chamberModel
	doorsFolder.Parent = chamberModel
	return chamberModel
end

function KimimaroStage.LoadChamber(stage: Model, templateId: string, roundNum: number, createSpawnLocation: boolean?): Model
	local orig = stage:GetPivot().Position
	local newChamber = buildChamberModel(orig, templateId, roundNum, createSpawnLocation)
	Encounter.Reset(stage)
	local old = stage:FindFirstChild("ActiveChamber")
	if old then
		old:Destroy()
	end
	Core.SetStageDoorOffers(stage, {})

	Scenery.Build(stage, newChamber, KimimaroLayout, "Kimimaro", roundNum)
	newChamber.Parent = stage
	stage:SetAttribute("ActiveTemplateId", templateId)
	stage:SetAttribute("ActiveRound", roundNum)
	KimimaroStage.ApplyZoneLighting(templateId)

	local zoneDef = KimimaroLayout.Templates[templateId]
	if zoneDef then
		KimimaroHazards.StartForChamber(stage, newChamber, zoneDef)
	end
	if stage:GetAttribute("IsBossRoom") then
		Encounter.Start(stage, newChamber, KimimaroStage.GetExitPortal(stage), "Kimimaro")
	end
	return newChamber
end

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
	Core.SetStageDoorOffers(stage, doorOffers)
	chamber:SetAttribute("DoorCount", #doorOffers)

	for _, bay in ipairs(z.DoorBays) do
		local bayY = groundY + (bay.ElevatedY or 0)
		local bayCf = KimimaroLayout.ToCFrame(orig, bay.X, bayY, bay.F, bay.YawDeg)
		local offer = offerByBay[bay.Index]
		if offer then
			if bay.ElevatedY and bay.ElevatedY > 0 then
				Core.MakePart(
					Vector3.new(bay.Width + 6, bay.ElevatedY, 7),
					KimimaroLayout.ToCFrame(orig, bay.X, groundY + bay.ElevatedY * 0.5, bay.F + 1.2, bay.YawDeg),
					{
						Name = "DoorStepPlinth_" .. tostring(bay.Index),
						Material = Enum.Material.Cobblestone,
						Color = Palette.MossStoneDark,
						CanCollide = true, CanTouch = false, CanQuery = false, CastShadow = false,
					}
				).Parent = doorsFolder
			end
			local gateStyle: KimimaroLayout.GateStyle = if offer.TargetCategory == "Boss"
				then "BossKimimaro"
				elseif offer.TargetCategory == "Event" then "Event"
				else "Combat"
			KimimaroProps.AbilityDoorGate(bayCf, {
				DoorIndex = bay.Index,
				OpeningWidth = bay.Width,
				Style = gateStyle,
				UpgradeSlot = offer.Slot,
				Title = offer.Title,
				SubTitle = offer.SubTitle,
				DestinationLabel = offer.TargetDisplayName,
				AccentColor = offer.AccentColor,
				Locked = locked,
			}).Parent = doorsFolder

			local pathSpan = KimimaroProps.ConnectingForestPath(bayCf, bay.Width + 4, 21, offer.AccentColor)
			pathSpan.Name = "DoorPath_" .. tostring(bay.Index)
			pathSpan.Parent = doorsFolder
			Scenery.Corridor(doorsFolder, bayCf, bay, offer, "Kimimaro")

			if boundsFolder then
				local gateBlocker = Core.MakePart(Vector3.new(bay.Width + 1, 20, 2.2), bayCf * CFrame.new(0, 10, 0), {
					Name = "ZoneGate_Exit_" .. tostring(bay.Index),
					Transparency = 1, CanCollide = locked, CanQuery = false, CanTouch = false, CastShadow = false,
				})
				gateBlocker:SetAttribute("DoorIndex", bay.Index)
				gateBlocker.Parent = boundsFolder
			end
		else
			KimimaroProps.ClosedBayWall(bayCf, bay.Width).Parent = doorsFolder
		end
	end

	Core.SetBranchDoorsLocked(stage, locked, if instant ~= nil then instant else true)
end

function KimimaroStage.SetBranchDoorsLocked(stage: Model, locked: boolean, instant: boolean?)
	Core.SetBranchDoorsLocked(stage, locked, instant)
end

function KimimaroStage.GetDoorTriggers(stage: Model): { DoorTriggerHandle }
	return Core.GetDoorTriggers(stage)
end

function KimimaroStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or KimimaroLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)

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

function KimimaroStage.GetActiveTemplateId(stage: Model): string
	local id = stage:GetAttribute("ActiveTemplateId")
	if typeof(id) == "string" and KimimaroLayout.Templates[id] then
		return id
	end
	return KimimaroLayout.DEFAULT_START_TEMPLATE_ID
end

function KimimaroStage.GetActiveZoneDef(stage: Model): KimimaroLayout.ZoneDef
	return KimimaroLayout.Templates[KimimaroStage.GetActiveTemplateId(stage)]
end

function KimimaroStage.IsActiveEventChamber(stage: Model): boolean
	return KimimaroStage.GetActiveZoneDef(stage).Category == "Event"
end

function KimimaroStage.GetActiveEventLabel(stage: Model): string?
	local z = KimimaroStage.GetActiveZoneDef(stage)
	return if z.Category == "Event" then (z.EventDescription or z.DisplayName) else nil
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
			local offers = Core.GetStageDoorOffers(stage)
			local targetBay: Core.DoorBayDef? = nil
			if #offers > 0 then
				for _, b in ipairs(z.DoorBays) do
					if b.Index == offers[1].DoorIndex then
						targetBay = b
						break
					end
				end
			end
			local bay = targetBay or z.DoorBays[2] or z.DoorBays[1]
			exitPos = (KimimaroLayout.ToCFrame(orig, bay.X, KimimaroLayout.GROUND_Y + 4, bay.F, bay.YawDeg) * CFrame.new(0, 0, 2)).Position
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

function KimimaroStage.GetZoneIdForRound(roundNum: number): string
	return KimimaroStage.ROUND_ZONES[math.clamp(roundNum, 1, #KimimaroStage.ROUND_ZONES)]
end

function KimimaroStage.GetZoneDef(zoneId: string): KimimaroLayout.ZoneDef?
	return KimimaroLayout.Templates[zoneId] or KimimaroLayout.Templates[KimimaroLayout.DEFAULT_START_TEMPLATE_ID]
end

function KimimaroStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Templates[zoneId]
	return KimimaroLayout.ToWorld(orig, 0, KimimaroLayout.GROUND_Y + 3, if z then z.EntryF else 16)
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
	return if #handles > 0 then handles[1].Trigger else nil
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
	return if portal and portal:IsA("Model") then portal else nil
end

function KimimaroStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = KimimaroStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("GaaraPortalTrigger") else nil
	return if trig and trig:IsA("BasePart") then trig else nil
end

function KimimaroStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	if active and stage:GetAttribute("IsBossRoom") then
		Encounter.Phase(stage, "Victory", instant)
	else
		Core.SetExitPortalActive(KimimaroStage.GetExitPortal(stage), active, instant)
	end
end

KimimaroStage.ResetBossEncounter = Encounter.Reset
KimimaroStage.SetBossFightPhase = Encounter.Phase
KimimaroStage.BindPortalToBoss = Encounter.Bind

return KimimaroStage
