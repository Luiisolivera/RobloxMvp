--!strict
-- Orquestador principal para construir el escenario de Kimimaro (Claro de Flores y Bosque de Huesos).
-- 4 cámaras previas de combate + 5.ª cámara (Altar del Helecho — Kimimaro).
-- Detrás de Kimimaro reposa el portal 3D hecho con Hunyuan (01_rift_portal_arch) abrazado por costillas óseas,
-- que permanece sellado mientras el minijefe vive y se activa con vórtice de arena dorada al derrotarlo.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local KimimaroProps = require(script.Parent:WaitForChild("KimimaroProps"))

local Palette = KimimaroLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?,
	CreateSpawnLocation: boolean?,
	UseHunyuanMeshes: boolean?,
}

local KimimaroStage = {}

KimimaroStage.ROUND_ZONES = KimimaroLayout.ChamberOrder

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
	local cf = KimimaroLayout.ToCFrame(origin, x, KimimaroLayout.GROUND_Y + 10, f, 0)
	local gate = makePart(Vector3.new(width, 20, 2.2), cf, {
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
	CollectionService:AddTag(gate, "KimimaroZoneGate")
	return gate
end

local function makeExitTrigger(origin: Vector3, z: KimimaroLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 24) - 1, 14, 7),
		KimimaroLayout.ToCFrame(origin, 0, KimimaroLayout.GROUND_Y + 7, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "KimimaroGateTrigger")
	return trigger
end

local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), KimimaroLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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
	workspace.Terrain:FillBlock(CFrame.new(KimimaroLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

-- Limpia el modelo KimimaroStage previo, sus efectos de iluminación y el Terrain por bloques
function KimimaroStage.Clear(origin: Vector3?)
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("KimimaroStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "KimimaroColorCorrection", "KimimaroBloom", "KimimaroSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("KimimaroClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	local tb = KimimaroLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

-- Aplica iluminación soleada de bosque limpio (KIMIMARO1–3.jpg)
function KimimaroStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 12.2
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.55
	Lighting.Ambient = Color3.fromRGB(114, 132, 106)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 172, 142)
	Lighting.ExposureCompensation = 0.08
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.28

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(196, 222, 236)
	atmosphere.Decay = Color3.fromRGB(156, 188, 172)
	atmosphere.Glare = 0.22
	atmosphere.Haze = 1.35

	local cc = Lighting:FindFirstChild("KimimaroColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "KimimaroColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.10
	cc.Contrast = 0.05
	cc.TintColor = Color3.fromRGB(246, 255, 244)

	local bloom = Lighting:FindFirstChild("KimimaroBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "KimimaroBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.45
	bloom.Size = 22
	bloom.Threshold = 1.35

	local clouds = workspace.Terrain:FindFirstChild("KimimaroClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "KimimaroClouds"
	end
	clouds.Cover = 0.36
	clouds.Density = 0.28
	clouds.Color = Color3.fromRGB(252, 252, 248)
	clouds.Parent = workspace.Terrain
end

function KimimaroStage.ApplyZoneLighting(zoneId: string)
	local profile = KimimaroLayout.ZoneLightingProfiles[zoneId]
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

	local clouds = workspace.Terrain:FindFirstChild("KimimaroClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye el suelo de pradera verde y los barrancos de tierra que flanquean el claro (KIMIMARO1.jpg)
function KimimaroStage.BuildTerrain(origin: Vector3?)
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Grass, Palette.MeadowGreen)
	terrain:SetMaterialColor(Enum.Material.Ground, Palette.DirtPath)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.CliffEarth)

	-- Base continua de pradera a lo largo de las 5 cámaras
	local chunk = 320
	for fStart = -160, 940, chunk do
		local fEnd = math.min(940, fStart + chunk)
		fillTerrainBlock(orig, -260, 260, -20, 0, fStart, fEnd, Enum.Material.Grass)
		task.wait()
	end

	-- Taludes de tierra y pasto a los costados de cada cámara (enmarcando el claro como en KIMIMARO1.jpg)
	for _, zoneId in ipairs(KimimaroLayout.ChamberOrder) do
		local z = KimimaroLayout.Zones[zoneId]
		local halfW = (z.MaxX - z.MinX) * 0.5
		if z.Shape == "Rect" then
			fillTerrainBlock(orig, -halfW - 42, -halfW - 4, 0, 10, z.MinF, z.MaxF, Enum.Material.Rock)
			fillTerrainBlock(orig, -halfW - 44, -halfW - 6, 8, 12, z.MinF, z.MaxF, Enum.Material.Grass)
			fillTerrainBlock(orig, halfW + 4, halfW + 42, 0, 10, z.MinF, z.MaxF, Enum.Material.Rock)
			fillTerrainBlock(orig, halfW + 6, halfW + 44, 8, 12, z.MinF, z.MaxF, Enum.Material.Grass)
		end
	end
	task.wait()
end

local function buildZoneBounds(orig: Vector3, z: KimimaroLayout.ZoneDef, boundsFolder: Folder)
	local groundY = KimimaroLayout.GROUND_Y
	local wallH = 58
	local wallY = groundY + 26
	local thick = 4

	if z.Shape == "Circle" and z.Radius then
		local r = z.Radius + thick * 0.5
		local segs = 24
		local stepAng = (math.pi * 2) / segs
		local segWidth = 2 * r * math.tan(stepAng * 0.5) + 1.5
		local entryHalf = (z.EntryWidth or 26) * 0.5

		for i = 1, segs do
			local ang = (i - 0.5) * stepAng
			local lx = math.sin(ang) * r
			local lf = z.CenterF - math.cos(ang) * r
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = KimimaroLayout.ToWorld(orig, lx, wallY, lf)
				makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i)).Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			makeBoundWall(
				KimimaroLayout.ToWorld(orig, side * 20, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(14, wallH, thick),
				0,
				if side == -1 then "EntryFlankLeft" else "EntryFlankRight"
			).Parent = boundsFolder
		end

		makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 26, z.Id, "Entry").Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(KimimaroLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(KimimaroLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(KimimaroLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(KimimaroLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(KimimaroLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(KimimaroLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(KimimaroLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(KimimaroLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(KimimaroLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

local function buildZoneMarkers(orig: Vector3, z: KimimaroLayout.ZoneDef, markersFolder: Folder)
	local groundY = KimimaroLayout.GROUND_Y
	makeMarker(orig, "ZoneCenter", z.CenterX, groundY, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		for i, offX in ipairs({ -6, -2, 2, 6 }) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), offX, groundY, 16, z.Id, "KimimaroPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or 76) - 18
		for i = 1, 4 do
			local ang = (i - 1) * (math.pi * 2 / 4) + 0.78
			local sx = z.CenterX + math.cos(ang) * (r * 0.72)
			local sf = z.CenterF + math.sin(ang) * (r * 0.72)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "KimimaroEnemySpawn").Parent = markersFolder
		end
		local b = KimimaroLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, groundY + KimimaroLayout.BOSS_MOUND_HEIGHT, b.F, z.Id, "KimimaroBossSpawn").Parent = markersFolder
		return
	end

	local rx = (z.MaxX - z.MinX) * 0.5 - 14
	local rf = (z.MaxF - z.MinF) * 0.5 - 16
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, groundY, sf, z.Id, "KimimaroEnemySpawn").Parent = markersFolder
	end
end

local function getExitGateLabel(z: KimimaroLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	if nextNum >= KimimaroLayout.TOTAL_CHAMBERS then
		return "ALTAR DEL HELECHO · KIMIMARO"
	end
	return string.format("CÁMARA %d · BOSQUE", nextNum)
end

local function populateZoneGeometry(
	orig: Vector3,
	z: KimimaroLayout.ZoneDef,
	structuresFolder: Folder,
	propsFolder: Folder,
	createSpawnLocation: boolean?
)
	local rng = Random.new(KimimaroLayout.SEED + (z.ChamberNumber or 0) * 37 + #z.Id * 13)
	local groundY = KimimaroLayout.GROUND_Y
	local midF = z.CenterF
	local width = z.MaxX - z.MinX
	local length = z.MaxF - z.MinF
	local preset = z.VisualPreset

	-- Sendero central de tierra orgánica + lajas pisadas
	if z.Shape == "Rect" then
		KimimaroProps.DirtTrailStrip(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), 16, length - 4).Parent = propsFolder
		KimimaroProps.SteppingStones(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), length - 10, if z.ZoneType == "Corridor" then 5 else 8, rng).Parent = propsFolder
	end

	-- Pasillos C1–C4
	if z.ZoneType == "Corridor" then
		if z.Id == "Kimimaro_C4" then
			-- Avenida icónica de costillas óseas curvas fiel a KIMIMARO2.jpg
			for _, lf in ipairs({ z.MinF + 10, midF, z.MaxF - 10 }) do
				KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, lf, 0), z.MaxX + 2, 34).Parent = structuresFolder
				KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, -z.MaxX - 1, groundY, lf + 2, 0), 1.3, rng).Parent = propsFolder
				KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, z.MaxX + 1, groundY, lf - 2, 0), 1.3, rng).Parent = propsFolder
			end
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, -9, groundY, midF - 12, 0), 6.0, 9, rng).Parent = propsFolder
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 9, groundY, midF + 12, 0), 6.0, 9, rng).Parent = propsFolder
			KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, -11, groundY, midF + 8, 0), 4, rng).Parent = propsFolder
			KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, 11, groundY, midF - 8, 0), 4, rng).Parent = propsFolder
			-- Árboles enmarcando el corredor (doble hilera para dar profundidad)
			for _, side in ipairs({ -1, 1 }) do
				KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 18), groundY, midF - 12, rng:NextNumber(0, 360)), 1.25, rng).Parent = propsFolder
				KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 22), groundY, midF + 14, rng:NextNumber(0, 360)), 1.35, rng).Parent = propsFolder
			end
			KimimaroProps.ForestPollenVolume(KimimaroLayout.ToCFrame(orig, 0, groundY + 9, midF, 0), Vector3.new(38, 12, length + 8), 14).Parent = propsFolder
		else
			for _, side in ipairs({ -1, 1 }) do
				KimimaroProps.ForestTree(KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 16), groundY, midF - 6, rng:NextNumber(0, 360)), 1.15, rng).Parent = propsFolder
				KimimaroProps.BoneSpire(KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 2), groundY, midF, 0), 15, side * -18, 2.6).Parent = propsFolder
				KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, side * (z.MaxX - 1.5), groundY, midF - 8, 0), 1.15, rng).Parent = propsFolder
				KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, side * (z.MaxX - 1.5), groundY, midF + 10, 0), 1.05, rng).Parent = propsFolder
				KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 2), groundY, midF + 12, rng:NextNumber(0, 360)), 0.85, rng).Parent = propsFolder
				local bush = KimimaroProps.PropMesh("22_stylized_bush", KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 3), groundY, midF - 12, rng:NextNumber(0, 360)), 4.6)
				if bush then bush.Parent = propsFolder end
				if z.Id == "Kimimaro_C2" then
					local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, side * (z.MaxX + 4), groundY, midF + 10, 0), 18)
					if bamboo then bamboo.Parent = propsFolder end
				end
			end
			KimimaroProps.ForestPollenVolume(KimimaroLayout.ToCFrame(orig, 0, groundY + 7, midF, 0), Vector3.new(32, 10, length), 9).Parent = propsFolder
		end
		return
	end

	-- Puerta corrediza de piedra musgosa y hueso en cámaras 1–4
	if z.ExitWidth then
		local style: KimimaroLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = KimimaroProps.ChamberSealGate(KimimaroLayout.ToCFrame(orig, 0, groundY, z.MaxF, 0), {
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

	-- Riqueza viva compartida en todas las cámaras rectangulares (bosque doble, arbustos, hierba, enredaderas y polen)
	if z.Shape == "Rect" then
		for _, lf in ipairs({ z.MinF + 18, midF, z.MaxF - 18 }) do
			for _, side in ipairs({ -1, 1 }) do
				-- Hilera interior de árboles sobre el talud
				KimimaroProps.ForestTree(
					KimimaroLayout.ToCFrame(orig, side * (width * 0.5 + 16), groundY + 10, lf + rng:NextNumber(-5, 5), rng:NextNumber(0, 360)),
					rng:NextNumber(1.15, 1.45),
					rng
				).Parent = propsFolder
				-- Segunda hilera exterior para dar profundidad de bosque espeso
				KimimaroProps.ForestTree(
					KimimaroLayout.ToCFrame(orig, side * (width * 0.5 + 34), groundY + 10, lf + rng:NextNumber(-10, 10), rng:NextNumber(0, 360)),
					rng:NextNumber(1.3, 1.65),
					rng
				).Parent = propsFolder
				-- Enredaderas colgantes sobre los taludes laterales de tierra
				KimimaroProps.HangingVines(
					KimimaroLayout.ToCFrame(orig, side * (width * 0.5 + 4), groundY + 10, lf, if side == -1 then 90 else -90),
					16,
					8.5,
					rng
				).Parent = propsFolder
				-- Arbustos y rocas musgosas al pie de los taludes
				local edgeBush = KimimaroProps.PropMesh("22_stylized_bush", KimimaroLayout.ToCFrame(orig, side * (width * 0.5 - 4), groundY, lf + rng:NextNumber(-8, 8), rng:NextNumber(0, 360)), rng:NextNumber(4.4, 5.8))
				if edgeBush then edgeBush.Parent = propsFolder end
				KimimaroProps.MossyBoulderCluster(
					KimimaroLayout.ToCFrame(orig, side * (width * 0.5 - 5), groundY, lf + rng:NextNumber(-6, 6), rng:NextNumber(0, 360)),
					rng:NextNumber(0.85, 1.2),
					rng
				).Parent = propsFolder
			end
		end

		-- Matas de hierba, flores y astillas óseas repartidas por los flancos (dejando el carril central limpio)
		for i = 1, 14 do
			local side = if i % 2 == 0 then 1 else -1
			local gx = side * rng:NextNumber(12, width * 0.5 - 7)
			local gf = rng:NextNumber(z.MinF + 14, z.MaxF - 14)
			KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gx, groundY, gf, rng:NextNumber(0, 360)), rng:NextNumber(0.95, 1.45), rng).Parent = propsFolder
		end
		for i = 1, 4 do
			local side = if i % 2 == 0 then 1 else -1
			local mx = side * rng:NextNumber(width * 0.5 - 16, width * 0.5 - 8)
			local mf = rng:NextNumber(z.MinF + 18, z.MaxF - 18)
			KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, mx, groundY, mf, rng:NextNumber(0, 360)), rng:NextNumber(0.85, 1.2), rng).Parent = propsFolder
		end

		-- Polen flotante y hojas verdes suaves para dar vida y movimiento a cada cámara
		KimimaroProps.ForestPollenVolume(KimimaroLayout.ToCFrame(orig, 0, groundY + 10, midF, 0), Vector3.new(width - 8, 14, length - 12), 18).Parent = propsFolder
	end

	if preset == "K1_Meadow" then
		-- Claro florido de entrada con colmillos de hueso en ambos lados (KIMIMARO1.jpg)
		if createSpawnLocation then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "KimimaroSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = KimimaroLayout.ToCFrame(orig, 0, groundY + 0.5, 16, 0)
			spawnLoc.Material = Enum.Material.Ground
			spawnLoc.Color = Palette.DirtPath
			spawnLoc.Parent = structuresFolder
		end

		for _, pt in ipairs({
			{ -46, 22, 1.15 }, { 46, 24, 1.10 },
			{ -48, 60, 1.20 }, { 48, 62, 1.25 },
			{ -42, 92, 0.95 }, { 42, 90, 1.00 },
		}) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, pt[1], groundY, pt[2], rng:NextNumber(-20, 20)), pt[3], rng).Parent = propsFolder
			KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, pt[1] * 0.85, groundY, pt[2], 0), 3, rng).Parent = propsFolder
		end

		for _, fp in ipairs({
			{ -22, 24 }, { 20, 32 }, { -18, 66 }, { 26, 74 }, { -26, 88 }, { 16, 94 }, { -32, 48 }, { 32, 52 },
		}) do
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, fp[1], groundY, fp[2], 0), 7.5, 10, rng).Parent = propsFolder
		end

		local log1 = KimimaroProps.PropMesh("24_fallen_log", KimimaroLayout.ToCFrame(orig, -32, groundY, 76, 28), 4.0, nil, true)
		if log1 then log1.Parent = propsFolder end
		local bambooR = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, 40, groundY, 78, -18), 16)
		if bambooR then bambooR.Parent = propsFolder end
		local bushL = KimimaroProps.PropMesh("22_stylized_bush", KimimaroLayout.ToCFrame(orig, -34, groundY, 36, 0), 5.0)
		if bushL then bushL.Parent = propsFolder end
		local bushR = KimimaroProps.PropMesh("22_stylized_bush", KimimaroLayout.ToCFrame(orig, 34, groundY, 44, 120), 5.0)
		if bushR then bushR.Parent = propsFolder end

	elseif preset == "K2_Fangs" then
		for _, pt in ipairs({
			{ -48, midF - 28, 1.2 }, { 48, midF - 24, 1.15 },
			{ -34, midF + 18, 1.05 }, { 36, midF + 22, 1.3 },
		}) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, pt[1], groundY, pt[2], rng:NextNumber(0, 360)), pt[3], rng).Parent = propsFolder
		end
		local log = KimimaroProps.PropMesh("24_fallen_log", KimimaroLayout.ToCFrame(orig, -26, groundY, midF - 14, 34), 4.5, nil, true)
		if log then log.Parent = propsFolder end
		local stump = KimimaroProps.PropMesh("50_tree_stump", KimimaroLayout.ToCFrame(orig, 26, groundY, midF - 10, 0), 3.8, nil, true)
		if stump then stump.Parent = propsFolder end
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 0, groundY, midF, 0), 10, 10, rng).Parent = propsFolder

	elseif preset == "K3_Sanctuary" then
		local shrine = KimimaroProps.PropMesh("40_stone_shrine_statue", KimimaroLayout.ToCFrame(orig, -40, groundY, midF, 90), 11.5, nil, true)
		if shrine then shrine.Parent = propsFolder end
		local lanternR = KimimaroProps.PropMesh("43_stone_lantern_toro", KimimaroLayout.ToCFrame(orig, 38, groundY, midF - 18, 0), 8.2)
		if lanternR then lanternR.Parent = propsFolder end
		local uprooted = KimimaroProps.PropMesh("23_fallen_uprooted_tree", KimimaroLayout.ToCFrame(orig, 34, groundY, midF + 26, -32), 7.5)
		if uprooted then uprooted.Parent = propsFolder end
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, -76, groundY + 8, midF + 24, 15), 54).Parent = propsFolder
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, 76, groundY + 8, midF + 28, -15), 50).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, -18, groundY, midF - 24, 0), 8, 9, rng).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 18, groundY, midF + 18, 0), 8, 9, rng).Parent = propsFolder

	elseif preset == "K4_Ossuary" then
		-- Costillas gigantes preparando la vista hacia la avenida C4 y Kimimaro (KIMIMARO2.jpg)
		KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, z.MinF + 26, 0), width * 0.44, 34).Parent = structuresFolder
		KimimaroProps.RibcageArchPair(KimimaroLayout.ToCFrame(orig, 0, groundY, z.MaxF - 26, 0), width * 0.44, 36).Parent = structuresFolder
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, -68, groundY + 8, midF, 8), 58).Parent = propsFolder
		KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, 68, groundY + 8, midF, -8), 58).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, -22, groundY, midF, 0), 8.5, 8, rng).Parent = propsFolder
		KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, 22, groundY, midF, 0), 8.5, 8, rng).Parent = propsFolder

	elseif preset == "K5_KimimaroBoss" then
		local r = z.Radius or 76
		-- Montículo elevado musgoso donde aparece Kimimaro (KIMIMARO2.jpg)
		local b = KimimaroLayout.BOSS_SPAWN_LOCAL
		KimimaroProps.MossyEarthMound(
			KimimaroLayout.ToCFrame(orig, b.X, groundY, b.F, 0),
			15.5,
			KimimaroLayout.BOSS_MOUND_HEIGHT
		).Parent = structuresFolder

		-- Anillo de árboles (doble hilera densa) y fémures gigantes sobre el horizonte circular (KIMIMARO2.jpg)
		local treeCount = 16
		for i = 1, treeCount do
			local ang = ((i - 0.5) / treeCount) * math.pi * 2
			local tx = math.sin(ang) * (r + 14)
			local tf = midF - math.cos(ang) * (r + 14)
			if not (tf < midF and math.abs(tx) < 20) then
				KimimaroProps.ForestTree(
					KimimaroLayout.ToCFrame(orig, tx, groundY, tf, math.deg(ang)),
					rng:NextNumber(1.2, 1.55),
					rng
				).Parent = propsFolder
				-- Segunda corona de arbustos y rocas musgosas en la base de los árboles
				local bx = math.sin(ang) * (r + 4)
				local bf = midF - math.cos(ang) * (r + 4)
				local rimBush = KimimaroProps.PropMesh("22_stylized_bush", KimimaroLayout.ToCFrame(orig, bx, groundY, bf, math.deg(ang)), rng:NextNumber(4.8, 6.2))
				if rimBush then rimBush.Parent = propsFolder end
			end
		end

		-- Anillo vivo de matas de hierba, rocas, flores y astillas alrededor del montículo de Kimimaro
		for i = 1, 20 do
			local ang = (i / 20) * math.pi * 2
			local dist = rng:NextNumber(24, r - 8)
			local gx = math.sin(ang) * dist
			local gf = midF - math.cos(ang) * dist
			-- Mantener despejado el corredor frontal que lleva al montículo de Kimimaro
			local onFrontPath = (gf < midF and math.abs(gx) < 13)
			if not onFrontPath then
				KimimaroProps.GrassTuft(KimimaroLayout.ToCFrame(orig, gx, groundY, gf, rng:NextNumber(0, 360)), rng:NextNumber(1.0, 1.55), rng).Parent = propsFolder
				if i % 3 == 0 then
					KimimaroProps.BrokenBoneShards(KimimaroLayout.ToCFrame(orig, gx, groundY, gf, 0), 3, rng).Parent = propsFolder
				end
				if i % 4 == 0 then
					KimimaroProps.MossyBoulderCluster(KimimaroLayout.ToCFrame(orig, gx, groundY, gf, rng:NextNumber(0, 360)), rng:NextNumber(0.85, 1.15), rng).Parent = propsFolder
				end
			end
		end
		for i = 1, 4 do
			local ang = (i / 4) * math.pi * 2 + 0.4
			local mx = math.sin(ang) * 28
			local mf = midF - math.cos(ang) * 28
			KimimaroProps.MushroomCluster(KimimaroLayout.ToCFrame(orig, mx, groundY, mf, 0), 1.1, rng).Parent = propsFolder
		end
		KimimaroProps.SteppingStones(KimimaroLayout.ToCFrame(orig, 0, groundY, midF - 38, 0), 36, 7, rng).Parent = propsFolder
		KimimaroProps.ForestPollenVolume(KimimaroLayout.ToCFrame(orig, 0, groundY + 12, midF, 0), Vector3.new(r * 1.6, 18, r * 1.6), 28).Parent = propsFolder

		for _, fPt in ipairs({
			{ -54, midF + 44, 62 }, { 54, midF + 44, 62 },
			{ -68, midF - 8, 54 }, { 68, midF - 8, 54 },
		}) do
			KimimaroProps.GiantFemurPillar(KimimaroLayout.ToCFrame(orig, fPt[1], groundY, fPt[2], rng:NextNumber(-18, 18)), fPt[3]).Parent = propsFolder
		end

		-- Racimos de huesos laterales y flores multicolores por la pradera
		for _, side in ipairs({ -1, 1 }) do
			KimimaroProps.BoneCluster(KimimaroLayout.ToCFrame(orig, side * 46, groundY, midF - 14, side * 24), 1.25, rng).Parent = propsFolder
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, side * 26, groundY, midF - 24, 0), 9.5, 12, rng).Parent = propsFolder
			KimimaroProps.FlowerPatch(KimimaroLayout.ToCFrame(orig, side * 28, groundY, midF + 18, 0), 9.0, 11, rng).Parent = propsFolder
			local bamboo = KimimaroProps.PropMesh("51_bamboo_cluster", KimimaroLayout.ToCFrame(orig, side * 58, groundY, midF + 26, side * -20), 20)
			if bamboo then bamboo.Parent = propsFolder end
		end

		-- Portal 3D de Hunyuan (01_rift_portal_arch) envuelto en costillas óseas DETRÁS de Kimimaro (KIMIMARO3.jpg)
		-- Inicia SELLADO/APAGADO hasta que Kimimaro sea derrotado.
		local p = KimimaroLayout.EXIT_PORTAL_LOCAL
		local exitPortal = KimimaroProps.GaaraExitPortal(
			KimimaroLayout.ToCFrame(orig, p.X, groundY, p.F, 0),
			{
				Active = false,
				ArchHeight = 32,
				TargetLabel = "ARENA DE GAARA",
				SubLabel = "SELLADO — Derrota a Kimimaro",
			}
		)
		exitPortal.Parent = structuresFolder
	end
end

function KimimaroStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en KimimaroLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	zoneModel:SetAttribute("BoundsCenter", KimimaroLayout.ToWorld(orig, z.CenterX, KimimaroLayout.GROUND_Y, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 60, z.MaxF - z.MinF))
	zoneModel.WorldPivot = KimimaroLayout.ToCFrame(orig, z.CenterX, KimimaroLayout.GROUND_Y, z.CenterF, 0)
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

function KimimaroStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or KimimaroLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseHunyuanMeshes ~= nil then
		KimimaroLayout.USE_HUNYUAN_MESHES = options.UseHunyuanMeshes
	else
		KimimaroLayout.USE_HUNYUAN_MESHES = true
	end

	KimimaroStage.Clear(orig)
	if shouldApplyLighting then
		KimimaroStage.ApplyLighting()
	end
	KimimaroStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "KimimaroStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(KimimaroLayout.ZoneOrder) do
		KimimaroStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

function KimimaroStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #KimimaroStage.ROUND_ZONES)
	return KimimaroStage.ROUND_ZONES[idx]
end

function KimimaroStage.GetZoneDef(zoneId: string): KimimaroLayout.ZoneDef?
	return KimimaroLayout.Zones[zoneId]
end

function KimimaroStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 16 else 16
	return KimimaroLayout.ToWorld(orig, 0, KimimaroLayout.GROUND_Y + 3, entryF)
end

function KimimaroStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = KimimaroLayout.EXIT_PORTAL_LOCAL
		return KimimaroLayout.ToWorld(orig, p.X, KimimaroLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return KimimaroLayout.ToWorld(orig, 0, KimimaroLayout.GROUND_Y + 4, z.MaxF - 2)
end

function KimimaroStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local z = KimimaroLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en KimimaroLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = KimimaroLayout.ToWorld(orig, z.CenterX, KimimaroLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then KimimaroStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

function KimimaroStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, KimimaroStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

function KimimaroStage.GetBossSpawn(stage: Model, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild("Kimimaro_Z5")
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	local orig = origin or KimimaroLayout.DEFAULT_ORIGIN
	local b = KimimaroLayout.BOSS_SPAWN_LOCAL
	return KimimaroLayout.ToWorld(orig, b.X, KimimaroLayout.GROUND_Y + KimimaroLayout.BOSS_MOUND_HEIGHT + 1, b.F)
end

function KimimaroStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function KimimaroStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Kimimaro_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("GaaraExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function KimimaroStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = KimimaroStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("GaaraPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local activeColor = if locked then Palette.SealSealed else (if style == "BossKimimaro" then Palette.PortalGold else Palette.SealOpen)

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
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 146, 118) else Color3.fromRGB(160, 248, 178)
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

function KimimaroStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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

-- Activa o desactiva el portal 3D hacia la Arena de Gaara detrás de Kimimaro.
function KimimaroStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = KimimaroStage.GetExitPortal(stage)
	if not portal then
		return
	end
	portal:SetAttribute("Active", active)

	local core = portal:FindFirstChild("PortalCore")
	if core and core:IsA("BasePart") then
		local targetColor = if active then Palette.PortalGold else Palette.PortalDormant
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
			light.Brightness = if active then 4.8 else 0
		end

		local particles = core:FindFirstChild("PortalVortexParticles")
		if particles and particles:IsA("ParticleEmitter") then
			particles.Rate = if active then 48 else 0
			if active then
				particles:Emit(30)
			end
		end

		local prompt = core:FindFirstChild("GaaraPortalPrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = active
		end
	end

	local ring = portal:FindFirstChild("PortalEnergyRing")
	if ring and ring:IsA("BasePart") then
		local targetT = if active then 0.52 else 1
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

	local trigger = portal:FindFirstChild("GaaraPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalCoreLight else Color3.fromRGB(204, 206, 198)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Kimimaro"
			statusLbl.TextColor3 = if active then Palette.PortalGold else Color3.fromRGB(255, 146, 118)
		end
	end
end

-- Enlaza automáticamente la derrota del modelo de Kimimaro con la activación del portal 3D hacia Gaara.
function KimimaroStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	KimimaroStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			KimimaroStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = KimimaroStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("GaaraPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

return KimimaroStage
