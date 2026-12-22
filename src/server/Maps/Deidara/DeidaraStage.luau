--!strict
-- Orquestador principal para construir el escenario de Deidara (Cañón de Arcilla Explosiva).
-- 4 cámaras amplias entre mesas de arenisca + Cámara 5 circular (344 studs Ø) con el dragón C2,
-- el ave gigante de arcilla blanca, cráteres y el portal alado hacia Hidan y Kakuzu.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local DeidaraLayout = require(script.Parent:WaitForChild("DeidaraLayout"))
local DeidaraProps = require(script.Parent:WaitForChild("DeidaraProps"))

local Palette = DeidaraLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local DeidaraStage = {}

DeidaraStage.ROUND_ZONES = DeidaraLayout.ChamberOrder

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
	local cf = DeidaraLayout.ToCFrame(origin, x, DeidaraLayout.GROUND_Y + 12, f, 0)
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
	CollectionService:AddTag(gate, "DeidaraZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: DeidaraLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 28) - 1, 16, 7),
		DeidaraLayout.ToCFrame(origin, 0, DeidaraLayout.GROUND_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "DeidaraGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), DeidaraLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(DeidaraLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

function DeidaraStage.Clear(origin: Vector3?)
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("DeidaraStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "DeidaraColorCorrection", "DeidaraBloom" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("DeidaraClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = DeidaraLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

function DeidaraStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 13.8
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.85
	Lighting.Ambient = Color3.fromRGB(132, 114, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(178, 152, 124)
	Lighting.ExposureCompensation = 0.08
	Lighting.EnvironmentDiffuseScale = 0.62
	Lighting.EnvironmentSpecularScale = 0.28

	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Parent = Lighting
	end
	sky.SkyboxBk = "rbxassetid://6444884337"
	sky.SkyboxDn = "rbxassetid://6444884785"
	sky.SkyboxFt = "rbxassetid://6444884337"
	sky.SkyboxLf = "rbxassetid://6444884337"
	sky.SkyboxRt = "rbxassetid://6444884337"
	sky.SkyboxUp = "rbxassetid://6412503613"

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.24
	atmosphere.Offset = 0.20
	atmosphere.Color = Color3.fromRGB(194, 218, 240)
	atmosphere.Decay = Color3.fromRGB(224, 186, 146)
	atmosphere.Glare = 0.25
	atmosphere.Haze = 1.4

	local cc = Lighting:FindFirstChild("DeidaraColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "DeidaraColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.10
	cc.Contrast = 0.06
	cc.TintColor = Color3.fromRGB(255, 246, 232)

	local bloom = Lighting:FindFirstChild("DeidaraBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "DeidaraBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.45
	bloom.Size = 22
	bloom.Threshold = 1.5

	local clouds = workspace.Terrain:FindFirstChild("DeidaraClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "DeidaraClouds"
	end
	clouds.Cover = 0.42
	clouds.Density = 0.36
	clouds.Color = Color3.fromRGB(255, 252, 244)
	clouds.Parent = workspace.Terrain
end

function DeidaraStage.ApplyZoneLighting(zoneId: string)
	local profile = DeidaraLayout.ZoneLightingProfiles[zoneId]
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

	local clouds = workspace.Terrain:FindFirstChild("DeidaraClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

function DeidaraStage.BuildTerrain(origin: Vector3?)
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Sand, Palette.SandLight)
	terrain:SetMaterialColor(Enum.Material.Sandstone, Palette.MesaMid)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.MesaDark)

	-- Base ligeramente por debajo de GROUND_Y para evitar z-fighting con los pisos de arenisca
	local chunk = 360
	for fStart = -180, 1400, chunk do
		local fEnd = math.min(1400, fStart + chunk)
		fillTerrainBlock(orig, -380, 380, -24, -1, fStart, fEnd, Enum.Material.Sand)
		task.wait()
	end

	-- Mesetas escalonadas del cañón flanqueando las cámaras rectangulares
	for _, zoneId in ipairs(DeidaraLayout.ChamberOrder) do
		local z = DeidaraLayout.Zones[zoneId]
		if z.Shape == "Rect" then
			local hw = (z.MaxX - z.MinX) * 0.5
			fillTerrainBlock(orig, -hw - 120, -hw - 14, -1, 44, z.MinF, z.MaxF, Enum.Material.Sandstone)
			fillTerrainBlock(orig, hw + 14, hw + 120, -1, 44, z.MinF, z.MaxF, Enum.Material.Sandstone)
		end
	end
	-- Paredes lejanas de la mesa detrás del cráter del jefe
	fillTerrainBlock(orig, -360, -210, -1, 52, 864, 1280, Enum.Material.Sandstone)
	fillTerrainBlock(orig, 210, 360, -1, 52, 864, 1280, Enum.Material.Sandstone)
	fillTerrainBlock(orig, -260, 260, -1, 38, 1245, 1360, Enum.Material.Sandstone)
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: DeidaraLayout.ZoneDef, boundsFolder: Folder)
	local groundY = DeidaraLayout.GROUND_Y
	local wallH = 68
	local wallY = groundY + 34
	local thick = 5

	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius + thick * 0.5
		local segs = 28
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 2.0
		local entryHalf = (z.EntryWidth or 32) * 0.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = DeidaraLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				DeidaraLayout.ToWorld(orig, side * 26, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(20, wallH, thick),
				0,
				if side == -1 then "EntryFlankLeft" else "EntryFlankRight"
			).Parent = boundsFolder
		end

		makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 32, z.Id, "Entry").Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(DeidaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(DeidaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(DeidaraLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(DeidaraLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(DeidaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(DeidaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(DeidaraLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(DeidaraLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(DeidaraLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: DeidaraLayout.ZoneDef, markersFolder: Folder)
	local groundY = DeidaraLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 18, z.Id, "DeidaraPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or DeidaraLayout.BOSS_ARENA_RADIUS) - 24
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "DeidaraEnemySpawn").Parent = markersFolder
		end
		local b = DeidaraLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY, b.F, z.Id, "DeidaraBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 16
	local rf = (z.MaxF - z.MinF) * 0.5 - 18
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "DeidaraEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: DeidaraLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= DeidaraLayout.TOTAL_CHAMBERS then
		return "CRÁTER DE DEIDARA"
	end
	return string.format("CÁMARA %d · CAÑÓN", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: DeidaraLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(DeidaraLayout.SEED + (z.ChamberNumber or 0) * 53 + #z.Id * 19)
	local groundY = DeidaraLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		DeidaraProps.CanyonFloor(DeidaraLayout.ToCFrame(orig, 0, groundY, midF, 0), width + 4, length + 4).Parent = structuresFolder
	end

	if z.ZoneType == "Corridor" then
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, side * (z.MaxX + 16), groundY - 1, midF, rng:NextNumber(-10, 10)), 28, 22).Parent = propsFolder
			DeidaraProps.ScrubBush(DeidaraLayout.ToCFrame(orig, side * (z.MaxX + 3), groundY, midF + rng:NextNumber(-12, 12), 0), 1.1).Parent = propsFolder
		end
		DeidaraProps.CanyonDustVolume(DeidaraLayout.ToCFrame(orig, 0, groundY + 6, midF, 0), Vector3.new(width + 16, 10, length), 8).Parent = propsFolder
		return
	end

	if z.ExitWidth then
		local style: DeidaraLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = DeidaraProps.ChamberSealGate(DeidaraLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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

	if z.Shape == "Rect" then
		for _, side in ipairs({ -1, 1 }) do
			for _, lf in ipairs({ z.MinF + 30, midF, z.MaxF - 30 }) do
				DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, side * (width * 0.5 + 16), groundY - 1, lf, side * 12), rng:NextNumber(28, 42), 26).Parent = propsFolder
			end
			DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, side * (width * 0.5 - 16), groundY, midF + rng:NextNumber(-28, 28), rng:NextNumber(0, 360)), 1.05).Parent = propsFolder
			DeidaraProps.ScrubBush(DeidaraLayout.ToCFrame(orig, side * (width * 0.5 - 10), groundY, z.MinF + 24, 0), 1.2).Parent = propsFolder
		end
		DeidaraProps.CanyonDustVolume(DeidaraLayout.ToCFrame(orig, 0, groundY + 8, midF, 0), Vector3.new(width - 10, 12, length - 12), 12).Parent = propsFolder
	end

	if preset == "D1_CanyonMouth" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "DeidaraSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = DeidaraLayout.ToCFrame(orig, 0, groundY + 0.6, 18, 0)
			spawnLoc.Material = Enum.Material.Sandstone
			spawnLoc.Color = Palette.SandMid
			spawnLoc.Parent = structuresFolder
		end

		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, -38, groundY + 0.4, midF + 18, 0), 14).Parent = propsFolder
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 42, groundY + 0.4, midF - 14, 0), 11).Parent = propsFolder
		local rockL = DeidaraProps.PropMesh("25_stylized_rock", DeidaraLayout.ToCFrame(orig, -54, groundY, 34, 24), 10, nil, true)
		if rockL then rockL.Parent = propsFolder end
		local rockR = DeidaraProps.PropMesh("25_stylized_rock", DeidaraLayout.ToCFrame(orig, 54, groundY, 34, -24), 9.5, nil, true)
		if rockR then rockR.Parent = propsFolder end

	elseif preset == "D2_BlastPits" then
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, -40, groundY + 0.4, midF - 24, 0), 15).Parent = propsFolder
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 36, groundY + 0.4, midF + 26, 0), 16).Parent = propsFolder
		local craterMesh = DeidaraProps.PropMesh("35_crater_impact_rock_base", DeidaraLayout.ToCFrame(orig, 0, groundY, midF, 18), 8, 28, false)
		if craterMesh then craterMesh.Parent = propsFolder end

	elseif preset == "D3_SculptureRidge" then
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.ClayMonolith(DeidaraLayout.ToCFrame(orig, side * 62, groundY, midF - 26, side * 18), 26).Parent = structuresFolder
			local broken = DeidaraProps.PropMesh("20_broken_column", DeidaraLayout.ToCFrame(orig, side * 46, groundY, midF + 30, side * -12), 12, nil, true)
			if broken then broken.Parent = propsFolder end
		end
		DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, 0, groundY + 0.4, midF, 0), 14).Parent = propsFolder

	elseif preset == "D4_MesaRim" then
		for _, side in ipairs({ -1, 1 }) do
			DeidaraProps.ClayMonolith(DeidaraLayout.ToCFrame(orig, side * 52, groundY, z.MaxF - 28, side * 15), 30).Parent = structuresFolder
			local arch = DeidaraProps.PropMesh("19_stone_arch_broken", DeidaraLayout.ToCFrame(orig, side * 62, groundY, midF, side * 90), 18, nil, true)
			if arch then arch.Parent = propsFolder end
			DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, side * 40, groundY, z.MaxF - 18, 0), 1.15).Parent = propsFolder
		end

	elseif preset == "D5_DeidaraBoss" then
		local r = z.Radius or DeidaraLayout.BOSS_ARENA_RADIUS

		-- Gran suelo circular limpio de arenisca ocre sin z-fighting (DEIDARA2.jpg)
		local floorDisc = makePart(
			Vector3.new(1.0, r * 2.02, r * 2.02),
			DeidaraLayout.ToCFrame(orig, 0, groundY + 0.1, midF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "DeidaraBossFloor",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Sandstone,
				Color = Palette.SandLight,
			}
		)
		floorDisc.Parent = structuresFolder

		-- 4 cráteres distribuidos cerca del perímetro para mantener libre el centro de combate
		for _, cDef in ipairs({
			{ -68, -46, 16 },
			{ 72, -38, 15 },
			{ -58, 56, 18 },
			{ 64, 52, 14 },
		}) do
			DeidaraProps.ClayBlastCrater(DeidaraLayout.ToCFrame(orig, cDef[1], groundY + 0.5, midF + cDef[2], 0), cDef[3]).Parent = propsFolder
		end

		-- Anillo de mampostería quebrada, 6 monolitos de arenisca y montículos de arcilla (DEIDARA2.jpg)
		local segs = 20
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r - 2)
			local lf = midF - math.cos(ang) * (r - 2)
			local isEntry = (lf < midF and math.abs(lx) < 30)
			local isPortalRear = (lf > midF and math.abs(lx) < 38)
			if not isEntry and not isPortalRear then
				local segLen = (2 * math.pi * r) / segs
				local wallH = if i % 3 == 0 then 7.2 else 4.6
				makePart(Vector3.new(segLen * 0.96, wallH, 4.4), DeidaraLayout.ToCFrame(orig, lx, groundY + wallH * 0.5, lf, math.deg(ang)), {
					Name = "ArenaParapet_" .. tostring(i),
					Material = Enum.Material.Sandstone,
					Color = if i % 2 == 0 then Palette.StoneWall else Palette.StoneDark,
				}).Parent = structuresFolder

				if i % 3 == 0 then
					DeidaraProps.ClayMonolith(DeidaraLayout.ToCFrame(orig, math.sin(ang) * (r + 1), groundY, midF - math.cos(ang) * (r + 1), math.deg(ang)), 28).Parent = structuresFolder
				end
				if i % 4 == 1 then
					DeidaraProps.ClayMound(DeidaraLayout.ToCFrame(orig, math.sin(ang) * (r - 16), groundY + 0.5, midF - math.cos(ang) * (r - 16), math.deg(ang)), 1.35).Parent = propsFolder
				end
				if i % 2 == 0 then
					DeidaraProps.MesaCliffCluster(DeidaraLayout.ToCFrame(orig, math.sin(ang) * (r + 34), groundY, midF - math.cos(ang) * (r + 34), math.deg(ang)), rng:NextNumber(32, 52), 34).Parent = propsFolder
				end
			end
		end

		-- Dragón C2 y Ave gigante de arcilla blanca posados sobre los riscos mirando al centro (DEIDARA1.jpg)
		DeidaraProps.ClayDragonStatue(DeidaraLayout.ToCFrame(orig, -r - 22, groundY + 26, midF + 18, 86), 1.45).Parent = structuresFolder
		DeidaraProps.ClayBirdStatue(DeidaraLayout.ToCFrame(orig, r + 20, groundY + 30, midF + 26, -86), 1.40).Parent = structuresFolder

		-- Portal alado de Hunyuan (01_rift_portal_arch) hacia Hidan y Kakuzu (DEIDARA3.jpg)
		local p = DeidaraLayout.EXIT_PORTAL_LOCAL
		DeidaraProps.HidanKakuzuExitPortal(
			DeidaraLayout.ToCFrame(orig, p.X, groundY + 0.5, p.F, 0),
			{
				Active = false,
				ArchHeight = 38,
				TargetLabel = "BOSQUE DE JASHIN · HIDAN Y KAKUZU",
				SubLabel = "SELLADO — Derrota a Deidara",
			}
		).Parent = structuresFolder

		DeidaraProps.CanyonDustVolume(DeidaraLayout.ToCFrame(orig, 0, groundY + 12, midF, 0), Vector3.new(r * 1.7, 20, r * 1.7), 22).Parent = propsFolder
	end
end

function DeidaraStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local z = DeidaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en DeidaraLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", DeidaraLayout.ToWorld(orig, z.CenterX, DeidaraLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	zoneModel.WorldPivot = DeidaraLayout.ToCFrame(orig, z.CenterX, DeidaraLayout.GROUND_Y, z.CenterF, 0)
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

function DeidaraStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or DeidaraLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		DeidaraLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		DeidaraLayout.USE_HUNYUAN_MESHES = true
	end

	DeidaraStage.Clear(orig)
	if shouldApplyLighting then
		DeidaraStage.ApplyLighting()
	end
	DeidaraStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "DeidaraStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(DeidaraLayout.ZoneOrder) do
		DeidaraStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function DeidaraStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #DeidaraStage.ROUND_ZONES)
	return DeidaraStage.ROUND_ZONES[idx]
end

function DeidaraStage.GetZoneDef(zoneId: string): DeidaraLayout.ZoneDef?
	return DeidaraLayout.Zones[zoneId]
end

function DeidaraStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local z = DeidaraLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 18
	return DeidaraLayout.ToWorld(orig, 0, DeidaraLayout.GROUND_Y + 3, entryF)
end

function DeidaraStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local z = DeidaraLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = DeidaraLayout.EXIT_PORTAL_LOCAL
		return DeidaraLayout.ToWorld(orig, p.X, DeidaraLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return DeidaraLayout.ToWorld(orig, 0, DeidaraLayout.GROUND_Y + 4, z.MaxF - 2)
end

function DeidaraStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local z = DeidaraLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en DeidaraLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = DeidaraLayout.ToWorld(orig, z.CenterX, DeidaraLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then DeidaraStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function DeidaraStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, DeidaraStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function DeidaraStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Deidara_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or DeidaraLayout.DEFAULT_ORIGIN
	local b = DeidaraLayout.BOSS_SPAWN_LOCAL
	return DeidaraLayout.ToWorld(orig, b.X, DeidaraLayout.GROUND_Y + 1, b.F)
end

function DeidaraStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function DeidaraStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Deidara_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("HidanKakuzuExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function DeidaraStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = DeidaraStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("HidanKakuzuPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossDeidara" then Palette.PortalTeal else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalTeal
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

function DeidaraStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

function DeidaraStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = DeidaraStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalDeep else Palette.PortalDormant
		local targetTransparency = if active then 0.20 else 0.86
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
			light.Brightness = if active then 5.0 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 50 else 0
			if active then
				particles:Emit(32)
			end
		end

		local prompt = core:FindFirstChild("HidanKakuzuPortalPrompt")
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

	local trigger = portal:FindFirstChild("HidanKakuzuPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalTeal else Color3.fromRGB(224, 214, 198)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Deidara"
			statusLbl.TextColor3 = if active then Palette.PortalViolet else Color3.fromRGB(255, 146, 118)
		end
	end
end

function DeidaraStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	DeidaraStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			DeidaraStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = DeidaraStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("HidanKakuzuPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return DeidaraStage
