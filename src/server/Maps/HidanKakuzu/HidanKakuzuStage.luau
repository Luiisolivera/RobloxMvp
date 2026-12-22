--!strict
-- Orquestador principal para construir el escenario de Hidan y Kakuzu (Bosque de Jashin).
-- 4 claros amplios entre pinos y niebla + Cámara 5 circular (332 studs Ø) con el círculo ritual
-- carmesí, ruinas musgosas, arco de runas y el portal Torii hacia la Aldea de la Lluvia / Pain.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local HidanKakuzuLayout = require(script.Parent:WaitForChild("HidanKakuzuLayout"))
local HidanKakuzuProps = require(script.Parent:WaitForChild("HidanKakuzuProps"))

local Palette = HidanKakuzuLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local HidanKakuzuStage = {}

HidanKakuzuStage.ROUND_ZONES = HidanKakuzuLayout.ChamberOrder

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
	local cf = HidanKakuzuLayout.ToCFrame(origin, x, HidanKakuzuLayout.GROUND_Y + 12, f, 0)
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
	CollectionService:AddTag(gate, "HidanKakuzuZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: HidanKakuzuLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 28) - 1, 16, 7),
		HidanKakuzuLayout.ToCFrame(origin, 0, HidanKakuzuLayout.GROUND_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "HidanKakuzuGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), HidanKakuzuLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(HidanKakuzuLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

function HidanKakuzuStage.Clear(origin: Vector3?)
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("HidanKakuzuStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "HidanKakuzuColorCorrection", "HidanKakuzuBloom" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("HidanKakuzuClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = HidanKakuzuLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

function HidanKakuzuStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 17.6
	Lighting.GeographicLatitude = 34
	Lighting.Brightness = 1.65
	Lighting.Ambient = Color3.fromRGB(76, 92, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(102, 120, 118)
	Lighting.ExposureCompensation = 0.12
	Lighting.EnvironmentDiffuseScale = 0.52
	Lighting.EnvironmentSpecularScale = 0.28

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.42
	atmosphere.Offset = 0.16
	atmosphere.Color = Color3.fromRGB(74, 102, 108)
	atmosphere.Decay = Color3.fromRGB(38, 56, 62)
	atmosphere.Glare = 0.08
	atmosphere.Haze = 2.4

	local cc = Lighting:FindFirstChild("HidanKakuzuColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "HidanKakuzuColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = -0.06
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(224, 238, 238)

	local bloom = Lighting:FindFirstChild("HidanKakuzuBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "HidanKakuzuBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.25

	local clouds = workspace.Terrain:FindFirstChild("HidanKakuzuClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "HidanKakuzuClouds"
	end
	clouds.Cover = 0.78
	clouds.Density = 0.55
	clouds.Color = Color3.fromRGB(142, 166, 174)
	clouds.Parent = workspace.Terrain
end

function HidanKakuzuStage.ApplyZoneLighting(zoneId: string)
	local profile = HidanKakuzuLayout.ZoneLightingProfiles[zoneId]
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

	local clouds = workspace.Terrain:FindFirstChild("HidanKakuzuClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

function HidanKakuzuStage.BuildTerrain(origin: Vector3?)
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Ground, Palette.DirtMain)
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.GrassDark)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.StoneDark)

	-- Base por debajo de GROUND_Y para evitar z-fighting con los discos/pisos de tierra
	local chunk = 360
	for fStart = -180, 1380, chunk do
		local fEnd = math.min(1380, fStart + chunk)
		fillTerrainBlock(orig, -380, 380, -24, -1, fStart, fEnd, Enum.Material.Grass)
		task.wait()
	end

	-- Taludes suaves del bosque flanqueando las cámaras rectangulares
	for _, zoneId in ipairs(HidanKakuzuLayout.ChamberOrder) do
		local z = HidanKakuzuLayout.Zones[zoneId]
		if z.Shape == "Rect" then
			local hw = (z.MaxX - z.MinX) * 0.5
			fillTerrainBlock(orig, -hw - 120, -hw - 16, -1, 14, z.MinF, z.MaxF, Enum.Material.Grass)
			fillTerrainBlock(orig, hw + 16, hw + 120, -1, 14, z.MinF, z.MaxF, Enum.Material.Grass)
		end
	end
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: HidanKakuzuLayout.ZoneDef, boundsFolder: Folder)
	local groundY = HidanKakuzuLayout.GROUND_Y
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
				local worldPos = HidanKakuzuLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				HidanKakuzuLayout.ToWorld(orig, side * 26, wallY, z.CenterF - z.Radius + 1),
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
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(HidanKakuzuLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(HidanKakuzuLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(HidanKakuzuLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: HidanKakuzuLayout.ZoneDef, markersFolder: Folder)
	local groundY = HidanKakuzuLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 18, z.Id, "HidanKakuzuPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or HidanKakuzuLayout.BOSS_ARENA_RADIUS) - 24
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "HidanKakuzuEnemySpawn").Parent = markersFolder
		end
		local b = HidanKakuzuLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY, b.F, z.Id, "HidanKakuzuBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 16
	local rf = (z.MaxF - z.MinF) * 0.5 - 18
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "HidanKakuzuEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: HidanKakuzuLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= HidanKakuzuLayout.TOTAL_CHAMBERS then
		return "CLARO DE HIDAN Y KAKUZU"
	end
	return string.format("CÁMARA %d · BOSQUE", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: HidanKakuzuLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(HidanKakuzuLayout.SEED + (z.ChamberNumber or 0) * 61 + #z.Id * 23)
	local groundY = HidanKakuzuLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		HidanKakuzuProps.ForestFloor(HidanKakuzuLayout.ToCFrame(orig, 0, groundY, midF, 0), width + 4, length + 4).Parent = structuresFolder
	end

	if z.ZoneType == "Corridor" then
		for _, side in ipairs({ -1, 1 }) do
			HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, side * (z.MaxX + 1.5), groundY, midF, 90), length - 4, 5).Parent = propsFolder
			HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, side * (z.MaxX + 14), groundY, midF, rng:NextNumber(0, 360)), 1.05).Parent = propsFolder
		end
		HidanKakuzuProps.ForestMistVolume(HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 6, midF, 0), Vector3.new(width + 16, 10, length), 10).Parent = propsFolder
		return
	end

	if z.ExitWidth then
		local style: HidanKakuzuLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = HidanKakuzuProps.ChamberSealGate(HidanKakuzuLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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
			HidanKakuzuProps.RopeStakeFence(HidanKakuzuLayout.ToCFrame(orig, side * (width * 0.5 - 4), groundY, midF, 90), length - 28, 7).Parent = propsFolder
			for _, lf in ipairs({ z.MinF + 26, midF - 24, midF + 24, z.MaxF - 26 }) do
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, side * (width * 0.5 + 14), groundY, lf, rng:NextNumber(0, 360)), rng:NextNumber(1.0, 1.3)).Parent = propsFolder
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, side * (width * 0.5 + 34), groundY, lf + 12, rng:NextNumber(0, 360)), rng:NextNumber(1.15, 1.45)).Parent = propsFolder
			end
			local lantern = HidanKakuzuProps.PropMesh("43_stone_lantern_toro", HidanKakuzuLayout.ToCFrame(orig, side * (width * 0.5 - 14), groundY, midF, 0), 8.2)
			if lantern then lantern.Parent = propsFolder end
		end
		HidanKakuzuProps.ForestMistVolume(HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 7, midF, 0), Vector3.new(width - 6, 12, length - 10), 14).Parent = propsFolder
	end

	if preset == "HK1_ForestEntry" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "HidanKakuzuSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 0.6, 18, 0)
			spawnLoc.Material = Enum.Material.Ground
			spawnLoc.Color = Palette.DirtDark
			spawnLoc.Parent = structuresFolder
		end

		for _, side in ipairs({ -1, 1 }) do
			local torii = HidanKakuzuProps.PropMesh("39_torii_gate", HidanKakuzuLayout.ToCFrame(orig, side * 52, groundY, midF, side * 78), 18, nil, false)
			if torii then torii.Parent = structuresFolder end
			local mossy = HidanKakuzuProps.PropMesh("52_mossy_rock", HidanKakuzuLayout.ToCFrame(orig, side * 62, groundY, midF + 34, rng:NextNumber(0, 360)), 6.0, nil, true)
			if mossy then mossy.Parent = propsFolder end
		end

	elseif preset == "HK2_RitualClearing" then
		-- Círculo ritual carmesí de Hidan en el centro del claro (HIDANYKAKUZU1.jpg)
		HidanKakuzuProps.JashinRitualCircle(HidanKakuzuLayout.ToCFrame(orig, 0, groundY, midF, 0), 28).Parent = propsFolder
		for _, side in ipairs({ -1, 1 }) do
			local torii = HidanKakuzuProps.PropMesh("39_torii_gate", HidanKakuzuLayout.ToCFrame(orig, side * 56, groundY, midF, side * 90), 20, nil, false)
			if torii then torii.Parent = structuresFolder end
		end

	elseif preset == "HK3_StoneRuins" then
		for _, side in ipairs({ -1, 1 }) do
			local wall = HidanKakuzuProps.PropMesh("12_ruined_stone_wall_straight", HidanKakuzuLayout.ToCFrame(orig, side * 54, groundY, midF - 20, side * 90), 10, nil, true)
			if wall then wall.Parent = structuresFolder end
			local col = HidanKakuzuProps.PropMesh("20_broken_column", HidanKakuzuLayout.ToCFrame(orig, side * 48, groundY, midF + 32, side * 15), 11, nil, true)
			if col then col.Parent = propsFolder end
		end
		local log = HidanKakuzuProps.PropMesh("24_fallen_log", HidanKakuzuLayout.ToCFrame(orig, -32, groundY, midF + 14, 24), 4.2, nil, true)
		if log then log.Parent = propsFolder end

	elseif preset == "HK4_ShrineGate" then
		for _, side in ipairs({ -1, 1 }) do
			local mono = HidanKakuzuProps.PropMesh("44_broken_runic_monolith", HidanKakuzuLayout.ToCFrame(orig, side * 48, groundY, z.MaxF - 28, side * -16), 16, nil, true)
			if mono then mono.Parent = propsFolder end
			local lantern = HidanKakuzuProps.PropMesh("43_stone_lantern_toro", HidanKakuzuLayout.ToCFrame(orig, side * 26, groundY, z.MaxF - 18, 0), 8.6)
			if lantern then lantern.Parent = propsFolder end
		end

	elseif preset == "HK5_HidanKakuzuBoss" then
		local r = z.Radius or HidanKakuzuLayout.BOSS_ARENA_RADIUS

		-- Gran claro circular de tierra apisonada (HIDANYKAKUZU2.jpg)
		local floorDisc = makePart(
			Vector3.new(1.0, r * 2.02, r * 2.02),
			HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 0.1, midF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "JashinBossFloor",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Ground,
				Color = Palette.DirtMain,
			}
		)
		floorDisc.Parent = structuresFolder

		-- Símbolo ritual de Jashin gigante en el centro del claro (HIDANYKAKUZU1.jpg)
		HidanKakuzuProps.JashinRitualCircle(HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 0.05, midF, 0), 46).Parent = propsFolder

		-- Acentos de baldosas terracota cerca del borde (HIDANYKAKUZU2.jpg)
		for _, tDef in ipairs({ { -64, -42, 32 }, { 64, -42, -32 }, { -64, 48, -32 }, { 64, 48, 32 } }) do
			local accent = makePart(Vector3.new(16, 0.24, 12), HidanKakuzuLayout.ToCFrame(orig, tDef[1], groundY + 0.52, midF + tDef[2], tDef[3]), {
				Name = "TerracottaAccent",
				Material = Enum.Material.Cobblestone,
				Color = Palette.TerracottaTile,
			})
			accent.CanCollide = false
			accent.CanQuery = false
			accent.CanTouch = false
			accent.Parent = propsFolder
		end

		-- Arco de runas brillantes cerca del fondo de la arena (HIDANYKAKUZU2.jpg)
		HidanKakuzuProps.RitualRuneArc(HidanKakuzuLayout.ToCFrame(orig, 0, groundY, midF, 0), r - 58, 7).Parent = propsFolder

		-- Muros bajos musgosos, rocas y doble anillo de pinos altos alrededor del claro
		local segs = 20
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r - 2)
			local lf = midF - math.cos(ang) * (r - 2)
			local isEntry = (lf < midF and math.abs(lx) < 30)
			local isPortalRear = (lf > midF and math.abs(lx) < 38)
			if not isEntry and not isPortalRear then
				local segLen = (2 * math.pi * r) / segs
				local wallH = if i % 3 == 0 then 7.6 else 4.2
				makePart(Vector3.new(segLen * 0.94, wallH, 4.0), HidanKakuzuLayout.ToCFrame(orig, lx, groundY + wallH * 0.5, lf, math.deg(ang)), {
					Name = "MossWall_" .. tostring(i),
					Material = Enum.Material.Cobblestone,
					Color = if i % 2 == 0 then Palette.StoneMoss else Palette.StoneDark,
				}).Parent = structuresFolder

				if i % 2 == 0 then
					local lantern = HidanKakuzuProps.PropMesh("43_stone_lantern_toro", HidanKakuzuLayout.ToCFrame(orig, math.sin(ang) * (r - 11), groundY + 0.5, midF - math.cos(ang) * (r - 11), math.deg(ang)), 8.6)
					if lantern then lantern.Parent = propsFolder end
				end
				if i % 3 == 1 then
					local mossy = HidanKakuzuProps.PropMesh("52_mossy_rock", HidanKakuzuLayout.ToCFrame(orig, math.sin(ang) * (r + 12), groundY, midF - math.cos(ang) * (r + 12), math.deg(ang)), 8.0, nil, true)
					if mossy then mossy.Parent = propsFolder end
				end
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, math.sin(ang) * (r + 22), groundY, midF - math.cos(ang) * (r + 22), rng:NextNumber(0, 360)), rng:NextNumber(1.15, 1.45)).Parent = propsFolder
				HidanKakuzuProps.PineTree(HidanKakuzuLayout.ToCFrame(orig, math.sin(ang) * (r + 48), groundY, midF - math.cos(ang) * (r + 48), rng:NextNumber(0, 360)), rng:NextNumber(1.3, 1.6)).Parent = propsFolder
			end
		end

		-- Portal Torii maldito de Hunyuan (01_rift_portal_arch) hacia Pain (HIDANYKAKUZU3.jpg)
		local p = HidanKakuzuLayout.EXIT_PORTAL_LOCAL
		HidanKakuzuProps.PainExitPortal(
			HidanKakuzuLayout.ToCFrame(orig, p.X, groundY + 0.5, p.F, 0),
			{
				Active = false,
				ArchHeight = 38,
				TargetLabel = "ALDEA DE LA LLUVIA · PAIN",
				SubLabel = "SELLADO — Derrota a Hidan y Kakuzu",
			}
		).Parent = structuresFolder

		HidanKakuzuProps.ForestMistVolume(HidanKakuzuLayout.ToCFrame(orig, 0, groundY + 10, midF, 0), Vector3.new(r * 1.8, 18, r * 1.8), 26).Parent = propsFolder
	end
end

function HidanKakuzuStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local z = HidanKakuzuLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en HidanKakuzuLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", HidanKakuzuLayout.ToWorld(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	zoneModel.WorldPivot = HidanKakuzuLayout.ToCFrame(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y, z.CenterF, 0)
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

function HidanKakuzuStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or HidanKakuzuLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		HidanKakuzuLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		HidanKakuzuLayout.USE_HUNYUAN_MESHES = true
	end

	HidanKakuzuStage.Clear(orig)
	if shouldApplyLighting then
		HidanKakuzuStage.ApplyLighting()
	end
	HidanKakuzuStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "HidanKakuzuStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(HidanKakuzuLayout.ZoneOrder) do
		HidanKakuzuStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function HidanKakuzuStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #HidanKakuzuStage.ROUND_ZONES)
	return HidanKakuzuStage.ROUND_ZONES[idx]
end

function HidanKakuzuStage.GetZoneDef(zoneId: string): HidanKakuzuLayout.ZoneDef?
	return HidanKakuzuLayout.Zones[zoneId]
end

function HidanKakuzuStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local z = HidanKakuzuLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 18
	return HidanKakuzuLayout.ToWorld(orig, 0, HidanKakuzuLayout.GROUND_Y + 3, entryF)
end

function HidanKakuzuStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local z = HidanKakuzuLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = HidanKakuzuLayout.EXIT_PORTAL_LOCAL
		return HidanKakuzuLayout.ToWorld(orig, p.X, HidanKakuzuLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return HidanKakuzuLayout.ToWorld(orig, 0, HidanKakuzuLayout.GROUND_Y + 4, z.MaxF - 2)
end

function HidanKakuzuStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local z = HidanKakuzuLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en HidanKakuzuLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = HidanKakuzuLayout.ToWorld(orig, z.CenterX, HidanKakuzuLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then HidanKakuzuStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function HidanKakuzuStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, HidanKakuzuStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function HidanKakuzuStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("HidanKakuzu_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or HidanKakuzuLayout.DEFAULT_ORIGIN
	local b = HidanKakuzuLayout.BOSS_SPAWN_LOCAL
	return HidanKakuzuLayout.ToWorld(orig, b.X, HidanKakuzuLayout.GROUND_Y + 1, b.F)
end

function HidanKakuzuStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function HidanKakuzuStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("HidanKakuzu_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("PainExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function HidanKakuzuStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = HidanKakuzuStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("PainPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossHidanKakuzu" then Palette.PortalRainBlue else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PortalRainBlue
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

function HidanKakuzuStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

function HidanKakuzuStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = HidanKakuzuStage.GetExitPortal(stage)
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
			light.Brightness = if active then 5.2 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 52 else 0
			if active then
				particles:Emit(32)
			end
		end

		local prompt = core:FindFirstChild("PainPortalPrompt")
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

	local trigger = portal:FindFirstChild("PainPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalMist else Color3.fromRGB(214, 222, 220)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Hidan y Kakuzu"
			statusLbl.TextColor3 = if active then Palette.PortalRainBlue else Color3.fromRGB(255, 146, 118)
		end
	end
end

function HidanKakuzuStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	HidanKakuzuStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			HidanKakuzuStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = HidanKakuzuStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("PainPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return HidanKakuzuStage
