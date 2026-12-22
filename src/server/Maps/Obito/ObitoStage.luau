--!strict
-- Orquestador principal para construir el escenario de Obito (Dimensión Kamui).
-- 4 plataformas flotantes previas + Cámara 5 circular (320 studs de diámetro) rodeada de monolitos cúbicos,
-- cubos flotantes en el vacío y el portal 3D Hunyuan carmesí hacia Madara detrás del jefe.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local ObitoLayout = require(script.Parent:WaitForChild("ObitoLayout"))
local ObitoProps = require(script.Parent:WaitForChild("ObitoProps"))

local Palette = ObitoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local ObitoStage = {}

ObitoStage.ROUND_ZONES = ObitoLayout.ChamberOrder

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
	local cf = ObitoLayout.ToCFrame(origin, x, ObitoLayout.DECK_Y + 12, f, 0)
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
	CollectionService:AddTag(gate, "ObitoZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: ObitoLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 28) - 1, 16, 7),
		ObitoLayout.ToCFrame(origin, 0, ObitoLayout.DECK_Y + 8, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "ObitoGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), ObitoLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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

function ObitoStage.Clear(_origin: Vector3?)
	local existing = workspace:FindFirstChild("ObitoStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "ObitoColorCorrection", "ObitoBloom", "ObitoSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end
end

function ObitoStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 22.0
	Lighting.GeographicLatitude = 40
	Lighting.Brightness = 1.35
	Lighting.Ambient = Color3.fromRGB(76, 74, 102)
	Lighting.OutdoorAmbient = Color3.fromRGB(98, 92, 128)
	Lighting.ExposureCompensation = 0.16
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.35

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.44
	atmosphere.Offset = 0.10
	atmosphere.Color = Color3.fromRGB(64, 52, 92)
	atmosphere.Decay = Color3.fromRGB(32, 24, 48)
	atmosphere.Glare = 0.12
	atmosphere.Haze = 2.6

	local cc = Lighting:FindFirstChild("ObitoColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ObitoColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.06
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(224, 218, 248)

	local bloom = Lighting:FindFirstChild("ObitoBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "ObitoBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.58
	bloom.Size = 24
	bloom.Threshold = 1.2
end

function ObitoStage.ApplyZoneLighting(zoneId: string)
	local profile = ObitoLayout.ZoneLightingProfiles[zoneId]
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

local function buildZoneBounds(orig: Vector3, z: ObitoLayout.ZoneDef, boundsFolder: Folder)
	local deckY = ObitoLayout.DECK_Y
	local wallH = 68
	local wallY = deckY + 32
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
				local worldPos = ObitoLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				ObitoLayout.ToWorld(orig, side * 26, wallY, z.CenterF - z.Radius + 1),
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
		makeBoundWall(ObitoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(ObitoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(ObitoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(ObitoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(ObitoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(ObitoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(ObitoLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(ObitoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(ObitoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: ObitoLayout.ZoneDef, markersFolder: Folder)
	local deckY = ObitoLayout.DECK_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, deckY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, deckY, 18, z.Id, "ObitoPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or ObitoLayout.BOSS_ARENA_RADIUS) - 26
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.52
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, deckY, sf, z.Id, "ObitoEnemySpawn").Parent = markersFolder
		end
		local b = ObitoLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, deckY, b.F, z.Id, "ObitoBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 16
	local rf = (z.MaxF - z.MinF) * 0.5 - 18
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, deckY, sf, z.Id, "ObitoEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: ObitoLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= ObitoLayout.TOTAL_CHAMBERS then
		return "NÚCLEO DE KAMUI · OBITO"
	end
	return string.format("PLATAFORMA %d · KAMUI", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: ObitoLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(ObitoLayout.SEED + (z.ChamberNumber or 0) * 53 + #z.Id * 23)
	local deckY = ObitoLayout.DECK_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	if z.Shape == "Rect" then
		ObitoProps.KamuiPlatform(ObitoLayout.ToCFrame(orig, 0, deckY, midF, 0), width, length, 24).Parent = structuresFolder
	end

	if z.ZoneType == "Corridor" then
		for _, side in ipairs({ -1, 1 }) do
			ObitoProps.KamuiMonolith(ObitoLayout.ToCFrame(orig, side * (z.MaxX + 20), deckY - 6, midF, 0), 16, rng:NextNumber(56, 84), true).Parent = propsFolder
			ObitoProps.FloatingCube(ObitoLayout.ToCFrame(orig, side * (z.MaxX + 34), deckY + rng:NextNumber(14, 34), midF + rng:NextNumber(-16, 16), 0), rng:NextNumber(8, 15)).Parent = propsFolder
		end
		ObitoProps.KamuiVoidMist(ObitoLayout.ToCFrame(orig, 0, deckY - 12, midF, 0), Vector3.new(width + 64, 18, length + 20), 12).Parent = propsFolder
		return
	end

	if z.ExitWidth then
		local style: ObitoLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = ObitoProps.ChamberSealGate(ObitoLayout.ToCFrame(orig, 0, deckY, z.MaxF, 0), {
			OpeningWidth = z.ExitWidth,
			WallLength = width + 4,
			Style = style,
			Label = getExitGateLabel(z),
			SubLabel = "SELLADA — Derrota a los enemigos",
			Locked = true,
		})
		exitGate.Name = "ExitSealGate"
		exitGate.Parent = structuresFolder
	end

	-- Monolitos flotantes en el vacío rodeando cada plataforma (OBITO1.jpg)
	if z.Shape == "Rect" then
		for _, side in ipairs({ -1, 1 }) do
			for i = 1, 4 do
				local lf = z.MinF + (i - 0.5) * (length / 4)
				local dist = width * 0.5 + rng:NextNumber(20, 48)
				ObitoProps.KamuiMonolith(
					ObitoLayout.ToCFrame(orig, side * dist, deckY - rng:NextNumber(4, 16), lf, 0),
					rng:NextNumber(16, 26),
					rng:NextNumber(42, 92),
					i % 2 == 0
				).Parent = propsFolder
			end
			ObitoProps.FloatingCube(ObitoLayout.ToCFrame(orig, side * (width * 0.5 + 34), deckY + rng:NextNumber(18, 42), midF, 0), rng:NextNumber(12, 20)).Parent = propsFolder
		end
		ObitoProps.KamuiVoidMist(ObitoLayout.ToCFrame(orig, 0, deckY - 14, midF, 0), Vector3.new(width + 110, 22, length + 40), 18).Parent = propsFolder
	end

	if preset == "O1_EntrySlab" then
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "ObitoSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = ObitoLayout.ToCFrame(orig, 0, deckY + 0.5, 18, 0)
			spawnLoc.Material = Enum.Material.Slate
			spawnLoc.Color = Palette.BlockTop
			spawnLoc.Parent = structuresFolder
		end

	elseif preset == "O2_PillarField" or preset == "O3_SuspendedBlocks" then
		for _, side in ipairs({ -1, 1 }) do
			local monolith = ObitoProps.PropMesh("44_broken_runic_monolith", ObitoLayout.ToCFrame(orig, side * 58, deckY, midF, side * 16), 18, nil, true)
			if monolith then monolith.Parent = propsFolder end
		end

	elseif preset == "O4_KamuiEdge" then
		for _, side in ipairs({ -1, 1 }) do
			ObitoProps.KamuiMonolith(ObitoLayout.ToCFrame(orig, side * 66, deckY + 24, z.MaxF - 26, 0), 14, 52, true).Parent = structuresFolder
		end

	elseif preset == "O5_ObitoBoss" then
		local r = z.Radius or ObitoLayout.BOSS_ARENA_RADIUS

		-- Gran plataforma octogonal/circular oscura y despejada (OBITO2.jpg)
		ObitoProps.KamuiPlatform(ObitoLayout.ToCFrame(orig, 0, deckY, midF, 0), r * 1.9, r * 1.9, 32).Parent = structuresFolder

		-- Anillo exterior de monolitos gigantes iluminados con borde violeta (OBITO2.jpg)
		local pillarCount = 16
		for i = 1, pillarCount do
			local ang = ((i - 0.5) / pillarCount) * math.pi * 2
			local px = math.sin(ang) * (r + 18)
			local pf = midF - math.cos(ang) * (r + 18)
			local isEntry = (pf < midF and math.abs(px) < 32)
			local isPortalRear = (pf > midF and math.abs(px) < 42)
			if not isEntry and not isPortalRear then
				ObitoProps.KamuiMonolith(
					ObitoLayout.ToCFrame(orig, px, deckY + rng:NextNumber(-8, 12), pf, 0),
					rng:NextNumber(18, 28),
					rng:NextNumber(64, 118),
					true
				).Parent = propsFolder
				if i % 2 == 0 then
					ObitoProps.FloatingCube(
						ObitoLayout.ToCFrame(orig, px * 1.15, deckY + rng:NextNumber(22, 56), pf, 0),
						rng:NextNumber(12, 22)
					).Parent = propsFolder
				end
			end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) con anillo de esquirlas flotantes detrás de Obito (OBITO3.jpg)
		local p = ObitoLayout.EXIT_PORTAL_LOCAL
		ObitoProps.MadaraExitPortal(
			ObitoLayout.ToCFrame(orig, p.X, deckY, p.F, 0),
			{
				Active = false,
				ArchHeight = 40,
				TargetLabel = "CAMPO DE GUERRA · MADARA",
				SubLabel = "SELLADO — Derrota a Obito",
			}
		).Parent = structuresFolder

		ObitoProps.KamuiVoidMist(ObitoLayout.ToCFrame(orig, 0, deckY - 16, midF, 0), Vector3.new(r * 2.4, 28, r * 2.4), 30).Parent = propsFolder
	end
end

function ObitoStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN
	local z = ObitoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en ObitoLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", ObitoLayout.ToWorld(orig, z.CenterX, ObitoLayout.DECK_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 68, z.MaxF - z.MinF))
	zoneModel.WorldPivot = ObitoLayout.ToCFrame(orig, z.CenterX, ObitoLayout.DECK_Y, z.CenterF, 0)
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

function ObitoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or ObitoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		ObitoLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		ObitoLayout.USE_HUNYUAN_MESHES = true
	end

	ObitoStage.Clear(orig)
	if shouldApplyLighting then
		ObitoStage.ApplyLighting()
	end

	local stage = Instance.new("Model")
	stage.Name = "ObitoStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(ObitoLayout.ZoneOrder) do
		ObitoStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function ObitoStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #ObitoStage.ROUND_ZONES)
	return ObitoStage.ROUND_ZONES[idx]
end

function ObitoStage.GetZoneDef(zoneId: string): ObitoLayout.ZoneDef?
	return ObitoLayout.Zones[zoneId]
end

function ObitoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN
	local z = ObitoLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 18 else 18
	return ObitoLayout.ToWorld(orig, 0, ObitoLayout.DECK_Y + 3, entryF)
end

function ObitoStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN
	local z = ObitoLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = ObitoLayout.EXIT_PORTAL_LOCAL
		return ObitoLayout.ToWorld(orig, p.X, ObitoLayout.DECK_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return ObitoLayout.ToWorld(orig, 0, ObitoLayout.DECK_Y + 4, z.MaxF - 2)
end

function ObitoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN
	local z = ObitoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en ObitoLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = ObitoLayout.ToWorld(orig, z.CenterX, ObitoLayout.DECK_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then ObitoStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function ObitoStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, ObitoStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function ObitoStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Obito_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or ObitoLayout.DEFAULT_ORIGIN
	local b = ObitoLayout.BOSS_SPAWN_LOCAL
	return ObitoLayout.ToWorld(orig, b.X, ObitoLayout.DECK_Y + 1, b.F)
end

function ObitoStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function ObitoStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Obito_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("MadaraExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function ObitoStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = ObitoStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("MadaraPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossObito" then Palette.PortalCrimson else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Palette.RimViolet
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

function ObitoStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

function ObitoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = ObitoStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalCrimson else Palette.PortalDormant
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
			light.Brightness = if active then 5.2 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 52 else 0
			if active then
				particles:Emit(34)
			end
		end

		local prompt = core:FindFirstChild("MadaraPortalPrompt")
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

	local trigger = portal:FindFirstChild("MadaraPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalCoreHot else Color3.fromRGB(210, 206, 224)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Obito"
			statusLbl.TextColor3 = if active then Palette.PortalCrimson else Color3.fromRGB(255, 146, 118)
		end
	end
end

function ObitoStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	ObitoStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			ObitoStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = ObitoStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("MadaraPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return ObitoStage
