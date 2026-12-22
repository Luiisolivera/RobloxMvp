--!strict
-- Orquestador principal para construir el escenario de Madara (Campo de Guerra / Cráter Carmesí).
-- 4 cámaras previas amplias + Cámara 5 GIGANTE (400 studs de diámetro) bajo la Luna Carmesí,
-- con meteoros ardientes, espadas clavadas, raíces gigantes del Árbol Divino y el portal 3D Hunyuan detrás.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local MadaraLayout = require(script.Parent:WaitForChild("MadaraLayout"))
local MadaraProps = require(script.Parent:WaitForChild("MadaraProps"))

local Palette = MadaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local MadaraStage = {}

MadaraStage.ROUND_ZONES = MadaraLayout.ChamberOrder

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
	local cf = MadaraLayout.ToCFrame(origin, x, MadaraLayout.GROUND_Y + 12, f, 0)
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
	CollectionService:AddTag(gate, "MadaraZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: MadaraLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 30) - 1, 16, 7),
		MadaraLayout.ToCFrame(origin, 0, MadaraLayout.GROUND_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "MadaraGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), MadaraLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(MadaraLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

function MadaraStage.Clear(origin: Vector3?)
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("MadaraStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "MadaraColorCorrection", "MadaraBloom", "MadaraSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("MadaraClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = MadaraLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

function MadaraStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 18.6
	Lighting.GeographicLatitude = 26
	Lighting.Brightness = 1.85
	Lighting.Ambient = Color3.fromRGB(116, 76, 72)
	Lighting.OutdoorAmbient = Color3.fromRGB(152, 96, 84)
	Lighting.ExposureCompensation = 0.10
	Lighting.EnvironmentDiffuseScale = 0.60
	Lighting.EnvironmentSpecularScale = 0.35

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.38
	atmosphere.Offset = 0.14
	atmosphere.Color = Color3.fromRGB(168, 92, 78)
	atmosphere.Decay = Color3.fromRGB(92, 42, 48)
	atmosphere.Glare = 0.32
	atmosphere.Haze = 2.4

	local cc = Lighting:FindFirstChild("MadaraColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "MadaraColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.12
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(252, 224, 214)

	local bloom = Lighting:FindFirstChild("MadaraBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "MadaraBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.65
	bloom.Size = 26
	bloom.Threshold = 1.25
end

function MadaraStage.ApplyZoneLighting(zoneId: string)
	local profile = MadaraLayout.ZoneLightingProfiles[zoneId]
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
end

function MadaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Ground, Palette.GroundScorched)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CliffRock)
	terrain:SetMaterialColor(Enum.Material.Basalt, Palette.CliffDark)

	local chunk = 360
	for fStart = -180, 1520, chunk do
		local fEnd = math.min(1520, fStart + chunk)
		fillTerrainBlock(orig, -440, 440, -20, 0, fStart, fEnd, Enum.Material.Ground)
		task.wait()
	end

	-- Acantilados del cañón flanqueando el cráter gigante
	fillTerrainBlock(orig, -440, -280, 0, 46, 860, 1440, Enum.Material.Rock)
	fillTerrainBlock(orig, 280, 440, 0, 46, 860, 1440, Enum.Material.Rock)
	fillTerrainBlock(orig, -360, 360, 0, 32, 1360, 1500, Enum.Material.Rock)
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: MadaraLayout.ZoneDef, boundsFolder: Folder)
	local groundY = MadaraLayout.GROUND_Y
	local wallH = 72
	local wallY = groundY + 34
	local thick = 5

	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius + thick * 0.5
		local segs = 32
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 2.0
		local entryHalf = (z.EntryWidth or 34) * 0.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = MadaraLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				MadaraLayout.ToWorld(orig, side * 26, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(20, wallH, thick),
				0,
				if side == -1 then "EntryFlankLeft" else "EntryFlankRight"
			).Parent = boundsFolder
		end

		makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 34, z.Id, "Entry").Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(MadaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(MadaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(MadaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(MadaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(MadaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(MadaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(MadaraLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(MadaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(MadaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: MadaraLayout.ZoneDef, markersFolder: Folder)
	local groundY = MadaraLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 18, z.Id, "MadaraPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or MadaraLayout.BOSS_ARENA_RADIUS) - 26
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "MadaraEnemySpawn").Parent = markersFolder
		end
		local b = MadaraLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY, b.F, z.Id, "MadaraBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 16
	local rf = (z.MaxF - z.MinF) * 0.5 - 18
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "MadaraEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: MadaraLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= MadaraLayout.TOTAL_CHAMBERS then
		return "CRÁTER CARMESÍ · MADARA"
	end
	return string.format("CÁMARA %d · FRENTE", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: MadaraLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(MadaraLayout.SEED + (z.ChamberNumber or 0) * 47 + #z.Id * 29)
	local groundY = MadaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.ZoneType == "Corridor" then
		for _, side in ipairs({ -1, 1 }) do
			MadaraProps.JaggedRockSlab(MadaraLayout.ToCFrame(orig, side * (z.MaxX + 10), groundY, midF, side * 12), 20, 28, side * 24).Parent = propsFolder
			MadaraProps.PlantedBlade(MadaraLayout.ToCFrame(orig, side * (z.MaxX - 3), groundY, midF + 10, rng:NextNumber(0, 360)), 1.0).Parent = propsFolder
		end
		MadaraProps.WarAshVolume(MadaraLayout.ToCFrame(orig, 0, groundY + 10, midF, 0), Vector3.new(width + 32, 16, length), 12).Parent = propsFolder
		return
	end

	if z.ExitWidth then
		local style: MadaraLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = MadaraProps.ChamberSealGate(MadaraLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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

	-- Lajas, espadas clavadas y brasas flotantes comunes en cámaras 1–4
	if z.Shape == "Rect" then
		for _, side in ipairs({ -1, 1 }) do
			for i = 1, 3 do
				local lf = z.MinF + (i - 0.5) * (length / 3)
				MadaraProps.JaggedRockSlab(
					MadaraLayout.ToCFrame(orig, side * (width * 0.5 + 8), groundY, lf, side * rng:NextNumber(-18, 18)),
					24,
					rng:NextNumber(24, 38),
					side * 22
				).Parent = propsFolder
				MadaraProps.PlantedBlade(
					MadaraLayout.ToCFrame(orig, side * (width * 0.5 - 12), groundY, lf + rng:NextNumber(-8, 8), rng:NextNumber(0, 360)),
					rng:NextNumber(0.95, 1.35)
				).Parent = propsFolder
			end
		end
		MadaraProps.WarAshVolume(MadaraLayout.ToCFrame(orig, 0, groundY + 12, midF, 0), Vector3.new(width, 20, length), 18).Parent = propsFolder
	end

	if preset == "M1_ScorchedPlain" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "MadaraSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = MadaraLayout.ToCFrame(orig, 0, groundY + 0.5, 18, 0)
			spawnLoc.Material = Enum.Material.Rock
			spawnLoc.Color = Palette.GroundAsh
			spawnLoc.Parent = structuresFolder
		end
		-- Dos meteoros colosales suspendidos al fondo anunciando el combate (MADARA1.jpg)
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, -92, groundY + 112, midF + 140, 0), 54).Parent = propsFolder
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, 108, groundY + 126, midF + 180, 0), 46).Parent = propsFolder

	elseif preset == "M2_SwordField" then
		for i = 1, 10 do
			local side = if i % 2 == 0 then 1 else -1
			MadaraProps.PlantedBlade(MadaraLayout.ToCFrame(orig, side * rng:NextNumber(34, 72), groundY, rng:NextNumber(z.MinF + 24, z.MaxF - 24), rng:NextNumber(0, 360)), rng:NextNumber(1.0, 1.5)).Parent = propsFolder
		end
		local arch = MadaraProps.PropMesh("19_stone_arch_broken", MadaraLayout.ToCFrame(orig, -64, groundY, midF, 24), 16, nil, true)
		if arch then arch.Parent = propsFolder end

	elseif preset == "M3_MeteorRidge" then
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, -54, groundY + 104, midF + 40, 0), 48).Parent = propsFolder
		local crater = MadaraProps.PropMesh("35_crater_impact_rock_base", MadaraLayout.ToCFrame(orig, 46, groundY, midF - 20, 15), 10, nil, true)
		if crater then crater.Parent = propsFolder end

	elseif preset == "M4_CrimsonRim" then
		for _, side in ipairs({ -1, 1 }) do
			MadaraProps.ChakraFissure(MadaraLayout.ToCFrame(orig, side * 34, groundY, midF, side * 12), length - 40).Parent = propsFolder
			MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, side * 106, groundY, z.MaxF - 28, side * -40), 1.1).Parent = structuresFolder
		end

	elseif preset == "M5_MadaraBoss" then
		local r = z.Radius or MadaraLayout.BOSS_ARENA_RADIUS

		-- Suelo circular calcinado y agrietado (400 Ø despejado para Madara / Susanoo / Limbo)
		local floorDisc = makePart(
			Vector3.new(1.0, r * 2.02, r * 2.02),
			MadaraLayout.ToCFrame(orig, 0, groundY - 0.1, midF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "MadaraCraterFloor",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Rock,
				Color = Palette.GroundScorched,
			}
		)
		floorDisc.Parent = structuresFolder

		-- Fisuras radiales de chakra carmesí en el suelo (MADARA2.jpg)
		for i = 1, 6 do
			local angDeg = (i - 1) * 60 + 18
			MadaraProps.ChakraFissure(
				MadaraLayout.ToCFrame(orig, 0, groundY, midF, angDeg) * CFrame.new(0, 0, -r * 0.45),
				r * 0.72
			).Parent = propsFolder
		end

		-- Anillo perimetral de roca astillada, raíces gigantes del Árbol Divino y espadas clavadas (MADARA2.jpg)
		local segs = 20
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r + 4)
			local lf = midF - math.cos(ang) * (r + 4)
			local isEntry = (lf < midF and math.abs(lx) < 32)
			local isPortalRear = (lf > midF and math.abs(lx) < 42)
			if not isEntry and not isPortalRear then
				MadaraProps.JaggedRockSlab(
					MadaraLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang) + 180),
					38,
					rng:NextNumber(34, 58),
					if i % 2 == 0 then 26 else -22
				).Parent = propsFolder
				if i % 4 == 0 then
					MadaraProps.PlantedBlade(MadaraLayout.ToCFrame(orig, lx * 0.88, groundY, midF - math.cos(ang) * (r * 0.88), rng:NextNumber(0, 360)), 1.45).Parent = propsFolder
				end
			end
		end

		-- Raíces retorcidas del Árbol Divino flanqueando la Luna Carmesí (MADARA2.jpg)
		MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, -110, groundY + 4, midF + r - 8, 22), 1.55).Parent = structuresFolder
		MadaraProps.GodTreeRoots(MadaraLayout.ToCFrame(orig, 110, groundY + 4, midF + r - 8, -22), 1.55).Parent = structuresFolder

		-- Dos meteoros colosales ardientes suspendidos en lo alto
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, -142, groundY + 136, midF + 80, 0), 68).Parent = propsFolder
		MadaraProps.SuspendedMeteor(MadaraLayout.ToCFrame(orig, 152, groundY + 150, midF + 110, 0), 60).Parent = propsFolder

		-- Gran Luna Carmesí (Tsukuyomi Infinito) reinando sobre el horizonte del cráter (MADARA2.jpg)
		MadaraProps.BloodMoonSphere(MadaraLayout.ToCFrame(orig, 0, groundY + 190, midF + r + 180, 0), 175).Parent = structuresFolder

		-- Portal 3D de Hunyuan (01_rift_portal_arch) con anillo rúnico dorado detrás de Madara (MADARA3.jpg)
		local p = MadaraLayout.EXIT_PORTAL_LOCAL
		MadaraProps.FinalArcExitPortal(
			MadaraLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{
				Active = false,
				ArchHeight = 44,
				TargetLabel = "FIN DEL ARCO NINJA · VICTORIA",
				SubLabel = "SELLADO — Derrota a Madara",
			}
		).Parent = structuresFolder

		MadaraProps.WarAshVolume(MadaraLayout.ToCFrame(orig, 0, groundY + 20, midF, 0), Vector3.new(r * 1.85, 36, r * 1.85), 40).Parent = propsFolder
	end
end

function MadaraStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local z = MadaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en MadaraLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", MadaraLayout.ToWorld(orig, z.CenterX, MadaraLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 72, z.MaxF - z.MinF))
	zoneModel.WorldPivot = MadaraLayout.ToCFrame(orig, z.CenterX, MadaraLayout.GROUND_Y, z.CenterF, 0)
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

function MadaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or MadaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		MadaraLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		MadaraLayout.USE_HUNYUAN_MESHES = true
	end

	MadaraStage.Clear(orig)
	if shouldApplyLighting then
		MadaraStage.ApplyLighting()
	end
	MadaraStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "MadaraStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(MadaraLayout.ZoneOrder) do
		MadaraStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function MadaraStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #MadaraStage.ROUND_ZONES)
	return MadaraStage.ROUND_ZONES[idx]
end

function MadaraStage.GetZoneDef(zoneId: string): MadaraLayout.ZoneDef?
	return MadaraLayout.Zones[zoneId]
end

function MadaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local z = MadaraLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 18
	return MadaraLayout.ToWorld(orig, 0, MadaraLayout.GROUND_Y + 3, entryF)
end

function MadaraStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local z = MadaraLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = MadaraLayout.EXIT_PORTAL_LOCAL
		return MadaraLayout.ToWorld(orig, p.X, MadaraLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return MadaraLayout.ToWorld(orig, 0, MadaraLayout.GROUND_Y + 4, z.MaxF - 2)
end

function MadaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local z = MadaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en MadaraLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = MadaraLayout.ToWorld(orig, z.CenterX, MadaraLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then MadaraStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function MadaraStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, MadaraStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function MadaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Madara_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or MadaraLayout.DEFAULT_ORIGIN
	local b = MadaraLayout.BOSS_SPAWN_LOCAL
	return MadaraLayout.ToWorld(orig, b.X, MadaraLayout.GROUND_Y + 1, b.F)
end

function MadaraStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function MadaraStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Madara_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("FinalArcExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function MadaraStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = MadaraStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("FinalArcPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossMadara" then Palette.PortalGold else Palette.SealOpen)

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

function MadaraStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

function MadaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = MadaraStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalSky else Palette.PortalDormant
		local targetTransparency = if active then 0.16 else 0.86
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
			light.Brightness = if active then 5.6 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 56 else 0
			if active then
				particles:Emit(36)
			end
		end

		local prompt = core:FindFirstChild("FinalArcPortalPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.42 else 1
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

	local trigger = portal:FindFirstChild("FinalArcPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalWhite else Color3.fromRGB(224, 206, 198)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Madara"
			statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
		end
	end
end

function MadaraStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	MadaraStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			MadaraStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = MadaraStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("FinalArcPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return MadaraStage
