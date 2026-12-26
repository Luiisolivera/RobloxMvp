--!strict
-- Efectos visuales (cliente) para los ataques de Zabuza (`HeavySpinSlash`, `SilentKill`,
-- `WaterPrison`, `WaterDragon`, `KirigakureMist` y `ZabuzaDeath`).
-- Usa `VFXPrimitives` (`CreateEffectScope`), `spr` y `CameraController` (`RbxCameraShaker`).

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local spr = require(ReplicatedStorage.ThirdParty.spr)
local config = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local profile = require(ReplicatedStorage.Shared.Configs.EnemyAttackVFXConfig).Zabuza
local primitives = require(script.Parent.Parent.VFXPrimitives)

type EffectScope = primitives.EffectScope
type DragonPayload = config.DragonPayload

local ZabuzaVFX = {}

-- Bus dedicado `Master -> SFX_Boss` con compresor suave para evitar picos en capas simultáneas.
local function getOrCreateSoundGroup(parent: Instance, name: string): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = parent
	return group
end

local masterGroup = getOrCreateSoundGroup(SoundService, "Master")
local bossSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Boss")
getOrCreateSoundGroup(masterGroup, "SFX_Impact")

if not bossSfxGroup:FindFirstChild("BossSfxCompressor") then
	local compressor = Instance.new("CompressorSoundEffect")
	compressor.Name = "BossSfxCompressor"
	compressor.Threshold = -6
	compressor.Ratio = 3.5
	compressor.Attack = 0.01
	compressor.Release = 0.12
	compressor.GainMakeup = 0
	compressor.Parent = bossSfxGroup
end

-- Señal temporal para que `ZabuzaMusic` baje sutilmente durante rugidos, slams y Fase 2.
local function triggerMusicDuck(seconds: number)
	local untilTime = os.clock() + seconds
	local current = SoundService:GetAttribute("ZabuzaMusicDuckUntil")
	if typeof(current) ~= "number" or untilTime > current then
		SoundService:SetAttribute("ZabuzaMusicDuckUntil", untilTime)
	end
end

-- Detecta si Zabuza murió, salió del árbol o recibió un nuevo stun/desplazamiento sin mezclar relojes.
local function isCasterStopped(caster: Model?, startStun: number, startDisplaced: number): boolean
	if not caster then
		return false
	end
	if not caster.Parent or not caster:IsDescendantOf(workspace) then
		return true
	end
	local hum = caster:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return true
	end
	local stunned = caster:GetAttribute("StunnedUntil")
	if typeof(stunned) == "number" and stunned > startStun then
		return true
	end
	local displaced = caster:GetAttribute("DisplacedUntil")
	if typeof(displaced) == "number" and displaced > startDisplaced then
		return true
	end
	return false
end

local TEX = "rbxasset://textures/particles/"
local WAVE = TEX .. "explosion01_shockwave_main.dds"
local FLARE = TEX .. "explosion01_implosion_main.dds"
local SMOKE = TEX .. "smoke_main.dds"
local SPARK = TEX .. "sparkles_main.dds"
local UP = Vector3.yAxis

local INK = Color3.fromHex("091824")
local DEEP_WATER = Color3.fromHex("135A8A")
local AZURE = Color3.fromHex("34B6EC")
local DRAGON_SKY = Color3.fromHex("3CC2F2")
local MIST = profile.Primary
local ICE = profile.Accent

-- Texturas configuradas en `ZabuzaConfig.WaterDragonTextures`.
local W_STREAM = config.WaterDragonTextures.Stream
local W_SPLASH = config.WaterDragonTextures.Splash
local W_MIST = config.WaterDragonTextures.Mist
local W_RING = config.WaterDragonTextures.WaveRing

local lastDragonImpactPos: Vector3? = nil
local lastDragonImpactAt = 0

local function makeRibbon(scope: EffectScope, a: Attachment, b: Attachment, width: number, bright: boolean): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 18
	beam.Texture = FLARE
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Color = if bright then ColorSequence.new(ICE, MIST) else ColorSequence.new(INK)
	beam.Width0 = width
	beam.Width1 = width * 0.22
	beam.LightEmission = if bright then 0.6 else 0
	beam.Brightness = if bright then 3.2 else 0.65
	beam.Parent = a
	scope:Add(beam)
	return beam
end

local function makePointLight(scope: EffectScope, parent: Instance, range: number, brightness: number, color: Color3): PointLight
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color
	light.Shadows = false
	light.Parent = parent
	scope:Add(light)
	return light
end

local function spawnArcSlash(
	scope: EffectScope,
	parent: Instance,
	center: Vector3,
	forward: Vector3,
	radius: number,
	arcRad: number,
	duration: number,
	heightOffset: number
)
	local a = primitives.CreateAnchor(scope, parent, "ZabuzaArcA", center + UP * heightOffset)
	local b = primitives.CreateAnchor(scope, parent, "ZabuzaArcB", center + UP * heightOffset)
	local rim = makeRibbon(scope, a, b, 2.2, false)
	local core = makeRibbon(scope, a, b, 0.95, true)
	local right = forward:Cross(UP).Unit

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or not parent.Parent or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if rim.Parent then
				rim:Destroy()
			end
			if core.Parent then
				core:Destroy()
			end
			return
		end
		local lead = -arcRad * 0.5 + arcRad * alpha
		local trail = lead - arcRad * 0.42
		a.WorldPosition = center + (forward * math.cos(lead) + right * math.sin(lead)) * radius + UP * heightOffset
		b.WorldPosition = center + (forward * math.cos(trail) + right * math.sin(trail)) * radius + UP * heightOffset
		local fade = NumberSequence.new(alpha * 0.9)
		rim.Transparency = fade
		core.Transparency = fade
	end)
	if conn then
		scope:Add(conn)
	end
end

local function spawnGroundSlam(scope: EffectScope, parent: Instance, point: Vector3, preview: boolean)
	local at = primitives.CreateAnchor(scope, parent, "ZabuzaSlamAnchor", point)
	triggerMusicDuck(0.65)
	primitives.PlaySpatialSound(scope, at, config.Sounds.HeavySpinSlash.Slam, {
		Volume = 0.74, Pitch = 0.80, Variation = 0.04, MaxConcurrent = 2,
		MinDistance = 72, MaxDistance = 230, Group = bossSfxGroup,
	})
	primitives.PlaySpatialSound(scope, at, config.Sounds.HeavySpinSlash.SlamMetal, {
		Volume = 0.62, Pitch = 0.72, Variation = 0.04, MaxConcurrent = 2,
		MinDistance = 70, MaxDistance = 225, Group = bossSfxGroup,
	})
	primitives.PlaySpatialSound(scope, at, config.Sounds.HeavySpinSlash.SlamSub, {
		Volume = 0.72, Pitch = 0.70, Variation = 0.03, MaxConcurrent = 2,
		MinDistance = 75, MaxDistance = 240, Group = bossSfxGroup,
	})
	local light = makePointLight(scope, at, 16, 4.2, ICE)
	spr.target(light, 0.95, 4, { Range = 0, Brightness = 0 })

	primitives.EmitBurst(scope, at, {
		Name = "SlamFlash", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(7, 0), Life = 0.14, Count = 4, Speed = 0.2, Brightness = 4.8,
	})
	primitives.Shockwave(scope, at, WAVE, ColorSequence.new(MIST, ICE), config.SlamRadius, 0.34)
	primitives.EmitBurst(scope, at, {
		Name = "SlamSparks", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(1.0, 0), Life = 0.45, Count = 16, Speed = 22, Brightness = 2.5,
	})
	primitives.EmitBurst(scope, at, {
		Name = "MistCloud", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
		Size = NumberSequence.new(2.2, 6.2), Life = 0.72, Count = 8, Speed = 8, Brightness = 0.7,
	})

	if not preview then
		primitives.CameraImpulse(scope, point, 0.95, 16, 0.02, 0.26)
	end
end

local function spawnDiagonalSlash(scope: EffectScope, parent: Instance, center: Vector3, forward: Vector3, radius: number, duration: number)
	local a = primitives.CreateAnchor(scope, parent, "ZabuzaDiagA", center + UP * 3.5)
	local b = primitives.CreateAnchor(scope, parent, "ZabuzaDiagB", center + UP * 3.5)
	local rim = makeRibbon(scope, a, b, 2.5, false)
	local core = makeRibbon(scope, a, b, 1.05, true)
	local right = forward:Cross(UP).Unit
	local pStart = center + forward * (radius * 0.65) + right * (radius * 0.65) + UP * 6.8
	local pEnd = center + forward * (radius * 0.72) - right * (radius * 0.72) + UP * 1.4

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or not parent.Parent or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if rim.Parent then
				rim:Destroy()
			end
			if core.Parent then
				core:Destroy()
			end
			return
		end
		local tailAlpha = math.max(0, alpha - 0.55)
		a.WorldPosition = pStart:Lerp(pEnd, alpha)
		b.WorldPosition = pStart:Lerp(pEnd, tailAlpha)
		local fade = NumberSequence.new(alpha * 0.88)
		rim.Transparency = fade
		core.Transparency = fade
	end)
	if conn then
		scope:Add(conn)
	end
end

local function spawnSilentReappear(
	scope: EffectScope,
	parent: Instance,
	ground: Vector3,
	forward: Vector3,
	preview: boolean,
	caster: Model?,
	startStun: number,
	startDisplaced: number
)
	local reactWindow = math.max(0.08, config.SilentSlashTime - config.SilentReappearTime)
	if caster then
		primitives.HighlightPulse(scope, caster, ICE, reactWindow)
	end
	local at = primitives.CreateAnchor(scope, parent, "ZabuzaReappearMist", ground + UP * 0.25)
	primitives.PlaySpatialSound(scope, at, config.Sounds.SilentKill.Reappear, {
		Volume = 0.58, Pitch = 1.05, Variation = 0.04, MaxConcurrent = 2,
		MinDistance = 68, MaxDistance = 210, Group = bossSfxGroup,
	})
	primitives.EmitBurst(scope, at, {
		Name = "ReappearCloud", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
		Size = NumberSequence.new(2.8, 7.2), Life = 0.62, Count = 10, Speed = 7.5, Brightness = 0.75,
	})
	primitives.EmitBurst(scope, at, {
		Name = "AlertRing", Texture = WAVE, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(config.SilentSlashRadius * 1.65), Life = reactWindow,
		Count = 1, Speed = 0.02, Brightness = 2.8, Flat = true,
	})

	local flashLight = makePointLight(scope, at, 14, 3.6, ICE)
	spr.target(flashLight, 0.95, 5, { Range = 0, Brightness = 0 })

	local slashDelay = math.max(0.05, reactWindow - 0.04)
	scope:Delay(slashDelay, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then
			return
		end
		spawnDiagonalSlash(scope, parent, ground, forward, config.SilentSlashRadius * 0.9, 0.19)
		local hitAt = primitives.CreateAnchor(scope, parent, "ZabuzaSilentHit", ground + forward * 4.0 + UP * 3.1)
		primitives.PlaySpatialSound(scope, hitAt, config.Sounds.SilentKill.Slash, {
			Volume = 0.58, Pitch = 1.10, Variation = 0.06, MaxConcurrent = 2,
			MinDistance = 65, MaxDistance = 210, Group = bossSfxGroup,
		})
		primitives.EmitBurst(scope, hitAt, {
			Name = "SilentFlash", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
			Size = NumberSequence.new(6.2, 0), Life = 0.13, Count = 4, Speed = 0.2, Brightness = 5.0,
		})
		primitives.EmitBurst(scope, hitAt, {
			Name = "SilentSparks", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
			Size = NumberSequence.new(0.95, 0), Life = 0.36, Count = 14, Speed = 26, Brightness = 2.8,
		})
		if not preview then
			primitives.CameraImpulse(scope, hitAt.WorldPosition, 0.85, 18, 0.015, 0.22)
		end
	end)
end

local function spawnWaterPrisonSphere(scope: EffectScope, parent: Instance, center: Vector3, duration: number, preview: boolean)
	local radius = config.WaterPrisonSphereRadius
	local sphere = Instance.new("Part")
	sphere.Name = "ZabuzaWaterPrisonSphere"
	sphere.Shape = Enum.PartType.Ball
	sphere.Material = Enum.Material.Glass
	sphere.Color = Color3.fromHex("3BA7D6")
	sphere.Transparency = 0.42
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.CanQuery = false
	sphere.CanTouch = false
	sphere.CastShadow = false
	sphere.Size = Vector3.one * 0.8
	sphere.Position = center
	sphere.Parent = parent
	scope:Add(sphere)
	spr.target(sphere, 0.72, 6.5, { Size = Vector3.one * (radius * 2) })

	local core = Instance.new("Part")
	core.Name = "ZabuzaWaterPrisonCore"
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.ForceField
	core.Color = ICE
	core.Transparency = 0.65
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Size = Vector3.one * 0.8
	core.Position = center
	core.Parent = parent
	scope:Add(core)
	spr.target(core, 0.76, 6.0, { Size = Vector3.one * (radius * 2.08) })

	local at = primitives.CreateAnchor(scope, parent, "ZabuzaPrisonFX", center)
	primitives.PlaySpatialSound(scope, at, config.Sounds.WaterPrison.Grab, {
		Volume = 0.56, Pitch = 1.12, Variation = 0.05, MaxConcurrent = 2,
		MinDistance = 65, MaxDistance = 210, Group = bossSfxGroup,
	})
	local prisonLoop: Sound? = primitives.PlaySpatialSound(scope, at, config.Sounds.WaterPrison.Loop, {
		Volume = 0.34, Pitch = 1.00, Variation = 0.02, MaxConcurrent = 2, Looped = true,
		MinDistance = 24, MaxDistance = 160, Group = bossSfxGroup,
	})
	local light = makePointLight(scope, at, 18, 3.2, MIST)
	primitives.Shockwave(scope, at, WAVE, ColorSequence.new(ICE, MIST), radius * 1.2, 0.36)

	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "PrisonBubbles"
	swirl.Texture = SPARK
	swirl.Color = ColorSequence.new(ICE, MIST)
	swirl.Size = NumberSequence.new(0.45, 0.1)
	swirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirl.Lifetime = NumberRange.new(0.6, 1.0)
	swirl.Speed = NumberRange.new(1.5, 4.0)
	swirl.Rate = 16
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.LightEmission = 0.5
	swirl.Brightness = 2.0
	swirl.Parent = at
	scope:Add(swirl)

	-- Aviso legible en cooperativo para liberar al aliado aturdiendo a Zabuza.
	local alertGui = Instance.new("BillboardGui")
	alertGui.Name = "WaterPrisonAlert"
	alertGui.Adornee = sphere
	alertGui.Size = UDim2.fromOffset(250, 38)
	alertGui.StudsOffset = Vector3.new(0, radius + 1.9, 0)
	alertGui.AlwaysOnTop = true
	alertGui.MaxDistance = 95
	alertGui.Parent = sphere
	scope:Add(alertGui)

	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = INK
	badge.BackgroundTransparency = 0.2
	badge.BorderSizePixel = 0
	badge.Parent = alertGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Color = ICE
	stroke.Thickness = 1.6
	stroke.Transparency = 0.2
	stroke.Parent = badge

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = "¡PRISIÓN DE AGUA! — Aturde a Zabuza"
	label.TextColor3 = Color3.fromRGB(220, 248, 255)
	label.TextScaled = true
	label.Parent = badge

	local textPad = Instance.new("UIPadding")
	textPad.PaddingLeft = UDim.new(0, 8)
	textPad.PaddingRight = UDim.new(0, 8)
	textPad.PaddingTop = UDim.new(0, 4)
	textPad.PaddingBottom = UDim.new(0, 4)
	textPad.Parent = label

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if scope.Destroyed or not sphere.Parent or not parent.Parent or elapsed >= duration then
			if conn then
				conn:Disconnect()
			end
			swirl.Enabled = false
			if alertGui.Parent then
				alertGui:Destroy()
			end
			if sphere.Parent then
				spr.target(sphere, 0.9, 10, { Size = Vector3.one * 0.2, Transparency = 1 })
			end
			if core.Parent then
				spr.target(core, 0.9, 10, { Size = Vector3.one * 0.2, Transparency = 1 })
			end
			if prisonLoop then
				local loopSound = prisonLoop
				prisonLoop = nil
				spr.target(loopSound, 0.95, 8, { Volume = 0 })
				scope:Delay(0.25, function()
					if loopSound.Parent then
						loopSound:Stop()
					end
				end)
			end
			spr.target(light, 0.95, 8, { Range = 0, Brightness = 0 })
			return
		end
		local spin = elapsed * 2.4
		core.CFrame = CFrame.new(center) * CFrame.Angles(spin * 0.35, spin, 0)
	end)
	if conn then
		scope:Add(conn)
	end

	if not preview then
		primitives.CameraImpulse(scope, center, 0.55, 11, 0.02, 0.2)
	end
end

local function spawnWaterPrisonRelease(scope: EffectScope, parent: Instance, center: Vector3, preview: boolean, interrupted: boolean?)
	local at = primitives.CreateAnchor(scope, parent, "ZabuzaPrisonBurst", center)
	primitives.PlaySpatialSound(scope, at, config.Sounds.WaterPrison.Release, {
		Volume = 0.56, Pitch = 1.05, Variation = 0.05, MaxConcurrent = 2,
		MinDistance = 65, MaxDistance = 210, Group = bossSfxGroup,
	})
	if interrupted then
		primitives.PlaySpatialSound(scope, at, config.Sounds.WaterPrison.Break, {
			Volume = 0.54, Pitch = 1.06, Variation = 0.04, MaxConcurrent = 2,
			MinDistance = 36, MaxDistance = 190, Group = bossSfxGroup,
		})
		primitives.EmitBurst(scope, at, {
			Name = "BurstBreakShards", Texture = SPARK, Color = ColorSequence.new(Color3.new(1, 1, 1), ICE),
			Size = NumberSequence.new(1.15, 0), Life = 0.42, Count = 16, Speed = 28, Brightness = 4.2,
		})
	end
	local light = makePointLight(scope, at, 15, 3.0, ICE)
	spr.target(light, 0.95, 6, { Range = 0, Brightness = 0 })

	primitives.Shockwave(scope, at, WAVE, ColorSequence.new(ICE, MIST), config.WaterPrisonSphereRadius * 1.5, 0.34)
	primitives.EmitBurst(scope, at, {
		Name = "BurstDrops", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(0.85, 0), Life = 0.45, Count = 18, Speed = 22, Brightness = 2.4,
	})
	primitives.EmitBurst(scope, at, {
		Name = "BurstMist", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
		Size = NumberSequence.new(2.4, 7.0), Life = 0.65, Count = 10, Speed = 10, Brightness = 0.72,
	})

	if not preview then
		primitives.CameraImpulse(scope, center, 0.45, 13, 0.015, 0.16)
	end
end

-- === Dragón de Agua 3D articulado (Suiryūdan no Jutsu) ===

type DragonSegmentSpec = {
	Name: string,
	SpineDist: number,
	XOffset: number,
	YOffset: number,
	Size: Vector3,
	MeshId: string,
	TextureId: string,
}

type DragonSegmentInst = {
	part: MeshPart,
	spec: DragonSegmentSpec,
}

local function normalizeDragonMeshPart(mp: MeshPart)
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.CastShadow = false
	mp.Color = DRAGON_SKY
	mp.Material = Enum.Material.SmoothPlastic
	mp.Reflectance = 0.16
	mp.Transparency = 1
end

-- Caché local de mallas válidas del dragón para evitar escalado corrupto si el asset no trae InitialSize.
local cachedDragonMeshes: { [string]: MeshPart } = {}

local function cloneWaterDragonModel(scope: EffectScope, parent: Instance, scale: number): ({ DragonSegmentInst }, Highlight)
	local segs: { DragonSegmentInst } = {}
	local gallery = ReplicatedStorage:FindFirstChild("GalleryModels")
	local template = if gallery then gallery:FindFirstChild("ZabuzaWaterDragon") else nil

	local bodyModel = Instance.new("Model")
	bodyModel.Name = "WaterDragonBody"
	bodyModel.Parent = parent
	scope:Add(bodyModel)

	local glow = Instance.new("Highlight")
	glow.Name = "DragonCelesteGlow"
	glow.Adornee = bodyModel
	glow.FillColor = Color3.fromHex("4CC8F5")
	glow.FillTransparency = 0.84
	glow.OutlineColor = Color3.fromHex("B8F3FF")
	glow.OutlineTransparency = 0.42
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = bodyModel
	scope:Add(glow)

	for _, spec in config.WaterDragonSegments :: { DragonSegmentSpec } do
		local mp: MeshPart? = nil
		if template then
			local found = template:FindFirstChild(spec.Name, true)
			if found and found:IsA("MeshPart") and found.MeshSize.Magnitude > 1e-3 then
				mp = found:Clone()
			end
		end
		if not mp then
			local cached = cachedDragonMeshes[spec.Name]
			if cached then
				mp = cached:Clone()
			else
				local ok, created = pcall(function()
					local mesh = AssetService:CreateMeshPartAsync(Content.fromUri(spec.MeshId), {
						RenderFidelity = Enum.RenderFidelity.Precise,
					})
					mesh.Size = spec.Size
					mesh.Name = spec.Name
					return mesh
				end)
				if ok and created then
					cachedDragonMeshes[spec.Name] = created
					mp = created:Clone()
				end
			end
		end
		if mp then
			normalizeDragonMeshPart(mp)
			-- Escala estrictamente uniforme (1:1:1) para conservar intactas las uniones esculpidas.
			mp.Size = spec.Size * scale
			mp.Parent = bodyModel
			table.insert(segs, { part = mp, spec = spec })
		end
	end
	return segs, glow
end

local function makeWaterStreamBeam(
	scope: EffectScope,
	a: Attachment,
	b: Attachment,
	width0: number,
	width1: number,
	color: ColorSequence,
	brightness: number,
	speed: number,
	curve: number,
	alpha: number,
	zOff: number
): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 14
	beam.Texture = W_STREAM
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 1.6
	beam.TextureSpeed = speed
	beam.Color = color
	beam.Width0 = width0
	beam.Width1 = width1
	beam.LightEmission = 0.45
	beam.LightInfluence = 0.1
	beam.Brightness = brightness
	beam.CurveSize0 = curve
	beam.CurveSize1 = -curve
	beam.ZOffset = zOff
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.min(1, alpha + 0.15)),
		NumberSequenceKeypoint.new(0.5, alpha),
		NumberSequenceKeypoint.new(1, math.min(1, alpha + 0.3)),
	})
	beam.Parent = a
	scope:Add(beam)
	return beam
end

local function makeWaterTrail(scope: EffectScope, parent: BasePart, offsetA: Vector3, offsetB: Vector3, lifetime: number, brightness: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = offsetA
	a0.Parent = parent
	local a1 = Instance.new("Attachment")
	a1.Position = offsetB
	a1.Parent = parent
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = W_STREAM
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.Lifetime = lifetime
	tr.MinLength = 0.25
	tr.FaceCamera = true
	tr.Color = ColorSequence.new(ICE, AZURE)
	tr.LightEmission = 0.5
	tr.Brightness = brightness
	tr.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	tr.Parent = parent
	scope:Add(a0)
	scope:Add(a1)
	scope:Add(tr)
	return tr
end

local function spawnWaterDragonImpact(scope: EffectScope, parent: Instance, point: Vector3, preview: boolean)
	-- Evitar doble explosión si el aviso final se repite en la misma zona.
	local now = os.clock()
	if lastDragonImpactPos and (now - lastDragonImpactAt) < 0.55 and (point - lastDragonImpactPos).Magnitude < 14 then
		return
	end
	lastDragonImpactPos = point
	lastDragonImpactAt = now

	local at = primitives.CreateAnchor(scope, parent, "ZabuzaDragonImpact", point + UP * 0.45)
	local light = makePointLight(scope, at, 28, 4.6, ICE)
	spr.target(light, 0.9, 4.2, { Range = 0, Brightness = 0 })

	-- Flash de salpicadura y doble anillo de ola en el piso.
	primitives.EmitBurst(scope, at, {
		Name = "DragonFlashSplash", Texture = W_SPLASH, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(4.2, 18.5), Life = 0.30, Count = 5, Speed = 5.0, Brightness = 3.8, ZOffset = 1,
	})
	primitives.Shockwave(scope, at, W_RING, ColorSequence.new(DEEP_WATER, AZURE), config.WaterDragonEndBlastRadius * 1.35, 0.48)
	scope:Delay(0.05, function()
		primitives.Shockwave(scope, at, W_RING, ColorSequence.new(ICE, MIST), config.WaterDragonEndBlastRadius * 1.15, 0.42)
	end)

	-- Respaldo oscuro + columna de rocío marino + erupción de gotas con gravedad.
	primitives.EmitBurst(scope, at, {
		Name = "DragonInkMist", Texture = W_MIST, Color = ColorSequence.new(INK, DEEP_WATER),
		Size = NumberSequence.new(4.0, 10.5), Life = 0.78, Count = 8, Speed = 12, Brightness = 0.45, ZOffset = -2,
	})
	primitives.EmitBurst(scope, at, {
		Name = "DragonMistColumn", Texture = W_MIST, Color = ColorSequence.new(MIST, DEEP_WATER),
		Size = NumberSequence.new(3.4, 9.6), Life = 0.88, Count = 12, Speed = 15, Brightness = 0.85,
	})
	primitives.EmitBurst(scope, at, {
		Name = "DragonSprayUp", Texture = W_SPLASH, Color = ColorSequence.new(ICE, AZURE),
		Size = NumberSequence.new(2.4, 6.8), Life = 0.65, Count = 14, Speed = 28, Brightness = 2.5,
		Acceleration = Vector3.new(0, -38, 0), ZOffset = 1,
	})

	triggerMusicDuck(0.60)
	primitives.PlaySpatialSound(scope, at, config.WaterDragonSounds.Impact, {
		Volume = 0.58, Variation = 0.08, MaxConcurrent = 2,
		MinDistance = 70, MaxDistance = 220, Group = bossSfxGroup,
	})
	if not preview then
		primitives.CameraImpulse(scope, point, 1.05, 18, 0.02, 0.34)
	end
end

local function smoothstep01(t: number): number
	local c = math.clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end

local function spawnWaterDragonProjectile(
	scope: EffectScope,
	parent: Instance,
	ground: Vector3,
	forward: Vector3,
	maxDist: number,
	speed: number,
	preview: boolean,
	payload: DragonPayload?,
	onCompleted: (() -> ())?
)
	local right = forward:Cross(UP).Unit
	local scale = config.WaterDragonScale or 2.25
	local duration = maxDist / speed

	local segments, dragonGlow = cloneWaterDragonModel(scope, parent, scale)
	local headSeg = segments[1]
	local midSeg = segments[4] or segments[math.min(#segments, 2)]
	local tailSeg = segments[#segments]

	local activeEmitters: { ParticleEmitter } = {}
	local activeTrails: { Trail } = {}
	local activeBeams: { Beam } = {}
	local headLight: PointLight? = nil
	local surgeSound: Sound? = nil

	if headSeg then
		local hp = headSeg.part
		local mouthAt = Instance.new("Attachment")
		mouthAt.Position = Vector3.new(0, -0.5 * scale, -2.8 * scale)
		mouthAt.Parent = hp
		scope:Add(mouthAt)

		headLight = makePointLight(scope, mouthAt, 16, 0.75, Color3.fromHex("5ED6FF"))

		local mouthFoam = Instance.new("ParticleEmitter")
		mouthFoam.Name = "DragonMouthSplash"
		mouthFoam.Texture = W_SPLASH
		mouthFoam.Color = ColorSequence.new(ICE, MIST)
		mouthFoam.Size = NumberSequence.new(0.7 * scale, 2.0 * scale)
		mouthFoam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		mouthFoam.Lifetime = NumberRange.new(0.24, 0.42)
		mouthFoam.Speed = NumberRange.new(4.5, 11.5)
		mouthFoam.Rate = 12
		mouthFoam.SpreadAngle = Vector2.new(42, 42)
		mouthFoam.LightEmission = 0.2
		mouthFoam.Brightness = 1.15
		mouthFoam.Parent = mouthAt
		scope:Add(mouthFoam)
		table.insert(activeEmitters, mouthFoam)

		table.insert(activeTrails, makeWaterTrail(scope, hp, Vector3.new(-1.35 * scale, -0.1 * scale, -2.2 * scale), Vector3.new(-1.35 * scale, -0.5 * scale, -2.2 * scale), 0.42, 2.2))
		table.insert(activeTrails, makeWaterTrail(scope, hp, Vector3.new(1.35 * scale, -0.1 * scale, -2.2 * scale), Vector3.new(1.35 * scale, -0.5 * scale, -2.2 * scale), 0.42, 2.2))
		surgeSound = primitives.PlaySpatialSound(scope, mouthAt, config.WaterDragonSounds.Surge, {
			Volume = 0.46, Variation = 0.08, MaxConcurrent = 2,
			MinDistance = 65, MaxDistance = 220, Group = bossSfxGroup,
		})
	end

	for _, seg in segments do
		local name = seg.spec.Name
		if name == "body_front" or name == "body_back" then
			local at = Instance.new("Attachment")
			at.Position = Vector3.new(0, seg.spec.Size.Y * scale * 0.32, 0)
			at.Parent = seg.part
			scope:Add(at)

			local spray = Instance.new("ParticleEmitter")
			spray.Name = "DragonFinSplash"
			spray.Texture = W_SPLASH
			spray.Color = ColorSequence.new(ICE, DRAGON_SKY)
			spray.Size = NumberSequence.new(1.2 * scale, 2.8 * scale)
			spray.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.28),
				NumberSequenceKeypoint.new(1, 1),
			})
			spray.Lifetime = NumberRange.new(0.28, 0.44)
			spray.Speed = NumberRange.new(4, 11)
			spray.Rate = 14
			spray.SpreadAngle = Vector2.new(58, 58)
			spray.Acceleration = Vector3.new(0, -24, 0)
			spray.LightEmission = 0.4
			spray.Brightness = 2.0
			spray.Parent = at
			scope:Add(spray)
			table.insert(activeEmitters, spray)
		elseif name == "body_mid" or name == "tail" then
			local at = Instance.new("Attachment")
			at.Parent = seg.part
			scope:Add(at)

			local mist = Instance.new("ParticleEmitter")
			mist.Name = "DragonBodyMist"
			mist.Texture = W_MIST
			mist.Color = ColorSequence.new(MIST, DEEP_WATER)
			mist.Size = NumberSequence.new(2.0 * scale, 4.8 * scale)
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.48),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new(0.30, 0.52)
			mist.Speed = NumberRange.new(2.0, 5.5)
			mist.Rate = 11
			mist.SpreadAngle = Vector2.new(60, 60)
			mist.LightInfluence = 0.4
			mist.Brightness = 0.85
			mist.Parent = at
			scope:Add(mist)
			table.insert(activeEmitters, mist)
		end
	end

	if tailSeg then
		table.insert(activeTrails, makeWaterTrail(scope, tailSeg.part, Vector3.new(0, 1.3 * scale, 2.2 * scale), Vector3.new(0, -1.3 * scale, 2.2 * scale), 0.50, 2.0))
	end

	if headSeg and midSeg and tailSeg then
		local aHead = Instance.new("Attachment")
		aHead.Position = Vector3.new(0, 0.2 * scale, 1.2 * scale)
		aHead.Parent = headSeg.part
		local aMid = Instance.new("Attachment")
		aMid.Parent = midSeg.part
		local aTail = Instance.new("Attachment")
		aTail.Position = Vector3.new(0, 0, -0.5 * scale)
		aTail.Parent = tailSeg.part
		scope:Add(aHead)
		scope:Add(aMid)
		scope:Add(aTail)
		table.insert(activeBeams, makeWaterStreamBeam(scope, aHead, aMid, 5.6, 6.2, ColorSequence.new(ICE, DRAGON_SKY), 2.1, 3.8, 1.2, 0.62, -1))
		table.insert(activeBeams, makeWaterStreamBeam(scope, aMid, aTail, 5.8, 3.2, ColorSequence.new(ICE, DRAGON_SKY), 1.9, 4.2, -1.0, 0.62, -1))
	end

	-- Curva de nado baja: emerge del suelo (2.4 studs), alcanza cresta (5.2–6.6) y desciende hacia el impacto (~2.8).
	local function evalMasterPath(s: number, elapsed: number): Vector3
		local clamped = math.max(0, s)
		local u = math.clamp(clamped / math.max(maxDist, 1), 0, 1)
		local taper = math.clamp(clamped / 5.0, 0, 1) * math.clamp((maxDist + 2 - clamped) / 6.0, 0.25, 1)
		local emerge = smoothstep01(clamped / 11.0)
		local dive = smoothstep01((u - 0.78) / 0.22)
		local baseHeight = 2.4 + emerge * 3.8 - dive * 3.4
		local height = baseHeight + math.sin(clamped * 0.14 - elapsed * 8.5) * 0.85 * taper
		local sway = math.sin(clamped * 0.12 - elapsed * 9.5) * 2.0 * taper
		return ground + forward * clamped + right * sway + UP * height
	end

	-- Vectores exactos entre segmentos esculpidos para articular por Forward Kinematics sin abrir grietas.
	local jointSteps: { Vector3 } = {}
	for i = 2, #segments do
		local prevSpec = segments[i - 1].spec
		local curSpec = segments[i].spec
		jointSteps[i] = Vector3.new(
			(curSpec.XOffset - prevSpec.XOffset) * scale,
			(curSpec.YOffset - prevSpec.YOffset) * scale,
			(curSpec.SpineDist - prevSpec.SpineDist) * scale
		)
	end
	local yawAmps = { 0, 0.15, 0.22, 0.28, 0.28, 0.34 }
	local pitchAmps = { 0, 0.06, 0.08, 0.09, 0.10, 0.11 }
	local rollAmps = { 0, 0.05, 0.08, 0.10, 0.12, 0.15 }

	local start = os.clock()
	local nextWakeDist = 5.0
	local finished = false
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		if finished or scope.Destroyed or not parent.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local elapsed = if payload then math.max(0, workspace:GetServerTimeNow() - payload.LaunchTime) else (os.clock() - start)
		if elapsed >= duration then
			finished = true
			if onCompleted then
				onCompleted()
			end
			if conn then
				conn:Disconnect()
			end
			for _, e in activeEmitters do
				e.Enabled = false
			end
			for _, tr in activeTrails do
				tr.Enabled = false
			end
			if surgeSound then
				spr.target(surgeSound, 0.95, 6, { Volume = 0 })
			end
			if headLight then
				spr.target(headLight, 0.95, 7, { Range = 0, Brightness = 0 })
			end
			for _, seg in segments do
				spr.target(seg.part, 0.95, 9, { Transparency = 1 })
			end
			spr.target(dragonGlow, 0.95, 9, { FillTransparency = 1, OutlineTransparency = 1 })
			local fadeSeq = NumberSequence.new(1)
			scope:Delay(0.14, function()
				for _, bm in activeBeams do
					if bm.Parent then
						bm.Transparency = fadeSeq
					end
				end
			end)
			-- En combate real (payload ~= nil), el servidor dispara WaterDragonImpact en EndPosition.
			if not payload and preview then
				spawnWaterDragonImpact(scope, parent, ground + forward * maxDist, true)
			end
			return
		end

		local headDist = math.min(maxDist, elapsed * speed)

		if #segments > 0 then
			local weaveScale = math.clamp(headDist / 6.0, 0, 1)
			local masterPos = evalMasterPath(headDist, elapsed)
			local masterAhead = evalMasterPath(headDist + 4.0, elapsed)
			local masterDir = masterAhead - masterPos
			local masterCF = if masterDir.Magnitude > 1e-3
				then CFrame.lookAt(masterPos, masterAhead)
				else CFrame.lookAlong(masterPos, forward)
			local masterRoll = math.cos(headDist * 0.12 - elapsed * 9.5) * 0.18 * weaveScale
			local headBaseCF = masterCF * CFrame.Angles(0, 0, masterRoll) * CFrame.new(
				segments[1].spec.XOffset * scale,
				segments[1].spec.YOffset * scale,
				0
			)

			local prevCF = headBaseCF
			for i, seg in segments do
				local curCF: CFrame
				if i == 1 then
					curCF = headBaseCF
				else
					local phase = elapsed * 11.5 - (i - 1) * 1.15
					local jointYaw = math.sin(phase) * (yawAmps[i] or 0.28) * weaveScale
					local jointPitch = math.cos(phase * 0.85 + 0.4) * (pitchAmps[i] or 0.10) * weaveScale
					local jointRoll = math.sin(phase - 0.5) * (rollAmps[i] or 0.12) * weaveScale
					local halfStep = jointSteps[i] * 0.5
					curCF = prevCF
						* CFrame.new(halfStep)
						* CFrame.Angles(jointPitch, jointYaw, jointRoll)
						* CFrame.new(halfStep)
				end
				seg.part.CFrame = curCF
				local proj = (curCF.Position - ground):Dot(forward)
				if proj < -4.0 then
					seg.part.Transparency = 1
				else
					local emergeAlpha = math.clamp((proj + 4.0) / 6.5, 0, 1)
					seg.part.Transparency = 1 - emergeAlpha * 0.94
				end
				prevCF = curCF
			end
		end

		-- Estela compacta en el suelo cada 5 studs (dentro del presupuesto de partículas).
		if headDist >= nextWakeDist then
			nextWakeDist += 5.0
			local wakeAt = primitives.CreateAnchor(scope, parent, "DragonWake", ground + forward * headDist + UP * 0.22)
			primitives.Shockwave(scope, wakeAt, W_RING, ColorSequence.new(AZURE, MIST), 5.5, 0.42)
			primitives.EmitBurst(scope, wakeAt, {
				Name = "WakeMist", Texture = W_MIST, Color = ColorSequence.new(MIST, INK),
				Size = NumberSequence.new(2.6, 6.4), Life = 0.52, Count = 4, Speed = 9.0, Brightness = 0.72,
			})
			primitives.EmitBurst(scope, wakeAt, {
				Name = "WakeDrops", Texture = W_SPLASH, Color = ColorSequence.new(ICE, AZURE),
				Size = NumberSequence.new(1.4, 3.0), Life = 0.44, Count = 5, Speed = 18, Brightness = 2.2,
				Acceleration = Vector3.new(0, -30, 0), ZOffset = 1,
			})
		end
	end)
	if conn then
		scope:Add(conn)
	end
end

function ZabuzaVFX.Play(
	parent: Instance,
	pose: CFrame,
	target: Vector3,
	landed: boolean,
	preview: boolean,
	variant: (boolean | string)?,
	caster: Model?,
	payload: DragonPayload?
)
	local scope = primitives.CreateEffectScope(parent, { MaxParticles = 240, MaxSounds = 10 })
	local startStun = if caster and typeof(caster:GetAttribute("StunnedUntil")) == "number"
		then caster:GetAttribute("StunnedUntil") :: number else 0
	local startDisplaced = if caster and typeof(caster:GetAttribute("DisplacedUntil")) == "number"
		then caster:GetAttribute("DisplacedUntil") :: number else 0

	local rawForward = Vector3.new(target.X - pose.Position.X, 0, target.Z - pose.Position.Z)
	local forward = if rawForward.Magnitude > 0.1
		then rawForward.Unit
		else Vector3.new(pose.LookVector.X, 0, pose.LookVector.Z).Unit
	local groundY = pose.Position.Y - 2.9
	if caster then
		local bounds, size = caster:GetBoundingBox()
		groundY = bounds.Position.Y - size.Y * 0.5
	end
	local ground = Vector3.new(pose.Position.X, groundY, pose.Position.Z)

	if variant == "KirigakureMist" then
		local centerAt = primitives.CreateAnchor(scope, parent, "ZabuzaKirigakureCore", ground + UP * 0.35)
		triggerMusicDuck(1.80)
		primitives.PlaySpatialSound(scope, centerAt, config.Sounds.Kirigakure.Trigger, {
			Volume = 0.62, Pitch = 0.85, Variation = 0.03, MaxConcurrent = 1,
			MinDistance = 75, MaxDistance = 240, Group = bossSfxGroup,
		})
		primitives.PlaySpatialSound(scope, centerAt, config.Sounds.Kirigakure.SubDrop, {
			Volume = 0.64, Pitch = 0.82, Variation = 0.03, MaxConcurrent = 1,
			MinDistance = 75, MaxDistance = 240, Group = bossSfxGroup,
		})
		local light = makePointLight(scope, centerAt, 36, 4.0, ICE)
		spr.target(light, 0.92, 2.2, { Range = 0, Brightness = 0 })

		primitives.Shockwave(scope, centerAt, WAVE, ColorSequence.new(ICE, MIST), 18.0, 0.65)
		primitives.EmitBurst(scope, centerAt, {
			Name = "KiriBurst", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
			Size = NumberSequence.new(4.5, 12.5), Life = 1.35, Count = 16, Speed = 22, Brightness = 0.72,
		})
		primitives.EmitBurst(scope, centerAt, {
			Name = "KiriSparks", Texture = SPARK, Color = ColorSequence.new(ICE, AZURE),
			Size = NumberSequence.new(1.1, 0), Life = 0.55, Count = 18, Speed = 28, Brightness = 2.8,
		})

		local bankEmitters: { ParticleEmitter } = {}
		local bankCount = 6
		for i = 1, bankCount do
			local angle = (i / bankCount) * math.pi * 2
			local pos = ground + Vector3.new(math.cos(angle) * 14.5, 0.7, math.sin(angle) * 14.5)
			local bankAt = primitives.CreateAnchor(scope, parent, "KiriMistBank" .. i, pos)
			local mist = Instance.new("ParticleEmitter")
			mist.Name = "MistBank"
			mist.Texture = SMOKE
			mist.Color = ColorSequence.new(MIST, INK)
			mist.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 5.5),
				NumberSequenceKeypoint.new(0.5, 11.5),
				NumberSequenceKeypoint.new(1, 14.0),
			})
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.52),
				NumberSequenceKeypoint.new(0.75, 0.62),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new(1.4, 2.0)
			mist.Speed = NumberRange.new(1.8, 4.8)
			mist.Rate = 12
			mist.SpreadAngle = Vector2.new(180, 35)
			mist.Rotation = NumberRange.new(-180, 180)
			mist.RotSpeed = NumberRange.new(-28, 28)
			mist.LightInfluence = 0.55
			mist.Brightness = 0.75
			mist.Parent = bankAt
			scope:Add(mist)
			table.insert(bankEmitters, mist)
		end

		scope:Delay(5.5, function()
			for _, e in bankEmitters do
				if e.Parent then
					e.Enabled = false
				end
			end
		end)

		if not preview then
			primitives.CameraImpulse(scope, ground, 0.65, 14, 0.04, 0.45)
		end
		return
	end

	if variant == "ZabuzaDeath" then
		local at = primitives.CreateAnchor(scope, parent, "ZabuzaDeathMist", ground + UP * 1.4)
		primitives.PlaySpatialSound(scope, at, config.Sounds.Death.Mist, {
			Volume = 0.56, Pitch = 0.90, Variation = 0.04, MaxConcurrent = 1,
			MinDistance = 70, MaxDistance = 220, Group = bossSfxGroup,
		})
		scope:Delay(0.28, function()
			if not at.Parent then
				return
			end
			primitives.PlaySpatialSound(scope, at, config.Sounds.Death.SwordDrop, {
				Volume = 0.56, Pitch = 0.88, Variation = 0.04, MaxConcurrent = 1,
				MinDistance = 40, MaxDistance = 195, Group = bossSfxGroup,
			})
		end)
		local light = makePointLight(scope, at, 26, 4.2, ICE)
		spr.target(light, 0.9, 3.2, { Range = 0, Brightness = 0 })

		primitives.Shockwave(scope, at, WAVE, ColorSequence.new(ICE, MIST), 13.0, 0.52)
		primitives.EmitBurst(scope, at, {
			Name = "DeathCloud", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
			Size = NumberSequence.new(3.8, 12.5), Life = 1.25, Count = 18, Speed = 16, Brightness = 0.72,
		})
		primitives.EmitBurst(scope, at, {
			Name = "DeathDrops", Texture = SPARK, Color = ColorSequence.new(ICE, AZURE),
			Size = NumberSequence.new(1.1, 0), Life = 0.65, Count = 22, Speed = 28, Brightness = 3.0,
		})

		if not preview then
			primitives.CameraImpulse(scope, ground, 0.85, 14, 0.03, 0.32)
		end
		return
	end

	if variant == "WaterDragonImpact" then
		local impactPoint = if payload then Vector3.new(payload.EndPosition.X, payload.FloorY, payload.EndPosition.Z) else target
		spawnWaterDragonImpact(scope, parent, impactPoint, preview)
		return
	end

	if variant == "WaterDragon" then
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "WaterDragon")
			caster:SetAttribute("ZabuzaSilent", false)
			caster:SetAttribute("ZabuzaPrisonReleaseAt", nil)
			caster:SetAttribute("ZabuzaCast", os.clock())
		end

		local dragonOrigin = if payload then Vector3.new(payload.Origin.X, payload.FloorY, payload.Origin.Z) else ground
		local dragonEnd = if payload
			then Vector3.new(payload.EndPosition.X, payload.FloorY, payload.EndPosition.Z)
			else (ground + forward * config.WaterDragonRange)
		local delta = (dragonEnd - dragonOrigin) * Vector3.new(1, 0, 1)
		if delta.Magnitude < 1e-4 then
			return
		end
		local dragonForward = if payload and payload.Direction.Magnitude > 1e-4
			then Vector3.new(payload.Direction.X, 0, payload.Direction.Z).Unit
			else delta.Unit
		local travelDist = delta.Magnitude
		local dragonSpeed = if payload then math.max(1e-3, payload.Speed) else config.WaterDragonSpeed
		local right = dragonForward:Cross(UP).Unit

		local now = if payload then workspace:GetServerTimeNow() else 0
		local launchDelay = if payload then (payload.LaunchTime - now) else config.WaterDragonLaunchTime
		local dragonCompleted = false
		local castWallStart = os.clock()

		scope:Add(function()
			if dragonCompleted or preview then
				return
			end
			local isEarlyCancel = if payload
				then workspace:GetServerTimeNow() < (payload.LaunchTime + travelDist / dragonSpeed - 0.12)
				else (os.clock() - castWallStart) < (launchDelay + travelDist / dragonSpeed - 0.12)
			if not isEarlyCancel then
				return
			end
			local cancelHolder = Instance.new("Folder")
			cancelHolder.Name = "ZabuzaDragonCancelSFX"
			cancelHolder.Parent = workspace
			Debris:AddItem(cancelHolder, 2.8)
			local cancelScope = primitives.CreateEffectScope(cancelHolder, { MaxSounds = 1 })
			local cancelAt = primitives.CreateAnchor(cancelScope, cancelHolder, "DragonCancelAt", dragonOrigin + UP * 2.5)
			primitives.PlaySpatialSound(cancelScope, cancelAt, config.WaterDragonSounds.Cancel, {
				Volume = 0.45, Pitch = 0.92, Variation = 0.05, MaxConcurrent = 2,
				MinDistance = 30, MaxDistance = 175, Group = bossSfxGroup,
			})
		end)

		local function scheduleBeat(offsetFromStart: number, fn: () -> ())
			if payload then
				local remaining = payload.StartTime + offsetFromStart - now
				if remaining >= -0.04 then
					scope:Delay(math.max(0, remaining), fn)
				end
			else
				scope:Delay(offsetFromStart, fn)
			end
		end

		-- Beat 1: carril de telegrafía sincronizado con EndPosition (borde de arena) + sellos de chakra.
		-- Evitar la textura fallback radial (`explosion01_implosion_main.dds`) en el Beam para no mostrar puntos aislados.
		if launchDelay > 0.02 then
			local laneTexture = if string.sub(W_STREAM, 1, 11) == "rbxasset://" then "" else W_STREAM
			primitives.GroundTelegraph(
				scope, parent, dragonOrigin, dragonEnd,
				config.WaterDragonHitRadius * 2, launchDelay,
				ColorSequence.new(AZURE, ICE), laneTexture
			)
		end

		local feetAt = primitives.CreateAnchor(scope, parent, "DragonSealFeet", dragonOrigin + UP * 0.22)
		if not payload or (payload.StartTime - now) >= -0.04 then
			primitives.Shockwave(scope, feetAt, W_RING, ColorSequence.new(DEEP_WATER, MIST), 4.8, 0.44)
			primitives.EmitBurst(scope, feetAt, {
				Name = "SealMist", Texture = W_MIST, Color = ColorSequence.new(MIST, INK),
				Size = NumberSequence.new(2.0, 5.8), Life = 0.72, Count = 8, Speed = 6.0, Brightness = 0.72,
			})
		end

		scheduleBeat(config.WaterDragonSeal1Time, function()
			local s1 = primitives.CreateAnchor(scope, parent, "DragonSeal1", dragonOrigin + dragonForward * 1.4 + UP * 3.9)
			primitives.PlaySpatialSound(scope, s1, config.WaterDragonSounds.Seal, {
				Volume = 0.42, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 2,
				MinDistance = 24, MaxDistance = 165, Group = bossSfxGroup,
			})
			primitives.EmitBurst(scope, s1, {
				Name = "Seal1Splash", Texture = W_SPLASH, Color = ColorSequence.new(ICE, MIST),
				Size = NumberSequence.new(1.8, 4.2), Life = 0.26, Count = 6, Speed = 8, Brightness = 2.8, ZOffset = 1,
			})
		end)
		scheduleBeat(config.WaterDragonSeal2Time, function()
			local s2 = primitives.CreateAnchor(scope, parent, "DragonSeal2", dragonOrigin + dragonForward * 1.4 + UP * 3.9)
			primitives.PlaySpatialSound(scope, s2, config.WaterDragonSounds.Seal, {
				Volume = 0.48, Pitch = 1.12, Variation = 0.04, MaxConcurrent = 2,
				MinDistance = 24, MaxDistance = 165, Group = bossSfxGroup,
			})
			primitives.EmitBurst(scope, s2, {
				Name = "Seal2Splash", Texture = W_SPLASH, Color = ColorSequence.new(ICE, AZURE),
				Size = NumberSequence.new(2.2, 5.0), Life = 0.28, Count = 7, Speed = 10, Brightness = 3.2, ZOffset = 1,
			})
			primitives.Shockwave(scope, feetAt, W_RING, ColorSequence.new(AZURE, ICE), 5.9, 0.46)
		end)

		-- Beat 2 (0.60 s): brazo derecho atrás -> vórtice espiral, highlight de anticipación y audio de carga.
		scheduleBeat(config.WaterDragonChargeTime, function()
			if caster then
				primitives.HighlightPulse(scope, caster, ICE, 0.30)
			end
			local chargeAt = primitives.CreateAnchor(scope, parent, "DragonChargeArm", dragonOrigin - dragonForward * 1.6 + right * 2.1 + UP * 4.0)
			primitives.PlaySpatialSound(scope, chargeAt, config.WaterDragonSounds.Charge, {
				Volume = 0.50, Variation = 0.08, MaxConcurrent = 2,
				MinDistance = 34, MaxDistance = 180, Group = bossSfxGroup,
			})
			primitives.EmitBurst(scope, chargeAt, {
				Name = "ChargeWave", Texture = W_RING, Color = ColorSequence.new(AZURE, ICE),
				Size = NumberSequence.new(7.2, 0.9), Life = 0.30, Count = 2, Speed = 0.04, Brightness = 3.0, ZOffset = 1,
			})
			primitives.EmitBurst(scope, chargeAt, {
				Name = "ChargeSplash", Texture = W_SPLASH, Color = ColorSequence.new(ICE, MIST),
				Size = NumberSequence.new(1.6, 3.6), Life = 0.32, Count = 8, Speed = 11, Brightness = 2.8, ZOffset = 1,
			})
			local colAt = primitives.CreateAnchor(scope, parent, "DragonChargeCol", dragonOrigin + UP * 0.3)
			primitives.EmitBurst(scope, colAt, {
				Name = "ChargeMist", Texture = W_MIST, Color = ColorSequence.new(MIST, INK),
				Size = NumberSequence.new(2.6, 7.2), Life = 0.50, Count = 8, Speed = 13, Brightness = 0.78,
			})
		end)

		-- Beat 3 (0.90 s): disparo frontal + Dragón de Agua 3D sincronizado con payload.
		local function launchDragon()
			local launchAt = primitives.CreateAnchor(scope, parent, "DragonLaunchFX", dragonOrigin + dragonForward * 3.0 + UP * 3.6)
			-- Contenedor independiente para que `closeFlight` al impactar no corte el rugido a mitad.
			local roarHolder = Instance.new("Folder")
			roarHolder.Name = "ZabuzaDragonRoarSFX"
			roarHolder.Parent = workspace
			Debris:AddItem(roarHolder, 4.0)
			local roarScope = primitives.CreateEffectScope(roarHolder, { MaxSounds = 1 })
			local roarAt = primitives.CreateAnchor(roarScope, roarHolder, "DragonRoarAt", dragonOrigin + dragonForward * 3.0 + UP * 3.6)
			triggerMusicDuck(1.40)
			primitives.PlaySpatialSound(roarScope, roarAt, config.WaterDragonSounds.Roar, {
				Volume = 0.68, Pitch = 0.95, Variation = 0.05, MaxConcurrent = 2,
				MinDistance = 75, MaxDistance = 240, Group = bossSfxGroup,
			})
			primitives.EmitBurst(scope, launchAt, {
				Name = "LaunchSplash", Texture = W_SPLASH, Color = ColorSequence.new(ICE, MIST),
				Size = NumberSequence.new(3.2, 9.2), Life = 0.28, Count = 6, Speed = 12, Brightness = 3.6, ZOffset = 1,
			})
			primitives.Shockwave(scope, launchAt, W_RING, ColorSequence.new(ICE, AZURE), 5.5, 0.32)
			primitives.EmitBurst(scope, launchAt, {
				Name = "LaunchMist", Texture = W_MIST, Color = ColorSequence.new(MIST, INK),
				Size = NumberSequence.new(2.4, 7.0), Life = 0.55, Count = 8, Speed = 14, Brightness = 0.75,
			})
			if not preview then
				primitives.CameraImpulse(scope, dragonOrigin, 0.58, 15, 0.02, 0.22)
			end
			spawnWaterDragonProjectile(scope, parent, dragonOrigin, dragonForward, travelDist, dragonSpeed, preview, payload, function()
				dragonCompleted = true
			end)
		end

		if launchDelay > 0 then
			scope:Delay(launchDelay, launchDragon)
		else
			launchDragon()
		end
		return
	end

	if variant == "WaterPrisonTick" then
		local tickAt = primitives.CreateAnchor(scope, parent, "ZabuzaPrisonTick", target)
		primitives.PlaySpatialSound(scope, tickAt, config.Sounds.WaterPrison.Tick, {
			Volume = 0.40, Pitch = 1.00, Variation = 0.07, MaxConcurrent = 2,
			MinDistance = 24, MaxDistance = 160, Group = bossSfxGroup,
		})
		primitives.EmitBurst(scope, tickAt, {
			Name = "PrisonTickBurst", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
			Size = NumberSequence.new(0.7, 0), Life = 0.25, Count = 5, Speed = 10, Brightness = 2.6,
		})
		return
	end

	if variant == "WaterPrisonRelease" or variant == "WaterPrisonBreak" then
		if caster then
			caster:SetAttribute("ZabuzaPrisonReleaseAt", os.clock())
			caster:SetAttribute("ZabuzaPrisonUntil", 0)
		end
		spawnWaterPrisonRelease(scope, parent, target, preview, variant == "WaterPrisonBreak")
		return
	end

	if variant == "WaterPrison" then
		if landed then
			spawnWaterPrisonSphere(scope, parent, target, config.WaterPrisonDuration, preview)
			return
		end
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "WaterPrison")
			caster:SetAttribute("ZabuzaSilent", false)
			caster:SetAttribute("ZabuzaPrisonReleaseAt", nil)
			caster:SetAttribute("ZabuzaCast", os.clock())
			primitives.HighlightPulse(scope, caster, ICE, config.WaterPrisonGrabTime)
		end
		local stepAt = primitives.CreateAnchor(scope, parent, "ZabuzaPrisonStep", ground + UP * 0.25)
		primitives.PlaySpatialSound(scope, stepAt, config.Sounds.WaterPrison.Lunge, {
			Volume = 0.46, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 2,
			MinDistance = 28, MaxDistance = 175, Group = bossSfxGroup,
		})
		primitives.EmitBurst(scope, stepAt, {
			Name = "StepWater", Texture = WAVE, Color = ColorSequence.new(MIST, ICE),
			Size = NumberSequence.new(1.0, 5.2), Life = config.WaterPrisonGrabTime, Count = 1, Speed = 0.02,
			Brightness = 2.2, Flat = true,
		})
		primitives.EmitBurst(scope, stepAt, {
			Name = "StepMist", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
			Size = NumberSequence.new(1.4, 3.8), Life = config.WaterPrisonGrabTime + 0.1, Count = 6, Speed = 5.5,
			Brightness = 0.65,
		})
		local grabZoneAt = primitives.CreateAnchor(scope, parent, "ZabuzaPrisonTelegraph", ground + forward * config.WaterPrisonSphereOffset + UP * 0.14)
		primitives.EmitBurst(scope, grabZoneAt, {
			Name = "GrabWarnRing", Texture = WAVE, Color = ColorSequence.new(ICE, MIST),
			Size = NumberSequence.new(config.WaterPrisonSphereRadius * 2.15), Life = config.WaterPrisonGrabTime,
			Count = 1, Speed = 0.01, Brightness = 2.6, Flat = true,
		})
		return
	end

	local silent = variant == true or variant == "SilentKill"
	if silent then
		if landed then
			spawnSilentReappear(scope, parent, ground, forward, preview, caster, startStun, startDisplaced)
			return
		end
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "SilentKill")
			caster:SetAttribute("ZabuzaSilent", true)
			caster:SetAttribute("ZabuzaCast", os.clock())
		end
		local stalkAt = primitives.CreateAnchor(scope, parent, "ZabuzaStalkMist", ground + UP * 0.3)
		primitives.PlaySpatialSound(scope, stalkAt, config.Sounds.SilentKill.Stalk, {
			Volume = 0.34, Pitch = 0.90, Variation = 0.05, MaxConcurrent = 2,
			MinDistance = 28, MaxDistance = 170, Group = bossSfxGroup,
		})
		primitives.EmitBurst(scope, stalkAt, {
			Name = "StalkMist", Texture = SMOKE, Color = ColorSequence.new(INK, MIST),
			Size = NumberSequence.new(2.0, 5.2), Life = config.SilentStalkTime + 0.15, Count = 6, Speed = 4.2,
			Brightness = 0.6,
		})
		scope:Delay(config.SilentStalkTime, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then
				return
			end
			local vanishAt = primitives.CreateAnchor(scope, parent, "ZabuzaVanishMist", ground + UP * 1.4)
			primitives.PlaySpatialSound(scope, vanishAt, config.Sounds.SilentKill.Vanish, {
				Volume = 0.44, Pitch = 1.25, Variation = 0.05, MaxConcurrent = 2,
				MinDistance = 32, MaxDistance = 180, Group = bossSfxGroup,
			})
			primitives.EmitBurst(scope, vanishAt, {
				Name = "VanishCloud", Texture = SMOKE, Color = ColorSequence.new(MIST, INK),
				Size = NumberSequence.new(2.6, 8.0), Life = 0.55, Count = 12, Speed = 11, Brightness = 0.72,
			})
			primitives.EmitBurst(scope, vanishAt, {
				Name = "VanishSparks", Texture = SPARK, Color = ColorSequence.new(ICE, MIST),
				Size = NumberSequence.new(0.8, 0), Life = 0.25, Count = 10, Speed = 16, Brightness = 2.4,
			})
		end)
		return
	end

	local slamPoint = ground + forward * config.SlamForwardOffset

	if caster then
		caster:SetAttribute("ZabuzaAttackVariant", "HeavySpinSlash")
		caster:SetAttribute("ZabuzaSilent", false)
		caster:SetAttribute("ZabuzaCast", os.clock())
		primitives.HighlightPulse(scope, caster, ICE, config.PrepTime)
	end

	-- 1) Telegrafía en el suelo durante preparación (F0–F12): primer tajo frontal + clavado final.
	local slashTele = primitives.CreateAnchor(scope, parent, "SlashTelegraph", ground + forward * (config.SlashRadius * 0.45) + UP * 0.14)
	primitives.PlaySpatialSound(scope, slashTele, config.Sounds.HeavySpinSlash.Prep, {
		Volume = 0.42, Pitch = 0.90, Variation = 0.05, MaxConcurrent = 2,
		MinDistance = 30, MaxDistance = 175, Group = bossSfxGroup,
	})
	primitives.EmitBurst(scope, slashTele, {
		Name = "SlashTeleRing", Texture = WAVE, Color = ColorSequence.new(ICE, MIST),
		Size = NumberSequence.new(config.SlashRadius * 1.15), Life = config.SlashHitTime, Count = 1, Speed = 0.01,
		Brightness = 2.4, Flat = true,
	})
	local tele = primitives.CreateAnchor(scope, parent, "ZabuzaTelegraph", slamPoint + UP * 0.12)
	primitives.EmitBurst(scope, tele, {
		Name = "TeleRing", Texture = WAVE, Color = ColorSequence.new(MIST, ICE),
		Size = NumberSequence.new(config.SlamRadius * 1.9), Life = config.SlamHitTime, Count = 1, Speed = 0.01,
		Brightness = 2.2, Flat = true,
	})
	primitives.EmitBurst(scope, tele, {
		Name = "ChargeMist", Texture = SMOKE, Color = ColorSequence.new(INK, MIST),
		Size = NumberSequence.new(4.2, 0.6), Life = config.PrepTime, Count = 4, Speed = 2, Brightness = 0.65,
	})

	-- 2) Tajo horizontal (HitSlash1, F21)
	scope:Delay(config.SlashHitTime - 0.05, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then
			return
		end
		local slashSfx = primitives.CreateAnchor(scope, parent, "ZabuzaSlashSFX", ground + forward * 4.0 + UP * 3.0)
		primitives.PlaySpatialSound(scope, slashSfx, config.Sounds.HeavySpinSlash.Slash, {
			Volume = 0.56, Pitch = 0.88, Variation = 0.06, MaxConcurrent = 2,
			MinDistance = 65, MaxDistance = 210, Group = bossSfxGroup,
		})
		spawnArcSlash(scope, parent, ground, forward, config.SlashRadius * 0.85, math.rad(config.SlashArcDeg), 0.24, 2.8)
		if not preview then
			primitives.CameraImpulse(scope, ground, 0.45, 12, 0.02, 0.18)
		end
	end)

	-- 3) Giro 360° (F24–F35)
	scope:Delay(config.SlashHitTime + 0.12, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then
			return
		end
		local spinSfx = primitives.CreateAnchor(scope, parent, "ZabuzaSpinSFX", ground + UP * 3.4)
		primitives.PlaySpatialSound(scope, spinSfx, config.Sounds.HeavySpinSlash.Spin, {
			Volume = 0.66, Pitch = 0.78, Variation = 0.04, MaxConcurrent = 2,
			MinDistance = 48, MaxDistance = 200, Group = bossSfxGroup,
		})
		primitives.PlaySpatialSound(scope, spinSfx, config.Sounds.HeavySpinSlash.SpinHeavy, {
			Volume = 0.46, Pitch = 0.68, Variation = 0.04, MaxConcurrent = 2,
			MinDistance = 45, MaxDistance = 195, Group = bossSfxGroup,
		})
		spawnArcSlash(scope, parent, ground, forward, config.SlashRadius * 0.72, math.pi * 2, 0.34, 3.6)
	end)

	-- 4) Corte vertical / clavado en el suelo (HitSlam2, F36)
	scope:Delay(config.SlamHitTime, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then
			return
		end
		spawnGroundSlam(scope, parent, slamPoint + UP * 0.25, preview)
	end)
end

return ZabuzaVFX
