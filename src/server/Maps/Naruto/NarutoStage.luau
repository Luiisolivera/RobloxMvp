--!strict
-- Orquestador principal para construir el escenario base de Naruto en Workspace.
-- Genera iluminación, terreno procedural de 5 zonas + 4 pasillos, estructuras, props,
-- límites invisibles de combate y marcadores de spawn.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local NarutoProps = require(script.Parent:WaitForChild("NarutoProps"))

local Palette = NarutoLayout.Palette

export type BuildOptions = {
	Origin: Vector3?,
	ApplyLighting: boolean?, -- por defecto true en uso autónomo; GameServer pasa false y alterna al entrar/salir
	CreateSpawnLocation: boolean?, -- por defecto false para no chocar con LobbySpawn (Neutral = true)
}

local NarutoStage = {}

-- Orden de zonas de combate correspondiente a las 5 rondas de Universes.Naruto
NarutoStage.ROUND_ZONES = {
	"Naruto_Z1",
	"Naruto_Z2",
	"Naruto_Z3",
	"Naruto_Z4",
	"Naruto_Z5",
}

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

-- Crea una puerta lógica de zona (abierta por defecto para que otro rol la controle en combate)
local function makeZoneGate(origin: Vector3, x: number, f: number, width: number, zoneId: string, role: string): Part
	local cf = NarutoLayout.ToCFrame(origin, x, 8, f, 0)
	local gate = makePart(Vector3.new(width, 16, 2), cf, {
		Name = "ZoneGate_" .. role,
		Material = Enum.Material.ForceField,
		Color = Palette.ForceFieldBlue,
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

-- Limpia únicamente el modelo NarutoStage previo, sus efectos de iluminación y el terreno dentro del área del escenario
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

	-- Limpiar solo la región del escenario para no dañar otras zonas del place
	fillTerrainBlock(orig, -320, 320, -40, 120, -120, 1120, Enum.Material.Air)
	task.wait()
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

-- Ajusta atmósfera e iluminación puntual si un controlador solicita el perfil propio de una zona
function NarutoStage.ApplyZoneLighting(zoneId: string)
	local profile = NarutoLayout.ZoneLightingProfiles[zoneId]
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
	end

	local clouds = workspace.Terrain:FindFirstChild("NarutoClouds")
	if clouds and clouds:IsA("Clouds") then
		clouds.Cover = profile.CloudCover
	end
end

-- Construye el terreno base, terrazas, abismo, zanjas, cráter del jefe y Monte Hokage
function NarutoStage.BuildTerrain(origin: Vector3?)
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local terrain = workspace.Terrain

	terrain:SetMaterialColor(Enum.Material.Ground, Palette.Dirt)
	terrain:SetMaterialColor(Enum.Material.Grass, Palette.Grass)
	terrain:SetMaterialColor(Enum.Material.Rock, Palette.Rock)
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(215, 185, 135))

	-- 1. Base de pasto y suelos de tierra jugables (superficie en Y = 0)
	-- Ampliamos el horizonte alrededor de Z1 para cerrar el vacío incluso con zoom 1.32x
	fillTerrainBlock(orig, -280, 220, -24, 0, -160, 130, Enum.Material.Grass)
	fillTerrainBlock(orig, -280, 220, -24, 0, 130, 1110, Enum.Material.Grass)
	task.wait()

	-- Colinas bajas de cierre de horizonte detrás del spawn y al flanco izquierdo de Z1
	fillTerrainBlock(orig, -240, -135, 0, 16, -150, 130, Enum.Material.Grass)
	fillTerrainBlock(orig, -240, -160, 16, 30, -150, 130, Enum.Material.Rock)
	fillTerrainBlock(orig, -140, 180, 0, 12, -160, -90, Enum.Material.Grass)
	fillTerrainBlock(orig, -160, 140, 12, 20, -160, -115, Enum.Material.Grass)
	task.wait()

	for _, zoneId in ipairs(NarutoLayout.ZoneOrder) do
		local z = NarutoLayout.Zones[zoneId]
		if z.Shape == "Circle" and z.Radius then
			local r = z.Radius
			local center = NarutoLayout.ToWorld(orig, z.CenterX, -12, z.CenterF)
			terrain:FillCylinder(CFrame.new(center), 24, r + 6, Enum.Material.Ground)
		else
			fillTerrainBlock(orig, z.MinX, z.MaxX, -24, 0, z.MinF, z.MaxF, Enum.Material.Ground)
		end
	end
	task.wait()

	-- Parches finos de pasto en bordes exteriores de Z1 y Z2 (manteniendo el suelo en Y=0)
	fillTerrainBlock(orig, -65, -49, -4, 0, 0, 28, Enum.Material.Grass)
	fillTerrainBlock(orig, 49, 65, -4, 0, 0, 28, Enum.Material.Grass)
	fillTerrainBlock(orig, -75, -59, -4, 0, 170, 200, Enum.Material.Grass)
	fillTerrainBlock(orig, 59, 75, -4, 0, 170, 200, Enum.Material.Grass)

	-- Terrazas laterales de la Antesala (Z1) separadas del muro de contención con base rocosa
	fillTerrainBlock(orig, -125, -68, 0, 8, -15, 110, Enum.Material.Grass)
	fillTerrainBlock(orig, 68, 125, 0, 8, -15, 110, Enum.Material.Grass)
	fillTerrainBlock(orig, -72, -67, 0, 4, -10, 110, Enum.Material.Rock)
	fillTerrainBlock(orig, 67, 72, 0, 4, -10, 110, Enum.Material.Rock)

	-- Cráteres pequeños en Z2 y Z3
	terrain:FillBall(NarutoLayout.ToWorld(orig, -15, -2.5, 205), 5.0, Enum.Material.Air)
	terrain:FillBall(NarutoLayout.ToWorld(orig, -15, -2.5, 415), 5.5, Enum.Material.Air)
	task.wait()

	-- 2. Abismo bajo el puente C3 (fondo rocoso a Y=-20, aire a ambos lados)
	fillTerrainBlock(orig, -85, 85, -30, -20, 538, 602, Enum.Material.Rock)
	fillTerrainBlock(orig, -80, -13, -20, 0, 542, 598, Enum.Material.Air)
	fillTerrainBlock(orig, 13, 80, -20, 0, 542, 598, Enum.Material.Air)
	task.wait()

	-- 3. Terrazas rocosas y zanjas de Campo Devastado (Z4)
	-- Respetar visibilidad en lado derecho (+X) con el primer escalón bajo
	fillTerrainBlock(orig, -100, -80, 0, 8, 600, 760, Enum.Material.Rock)
	fillTerrainBlock(orig, 80, 100, 0, 8, 600, 760, Enum.Material.Rock)
	fillTerrainBlock(orig, -120, -100, 0, 16, 600, 760, Enum.Material.Rock)
	fillTerrainBlock(orig, 100, 120, 0, 16, 600, 760, Enum.Material.Rock)
	fillTerrainBlock(orig, -150, -120, 0, 26, 600, 760, Enum.Material.Rock)
	fillTerrainBlock(orig, 120, 150, 0, 24, 600, 760, Enum.Material.Rock)
	task.wait()

	replaceTerrainMaterial(orig, -152, 152, 4, 8, 596, 764, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -152, 152, 12, 16, 596, 764, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -152, 152, 20, 28, 596, 764, Enum.Material.Rock, Enum.Material.Ground)

	-- Zanjas inclinadas en Z4
	terrain:FillBlock(
		NarutoLayout.ToCFrame(orig, -32, -2, 635, 18),
		Vector3.new(26, 4.5, 6),
		Enum.Material.Air
	)
	terrain:FillBlock(
		NarutoLayout.ToCFrame(orig, 34, -1.8, 668, -22),
		Vector3.new(22, 4.0, 5),
		Enum.Material.Air
	)
	terrain:FillBlock(
		NarutoLayout.ToCFrame(orig, -16, -1.8, 725, 10),
		Vector3.new(24, 4.0, 5),
		Enum.Material.Air
	)
	task.wait()

	-- 4. Cañón del pasillo C4 (bajo en el primer tramo derecho para no tapar la cámara)
	fillTerrainBlock(orig, -55, -13, 0, 20, 760, 825, Enum.Material.Rock)
	fillTerrainBlock(orig, 13, 28, 0, 6, 760, 825, Enum.Material.Rock)
	fillTerrainBlock(orig, 28, 62, 0, 18, 760, 825, Enum.Material.Rock)
	task.wait()

	-- 5. Cráter gigante del Jefe (Z5) en tres terrazas talladas
	fillTerrainBlock(orig, -200, 200, 0, 36, 815, 1060, Enum.Material.Rock)
	task.wait()

	local craterCenter = NarutoLayout.ToWorld(orig, 0, 0, 920)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 31, 0)), 20, 130, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 25, 0)), 32, 112, Enum.Material.Air)
	terrain:FillCylinder(CFrame.new(craterCenter + Vector3.new(0, 20, 0)), 42, 95, Enum.Material.Air)
	task.wait()

	-- Bajar suavemente el borde cercano-derecho del cráter para mantener visión isométrica limpia
	fillTerrainBlock(orig, 15, 165, 8, 42, 815, 885, Enum.Material.Air)

	-- Capas superiores de tierra en las terrazas del cráter
	replaceTerrainMaterial(orig, -200, 200, 6, 10, 812, 1064, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -200, 200, 18, 22, 812, 1064, Enum.Material.Rock, Enum.Material.Ground)
	replaceTerrainMaterial(orig, -200, 200, 32, 36, 812, 1064, Enum.Material.Rock, Enum.Material.Ground)
	task.wait()

	-- Abrir entrada desde C4 hacia el cráter
	fillTerrainBlock(orig, -13, 13, 0, 40, 760, 835, Enum.Material.Air)

	-- Fisuras radiales talladas en el suelo del cráter
	for i = 1, 6 do
		local angDeg = (i - 1) * 60 + 15
		local radCf = NarutoLayout.ToCFrame(orig, 0, -1.5, 920, angDeg) * CFrame.new(42, 0, 0)
		terrain:FillBlock(radCf, Vector3.new(54, 3.5, 4), Enum.Material.Air)
	end
	task.wait()

	-- 6. Monte Hokage escalonado como telón de fondo lejano en el lado -X
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local landmarks = if assets then assets:FindFirstChild("NarutoLandmarks") else nil
	local hasMountainMesh = landmarks ~= nil and landmarks:FindFirstChild("HokageMountainMesh") ~= nil

	if hasMountainMesh then
		fillTerrainBlock(orig, -295, -225, 0, 34, 200, 580, Enum.Material.Rock)
		fillTerrainBlock(orig, -295, -245, 34, 64, 230, 550, Enum.Material.Rock)
		fillTerrainBlock(orig, -295, -245, 0, 58, 170, 240, Enum.Material.Grass)
		fillTerrainBlock(orig, -295, -245, 0, 58, 530, 620, Enum.Material.Grass)
	else
		fillTerrainBlock(orig, -285, -185, 0, 34, 220, 560, Enum.Material.Rock)
		fillTerrainBlock(orig, -278, -195, 34, 66, 250, 530, Enum.Material.Rock)
		fillTerrainBlock(orig, -270, -204, 66, 94, 280, 500, Enum.Material.Rock)
		fillTerrainBlock(orig, -295, -245, 0, 58, 170, 240, Enum.Material.Grass)
		fillTerrainBlock(orig, -295, -245, 0, 58, 530, 620, Enum.Material.Grass)
		for i = 1, 4 do
			local faceF = 320 + (i - 1) * 46
			-- Relieves escultóricos (frente, pómulo, cresta y coronilla) sobre el acantilado
			terrain:FillBall(NarutoLayout.ToWorld(orig, -196, 54, faceF), 16, Enum.Material.Rock)
			terrain:FillBall(NarutoLayout.ToWorld(orig, -182, 58, faceF), 7.5, Enum.Material.Rock)
			terrain:FillBall(NarutoLayout.ToWorld(orig, -185, 68, faceF), 10, Enum.Material.Rock)
			terrain:FillBall(NarutoLayout.ToWorld(orig, -192, 82, faceF + 3), 12, Enum.Material.Rock)
		end
	end
	task.wait()
end

-- Construye los muros invisibles de perímetro y compuertas de una zona/pasillo
local function buildZoneBounds(orig: Vector3, z: NarutoLayout.ZoneDef, boundsFolder: Folder)
	local wallH = 60
	local wallY = 28 -- Va de Y=-2 a Y=58 para no dejar huecos en el suelo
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
			-- Dejar abierta la boca de entrada desde C4 (|x| < entryHalf y f < CenterF)
			if not (lf < z.CenterF and math.abs(lx) < entryHalf) then
				local worldPos = NarutoLayout.ToWorld(orig, lx, wallY, lf)
				local wall = makeBoundWall(worldPos, Vector3.new(segWidth, wallH, thick), math.deg(ang), "CircleBound_" .. tostring(i))
				wall.Parent = boundsFolder
			end
		end

		-- Cerrar los flancos entre las paredes de C4 (x = ±13) y el círculo (x ≈ ±25) sin dejar huecos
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

	-- Zona rectangular o pasillo
	if z.ZoneType == "Corridor" then
		local len = (z.MaxF - z.MinF) + 6
		local midF = (z.MinF + z.MaxF) * 0.5
		local leftWall = makeBoundWall(
			NarutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF),
			Vector3.new(thick, wallH, len),
			0,
			"CorridorLeft"
		)
		local rightWall = makeBoundWall(
			NarutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF),
			Vector3.new(thick, wallH, len),
			0,
			"CorridorRight"
		)
		leftWall.Parent = boundsFolder
		rightWall.Parent = boundsFolder
		return
	end

	-- Zona de combate o Antesala rectangular
	local depth = (z.MaxF - z.MinF) + 8
	local midF = (z.MinF + z.MaxF) * 0.5
	local leftWall = makeBoundWall(
		NarutoLayout.ToWorld(orig, z.MinX - thick * 0.5, wallY, midF),
		Vector3.new(thick, wallH, depth),
		0,
		"LeftBound"
	)
	local rightWall = makeBoundWall(
		NarutoLayout.ToWorld(orig, z.MaxX + thick * 0.5, wallY, midF),
		Vector3.new(thick, wallH, depth),
		0,
		"RightBound"
	)
	leftWall.Parent = boundsFolder
	rightWall.Parent = boundsFolder

	-- Pared trasera (f mínimo)
	if z.EntryWidth then
		local halfOpen = z.EntryWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		local backL = makeBoundWall(
			NarutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MinF - thick * 0.5),
			Vector3.new(segW, wallH, thick),
			0,
			"BackBoundLeft"
		)
		local backR = makeBoundWall(
			NarutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MinF - thick * 0.5),
			Vector3.new(segW, wallH, thick),
			0,
			"BackBoundRight"
		)
		backL.Parent = boundsFolder
		backR.Parent = boundsFolder

		local gateIn = makeZoneGate(orig, 0, z.MinF + 1, z.EntryWidth, z.Id, "Entry")
		gateIn.Parent = boundsFolder
	else
		local fullW = (z.MaxX - z.MinX) + thick * 2
		local backFull = makeBoundWall(
			NarutoLayout.ToWorld(orig, 0, wallY, z.MinF - thick * 0.5),
			Vector3.new(fullW, wallH, thick),
			0,
			"BackBoundFull"
		)
		backFull.Parent = boundsFolder
	end

	-- Pared frontal (f máximo)
	if z.ExitWidth then
		local halfOpen = z.ExitWidth * 0.5
		local segW = (z.MaxX - halfOpen) + thick
		local frontL = makeBoundWall(
			NarutoLayout.ToWorld(orig, -halfOpen - segW * 0.5, wallY, z.MaxF + thick * 0.5),
			Vector3.new(segW, wallH, thick),
			0,
			"FrontBoundLeft"
		)
		local frontR = makeBoundWall(
			NarutoLayout.ToWorld(orig, halfOpen + segW * 0.5, wallY, z.MaxF + thick * 0.5),
			Vector3.new(segW, wallH, thick),
			0,
			"FrontBoundRight"
		)
		frontL.Parent = boundsFolder
		frontR.Parent = boundsFolder

		local gateOut = makeZoneGate(orig, 0, z.MaxF - 1, z.ExitWidth, z.Id, "Exit")
		gateOut.Parent = boundsFolder
	end
end

-- Construye los marcadores de spawn de cada zona
local function buildZoneMarkers(orig: Vector3, z: NarutoLayout.ZoneDef, markersFolder: Folder)
	local centerMarker = makeMarker(orig, "ZoneCenter", z.CenterX, 0, z.CenterF, z.Id, nil)
	centerMarker.Parent = markersFolder

	if z.Id == "Naruto_Z1" then
		local playerOffsets = {
			Vector3.new(-6, 0, 12),
			Vector3.new(-2, 0, 12),
			Vector3.new(2, 0, 12),
			Vector3.new(6, 0, 12),
		}
		for i, off in ipairs(playerOffsets) do
			local m = makeMarker(orig, "PlayerSpawn_" .. tostring(i), off.X, 0, off.Z, z.Id, "NarutoPlayerSpawn")
			m.Parent = markersFolder
		end

		-- Puntos despejados del patio de Z1 para permitir combate de la Ronda 1
		local z1EnemyCoords = {
			{ 0, 55 },
			{ 0, 82 },
			{ -18, 52 },
			{ 18, 52 },
			{ -14, 88 },
			{ 14, 88 },
			{ -44, 66 },
			{ 44, 66 },
		}
		for i, coord in ipairs(z1EnemyCoords) do
			local m = makeMarker(orig, "EnemySpawn_" .. tostring(i), coord[1], 0, coord[2], z.Id, "NarutoEnemySpawn")
			m.Parent = markersFolder
		end
	elseif z.ZoneType == "Combat" then
		local rx = (z.MaxX - z.MinX) * 0.5 - 12
		local rf = (z.MaxF - z.MinF) * 0.5 - 14
		for i = 1, 8 do
			local ang = (i - 1) * (math.pi * 2 / 8)
			local sx = z.CenterX + math.cos(ang) * rx
			local sf = z.CenterF + math.sin(ang) * rf
			local m = makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, 0, sf, z.Id, "NarutoEnemySpawn")
			m.Parent = markersFolder
		end
	elseif z.ZoneType == "Boss" then
		local r = (z.Radius or 95) - 16
		for i = 1, 6 do
			local ang = (i - 1) * (math.pi * 2 / 6) + 0.35
			local sx = z.CenterX + math.cos(ang) * (r * 0.85)
			local sf = z.CenterF + math.sin(ang) * (r * 0.85)
			local m = makeMarker(orig, "EnemySpawn_" .. tostring(i), sx, 0, sf, z.Id, "NarutoEnemySpawn")
			m.Parent = markersFolder
		end
		local boss = makeMarker(orig, "BossSpawn", 0, 0, 950, z.Id, "NarutoBossSpawn")
		boss.Parent = markersFolder
	end
end

-- Pobla estructuras y props específicos de cada zona (respetando la regla de oclusión en +X y f mínimo)
local function populateZoneGeometry(orig: Vector3, z: NarutoLayout.ZoneDef, structuresFolder: Folder, propsFolder: Folder, createSpawnLocation: boolean?)
	local rng = Random.new(NarutoLayout.SEED + #z.Id * 17)

	if z.Id == "Naruto_Z1" then
		-- Plataforma visual de entrada; solo crea SpawnLocation si se solicita explícitamente para no chocar con LobbySpawn
		local pad = makePart(Vector3.new(12, 1, 12), NarutoLayout.ToCFrame(orig, 0, 0.5, 14, 0), {
			Name = "NarutoSpawnPad",
			Material = Enum.Material.Slate,
			Color = Palette.CobbleDark,
		})
		pad.Parent = structuresFolder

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

		-- MACRO: Gran Puerta de Konoha cerrando el fondo en f = 110 y muralla extendida
		local gate = NarutoProps.KonohaGate(NarutoLayout.ToCFrame(orig, 0, 0, 110, 0), 184)
		gate.Parent = structuresFolder

		-- Silueta de aldea detrás de la muralla para profundidad al mirar hacia la puerta
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, -68, 0, 146, 0), rng).Parent = structuresFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, 68, 0, 146, 0), rng).Parent = structuresFolder

		-- Taludes orgánicos de piedra para las terrazas laterales (con hueco en f=84 para escaleras)
		NarutoProps.TerraceRetainingWall(NarutoLayout.ToCFrame(orig, -66.5, 0, 54, 0), 116, 8.8, -30, 14, rng).Parent = structuresFolder
		NarutoProps.TerraceRetainingWall(NarutoLayout.ToCFrame(orig, 66.5, 0, 54, 0), 116, 8.8, -30, 14, rng).Parent = structuresFolder

		-- Escalinatas hacia las terrazas laterales
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -60, 0, 84, 90), 10, 8, 7).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 60, 0, 84, -90), 10, 8, 7).Parent = structuresFolder

		-- MESO: Torres de vigía con centro despejado para los 8 puntos de EnemySpawn
		NarutoProps.Watchtower(NarutoLayout.ToCFrame(orig, -34, 0, 56, 14)).Parent = structuresFolder
		NarutoProps.Watchtower(NarutoLayout.ToCFrame(orig, 34, 0, 52, -16)).Parent = structuresFolder

		-- Muros en L en las 4 esquinas (bajos en f=15 para visibilidad isométrica)
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -51, 0, 15, 0), 18, 4.5, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 51, 0, 15, 90), 18, 4.2, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -46, 0, 97, -90), 20, 6.5, true).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 46, 0, 97, 180), 20, 6.0, true).Parent = propsFolder

		-- Troncos, carretas, barriles y grupos de cajas (fuera de los 8 EnemySpawn y del pasillo central)
		NarutoProps.Log(NarutoLayout.ToCFrame(orig, -26, 0, 29, 24), 14).Parent = propsFolder
		NarutoProps.Log(NarutoLayout.ToCFrame(orig, 27, 0, 72, -26), 14).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, -26, 0, 75, 128)).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 25, 0, 29, -38)).Parent = propsFolder

		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, -40, 0, 48, 22), rng).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, -39, 0, 51, 0)).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 40, 0, 44, -18), rng).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 39, 0, 47, 0)).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 29, 0, 34, 40), rng).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 31, 0, 26, 0)).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, -32, 0, 79, 0)).Parent = propsFolder

		-- Bosque orgánico asimétrico en terrazas y fondo detrás del spawn (sin rejillas regulares)
		local leftTreeSpecs = {
			{ -80, -24, 1.35 }, { -98, -12, 1.5 }, { -82, 4, 1.15 }, { -104, 18, 1.4 },
			{ -79, 26, 1.25 }, { -96, 38, 1.45 }, { -83, 48, 1.05 }, { -108, 56, 1.55 },
			{ -80, 68, 1.3 }, { -100, 76, 1.2 }, { -82, 88, 1.4 }, { -110, 94, 1.5 },
			{ -88, 102, 1.15 }, { -114, 12, 1.35 },
		}
		for idx, ts in ipairs(leftTreeSpecs) do
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, ts[1], 8, ts[2], idx * 43), ts[3], rng).Parent = propsFolder
		end

		local rightTreeSpecs = {
			{ 88, 12, 1.0 }, { 106, 22, 1.2 }, { 90, 36, 1.1 }, { 112, 46, 1.3 },
			{ 89, 58, 0.95 }, { 108, 70, 1.25 }, { 92, 82, 1.15 }, { 114, 92, 1.3 },
			{ 96, 102, 1.05 },
		}
		for idx, ts in ipairs(rightTreeSpecs) do
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, ts[1], 8, ts[2], idx * 51), ts[3], rng).Parent = propsFolder
		end

		local backTreeCoords = {
			{ -72, -48, 1.3 }, { -42, -56, 1.45 }, { -14, -64, 1.25 },
			{ 18, -62, 1.3 }, { 48, -54, 1.2 }, { 76, -46, 1.1 },
		}
		for idx, bc in ipairs(backTreeCoords) do
			NarutoProps.Tree(NarutoLayout.ToCFrame(orig, bc[1], 0, bc[2], idx * 37), bc[3], rng).Parent = propsFolder
		end

		-- MICRO: sendero empedrado hacia la puerta, escombros y arbustos en bordes/bases
		for _, pf in ipairs({ 24, 42, 64, 86, 104 }) do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, pf, pf * 7), 5.5, 6, rng).Parent = propsFolder
		end

		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -38, 0, 42, 0), 1.05, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 38, 0, 42, 0), 0.95, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -57, 0, 96, 0), 0.9, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 57, 0, 96, 0), 0.9, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, -61, 0, 32, 0), 1.15, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, 61, 0, 34, 0), 1.05, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, -26, 0, 104, 0), 0.9, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, 26, 0, 104, 0), 0.9, rng).Parent = propsFolder

		local bushCoords = {
			{ -56, -5, 1.2 }, { -34, -8, 1.1 }, { -12, -10, 1.0 }, { 14, -10, 1.0 },
			{ 36, -8, 1.15 }, { 56, -5, 1.2 }, { -62, 60, 1.1 }, { 62, 62, 1.05 },
			{ -30, 105, 1.0 }, { 30, 105, 1.0 },
		}
		for _, bc in ipairs(bushCoords) do
			NarutoProps.Bush(NarutoLayout.ToCFrame(orig, bc[1], 0, bc[2], 0), bc[3], rng).Parent = propsFolder
		end

		-- Atmósfera de Z1: columnas de humo en chimeneas lejanas y hojas/motas de atardecer
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, -56, 20, 154, 0), 1.15).Parent = propsFolder
		NarutoProps.SmokePlume(NarutoLayout.ToCFrame(orig, 80, 20, 154, 0), 1.1).Parent = propsFolder
		NarutoProps.DriftingLeaves(NarutoLayout.ToCFrame(orig, -22, 16, 48, 0), Vector3.new(45, 8, 45)).Parent = propsFolder
		NarutoProps.DriftingLeaves(NarutoLayout.ToCFrame(orig, 22, 16, 72, 0), Vector3.new(45, 8, 45)).Parent = propsFolder

	elseif z.Id == "Naruto_C1" then
		-- Fachadas de casas en Calle de la Aldea (izquierda 2 pisos, derecha 1 piso)
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -26, 0, 132, 90), { Width = 22, Depth = 16, Floors = 2, RoofColor = Palette.RoofRed }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -26, 0, 156, 90), { Width = 20, Depth = 16, Floors = 2, RoofColor = Palette.RoofOrange }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 32, 0, 132, -90), { Width = 20, Depth = 14, Floors = 1, RoofColor = Palette.RoofBlue }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 32, 0, 156, -90), { Width = 20, Depth = 14, Floors = 1, RoofColor = Palette.RoofRed }).Parent = structuresFolder

		for _, pf in ipairs({ 122, 140, 158 }) do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, pf, pf * 5), 4.8, 5, rng).Parent = propsFolder
		end
		NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, -11, 0, 128, 0)).Parent = propsFolder
		NarutoProps.UtilityPole(NarutoLayout.ToCFrame(orig, -11, 0, 142, 0)).Parent = propsFolder
		NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, -11, 0, 154, 0)).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 10.2, 0, 138, 15), rng).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, -10.2, 0, 147, -10)).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 10.2, 0, 152, 22)).Parent = propsFolder

	elseif z.Id == "Naruto_Z2" then
		-- Anillo exterior de casas (altas en izquierda/fondo, retiradas/bajas en derecha/frente)
		NarutoProps.RoundTowerHouse(NarutoLayout.ToCFrame(orig, -88, 0, 200, 0)).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -92, 0, 240, 90), { Width = 26, Depth = 18, Floors = 2, RoofColor = Palette.RoofRed, WaterTank = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -92, 0, 282, 90), { Width = 24, Depth = 18, Floors = 2, RoofColor = Palette.RoofOrange, WaterTank = true, Damaged = true }).Parent = structuresFolder

		-- Casas al fondo (f > 322) mirando hacia Z2 dejando libre el pasillo x ∈ [-12, 12]
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -46, 0, 338, 0), { Width = 28, Depth = 18, Floors = 2, RoofColor = Palette.RoofRed, WaterTank = true }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 46, 0, 338, 0), { Width = 28, Depth = 18, Floors = 2, RoofColor = Palette.RoofBlue, WaterTank = true }).Parent = structuresFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, -80, 0, 358, 0), rng).Parent = structuresFolder
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, 82, 0, 358, 12), rng).Parent = structuresFolder

		-- Lado derecho (+X) retirado y máximo 1 piso para respetar la cámara isométrica (+42, +58, +42)
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 102, 0, 225, -90), { Width = 22, Depth = 16, Floors = 1, RoofColor = Palette.RoofBlue }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 102, 0, 285, -90), { Width = 22, Depth = 16, Floors = 1, RoofColor = Palette.RoofRed, Damaged = true }).Parent = structuresFolder

		-- Muros bajos rotos en las 4 esquinas sin invadir EnemySpawns
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -55, 0, 178, 0), 20, 4.5, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 55, 0, 178, 0), 20, 4.5, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -54, 0, 312, 0), 18, 4.2, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 54, 0, 312, 0), 18, 4.2, false).Parent = propsFolder

		-- Props centrales y microdetalles de Aldea Asediada (despejados de los 8 EnemySpawns)
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, 0, 245, 0), 18).Parent = structuresFolder
		for _, pf in ipairs({ 198, 222, 272, 296 }) do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, pf, pf * 9), 5.2, 6, rng).Parent = propsFolder
		end
		NarutoProps.GroundCracks(NarutoLayout.ToCFrame(orig, -15, 0, 205, 0), 8, rng).Parent = propsFolder
		NarutoProps.RustedTank(NarutoLayout.ToCFrame(orig, -35, 0, 225, 25)).Parent = propsFolder
		NarutoProps.MarketStall(NarutoLayout.ToCFrame(orig, -25, 0, 280, -18)).Parent = propsFolder
		NarutoProps.TimberPile(NarutoLayout.ToCFrame(orig, 25, 0, 285, 32)).Parent = propsFolder
		NarutoProps.CollapsedBuildingCorner(NarutoLayout.ToCFrame(orig, 55, 0, 260, 0)).Parent = structuresFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 25, 0, 205, -50)).Parent = propsFolder

		-- Suministros y escombros en los flancos alejados de los spawns
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, -66, 0, 220, 18), rng).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, -68, 0, 270, 0)).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 66, 0, 220, 20), 1.0, rng).Parent = propsFolder
		NarutoProps.CrateCluster(NarutoLayout.ToCFrame(orig, 66, 0, 270, -24), rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -64, 0, 296, 10), 0.9, rng).Parent = propsFolder

		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -45, 0, 195, 0)).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, 42, 0, 212, 0)).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -32, 0, 300, 0)).Parent = propsFolder

		-- Atmósfera de Z2: columnas de humo en la aldea al fondo y hojas flotantes
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, -64, 24, 344, 0), 1.15).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 74, 24, 344, 0), 1.1).Parent = propsFolder
		NarutoProps.DriftingLeaves(NarutoLayout.ToCFrame(orig, -25, 16, 215, 0), Vector3.new(50, 8, 40)).Parent = propsFolder

	elseif z.Id == "Naruto_C2" then
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -26, 0, 344, 90), { Width = 22, Depth = 16, Floors = 2, RoofColor = Palette.RoofRed }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -26, 0, 368, 90), { Width = 20, Depth = 16, Floors = 2, RoofColor = Palette.RoofOrange }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 32, 0, 352, -90), { Width = 22, Depth = 14, Floors = 1, RoofColor = Palette.RoofBlue }).Parent = structuresFolder
		for _, pf in ipairs({ 332, 350, 368 }) do
			NarutoProps.PathStoneCluster(NarutoLayout.ToCFrame(orig, 0, 0, pf, pf * 7), 4.8, 5, rng).Parent = propsFolder
		end
		NarutoProps.UtilityPole(NarutoLayout.ToCFrame(orig, -11, 0, 340, 0)).Parent = propsFolder
		NarutoProps.UtilityPole(NarutoLayout.ToCFrame(orig, -11, 0, 354, 0)).Parent = propsFolder
		NarutoProps.LampPost(NarutoLayout.ToCFrame(orig, -11, 0, 366, 0)).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 10.2, 0, 342, 0)).Parent = propsFolder
		NarutoProps.Barrel(NarutoLayout.ToCFrame(orig, 10.2, 0, 360, 35)).Parent = propsFolder

	elseif z.Id == "Naruto_Z3" then
		-- Gran Plaza empedrada y Torre del Hokage al fondo-izquierda
		NarutoProps.StonePlazaCircle(NarutoLayout.ToCFrame(orig, 0, 0, 460, 0), 55).Parent = structuresFolder
		NarutoProps.HokageTower(NarutoLayout.ToCFrame(orig, -95, 0, 525, 0)).Parent = structuresFolder

		-- Plataformas elevadas retiradas a x=±84 para respetar >=7 studs del spawn (±68, 460) y oclusión derecha
		NarutoProps.RaisedPlatform(NarutoLayout.ToCFrame(orig, -84, 0, 446, 0), Vector3.new(18, 8, 28)).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -71, 0, 434, 90), 12, 8, 7).Parent = structuresFolder

		NarutoProps.RaisedPlatform(NarutoLayout.ToCFrame(orig, 84, 0, 446, 0), Vector3.new(18, 6, 28)).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 71, 0, 434, -90), 12, 6, 6).Parent = structuresFolder

		-- Arcos de piedra al fondo enmarcando la salida hacia el puente C3
		NarutoProps.StoneArch(NarutoLayout.ToCFrame(orig, -25, 0, 535, 0), true).Parent = structuresFolder
		NarutoProps.StoneArch(NarutoLayout.ToCFrame(orig, 25, 0, 535, 0), true).Parent = structuresFolder

		-- Casas laterales fuera de la plaza (bajas en +X)
		NarutoProps.House(NarutoLayout.ToCFrame(orig, -98, 0, 415, 90), { Width = 24, Depth = 16, Floors = 2, RoofColor = Palette.RoofRed }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 102, 0, 425, -90), { Width = 24, Depth = 16, Floors = 1, RoofColor = Palette.RoofBlue }).Parent = structuresFolder
		NarutoProps.House(NarutoLayout.ToCFrame(orig, 102, 0, 495, -90), { Width = 24, Depth = 16, Floors = 1, RoofColor = Palette.RoofRed, Damaged = true }).Parent = structuresFolder

		-- Muros bajos en esquinas frontales y escombros alrededor de arcos y torre
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -60, 0, 386, 0), 18, 4.0, false).Parent = propsFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 60, 0, 386, 0), 18, 4.0, false).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -36, 0, 532, 18), 1.0, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 36, 0, 532, -14), 1.0, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -66, 0, 515, 25), 1.15, rng).Parent = propsFolder

		-- Props de combate y narrativa en la plaza (despejando spawns)
		NarutoProps.FallenUprootedTree(NarutoLayout.ToCFrame(orig, -25, 0, 500, -35)).Parent = propsFolder
		NarutoProps.CollapsedRoof(NarutoLayout.ToCFrame(orig, 25, 0, 505, 18)).Parent = propsFolder
		NarutoProps.RustedTank(NarutoLayout.ToCFrame(orig, -36, 0, 440, -15)).Parent = propsFolder
		NarutoProps.Cart(NarutoLayout.ToCFrame(orig, 24, 0, 412, -35)).Parent = propsFolder
		NarutoProps.BrokenColumn(NarutoLayout.ToCFrame(orig, 12, 0, 430, 20)).Parent = propsFolder
		NarutoProps.PawPrint(NarutoLayout.ToCFrame(orig, 30, 0.50, 455, -20)).Parent = propsFolder
		NarutoProps.PawPrint(NarutoLayout.ToCFrame(orig, 38, 0.50, 440, -25)).Parent = propsFolder
		NarutoProps.GroundCracks(NarutoLayout.ToCFrame(orig, -15, 0, 415, 0), 9, rng).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, -48, 0, 396, 0)).Parent = propsFolder
		NarutoProps.Campfire(NarutoLayout.ToCFrame(orig, 48, 0, 400, 0)).Parent = propsFolder

		-- Atmósfera de Z3: humo en el borde lejano y polvo suspendido en la plaza
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, -58, 28, 560, 0), 1.2).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 35, 16, 565, 0), 1.15).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 0, 14, 460, 0), Vector3.new(75, 10, 75), false).Parent = propsFolder

	elseif z.Id == "Naruto_C3" then
		-- Puente sobre la grieta con losas, pretil bajo en -X y bordillo mínimo en +X
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 556, 0), 24).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 584, 0), 24).Parent = structuresFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, -14.5, 0, 570, 90), 52, 3.5, false).Parent = structuresFolder
		NarutoProps.RuinedStoneWall(NarutoLayout.ToCFrame(orig, 14.5, 0, 570, 90), 52, 1.8, false).Parent = propsFolder
		NarutoProps.BrokenPipes(NarutoLayout.ToCFrame(orig, -17, -3.5, 568, 12)).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 10, 0, 558, 0), 0.9, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -10, 0, 582, 0), 0.9, rng).Parent = propsFolder

	elseif z.Id == "Naruto_Z4" then
		-- Campo Devastado: esqueleto de hormigón, muro ladrillo desplazado de spawns y franjas empedradas
		NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, -40, 0, 700, 14)).Parent = structuresFolder
		NarutoProps.BrickWallRuin(NarutoLayout.ToCFrame(orig, 48, 0, 700, -20)).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, -64, 0, 660, 90), 12, 8, 7).Parent = structuresFolder
		NarutoProps.StoneStairs(NarutoLayout.ToCFrame(orig, 64, 0, 660, -90), 12, 8, 7).Parent = structuresFolder

		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 630, 0), 34).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 680, 0), 34).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 730, 0), 34).Parent = structuresFolder

		NarutoProps.FallenUprootedTree(NarutoLayout.ToCFrame(orig, -20, 0, 690, 20)).Parent = propsFolder
		NarutoProps.CollapsedRoof(NarutoLayout.ToCFrame(orig, 25, 0, 686, -16)).Parent = propsFolder
		NarutoProps.BrokenPipes(NarutoLayout.ToCFrame(orig, -32, -2.5, 635, 18)).Parent = propsFolder
		NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, -52, 0, 618, 25), 1.0).Parent = propsFolder
		NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, 52, 0, 618, -30), 1.0).Parent = propsFolder

		-- Rocas y escombros en los flancos rocosos lejos de los EnemySpawns
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, -72, 0, 650, 22), 1.2, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -72, 0, 710, -15), 1.0, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, 74, 0, 655, -28), 1.1, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 74, 0, 715, 12), 1.0, rng).Parent = propsFolder

		-- 8 varillas negras sueltas clavadas en los bordes del campo
		local rodCoords = {
			{ X = -72, F = 635, Tilt = 22 },
			{ X = -76, F = 698, Tilt = -18 },
			{ X = -70, F = 735, Tilt = 24 },
			{ X = -58, F = 748, Tilt = 15 },
			{ X = 70, F = 640, Tilt = -20 },
			{ X = 72, F = 705, Tilt = 18 },
			{ X = 60, F = 748, Tilt = -16 },
			{ X = -28, F = 744, Tilt = 26 },
		}
		for _, rc in ipairs(rodCoords) do
			NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, rc.X, 0, rc.F, 0), 22, rc.Tilt).Parent = propsFolder
		end

		-- Atmósfera de Z4: columnas de humo en el horizonte y polvo con brasas cálidas
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, -68, 22, 785, 0), 1.2).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 72, 22, 785, 0), 1.2).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 0, 14, 680, 0), Vector3.new(75, 10, 80), true).Parent = propsFolder

	elseif z.Id == "Naruto_C4" then
		-- Borde del cráter con losas de entrada/salida, rocas y varillas clavadas
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 778, 0), 24).Parent = structuresFolder
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 820, 0), 24).Parent = structuresFolder
		NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, -16, 4, 785, 0), 20, 22).Parent = propsFolder
		NarutoProps.SteelRod(NarutoLayout.ToCFrame(orig, 16, 4, 800, 0), 18, -20).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, -11, 0, 774, 0), 1.0, rng).Parent = propsFolder
		NarutoProps.Rock(NarutoLayout.ToCFrame(orig, 11, 0, 806, 0), 1.0, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -13, 0, 792, 15), 0.85, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 13, 0, 792, -15), 0.85, rng).Parent = propsFolder

	elseif z.Id == "Naruto_Z5" then
		-- Cráter del Jefe: entrada empedrada, racimos de varillas gigantes y ruinas despejando spawns
		NarutoProps.StonePavedStrip(NarutoLayout.ToCFrame(orig, 0, 0, 830, 0), 26).Parent = structuresFolder
		NarutoProps.RuinedHouse(NarutoLayout.ToCFrame(orig, -52, 0, 870, 25)).Parent = structuresFolder
		NarutoProps.ConcreteSkeleton(NarutoLayout.ToCFrame(orig, 36, 0, 995, -20)).Parent = structuresFolder
		NarutoProps.BrickWallRuin(NarutoLayout.ToCFrame(orig, 52, 0, 902, -40)).Parent = structuresFolder

		NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, -58, 0, 976, 20), 6, rng).Parent = propsFolder
		NarutoProps.SteelRodCluster(NarutoLayout.ToCFrame(orig, 62, 0, 970, -20), 6, rng).Parent = propsFolder
		NarutoProps.GroundCracks(NarutoLayout.ToCFrame(orig, 0, 0, 920, 0), 42, rng).Parent = propsFolder

		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, -42, 0, 876, 18), 1.05, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 30, 0, 986, -22), 1.05, rng).Parent = propsFolder
		NarutoProps.RubblePile(NarutoLayout.ToCFrame(orig, 46, 0, 912, 10), 1.0, rng).Parent = propsFolder

		local slabPositions = {
			{ X = -62, F = 930, Yaw = 40 },
			{ X = 72, F = 916, Yaw = -35 },
			{ X = -38, F = 1002, Yaw = 12 },
			{ X = 32, F = 845, Yaw = -15 },
			{ X = -78, F = 925, Yaw = 26 },
			{ X = 78, F = 948, Yaw = -24 },
		}
		for _, sp in ipairs(slabPositions) do
			NarutoProps.RockSlab(NarutoLayout.ToCFrame(orig, sp.X, 0, sp.F, sp.Yaw), 1.1).Parent = propsFolder
		end

		-- Atmósfera del Cráter: humo de chimeneas tras el borde y ceniza/brasas en el aire
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, -86, 36, 1025, 0), 1.35).Parent = propsFolder
		NarutoProps.BattleSmokePlume(NarutoLayout.ToCFrame(orig, 82, 36, 1025, 0), 1.35).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, -25, 15, 915, 0), Vector3.new(55, 10, 55), true).Parent = propsFolder
		NarutoProps.DustAshVolume(NarutoLayout.ToCFrame(orig, 25, 15, 935, 0), Vector3.new(55, 10, 55), true).Parent = propsFolder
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

	-- Parentear por subcarpetas pequeñas con yield entre cada una
	structuresFolder.Parent = zoneModel
	task.wait()
	propsFolder.Parent = zoneModel
	task.wait()
	boundsFolder.Parent = zoneModel
	markersFolder.Parent = zoneModel
	task.wait()

	return zoneModel
end

-- Construye el telón de fondo exterior (casas de 2ª fila y bosque perimetral)
local function buildBackdrop(stage: Model, orig: Vector3)
	local backdrop = Instance.new("Folder")
	backdrop.Name = "Backdrop"

	-- Segunda fila de casas detrás del lado izquierdo (-X) y fondo de Z2/Z3
	local roofColors = { Palette.RoofRed, Palette.RoofBlue, Palette.RoofOrange }
	for i = 1, 7 do
		local fPos = 155 + (i - 1) * 55
		local rc = roofColors[(i % #roofColors) + 1]
		NarutoProps.SimpleBackdropHouse(NarutoLayout.ToCFrame(orig, -135, 0, fPos, -90), 26, 20, 20, rc).Parent = backdrop
	end
	for i = 1, 4 do
		local xPos = -75 + (i - 1) * 50
		if math.abs(xPos) > 18 then
			NarutoProps.SimpleBackdropHouse(NarutoLayout.ToCFrame(orig, xPos, 0, 368, 180), 26, 18, 18, roofColors[(i % 3) + 1]).Parent = backdrop
		end
	end

	-- Anillo lejano de árboles y caserío secundario rodeando el horizonte exterior
	local rng = Random.new(NarutoLayout.SEED + 99)
	for _, fCluster in ipairs({ 220, 310, 410, 500 }) do
		NarutoProps.DistantVillageCluster(NarutoLayout.ToCFrame(orig, -130, 0, fCluster, 90), rng).Parent = backdrop
	end
	for i = 1, 14 do
		local fPos = -30 + (i - 1) * 80
		NarutoProps.Tree(NarutoLayout.ToCFrame(orig, -155 - rng:NextNumber(0, 12), 0, fPos, rng:NextNumber(0, 360)), 1.4, rng).Parent = backdrop
		NarutoProps.Tree(NarutoLayout.ToCFrame(orig, 145 + rng:NextNumber(0, 15), 0, fPos, rng:NextNumber(0, 360)), 1.2, rng).Parent = backdrop
	end

	-- Hito macro 3D de Monte Hokage cuando existe la plantilla en Assets
	local hokageMtn = NarutoProps.HokageMountain(NarutoLayout.ToCFrame(orig, -238, -2, 395, 0))
	if hokageMtn then
		hokageMtn.Parent = backdrop
	end

	backdrop.Parent = stage
	task.wait()
end

-- Construye el escenario completo Naruto en Workspace
function NarutoStage.Build(options: BuildOptions?): Model
	local orig = (options and options.Origin) or NarutoLayout.DEFAULT_ORIGIN
	local geomOrig = orig + Vector3.new(0, NarutoLayout.GROUND_Y, 0)
	local shouldApplyLighting = if options and options.ApplyLighting ~= nil then options.ApplyLighting else true
	local createSpawnLocation = (options ~= nil and options.CreateSpawnLocation == true)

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

	buildBackdrop(stage, geomOrig)
	return stage
end

-- Mapea la ronda (1..5) al ID de zona correspondiente en NarutoStage
function NarutoStage.GetZoneIdForRound(roundNum: number): string
	local idx = math.clamp(roundNum, 1, #NarutoStage.ROUND_ZONES)
	return NarutoStage.ROUND_ZONES[idx]
end

-- Posición segura de entrada para teletransportar jugadores al iniciar una zona
function NarutoStage.GetZoneEntryPosition(zoneId: string, origin: Vector3?): Vector3
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local entryFByZone: { [string]: number } = {
		Naruto_Z1 = 14,
		Naruto_Z2 = 186,
		Naruto_Z3 = 396,
		Naruto_Z4 = 616,
		Naruto_Z5 = 844,
	}
	local z = NarutoLayout.Zones[zoneId]
	local entryF = entryFByZone[zoneId] or (if z then z.MinF + 16 else 14)
	return NarutoLayout.ToWorld(orig, 0, NarutoLayout.GROUND_Y + 3, entryF)
end

-- Posición mundial del portal de salida de la zona (nil en la sala del jefe final)
function NarutoStage.GetZoneExitPosition(zoneId: string, origin: Vector3?): Vector3?
	local orig = origin or NarutoLayout.DEFAULT_ORIGIN
	local z = NarutoLayout.Zones[zoneId]
	if not z or not z.ExitWidth then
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

-- Obtiene los puntos de spawn de enemigos dentro de la zona construida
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

-- Obtiene la posición de spawn del jefe en la zona (o su centro como respaldo)
function NarutoStage.GetBossSpawn(stage: Model, zoneId: string, origin: Vector3?): Vector3
	local zoneModel = stage:FindFirstChild(zoneId)
	local markers = if zoneModel then zoneModel:FindFirstChild("Markers") else nil
	local bossMarker = if markers then markers:FindFirstChild("BossSpawn") else nil
	if bossMarker and bossMarker:IsA("BasePart") then
		return bossMarker.Position + Vector3.new(0, 1, 0)
	end
	return NarutoStage.GetZoneBounds(zoneId, origin).Center
end

-- Bloquea o desbloquea las compuertas físicas de entrada/salida de una zona
function NarutoStage.SetZoneGatesLocked(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean)
	local zoneModel = stage:FindFirstChild(zoneId)
	local bounds = if zoneModel then zoneModel:FindFirstChild("Bounds") else nil
	if not bounds then
		return
	end

	local entryGate = bounds:FindFirstChild("ZoneGate_Entry")
	if entryGate and entryGate:IsA("BasePart") then
		entryGate.CanCollide = lockEntry
		entryGate.Transparency = if lockEntry then 0.55 else 1
	end

	local exitGate = bounds:FindFirstChild("ZoneGate_Exit")
	if exitGate and exitGate:IsA("BasePart") then
		exitGate.CanCollide = lockExit
		exitGate.Transparency = if lockExit then 0.55 else 1
	end
end

return NarutoStage
