--!strict
-- Controlador de cliente de Vorak, el Soberano de Ceniza.
-- Calcula exclusivamente en el cliente:
--   1. Giro y oscilación vertical de la corona de brasas (más rápido en Fase 3).
--   2. Aura de humo carmesí/negro y ceniza ascendente a los pies.
--   3. Áreas rojas de advertencia sincronizadas con workspace:GetServerTimeNow().
--   4. Efectos visuales de impacto (grietas/polvo, estela en arco 360°, picos carmesí/negros), sonidos opcionales y temblor de cámara.
--   5. Barra de vida dedicada de jefe con indicador de Fase e Invulnerabilidad.
-- El cliente jamás calcula ni reporta daño al servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VorakConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VorakConfig"))

-- Integración opcional con CameraController del proyecto (con respaldo autónomo si no está presente)
local clientRoot = script.Parent.Parent.Parent
local controllers = clientRoot:FindFirstChild("Controllers")
local CameraControllerModule = if controllers then controllers:FindFirstChild("CameraController") else nil
local CameraController: { TriggerScreenShake: ((intensity: number, duration: number) -> ())? }? = if CameraControllerModule
		and CameraControllerModule:IsA("ModuleScript")
	then (require :: any)(CameraControllerModule)
	else nil

type ActiveTelegraphUpdater = {
	Container: Instance,
	ImpactTime: number,
	Update: (nowServer: number) -> (),
}

type TrackedBossVisuals = {
	Model: Model,
	CrownMotor: Motor6D?,
	CrownBaseC0: CFrame?,
	SmokeEmitter: ParticleEmitter?,
	AshEmitter: ParticleEmitter?,
	AuraAttachment: Attachment?,
	CrownAngle: number,
	NextMoteAt: number,
	Phase: number,
	Connections: { RBXScriptConnection },
}

local VorakClient = {}

local initialized = false
local effectsFolder: Folder? = nil
local trackedBosses: { [Model]: TrackedBossVisuals } = {}
local activeTelegraphs: { ActiveTelegraphUpdater } = {}

-- Estado de sacudida de cámara autónoma de respaldo
local fallbackShakeIntensity = 0
local fallbackShakeEndsAt = 0

--------------------------------------------------------------------
-- CARPETA DE EFECTOS TEMPORALES EN CLIENTE
--------------------------------------------------------------------
local function getEffectsFolder(): Folder
	if effectsFolder and effectsFolder.Parent then
		return effectsFolder
	end
	local existing = workspace:FindFirstChild("VorakClientEffects")
	if existing and existing:IsA("Folder") then
		effectsFolder = existing
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "VorakClientEffects"
	created.Parent = workspace
	effectsFolder = created
	return created
end

local function createVfxPart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	if shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Transparency = transparency
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function createVfxWedge(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	parent: Instance
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.CFrame = cframe
	wedge.Color = color
	wedge.Material = material
	wedge.Transparency = transparency
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = true
	wedge.CanCollide = false
	wedge.CanTouch = false
	wedge.CanQuery = false
	wedge.CastShadow = false
	wedge.Parent = parent
	return wedge
end

--------------------------------------------------------------------
-- SONIDOS OPCIONALES Y TEMBLOR DE CÁMARA
--------------------------------------------------------------------
local function playOptionalSound(soundKey: string, worldPos: Vector3?)
	local soundId = (VorakConfig.Assets.Sounds :: { [string]: string })[soundKey]
	if not soundId or soundId == "" then
		return
	end

	local parentInst: Instance = getEffectsFolder()
	local anchorPart: Part? = nil
	if worldPos then
		anchorPart = createVfxPart(
			"VorakSoundAnchor",
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(worldPos),
			Color3.new(0, 0, 0),
			Enum.Material.SmoothPlastic,
			1,
			parentInst
		)
		parentInst = anchorPart
	end

	local sound = Instance.new("Sound")
	sound.Name = "VorakSfx_" .. soundKey
	sound.SoundId = soundId
	sound.Volume = 0.85
	sound.RollOffMaxDistance = 140
	sound.Parent = parentInst
	sound:Play()

	task.delay(5, function()
		if anchorPart and anchorPart.Parent then
			anchorPart:Destroy()
		elseif sound.Parent then
			sound:Destroy()
		end
	end)
end

local function triggerCameraShake(intensity: number, duration: number)
	if CameraController and CameraController.TriggerScreenShake then
		CameraController.TriggerScreenShake(intensity, duration)
	end
	fallbackShakeIntensity = math.max(fallbackShakeIntensity, intensity)
	fallbackShakeEndsAt = math.max(fallbackShakeEndsAt, os.clock() + duration)
end

--------------------------------------------------------------------
-- BARRA DE VIDA DEDICADA DEL JEFE EN ESPAÑOL (HUD RESPONSIVO)
--------------------------------------------------------------------
type BossHudRefs = {
	ScreenGui: ScreenGui,
	RootFrame: Frame,
	TitleLabel: TextLabel,
	PhaseLabel: TextLabel,
	HpNumbersLabel: TextLabel,
	FillFrame: Frame,
	TrailFrame: Frame,
	ShieldBanner: TextLabel,
}

local hudRefs: BossHudRefs? = nil
local currentHudModel: Model? = nil

local function ensureBossHud(): BossHudRefs?
	if hudRefs and hudRefs.ScreenGui.Parent then
		return hudRefs
	end
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return nil
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end

	local palette = VorakConfig.Appearance.Palette

	local sg = Instance.new("ScreenGui")
	sg.Name = "VorakBossHud"
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local root = Instance.new("Frame")
	root.Name = "BossBarContainer"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 68)
	root.Size = UDim2.fromScale(0.46, 0.086)
	root.BackgroundColor3 = palette.Charcoal
	root.BackgroundTransparency = 0.14
	root.BorderSizePixel = 0
	root.Visible = false
	root.Parent = sg

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(250, 54)
	sizeConstraint.MaxSize = Vector2.new(540, 72)
	sizeConstraint.Parent = root

	local rootCorner = Instance.new("UICorner")
	rootCorner.CornerRadius = UDim.new(0, 8)
	rootCorner.Parent = root

	local rootStroke = Instance.new("UIStroke")
	rootStroke.Color = palette.Crimson
	rootStroke.Thickness = 2
	rootStroke.Transparency = 0.15
	rootStroke.Parent = root

	local title = Instance.new("TextLabel")
	title.Name = "BossTitle"
	title.Position = UDim2.fromScale(0.03, 0.06)
	title.Size = UDim2.fromScale(0.64, 0.34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = string.upper(VorakConfig.Identity.DisplayName)
	title.TextColor3 = palette.LightAsh
	title.TextStrokeTransparency = 0.25
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Parent = root

	local hpNumbers = Instance.new("TextLabel")
	hpNumbers.Name = "HpNumbers"
	hpNumbers.Position = UDim2.fromScale(0.68, 0.06)
	hpNumbers.Size = UDim2.fromScale(0.29, 0.34)
	hpNumbers.BackgroundTransparency = 1
	hpNumbers.Font = Enum.Font.GothamBold
	hpNumbers.Text = ""
	hpNumbers.TextColor3 = palette.EmberNeon
	hpNumbers.TextStrokeTransparency = 0.3
	hpNumbers.TextXAlignment = Enum.TextXAlignment.Right
	hpNumbers.TextScaled = true
	hpNumbers.Parent = root

	local barTrack = Instance.new("Frame")
	barTrack.Name = "BarTrack"
	barTrack.Position = UDim2.fromScale(0.03, 0.44)
	barTrack.Size = UDim2.fromScale(0.94, 0.26)
	barTrack.BackgroundColor3 = Color3.fromRGB(16, 12, 16)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = root

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 5)
	trackCorner.Parent = barTrack

	-- Barra blanca/ceniza con retardo suave para resaltar cada golpe recibido
	local trail = Instance.new("Frame")
	trail.Name = "DamageTrail"
	trail.Size = UDim2.fromScale(1, 1)
	trail.BackgroundColor3 = palette.LightAsh
	trail.BorderSizePixel = 0
	trail.ZIndex = 2
	trail.Parent = barTrack

	local trailCorner = Instance.new("UICorner")
	trailCorner.CornerRadius = UDim.new(0, 5)
	trailCorner.Parent = trail

	local fill = Instance.new("Frame")
	fill.Name = "HealthFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = palette.EmberNeon
	fill.BorderSizePixel = 0
	fill.ZIndex = 3
	fill.Parent = barTrack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = fill

	local phaseLabel = Instance.new("TextLabel")
	phaseLabel.Name = "PhaseSubtitle"
	phaseLabel.Position = UDim2.fromScale(0.03, 0.72)
	phaseLabel.Size = UDim2.fromScale(0.65, 0.24)
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.Font = Enum.Font.GothamMedium
	phaseLabel.Text = VorakConfig.Identity.PhaseTitles[1]
	phaseLabel.TextColor3 = Color3.fromRGB(220, 175, 175)
	phaseLabel.TextXAlignment = Enum.TextXAlignment.Left
	phaseLabel.TextScaled = true
	phaseLabel.Parent = root

	local shieldBanner = Instance.new("TextLabel")
	shieldBanner.Name = "InvulnerableTag"
	shieldBanner.Position = UDim2.fromScale(0.68, 0.72)
	shieldBanner.Size = UDim2.fromScale(0.29, 0.24)
	shieldBanner.BackgroundTransparency = 1
	shieldBanner.Font = Enum.Font.GothamBlack
	shieldBanner.Text = "INVULNERABLE"
	shieldBanner.TextColor3 = Color3.fromRGB(255, 215, 95)
	shieldBanner.TextXAlignment = Enum.TextXAlignment.Right
	shieldBanner.TextScaled = true
	shieldBanner.Visible = false
	shieldBanner.Parent = root

	sg.Parent = playerGui

	hudRefs = {
		ScreenGui = sg,
		RootFrame = root,
		TitleLabel = title,
		PhaseLabel = phaseLabel,
		HpNumbersLabel = hpNumbers,
		FillFrame = fill,
		TrailFrame = trail,
		ShieldBanner = shieldBanner,
	}
	return hudRefs
end

local function updateBossHud(hp: number, maxHp: number, phase: number, invulnerable: boolean, visible: boolean)
	local ui = ensureBossHud()
	if not ui then
		return
	end

	ui.RootFrame.Visible = visible and hp > 0
	if not ui.RootFrame.Visible then
		return
	end

	local palette = VorakConfig.Appearance.Palette
	local ratio = math.clamp(hp / math.max(1, maxHp), 0, 1)
	ui.FillFrame.Size = UDim2.fromScale(ratio, 1)
	TweenService:Create(ui.TrailFrame, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(ratio, 1),
	}):Play()

	ui.HpNumbersLabel.Text = string.format("%d / %d", math.ceil(hp), math.ceil(maxHp))
	ui.PhaseLabel.Text = VorakConfig.Identity.PhaseTitles[phase] or ("FASE " .. tostring(phase))
	ui.ShieldBanner.Visible = invulnerable

	if invulnerable then
		ui.FillFrame.BackgroundColor3 = Color3.fromRGB(235, 195, 90)
	elseif phase >= 3 then
		ui.FillFrame.BackgroundColor3 = palette.Phase3Neon
	else
		ui.FillFrame.BackgroundColor3 = palette.EmberNeon
	end
end

--------------------------------------------------------------------
-- CORONA Y AURA DE PARTÍCULAS EN EL CLIENTE
--------------------------------------------------------------------
local function cleanupBossVisuals(model: Model)
	local entry = trackedBosses[model]
	if not entry then
		return
	end
	for _, conn in ipairs(entry.Connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	if entry.SmokeEmitter and entry.SmokeEmitter.Parent then
		entry.SmokeEmitter:Destroy()
	end
	if entry.AshEmitter and entry.AshEmitter.Parent then
		entry.AshEmitter:Destroy()
	end
	trackedBosses[model] = nil

	if currentHudModel == model then
		currentHudModel = nil
		updateBossHud(0, 1, 1, false, false)
	end
end

local function attachBossClientVisuals(model: Model)
	if trackedBosses[model] then
		return
	end

	local palette = VorakConfig.Appearance.Palette
	local auraCfg = VorakConfig.Appearance.Aura

	local head = model:FindFirstChild("Head")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")

	local crownMotor = if head then head:FindFirstChild("CrownMotor") :: Motor6D? else nil
	local auraAttachment = if hrp then hrp:FindFirstChild("AuraAttachment") :: Attachment? else nil

	local smokeEmitter: ParticleEmitter? = nil
	local ashEmitter: ParticleEmitter? = nil

	if auraAttachment then
		-- Humo carmesí y negro a los pies (conserva textura local del motor si SmokeParticle == "")
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "VorakCrimsonSmoke"
		if VorakConfig.Assets.Textures.SmokeParticle ~= "" then
			smoke.Texture = VorakConfig.Assets.Textures.SmokeParticle
		end
		smoke.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, palette.Crimson),
			ColorSequenceKeypoint.new(0.55, palette.Charcoal),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 10, 14)),
		})
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2),
			NumberSequenceKeypoint.new(0.6, 4.8),
			NumberSequenceKeypoint.new(1, 6.5),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		smoke.Lifetime = NumberRange.new(1.1, 1.9)
		smoke.Rate = auraCfg.SmokeRate
		smoke.Speed = NumberRange.new(2.5, 6.0)
		smoke.SpreadAngle = Vector2.new(75, 75)
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-45, 45)
		smoke.Parent = auraAttachment
		smokeEmitter = smoke

		-- Ceniza y chispas ascendentes
		local ash = Instance.new("ParticleEmitter")
		ash.Name = "VorakRisingAsh"
		if VorakConfig.Assets.Textures.AshParticle ~= "" then
			ash.Texture = VorakConfig.Assets.Textures.AshParticle
		end
		ash.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, palette.EmberNeon),
			ColorSequenceKeypoint.new(0.5, palette.Crimson),
			ColorSequenceKeypoint.new(1, palette.LightAsh),
		})
		ash.LightEmission = 0.85
		ash.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.7, 0.25),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		ash.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.8, 0.35),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		ash.Lifetime = NumberRange.new(1.4, 2.4)
		ash.Rate = auraCfg.AshRate
		ash.Speed = NumberRange.new(6.0, 12.5)
		ash.SpreadAngle = Vector2.new(38, 38)
		ash.Acceleration = Vector3.new(0, 3.5, 0)
		ash.Parent = auraAttachment
		ashEmitter = ash
	end

	local initialPhase = (model:GetAttribute("VorakPhase") :: number?) or 1
	local entry: TrackedBossVisuals = {
		Model = model,
		CrownMotor = crownMotor,
		CrownBaseC0 = if crownMotor then crownMotor.C0 else nil,
		SmokeEmitter = smokeEmitter,
		AshEmitter = ashEmitter,
		AuraAttachment = auraAttachment,
		CrownAngle = 0,
		NextMoteAt = 0,
		Phase = initialPhase,
		Connections = {},
	}

	table.insert(
		entry.Connections,
		model.AncestryChanged:Connect(function(_, newParent)
			if not newParent then
				cleanupBossVisuals(model)
			end
		end)
	)

	table.insert(
		entry.Connections,
		model:GetAttributeChangedSignal("VorakPhase"):Connect(function()
			local p = (model:GetAttribute("VorakPhase") :: number?) or 1
			entry.Phase = p
			if p >= 3 then
				if entry.SmokeEmitter then
					entry.SmokeEmitter.Rate = auraCfg.SmokeRate * auraCfg.Phase3RateMultiplier
				end
				if entry.AshEmitter then
					entry.AshEmitter.Rate = auraCfg.AshRate * auraCfg.Phase3RateMultiplier
				end
			end
		end)
	)

	trackedBosses[model] = entry
	currentHudModel = model

	if hum then
		local st = (model:GetAttribute("VorakState") :: string?) or "Idle"
		local inv = (model:GetAttribute("VorakInvulnerable") :: boolean?) == true
		updateBossHud(hum.Health, hum.MaxHealth, initialPhase, inv, st ~= "Idle" and st ~= "Dead")
	end
end

-- Emite motas 3D de ceniza y brasa ascendente alrededor de los pies (garantiza aura visible incluso sin texturas)
local function spawnProceduralAuraMote(originWorldPos: Vector3, phase: number)
	local palette = VorakConfig.Appearance.Palette
	local folder = getEffectsFolder()

	local angle = math.random() * math.pi * 2
	local radius = 1.5 + math.random() * 5.2
	local startPos = originWorldPos + Vector3.new(math.cos(angle) * radius, 0.4 + math.random() * 1.2, math.sin(angle) * radius)
	local isEmber = math.random() < (if phase >= 3 then 0.65 else 0.42)

	local moteSize = if isEmber then Vector3.new(0.32, 0.32, 0.32) else Vector3.new(1.35, 1.05, 1.35)
	local moteColor = if isEmber
		then palette.EmberNeon
		elseif math.random() < 0.5 then palette.Crimson
		else palette.Charcoal
	local moteMat = if isEmber then Enum.Material.Neon else Enum.Material.SmoothPlastic

	local mote = createVfxPart(
		"VorakAuraMote",
		moteSize,
		CFrame.new(startPos) * CFrame.Angles(math.random(), math.random(), math.random()),
		moteColor,
		moteMat,
		if isEmber then 0.1 else 0.48,
		folder
	)

	local riseHeight = if isEmber then (8 + math.random() * 6) else (4 + math.random() * 3.5)
	local duration = if isEmber then 1.15 else 0.95
	local endCF = CFrame.new(startPos + Vector3.new((math.random() - 0.5) * 2.5, riseHeight, (math.random() - 0.5) * 2.5))
		* CFrame.Angles(math.random() * 3, math.random() * 3, 0)

	local tween = TweenService:Create(mote, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = endCF,
		Transparency = 1,
		Size = if isEmber then Vector3.new(0.06, 0.06, 0.06) else moteSize * 1.65,
	})
	tween:Play()
	task.delay(duration + 0.05, function()
		if mote.Parent then
			mote:Destroy()
		end
	end)
end

--------------------------------------------------------------------
-- ÁREAS ROJAS DE ADVERTENCIA (TELEGRAPH SINCRONIZADO CON SERVIDOR)
--------------------------------------------------------------------
local function clearActiveTelegraphs()
	for _, item in ipairs(activeTelegraphs) do
		if item.Container and item.Container.Parent then
			item.Container:Destroy()
		end
	end
	table.clear(activeTelegraphs)
end

local function createTelegraphVisual(payload: { [string]: any })
	local palette = VorakConfig.Appearance.Palette
	local shape = payload.Shape :: string
	local startTime = (payload.StartTime :: number?) or workspace:GetServerTimeNow()
	local impactTime = (payload.ImpactTime :: number?) or (startTime + 1.0)
	local duration = math.max(0.1, (payload.Duration :: number?) or (impactTime - startTime))

	local container = Instance.new("Model")
	container.Name = "VorakTelegraph_" .. tostring(payload.AttackId)
	container.Parent = getEffectsFolder()

	playOptionalSound("Telegraph", nil)

	if shape == "Box" then
		local groundCF = payload.GroundCFrame :: CFrame
		local boxSize = payload.BoxSize :: Vector3
		local width = boxSize.X
		local length = boxSize.Z

		-- Base rectangular translúcida carmesí
		local base = createVfxPart(
			"TelegraphBoxBase",
			Vector3.new(width, 0.12, length),
			groundCF * CFrame.new(0, 0.08, 0),
			palette.Crimson,
			Enum.Material.Neon,
			0.68,
			container
		)

		-- Bordes perimetrales definidos para que el límite de daño sea inequívoco
		local borderThickness = 0.28
		for _, side in ipairs({ -1, 1 }) do
			createVfxPart(
				"BorderSide",
				Vector3.new(borderThickness, 0.16, length),
				groundCF * CFrame.new(side * (width * 0.5 - borderThickness * 0.5), 0.10, 0),
				palette.EmberNeon,
				Enum.Material.Neon,
				0.18,
				container
			)
			createVfxPart(
				"BorderCap",
				Vector3.new(width, 0.16, borderThickness),
				groundCF * CFrame.new(0, 0.10, side * (length * 0.5 - borderThickness * 0.5)),
				palette.EmberNeon,
				Enum.Material.Neon,
				0.18,
				container
			)
		end

		-- Relleno progresivo desde Vorak hacia el frente hasta el instante exacto de ImpactTime
		local fill = createVfxPart(
			"TelegraphBoxFill",
			Vector3.new(width, 0.15, 0.1),
			groundCF * CFrame.new(0, 0.11, length * 0.5),
			palette.EmberNeon,
			Enum.Material.Neon,
			0.36,
			container
		)

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local progress = math.clamp(1 - ((impactTime - nowServer) / duration), 0, 1)
				local curLen = math.max(0.15, length * progress)
				-- groundCF mira hacia -Z; el borde cercano a Vorak está en +length*0.5
				local zOffset = (length * 0.5) - (curLen * 0.5)
				fill.Size = Vector3.new(width, 0.15, curLen)
				fill.CFrame = groundCF * CFrame.new(0, 0.11, zOffset)
				base.Transparency = 0.70 - progress * 0.15
			end,
		})
	elseif shape == "Circle" then
		local center = payload.Center :: Vector3
		local radius = payload.Radius :: number
		local cylCF = CFrame.new(center + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))

		createVfxPart(
			"TelegraphCircleOuter",
			Vector3.new(0.12, radius * 2, radius * 2),
			cylCF,
			palette.Crimson,
			Enum.Material.Neon,
			0.70,
			container,
			Enum.PartType.Cylinder
		)

		local innerFill = createVfxPart(
			"TelegraphCircleFill",
			Vector3.new(0.16, 0.2, 0.2),
			CFrame.new(center + Vector3.new(0, 0.11, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			palette.EmberNeon,
			Enum.Material.Neon,
			0.32,
			container,
			Enum.PartType.Cylinder
		)

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local progress = math.clamp(1 - ((impactTime - nowServer) / duration), 0, 1)
				local d = math.max(0.25, radius * 2 * progress)
				innerFill.Size = Vector3.new(0.16, d, d)
			end,
		})
	elseif shape == "MultiCircle" then
		local circles = (payload.Circles :: { { Center: Vector3, Radius: number } }?) or {}
		local fills: { { Part: Part, Radius: number } } = {}

		for idx, c in ipairs(circles) do
			local baseCF = CFrame.new(c.Center + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
			createVfxPart(
				"MultiOuter_" .. idx,
				Vector3.new(0.12, c.Radius * 2, c.Radius * 2),
				baseCF,
				palette.Crimson,
				Enum.Material.Neon,
				0.66,
				container,
				Enum.PartType.Cylinder
			)
			local fillPart = createVfxPart(
				"MultiFill_" .. idx,
				Vector3.new(0.16, 0.2, 0.2),
				CFrame.new(c.Center + Vector3.new(0, 0.11, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				palette.EmberNeon,
				Enum.Material.Neon,
				0.28,
				container,
				Enum.PartType.Cylinder
			)
			table.insert(fills, { Part = fillPart, Radius = c.Radius })
		end

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local progress = math.clamp(1 - ((impactTime - nowServer) / duration), 0, 1)
				for _, f in ipairs(fills) do
					local d = math.max(0.25, f.Radius * 2 * progress)
					f.Part.Size = Vector3.new(0.16, d, d)
				end
			end,
		})
	end
end

--------------------------------------------------------------------
-- EFECTOS VISUALES DE IMPACTO POR ATAQUE Y FASE
--------------------------------------------------------------------
-- Fase 1: Campanazo -> Grietas incandescentes y nube de polvo/ceniza
local function spawnBellSlamVFX(groundCF: CFrame, boxSize: Vector3)
	local palette = VorakConfig.Appearance.Palette
	local vfxModel = Instance.new("Model")
	vfxModel.Name = "VFX_BellSlam"
	vfxModel.Parent = getEffectsFolder()

	local width = boxSize.X
	local length = boxSize.Z

	-- Fisuras longitudinales y ramificaciones de carbón y brasa Neon
	local fissureLines = 7
	for i = 1, fissureLines do
		local xFrac = ((i - 1) / math.max(1, fissureLines - 1)) - 0.5
		local xPos = xFrac * (width * 0.78)
		local yawJitter = math.rad((math.random() - 0.5) * 16)
		local crackCF = groundCF * CFrame.new(xPos, 0.10, 0) * CFrame.Angles(0, yawJitter, 0)

		local darkCrack = createVfxPart(
			"CharcoalCrack",
			Vector3.new(0.65, 0.14, length * 0.92),
			crackCF,
			palette.Charcoal,
			Enum.Material.Slate,
			0.05,
			vfxModel
		)
		local emberVein = createVfxPart(
			"EmberCrack",
			Vector3.new(0.24, 0.18, length * 0.88),
			crackCF,
			palette.EmberNeon,
			Enum.Material.Neon,
			0.0,
			vfxModel
		)

		TweenService:Create(emberVein, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
		TweenService:Create(darkCrack, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
	end

	-- Nubes de polvo de ceniza clara expandiéndose a los costados del golpe
	for i = 1, 12 do
		local rx = (math.random() - 0.5) * width
		local rz = (math.random() - 0.5) * length
		local puffStart = (groundCF * CFrame.new(rx, 0.7, rz)).Position
		local dust = createVfxPart(
			"AshDustPuff",
			Vector3.new(2.4, 2.0, 2.4),
			CFrame.new(puffStart),
			if i % 2 == 0 then palette.LightAsh else palette.Charcoal,
			Enum.Material.SmoothPlastic,
			0.32,
			vfxModel,
			Enum.PartType.Ball
		)

		local drift = puffStart + Vector3.new((math.random() - 0.5) * 8, 3.2 + math.random() * 2.5, (math.random() - 0.5) * 8)
		TweenService:Create(dust, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = drift,
			Size = Vector3.new(6.8, 5.2, 6.8),
			Transparency = 1,
		}):Play()
	end

	task.delay(1.25, function()
		if vfxModel.Parent then
			vfxModel:Destroy()
		end
	end)
end

-- Fase 2: Péndulo carmesí -> Estela circular en arco de 360° alrededor de Vorak
local function spawnCrimsonPendulumVFX(center: Vector3, radius: number)
	local palette = VorakConfig.Appearance.Palette
	local vfxModel = Instance.new("Model")
	vfxModel.Name = "VFX_CrimsonPendulum"
	vfxModel.Parent = getEffectsFolder()

	local arcSegments = 18
	local sweepY = center.Y + 4.2
	local chord = 2 * radius * math.sin(math.pi / arcSegments) + 0.8

	for i = 1, arcSegments do
		local theta = ((i - 1) / arcSegments) * math.pi * 2
		local radial = Vector3.new(math.cos(theta), 0, math.sin(theta))
		local segPos = Vector3.new(center.X, sweepY, center.Z) + radial * (radius * 0.90)
		local tangentCF = CFrame.lookAt(segPos, segPos + radial:Cross(Vector3.yAxis))

		local outerArc = createVfxPart(
			"CrimsonArcBlade",
			Vector3.new(3.2, 0.45, chord),
			tangentCF * CFrame.Angles(0, 0, math.rad(12)),
			if i % 3 == 0 then palette.Charcoal else palette.Crimson,
			Enum.Material.Neon,
			0.12,
			vfxModel
		)
		local innerNeon = createVfxPart(
			"EmberArcCore",
			Vector3.new(1.4, 0.62, chord * 0.95),
			tangentCF * CFrame.new(-0.6, 0, 0),
			palette.EmberNeon,
			Enum.Material.Neon,
			0.0,
			vfxModel
		)

		local expandedPos = segPos + radial * 2.8
		TweenService:Create(outerArc, TweenInfo.new(0.52, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = expandedPos,
			Size = Vector3.new(0.4, 0.15, chord * 1.12),
			Transparency = 1,
		}):Play()
		TweenService:Create(innerNeon, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = expandedPos,
			Transparency = 1,
		}):Play()
	end

	-- Onda expansiva a ras de suelo
	local groundRing = createVfxPart(
		"PendulumShockDisc",
		Vector3.new(0.22, radius * 1.5, radius * 1.5),
		CFrame.new(center + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		palette.EmberNeon,
		Enum.Material.Neon,
		0.35,
		vfxModel,
		Enum.PartType.Cylinder
	)
	TweenService:Create(groundRing, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, radius * 2.15, radius * 2.15),
		Transparency = 1,
	}):Play()

	task.delay(0.65, function()
		if vfxModel.Parent then
			vfxModel:Destroy()
		end
	end)
end

-- Fase 3: Erupción de ceniza -> Picos volcánicos carmesí y negros emergiendo bajo cada círculo
local function spawnAshEruptionVFX(circles: { { Center: Vector3, Radius: number } })
	local palette = VorakConfig.Appearance.Palette
	local vfxModel = Instance.new("Model")
	vfxModel.Name = "VFX_AshEruption"
	vfxModel.Parent = getEffectsFolder()

	for _, c in ipairs(circles) do
		-- Cráter luminoso base
		local crater = createVfxPart(
			"EruptionCrater",
			Vector3.new(0.24, c.Radius * 1.9, c.Radius * 1.9),
			CFrame.new(c.Center + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			palette.EmberNeon,
			Enum.Material.Neon,
			0.15,
			vfxModel,
			Enum.PartType.Cylinder
		)
		TweenService:Create(crater, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()

		-- Racimo de picos dentados negros y carmesí (fiel al arte inferior derecho de la referencia)
		local spikeCount = 7
		for i = 1, spikeCount do
			local isCenter = (i == 1)
			local angle = ((i - 1) / math.max(1, spikeCount - 1)) * math.pi * 2
			local dist = if isCenter then 0 else c.Radius * (0.45 + (i % 2) * 0.25)
			local spikeHeight = if isCenter then 13.5 else (8.5 + (i % 3) * 2.2)
			local spikeWidth = if isCenter then 3.2 else 2.2
			local tilt = if isCenter then 0 else math.rad(16)

			local baseXZ = c.Center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
			local orient = CFrame.new(baseXZ)
				* CFrame.Angles(0, angle, 0)
				* CFrame.Angles(tilt, 0, 0)

			local spikeColor = if i % 2 == 1 then palette.Charcoal else palette.Crimson
			local spikeMat = if i % 2 == 1 then Enum.Material.Slate else Enum.Material.Neon

			local spike = createVfxWedge(
				"EruptionSpike",
				Vector3.new(spikeWidth, spikeHeight, spikeWidth),
				orient * CFrame.new(0, -spikeHeight * 0.5, 0),
				spikeColor,
				spikeMat,
				0,
				vfxModel
			)

			-- Filo interior Neon incandescente
			local coreSpike = createVfxWedge(
				"EruptionSpikeCore",
				Vector3.new(spikeWidth * 0.45, spikeHeight * 0.92, spikeWidth * 0.45),
				orient * CFrame.new(0, -spikeHeight * 0.5, -0.15),
				palette.EmberNeon,
				Enum.Material.Neon,
				0.05,
				vfxModel
			)

			local targetUp = orient * CFrame.new(0, spikeHeight * 0.44, 0)
			TweenService:Create(spike, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = targetUp,
			}):Play()
			TweenService:Create(coreSpike, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = targetUp * CFrame.new(0, 0, -0.15),
			}):Play()

			task.delay(0.55, function()
				if spike.Parent then
					TweenService:Create(spike, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = orient * CFrame.new(0, -spikeHeight * 0.55, 0),
						Transparency = 1,
					}):Play()
				end
				if coreSpike.Parent then
					TweenService:Create(coreSpike, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
					}):Play()
				end
			end)
		end
	end

	task.delay(1.1, function()
		if vfxModel.Parent then
			vfxModel:Destroy()
		end
	end)
end

-- Onda de rugido en transición de fase
local function spawnPhaseRoarVFX(model: Model, newPhase: number)
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local palette = VorakConfig.Appearance.Palette
	local vfxFolder = getEffectsFolder()

	playOptionalSound("PhaseRoar", hrp.Position)
	triggerCameraShake(if newPhase >= 3 then 2.1 else 1.5, 0.65)

	local sphere = createVfxPart(
		"VorakRoarSphere",
		Vector3.new(6, 6, 6),
		CFrame.new(hrp.Position),
		if newPhase >= 3 then palette.Phase3Neon else palette.EmberNeon,
		Enum.Material.Neon,
		0.25,
		vfxFolder,
		Enum.PartType.Ball
	)
	TweenService:Create(sphere, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(44, 44, 44),
		Transparency = 1,
	}):Play()

	task.delay(0.8, function()
		if sphere.Parent then
			sphere:Destroy()
		end
	end)
end

-- Desintegración de ceniza al morir
local function spawnDeathCollapseVFX(worldPos: Vector3)
	playOptionalSound("Death", worldPos)
	triggerCameraShake(1.6, 0.55)

	for _ = 1, 28 do
		spawnProceduralAuraMote(worldPos - Vector3.new(0, 6, 0), 3)
	end
end

--------------------------------------------------------------------
-- INICIALIZACIÓN Y CONEXIÓN AL REMOTEEVENT
--------------------------------------------------------------------
function VorakClient.Init()
	if initialized then
		return
	end
	initialized = true

	-- Escanear modelos de Vorak que ya estén presentes en workspace
	local function scanWorkspaceForVorak(container: Instance)
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Model") and child:GetAttribute("IsVorakBoss") == true then
				attachBossClientVisuals(child)
			end
		end
	end

	scanWorkspaceForVorak(workspace)
	local activeEnemies = workspace:FindFirstChild("ActiveEnemies")
	if activeEnemies then
		scanWorkspaceForVorak(activeEnemies)
		activeEnemies.ChildAdded:Connect(function(child)
			if child:IsA("Model") and child:GetAttribute("IsVorakBoss") == true then
				attachBossClientVisuals(child)
			end
		end)
	end

	workspace.ChildAdded:Connect(function(child)
		if child:IsA("Model") and child:GetAttribute("IsVorakBoss") == true then
			attachBossClientVisuals(child)
		elseif child.Name == "ActiveEnemies" and child:IsA("Folder") then
			scanWorkspaceForVorak(child)
			child.ChildAdded:Connect(function(enemyChild)
				if enemyChild:IsA("Model") and enemyChild:GetAttribute("IsVorakBoss") == true then
					attachBossClientVisuals(enemyChild)
				end
			end)
		end
	end)

	-- Loop de RenderStepped en cliente: giro/oscilación de corona, aura, telégrafos y sacudida de respaldo
	RunService.RenderStepped:Connect(function(dt: number)
		local nowClock = os.clock()
		local nowServer = workspace:GetServerTimeNow()
		local crownCfg = VorakConfig.Appearance.Crown
		local auraCfg = VorakConfig.Appearance.Aura

		-- 1. Corona flotante y motas de aura por instancia activa de Vorak
		for model, entry in pairs(trackedBosses) do
			if not model.Parent then
				cleanupBossVisuals(model)
				continue
			end

			local spinMult = if entry.Phase >= 3 then crownCfg.Phase3SpinMultiplier else 1.0
			entry.CrownAngle = (entry.CrownAngle + dt * crownCfg.SpinSpeedRadians * spinMult) % (math.pi * 2)
			local bobOffset = math.sin(nowClock * crownCfg.BobFrequency) * crownCfg.BobAmplitude

			if entry.CrownMotor and entry.CrownBaseC0 and entry.CrownMotor.Parent then
				entry.CrownMotor.C0 = entry.CrownBaseC0
					* CFrame.new(0, bobOffset, 0)
					* CFrame.Angles(0, entry.CrownAngle, 0)
			end

			local moteInterval = if entry.Phase >= 3
				then auraCfg.ProceduralMoteInterval * 0.6
				else auraCfg.ProceduralMoteInterval
			if entry.AuraAttachment and nowClock >= entry.NextMoteAt then
				entry.NextMoteAt = nowClock + moteInterval
				spawnProceduralAuraMote(entry.AuraAttachment.WorldPosition, entry.Phase)
			end
		end

		-- 2. Actualizar áreas rojas de advertencia sincronizadas con GetServerTimeNow()
		for i = #activeTelegraphs, 1, -1 do
			local item = activeTelegraphs[i]
			if nowServer >= item.ImpactTime + 0.06 or not item.Container.Parent then
				if item.Container.Parent then
					item.Container:Destroy()
				end
				table.remove(activeTelegraphs, i)
			else
				item.Update(nowServer)
			end
		end

		-- 3. Sacudida de cámara autónoma de respaldo si la cámara no es Scriptable
		local cam = workspace.CurrentCamera
		local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
		local localHum = localChar and localChar:FindFirstChildOfClass("Humanoid")
		if localHum and cam and cam.CameraType ~= Enum.CameraType.Scriptable then
			if nowClock < fallbackShakeEndsAt and fallbackShakeIntensity > 0 then
				localHum.CameraOffset = Vector3.new(
					(math.random() - 0.5) * fallbackShakeIntensity,
					(math.random() - 0.5) * fallbackShakeIntensity,
					0
				)
			elseif localHum.CameraOffset.Magnitude > 0.001 then
				localHum.CameraOffset = localHum.CameraOffset:Lerp(Vector3.zero, math.clamp(dt * 15, 0, 1))
			end
		end
	end)

	-- Conectar al RemoteEvent de Vorak en ReplicatedStorage
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild(VorakConfig.Identity.RemoteEventName, 30)
		if not remote or not remote:IsA("RemoteEvent") then
			return
		end

		remote.OnClientEvent:Connect(function(eventType: string, payload: { [string]: any }?)
			local data = payload or {}

			if eventType == "BossSpawned" then
				local model = data.Model :: Model?
				if model and model:IsA("Model") then
					attachBossClientVisuals(model)
					local st = (model:GetAttribute("VorakState") :: string?) or "Idle"
					updateBossHud(
						(data.Health :: number?) or VorakConfig.Stats.MaxHealth,
						(data.MaxHealth :: number?) or VorakConfig.Stats.MaxHealth,
						(data.Phase :: number?) or 1,
						false,
						st ~= "Idle"
					)
				end
			elseif eventType == "StateChanged" then
				local model = data.Model :: Model?
				local state = data.State :: string?
				if model == currentHudModel and model then
					local hum = model:FindFirstChildOfClass("Humanoid")
					if state == "Idle" or state == "Dead" then
						if state == "Idle" then
							clearActiveTelegraphs()
						end
						updateBossHud(0, 1, 1, false, false)
					elseif hum then
						local phase = (data.Phase :: number?) or 1
						local inv = (model:GetAttribute("VorakInvulnerable") :: boolean?) == true
						updateBossHud(hum.Health, hum.MaxHealth, phase, inv, true)
					end
				end
			elseif eventType == "HealthUpdated" then
				local model = data.Model :: Model?
				if model then
					attachBossClientVisuals(model)
				end
				local st = if model then (model:GetAttribute("VorakState") :: string?) or "Chase" else "Chase"
				updateBossHud(
					(data.Health :: number?) or 0,
					(data.MaxHealth :: number?) or VorakConfig.Stats.MaxHealth,
					(data.Phase :: number?) or 1,
					(data.Invulnerable :: boolean?) == true,
					st ~= "Idle" and st ~= "Dead"
				)
			elseif eventType == "Telegraph" then
				createTelegraphVisual(data)
			elseif eventType == "AttackImpact" then
				clearActiveTelegraphs()
				local attackId = tostring(data.AttackId or "")
				local intensity = (data.ShakeIntensity :: number?) or 1.2
				local shakeDur = (data.ShakeDuration :: number?) or 0.3
				triggerCameraShake(intensity, shakeDur)

				if attackId == "BellSlam" then
					local gcf = (data.GroundCFrame :: CFrame?) or CFrame.identity
					local bsz = (data.BoxSize :: Vector3?) or Vector3.new(13.5, 11, 26)
					playOptionalSound("BellSlam", gcf.Position)
					spawnBellSlamVFX(gcf, bsz)
				elseif attackId == "CrimsonPendulum" then
					local center = (data.Center :: Vector3?) or Vector3.zero
					local radius = (data.Radius :: number?) or 22.5
					playOptionalSound("CrimsonPendulum", center)
					spawnCrimsonPendulumVFX(center, radius)
				elseif attackId == "AshEruption" then
					local circles = (data.Circles :: { { Center: Vector3, Radius: number } }?) or {}
					local firstPos = if #circles > 0 then circles[1].Center else nil
					playOptionalSound("AshEruption", firstPos)
					spawnAshEruptionVFX(circles)
				end
			elseif eventType == "PhaseTransition" then
				clearActiveTelegraphs()
				local model = data.Model :: Model?
				local newPhase = (data.NewPhase :: number?) or 2
				if model and model:IsA("Model") then
					spawnPhaseRoarVFX(model, newPhase)
				end
			elseif eventType == "BossDied" then
				clearActiveTelegraphs()
				local model = data.Model :: Model?
				local pos = (data.Position :: Vector3?) or Vector3.zero
				spawnDeathCollapseVFX(pos)
				if model then
					cleanupBossVisuals(model)
				end
				updateBossHud(0, 1, 1, false, false)
			end
		end)
	end)
end

return VorakClient
