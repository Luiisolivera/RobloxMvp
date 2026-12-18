--!strict
-- Controlador de cliente de Vael, el Soberano del Abismo.
-- Responsable únicamente de VFX, corona gravitacional, aura de vacío, telegraphs
-- sincronizados con workspace:GetServerTimeNow(), temblor de cámara, distorsiones
-- locales y barra de vida del jefe. Jamás calcula ni reporta daño.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VaelConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VaelConfig"))

local clientRoot = script.Parent.Parent.Parent
local controllers = clientRoot:FindFirstChild("Controllers")
local CameraControllerModule = if controllers then controllers:FindFirstChild("CameraController") else nil
local CameraController: { TriggerScreenShake: ((intensity: number, duration: number) -> ())? }? = if CameraControllerModule
		and CameraControllerModule:IsA("ModuleScript")
	then (require :: any)(CameraControllerModule)
	else nil

type ActiveTelegraph = {
	Container: Instance,
	ImpactTime: number,
	Update: (nowServer: number) -> (),
}

type TrackedVaelVisuals = {
	Model: Model,
	Humanoid: Humanoid,
	HRP: BasePart,
	CrownMotor: Motor6D?,
	CrownBaseC0: CFrame?,
	SecondaryCrownMotor: Motor6D?,
	SecondaryCrownBaseC0: CFrame?,
	CrownAngle: number,
	SecondaryAngle: number,
	Phase: number,
	NextStoneAt: number,
	NextWaveAt: number,
	Connections: { RBXScriptConnection },
}

local VaelClient = {}

local initialized = false
local effectsFolder: Folder? = nil
local trackedBosses: { [Model]: TrackedVaelVisuals } = {}
local activeTelegraphs: { ActiveTelegraph } = {}

local fallbackShakeIntensity = 0
local fallbackShakeEndsAt = 0

-- HUD de Jefe
local bossGui: ScreenGui? = nil
local bossHpFill: Frame? = nil
local bossHpLabel: TextLabel? = nil
local bossPhaseLabel: TextLabel? = nil
local bossFrame: Frame? = nil
local activeHudBoss: Model? = nil

local function getEffectsFolder(): Folder
	if effectsFolder and effectsFolder.Parent then
		return effectsFolder
	end
	local existing = workspace:FindFirstChild("VaelClientEffects")
	if existing and existing:IsA("Folder") then
		effectsFolder = existing
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "VaelClientEffects"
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
	part.Massless = true
	part.CastShadow = false
	part.Parent = parent
	return part
end

local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
groundRayParams.RespectCanCollide = true

local function resolveGroundY(pos: Vector3, serverGroundY: number?): number
	if serverGroundY ~= nil then
		return serverGroundY
	end
	local filter: { Instance } = {}
	for _, folderName in ipairs({ "VaelClientEffects", "ActiveEnemies", "ActiveAllies" }) do
		local f = workspace:FindFirstChild(folderName)
		if f then
			table.insert(filter, f)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	groundRayParams.FilterDescendantsInstances = filter
	local hit = workspace:Raycast(Vector3.new(pos.X, pos.Y + 12, pos.Z), Vector3.new(0, -45, 0), groundRayParams)
	if hit then
		return hit.Position.Y
	end
	return pos.Y - 9.8
end

local function clearActiveTelegraphs()
	for i = #activeTelegraphs, 1, -1 do
		local tg = activeTelegraphs[i]
		if tg.Container.Parent then
			tg.Container:Destroy()
		end
		table.remove(activeTelegraphs, i)
	end
end

local function triggerShake(intensity: number, duration: number)
	if CameraController and CameraController.TriggerScreenShake then
		CameraController.TriggerScreenShake(intensity, duration)
		return
	end
	fallbackShakeIntensity = math.max(fallbackShakeIntensity, intensity)
	fallbackShakeEndsAt = math.max(fallbackShakeEndsAt, os.clock() + duration)
end

local function playOptionalSound(soundId: string, position: Vector3, volume: number, pitch: number)
	if soundId == "" then
		return
	end
	local holder = createVfxPart("VaelSound", Vector3.new(0.2, 0.2, 0.2), CFrame.new(position), Color3.new(), Enum.Material.SmoothPlastic, 1, getEffectsFolder())
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.RollOffMaxDistance = 160
	sound.Parent = holder
	sound:Play()
	task.delay(4, function()
		if holder.Parent then
			holder:Destroy()
		end
	end)
end

local function triggerGravityDistortion(duration: number, tintColor: Color3, contrastBoost: number, fovPulse: number)
	local existingCc = Lighting:FindFirstChild("VaelGravityDistortion")
	if existingCc then
		existingCc:Destroy()
	end

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VaelGravityDistortion"
	cc.TintColor = tintColor
	cc.Contrast = contrastBoost
	cc.Saturation = -0.25
	cc.Parent = Lighting

	local cam = workspace.CurrentCamera
	local canModifyFov = cam ~= nil and cam.CameraType ~= Enum.CameraType.Scriptable and fovPulse ~= 0
	local origFov = if cam then cam.FieldOfView else 70
	if canModifyFov and cam then
		TweenService:Create(cam, TweenInfo.new(duration * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = math.clamp(origFov + fovPulse, 20, 100),
		}):Play()
	end

	task.delay(duration * 0.4, function()
		if cc.Parent then
			TweenService:Create(cc, TweenInfo.new(duration * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				TintColor = Color3.new(1, 1, 1),
				Contrast = 0,
				Saturation = 0,
			}):Play()
		end
		local curCam = workspace.CurrentCamera
		if canModifyFov and curCam and curCam.CameraType ~= Enum.CameraType.Scriptable then
			TweenService:Create(curCam, TweenInfo.new(duration * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FieldOfView = origFov,
			}):Play()
		end
	end)

	task.delay(duration + 0.1, function()
		if cc.Parent then
			cc:Destroy()
		end
	end)
end

local function ensureBossHud()
	if bossGui and bossGui.Parent then
		return
	end
	local player = Players.LocalPlayer
	if not player then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "VaelBossHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = playerGui
	bossGui = gui

	local frame = Instance.new("Frame")
	frame.Name = "Container"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 6)
	frame.Size = UDim2.fromScale(0.46, 0.086)
	frame.BackgroundColor3 = VaelConfig.Palette.AbyssalBlack
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	bossFrame = frame

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(250, 54)
	sizeConstraint.MaxSize = Vector2.new(540, 68)
	sizeConstraint.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = VaelConfig.Palette.GravityViolet
	stroke.Thickness = 2
	stroke.Parent = frame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Name = "BossName"
	title.BackgroundTransparency = 1
	title.Position = UDim2.new(0.03, 0, 0.06, 0)
	title.Size = UDim2.new(0.62, 0, 0.42, 0)
	title.Font = Enum.Font.GothamBold
	title.Text = VaelConfig.BossName
	title.TextColor3 = VaelConfig.Palette.SpectralWhite
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = frame

	local phaseLbl = Instance.new("TextLabel")
	phaseLbl.Name = "PhaseLabel"
	phaseLbl.BackgroundTransparency = 1
	phaseLbl.Position = UDim2.new(0.60, 0, 0.08, 0)
	phaseLbl.Size = UDim2.new(0.37, 0, 0.38, 0)
	phaseLbl.Font = Enum.Font.GothamMedium
	phaseLbl.Text = VaelConfig.PhaseTitles[1]
	phaseLbl.TextColor3 = VaelConfig.Palette.GravityGlow
	phaseLbl.TextScaled = true
	phaseLbl.TextXAlignment = Enum.TextXAlignment.Right
	phaseLbl.Parent = frame
	bossPhaseLabel = phaseLbl

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.Position = UDim2.new(0.03, 0, 0.54, 0)
	barBg.Size = UDim2.new(0.94, 0, 0.32, 0)
	barBg.BackgroundColor3 = VaelConfig.Palette.ViolaceousGray
	barBg.BorderSizePixel = 0
	barBg.Parent = frame

	local barBgCorner = Instance.new("UICorner")
	barBgCorner.CornerRadius = UDim.new(0, 5)
	barBgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = VaelConfig.Palette.GravityViolet
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	bossHpFill = fill

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = fill

	local hpText = Instance.new("TextLabel")
	hpText.Name = "HpText"
	hpText.BackgroundTransparency = 1
	hpText.Size = UDim2.new(1, 0, 1, 0)
	hpText.Font = Enum.Font.GothamBold
	hpText.Text = ""
	hpText.TextColor3 = VaelConfig.Palette.SpectralWhite
	hpText.TextScaled = true
	hpText.Parent = barBg
	bossHpLabel = hpText
end

local function updateBossHud(model: Model?, phase: number?)
	ensureBossHud()
	if not bossFrame or not bossHpFill or not bossHpLabel or not bossPhaseLabel then
		return
	end
	local player = Players.LocalPlayer
	local pGui = if player then player:FindFirstChildOfClass("PlayerGui") else nil
	if pGui and pGui:FindFirstChild("SalvandoDimensionesHUD") then
		-- UIController ya muestra la barra de HP del jefe en TopBar
		bossFrame.Visible = false
		return
	end
	if not model or not model.Parent then
		bossFrame.Visible = false
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		bossFrame.Visible = false
		return
	end

	bossFrame.Visible = true
	local ratio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
	bossHpFill.Size = UDim2.new(ratio, 0, 1, 0)
	bossHpLabel.Text = string.format("%d / %d", math.ceil(hum.Health), math.ceil(hum.MaxHealth))
	if phase and VaelConfig.PhaseTitles[phase] then
		bossPhaseLabel.Text = VaelConfig.PhaseTitles[phase]
	end
end

local function attachAuraToBoss(model: Model): TrackedVaelVisuals?
	if trackedBosses[model] then
		return trackedBosses[model]
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = model:FindFirstChild("Torso") :: BasePart?
	local head = model:FindFirstChild("Head") :: BasePart?
	if not hum or not hrp or not torso then
		return nil
	end

	local pal = VaelConfig.Palette
	local auraAttachment = Instance.new("Attachment")
	auraAttachment.Name = "VaelAuraAttachment"
	auraAttachment.Parent = torso

	-- Humo negro del abismo
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "AbyssalSmoke"
	smoke.Color = ColorSequence.new(pal.AbyssalBlack, pal.DarkViolet)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 5.2) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.2, 2.0)
	smoke.Rate = VaelConfig.Visuals.Aura.SmokeRate
	smoke.Speed = NumberRange.new(1.5, 4.5)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Parent = auraAttachment

	-- Partículas gravitacionales violetas
	local gravityMotes = Instance.new("ParticleEmitter")
	gravityMotes.Name = "GravityParticles"
	gravityMotes.Color = ColorSequence.new(pal.GravityViolet, pal.GravityGlow)
	gravityMotes.LightEmission = 0.85
	gravityMotes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	gravityMotes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	gravityMotes.Lifetime = NumberRange.new(0.8, 1.5)
	gravityMotes.Rate = VaelConfig.Visuals.Aura.GravityParticleRate
	gravityMotes.Speed = NumberRange.new(2, 6)
	gravityMotes.Acceleration = Vector3.new(0, 4, 0)
	gravityMotes.SpreadAngle = Vector2.new(180, 180)
	gravityMotes.Parent = auraAttachment

	local crownMotor = if head then head:FindFirstChild("CrownMotor") :: Motor6D? else nil
	local secondaryMotor = if head then head:FindFirstChild("SecondaryCrownMotor") :: Motor6D? else nil

	local entry: TrackedVaelVisuals = {
		Model = model,
		Humanoid = hum,
		HRP = hrp,
		CrownMotor = crownMotor,
		CrownBaseC0 = if crownMotor then crownMotor.C0 else nil,
		SecondaryCrownMotor = secondaryMotor,
		SecondaryCrownBaseC0 = if secondaryMotor then secondaryMotor.C0 else nil,
		CrownAngle = 0,
		SecondaryAngle = 0,
		Phase = 1,
		NextStoneAt = 0,
		NextWaveAt = 0,
		Connections = {},
	}

	table.insert(entry.Connections, hum.HealthChanged:Connect(function()
		if activeHudBoss == model then
			updateBossHud(model, entry.Phase)
		end
	end))

	table.insert(entry.Connections, model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			for _, conn in ipairs(entry.Connections) do
				conn:Disconnect()
			end
			trackedBosses[model] = nil
			if activeHudBoss == model then
				activeHudBoss = nil
				updateBossHud(nil, nil)
			end
		end
	end))

	trackedBosses[model] = entry
	return entry
end

local function spawnGroundCracks(center: Vector3, radius: number, count: number, serverGroundY: number?)
	local folder = getEffectsFolder()
	local pal = VaelConfig.Palette
	local gy = resolveGroundY(center, serverGroundY) + 0.06
	for i = 1, count do
		local angle = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local len = radius * (0.55 + math.random() * 0.4)
		local pos = Vector3.new(center.X + math.cos(angle) * (len * 0.5), gy, center.Z + math.sin(angle) * (len * 0.5))
		local crack = createVfxPart(
			"GravityCrack",
			Vector3.new(0.45, 0.08, len),
			CFrame.lookAt(pos, Vector3.new(center.X, gy, center.Z)),
			if i % 2 == 0 then pal.AbyssalBlack else pal.GravityViolet,
			if i % 2 == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			0.15,
			folder
		)
		TweenService:Create(crack, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
		task.delay(2.3, function()
			if crack.Parent then
				crack:Destroy()
			end
		end)
	end
end

local function spawnExpandingRing(center: Vector3, maxRadius: number, color: Color3, duration: number, serverGroundY: number?)
	local folder = getEffectsFolder()
	local gy = resolveGroundY(center, serverGroundY) + 0.12
	local ring = createVfxPart(
		"GravityWave",
		Vector3.new(0.25, 2, 2),
		CFrame.new(center.X, gy, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		Enum.Material.Neon,
		0.2,
		folder,
		Enum.PartType.Cylinder
	)
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, maxRadius * 2, maxRadius * 2),
		Transparency = 1,
	}):Play()
	task.delay(duration + 0.05, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function handleTelegraph(data: { [string]: any })
	local folder = getEffectsFolder()
	local pal = VaelConfig.Palette
	local attackId = data.AttackId :: string
	local impactTime = (data.ImpactTime :: number?) or (workspace:GetServerTimeNow() + 1)
	local duration = (data.TelegraphDuration :: number?) or 1
	local serverGroundY = data.GroundY :: number?

	if attackId == "Domain" then
		local center = data.Center :: Vector3
		local radius = (data.Radius :: number?) or 30
		local gy = resolveGroundY(center, serverGroundY) + 0.08
		local container = Instance.new("Folder")
		container.Name = "DomainTelegraph"
		container.Parent = folder

		local outer = createVfxPart(
			"OuterCircle",
			Vector3.new(0.12, radius * 2, radius * 2),
			CFrame.new(center.X, gy, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
			pal.GravityViolet,
			Enum.Material.Neon,
			0.55,
			container,
			Enum.PartType.Cylinder
		)
		local inner = createVfxPart(
			"InnerCompress",
			Vector3.new(0.16, radius * 2, radius * 2),
			CFrame.new(center.X, gy + 0.05, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
			pal.GravityGlow,
			Enum.Material.Neon,
			0.35,
			container,
			Enum.PartType.Cylinder
		)

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local rem = math.clamp((impactTime - nowServer) / math.max(0.05, duration), 0, 1)
				local size = math.max(2, radius * 2 * rem)
				inner.Size = Vector3.new(0.16, size, size)
				outer.Transparency = 0.45 + 0.15 * math.sin(nowServer * 12)
			end,
		})
	elseif attackId == "HeavyPunch" then
		local hitboxCF = data.HitboxCFrame :: CFrame
		local boxSize = (data.BoxSize :: Vector3?) or Vector3.new(12, 12, 18)
		local gy = resolveGroundY(hitboxCF.Position, serverGroundY) + 0.1
		local container = Instance.new("Folder")
		container.Name = "PunchTelegraph"
		container.Parent = folder

		local groundCF = CFrame.new(hitboxCF.Position.X, gy, hitboxCF.Position.Z) * hitboxCF.Rotation
		local framePart = createVfxPart(
			"DangerBox",
			Vector3.new(boxSize.X, 0.12, boxSize.Z),
			groundCF,
			pal.DarkViolet,
			Enum.Material.Neon,
			0.55,
			container
		)
		local fillPart = createVfxPart(
			"DangerFill",
			Vector3.new(boxSize.X, 0.16, 0.5),
			groundCF,
			pal.GravityGlow,
			Enum.Material.Neon,
			0.25,
			container
		)

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local progress = 1 - math.clamp((impactTime - nowServer) / math.max(0.05, duration), 0, 1)
				fillPart.Size = Vector3.new(boxSize.X, 0.16, math.max(0.5, boxSize.Z * progress))
				framePart.Transparency = 0.45
			end,
		})
	elseif attackId == "Singularity" then
		local startPos = data.StartPos :: Vector3
		local targetPos = data.TargetPos :: Vector3
		local radius = (data.Radius :: number?) or 14
		local travelDur = (data.TravelDuration :: number?) or 0.6
		local gy = resolveGroundY(targetPos, serverGroundY) + 0.1

		local container = Instance.new("Folder")
		container.Name = "SingularityTelegraph"
		container.Parent = folder

		local marker = createVfxPart(
			"ImpactZone",
			Vector3.new(0.14, radius * 2, radius * 2),
			CFrame.new(targetPos.X, gy, targetPos.Z) * CFrame.Angles(0, 0, math.pi / 2),
			pal.GravityViolet,
			Enum.Material.Neon,
			0.45,
			container,
			Enum.PartType.Cylinder
		)
		local coreOrb = createVfxPart(
			"SingularityOrb",
			Vector3.new(2.2, 2.2, 2.2),
			CFrame.new(startPos),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			0,
			container,
			Enum.PartType.Ball
		)
		local orbAura = createVfxPart(
			"SingularityGlow",
			Vector3.new(3.2, 3.2, 3.2),
			CFrame.new(startPos),
			pal.GravityGlow,
			Enum.Material.Neon,
			0.45,
			container,
			Enum.PartType.Ball
		)

		local launchTime = impactTime - travelDur
		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				marker.Transparency = 0.35 + 0.2 * math.sin(nowServer * 10)
				if nowServer >= launchTime then
					local alpha = math.clamp((nowServer - launchTime) / math.max(0.05, travelDur), 0, 1)
					local curPos = startPos:Lerp(targetPos, alpha)
					coreOrb.Position = curPos
					orbAura.Position = curPos
				end
			end,
		})
	elseif attackId == "Ultimate" then
		local center = data.Center :: Vector3
		local radius = (data.Radius :: number?) or 55
		local gy = resolveGroundY(center, serverGroundY) + 0.1
		local container = Instance.new("Folder")
		container.Name = "UltimateTelegraph"
		container.Parent = folder

		triggerGravityDistortion(duration, Color3.fromRGB(165, 130, 220), 0.15, -6)

		local areaRing = createVfxPart(
			"UltimateArea",
			Vector3.new(0.18, radius * 2, radius * 2),
			CFrame.new(center.X, gy, center.Z) * CFrame.Angles(0, 0, math.pi / 2),
			pal.GravityViolet,
			Enum.Material.Neon,
			0.45,
			container,
			Enum.PartType.Cylinder
		)
		local skyOrb = createVfxPart(
			"UltimateOrb",
			Vector3.new(4, 4, 4),
			CFrame.new(center + Vector3.new(0, 18, 0)),
			pal.AbyssalBlack,
			Enum.Material.SmoothPlastic,
			0,
			container,
			Enum.PartType.Ball
		)
		local skyAura = createVfxPart(
			"UltimateOrbAura",
			Vector3.new(5.5, 5.5, 5.5),
			CFrame.new(center + Vector3.new(0, 18, 0)),
			pal.GravityGlow,
			Enum.Material.Neon,
			0.35,
			container,
			Enum.PartType.Ball
		)

		table.insert(activeTelegraphs, {
			Container = container,
			ImpactTime = impactTime,
			Update = function(nowServer: number)
				local elapsedRatio = 1 - math.clamp((impactTime - nowServer) / math.max(0.05, duration), 0, 1)
				local orbScale = 4 + elapsedRatio * 9
				if elapsedRatio > 0.75 then
					-- Etapa 3: compresión violenta antes del colapso
					orbScale = math.max(2.5, orbScale * (1 - (elapsedRatio - 0.75) * 2.5))
				end
				skyOrb.Size = Vector3.new(orbScale, orbScale, orbScale)
				skyAura.Size = Vector3.new(orbScale * 1.35, orbScale * 1.35, orbScale * 1.35)
				areaRing.Transparency = 0.25 + 0.2 * math.sin(nowServer * 14)
			end,
		})
	end
end

local function handleImpact(data: { [string]: any })
	local pal = VaelConfig.Palette
	local attackId = data.AttackId :: string
	local shakeInt = (data.ShakeIntensity :: number?) or 1.5
	local shakeDur = (data.ShakeDuration :: number?) or 0.4
	local serverGroundY = data.GroundY :: number?
	triggerShake(shakeInt, shakeDur)

	if attackId == "Domain" then
		local center = data.Center :: Vector3
		local radius = (data.Radius :: number?) or 30
		playOptionalSound(VaelConfig.Assets.AttackSoundId, center, 0.85, 0.85)
		spawnExpandingRing(center, radius, pal.GravityGlow, 0.55, serverGroundY)
		spawnGroundCracks(center, radius, 10, serverGroundY)
		triggerGravityDistortion(0.65, Color3.fromRGB(190, 145, 255), 0.12, 5)
	elseif attackId == "HeavyPunch" then
		local hitboxCF = data.HitboxCFrame :: CFrame
		playOptionalSound(VaelConfig.Assets.AttackSoundId, hitboxCF.Position, 0.9, 0.75)
		spawnExpandingRing(hitboxCF.Position, 14, pal.GravityViolet, 0.35, serverGroundY)
	elseif attackId == "Singularity" then
		local center = data.Center :: Vector3
		local radius = (data.Radius :: number?) or 14
		playOptionalSound(VaelConfig.Assets.AttackSoundId, center, 0.9, 0.95)
		spawnExpandingRing(center, radius, pal.GravityGlow, 0.45, serverGroundY)
		spawnGroundCracks(center, radius, 6, serverGroundY)
		triggerGravityDistortion(0.45, Color3.fromRGB(180, 130, 245), 0.1, 4)
	elseif attackId == "Ultimate" then
		local center = data.Center :: Vector3
		local radius = (data.Radius :: number?) or 55
		playOptionalSound(VaelConfig.Assets.UltimateSoundId, center, 1.0, 0.65)
		spawnExpandingRing(center, radius, pal.GravityGlow, 0.85, serverGroundY)
		spawnExpandingRing(center, radius * 0.65, pal.DarkViolet, 0.65, serverGroundY)
		spawnGroundCracks(center, radius, 18, serverGroundY)
		triggerGravityDistortion(1.2, Color3.fromRGB(145, 95, 235), 0.25, 10)
	end
end

local function scanExistingVaelBosses()
	for _, child in ipairs(workspace:GetChildren()) do
		if child:IsA("Model") and child:GetAttribute("IsVaelBoss") == true then
			attachAuraToBoss(child)
		elseif child:IsA("Folder") and child.Name == "ActiveEnemies" then
			for _, enemy in ipairs(child:GetChildren()) do
				if enemy:IsA("Model") and enemy:GetAttribute("IsVaelBoss") == true then
					attachAuraToBoss(enemy)
				end
			end
		end
	end
end

function VaelClient.Init()
	if initialized then
		return
	end
	initialized = true
	ensureBossHud()
	scanExistingVaelBosses()

	local function hookEnemiesFolder(folder: Instance)
		folder.ChildAdded:Connect(function(child)
			if child:IsA("Model") and child:GetAttribute("IsVaelBoss") == true then
				attachAuraToBoss(child)
			end
		end)
	end

	local existingEnemies = workspace:FindFirstChild("ActiveEnemies")
	if existingEnemies then
		hookEnemiesFolder(existingEnemies)
	end
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "ActiveEnemies" then
			hookEnemiesFolder(child)
			for _, enemy in ipairs(child:GetChildren()) do
				if enemy:IsA("Model") and enemy:GetAttribute("IsVaelBoss") == true then
					attachAuraToBoss(enemy)
				end
			end
		elseif child:IsA("Model") and child:GetAttribute("IsVaelBoss") == true then
			attachAuraToBoss(child)
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local nowServer = workspace:GetServerTimeNow()
		local nowClock = os.clock()

		-- Actualizar telegraphs activos
		for i = #activeTelegraphs, 1, -1 do
			local tg = activeTelegraphs[i]
			if nowServer >= tg.ImpactTime or not tg.Container.Parent then
				if tg.Container.Parent then
					tg.Container:Destroy()
				end
				table.remove(activeTelegraphs, i)
			else
				tg.Update(nowServer)
			end
		end

		-- Animar corona gravitacional, piedras flotantes y ondas en los pies solo si hay algún Vael activo
		if next(trackedBosses) ~= nil then
			local folder = getEffectsFolder()
			local pal = VaelConfig.Palette
			for _, boss in pairs(trackedBosses) do
				if boss.Model.Parent then
					local phaseMod = VaelConfig.PhaseModifiers[boss.Phase] or VaelConfig.PhaseModifiers[1]
					local spinSpeed = VaelConfig.Visuals.Crown.BaseSpinSpeed * phaseMod.CrownSpinMultiplier
					boss.CrownAngle += spinSpeed * dt
					boss.SecondaryAngle -= spinSpeed * 1.35 * dt

					local bob = math.sin(nowClock * VaelConfig.Visuals.Crown.BobFrequency) * VaelConfig.Visuals.Crown.BobAmplitude
					if boss.CrownMotor and boss.CrownBaseC0 then
						boss.CrownMotor.C0 = boss.CrownBaseC0 * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, boss.CrownAngle)
					end
					if boss.SecondaryCrownMotor and boss.SecondaryCrownBaseC0 then
						boss.SecondaryCrownMotor.C0 = boss.SecondaryCrownBaseC0 * CFrame.new(0, -bob * 0.7, 0) * CFrame.Angles(0, 0, boss.SecondaryAngle)
					end

					-- Fragmentos de piedra flotando en el aura
					if nowClock >= boss.NextStoneAt then
						boss.NextStoneAt = nowClock + VaelConfig.Visuals.Aura.StoneInterval
						local angle = math.random() * math.pi * 2
						local dist = 4 + math.random() * 6
						local gy = resolveGroundY(boss.HRP.Position, nil) + 0.4
						local startPos = Vector3.new(
							boss.HRP.Position.X + math.cos(angle) * dist,
							gy,
							boss.HRP.Position.Z + math.sin(angle) * dist
						)
						local stone = createVfxPart(
							"FloatingStone",
							Vector3.new(0.6, 0.45, 0.6),
							CFrame.new(startPos) * CFrame.Angles(math.random(), math.random(), math.random()),
							pal.ViolaceousGray,
							Enum.Material.Slate,
							0.1,
							folder
						)
						TweenService:Create(stone, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
							Position = startPos + Vector3.new(0, 6 + math.random() * 4, 0),
							Transparency = 1,
						}):Play()
						task.delay(1.15, function()
							if stone.Parent then
								stone:Destroy()
							end
						end)
					end

					-- Pequeñas ondas circulares alrededor de sus pies
					if nowClock >= boss.NextWaveAt then
						boss.NextWaveAt = nowClock + VaelConfig.Visuals.Aura.FootWaveInterval
						spawnExpandingRing(boss.HRP.Position, 8, pal.DarkViolet, 0.8, nil)
					end
				end
			end
		end

		-- Sacudida de cámara de respaldo solo si la cámara no es Scriptable
		local cam = workspace.CurrentCamera
		if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
			if nowClock < fallbackShakeEndsAt and fallbackShakeIntensity > 0 then
				local offset = Vector3.new(
					(math.random() - 0.5) * fallbackShakeIntensity * 0.35,
					(math.random() - 0.5) * fallbackShakeIntensity * 0.35,
					0
				)
				cam.CFrame = cam.CFrame * CFrame.new(offset)
			else
				fallbackShakeIntensity = 0
			end
		else
			fallbackShakeIntensity = 0
		end
	end)

	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild(VaelConfig.RemoteEventName, 30)
		if not remote or not remote:IsA("RemoteEvent") then
			return
		end

		remote.OnClientEvent:Connect(function(data: { [string]: any })
			local model = data.BossModel :: Model?
			local eventType = data.EventType :: string?
			if not model or not eventType then
				return
			end

			local tracked = attachAuraToBoss(model)
			if tracked and data.Phase then
				tracked.Phase = data.Phase
			end

			if eventType == "BossSpawned" then
				updateBossHud(nil, nil)
			elseif eventType == "BossEngaged" or eventType == "PhaseChanged" then
				activeHudBoss = model
				updateBossHud(model, data.Phase)
			elseif eventType == "StateChanged" then
				if data.State == "Idle" then
					clearActiveTelegraphs()
					if activeHudBoss == model then
						activeHudBoss = nil
						updateBossHud(nil, nil)
					end
				end
			elseif eventType == "BossDied" then
				clearActiveTelegraphs()
				if activeHudBoss == model then
					activeHudBoss = nil
					updateBossHud(nil, nil)
				end
			elseif eventType == "AttackTelegraph" then
				activeHudBoss = model
				updateBossHud(model, data.Phase)
				handleTelegraph(data)
			elseif eventType == "AttackImpact" then
				handleImpact(data)
			end
		end)
	end)
end

return VaelClient
