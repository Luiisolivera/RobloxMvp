--!strict
-- Ambientación temática de la Mazmorra de Maná (Black Clover) sobre la Arena central.
-- Mantiene el suelo totalmente despejado para combate ágil y PathfindingService.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BlackCloverArena = {}

local PROPS_FOLDER_NAME = "BlackCloverDungeonProps"
local ATMOSPHERE_NAME = "BlackCloverAtmosphere"
local BLOOM_NAME = "BlackCloverBloom"

local DEFAULT_FLOOR_COLOR = Color3.fromRGB(44, 46, 62)
local DEFAULT_RING_COLOR = Color3.fromRGB(70, 170, 255)
local DEFAULT_PILLAR_LIGHT_COLOR = Color3.fromRGB(90, 190, 255)

local BC_FLOOR_COLOR = Color3.fromRGB(42, 44, 56)
local BC_RING_COLOR = Color3.fromRGB(215, 45, 75)
local BC_GOLD_COLOR = Color3.fromRGB(218, 148, 52)
local BC_VIOLET_COLOR = Color3.fromRGB(130, 52, 185)
local BC_STONE_COLOR = Color3.fromRGB(54, 50, 64)

local function makePart(parent: Instance, name: string, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function getArenaFolder(): Folder?
	local demoMap = workspace:FindFirstChild("DemoMap")
	local arena = demoMap and demoMap:FindFirstChild("Arena")
	return if arena and arena:IsA("Folder") then arena else nil
end

local function recolorBaseArena(isBlackClover: boolean)
	local arena = getArenaFolder()
	if not arena then return end
	local floor = arena:FindFirstChild("ArenaFloor")
	if floor and floor:IsA("BasePart") then
		floor.Color = if isBlackClover then BC_FLOOR_COLOR else DEFAULT_FLOOR_COLOR
	end
	local ring = arena:FindFirstChild("ArenaCenterRing")
	if ring and ring:IsA("BasePart") then
		ring.Color = if isBlackClover then BC_RING_COLOR else DEFAULT_RING_COLOR
		ring.Transparency = if isBlackClover then 0.35 else 0.55
	end
	for _, child in arena:GetChildren() do
		if child:IsA("BasePart") and string.sub(child.Name, 1, 12) == "PillarLight_" then
			child.Color = if isBlackClover then BC_RING_COLOR else DEFAULT_PILLAR_LIGHT_COLOR
		end
	end
end

function BlackCloverArena.ApplyLighting()
	-- Limpiar efectos de iluminación de otros universos antes de aplicar los de Black Clover
	for _, effectName in ipairs({ "NarutoColorCorrection", "NarutoBloom", "NarutoSunRays", ATMOSPHERE_NAME, BLOOM_NAME }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then eff:Destroy() end
	end
	local oldAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if oldAtmo then oldAtmo:Destroy() end

	Lighting.Ambient = Color3.fromRGB(62, 46, 72)
	Lighting.OutdoorAmbient = Color3.fromRGB(85, 62, 92)
	Lighting.Brightness = 2.1
	Lighting.ClockTime = 19.2
	Lighting.FogColor = Color3.fromRGB(26, 16, 30)
	Lighting.FogEnd = 360

	local atmo = Instance.new("Atmosphere")
	atmo.Name = ATMOSPHERE_NAME
	atmo.Density = 0.28
	atmo.Offset = 0.12
	atmo.Color = Color3.fromRGB(95, 58, 88)
	atmo.Decay = Color3.fromRGB(38, 22, 42)
	atmo.Glare = 0.15
	atmo.Haze = 1.2
	atmo.Parent = Lighting

	-- Bloom equilibrado para que el fuego marrón/dorado de Vetto y las runas destaquen
	local bloom = Instance.new("BloomEffect")
	bloom.Name = BLOOM_NAME
	bloom.Enabled = true
	bloom.Threshold = 1.1
	bloom.Intensity = 0.55
	bloom.Size = 20
	bloom.Parent = Lighting
end

local function buildRuneFloor(parent: Folder, center: Vector3, radius: number)
	-- Anillos concéntricos al ras del suelo (sin colisión) simulando un sello rúnico de Mazmorra de Maná
	for _, spec in ipairs({
		{ Name = "RuneRingOuter", Diam = radius * 1.55, Color = BC_VIOLET_COLOR, Trans = 0.52 },
		{ Name = "RuneRingMid", Diam = radius * 1.05, Color = BC_RING_COLOR, Trans = 0.45 },
		{ Name = "RuneRingInner", Diam = 34, Color = BC_GOLD_COLOR, Trans = 0.40 },
		{ Name = "RuneRingCore", Diam = 14, Color = BC_RING_COLOR, Trans = 0.35 },
	}) do
		local ring = makePart(parent, spec.Name, {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, spec.Diam, spec.Diam),
			CFrame = CFrame.new(center + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = spec.Color,
			Material = Enum.Material.Neon,
			Transparency = spec.Trans,
		})
		-- Recorte interior oscuro para dar aspecto de anillo rúnico hueco
		if spec.Diam >= 14 then
			makePart(parent, spec.Name .. "_Cut", {
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.13, spec.Diam - 1.5, spec.Diam - 1.5),
				CFrame = ring.CFrame,
				Color = BC_FLOOR_COLOR,
				Material = Enum.Material.Slate,
				Transparency = 0,
			})
		end
	end

	-- 8 radios rúnicos diagonales
	for i = 0, 7 do
		local angle = (i / 8) * math.pi * 2
		local len = radius * 0.72
		local pos = center + Vector3.new(math.cos(angle) * (len * 0.5), 0.09, math.sin(angle) * (len * 0.5))
		makePart(parent, "RuneSpoke_" .. i, {
			Size = Vector3.new(0.55, 0.06, len),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, -angle + math.pi * 0.5, 0),
			Color = if i % 2 == 0 then BC_GOLD_COLOR else BC_RING_COLOR,
			Material = Enum.Material.Neon,
			Transparency = 0.58,
		})
	end
end

local function buildPerimeterDecor(parent: Folder, center: Vector3, radius: number)
	local numSegments = 12
	local crystalPalette = { BC_RING_COLOR, BC_VIOLET_COLOR, BC_GOLD_COLOR }

	-- 12 cúmulos de cristales de maná alrededor del perímetro
	for i = 1, numSegments do
		local angle = (i / numSegments) * math.pi * 2
		local basePos = center + Vector3.new(math.cos(angle) * (radius - 2.2), 0, math.sin(angle) * (radius - 2.2))
		local color = crystalPalette[(i - 1) % #crystalPalette + 1]

		for j = 1, 3 do
			local spread = (j - 2) * 0.35
			local h = if j == 2 then 8.5 else 5.2
			local w = if j == 2 then 1.9 else 1.3
			local crystal = makePart(parent, string.format("ManaCrystal_%d_%d", i, j), {
				Size = Vector3.new(w, h, w),
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(angle + spread) * 2.1, h * 0.42, math.sin(angle + spread) * 2.1))
					* CFrame.Angles(math.rad((j - 2) * 14), -angle, math.rad((j % 2 == 0 and 12 or -14))),
				Color = color,
				Material = Enum.Material.Neon,
				Transparency = 0.18,
			})
			if j == 2 and i % 2 == 0 then
				local light = Instance.new("PointLight")
				light.Color = color
				light.Brightness = 2.0
				light.Range = 28
				light.Shadows = false
				light.Parent = crystal
			end
		end
	end

	-- 6 arcos altos de piedra antigua uniendo pares de pilares perimetrales
	for i = 1, numSegments, 2 do
		local a1 = (i / numSegments) * math.pi * 2
		local a2 = ((i + 1) / numSegments) * math.pi * 2
		local p1 = center + Vector3.new(math.cos(a1) * (radius - 2), 11.5, math.sin(a1) * (radius - 2))
		local p2 = center + Vector3.new(math.cos(a2) * (radius - 2), 11.5, math.sin(a2) * (radius - 2))
		local mid = (p1 + p2) * 0.5 + Vector3.new(0, 2.2, 0)
		local span = (p2 - p1).Magnitude
		makePart(parent, "DungeonArch_" .. i, {
			Size = Vector3.new(2.8, 2.2, span + 2.5),
			CFrame = CFrame.lookAt(mid, p2 + Vector3.new(0, 2.2, 0)),
			Color = BC_STONE_COLOR,
			Material = Enum.Material.Slate,
		})
	end

	-- 4 braseros perimetrales con chispas/brasas de maná
	for i = 0, 3 do
		local angle = (i / 4) * math.pi * 2 + math.pi * 0.25
		local bPos = center + Vector3.new(math.cos(angle) * (radius - 10), 2.5, math.sin(angle) * (radius - 10))
		makePart(parent, "BrazierBase_" .. i, {
			Size = Vector3.new(2.8, 5.0, 2.8),
			Position = bPos,
			Color = BC_STONE_COLOR,
			Material = Enum.Material.Slate,
		})
		local flame = makePart(parent, "BrazierCore_" .. i, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.2, 2.2, 2.2),
			Position = bPos + Vector3.new(0, 3.2, 0),
			Color = if i % 2 == 0 then BC_GOLD_COLOR else BC_RING_COLOR,
			Material = Enum.Material.Neon,
			Transparency = 0.2,
		})
		local light = Instance.new("PointLight")
		light.Color = flame.Color
		light.Brightness = 2.4
		light.Range = 26
		light.Shadows = false
		light.Parent = flame
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.fromHex("ffcf70"), flame.Color)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Rate = 14
		pe.Speed = NumberRange.new(3, 6)
		pe.SpreadAngle = Vector2.new(18, 18)
		pe.LightEmission = 0.7
		pe.Parent = flame
	end
end

-- Cristales de maná frágiles destructibles (ej. Media luna Kamaitachi y Halcón Blanco de BC_WindSpirit)
local FRAGILE_CRYSTAL_ANGLES = { 30, 82, 138, 222, 298, 330 }

local function buildFragileManaCrystals(parent: Folder, center: Vector3, radius: number)
	local oldFolder = parent:FindFirstChild("FragileManaCrystals")
	if oldFolder then
		oldFolder:Destroy()
	end

	local crystalsFolder = Instance.new("Folder")
	crystalsFolder.Name = "FragileManaCrystals"
	crystalsFolder.Parent = parent

	local ringDist = radius * 0.56
	local emeraldColor = Color3.fromRGB(68, 242, 158)

	for i, angleDeg in ipairs(FRAGILE_CRYSTAL_ANGLES) do
		local angle = math.rad(angleDeg)
		local pos = center + Vector3.new(math.cos(angle) * ringDist, 0, math.sin(angle) * ringDist)
		local color = if i % 2 == 1 then emeraldColor else BC_VIOLET_COLOR

		local crystalModel = Instance.new("Model")
		crystalModel.Name = "FragileManaCrystal_" .. tostring(i)

		local base = makePart(crystalModel, "CrystalPedestal", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.8, 3.8, 3.8),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = BC_STONE_COLOR,
			Material = Enum.Material.Slate,
			CanCollide = true,
			CanQuery = true,
			CastShadow = true,
		})

		local core = makePart(crystalModel, "CrystalCore", {
			Size = Vector3.new(2.4, 5.4, 2.4),
			CFrame = CFrame.new(pos + Vector3.new(0, 3.1, 0)) * CFrame.Angles(0, angle, 0),
			Color = color,
			Material = Enum.Material.Glass,
			Transparency = 0.16,
			CanCollide = true,
			CanQuery = true,
			CastShadow = true,
		})
		crystalModel.PrimaryPart = core

		makePart(crystalModel, "CrystalShardL", {
			Size = Vector3.new(1.1, 3.4, 1.1),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(angle + 1.2) * 1.15, 2.0, math.sin(angle + 1.2) * 1.15))
				* CFrame.Angles(math.rad(16), -angle, math.rad(-20)),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
		})
		makePart(crystalModel, "CrystalShardR", {
			Size = Vector3.new(1.0, 2.9, 1.0),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(angle - 1.3) * 1.1, 1.75, math.sin(angle - 1.3) * 1.1))
				* CFrame.Angles(math.rad(-14), -angle, math.rad(18)),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
		})

		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = 1.4
		light.Range = 14
		light.Shadows = false
		light.Parent = core

		-- Asegurar que el pivote y el tamaño sean accesibles para BreakFragileObstacles
		local _ = base
		crystalModel:SetAttribute("FragileObstacle", true)
		CollectionService:AddTag(crystalModel, "FragileObstacle")
		crystalModel.Parent = crystalsFolder
	end
end

function BlackCloverArena.Activate()
	BlackCloverArena.ApplyLighting()
	recolorBaseArena(true)

	local arenaCenter = Config.Game.ArenaCenter - Vector3.new(0, 6, 0)
	local radius = Config.Game.ArenaRadius

	local existing = workspace:FindFirstChild(PROPS_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		buildFragileManaCrystals(existing, arenaCenter, radius)
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = PROPS_FOLDER_NAME
	folder.Parent = workspace

	buildRuneFloor(folder, arenaCenter, radius)
	buildPerimeterDecor(folder, arenaCenter, radius)
	buildFragileManaCrystals(folder, arenaCenter, radius)
end

function BlackCloverArena.Deactivate()
	local existing = workspace:FindFirstChild(PROPS_FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	for _, effectName in ipairs({ ATMOSPHERE_NAME, BLOOM_NAME }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then eff:Destroy() end
	end
	recolorBaseArena(false)
end

return BlackCloverArena
