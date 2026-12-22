--!strict
-- Controlador modular del Minimapa Táctico 2.5D alineado con la cámara isométrica.
-- Sigue las reglas de la skill `roblox-ui`:
--   - Escala responsiva + UIAspectRatioConstraint + GuiButton.Activated (Mouse, Touch y Gamepad).
--   - Object Pooling de marcadores (cero Instance.new/Destroy por fotograma; oculta con Visible = false).
--   - Proyección 1:1 con los ejes horizontales de CameraController para que "arriba en pantalla" sea "arriba en el radar".
-- Muestra: Jugador local (con dirección de mirada), Aliados co-op, Enemigos, Jefes, Grieta del Lobby,
-- Portal de siguiente sala y el anillo perimetral real de la Arena / plataforma del Lobby.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Config = require(Shared:WaitForChild("Config"))

local CameraController = require(script.Parent:WaitForChild("CameraController"))

local MinimapController = {}

export type MinimapHandle = {
	Container: Frame,
	SetZoneState: (inRun: boolean, phase: string, round: number, totalRounds: number, activeZone: Types.ActiveZoneInfo?) -> (),
	SetMobileMode: (isMobile: boolean) -> (),
	ToggleExpanded: () -> boolean,
	CycleRadarRange: () -> number,
	Update: (localRoot: BasePart?) -> (),
}

type BlipKind = "Ally" | "Clone" | "Enemy" | "Boss" | "Rift" | "ExitPortal"

type PooledBlip = {
	Frame: Frame,
	Stroke: UIStroke,
	Corner: UICorner,
}

local RADAR_RANGES = { 76, 108 } -- Radio en studs cubierto por el radar (Cercano / Completo)

local COLORS = {
	RadarBg = Color3.fromRGB(12, 14, 24),
	RadarRing = Color3.fromRGB(75, 90, 140),
	ArenaBoundary = Color3.fromRGB(90, 185, 255),
	LobbyBoundary = Color3.fromRGB(145, 95, 255),
	LocalPlayer = Color3.fromRGB(110, 240, 255),
	Ally = Color3.fromRGB(75, 235, 165),
	Clone = Color3.fromRGB(255, 215, 110),
	Enemy = Color3.fromRGB(255, 72, 100),
	Boss = Color3.fromRGB(255, 185, 45),
	BossCore = Color3.fromRGB(245, 45, 75),
	Rift = Color3.fromRGB(175, 95, 255),
	ExitPortal = Color3.fromRGB(70, 255, 175),
}

local function addCorner(inst: GuiObject, radiusOffset: number, radiusScale: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radiusScale or 0, radiusOffset)
	c.Parent = inst
	return c
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function MinimapController.Mount(parent: GuiObject): MinimapHandle
	local localPlayer = Players.LocalPlayer
	local rightBasis, forwardBasis = CameraController.GetHorizontalBasis()

	local isExpanded = false
	local isMobileLayout = false
	local rangeIndex = 1
	local currentInRun = false
	local currentPhase = "Lobby"
	local currentRound = 1
	local currentTotalRounds = 5
	local currentActiveZone: Types.ActiveZoneInfo? = nil

	-- Contenedor raíz del minimapa (se adapta por Scale/Constraints según móvil o PC)
	local container = Instance.new("Frame")
	container.Name = "MinimapWidget"
	container.AnchorPoint = Vector2.new(1, 0)
	container.Position = UDim2.new(1, 0, 0, 0)
	container.Size = UDim2.fromOffset(176, 202)
	container.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
	container.BackgroundTransparency = 0.12
	container.BorderSizePixel = 0
	container.Parent = parent
	addCorner(container, 12)
	local outerStroke = addStroke(container, Color3.fromRGB(95, 85, 165), 1.5, 0.3)

	-- Cabecera compacta con nombre de zona y contador táctico de amenazas
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, -12, 0, 22)
	header.Position = UDim2.fromOffset(6, 5)
	header.BackgroundTransparency = 1
	header.Parent = container

	local zoneLabel = Instance.new("TextLabel")
	zoneLabel.Name = "ZoneLabel"
	zoneLabel.Size = UDim2.new(0.62, 0, 1, 0)
	zoneLabel.BackgroundTransparency = 1
	zoneLabel.TextXAlignment = Enum.TextXAlignment.Left
	zoneLabel.Text = "LOBBY"
	zoneLabel.TextColor3 = Color3.fromRGB(230, 225, 255)
	zoneLabel.Font = Enum.Font.GothamBold
	zoneLabel.TextSize = 11
	zoneLabel.TextTruncate = Enum.TextTruncate.AtEnd
	zoneLabel.Parent = header

	local threatBadge = Instance.new("TextLabel")
	threatBadge.Name = "ThreatBadge"
	threatBadge.AnchorPoint = Vector2.new(1, 0.5)
	threatBadge.Position = UDim2.fromScale(1, 0.5)
	threatBadge.Size = UDim2.new(0.38, 0, 0, 18)
	threatBadge.BackgroundColor3 = Color3.fromRGB(34, 34, 54)
	threatBadge.BorderSizePixel = 0
	threatBadge.Text = "Seguro"
	threatBadge.TextColor3 = Color3.fromRGB(150, 230, 190)
	threatBadge.Font = Enum.Font.GothamBold
	threatBadge.TextSize = 10
	threatBadge.Parent = header
	addCorner(threatBadge, 5)

	-- Lienzo cuadrado del radar con recorte activo (ClipsDescendants recorta hijos rotados en Roblox moderno)
	local radarButton = Instance.new("TextButton")
	radarButton.Name = "RadarCanvas"
	radarButton.AnchorPoint = Vector2.new(0.5, 1)
	radarButton.Position = UDim2.new(0.5, 0, 1, -6)
	radarButton.Size = UDim2.new(1, -12, 1, -34)
	radarButton.BackgroundColor3 = COLORS.RadarBg
	radarButton.BackgroundTransparency = 0.06
	radarButton.BorderSizePixel = 0
	radarButton.AutoButtonColor = false
	radarButton.Text = ""
	radarButton.ClipsDescendants = true
	radarButton.Selectable = true
	radarButton.Parent = container
	addCorner(radarButton, 10)
	addStroke(radarButton, COLORS.RadarRing, 1, 0.55)

	local radarAspect = Instance.new("UIAspectRatioConstraint")
	radarAspect.AspectRatio = 1
	radarAspect.Parent = radarButton

	-- Retícula sutil del radar (cruz + anillo interior de referencia)
	local crossH = Instance.new("Frame")
	crossH.AnchorPoint = Vector2.new(0.5, 0.5)
	crossH.Position = UDim2.fromScale(0.5, 0.5)
	crossH.Size = UDim2.new(1, 0, 0, 1)
	crossH.BackgroundColor3 = COLORS.RadarRing
	crossH.BackgroundTransparency = 0.82
	crossH.BorderSizePixel = 0
	crossH.ZIndex = 2
	crossH.Parent = radarButton

	local crossV = Instance.new("Frame")
	crossV.AnchorPoint = Vector2.new(0.5, 0.5)
	crossV.Position = UDim2.fromScale(0.5, 0.5)
	crossV.Size = UDim2.new(0, 1, 1, 0)
	crossV.BackgroundColor3 = COLORS.RadarRing
	crossV.BackgroundTransparency = 0.82
	crossV.BorderSizePixel = 0
	crossV.ZIndex = 2
	crossV.Parent = radarButton

	local innerRadarRing = Instance.new("Frame")
	innerRadarRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRadarRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRadarRing.Size = UDim2.fromScale(0.55, 0.55)
	innerRadarRing.BackgroundTransparency = 1
	innerRadarRing.BorderSizePixel = 0
	innerRadarRing.ZIndex = 2
	innerRadarRing.Parent = radarButton
	addCorner(innerRadarRing, 0, 1)
	addStroke(innerRadarRing, COLORS.RadarRing, 1, 0.8)

	-- Silueta dinámica del perímetro real de la Arena (circular) o del Lobby (plataforma cuadrada rotada 45°)
	local zoneBoundary = Instance.new("Frame")
	zoneBoundary.Name = "ZoneBoundary"
	zoneBoundary.AnchorPoint = Vector2.new(0.5, 0.5)
	zoneBoundary.Position = UDim2.fromScale(0.5, 0.5)
	zoneBoundary.Size = UDim2.fromScale(0.8, 0.8)
	zoneBoundary.BackgroundColor3 = Color3.fromRGB(32, 42, 68)
	zoneBoundary.BackgroundTransparency = 0.82
	zoneBoundary.BorderSizePixel = 0
	zoneBoundary.ZIndex = 2
	zoneBoundary.Parent = radarButton
	local zoneBoundaryCorner = addCorner(zoneBoundary, 0, 1)
	local zoneBoundaryStroke = addStroke(zoneBoundary, COLORS.ArenaBoundary, 1.5, 0.35)

	-- Botón táctil rápido de rango de radar (+/-) en la esquina inferior derecha del lienzo (>= 28px visual, área cómoda)
	local zoomHint = Instance.new("TextLabel")
	zoomHint.Name = "ZoomHint"
	zoomHint.AnchorPoint = Vector2.new(1, 1)
	zoomHint.Position = UDim2.new(1, -4, 1, -3)
	zoomHint.Size = UDim2.fromOffset(48, 15)
	zoomHint.BackgroundColor3 = Color3.fromRGB(18, 22, 36)
	zoomHint.BackgroundTransparency = 0.25
	zoomHint.BorderSizePixel = 0
	zoomHint.Text = "🔍 Toca"
	zoomHint.TextColor3 = Color3.fromRGB(180, 195, 230)
	zoomHint.Font = Enum.Font.GothamBold
	zoomHint.TextSize = 9
	zoomHint.ZIndex = 9
	zoomHint.Parent = radarButton
	addCorner(zoomHint, 4)

	-- Marcador central del jugador local con indicador de dirección de mirada
	local localMarker = Instance.new("Frame")
	localMarker.Name = "LocalPlayerBlip"
	localMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	localMarker.Position = UDim2.fromScale(0.5, 0.5)
	localMarker.Size = UDim2.fromOffset(10, 10)
	localMarker.BackgroundColor3 = COLORS.LocalPlayer
	localMarker.BorderSizePixel = 0
	localMarker.ZIndex = 8
	localMarker.Parent = radarButton
	addCorner(localMarker, 0, 1)
	addStroke(localMarker, Color3.fromRGB(255, 255, 255), 1.5, 0.1)

	local headingPointer = Instance.new("Frame")
	headingPointer.Name = "HeadingFin"
	headingPointer.AnchorPoint = Vector2.new(0.5, 1)
	headingPointer.Position = UDim2.fromScale(0.5, 0.15)
	headingPointer.Size = UDim2.fromOffset(4, 7)
	headingPointer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	headingPointer.BorderSizePixel = 0
	headingPointer.ZIndex = 8
	headingPointer.Parent = localMarker
	addCorner(headingPointer, 2)

	-- Pool reutilizable de marcadores para entidades dinámicas
	local blipPool: { PooledBlip } = {}
	local activeBlipCount = 0

	local function acquireBlip(): PooledBlip
		activeBlipCount += 1
		local existing = blipPool[activeBlipCount]
		if existing then
			existing.Frame.Visible = true
			return existing
		end

		local f = Instance.new("Frame")
		f.Name = "Blip_" .. tostring(activeBlipCount)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.ZIndex = 6
		f.Parent = radarButton
		local c = addCorner(f, 0, 1)
		local s = addStroke(f, Color3.fromRGB(255, 255, 255), 1, 0.4)

		local created: PooledBlip = {
			Frame = f,
			Stroke = s,
			Corner = c,
		}
		table.insert(blipPool, created)
		return created
	end

	local function hideUnusedBlips(usedCount: number)
		for i = usedCount + 1, #blipPool do
			if blipPool[i].Frame.Visible then
				blipPool[i].Frame.Visible = false
			end
		end
	end

	-- Proyecta una posición 3D del mundo a coordenadas normalizadas [0..1] del radar alineadas con la cámara 2.5D
	local function projectToRadar(centerPos: Vector3, targetPos: Vector3, radarRange: number): (number, number, boolean)
		local delta = Vector3.new(targetPos.X - centerPos.X, 0, targetPos.Z - centerPos.Z)
		local px = delta:Dot(rightBasis) / radarRange -- [-1..1] hacia la derecha de la pantalla
		local py = -delta:Dot(forwardBasis) / radarRange -- [-1..1] hacia abajo en el widget (arriba es negativo)

		local distSq = px * px + py * py
		local clamped = false
		if distSq > 0.92 * 0.92 then
			local inv = 0.92 / math.sqrt(distSq)
			px *= inv
			py *= inv
			clamped = true
		end

		return 0.5 + px * 0.5, 0.5 + py * 0.5, clamped
	end

	local function styleAndPlaceBlip(kind: BlipKind, u: number, v: number, clamped: boolean, pulseAlpha: number)
		local blip = acquireBlip()
		local f = blip.Frame
		f.Position = UDim2.fromScale(u, v)
		f.BackgroundTransparency = if clamped then 0.28 else 0

		if kind == "Boss" then
			local sz = math.floor(12 + pulseAlpha * 3 + 0.5)
			f.Size = UDim2.fromOffset(sz, sz)
			f.BackgroundColor3 = COLORS.BossCore
			f.Rotation = 45
			f.ZIndex = 7
			blip.Corner.CornerRadius = UDim.new(0, 3)
			blip.Stroke.Color = COLORS.Boss
			blip.Stroke.Thickness = 2
			blip.Stroke.Transparency = 0.05
		elseif kind == "Enemy" then
			f.Size = UDim2.fromOffset(7, 7)
			f.BackgroundColor3 = COLORS.Enemy
			f.Rotation = 0
			f.ZIndex = 6
			blip.Corner.CornerRadius = UDim.new(1, 0)
			blip.Stroke.Color = Color3.fromRGB(255, 200, 210)
			blip.Stroke.Thickness = 1
			blip.Stroke.Transparency = 0.45
		elseif kind == "Ally" then
			f.Size = UDim2.fromOffset(8, 8)
			f.BackgroundColor3 = COLORS.Ally
			f.Rotation = 0
			f.ZIndex = 7
			blip.Corner.CornerRadius = UDim.new(1, 0)
			blip.Stroke.Color = Color3.fromRGB(230, 255, 245)
			blip.Stroke.Thickness = 1.2
			blip.Stroke.Transparency = 0.2
		elseif kind == "Clone" then
			f.Size = UDim2.fromOffset(5, 5)
			f.BackgroundColor3 = COLORS.Clone
			f.Rotation = 0
			f.ZIndex = 5
			blip.Corner.CornerRadius = UDim.new(1, 0)
			blip.Stroke.Transparency = 1
		elseif kind == "Rift" then
			local sz = math.floor(10 + pulseAlpha * 2 + 0.5)
			f.Size = UDim2.fromOffset(sz, sz)
			f.BackgroundColor3 = COLORS.Rift
			f.Rotation = 45
			f.ZIndex = 6
			blip.Corner.CornerRadius = UDim.new(0, 2)
			blip.Stroke.Color = Color3.fromRGB(235, 210, 255)
			blip.Stroke.Thickness = 1.5
			blip.Stroke.Transparency = 0.15
		elseif kind == "ExitPortal" then
			local sz = math.floor(10 + pulseAlpha * 3 + 0.5)
			f.Size = UDim2.fromOffset(sz, sz)
			f.BackgroundColor3 = COLORS.ExitPortal
			f.Rotation = 45
			f.ZIndex = 7
			blip.Corner.CornerRadius = UDim.new(0, 2)
			blip.Stroke.Color = Color3.fromRGB(220, 255, 240)
			blip.Stroke.Thickness = 1.5
			blip.Stroke.Transparency = 0.1
		end
	end

	local function applyWidgetSize(animate: boolean)
		local targetW: number
		local targetH: number
		if isMobileLayout then
			if isExpanded then
				targetW, targetH = 186, 212
			else
				targetW, targetH = 122, 146
			end
		else
			if isExpanded then
				targetW, targetH = 248, 274
			else
				targetW, targetH = 178, 204
			end
		end

		zoomHint.Text = if isMobileLayout
			then (if isExpanded then "Cerrar" else "Ampliar")
			else (if isExpanded then "M · -Zoom" else "M · +Mapa")

		local targetSize = UDim2.fromOffset(targetW, targetH)
		if animate then
			TweenService:Create(
				container,
				TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = targetSize }
			):Play()
		else
			container.Size = targetSize
		end
	end

	local function refreshZoneText()
		local antechambers = math.max(1, currentTotalRounds - 1)
		if not currentInRun or currentPhase == "Lobby" then
			zoneLabel.Text = "LOBBY"
			outerStroke.Color = COLORS.LobbyBoundary
		elseif currentPhase == "Boss" then
			zoneLabel.Text = "SALA DEL JEFE"
			outerStroke.Color = COLORS.BossCore
		elseif currentPhase == "Shop" then
			zoneLabel.Text = string.format("TIENDA · S%d", currentRound)
			outerStroke.Color = COLORS.ExitPortal
		else
			if currentActiveZone and currentActiveZone.Name ~= "" then
				zoneLabel.Text = if currentTotalRounds > 9
					then currentActiveZone.Name
					else string.format("S%d/%d · %s", currentRound, antechambers, currentActiveZone.Name)
			else
				zoneLabel.Text = if currentTotalRounds > 9
					then string.format("CÁMARA %d", currentRound)
					else string.format("SALA %d/%d", currentRound, antechambers)
			end
			outerStroke.Color = COLORS.ArenaBoundary
		end
	end

	-- GuiButton.Activated funciona igual en Touch (móvil), Mouse (PC) y Gamepad (consola)
	radarButton.Activated:Connect(function()
		isExpanded = not isExpanded
		-- Al ampliar en PC también alternamos el rango para ver toda la arena de un vistazo
		if isExpanded then
			rangeIndex = 2
		else
			rangeIndex = 1
		end
		applyWidgetSize(true)
	end)

	local handle: MinimapHandle = {
		Container = container,

		SetZoneState = function(inRun: boolean, phase: string, round: number, totalRounds: number, activeZone: Types.ActiveZoneInfo?)
			currentInRun = inRun
			currentPhase = phase
			currentRound = round
			currentTotalRounds = totalRounds
			currentActiveZone = activeZone
			refreshZoneText()
		end,

		SetMobileMode = function(isMobile: boolean)
			if isMobileLayout ~= isMobile then
				isMobileLayout = isMobile
				applyWidgetSize(false)
			end
		end,

		ToggleExpanded = function(): boolean
			isExpanded = not isExpanded
			rangeIndex = if isExpanded then 2 else 1
			applyWidgetSize(true)
			return isExpanded
		end,

		CycleRadarRange = function(): number
			rangeIndex = (rangeIndex % #RADAR_RANGES) + 1
			return RADAR_RANGES[rangeIndex]
		end,

		Update = function(localRoot: BasePart?)
			if not localRoot then
				return
			end

			activeBlipCount = 0
			local centerPos = localRoot.Position
			local radarRange = RADAR_RANGES[rangeIndex]
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 5.2)

			-- 1. Rotar marcador del jugador local según hacia dónde mira en el plano isométrico
			local look = localRoot.CFrame.LookVector
			local lx = look:Dot(rightBasis)
			local ly = -look:Dot(forwardBasis)
			if lx * lx + ly * ly > 0.0001 then
				localMarker.Rotation = math.deg(math.atan2(ly, lx)) + 90
			end

			-- 2. Posicionar y escalar la silueta de la Arena activa o del Lobby respecto al jugador
			local inArenaZone = currentInRun
				or (Vector3.new(centerPos.X, 0, centerPos.Z) - Vector3.new(Config.Game.ArenaCenter.X, 0, Config.Game.ArenaCenter.Z)).Magnitude
					< (Config.Game.ArenaRadius + 30)

			if inArenaZone and currentActiveZone then
				local zoneCenter = currentActiveZone.Center
				local delta = Vector3.new(zoneCenter.X - centerPos.X, 0, zoneCenter.Z - centerPos.Z)
				local ax = 0.5 + (delta:Dot(rightBasis) / radarRange) * 0.5
				local ay = 0.5 - (delta:Dot(forwardBasis) / radarRange) * 0.5
				zoneBoundary.Position = UDim2.fromScale(ax, ay)
				if currentActiveZone.Shape == "Rect" then
					local sx = (currentActiveZone.HalfSizeX or Config.Game.ArenaRadius) / radarRange
					local sz = (currentActiveZone.HalfSizeZ or Config.Game.ArenaRadius) / radarRange
					zoneBoundary.Size = UDim2.fromScale(sx, sz)
					zoneBoundary.Rotation = 45
					zoneBoundaryCorner.CornerRadius = UDim.new(0, 4)
				else
					local diameterScale = (currentActiveZone.Radius or Config.Game.ArenaRadius) / radarRange
					zoneBoundary.Size = UDim2.fromScale(diameterScale, diameterScale)
					zoneBoundary.Rotation = 0
					zoneBoundaryCorner.CornerRadius = UDim.new(1, 0)
				end
				zoneBoundaryStroke.Color = COLORS.ArenaBoundary
			elseif inArenaZone then
				local arenaCenter = Config.Game.ArenaCenter
				local delta = Vector3.new(arenaCenter.X - centerPos.X, 0, arenaCenter.Z - centerPos.Z)
				local ax = 0.5 + (delta:Dot(rightBasis) / radarRange) * 0.5
				local ay = 0.5 - (delta:Dot(forwardBasis) / radarRange) * 0.5
				local diameterScale = (Config.Game.ArenaRadius / radarRange)
				zoneBoundary.Position = UDim2.fromScale(ax, ay)
				zoneBoundary.Size = UDim2.fromScale(diameterScale, diameterScale)
				zoneBoundary.Rotation = 0
				zoneBoundaryCorner.CornerRadius = UDim.new(1, 0)
				zoneBoundaryStroke.Color = COLORS.ArenaBoundary
			else
				local lobbyCenter = Config.Game.LobbyPosition
				local delta = Vector3.new(lobbyCenter.X - centerPos.X, 0, lobbyCenter.Z - centerPos.Z)
				local lxPos = 0.5 + (delta:Dot(rightBasis) / radarRange) * 0.5
				local lyPos = 0.5 - (delta:Dot(forwardBasis) / radarRange) * 0.5
				-- El piso del Lobby mide 70x70 studs y en cámara isométrica (45°) se ve como un rombo
				local sideScale = (35 / radarRange)
				zoneBoundary.Position = UDim2.fromScale(lxPos, lyPos)
				zoneBoundary.Size = UDim2.fromScale(sideScale, sideScale)
				zoneBoundary.Rotation = 45
				zoneBoundaryCorner.CornerRadius = UDim.new(0, 4)
				zoneBoundaryStroke.Color = COLORS.LobbyBoundary
			end

			-- 3. Portales (Grieta del Lobby o Portal de Siguiente Sala en la Arena)
			if currentInRun and currentPhase == "Shop" and currentActiveZone and currentActiveZone.ExitPos then
				local u, v, clamped = projectToRadar(centerPos, currentActiveZone.ExitPos, radarRange)
				styleAndPlaceBlip("ExitPortal", u, v, clamped, pulse)
			else
				local demoMap = workspace:FindFirstChild("DemoMap")
				if demoMap then
					if not inArenaZone then
						local lobbyFolder = demoMap:FindFirstChild("Lobby")
						local rift = lobbyFolder and lobbyFolder:FindFirstChild("RiftPortal")
						if rift and rift:IsA("BasePart") then
							local u, v, clamped = projectToRadar(centerPos, rift.Position, radarRange)
							styleAndPlaceBlip("Rift", u, v, clamped, pulse)
						end
					else
						local arenaFolder = demoMap:FindFirstChild("Arena")
						local nextPortal = arenaFolder and arenaFolder:FindFirstChild("NextRoundPortal")
						local portalCore = nextPortal and nextPortal:FindFirstChild("PortalCore")
						if portalCore and portalCore:IsA("BasePart") and portalCore.Transparency < 0.9 then
							local u, v, clamped = projectToRadar(centerPos, portalCore.Position, radarRange)
							styleAndPlaceBlip("ExitPortal", u, v, clamped, pulse)
						end
					end
				end
			end

			-- 4. Compañeros cooperativos (hasta 4 jugadores)
			for _, otherPlayer in ipairs(Players:GetPlayers()) do
				if otherPlayer ~= localPlayer and otherPlayer.Character then
					local allyRoot = otherPlayer.Character:FindFirstChild("HumanoidRootPart")
					local allyHum = otherPlayer.Character:FindFirstChildOfClass("Humanoid")
					if allyRoot and allyRoot:IsA("BasePart") and allyHum and allyHum.Health > 0 then
						local u, v, clamped = projectToRadar(centerPos, allyRoot.Position, radarRange)
						styleAndPlaceBlip("Ally", u, v, clamped, pulse)
					end
				end
			end

			-- 5. Invocaciones / Clones aliados (ej. Clones de Sombra en workspace.ActiveAllies)
			local clonesFolder = workspace:FindFirstChild("ActiveAllies") or workspace:FindFirstChild("ActiveClones")
			if clonesFolder then
				for _, cloneModel in ipairs(clonesFolder:GetChildren()) do
					if cloneModel:IsA("Model") then
						local cRoot = cloneModel:FindFirstChild("HumanoidRootPart") or cloneModel.PrimaryPart
						local cHum = cloneModel:FindFirstChildOfClass("Humanoid")
						if cRoot and cRoot:IsA("BasePart") and (not cHum or cHum.Health > 0) then
							local u, v, clamped = projectToRadar(centerPos, cRoot.Position, radarRange)
							styleAndPlaceBlip("Clone", u, v, clamped, pulse)
						end
					end
				end
			end

			-- 6. Enemigos activos y Jefes en workspace.ActiveEnemies
			local enemyCount = 0
			local bossAlive = false
			local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
			if enemiesFolder then
				for _, enemy in ipairs(enemiesFolder:GetChildren()) do
					if enemy:IsA("Model") then
						local eHum = enemy:FindFirstChildOfClass("Humanoid")
						local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
						if eRoot and eRoot:IsA("BasePart") and eHum and eHum.Health > 0 then
							enemyCount += 1
							local isBoss = enemy:GetAttribute("IsBoss") == true
							if isBoss then
								bossAlive = true
							end
							local u, v, clamped = projectToRadar(centerPos, eRoot.Position, radarRange)
							styleAndPlaceBlip(if isBoss then "Boss" else "Enemy", u, v, clamped, pulse)
						end
					end
				end
			end

			-- Actualizar insignia táctica solo si cambió el texto para cuidar rendimiento (regla `roblox-ui`)
			local desiredBadgeText: string
			local desiredBadgeColor: Color3
			if bossAlive then
				desiredBadgeText = "⚠ JEFE"
				desiredBadgeColor = Color3.fromRGB(255, 195, 75)
			elseif enemyCount > 0 then
				desiredBadgeText = string.format("%d Enem.", enemyCount)
				desiredBadgeColor = Color3.fromRGB(255, 130, 145)
			elseif currentInRun then
				desiredBadgeText = "Despejado"
				desiredBadgeColor = Color3.fromRGB(115, 240, 175)
			else
				desiredBadgeText = "Seguro"
				desiredBadgeColor = Color3.fromRGB(150, 225, 255)
			end

			if threatBadge.Text ~= desiredBadgeText then
				threatBadge.Text = desiredBadgeText
				threatBadge.TextColor3 = desiredBadgeColor
			end

			hideUnusedBlips(activeBlipCount)
		end,
	}

	applyWidgetSize(false)
	refreshZoneText()
	return handle
end

return MinimapController
