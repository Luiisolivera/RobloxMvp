--!strict
-- Orquestador principal para construir el escenario de Naruto en formato Hades I (14 cámaras).
-- Reutiliza el terreno procedural de Konoha (sin mallas de Blender por ahora),
-- separa cada cámara con puertas ninja corredizas con sello Fuinjutsu que solo se abren al eliminar enemigos,
-- deja las cámaras de eventos vacías por el momento y ubica a Boss Pain en el cráter de la Cámara 14.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ServerStorage = game:GetService("ServerStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local NarutoProps = require(script.Parent:WaitForChild("NarutoProps"))

local Palette = NarutoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?, -- por defecto true en uso autónomo; GameServer pasa false y alterna al entrar/salir
	CreateSpawnLocation: boolean?, -- por defecto false para no chocar con LobbySpawn (Neutral = true)
	UseBlenderLandmarks: boolean?, -- por defecto false según indicación actual
}

local NarutoStage = {}

-- Orden de las 14 cámaras del recorrido estilo Hades I (Cámara 14 = Boss Pain)
NarutoStage.ROUND_ZONES = NarutoLayout.ChamberOrder

-- Tokens de animación para evitar que un tween viejo pise el estado más reciente de una puerta
local gateAnimTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Crea una parte anclada genérica sin asignarle Parent todavía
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

-- Crea un muro invisible de contención física (solo colisión)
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

-- Crea un bloqueador lógico invisible en la boca de entrada o salida de una cámara
local function makeZoneGate(origin: Vector3, x: number, f: number, width: number, zoneId: string, role: string): Part
	local cf = NarutoLayout.ToCFrame(origin, x, 10, f, 0)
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
	CollectionService:AddTag(gate, "NarutoZoneGate")
	return gate
end

-- Crea un trigger invisible tras el umbral de la puerta para avanzar al cruzar físicamente
local function makeExitTrigger(origin: Vector3, z: NarutoLayout.ZoneDef): Part
	local nextChamber = (z.ChamberNumber or 1) + 1
	local trigger = makePart(
		Vector3.new((z.ExitWidth or 24) - 1, 14, 7),
		NarutoLayout.ToCFrame(origin, 0, 7, z.MaxF + 4.5, 0),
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
	CollectionService:AddTag(trigger, "NarutoGateTrigger")
	return trigger
end

-- Crea un marcador invisible para spawns o centro de zona
local function makeMarker(origin: Vector3, name: string, x: number, y: number, f: number, zoneId: string, tagName: string?): Part
	local marker = makePart(Vector3.new(2, 0.5, 2), NarutoLayout.ToCFrame(origin, x, y + 0.25, f, 0), {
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

-- Rellena un bloque de terreno definido en coordenadas locales (x, y, f)
local function fillTerrainBlock(origin: Vector3, xMin: number, xMax: number, yMin: number, yMax: number, fMin: number, fMax: number, mat: Enum.Material)
	local cx = (xMin + xMax) * 0.5
	local cy = (yMin + yMax) * 0.5
	local cf = (fMin + fMax) * 0.5
	local size = Vector3.new(math.abs(xMax - xMin), math.abs(yMax - yMin), math.abs(fMax - fMin))
	workspace.Terrain:FillBlock(CFrame.new(NarutoLayout.ToWorld(origin, cx, cy, cf)), size, mat)
end

-- Reemplaza un material por otro en una caja local alineada a grilla de 4 studs
local function replaceTerrainMaterial(origin: Vector3, xMin: number, xMax: number, yMin: number, yMax: number, fMin: number, fMax: number, src: Enum.Material, dst: Enum.Material)
	local p1 = NarutoLayout.ToWorld(origin, xMin, yMin, fMax)
	local p2 = NarutoLayout.ToWorld(origin, xMax, yMax, fMin)
	local minV = Vector3.new(math.min(p1.X, p2.X), math.min(p1.Y, p2.Y), math.min(p1.Z, p2.Z))
	local maxV = Vector3.new(math.max(p1.X, p2.X), math.max(p1.Y, p2.Y), math.max(p1.Z, p2.Z))
	local region = Region3.new(minV, maxV):ExpandToGrid(4)
	workspace.Terrain:ReplaceMaterial(region, 4, src, dst)
end

-- Limpia únicamente el modelo NarutoStage previo, sus efectos de iluminación y el terreno por bloques
function NarutoStage.Clear(origin: Vector3?)
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local existing = workspace:FindFirstChild("NarutoStage")
	if existing then
		existing:Destroy()
	end

	for _, effectName in ipairs({ "NarutoColorCorrection", "NarutoBloom", "NarutoSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end

	local existingClouds = workspace.Terrain:FindFirstChild("NarutoClouds")
	if existingClouds then
		existingClouds:Destroy()
	end

	-- Limpiar en franjas a lo largo de F para no congelar Studio
	local tb = NarutoLayout.TerrainBounds
	local chunkSize = 360
	for fStart = tb.MinF, tb.MaxF, chunkSize do
		local fEnd = math.min(tb.MaxF, fStart + chunkSize)
		fillTerrainBlock(orig, tb.MinX, tb.MaxX, tb.MinY, tb.MaxY, fStart, fEnd, Enum.Material.Air)
		task.wait()
	end
end

-- Aplica iluminación cálida de atardecer en Konoha y atmósfera volumétrica
function NarutoStage.ApplyLighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft
	end)

	Lighting.ClockTime = 17.2
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(118, 100, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(158, 136, 108)
	Lighting.ExposureCompensation = 0.1
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.3

	-- Sky exacto del mapa de Acevedo para mantener la atmósfera de atardecer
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
	sky.SunAngularSize = 11

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(240, 205, 150)
	atmosphere.Decay = Color3.fromRGB(205, 150, 105)
	atmosphere.Glare = 0.4
	atmosphere.Haze = 1.6

	local cc = Lighting:FindFirstChild("NarutoColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "NarutoColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.12
	cc.Contrast = 0.05
	cc.TintColor = Color3.fromRGB(255, 245, 230)

	local bloom = Lighting:FindFirstChild("NarutoBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "NarutoBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.6

	local sunRays = Lighting:FindFirstChild("NarutoSunRays") :: SunRaysEffect?
	if not sunRays then
		sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "NarutoSunRays"
		sunRays.Parent = Lighting
	end
	sunRays.Intensity = 0.06

	local clouds = workspace.Terrain:FindFirstChild("NarutoClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "NarutoClouds"
	end
	clouds.Cover = 0.42
	clouds.Density = 0.35
	clouds.Color = Color3.fromRGB(255, 232, 198)
	clouds.Parent = workspace.Terrain
end

-- Ajusta atmósfera e iluminación puntual si un controlador solicita el perfil propio de una cámara
function NarutoStage.ApplyZoneLighting(zoneId: string)
	local profile = NarutoLayout.ZoneLightingProfiles[zoneId]
	if not profile then
		return
	end

	Lighting.ClockTime = profile.ClockTime
	Lighting.Brightness = profile.Brightness
	Lighting.Ambient = profile.Ambient
	Lighting.OutdoorAmbient = profile.OutdoorAmbient

	-- Sky exacto del mapa de Acevedo para mantener la atmósfera de atardecer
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
	sky.SunAngularSize = 11

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = profile.AtmosphereDensity
		atmosphere.Color = profile.FogColor
	end

	local clouds = workspace.Terrain:FindFirstChild("NarutoClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye el terreno base reutilizando los materiales de Konoha para las 14 cámaras y 13 pasillos
function NarutoStage.BuildTerrain(origin: Vector3?)
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Ground, Palette.Dirt)
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.Grass)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.Rock)
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(215, 185, 135))

	-- 1. Base continua de pasto a lo largo de las 5 cámaras (por franjas para no congelar)
	local baseChunk = 340
	for fStart = -160, 1340, baseChunk do
		local fEnd = math.min(1340, fStart + baseChunk)
		fillTerrainBlock(orig, -320, 320, -24, 0, fStart, fEnd, Enum.Material.Grass)
		task.wait()
	end

	-- Colinas bajas de cierre detrás de Cámara 1 y al flanco izquierdo
	fillTerrainBlock(orig, -240, -135, 0, 16, -150, 130, Enum.Material.Grass)
	fillTerrainBlock(orig, -240, -160, 16, 30, -150, 130, Enum.Material.Rock)
	fillTerrainBlock(orig, -140, 180, 0, 12, -160, -90, Enum.Material.Grass)
	fillTerrainBlock(orig, -160, 140, 12, 20, -160, -115, Enum.Material.Grass)
	task.wait()

	-- 2. Suelo de tierra jugable para las 14 cámaras y los 13 pasillos
	for idx, zoneId in ipairs(NarutoLayout.ZoneOrder) do
		local z = NarutoLayout.Zones[zoneId]
		if z.Shape == "Circle" and z.Radius then
			local center = NarutoLayout.ToWorld(orig, z.CenterX, -12, z.CenterF)
			terrain:FillCylinder(CFrame.new(center), 24, z.Radius + 6, Enum.Material.Ground)
		elseif z.ZoneType == "Event" then
			-- Las cámaras de eventos usan suelo de piedra/tierra limpio y despejado
			fillTerrainBlock(orig, z.MinX, z.MaxX, -24, 0, z.MinF, z.MaxF, Enum.Material.Slate)
			fillTerrainBlock(orig, z.MinX + 4, z.MaxX - 4, -4, 0, z.MinF + 4, z.MaxF - 4, Enum.Material.Ground)
		else
			fillTerrainBlock(orig, z.MinX, z.MaxX, -24, 0, z.MinF, z.MaxF, Enum.Material.Ground)
		end
		if idx % 6 == 0 then
			task.wait()
		end
	end
	task.wait()

	-- 3. Terrazas y detalles esculpidos reutilizados en sus cámaras correspondientes
	local z1 = NarutoLayout.Zones.Naruto_Z1
	fillTerrainBlock(orig, -150, -88, 0, 8, -20, z1.MaxF, Enum.Material.Grass)
	fillTerrainBlock(orig, 88, 150, 0, 8, -20, z1.MaxF, Enum.Material.Grass)
	fillTerrainBlock(orig, -92, -87, 0, 4, -15, z1.MaxF, Enum.Material.Rock)
	fillTerrainBlock(orig, 87, 92, 0, 4, -15, z1.MaxF, Enum.Material.Rock)
	task.wait()

	local z2 = NarutoLayout.Zones.Naruto_Z2
	fillTerrainBlock(orig, -88, -72, -4, 0, z2.MinF, z2.MinF + 28, Enum.Material.Grass)
	fillTerrainBlock(orig, 72, 88, -4, 0, z2.MinF, z2.MinF + 28, Enum.Material.Grass)
	terrain:FillBall(NarutoLayout.ToWorld(orig, -18, -2.5, z2.MinF + 38), 4.8, Enum.Material.Air)

	-- 4. Monte Hokage procedural solo si no se usa el landmark 3D HokageMountainMesh (evita doble montaña)
	if not NarutoLayout.USE_BLENDER_LANDMARKS then
		local z3 = NarutoLayout.Zones.Naruto_Z3
		fillTerrainBlock(orig, -260, -180, 0, 34, z3.MinF - 40, z3.MaxF + 40, Enum.Material.Rock)
		fillTerrainBlock(orig, -254, -190, 34, 66, z3.MinF - 20, z3.MaxF + 20, Enum.Material.Rock)
		fillTerrainBlock(orig, -246, -198, 66, 92, z3.MinF, z3.MaxF, Enum.Material.Rock)
		for i = 1, 4 do
			local faceF = z3.MinF + 18 + (i - 1) * 34
			terrain:FillBall(NarutoLayout.ToWorld(orig, -188, 54, faceF), 14, Enum.Material.Rock)
			terrain:FillBall(NarutoLayout.ToWorld(orig, -176, 58, faceF), 7, Enum.Material.Rock)
			terrain:FillBall(NarutoLayout.ToWorld(orig, -178, 68, faceF), 9, Enum.Material.Rock)
		end
		task.wait()
	end

	-- 5. Terrazas rocosas y zanjas de Campo Devastado (Cámara 4)
	local z4 = NarutoLayout.Zones.Naruto_Z4
	fillTerrainBlock(orig, -112, -88, 0, 8, z4.MinF, z4.MaxF, Enum.Material.Rock)
	fillTerrainBlock(orig, 88, 112, 0, 8, z4.MinF, z4.MaxF, Enum.Material.Rock)
	fillTerrainBlock(orig, -134, -112, 0, 16, z4.MinF, z4.MaxF, Enum.Material.Rock)
	fillTerrainBlock(orig, 112, 134, 0, 16, z4.MinF, z4.MaxF, Enum.Material.Rock)
	replaceTerrainMaterial(orig, -138, 138, 4, 8, z4.MinF - 4, z4.MaxF + 4, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -138, 138, 12, 16, z4.MinF - 4, z4.MaxF + 4, Enum.Material.Rock, Enum.Material.Ground)
	terrain:FillBlock(NarutoLayout.ToCFrame(orig, -32, -2, z4.MinF + 40, 18), Vector3.new(24, 4.5, 6), Enum.Material.Air)
	terrain:FillBlock(NarutoLayout.ToCFrame(orig, 32, -1.8, z4.MinF + 92, -20), Vector3.new(22, 4.0, 5), Enum.Material.Air)
	task.wait()

	-- 6. Cañón del pasaje C4 hacia el Cráter de Pain (desplazado para no enterrar ExitSealGate de Z4)
	local c4 = NarutoLayout.Zones.Naruto_C4
	fillTerrainBlock(orig, -76, -28, 0, 20, c4.MinF + 14, c4.MaxF - 6, Enum.Material.Rock)
	fillTerrainBlock(orig, 28, 76, 0, 18, c4.MinF + 14, c4.MaxF - 6, Enum.Material.Rock)
	task.wait()

	-- 7. Cráter gigante ampliado de Boss Pain (Cámara 5, Radio 156) en tres terrazas talladas
	local z5 = NarutoLayout.Zones.Naruto_Z5
	local r5 = z5.Radius or NarutoLayout.BOSS_ARENA_RADIUS
	fillTerrainBlock(orig, -280, 280, 0, 36, z5.MinF - 10, z5.MaxF + 85, Enum.Material.Rock)
	task.wait()

	local craterCenter = NarutoLayout.ToWorld(orig, 0, 0, z5.CenterF)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 31, 0)), 20, r5 + 42, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 25, 0)), 32, r5 + 20, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 20, 0)), 42, r5 + 2, Enum.Material.Air)
	task.wait()

	-- Despejar ligeramente el borde cercano-derecho del cráter para vista isométrica limpia
	fillTerrainBlock(orig, 15, 220, 8, 42, z5.MinF - 10, z5.MinF + 80, Enum.Material.Air)

	replaceTerrainMaterial(orig, -280, 280, 6, 10, z5.MinF - 12, z5.MaxF + 88, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -280, 280, 18, 22, z5.MinF - 12, z5.MaxF + 88, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -280, 280, 32, 36, z5.MinF - 12, z5.MaxF + 88, Enum.Material.Rock, Enum.Material.Ground)

	-- Abrir entrada desde C4 hacia el cráter
	fillTerrainBlock(orig, -24, 24, 0, 40, c4.MinF, z5.MinF + 20, Enum.Material.Air)

	-- Fisuras radiales talladas en el suelo del cráter de Pain
	for i = 1, 6 do
		local angDeg = (i - 1) * 60 + 15
		local radCf = NarutoLayout.ToCFrame(orig, 0, -1.5, z5.CenterF, angDeg) * CFrame.new(64, 0, 0)
		terrain:FillBlock(radCf, Vector3.new(76, 3.5, 4), Enum.Material.Air)
	end
	task.wait()
end

-- Construye los muros invisibles de perímetro, compuertas y trigger de salida de una cámara/pasillo
local function buildZoneBounds(orig: Vector3, z: NarutoLayout.ZoneDef, boundsFolder: Folder)
	local wallH = 60
	local wallY = 28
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
				local worldPos = NarutoLayout.ToWorld(orig, lx, wallY, lf)
				local wall = makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i))
				wall.Parent = boundsFolder
			end
		end

		for _, side in ipairs({ -1, 1 }) do
			local flank = makeBoundWall(
				NarutoLayout.ToWorld(orig, side * 20, wallY, z.CenterF - z.Radius + 1),
				Vector3.new(14, wallH, thick),
				0,
				side == -1 and "EntryFlankLeft" or "EntryFlankRight"
			)
			flank.Parent = boundsFolder
		end

		local gateIn = makeZoneGate(orig, 0, z.CenterF - (z.Radius - 2), z.EntryWidth or 26, z.Id, "Entry")
		gateIn.Parent = boundsFolder
		return
	end

	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		makeBoundWall(NarutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorLeft").Parent = boundsFolder
		makeBoundWall(NarutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, len), 0, "CorridorRight").Parent = boundsFolder
		return
	end

	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	makeBoundWall(NarutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "LeftBound").Parent = boundsFolder
	makeBoundWall(NarutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF), Vector3.new(thick, wallH, depth), 0, "RightBound").Parent = boundsFolder

	-- Pared trasera (f mínimo)
	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(NarutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundLeft").Parent = boundsFolder
		makeBoundWall(NarutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5), Vector3.new(segW, wallH, thick), 0, "BackBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry").Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		makeBoundWall(NarutoLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5), Vector3.new(fullW, wallH, thick), 0, "BackBoundFull").Parent = boundsFolder
	end

	-- Pared frontal (f máximo) + puerta lógica + trigger para avanzar caminando
	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		makeBoundWall(NarutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundLeft").Parent = boundsFolder
		makeBoundWall(NarutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5), Vector3.new(segW, wallH, thick), 0, "FrontBoundRight").Parent = boundsFolder
		makeZoneGate(orig, 0, z.MaxF - 0.5, z.ExitWidth, z.Id, "Exit").Parent = boundsFolder
		makeExitTrigger(orig, z).Parent = boundsFolder
	end
end

-- Construye los marcadores de spawn de cada cámara
local function buildZoneMarkers(orig: Vector3, z: NarutoLayout.ZoneDef, markersFolder: Folder)
	makeMarker(orig, "ZoneCenter", z.CenterX, 0, z.CenterF, z.Id, nil).Parent = markersFolder

	if z.ZoneType == "Corridor" then
		return
	end

	if z.ChamberNumber == 1 then
		local playerOffsets = {
			Vector3.new(-6, 0, 12),
			Vector3.new(-2, 0, 12),
			Vector3.new(2, 0, 12),
			Vector3.new(6, 0, 12),
		}
		for i, off in ipairs(playerOffsets) do
			makeMarker(orig, "PlayerSpawn_" .. tostring(i), off.X, 0, off.Z, z.Id, "NarutoPlayerSpawn").Parent = markersFolder
		end
	end

	if z.ZoneType == "Event" then
		-- Marcador central reservado para poblar el evento más adelante
		makeMarker(orig, "EventAnchor", z.CenterX, 0, z.CenterF, z.Id, "NarutoEventAnchor").Parent = markersFolder
		return
	end

	if z.ZoneType == "Boss" then
		local r = (z.Radius or NarutoLayout.BOSS_ARENA_RADIUS) - 24
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.35
			local sx = z.CenterX + math.cos(ang) * (r * 0.78)
			local sf = z.CenterF + math.sin(ang) * (r * 0.78)
			makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, 0, sf, z.Id, "NarutoEnemySpawn").Parent = markersFolder
		end
		local b = NarutoLayout.BOSS_SPAWN_LOCAL
		makeMarker(orig, "BossSpawn", b.X, 0, b.F, z.Id, "NarutoBossSpawn").Parent = markersFolder
		return
	end

	-- Cámara de combate: 8 spawns en anillo despejado dentro de los límites de la cámara
	local rx = (z.MaxX - z.MinX) * 0.5 - 14
	local rf = (z.MaxF - z.MinF) * 0.5 - 16
	for i = 1, 8 do
		local ang = (i - 1) * (math.pi * 2 / 8)
		local sx = z.CenterX + math.cos(ang) * rx
		local sf = z.CenterF + math.sin(ang) * rf
		makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, 0, sf, z.Id, "NarutoEnemySpawn").Parent = markersFolder
	end
end

-- Etiqueta legible para la puerta de salida mirando hacia la siguiente cámara
local function getExitGateLabel(z: NarutoLayout.ZoneDef): string
	local nextNum = (z.ChamberNumber or 1) + 1
	local nextZone = NarutoLayout.Zones["Naruto_Z" .. tostring(nextNum)]
	if nextZone then
		if nextZone.ZoneType == "Boss" then
			return "CRÁTER DE PAIN"
		elseif nextZone.EventType == "CharonShop" then
			return string.format("CÁMARA %d · CARONTE", nextNum)
		elseif nextZone.EventType == "Sisyphus" then
			return string.format("CÁMARA %d · SÍSIFO", nextNum)
		elseif nextZone.EventType == "Fountain" then
			return string.format("CÁMARA %d · FUENTE", nextNum)
		elseif nextZone.EventType == "MiniBoss" then
			return string.format("CÁMARA %d · MINIJEFE", nextNum)
		end
		return string.format("CÁMARA %d · COMBATE", nextNum)
	end
	return "SIGUIENTE CÁMARA"
end

local function placePain(origin: Vector3, parent: Folder)
	local template = ServerStorage:FindFirstChild("PainAsset")
	if not template or not template:IsA("Model") then
		warn("NarutoStage: falta el modelo PainAsset de la Aldea Asediada")
		return
	end

	local pain = template:Clone()
	pain.Name = "Pain"
	local humanoid = pain:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
	end
	local ground = NarutoLayout.ToCFrame(origin, -16, 0, 190, -145)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = {workspace.Terrain}
	local hit = workspace:Raycast(ground.Position + Vector3.yAxis * 8, -Vector3.yAxis * 16, ray)
	local box, size = pain:GetBoundingBox()
	local feetOffset = pain:GetPivot().Position.Y - box.Position.Y + size.Y / 2
	local floorY = if hit then hit.Position.Y else ground.Position.Y
	pain:PivotTo(ground + Vector3.yAxis * (floorY + feetOffset - ground.Position.Y))
	pain.Parent = parent
	-- El Humanoid inicializa las colisiones del rig al entrar en Workspace.
	task.wait()
	for _, part in pain:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end
end

-- Construye los muros perimetrales visuales bajos + la puerta corrediza Naruto de salida
local function buildChamberDoorsAndWalls(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder)
	if z.ZoneType == "Corridor" then
		return
	end

	local width = z.MaxX - z.MinX

	-- Puerta corrediza ninja de salida en f = z.MaxF (bloqueada por defecto en combate, abierta en eventos)
	if z.ExitWidth then
		local startsLocked = (z.ZoneType == "Combat")
		local gateStyle: NarutoLayout.GateStyle = z.ExitGateStyle or "Combat"
		local exitGate = NarutoProps.ChamberSealGate(NarutoLayout.ToCFrame(orig, 0, 0, z.MaxF, 0), {
			OpeningWidth = z.ExitWidth,
			WallLength = width + 8,
			Style = gateStyle,
			Label = getExitGateLabel(z),
			SubLabel = if startsLocked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza",
			Locked = startsLocked,
			GateRole = "Exit",
			UseMainKonohaGateMesh = (z.ChamberNumber == 1),
		})
		exitGate.Name = "ExitSealGate"
		exitGate.Parent = structuresFolder
	end

	-- Puerta de entrada simple (se sella detrás del jugador al iniciar combate)
	if z.EntryWidth and z.ZoneType ~= "Boss" then
		local entryW = width + 8
		local halfOpen = z.EntryWidth * 0.5
		local sideSpan = math.max(10, (entryW - (z.EntryWidth + 4)) * 0.5)
		for _, side in ipairs({ -1, 1 }) do
			local cx = side * (halfOpen + 2 + sideSpan * 0.5)
			makePart(Vector3.new(sideSpan, 4.2, 3.4), NarutoLayout.ToCFrame(orig, cx, 2.1, z.MinF, 0), {
				Name = side == -1 and "EntryLowWallL" or "EntryLowWallR",
				Material = Enum.Material.Cobblestone,
				Color = Palette.StoneMid,
			}).Parent = structuresFolder
		end
	end
end

-- Pobla estructuras y props temáticos de cada cámara según su VisualPreset
local function populateZoneGeometry(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local rng = Random.new(NarutoLayout.SEED + (z.ChamberNumber or 0) * 31 + #z.Id * 17)
	local midF = z.CenterF
	local preset = z.VisualPreset

	if z.ZoneType == "Corridor" then
		-- Pasillo limpio con sendero empedrado, faroles en -X y bordillo bajo en +X
		local len = z.MaxF - z.MinF
		for stepF = z.MinF + 10, z.MaxF - 8, 20 do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, stepF, stepF * 5), 4.6, 5, rng).Parent = propsFolder
		end
		if z.Id == "Naruto_C4" then
			-- Cañón hacia el Cráter de Pain con varillas negras clavadas
			NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 16, 0), 34).Parent = structuresFolder
			NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MaxF - 14, 0), 34).Parent = structuresFolder
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, -22, 3, midF - 6, 0), 22, 22).Parent = propsFolder
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, 22, 3, midF + 8, 0), 20, -20).Parent = propsFolder
		else
			NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, -16, 0, midF, 0)).Parent = propsFolder
			NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 15.2, 0, midF + 6, 20)).Parent = propsFolder
			NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, -15, 0, z.MinF + 12, 15), rng).Parent = propsFolder
		end
		return
	end

	-- Puerta ninja corrediza + muros de cierre en todas las cámaras jugables
	buildChamberDoorsAndWalls(orig, z, structuresFolder)

	if preset == "Event" then
		-- Cámaras de eventos (Caronte x2, Sísifo, Fuente, Minijefe): vacías por el momento según lo pedido
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 10, 0), 22).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MaxF - 10, 0), 22).Parent = structuresFolder

		-- Borde discreto bajo en los flancos para enmarcar el espacio vacío sin saturar
		local sideWallLen = (z.MaxF - z.MinF) - 16
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, z.MinX + 2, 0, midF, 90), sideWallLen, 3.0, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, z.MaxX - 2, 0, midF, 90), sideWallLen, 2.2, false).Parent = propsFolder

		-- Un par de faroles junto a la entrada para legibilidad
		NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, -16, 0, z.MinF + 8, 0)).Parent = propsFolder
		NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, 16, 0, z.MinF + 8, 0)).Parent = propsFolder
		return
	end

	if preset == "Z1" then
		-- Cámara 1: Puerta de Konoha (Fondo 1-Naruto.jpg, halfW = 84, f = 0..156)
		makePart(Vector3.new(12, 1, 12), NarutoLayout.ToCFrame(orig, 0, 0.5, 14, 0), {
			Name = "NarutoSpawnPad",
			Material = Enum.Material.Slate,
			Color = Palette.CobbleDark,
		}).Parent = structuresFolder

		if createSpawnLocation == true then
			local spawnLoc = Instance.new("SpawnLocation")
			spawnLoc.Name = "NarutoSpawn"
			spawnLoc.Anchored = true
			spawnLoc.Neutral = true
			spawnLoc.Size = Vector3.new(12, 1, 12)
			spawnLoc.CFrame = NarutoLayout.ToCFrame(orig, 0, 0.5, 14, 0)
			spawnLoc.Material = Enum.Material.Slate
			spawnLoc.Color = Palette.CobbleDark
			spawnLoc.Parent = structuresFolder
		end

		-- Muros de contención alineados al borde real de las terrazas (±86) con hueco limpio en f = 102
		NarutoProps.TerraceRetainingWall(NarutoLayout.ToCFrame(orig, -86.0, 0, 78, 0), 152, 8.8, -24, 14, rng).Parent = structuresFolder
		NarutoProps.TerraceRetainingWall(NarutoLayout.ToCFrame(orig, 86.0, 0, 78, 0), 152, 8.8, -24, 14, rng).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -84.5, 0, 102, 90), 10, 8, 7).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 84.5, 0, 102, -90), 10, 8, 7).Parent = structuresFolder

		NarutoProps.Watchtower(NarutoLayout.ToCFrame(orig, -48, 0, 74, 14)).Parent = structuresFolder
		NarutoProps.Watchtower(NarutoLayout.ToCFrame(orig, 48, 0, 72, -16)).Parent = structuresFolder

		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -62, 0, 22, 0), 18, 4.5, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 62, 0, 22, 90), 18, 4.2, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -52, 0, 134, -90), 20, 6.5, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 52, 0, 134, 180), 20, 6.0, true).Parent = propsFolder

		NarutoProps.Log(NarutoLayout.ToCFrame(orig, -34, 0, 38, 24), 14).Parent = propsFolder
		NarutoProps.Log(NarutoLayout.ToCFrame(orig, 36, 0, 96, -26), 14).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, -36, 0, 100, 128)).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 34, 0, 38, -38)).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, -56, 0, 62, 22), rng).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 56, 0, 58, -18), rng).Parent = propsFolder

		for _, pf in ipairs({ 26, 48, 72, 96, 120, 142 }) do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, pf, pf * 7), 5.5, 6, rng).Parent = propsFolder
		end

		-- Bosque denso apoyado exclusivamente sobre ambas terrazas (|x| >= 96, y = 8)
		local leftTrees = {
			{ -98, -10, 1.3 }, { -118, 12, 1.4 }, { -102, 34, 1.15 }, { -134, 24, 1.35 },
			{ -122, 68, 1.3 }, { -100, 122, 1.25 }, { -126, 108, 1.4 }, { -114, 146, 1.2 },
		}
		for idx, ts in ipairs(leftTrees) do
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, ts[1], 8, ts[2], idx * 43), ts[3], rng).Parent = propsFolder
		end
		local rightTrees = {
			{ 98, -6, 1.25 }, { 118, 16, 1.35 }, { 102, 38, 1.15 }, { 134, 28, 1.3 },
			{ 122, 72, 1.3 }, { 100, 120, 1.2 }, { 126, 110, 1.35 }, { 114, 146, 1.2 },
		}
		for idx, ts in ipairs(rightTrees) do
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, ts[1], 8, ts[2], idx * 51), ts[3], rng).Parent = propsFolder
		end
		for _, bf in ipairs({ 8, 46, 86, 126 }) do
			NarutoProps.Bush(NarutoLayout.ToCFrame(orig, -93, 8, bf, bf), 1.0, rng).Parent = propsFolder
			NarutoProps.Bush(NarutoLayout.ToCFrame(orig, 93, 8, bf, bf + 30), 1.0, rng).Parent = propsFolder
		end

		local heroTreeL = NarutoProps.PropMesh("21_stylized_tree", NarutoLayout.ToCFrame(orig, -104, 8, 54, 18), 22)
		if heroTreeL then heroTreeL.Parent = propsFolder end
		local heroTreeR = NarutoProps.PropMesh("21_stylized_tree", NarutoLayout.ToCFrame(orig, 104, 8, 66, -24), 22)
		if heroTreeR then heroTreeR.Parent = propsFolder end

		local lanternL = NarutoProps.PropMesh("43_stone_lantern_toro", NarutoLayout.ToCFrame(orig, -20, 0, 20, 0), 8.5)
		if lanternL then lanternL.Parent = propsFolder end
		local lanternR = NarutoProps.PropMesh("43_stone_lantern_toro", NarutoLayout.ToCFrame(orig, 20, 0, 20, 0), 8.5)
		if lanternR then lanternR.Parent = propsFolder end

		-- Aldea lejana con humo detrás de la muralla para dar horizonte vivo desde Z1
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, -150, 0, 220, 10), rng).Parent = propsFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, 150, 0, 220, -10), rng).Parent = propsFolder
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, -146, 22, 218, 0), 1.2).Parent = propsFolder
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, 154, 22, 218, 0), 1.2).Parent = propsFolder
		NarutoProps.DriftingLeaves(NarutoLayout.ToCFrame(orig, 0, 16, 74, 0), Vector3.new(90, 8, 80)).Parent = propsFolder

	elseif preset == "Z2" then
		-- Cámara 2: Aldea Asediada (Fondo 2-Naruto.jpg, halfW = 88, f = 208..368)
		-- Calle completa de Konoha a ambos flancos (|x| >= 106)
		NarutoProps.RoundTowerHouse(NarutoLayout.ToCFrame(orig, -106, 0, z.MinF + 34, 0)).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -106, 0, midF - 4, 90), { Width = 24, Depth = 16, Floors = 2, RoofColor = Palette.RoofRed, WaterTank = true, Damaged = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -106, 0, z.MaxF - 36, 90), { Width = 22, Depth = 15, Floors = 2, RoofColor = Palette.RoofOrange }).Parent = structuresFolder

		NarutoProps.House(NarutoLayout.ToCFrame(orig, 106, 0, z.MinF + 38, -90), { Width = 24, Depth = 16, Floors = 2, RoofColor = Palette.RoofBlue }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 106, 0, midF + 2, -90), { Width = 24, Depth = 16, Floors = 2, RoofColor = Palette.RoofRed, WaterTank = true, Damaged = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 106, 0, z.MaxF - 34, -90), { Width = 22, Depth = 14, Floors = 1, RoofColor = Palette.RoofOrange }).Parent = structuresFolder

		-- Segunda fila y arboleda perimetral
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, -164, 0, midF, 90), rng).Parent = propsFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, 164, 0, midF, -90), rng).Parent = propsFolder
		for _, side in ipairs({ -1, 1 }) do
			for _, lf in ipairs({ z.MinF + 22, midF + 28, z.MaxF - 14 }) do
				NarutoProps.Tree(NarutoLayout.ToCFrame(orig, side * 134, 0, lf, lf), 1.25, rng).Parent = propsFolder
			end
			NarutoProps.Bush(NarutoLayout.ToCFrame(orig, side * 92, 0, midF - 24, 0), 1.1, rng).Parent = propsFolder
			NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, side * 82, 0, z.MinF + 48, 0)).Parent = propsFolder
			NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, side * 82, 0, z.MaxF - 46, 0)).Parent = propsFolder
		end

		-- Interior despejado con escombros y muros bajos de esquina
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, 0, midF, 0), 22).Parent = structuresFolder
		NarutoProps.CollapsedBuildingCorner(NarutoLayout.ToCFrame(orig, 64, 0, midF + 14, 0)).Parent = structuresFolder
		NarutoProps.RustedTank(NarutoLayout.ToCFrame(orig, -44, 0, midF - 22, 25)).Parent = propsFolder
		NarutoProps.MarketStall(NarutoLayout.ToCFrame(orig, -36, 0, midF + 34, -18)).Parent = propsFolder
		NarutoProps.TimberPile(NarutoLayout.ToCFrame(orig, 34, 0, midF + 34, 32)).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 36, 0, midF - 34, -50)).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -64, 0, z.MinF + 18, 0), 18, 4.2, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 64, 0, z.MinF + 18, 90), 18, 4.0, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -64, 0, z.MaxF - 20, -90), 18, 4.6, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 64, 0, z.MaxF - 20, 180), 18, 4.4, true).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -56, 0, z.MinF + 34, 0)).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, 56, 0, z.MinF + 40, 0)).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, -110, 26, z.MaxF + 10, 0), 1.2).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 118, 26, midF + 20, 0), 1.1).Parent = propsFolder
		NarutoProps.DriftingLeaves(NarutoLayout.ToCFrame(orig, 0, 16, midF, 0), Vector3.new(80, 8, 70)).Parent = propsFolder

	elseif preset == "Z3" then
		-- Cámara 3: Plaza del Hokage (Fondo 3-Naruto.jpg, halfW = 94, f = 420..588)
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, 0, midF, 0), 46).Parent = structuresFolder

		-- Torre del Hokage y Monte Hokage 3D separados de ExitSealGate y sin colina voxel superpuesta
		NarutoProps.HokageTower(NarutoLayout.ToCFrame(orig, -140, 0, midF + 4, 14)).Parent = structuresFolder
		local hokageMtn = NarutoProps.HokageMountain(NarutoLayout.ToCFrame(orig, -255, -2, midF + 40, 22))
		if hokageMtn then hokageMtn.Parent = structuresFolder end

		local torii3 = NarutoProps.PropMesh("39_torii_gate", NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 22, 0), 20)
		if torii3 then torii3.Parent = structuresFolder end

		-- Plataformas elevadas y escalinatas simétricas en ambos lados (sin penetración)
		NarutoProps.RaisedPlatform(NarutoLayout.ToCFrame(orig, -86, 0, midF - 6, 0), Vector3.new(18, 8, 28)).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -71.4, 0, midF - 6, 90), 12, 8, 6).Parent = structuresFolder
		NarutoProps.RaisedPlatform(NarutoLayout.ToCFrame(orig, 86, 0, midF - 6, 0), Vector3.new(18, 8, 28)).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 71.4, 0, midF - 6, -90), 12, 8, 6).Parent = structuresFolder

		-- Casas y vegetación flanqueando ambos lados detrás de las plataformas
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -118, 0, z.MinF + 26, 90), { Width = 22, Depth = 15, Floors = 2, RoofColor = Palette.RoofRed, Damaged = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -118, 0, z.MaxF - 22, 90), { Width = 22, Depth = 14, Floors = 2, RoofColor = Palette.RoofOrange }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 118, 0, midF - 46, -90), { Width = 22, Depth = 15, Floors = 2, RoofColor = Palette.RoofBlue, Damaged = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 118, 0, midF + 44, -90), { Width = 22, Depth = 15, Floors = 2, RoofColor = Palette.RoofRed, Damaged = true }).Parent = structuresFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, 178, 0, midF, -90), rng).Parent = propsFolder
		for _, side in ipairs({ -1, 1 }) do
			for _, lf in ipairs({ z.MinF + 26, midF + 4, z.MaxF - 20 }) do
				NarutoProps.Tree(NarutoLayout.ToCFrame(orig, side * 148, 0, lf, lf + side * 20), 1.3, rng).Parent = propsFolder
			end
		end

		-- Arcos de piedra dañados hacia la salida y detalles icónicos de Fondo 3-Naruto.jpg
		NarutoProps.StoneArch(NarutoLayout.ToCFrame(orig, -46, 0, z.MaxF - 24, 0), true).Parent = structuresFolder
		NarutoProps.StoneArch(NarutoLayout.ToCFrame(orig, 46, 0, z.MaxF - 24, 0), true).Parent = structuresFolder
		NarutoProps.RustedTank(NarutoLayout.ToCFrame(orig, -34, 0, midF - 20, 22)).Parent = propsFolder
		NarutoProps.FallenUprootedTree(NarutoLayout.ToCFrame(orig, -32, 0, midF + 34, -35)).Parent = propsFolder
		NarutoProps.CollapsedRoof(NarutoLayout.ToCFrame(orig, 34, 0, midF + 32, 18)).Parent = propsFolder
		NarutoProps.BrokenColumn(NarutoLayout.ToCFrame(orig, 18, 0, midF - 30, 20)).Parent = propsFolder
		NarutoProps.PawPrint(NarutoLayout.ToCFrame(orig, 26, 0, midF - 2, 18)).Parent = propsFolder
		NarutoProps.PawPrint(NarutoLayout.ToCFrame(orig, 34, 0, midF - 22, 12)).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 28, 0, midF - 48, -32)).Parent = propsFolder
		NarutoProps.GroundCracks(NarutoLayout.ToCFrame(orig, -18, 0, midF - 34, 0), 10, rng).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -56, 0, z.MinF + 22, 0)).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, 56, 0, z.MinF + 22, 0)).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 108, 28, z.MaxF + 14, 0), 1.25).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 0, 14, midF, 0), Vector3.new(90, 10, 80), false).Parent = propsFolder

	elseif preset == "Z4" then
		-- Cámara 4: Campo Devastado (Fondo 4-Naruto.jpg, halfW = 88, f = 640..800)
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -82.4, 0, midF - 24, 90), 12, 8, 6).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 82.4, 0, midF - 24, -90), 12, 8, 6).Parent = structuresFolder

		NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, -54, 0, midF + 28, 14)).Parent = structuresFolder
		NarutoProps.FallenUprootedTree(NarutoLayout.ToCFrame(orig, -24, 0, midF - 12, 20)).Parent = propsFolder
		NarutoProps.BrokenPipes(NarutoLayout.ToCFrame(orig, -34, -0.8, z.MinF + 40, 18)).Parent = propsFolder
		NarutoProps.CollapsedRoof(NarutoLayout.ToCFrame(orig, 38, 0, midF + 10, -14)).Parent = propsFolder
		NarutoProps.BrickWallRuin(NarutoLayout.ToCFrame(orig, 58, 0, midF + 42, -20)).Parent = propsFolder

		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 22, 0), 30).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, midF, 0), 30).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MaxF - 24, 0), 30).Parent = structuresFolder

		NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, -62, 0, z.MinF + 22, 25), 1.0).Parent = propsFolder
		NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, 62, 0, z.MinF + 22, -30), 1.0).Parent = propsFolder
		for _, side in ipairs({ -1, 1 }) do
			NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, side * 100, 8, midF - 18, side * 24), 1.2, rng).Parent = propsFolder
			NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, side * 102, 8, midF + 38, side * -18), 1.25, rng).Parent = propsFolder
			NarutoProps.Bush(NarutoLayout.ToCFrame(orig, side * 104, 8, z.MinF + 24, 0), 1.1, rng).Parent = propsFolder
		end
		for _, off in ipairs({
			{ -76, -54, 20 }, { -76, 36, -18 }, { 76, -54, -22 },
			{ 76, 38, 16 }, { -98, 4, 24 }, { 98, -6, -24 },
		}) do
			local rodY = if math.abs(off[1]) > 90 then 8 else 0
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, off[1], rodY, midF + off[2], 0), 22, off[3]).Parent = propsFolder
		end
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, -118, 16, z.MaxF + 12, 0), 1.2).Parent = propsFolder
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, 118, 16, z.MaxF + 12, 0), 1.2).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 0, 14, midF, 0), Vector3.new(88, 10, 82), true).Parent = propsFolder

	elseif preset == "Z5" then
		-- Cámara 5: Cráter ampliado de Boss Pain (Fondo 5-Naruto.jpg, 312 Ø) con portal 3D Hunyuan hacia Kabuto
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 12, 0), 28).Parent = structuresFolder
		local b = NarutoLayout.BOSS_SPAWN_LOCAL
		local bossDais = makePart(
			Vector3.new(0.8, 22, 22),
			NarutoLayout.ToCFrame(orig, b.X, 0.4, b.F, 0) * CFrame.Angles(0, 0, math.rad(90)),
			{
				Name = "BossDais",
				Shape = Enum.PartType.Cylinder,
				Material = Enum.Material.Cobblestone,
				Color = Palette.StoneShadow,
			}
		)
		bossDais.Parent = structuresFolder

		local painPedestal = NarutoProps.PropMesh("41_boss_runic_pedestal", NarutoLayout.ToCFrame(orig, b.X, 0.6, b.F, 0), 9.5, nil, false)
		if painPedestal then painPedestal.Parent = structuresFolder end
		local monolithL = NarutoProps.PropMesh("44_broken_runic_monolith", NarutoLayout.ToCFrame(orig, -54, 0, midF - 38, 15), 16, nil, true)
		if monolithL then monolithL.Parent = propsFolder end
		local monolithR = NarutoProps.PropMesh("44_broken_runic_monolith", NarutoLayout.ToCFrame(orig, 56, 0, midF - 34, -18), 16, nil, true)
		if monolithR then monolithR.Parent = propsFolder end
		local brazierL = NarutoProps.PropMesh("47_stone_brazier", NarutoLayout.ToCFrame(orig, -22, 0, z.MinF + 26, 0), 7.0)
		if brazierL then brazierL.Parent = propsFolder end
		local brazierR = NarutoProps.PropMesh("47_stone_brazier", NarutoLayout.ToCFrame(orig, 22, 0, z.MinF + 26, 0), 7.0)
		if brazierR then brazierR.Parent = propsFolder end

		NarutoProps.RuinedHouse(NarutoLayout.ToCFrame(orig, -96, 0, z.MinF + 76, 25)).Parent = structuresFolder
		NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, 62, 0, midF + 88, -20)).Parent = structuresFolder
		NarutoProps.BrickWallRuin(NarutoLayout.ToCFrame(orig, 98, 0, midF - 48, -40)).Parent = structuresFolder
		NarutoProps.CollapsedRoof(NarutoLayout.ToCFrame(orig, -86, 0, midF + 18, 22)).Parent = propsFolder

		for _, rc in ipairs({ { -108, 32, 20 }, { 108, 30, -20 }, { -82, 96, 14 }, { 106, 84, -16 } }) do
			NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, rc[1], 0, midF + rc[2], rc[3]), 6, rng).Parent = propsFolder
		end
		NarutoProps.GroundCracks(NarutoLayout.ToCFrame(orig, 0, 0, midF, 0), 62, rng).Parent = propsFolder
		for _, sp in ipairs({
			{ -104, -56, 36 }, { 124, 10, -35 }, { -46, 108, 12 }, { 48, -108, -15 }, { -126, 2, 26 }, { 122, -88, -24 },
		}) do
			NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, sp[1], 0, midF + sp[2], sp[3]), 1.2).Parent = propsFolder
		end
		for _, rb in ipairs({ { -64, -76 }, { 64, -74 }, { -72, 62 }, { 70, -18 } }) do
			NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, rb[1], 0, midF + rb[2], rb[1]), 1.35, rng).Parent = propsFolder
		end

		-- Borde superior del cráter vestido (y = 36, r = 196..220) + aldea en el horizonte trasero
		local rimRadius = 208
		for i = 1, 14 do
			local ang = ((i - 0.5) / 14) * math.pi * 2
			local rx = math.sin(ang) * rimRadius
			local rf = midF - math.cos(ang) * rimRadius
			if not (rf < midF and math.abs(rx) < 42) then
				NarutoProps.Rock(NarutoLayout.ToCFrame(orig, rx, 36, rf, math.deg(ang)), 1.6, rng).Parent = propsFolder
				if i % 2 == 0 then
					NarutoProps.Bush(NarutoLayout.ToCFrame(orig, math.sin(ang) * 198, 36, midF - math.cos(ang) * 198, math.deg(ang)), 1.35, rng).Parent = propsFolder
				end
				if i % 3 == 0 then
					NarutoProps.Tree(NarutoLayout.ToCFrame(orig, math.sin(ang) * 222, 36, midF - math.cos(ang) * 222, i * 37), 1.35, rng).Parent = propsFolder
				end
			end
		end
		for _, sm in ipairs({ { -152, 1140 }, { 152, 1140 }, { -172, 956 }, { 172, 956 } }) do
			NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, sm[1], 36, sm[2], 0), 1.5).Parent = propsFolder
		end
		for _, dv in ipairs({ { -140, 1245, 18 }, { 0, 1265, 0 }, { 140, 1245, -18 } }) do
			NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, dv[1], 36, dv[2], dv[3]), rng).Parent = propsFolder
			NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, dv[1] + 8, 56, dv[2] - 4, 0), 1.35).Parent = propsFolder
		end

		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, -42, 15, midF - 8, 0), Vector3.new(75, 10, 75), true).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 42, 15, midF + 18, 0), Vector3.new(75, 10, 75), true).Parent = propsFolder

		-- Portal 3D de Hunyuan (01_rift_portal_arch) detrás de Pain hacia la Cueva del Sabio Serpiente (Kabuto)
		local p = NarutoLayout.EXIT_PORTAL_LOCAL
		NarutoProps.KabutoExitPortal(
			NarutoLayout.ToCFrame(orig, p.X, 0, p.F, 0),
			{
				Active = false,
				ArchHeight = 38,
				TargetLabel = "CUEVA DEL SABIO · KABUTO",
				SubLabel = "SELLADO — Derrota a Pain",
			}
		).Parent = structuresFolder

	else
		-- "LightCombat": Cámaras 3, 5, 11 (Thanatos) y 12 — variadas y ligeras en cantidad de piezas
		local cNum = z.ChamberNumber or 3
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, 0, midF, 0), 16 + (cNum % 3) * 4).Parent = structuresFolder
		NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, z.MinF + 18, cNum * 11), 5.2, 6, rng).Parent = propsFolder
		NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, z.MaxF - 18, cNum * 19), 5.2, 6, rng).Parent = propsFolder

		-- Casas en flanco -X (siempre despejando +X para la cámara 2.5D)
		if cNum <= 5 then
			local roofCols = { Palette.RoofRed, Palette.RoofOrange, Palette.RoofBlue }
			NarutoProps.House(
				NarutoLayout.ToCFrame(orig, z.MinX - 18, 0, midF - 14, 90),
				{ Width = 22, Depth = 15, Floors = 2, RoofColor = roofCols[(cNum % 3) + 1] }
			).Parent = structuresFolder
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, z.MinX - 12, 0, midF + 30, cNum * 37), 1.25, rng).Parent = propsFolder
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, z.MaxX + 14, 0, midF + 18, cNum * 53), 1.05, rng).Parent = propsFolder
		else
			-- Cámaras 11 y 12: tono devastado con ruinas y varillas negras de Pain anunciando al jefe
			NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -46, 0, midF - 20, 12), 20, 4.8, true).Parent = propsFolder
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, -54, 0, midF + 24, 0), 22, 18).Parent = propsFolder
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, 54, 0, midF + 18, 0), 20, -20).Parent = propsFolder
			NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, 44, 0, midF - 22, -24), 0.95).Parent = propsFolder
		end

		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -46, 0, z.MinF + 14, 0), 16, 4.2, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 46, 0, z.MinF + 14, 0), 16, 3.8, false).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -48, 0, z.MaxF - 18, 12), 1.0, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 48, 0, z.MaxF - 18, -14), 1.0, rng).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -32, 0, midF + 20, 0)).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 34, 0, midF + 14, 24), rng).Parent = propsFolder
	end
end

-- Construye una zona individual y la inserta por subcarpetas pequeñas para no congelar Studio
function NarutoStage.BuildZone(stage: Model, zoneId: string, origin: Vector3?, createSpawnLocation: boolean?): Model
	local baseOrig = origin or NarutoLayout.DEFAULT_ORIGIN
	local orig = baseOrig + Vector3.new(0, NarutoLayout.GROUND_Y, 0)
	local z = NarutoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en NarutoLayout: " .. tostring(zoneId))

	local zoneModel = Instance.new("Model")
	zoneModel.Name = z.Id
	zoneModel:SetAttribute("ZoneId", z.Id)
	zoneModel:SetAttribute("ZoneType", z.ZoneType)
	zoneModel:SetAttribute("ChamberNumber", z.ChamberNumber or 0)
	if z.EventType then
		zoneModel:SetAttribute("EventType", z.EventType)
	end
	if z.AllowsThanatos then
		zoneModel:SetAttribute("AllowsThanatos", true)
	end
	zoneModel:SetAttribute("BoundsCenter", NarutoLayout.ToWorld(orig, z.CenterX, 0, z.CenterF))
	zoneModel:SetAttribute("BoundsSize", Vector3.new(z.MaxX - z.MinX, 60, z.MaxF - z.MinF))
	zoneModel.WorldPivot = NarutoLayout.ToCFrame(orig, z.CenterX, 0, z.CenterF, 0)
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
	if z.Id == "Naruto_Z2" then
		placePain(orig, propsFolder)
	end
	boundsFolder.Parent = zoneModel
	markersFolder.Parent = zoneModel
	task.wait()

	return zoneModel
end

-- Construye el escenario completo Naruto (14 cámaras) en Workspace
function NarutoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or NarutoLayout.DEFAULT_ORIGIN
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)
	if options and options.UseBlenderLandmarks ~= nil then
		NarutoLayout.USE_BLENDER_LANDMARKS = options.UseBlenderLandmarks
	else
		NarutoLayout.USE_BLENDER_LANDMARKS = true
	end

	NarutoStage.Clear(orig)
	if shouldApplyLighting then
		NarutoStage.ApplyLighting()
	end
	NarutoStage.BuildTerrain(orig)

	local stage = Instance.new("Model")
	stage.Name = "NarutoStage"
	stage.WorldPivot = CFrame.new(orig)
	stage.Parent = workspace

	for _, zoneId in ipairs(NarutoLayout.ZoneOrder) do
		NarutoStage.BuildZone(stage, zoneId, orig, createSpawnLocation)
	end

	return stage
end

-- Mapea el número de cámara (1..14) al ID de zona correspondiente en NarutoStage
function NarutoStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #NarutoStage.ROUND_ZONES)
	return NarutoStage.ROUND_ZONES[idx]
end

-- Devuelve la definición declarativa de la cámara
function NarutoStage.GetZoneDef(zoneId: string): NarutoLayout.ZoneDef?
	return NarutoLayout.Zones[zoneId]
end

-- Indica si la zona corresponde a una cámara de evento (vacía por el momento)
function NarutoStage.IsEventChamber(zoneId: string): boolean
	local z = NarutoLayout.Zones[zoneId]
	return z ~= nil and z.ZoneType == "Event"
end

-- Posición segura de entrada para teletransportar jugadores al iniciar una cámara
function NarutoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local z = NarutoLayout.Zones[zoneId]
	local entryF = if z then z.MinF + 16 else 14
	return NarutoLayout.ToWorld(orig, 0, NarutoLayout.GROUND_Y + 3, entryF)
end

-- Posición mundial del umbral/portal de salida de la cámara (en Cámara 14 apunta al portal hacia Kabuto)
function NarutoStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local z = NarutoLayout.Zones[zoneId]
	if not z then
		return nil
	end
	if z.ZoneType == "Boss" then
		local p = NarutoLayout.EXIT_PORTAL_LOCAL
		return NarutoLayout.ToWorld(orig, p.X, NarutoLayout.GROUND_Y + 5, p.F)
	end
	if not z.ExitWidth then
		return nil
	end
	return NarutoLayout.ToWorld(orig, 0, NarutoLayout.GROUND_Y + 4, z.MaxF - 2)
end

-- Devuelve los límites mundiales de la zona para CombatUtil, EnemyService y MinimapController
function NarutoStage.GetZoneBounds(zoneId: string, origin: Vector3?, includeExit: boolean?): Types.ActiveZoneInfo
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local z = NarutoLayout.Zones[zoneId]
	assert(z ~= nil, "Zona desconocida en NarutoLayout: " .. tostring(zoneId))
	return {
		Id = z.Id,
		Name = z.DisplayName,
		Shape = z.Shape,
		Center = NarutoLayout.ToWorld(orig, z.CenterX, NarutoLayout.GROUND_Y + 3, z.CenterF),
		Radius = z.Radius,
		HalfSizeX = (z.MaxX - z.MinX) * 0.5,
		HalfSizeZ = (z.MaxF - z.MinF) * 0.5,
		ExitPos = if includeExit then NarutoStage.GetZoneExitPosition(zoneId, orig) else nil,
	}
end

-- Obtiene los puntos de spawn de enemigos dentro de la cámara construida
function NarutoStage.GetZoneEnemySpawns(stage: Model, zoneId: string): { Vector3 }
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
		table.insert(spawns, NarutoStage.GetZoneBounds(zoneId).Center)
	end
	return spawns
end

-- Obtiene la posición de spawn del jefe en la Cámara 14 (o su centro como respaldo)
function NarutoStage.GetBossSpawn(stage: Model, zoneId: string, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild(zoneId)
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	return NarutoStage.GetZoneBounds(zoneId, origin).Center
end

-- Devuelve el trigger invisible de salida situado tras la puerta corrediza de una cámara
function NarutoStage.GetZoneExitTrigger(stage: Model, zoneId: string): BasePart?
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	local trig = if bounds then bounds:FindFirstChild("GateExitTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

-- Devuelve el portal 3D Hunyuan situado detrás de Boss Pain (Cámara 5)
function NarutoStage.GetExitPortal(stage: Model): Model?
	local zoneModel = stage:FindFirstChild("Naruto_Z5")
	local structures = if zoneModel then zoneModel:FindFirstChild("Structures") else nil
	local portal = if structures then structures:FindFirstChild("KabutoExitPortal") else nil
	if portal and portal:IsA("Model") then
		return portal
	end
	return nil
end

function NarutoStage.GetExitPortalTrigger(stage: Model): BasePart?
	local portal = NarutoStage.GetExitPortal(stage)
	local trig = if portal then portal:FindFirstChild("KabutoPortalTrigger") else nil
	if trig and trig:IsA("BasePart") then
		return trig
	end
	return nil
end

function NarutoStage.SetExitPortalActive(stage: Model, active: boolean, instant: boolean?)
	local portal = NarutoStage.GetExitPortal(stage)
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

		local prompt = core:FindFirstChild("KabutoPortalPrompt")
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

	local trigger = portal:FindFirstChild("KabutoPortalTrigger")
	if trigger and trigger:IsA("BasePart") then
		trigger.CanTouch = active
	end

	local signAnchor = portal:FindFirstChild("PortalSignAnchor")
	local gui = if signAnchor then signAnchor:FindFirstChild("PortalSignGui") else nil
	if gui then
		local titleLbl = gui:FindFirstChild("Title")
		local statusLbl = gui:FindFirstChild("Status")
		if titleLbl and titleLbl:IsA("TextLabel") then
			titleLbl.TextColor3 = if active then Palette.PortalEmerald else Color3.fromRGB(220, 214, 224)
		end
		if statusLbl and statusLbl:IsA("TextLabel") then
			statusLbl.Text = if active then "PORTAL ACTIVO — Entra para avanzar" else "SELLADO — Derrota a Pain"
			statusLbl.TextColor3 = if active then Palette.RinneganViolet else Color3.fromRGB(255, 146, 118)
		end
	end
end

function NarutoStage.BindPortalToBoss(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
	NarutoStage.SetExitPortalActive(stage, false, true)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			NarutoStage.SetExitPortalActive(stage, true, false)
		end)
	end

	if onEnterPortal then
		local portal = NarutoStage.GetExitPortal(stage)
		local core = if portal then portal:FindFirstChild("PortalCore") else nil
		local prompt = if core then core:FindFirstChild("KabutoPortalPrompt") else nil
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(player: Player)
				if portal and portal:GetAttribute("Active") == true then
					onEnterPortal(player)
				end
			end)
		end
	end
end

-- Anima y sincroniza la apertura/cierre de las hojas corredizas de una puerta ninja con sello Fuinjutsu
local function applySealGateState(gateModel: Model, locked: boolean, instant: boolean?)
	local alreadyLocked = gateModel:GetAttribute("Locked")
	gateModel:SetAttribute("Locked", locked)

	local style = (gateModel:GetAttribute("GateStyle") :: string?) or "Combat"
	local isBoss = (style == "BossPain")
	local openAccent = if isBoss
		then Palette.RinneganViolet
		elseif style == "CharonShop" then Palette.SealGold
		elseif style == "Fountain" then Palette.FountainCyan
		elseif style == "Sisyphus" then Color3.fromRGB(255, 178, 72)
		elseif style == "MiniBoss" then Palette.AkatsukiCrimson
		else Palette.SealOpen
	local activeColor = if locked then Palette.SealSealed else openAccent

	-- Actualizar barrera de sello Fuinjutsu y varillas de Pain
	local barrier = gateModel:FindFirstChild("SealBarrier")
	if barrier and barrier:IsA("BasePart") then
		barrier.CanCollide = locked
		barrier.Transparency = if locked then 0.38 else 1
	end
	local ring = gateModel:FindFirstChild("SealRing")
	if ring and ring:IsA("BasePart") then
		ring.Transparency = if locked then 0.28 else 1
	end
	for _, child in ipairs(gateModel:GetChildren()) do
		if child:IsA("BasePart") and string.sub(child.Name, 1, 12) == "PainSealRod_" then
			child.Transparency = if locked then 0 else 1
		elseif child:IsA("BasePart") and (child.Name == "SealLantern" or child.Name == "GateCrestOrb") then
			child.Color = activeColor
			local light = child:FindFirstChildOfClass("PointLight")
			if light then
				light.Color = activeColor
			end
			local gui = child:FindFirstChild("GateSignGui")
			local statusLbl = if gui then gui:FindFirstChild("Status") else nil
			if statusLbl and statusLbl:IsA("TextLabel") then
				statusLbl.Text = if locked then "SELLADA — Derrota a los enemigos" else "ABIERTA — Avanza"
				statusLbl.TextColor3 = if locked then Color3.fromRGB(255, 130, 96) else Color3.fromRGB(115, 250, 175)
			end
		end
	end

	-- Animar hojas corredizas (LeftDoorLeaf / RightDoorLeaf) con PivotTo seguro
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

-- Bloquea o desbloquea las compuertas físicas de entrada/salida y la puerta corrediza de una cámara
function NarutoStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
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
			exitGate.Transparency = 1 -- la puerta visual real es ExitSealGate
		end
	end

	local structures = zoneModel:FindFirstChild("Structures")
	local sealGate = if structures then structures:FindFirstChild("ExitSealGate") else nil
	if sealGate and sealGate:IsA("Model") then
		applySealGateState(sealGate, lockExit, instant)
	end
end

return NarutoStage
