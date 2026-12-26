--!strict
-- Construye proceduralmente el Lobby con la Grieta y la Arena básica de combate

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapBuilder = {}

local function createPart(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

function MapBuilder.SetupLighting()
	-- Limpiar efectos de iluminación de universos alternativos (ej. Naruto)
	for _, effectName in ipairs({ "NarutoColorCorrection", "NarutoBloom", "NarutoSunRays" }) do
		local eff = Lighting:FindFirstChild(effectName)
		if eff then
			eff:Destroy()
		end
	end
	local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if existingAtmosphere then
		existingAtmosphere:Destroy()
	end

	Lighting.Ambient = Color3.fromRGB(70, 65, 95)
	Lighting.OutdoorAmbient = Color3.fromRGB(95, 90, 125)
	Lighting.Brightness = 2.0
	Lighting.ClockTime = 17.5
	Lighting.GeographicLatitude = 41.733
	Lighting.ExposureCompensation = 0
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.FogColor = Color3.fromRGB(28, 22, 48)
	Lighting.FogEnd = 450
end

function MapBuilder.Build(): { RiftPrompt: ProximityPrompt, VettoPrompt: ProximityPrompt, ZabuzaPrompt: ProximityPrompt, NextRoundPortal: Model, NextRoundPrompt: ProximityPrompt }
	MapBuilder.SetupLighting()

	-- Limpiar baseplate por defecto si existe
	local oldBaseplate = workspace:FindFirstChild("Baseplate")
	if oldBaseplate then
		oldBaseplate:Destroy()
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "DemoMap"
	mapFolder.Parent = workspace

	--------------------------------------------------------------------
	-- 1. LOBBY CON GRIETA ESPACIO-TEMPORAL
	--------------------------------------------------------------------
	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = mapFolder

	local lobbyCenter = Config.Game.LobbyPosition - Vector3.new(0, 6, 0)

	createPart({
		Name = "LobbyFloor",
		Size = Vector3.new(70, 4, 70),
		Position = lobbyCenter + Vector3.new(0, -2, 0),
		Color = Color3.fromRGB(36, 38, 54),
		Material = Enum.Material.SmoothPlastic,
	}, lobbyFolder)

	-- Borde neón del lobby
	createPart({
		Name = "LobbyTrim",
		Size = Vector3.new(72, 1, 72),
		Position = lobbyCenter + Vector3.new(0, -3.6, 0),
		Color = Color3.fromRGB(115, 70, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, lobbyFolder)

	-- SpawnLocation en el Lobby
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "LobbySpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.Position = lobbyCenter + Vector3.new(0, 0.5, -18)
	spawnLoc.Color = Color3.fromRGB(75, 85, 130)
	spawnLoc.Material = Enum.Material.SmoothPlastic
	spawnLoc.Neutral = true
	spawnLoc.Parent = lobbyFolder

	if Config.Gallery.Enabled then
		task.spawn(function()
			require(script.Parent.Maps.Gallery.Gallery).Build(lobbyFolder, lobbyCenter, mapFolder)
		end)
	end

	-- Grieta Espacio-Temporal (Portal de entrada)
	local riftPos = lobbyCenter + Vector3.new(0, 7.5, 16)
	local riftCore = createPart({
		Name = "RiftPortal",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(9, 13, 3.5),
		Position = riftPos,
		Color = Color3.fromRGB(140, 60, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
	}, lobbyFolder)

	local riftLight = Instance.new("PointLight")
	riftLight.Color = Color3.fromRGB(160, 90, 255)
	riftLight.Brightness = 3
	riftLight.Range = 28
	riftLight.Parent = riftCore

	local riftParticles = Instance.new("ParticleEmitter")
	riftParticles.Color = ColorSequence.new(Color3.fromRGB(170, 90, 255), Color3.fromRGB(80, 220, 255))
	riftParticles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	riftParticles.Lifetime = NumberRange.new(0.8, 1.5)
	riftParticles.Rate = 28
	riftParticles.Speed = NumberRange.new(2, 6)
	riftParticles.SpreadAngle = Vector2.new(180, 180)
	riftParticles.Parent = riftCore

	-- Letrero flotante sobre la Grieta
	local riftGui = Instance.new("BillboardGui")
	riftGui.Size = UDim2.new(0, 260, 0, 60)
	riftGui.StudsOffset = Vector3.new(0, 9, 0)
	riftGui.AlwaysOnTop = true
	riftGui.Parent = riftCore

	local riftLabel = Instance.new("TextLabel")
	riftLabel.Size = UDim2.fromScale(1, 1)
	riftLabel.BackgroundTransparency = 1
	riftLabel.Text = "GRIETA ESPACIO-TEMPORAL\n[Acércate para entrar]"
	riftLabel.TextColor3 = Color3.fromRGB(235, 220, 255)
	riftLabel.TextStrokeTransparency = 0.2
	riftLabel.Font = Enum.Font.GothamBold
	riftLabel.TextScaled = true
	riftLabel.Parent = riftGui

	local riftPrompt = Instance.new("ProximityPrompt")
	riftPrompt.ActionText = "Entrar a la Grieta"
	riftPrompt.ObjectText = "Grieta Dimensional"
	riftPrompt.HoldDuration = 0.25
	riftPrompt.MaxActivationDistance = 14
	riftPrompt.Parent = riftCore

	-- Portal directo de desafío: Minijefe Vetto en Mazmorra de Maná (Black Clover)
	local vettoPos = lobbyCenter + Vector3.new(24, 7.5, 16)
	local vettoCore = createPart({
		Name = "VettoChallengePortal",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8.2, 11.8, 3.2),
		Position = vettoPos,
		Color = Color3.fromRGB(210, 92, 34),
		Material = Enum.Material.Neon,
		Transparency = 0.16,
		CanCollide = false,
	}, lobbyFolder)

	local vettoLight = Instance.new("PointLight")
	vettoLight.Color = Color3.fromRGB(235, 120, 42)
	vettoLight.Brightness = 3.2
	vettoLight.Range = 26
	vettoLight.Parent = vettoCore

	local vettoParticles = Instance.new("ParticleEmitter")
	vettoParticles.Color = ColorSequence.new(Color3.fromRGB(255, 205, 110), Color3.fromRGB(165, 38, 62))
	vettoParticles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	vettoParticles.Lifetime = NumberRange.new(0.7, 1.3)
	vettoParticles.Rate = 26
	vettoParticles.Speed = NumberRange.new(2, 6)
	vettoParticles.SpreadAngle = Vector2.new(180, 180)
	vettoParticles.Parent = vettoCore

	local vettoGui = Instance.new("BillboardGui")
	vettoGui.Size = UDim2.new(0, 270, 0, 62)
	vettoGui.StudsOffset = Vector3.new(0, 8.6, 0)
	vettoGui.AlwaysOnTop = true
	vettoGui.Parent = vettoCore

	local vettoLabel = Instance.new("TextLabel")
	vettoLabel.Size = UDim2.fromScale(1, 1)
	vettoLabel.BackgroundTransparency = 1
	vettoLabel.Text = "MAZMORRA DE MANÁ · VETTO\n[Minijefe Black Clover]"
	vettoLabel.TextColor3 = Color3.fromRGB(255, 215, 145)
	vettoLabel.TextStrokeTransparency = 0.18
	vettoLabel.Font = Enum.Font.GothamBold
	vettoLabel.TextScaled = true
	vettoLabel.Parent = vettoGui

	local vettoPrompt = Instance.new("ProximityPrompt")
	vettoPrompt.ActionText = "Enfrentar a Vetto"
	vettoPrompt.ObjectText = "Mazmorra de Maná (Black Clover)"
	vettoPrompt.HoldDuration = 0.25
	vettoPrompt.MaxActivationDistance = 14
	vettoPrompt.Parent = vettoCore

	-- Portal directo de desafío: Minijefe Zabuza en Valle del Chakra (Naruto)
	local zabuzaPos = lobbyCenter + Vector3.new(-24, 7.5, 16)
	local zabuzaCore = createPart({
		Name = "ZabuzaChallengePortal",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8.2, 11.8, 3.2),
		Position = zabuzaPos,
		Color = Color3.fromRGB(46, 164, 223),
		Material = Enum.Material.Neon,
		Transparency = 0.16,
		CanCollide = false,
	}, lobbyFolder)

	local zabuzaLight = Instance.new("PointLight")
	zabuzaLight.Color = Color3.fromRGB(129, 206, 233)
	zabuzaLight.Brightness = 3.2
	zabuzaLight.Range = 26
	zabuzaLight.Parent = zabuzaCore

	local zabuzaParticles = Instance.new("ParticleEmitter")
	zabuzaParticles.Color = ColorSequence.new(Color3.fromRGB(221, 250, 255), Color3.fromRGB(22, 102, 152))
	zabuzaParticles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	zabuzaParticles.Lifetime = NumberRange.new(0.7, 1.3)
	zabuzaParticles.Rate = 26
	zabuzaParticles.Speed = NumberRange.new(2, 6)
	zabuzaParticles.SpreadAngle = Vector2.new(180, 180)
	zabuzaParticles.Parent = zabuzaCore

	local zabuzaGui = Instance.new("BillboardGui")
	zabuzaGui.Size = UDim2.new(0, 270, 0, 62)
	zabuzaGui.StudsOffset = Vector3.new(0, 8.6, 0)
	zabuzaGui.AlwaysOnTop = true
	zabuzaGui.Parent = zabuzaCore

	local zabuzaLabel = Instance.new("TextLabel")
	zabuzaLabel.Size = UDim2.fromScale(1, 1)
	zabuzaLabel.BackgroundTransparency = 1
	zabuzaLabel.Text = "VALLE DEL CHAKRA · ZABUZA\n[Minijefe Naruto]"
	zabuzaLabel.TextColor3 = Color3.fromRGB(185, 240, 255)
	zabuzaLabel.TextStrokeTransparency = 0.18
	zabuzaLabel.Font = Enum.Font.GothamBold
	zabuzaLabel.TextScaled = true
	zabuzaLabel.Parent = zabuzaGui

	local zabuzaPrompt = Instance.new("ProximityPrompt")
	zabuzaPrompt.ActionText = "Enfrentar a Zabuza"
	zabuzaPrompt.ObjectText = "Valle del Chakra (Naruto)"
	zabuzaPrompt.HoldDuration = 0.25
	zabuzaPrompt.MaxActivationDistance = 14
	zabuzaPrompt.Parent = zabuzaCore

	-- Portal directo de desafío: Minijefe Kimimaro en Bosque de Helechos (Naruto)
	local kimimaroPos = lobbyCenter + Vector3.new(-38, 7.5, 16)
	local kimimaroCore = createPart({
		Name = "KimimaroChallengePortal",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8.2, 11.8, 3.2),
		Position = kimimaroPos,
		Color = Color3.fromRGB(221, 209, 184),
		Material = Enum.Material.Neon,
		Transparency = 0.16,
		CanCollide = false,
	}, lobbyFolder)

	local kimimaroLight = Instance.new("PointLight")
	kimimaroLight.Color = Color3.fromRGB(255, 250, 233)
	kimimaroLight.Brightness = 3.0
	kimimaroLight.Range = 26
	kimimaroLight.Shadows = false
	kimimaroLight.Parent = kimimaroCore

	local kimimaroParticles = Instance.new("ParticleEmitter")
	kimimaroParticles.Color = ColorSequence.new(Color3.fromRGB(255, 252, 240), Color3.fromRGB(164, 146, 178))
	kimimaroParticles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 0) })
	kimimaroParticles.Lifetime = NumberRange.new(0.7, 1.3)
	kimimaroParticles.Rate = 24
	kimimaroParticles.Speed = NumberRange.new(2, 6)
	kimimaroParticles.SpreadAngle = Vector2.new(180, 180)
	kimimaroParticles.Parent = kimimaroCore

	local kimimaroGui = Instance.new("BillboardGui")
	kimimaroGui.Size = UDim2.new(0, 270, 0, 62)
	kimimaroGui.StudsOffset = Vector3.new(0, 8.6, 0)
	kimimaroGui.AlwaysOnTop = true
	kimimaroGui.Parent = kimimaroCore

	local kimimaroLabel = Instance.new("TextLabel")
	kimimaroLabel.Size = UDim2.fromScale(1, 1)
	kimimaroLabel.BackgroundTransparency = 1
	kimimaroLabel.Text = "BOSQUE DE HELECHOS · KIMIMARO\n[Minijefe Naruto]"
	kimimaroLabel.TextColor3 = Color3.fromRGB(255, 250, 233)
	kimimaroLabel.TextStrokeTransparency = 0.18
	kimimaroLabel.Font = Enum.Font.GothamBold
	kimimaroLabel.TextScaled = true
	kimimaroLabel.Parent = kimimaroGui

	local kimimaroPrompt = Instance.new("ProximityPrompt")
	kimimaroPrompt.ActionText = "Enfrentar a Kimimaro"
	kimimaroPrompt.ObjectText = "Bosque de Helechos (Naruto)"
	kimimaroPrompt.HoldDuration = 0.25
	kimimaroPrompt.MaxActivationDistance = 14
	kimimaroPrompt.Parent = kimimaroCore

	--------------------------------------------------------------------
	-- 2. SALA BÁSICA DE COMBATE (ARENA)
	--------------------------------------------------------------------
	local arenaFolder = Instance.new("Folder")
	arenaFolder.Name = "Arena"
	arenaFolder.Parent = mapFolder

	local arenaCenter = Config.Game.ArenaCenter - Vector3.new(0, 6, 0)
	local radius = Config.Game.ArenaRadius

	-- Plataforma circular principal (Cylinder en Roblox tiene eje X como altura)
	local arenaFloor = createPart({
		Name = "ArenaFloor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, radius * 2, radius * 2),
		CFrame = CFrame.new(arenaCenter + Vector3.new(0, -2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(44, 46, 62),
		Material = Enum.Material.Slate,
	}, arenaFolder)
	arenaFloor.TopSurface = Enum.SurfaceType.Smooth

	-- Anillo central decorativo
	createPart({
		Name = "ArenaCenterRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, 22, 22),
		CFrame = CFrame.new(arenaCenter + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(70, 170, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
	}, arenaFolder)

	-- Pilares perimetrales y muros invisibles
	local numSegments = 12
	for i = 1, numSegments do
		local angle = (i / numSegments) * math.pi * 2
		local nextAngle = ((i + 1) / numSegments) * math.pi * 2

		local pPos = arenaCenter + Vector3.new(math.cos(angle) * (radius - 2), 4.5, math.sin(angle) * (radius - 2))
		createPart({
			Name = "Pillar_" .. i,
			Size = Vector3.new(4, 9, 4),
			Position = pPos,
			Color = Color3.fromRGB(60, 62, 82),
			Material = Enum.Material.Concrete,
		}, arenaFolder)

		-- Luz neón en la cima del pilar
		createPart({
			Name = "PillarLight_" .. i,
			Size = Vector3.new(4.4, 1.0, 4.4),
			Position = pPos + Vector3.new(0, 5.0, 0),
			Color = Color3.fromRGB(90, 190, 255),
			Material = Enum.Material.Neon,
		}, arenaFolder)

		-- Muro invisible entre pilares
		local p1 = arenaCenter + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local p2 = arenaCenter + Vector3.new(math.cos(nextAngle) * radius, 0, math.sin(nextAngle) * radius)
		local mid = (p1 + p2) * 0.5
		local wallLen = (p2 - p1).Magnitude

		createPart({
			Name = "InvisibleWall_" .. i,
			Size = Vector3.new(2, 26, wallLen + 2),
			CFrame = CFrame.lookAt(mid + Vector3.new(0, 13, 0), p2 + Vector3.new(0, 13, 0)),
			Transparency = 1,
			CanCollide = true,
		}, arenaFolder)
	end

	-- Portal de Siguiente Ronda (se activa al derrotar al jefe)
	local nextPortalModel = Instance.new("Model")
	nextPortalModel.Name = "NextRoundPortal"
	nextPortalModel.Parent = arenaFolder

	local nextCore = createPart({
		Name = "PortalCore",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8, 12, 3),
		Position = arenaCenter + Vector3.new(0, 7, -radius + 14),
		Color = Color3.fromRGB(70, 255, 175),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
	}, nextPortalModel)

	local nextPrompt = Instance.new("ProximityPrompt")
	nextPrompt.ActionText = "Siguiente Ronda"
	nextPrompt.ObjectText = "Grieta Dimensional"
	nextPrompt.HoldDuration = 0.2
	nextPrompt.MaxActivationDistance = 14
	nextPrompt.Enabled = false
	nextPrompt.Parent = nextCore

	return {
		RiftPrompt = riftPrompt,
		VettoPrompt = vettoPrompt,
		ZabuzaPrompt = zabuzaPrompt,
		KimimaroPrompt = kimimaroPrompt,
		NextRoundPortal = nextPortalModel,
		NextRoundPrompt = nextPrompt,
	}
end

return MapBuilder
