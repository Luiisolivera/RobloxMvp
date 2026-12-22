--!strict
-- Orquestador principal para construir el escenario de Kabuto (Cueva del Sabio Serpiente).
-- 4 cámaras previas amplias + Cámara 5 circular (296 studs de diámetro) con estatuas de serpiente,
-- estanques esmeralda luminosos y el portal 3D Hunyuan hacia la Dimensión Kamui de Obito.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local KabutoLayout = require(script.Parent:WaitForChild("KabutoLayout"))
local KabutoProps = require(script.Parent:WaitForChild("KabutoProps"))

local Palette = KabutoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local KabutoStage = {}

KabutoStage.ROUND_ZONES = KabutoLayout.ChamberOrder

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
	local cf = KabutoLayout.ToCFrame(origin, x, KabutoLayout.GROUND_Y + 12, f, 0)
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
	CollectionService:AddTag(gate, "KabutoZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: KabutoLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 28) - 1, 16, 7),
		KabutoLayout.ToCFrame(origin, 0, KabutoLayout.GROUND_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "KabutoGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), KabutoLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(KabutoLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

function KabutoStage.Clear(origin: Vector3?)
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("KabutoStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "KabutoColorCorrection", "KabutoBloom", "KabutoSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("KabutoClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = KabutoLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

function KabutoStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 20.0
	Lighting.GeographicLatitude = 32
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(72, 98, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(92, 122, 114)
	Lighting.ExposureCompensation = 0.14
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.35

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.42
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(48, 86, 84)
	atmosphere.Decay = Color3.fromRGB(28, 48, 52)
	atmosphere.Glare = 0.10
	atmosphere.Haze = 2.2

	local cc = Lighting:FindFirstChild("KabutoColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "KabutoColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.08
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(218, 244, 236)

	local bloom = Lighting:FindFirstChild("KabutoBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "KabutoBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.62
	bloom.Size = 24
	bloom.Threshold = 1.15
end

function KabutoStage.ApplyZoneLighting(zoneId: string)
	local profile = KabutoLayout.ZoneLightingProfiles[zoneId]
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

function KabutoStage.BuildTerrain(origin: Vector3?)
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CaveRock)
	terrain:SetMaterialColor(Enum.Material.Cobblestone, Palette.CaveStoneDark)
	terrain:SetMaterialColor(Enum.Material.Slate, Palette.CaveCeiling)

	local chunk = 360
	for fStart = -160, 1320, chunk do
		local fEnd = math.min(1320, fStart + chunk)
		fillTerrainBlock(orig, -320, 320, -20, 0, fStart, fEnd, Enum.Material.Rock)
		task.wait()
	end

	-- Paredes naturales de caverna a los lados de las cámaras rectangulares
	for _, zoneId in ipairs(KabutoLayout.ChamberOrder) do
		local z = KabutoLayout.Zones[zoneId]
		if z.Shape == "Rect" then
			local hw = (z.MaxX - z.MinX) * 0.5
			fillTerrainBlock(orig, -hw - 80, -hw - 8, 0, 52, z.MinF, z.MaxF, Enum.Material.Rock)
			fillTerrainBlock(orig, hw + 8, hw + 80, 0, 52, z.MinF, z.MaxF, Enum.Material.Rock)
		end
	end
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: KabutoLayout.ZoneDef, boundsFolder: Folder)
	local groundY = KabutoLayout.GROUND_Y
	local wallH = 68
	local wallY = groundY + 32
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
				local worldPos = KabutoLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				KabutoLayout.ToWorld(orig, side * 26, wallY, z.CenterF - z.Radius + 1),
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
		makeBoundWall(KabutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(KabutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(KabutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(KabutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(KabutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(KabutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(KabutoLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(KabutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(KabutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: KabutoLayout.ZoneDef, markersFolder: Folder)
	local groundY = KabutoLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 18, z.Id, "KabutoPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or KabutoLayout.BOSS_ARENA_RADIUS) - 24
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "KabutoEnemySpawn").Parent = markersFolder
		end
		local b = KabutoLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY + KabutoLayout.BOSS_DAIS_HEIGHT, b.F, z.Id, "KabutoBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 16
	local rf = (z.MaxF - z.MinF) * 0.5 - 18
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "KabutoEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: KabutoLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= KabutoLayout.TOTAL_CHAMBERS then
		return "CUEVA DEL SABIO · KABUTO"
	end
	return string.format("CÁMARA %d · CAVERNA", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: KabutoLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(KabutoLayout.SEED + (z.ChamberNumber or 0) * 43 + #z.Id * 17)
	local groundY = KabutoLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		KabutoProps.CavernStoneFloor(KabutoLayout.ToCFrame(orig, 0, groundY, midF, 0), width + 4, length + 4).Parent = structuresFolder
	end

	if z.ZoneType == "Corridor" then
		for _, side in ipairs({ -1, 1 }) do
			KabutoProps.SerpentPillar(KabutoLayout.ToCFrame(orig, side * (z.MaxX + 2), groundY, midF, 0), 32).Parent = structuresFolder
			KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, side * (z.MaxX + 8), groundY - 0.6, midF, 0), 10, length - 6).Parent = propsFolder
			KabutoProps.CaveRuneVein(KabutoLayout.ToCFrame(orig, side * (z.MaxX + 12), groundY + 6, midF, if side == -1 then 90 else -90), 14).Parent = propsFolder
		end
		KabutoProps.CavernMistVolume(KabutoLayout.ToCFrame(orig, 0, groundY + 6, midF, 0), Vector3.new(width + 20, 10, length), 12).Parent = propsFolder
		return
	end

	if z.ExitWidth then
		local style: KabutoLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = KabutoProps.ChamberSealGate(KabutoLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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
			KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, side * (width * 0.5 - 10), groundY - 0.5, midF, 0), 18, length - 28).Parent = propsFolder
			for _, lf in ipairs({ z.MinF + 30, midF, z.MaxF - 30 }) do
				KabutoProps.SerpentPillar(KabutoLayout.ToCFrame(orig, side * (width * 0.5 + 2), groundY, lf, 0), 38).Parent = structuresFolder
				KabutoProps.CaveRuneVein(KabutoLayout.ToCFrame(orig, side * (width * 0.5 + 10), groundY + 8, lf, if side == -1 then 90 else -90), 16).Parent = propsFolder
			end
			KabutoProps.StalagmiteCluster(KabutoLayout.ToCFrame(orig, side * (width * 0.5 - 18), groundY, midF + rng:NextNumber(-24, 24), 0), 1.15).Parent = propsFolder
		end
		KabutoProps.CavernMistVolume(KabutoLayout.ToCFrame(orig, 0, groundY + 8, midF, 0), Vector3.new(width - 10, 12, length - 12), 16).Parent = propsFolder
	end

	if preset == "K1_Hall" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "KabutoSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = KabutoLayout.ToCFrame(orig, 0, groundY + 0.5, 18, 0)
			spawnLoc.Material = Enum.Material.Cobblestone
			spawnLoc.Color = Palette.CaveStoneMid
			spawnLoc.Parent = structuresFolder
		end

		-- Dos estatuas de serpiente vertiendo chakra verde-turquesa mirando hacia el centro del vestíbulo (KABUTO1.jpg)
		KabutoProps.SerpentStatue(KabutoLayout.ToCFrame(orig, -46, groundY, z.MaxF - 32, 42), 1.35, true).Parent = structuresFolder
		KabutoProps.SerpentStatue(KabutoLayout.ToCFrame(orig, 46, groundY, z.MaxF - 32, -42), 1.35, true).Parent = structuresFolder
		local lanternL = KabutoProps.PropMesh("43_stone_lantern_toro", KabutoLayout.ToCFrame(orig, -24, groundY, 26, 0), 8.2)
		if lanternL then lanternL.Parent = propsFolder end
		local lanternR = KabutoProps.PropMesh("43_stone_lantern_toro", KabutoLayout.ToCFrame(orig, 24, groundY, 26, 0), 8.2)
		if lanternR then lanternR.Parent = propsFolder end

	elseif preset == "K2_Pools" then
		for _, side in ipairs({ -1, 1 }) do
			KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, side * 42, groundY - 0.5, midF, 0), 26, 46).Parent = propsFolder
			local mossy = KabutoProps.PropMesh("52_mossy_rock", KabutoLayout.ToCFrame(orig, side * 56, groundY, midF + 38, rng:NextNumber(0, 360)), 5.8, nil, true)
			if mossy then mossy.Parent = propsFolder end
		end

	elseif preset == "K3_Colonnade" then
		for _, side in ipairs({ -1, 1 }) do
			local broken = KabutoProps.PropMesh("20_broken_column", KabutoLayout.ToCFrame(orig, side * 48, groundY, midF - 22, side * 20), 12, nil, true)
			if broken then broken.Parent = propsFolder end
			local monolith = KabutoProps.PropMesh("44_broken_runic_monolith", KabutoLayout.ToCFrame(orig, side * 52, groundY, midF + 28, side * -14), 16, nil, true)
			if monolith then monolith.Parent = propsFolder end
		end

	elseif preset == "K4_SanctumEntry" then
		for _, side in ipairs({ -1, 1 }) do
			KabutoProps.SerpentStatue(KabutoLayout.ToCFrame(orig, side * 46, groundY, z.MaxF - 28, side * -40), 1.45, true).Parent = structuresFolder
			local brazier = KabutoProps.PropMesh("47_stone_brazier", KabutoLayout.ToCFrame(orig, side * 26, groundY, z.MaxF - 18, 0), 7.0)
			if brazier then brazier.Parent = propsFolder end
		end

	elseif preset == "K5_KabutoBoss" then
		local r = z.Radius or KabutoLayout.BOSS_ARENA_RADIUS

		-- Gran disco de piedra tallada con borde de canales luminosos (KABUTO2.jpg)
		local floorDisc = makePart(
			Vector3.new(1.0, r * 2.02, r * 2.02),
			KabutoLayout.ToCFrame(orig, 0, groundY - 0.1, midF, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "RyuchiBossFloor",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Cobblestone,
				Color = Palette.CaveStoneLight,
			}
		)
		floorDisc.Parent = structuresFolder

		-- 4 estatuas colosales de serpiente mirando hacia el centro de la arena (KABUTO2.jpg)
		local statueAngles = { -55, -125, 55, 125 }
		for i, deg in ipairs(statueAngles) do
			local ang = math.rad(deg)
			local sx = math.sin(ang) * (r - 18)
			local sf = midF - math.cos(ang) * (r - 18)
			local yawToCenter = math.deg(math.atan2(-sx, sf - midF))
			KabutoProps.SerpentStatue(
				KabutoLayout.ToCFrame(orig, sx, groundY, sf, yawToCenter),
				1.95,
				i == 2 or i == 4
			).Parent = structuresFolder
		end

		-- Anillo de roca de caverna, estalagmitas y estanques esmeralda
		local segs = 16
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local lx = math.sin(ang) * (r + 2)
			local lf = midF - math.cos(ang) * (r + 2)
			local isEntry = (lf < midF and math.abs(lx) < 28)
			local isPortalRear = (lf > midF and math.abs(lx) < 36)
			if not isEntry and not isPortalRear then
				KabutoProps.StalagmiteCluster(KabutoLayout.ToCFrame(orig, lx, groundY, lf, math.deg(ang)), 1.6).Parent = propsFolder
				if i % 2 == 0 then
					local px = math.sin(ang) * (r - 16)
					local pf = midF - math.cos(ang) * (r - 16)
					KabutoProps.GlowingPool(KabutoLayout.ToCFrame(orig, px, groundY - 0.4, pf, math.deg(ang)), 28, 18).Parent = propsFolder
				end
				KabutoProps.CaveRuneVein(KabutoLayout.ToCFrame(orig, lx * 1.06, groundY + 10, lf, math.deg(ang) + 180), 22).Parent = propsFolder
			end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) hacia la Dimensión Kamui de Obito (KABUTO3.jpg)
		local p = KabutoLayout.EXIT_PORTAL_LOCAL
		KabutoProps.ObitoExitPortal(
			KabutoLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{
				Active = false,
				ArchHeight = 38,
				TargetLabel = "DIMENSIÓN KAMUI · OBITO",
				SubLabel = "SELLADO — Derrota a Kabuto",
			}
		).Parent = structuresFolder

		KabutoProps.CavernMistVolume(KabutoLayout.ToCFrame(orig, 0, groundY + 12, midF, 0), Vector3.new(r * 1.7, 20, r * 1.7), 28).Parent = propsFolder
	end
end

function KabutoStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local z = KabutoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en KabutoLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", KabutoLayout.ToWorld(orig, z.CenterX, KabutoLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	zoneModel.WorldPivot = KabutoLayout.ToCFrame(orig, z.CenterX, KabutoLayout.GROUND_Y, z.CenterF, 0)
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

function KabutoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or KabutoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		KabutoLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		KabutoLayout.USE_HUNYUAN_MESHES = true
	end

	KabutoStage.Clear(orig)
	if shouldApplyLighting then
		KabutoStage.ApplyLighting()
	end
	KabutoStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "KabutoStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(KabutoLayout.ZoneOrder) do
		KabutoStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function KabutoStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #KabutoStage.ROUND_ZONES)
	return KabutoStage.ROUND_ZONES[idx]
end

function KabutoStage.GetZoneDef(zoneId: string): KabutoLayout.ZoneDef?
	return KabutoLayout.Zones[zoneId]
end

function KabutoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local z = KabutoLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 18
	return KabutoLayout.ToWorld(orig, 0, KabutoLayout.GROUND_Y + 3, entryF)
end

function KabutoStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local z = KabutoLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = KabutoLayout.EXIT_PORTAL_LOCAL
		return KabutoLayout.ToWorld(orig, p.X, KabutoLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return KabutoLayout.ToWorld(orig, 0, KabutoLayout.GROUND_Y + 4, z.MaxF - 2)
end

function KabutoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local z = KabutoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en KabutoLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = KabutoLayout.ToWorld(orig, z.CenterX, KabutoLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then KabutoStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function KabutoStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, KabutoStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function KabutoStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Kabuto_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or KabutoLayout.DEFAULT_ORIGIN
	local b = KabutoLayout.BOSS_SPAWN_LOCAL
	return KabutoLayout.ToWorld(orig, b.X, KabutoLayout.GROUND_Y + KabutoLayout.BOSS_DAIS_HEIGHT + 1, b.F)
end

function KabutoStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function KabutoStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Kabuto_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("ObitoExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function KabutoStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = KabutoStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("ObitoPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossKabuto" then Palette.PortalViolet else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.PoolGlow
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

function KabutoStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

function KabutoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = KabutoStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalDeep else Palette.PortalDormant
		local targetTransparency = if active then 0.18 else 0.86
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

		local prompt = core:FindFirstChild("ObitoPortalPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.48 else 1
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

	local trigger = portal:FindFirstChild("ObitoPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalGlow else Color3.fromRGB(198, 210, 206)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Kabuto"
			statusLbl.TextColor3 = if active then Palette.PortalViolet else Color3.fromRGB(255, 146, 118)
		end
	end
end

function KabutoStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	KabutoStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			KabutoStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = KabutoStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("ObitoPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return KabutoStage
